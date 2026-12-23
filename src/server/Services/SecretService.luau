--[[
	SecretService: lighthouses, song stones, hidden finds and hoop dashes (docs/secrets.md). The map
	pieces come from src/server/Dev/SecretsBuilder; the rules and rewards are SecretsConfig's.

	- Lighthouse: standing by its lamp lights it, for that player.
	- Song stones: the client says which stone it stepped on; the player must be near it, and the notes
	  must come in the tune's order.
	- Find: using its prompt.
	- Dash: judged here from the player's position every frame (DashTrack). A medal pays once, and a
	  better one later pays the difference.

	Saved in data.secrets and data.dashes. The client reads the player attributes Secrets ("id,id,...")
	and Dashes ("L1=23.4:2,...": best seconds and medal).

	Remotes: SecretFound (id, found, total, Feathers) and DashResult (id, seconds, medal, best, Feathers)
	to the client; SongStone (id, stone) from it.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DashTrack = require(ReplicatedStorage.Shared.DashTrack)
local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local PlayerData = require(script.Parent.PlayerData)
local QuestService = require(script.Parent.QuestService)

local SecretService = {}

local LAMP_CHECK_SECONDS = 0.2
-- Two stones are at least this many seconds apart on foot.
local MIN_STEP_SECONDS = 0.12

local foundRemote: RemoteEvent
local dashRemote: RemoteEvent

type Dash = { id: string, model: Model, track: DashTrack.Track }
local dashes: { Dash } = {}
local runs: { [Player]: { [string]: any } } = {}
local songs: { [Player]: { id: string, progress: number, at: number } } = {}

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function share(player: Player, data: PlayerData.Data)
	local ids, times = {}, {}
	for id in data.secrets do
		table.insert(ids, id)
	end
	for id, run in data.dashes do
		table.insert(times, string.format("%s=%.2f:%d", id, run.best, run.medal))
	end
	table.sort(ids)
	table.sort(times)
	player:SetAttribute("Secrets", table.concat(ids, ","))
	player:SetAttribute("Dashes", table.concat(times, ","))
end

local function find(player: Player, id: string, kind: string)
	local data = PlayerData.get(player)
	if not data or data.secrets[id] then
		return
	end
	data.secrets[id] = true
	local found = 0
	for _ in data.secrets do
		found += 1
	end
	local total = SecretsConfig.total()
	local rewards = SecretsConfig.Rewards :: any
	local feathers = rewards[kind] + (if found == total then rewards.All else 0)
	QuestService.addFeathers(player, feathers, "secret " .. id)
	share(player, data)
	foundRemote:FireClient(player, id, found, total, feathers)
end

local function finishDash(player: Player, dash: Dash, seconds: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local m = dash.model
	local medal = SecretsConfig.medal(
		seconds,
		m:GetAttribute("Gold") or 0,
		m:GetAttribute("Silver") or 0,
		m:GetAttribute("Bronze") or 0
	)
	local before = data.dashes[dash.id]
	local paid = if before then before.medal else 0
	local feathers = 0
	for i = paid + 1, medal do
		feathers += SecretsConfig.Rewards.Medal[i]
	end
	local best = if before then math.min(before.best, seconds) else seconds
	data.dashes[dash.id] = { best = best, medal = math.max(paid, medal) }
	QuestService.addFeathers(player, feathers, "dash " .. dash.id)
	share(player, data)
	dashRemote:FireClient(player, dash.id, seconds, medal, best, feathers)
end

local function addDash(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local track = DashTrack.fromModel(m, SecretsConfig.Dash, SecretsConfig.Dash.ServerReach)
	local id = m:GetAttribute("DashId")
	if track and type(id) == "string" then
		table.insert(dashes, { id = id, model = m, track = track })
	end
end

local function stepDashes(now: number)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root then
			runs[player] = nil
			continue
		end
		local mine = runs[player]
		if not mine then
			mine = {}
			runs[player] = mine
		end
		for _, dash in dashes do
			local run = mine[dash.id]
			if not run then
				run = DashTrack.new(dash.track)
				mine[dash.id] = run
			end
			if run:step(root.Position, now) == "done" then
				finishDash(player, dash, run.seconds)
			end
		end
	end
end

local function checkLamps()
	for _, lamp in CollectionService:GetTagged("Lighthouse") do
		local id = lamp:GetAttribute("SecretId")
		if not lamp:IsA("BasePart") or type(id) ~= "string" then
			continue
		end
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and (root.Position - lamp.Position).Magnitude <= SecretsConfig.LampReach then
				find(player, id, "Light")
			end
		end
	end
end

-- The song stones model of a secret id, and its floor.
local function songOf(id: string): (Model?, SecretsConfig.Floor?)
	for _, m in CollectionService:GetTagged("SongStones") do
		if m:IsA("Model") and m:GetAttribute("SecretId") == id then
			return m, SecretsConfig.floor(m:GetAttribute("Layer") or 0)
		end
	end
	return nil, nil
end

local function onStone(player: Player, id: unknown, stone: unknown)
	if type(id) ~= "string" or type(stone) ~= "number" then
		return
	end
	local m, floor = songOf(id)
	local part = m and m:FindFirstChild("Stone" .. stone)
	local root = rootOf(player)
	if not floor or not root or not part or not part:IsA("BasePart") then
		return
	end
	if (part.Position - root.Position).Magnitude > SecretsConfig.StoneReach then
		return
	end
	local now = os.clock()
	local song = songs[player]
	if not song or song.id ~= id then
		song = { id = id, progress = 0, at = 0 }
		songs[player] = song
	end
	if now - song.at < MIN_STEP_SECONDS then
		return
	end
	song.at = now
	local progress, done = SecretsConfig.press(floor.song.tune, song.progress, stone)
	song.progress = if done then 0 else progress
	if done then
		find(player, id, "Song")
	end
end

local function addFind(m: Instance)
	local prompt = m:FindFirstChildWhichIsA("ProximityPrompt", true)
	local id = m:GetAttribute("SecretId")
	if prompt and type(id) == "string" then
		prompt.Triggered:Connect(function(player)
			find(player, id, "Find")
		end)
	end
end

function SecretService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function remote(name: string): RemoteEvent
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
		return r
	end
	foundRemote = remote("SecretFound")
	dashRemote = remote("DashResult")
	remote("SongStone").OnServerEvent:Connect(onStone)
	PlayerData.onLoaded(share)

	for _, m in CollectionService:GetTagged("HoopDash") do
		addDash(m)
	end
	for _, m in CollectionService:GetTagged("HiddenFind") do
		addFind(m)
	end
	if RunService:IsStudio() then
		-- For playtests: workspace:SetAttribute("SecretsReset", "<player name>") forgets everything they
		-- found here. (Feathers already paid stay.)
		Workspace:GetAttributeChangedSignal("SecretsReset"):Connect(function()
			local player = Players:FindFirstChild(Workspace:GetAttribute("SecretsReset") or "")
			local data = player and PlayerData.get(player :: Player)
			if player and data then
				data.secrets = {}
				data.dashes = {}
				share(player :: Player, data)
			end
			Workspace:SetAttribute("SecretsReset", nil)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		songs[player] = nil
	end)

	local sinceLamps = 0
	RunService.Heartbeat:Connect(function(dt)
		stepDashes(os.clock())
		sinceLamps += dt
		if sinceLamps >= LAMP_CHECK_SECONDS then
			sinceLamps = 0
			checkLamps()
		end
	end)
end

return SecretService
