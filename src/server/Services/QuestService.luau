--[[
	QuestService: the Climb Log (main chain) and the daily quests (QuestConfig), tracked on the
	server and saved in data.quests. Also owns Feathers for now: data.feathers, shown through the
	player's Feathers attribute.

	How progress is counted:
	- State steps (pen, board, bounce, reach) read the save every second, so they tick the moment
	  they're true, also for things done before the step showed.
	- Event steps (catch, deliver, perfect, launchTry) count QuestEvents and CritterInventory.Added.
	  A catch or deliver step also counts critters already in the collection that match, and a
	  launchTry step is done if the player already reached that layer, so nobody redoes a step.
	- Dailies count only what happens that day (UTC). They're rolled per player from the pool
	  (only quests for layers they've reached), with one free reroll a day.

	A finished step pays its reward straight away and the next one starts. When the last built
	chapter is done, data.quests.mainDone is set; adding a chapter later picks those players up on
	their next load.

	Remotes: Quests (RemoteFunction: "state" | "reroll", slot | "seenDaily", once the player has looked
	at today's quests, which clears daily.new) and QuestsChanged (RemoteEvent,
	server -> client: state, notices?). A notice is { kind = "main" | "chapter" | "daily" |
	"bonus", text, reward } for the tracker's "Done!" flash.

	Studio only: Workspace attribute QuestSkip = a player's name finishes that player's current
	Climb Log step (pays its reward), for testing the UI.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local QuestConfig = require(ReplicatedStorage.Shared.QuestConfig)
local Species = require(ReplicatedStorage.Shared.Species)
local CritterInventory = require(script.Parent.CritterInventory)
local EconomyService = require(script.Parent.EconomyService)
local PlayerData = require(script.Parent.PlayerData)
local QuestEvents = require(script.Parent.QuestEvents)

local QuestService = {}

type Step = QuestConfig.Step
type Filter = { layer: number?, zone: (string | { string })?, stray: boolean? }

local changedRemote: RemoteEvent
-- Notices waiting to go out with the next state push (so the "Done!" flash and the next step
-- arrive together).
local pending: { [Player]: { { [string]: any } } } = {}
-- Last state signature sent to each player, so the 1 s check only sends changes.
local lastSent: { [Player]: string } = {}

-- Species name -> its floor (layer).
local speciesLayer: { [string]: number } = {}
for _, floor in Species.FLOORS do
	for _, info in floor.species do
		speciesLayer[info.name] = floor.layer
	end
end

---------------------------------------------------------------------------------------------
-- Saved state
---------------------------------------------------------------------------------------------

local function firstStepId(): string
	return QuestConfig.Chapters[1].steps[1].id
end

-- Makes data.quests whole (new players, older saves, a step id that no longer exists).
local function sanitize(data: PlayerData.Data)
	local q = data.quests :: any
	if type(q) ~= "table" then
		q = {}
		data.quests = q
	end
	if type(q.main) ~= "string" or QuestConfig.find(q.main) == nil then
		q.main = firstStepId()
		q.progress = 0
		q.mainDone = false
	end
	if type(q.progress) ~= "number" then
		q.progress = 0
	end
	q.mainDone = q.mainDone == true
	local d = q.daily
	if type(d) ~= "table" or type(d.ids) ~= "table" or type(d.progress) ~= "table" or type(d.done) ~= "table" then
		q.daily = { day = -1, ids = {}, progress = {}, done = {}, rerolls = 0, bonus = false }
	end
end

local function questsOf(player: Player): (PlayerData.Data?, any)
	local data = PlayerData.get(player)
	if not data or not CritterInventory.ready(player) then
		return nil, nil
	end
	sanitize(data)
	return data, data.quests
end

---------------------------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------------------------

function QuestService.addFeathers(player: Player, amount: number, reason: string?)
	local data = PlayerData.get(player)
	if not data or amount <= 0 then
		return
	end
	data.feathers = math.floor(data.feathers + amount)
	player:SetAttribute("Feathers", data.feathers)
	print(string.format("[Quests] %s +%d Feathers (%s), now %d", player.Name, amount, reason or "?", data.feathers))
end

-- Takes Feathers if the player has enough. Returns whether it did.
function QuestService.spendFeathers(player: Player, amount: number, reason: string?): boolean
	local data = PlayerData.get(player)
	if not data or amount < 0 or data.feathers < amount then
		return false
	end
	data.feathers -= amount
	player:SetAttribute("Feathers", data.feathers)
	print(string.format("[Quests] %s -%d Feathers (%s), now %d", player.Name, amount, reason or "?", data.feathers))
	return true
end

local function grant(player: Player, reward: QuestConfig.Reward, reason: string)
	local coins = reward.coins or 0
	if reward.incomeMinutes then
		coins += math.max(QuestConfig.MinIncomeReward, EconomyService.incomeOf(player) * 60 * reward.incomeMinutes)
	end
	if coins > 0 then
		EconomyService.add(player, coins, reason)
	end
	if reward.feathers then
		QuestService.addFeathers(player, reward.feathers, reason)
	end
end

---------------------------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------------------------

local function matches(filter: Filter, info: { [string]: any }): boolean
	if filter.layer and info.layer ~= filter.layer then
		return false
	end
	if filter.stray and info.stray ~= true then
		return false
	end
	local zone = filter.zone
	if type(zone) == "string" then
		return info.zone == zone
	elseif type(zone) == "table" then
		return table.find(zone, info.zone) ~= nil
	end
	return true
end

-- Critters in the collection that match a catch/deliver filter.
local function ownedMatching(player: Player, filter: Filter): number
	local n = 0
	for _, record in CritterInventory.list(player) do
		if
			not record.bought
			and matches(filter, { layer = speciesLayer[record.species], zone = record.zone, stray = record.stray })
		then
			n += 1
		end
	end
	return n
end

local function penCount(data: PlayerData.Data): number
	local n = 0
	for _, id in data.pen do
		if id ~= 0 then
			n += 1
		end
	end
	return n
end

local function targetOf(data: PlayerData.Data, step: Step): number
	if step.kind == "pen" and step.full then
		return Config.penSlots(data.penTier, data.penExtra)
	end
	return step.count or 1
end

-- What the save already shows for a step, or 0.
local function knownProgress(player: Player, data: PlayerData.Data, step: Step): number
	local kind = step.kind
	if kind == "pen" then
		return penCount(data)
	elseif kind == "board" then
		return if data.boardTier >= (step.tier or 1) then 1 else 0
	elseif kind == "bounce" then
		return data.bounce
	elseif kind == "reach" then
		return if data.highestLayerReached >= (step.layer or 1) then 1 else 0
	elseif kind == "launchTry" then
		return if data.highestLayerReached >= (step.layer or 1) then 1 else 0
	elseif kind == "catch" or kind == "deliver" then
		return ownedMatching(player, step :: any)
	end
	return 0
end

local function mainStep(q: any): (Step, number, number)
	local c, s = QuestConfig.find(q.main)
	local chapter = QuestConfig.Chapters[c :: number]
	return chapter.steps[s :: number], c :: number, s :: number
end

-- Fires (player) when a Climb Log chapter is finished.
local chapterDone = Instance.new("BindableEvent")
QuestService.ChapterDone = chapterDone.Event

local function notify(player: Player, notice: { [string]: any })
	local list = pending[player]
	if not list then
		list = {}
		pending[player] = list
	end
	table.insert(list, notice)
end

-- True once every step of a Climb Log chapter is done.
function QuestService.finishedChapter(data: PlayerData.Data, chapter: number): boolean
	local c = QuestConfig.find(data.quests.main)
	return c ~= nil and (c > chapter or (c == chapter and data.quests.mainDone == true))
end

-- Finishes Climb Log steps while the current one is done; returns after the first unfinished one.
local function checkMain(player: Player, data: PlayerData.Data, q: any)
	if q.mainDone then
		-- A chapter added since? Carry on into it.
		local c, s = QuestConfig.find(q.main)
		local nc, ns = QuestConfig.nextOf(c :: number, s :: number)
		if not nc then
			return
		end
		q.main = QuestConfig.Chapters[nc].steps[ns :: number].id
		q.progress = 0
		q.mainDone = false
	end
	for _ = 1, 50 do
		local step, c, s = mainStep(q)
		local target = targetOf(data, step)
		local progress = math.max(q.progress, knownProgress(player, data, step))
		if progress < target then
			return
		end
		grant(player, step.reward, "quest " .. step.id)
		notify(player, { kind = "main", text = step.text, reward = QuestConfig.rewardText(step.reward) })
		local nc, ns = QuestConfig.nextOf(c, s)
		if nc ~= c then
			notify(player, {
				kind = "chapter",
				text = string.format("Chapter %d complete: %s!", c, QuestConfig.Chapters[c].name),
				reward = "",
			})
			task.defer(chapterDone.Fire, chapterDone, player)
		end
		if not nc then
			q.mainDone = true
			q.progress = 0
			return
		end
		q.main = QuestConfig.Chapters[nc].steps[ns :: number].id
		q.progress = 0
	end
end

-- Rolls today's dailies if the day changed.
local function eligible(data: PlayerData.Data, daily: QuestConfig.Daily, taken: { string }): boolean
	return (daily.minLayer or 1) <= data.highestLayerReached and not table.find(taken, daily.id)
end

local function ensureDaily(player: Player, data: PlayerData.Data, q: any)
	local today = QuestConfig.dayOf(os.time())
	local d = q.daily
	if d.day == today then
		return
	end
	local rng = Random.new(player.UserId * 31 + today)
	local ids = {}
	for _ = 1, QuestConfig.Daily.Count do
		local options = {}
		for _, daily in QuestConfig.Daily.Pool do
			if eligible(data, daily, ids) then
				table.insert(options, daily.id)
			end
		end
		if #options == 0 then
			break
		end
		table.insert(ids, options[rng:NextInteger(1, #options)])
	end
	q.daily = {
		day = today,
		ids = ids,
		progress = table.create(#ids, 0),
		done = table.create(#ids, false),
		rerolls = 0,
		bonus = false,
		seen = false,
	}
end

local function checkDaily(player: Player, q: any)
	local d = q.daily
	local all = #d.ids > 0
	for i, id in d.ids do
		local daily = QuestConfig.daily(id)
		if daily and not d.done[i] and (d.progress[i] or 0) >= daily.count then
			d.done[i] = true
			grant(player, daily.reward, "daily " .. id)
			notify(player, { kind = "daily", text = daily.text, reward = QuestConfig.rewardText(daily.reward) })
		end
		all = all and d.done[i] == true
	end
	if all and not d.bonus then
		d.bonus = true
		grant(player, QuestConfig.Daily.Bonus, "daily bonus")
		notify(player, {
			kind = "bonus",
			text = "All daily quests done!",
			reward = QuestConfig.rewardText(QuestConfig.Daily.Bonus),
		})
	end
end

local function check(player: Player)
	local data, q = questsOf(player)
	if not data then
		return
	end
	ensureDaily(player, data, q)
	checkMain(player, data, q)
	checkDaily(player, q)
	local notices = pending[player]
	pending[player] = nil
	QuestService.push(player, notices)
end

local function onEvent(player: Player, kind: string, info: { [string]: any })
	local data, q = questsOf(player)
	if not data then
		return
	end
	ensureDaily(player, data, q)
	if not q.mainDone then
		local step = mainStep(q)
		if step.kind == kind and matches(step :: any, info) then
			q.progress += 1
		end
	end
	local d = q.daily
	for i, id in d.ids do
		local daily = QuestConfig.daily(id)
		if daily and not d.done[i] and daily.kind == kind and matches(daily :: any, info) then
			d.progress[i] = (d.progress[i] or 0) + 1
		end
	end
	check(player)
end

---------------------------------------------------------------------------------------------
-- What the client sees
---------------------------------------------------------------------------------------------

function QuestService.state(player: Player, message: string?)
	local data, q = questsOf(player)
	if not data then
		return { loading = true }
	end
	ensureDaily(player, data, q)
	local step, c, s = mainStep(q)
	local chapter = QuestConfig.Chapters[c]
	local steps = {}
	for i, each in chapter.steps do
		table.insert(steps, {
			text = each.text,
			giver = each.giver,
			reward = QuestConfig.rewardText(each.reward),
			status = if i < s or q.mainDone then "done" elseif i == s then "current" else "todo",
		})
	end
	local target = targetOf(data, step)
	local progress = math.min(target, math.max(q.progress, knownProgress(player, data, step)))
	-- "Launch to a floor" is 0 / 1 until the very end: while they still need Bounce, show that.
	local layer = if step.kind == "reach" then Config.World.Layers[step.layer or 1] else nil
	if layer and data.bounce < layer.bounce then
		progress, target = math.floor(data.bounce), layer.bounce
	end
	local main = {
		id = step.id,
		finished = q.mainDone,
		chapter = c,
		chapterName = chapter.name,
		chapterCount = #QuestConfig.Chapters,
		stepNumber = s,
		stepCount = #chapter.steps,
		giver = if q.mainDone then "Launchmaster Pip" else step.giver,
		text = if q.mainDone then chapter.nextText or "More of the Climb Log is coming soon!" else step.text,
		progress = if q.mainDone then 0 else progress,
		target = target,
		reward = if q.mainDone then "" else QuestConfig.rewardText(step.reward),
		steps = steps,
	}
	local d = q.daily
	local list = {}
	for i, id in d.ids do
		local daily = QuestConfig.daily(id)
		if daily then
			table.insert(list, {
				text = daily.text,
				progress = math.min(daily.count, d.progress[i] or 0),
				target = daily.count,
				reward = QuestConfig.rewardText(daily.reward),
				done = d.done[i] == true,
			})
		end
	end
	local now = os.time()
	return {
		feathers = data.feathers,
		main = main,
		daily = {
			list = list,
			bonusDone = d.bonus == true,
			-- Not looked at yet today: the client shows a red "!".
			new = #list > 0 and d.seen ~= true and d.bonus ~= true,
			bonusReward = QuestConfig.rewardText(QuestConfig.Daily.Bonus),
			rerollsLeft = math.max(0, QuestConfig.Daily.Rerolls - d.rerolls),
			resetsAt = (QuestConfig.dayOf(now) + 1) * 86400,
			now = now,
		},
		message = message,
	}
end

-- Sends the state if it changed since the last send (always, with notices).
function QuestService.push(player: Player, notices: { { [string]: any } }?)
	local state = QuestService.state(player)
	if state.loading then
		return
	end
	local parts =
		{ state.main.text, state.main.progress, state.main.target, tostring(state.main.finished), state.feathers }
	for _, daily in state.daily.list do
		table.insert(parts, daily.text .. daily.progress .. tostring(daily.done))
	end
	table.insert(parts, tostring(state.daily.new))
	local signature = table.concat(parts, "|")
	if not notices and lastSent[player] == signature then
		return
	end
	lastSent[player] = signature
	changedRemote:FireClient(player, state, notices)
end

local function reroll(player: Player, slot: unknown): string?
	local data, q = questsOf(player)
	if not data then
		return "Still loading..."
	end
	ensureDaily(player, data, q)
	local d = q.daily
	if type(slot) ~= "number" or not d.ids[slot] then
		return "Something went wrong"
	end
	if d.done[slot] then
		return "That one's already done"
	end
	if d.rerolls >= QuestConfig.Daily.Rerolls then
		return "No rerolls left today"
	end
	local options = {}
	for _, daily in QuestConfig.Daily.Pool do
		if eligible(data, daily, d.ids) then
			table.insert(options, daily.id)
		end
	end
	if #options == 0 then
		return "Nothing else to swap in yet"
	end
	d.ids[slot] = options[math.random(1, #options)]
	d.progress[slot] = 0
	d.rerolls += 1
	return nil
end

local function onInvoke(player: Player, action: unknown, arg: unknown)
	if action == "state" then
		return QuestService.state(player)
	elseif action == "reroll" then
		local message = reroll(player, arg)
		local state = QuestService.state(player, message)
		lastSent[player] = nil
		return state
	elseif action == "seenDaily" then
		local data, q = questsOf(player)
		if data then
			ensureDaily(player, data, q)
			q.daily.seen = true
		end
		return QuestService.state(player)
	end
	return nil
end

local function watchQuestSkip()
	workspace:GetAttributeChangedSignal("QuestSkip"):Connect(function()
		local name = workspace:GetAttribute("QuestSkip")
		if type(name) ~= "string" then
			return
		end
		workspace:SetAttribute("QuestSkip", nil)
		local player = Players:FindFirstChild(name) :: Player?
		if not player then
			return
		end
		local data, q = questsOf(player)
		if data and not q.mainDone then
			q.progress = targetOf(data, (mainStep(q)))
			check(player)
		end
	end)
end

function QuestService.start(remotes: Folder)
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Quests"
	remote.OnServerInvoke = onInvoke
	remote.Parent = remotes
	changedRemote = Instance.new("RemoteEvent")
	changedRemote.Name = "QuestsChanged"
	changedRemote.Parent = remotes

	PlayerData.onLoaded(function(player, data)
		sanitize(data)
		player:SetAttribute("Feathers", data.feathers)
		check(player)
	end)
	QuestEvents.Fired:Connect(onEvent)
	CritterInventory.Added:Connect(function(player, record)
		if record.bought then
			return
		end
		onEvent(player, "deliver", { layer = speciesLayer[record.species], zone = record.zone, stray = record.stray })
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
		pending[player] = nil
	end)
	-- State steps (pen, board, Bounce, layer) and the daily reset.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				task.spawn(check, player)
			end
		end
	end)

	if RunService:IsStudio() then
		watchQuestSkip()
	end
end

return QuestService
