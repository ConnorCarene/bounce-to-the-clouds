--[[
	PlayerData: loads and saves each player's data, as one table in one DataStore entry per player
	(design-plan.md §8 "Saving"). Other services read and change the live table from
	PlayerData.get; this module writes it out.

	When it saves:
	- on join it loads (or starts a new player from the template),
	- every Config.Save.AutosaveSeconds while they play,
	- when they leave, and when the server shuts down (BindToClose).

	Session lock: the saved entry is { data = <the table>, lock = { server, at } }. Loading takes the
	lock and every save refreshes it; leaving releases it. A server only loads a player whose lock
	is free, its own, or stale (not refreshed for Config.Save.LockStaleSeconds: that server
	crashed). So a player who hops servers fast waits for the old server's last save instead of
	loading old data, and two servers can never both write one player (no duplicated or lost
	critters). If the lock stays busy, or the DataStore keeps failing, the player is kicked with a
	"please rejoin" message rather than played on blank data that would overwrite their save.

	Every DataStore call goes through UpdateAsync (read and write in one step) and is retried
	(Config.Save.CallTries, with a doubling wait).

	Schema: data.schema says which version of the table this is. reconcile() fills any field a
	newer version added; migrate() is where a future change of shape converts old saves.

	Studio: playtests use Config.Save.StudioStoreName, never the live store. If DataStores can't be
	reached (Experience Settings > Security > "Enable Studio Access to API Services" off, or an
	unpublished place), Studio falls back to memory only: everything works, nothing persists, and
	the output says so. Player attributes for tests and debugging: DataLoaded (true once loaded),
	DataMode ("datastore" or "memory"), DataSaves (saves done), DataLastSave ("ok"/"failed").

	Use:
	  PlayerData.get(player) -> Data?        the live table, nil until loaded
	  PlayerData.onLoaded(fn)                 fn(player, data) for every player once loaded, in the
	                                          order services registered (so the inventory is ready
	                                          before the pen reads it)
	  PlayerData.save(player)                 save now (keeps the lock)
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local PlayerData = {}

local SCHEMA = 3
local KEY_PREFIX = "Player_"

-- One owned critter. ids count up per player and are never reused.
export type Critter = {
	id: number,
	species: string,
	size: number, -- index into CritterRoll.SIZES (1 Tiny .. 5 Giant)
	mutation: string?, -- nil = none
	zone: string?, -- where it was caught: "Loop", "Spur", "Summit"
	stray: boolean?, -- caught as a stray critter mid-course
	caughtAt: number, -- os.time() of the delivery
	bought: boolean?, -- from the Shop: can't be sold or combined, and isn't a catch (ShopConfig)
}

-- One species in the critter index: found the first time one is delivered home (IndexService).
export type IndexEntry = {
	found: number, -- os.time() of the first delivery
	delivered: number, -- how many of this species have been delivered (schema 1 saves: owned count)
	bestSize: number, -- biggest size delivered, index into CritterRoll.SIZES
	mutations: { [string]: boolean }, -- mutation names delivered; "None" for an unmutated one
}

export type Data = {
	schema: number,
	critters: { Critter },
	index: { [string]: IndexEntry }, -- species name -> entry
	indexClaimed: { [string]: boolean }, -- "L1", "L2", ... floors whose index reward was claimed
	nextCritterId: number,
	pen: { number }, -- critter id per pen slot, 0 = empty
	penTier: number, -- pen size/look/slots tier (Config.Pen.Tiers); upgrades will raise it
	penExtra: number, -- pen slots bought in the Shop, on top of the tier's
	receipts: { string }, -- the last Robux purchases given, so none is given twice (ShopService)
	-- { packs, seen, trails = { [key]: true }, trail = key or "", giftDay = UTC day } (ShopService)
	shop: { [string]: any },
	settings: { [string]: boolean }, -- the player's own settings (SettingsConfig), e.g. TrainingSounds
	boardTier: number, -- springboard tier (TrainingConfig.Boards), bought with Coins (TrainingService)
	bounce: number,
	highestLayerReached: number,
	abilities: { [string]: boolean }, -- unlocked movement abilities, e.g. Sprint = true (AbilityService)
	coins: number,
	feathers: number,
	goldenFeathers: { [string]: boolean }, -- hidden golden feathers found, by id (FeatherService)
	secrets: { [string]: boolean }, -- lighthouses lit, songs played, finds found, by id (SecretService)
	dashes: { [string]: { best: number, medal: number } }, -- hoop dashes: best seconds, best medal paid
	-- Climb Log and daily quests (QuestService fills and checks the shape): { main = step id,
	-- progress, mainDone, daily = { day, ids, progress, done, rerolls, bonus } }
	quests: { [string]: any },
	delivered: number, -- critters ever delivered home (the "Critters" leaderstat)
	firstJoin: number,
	lastJoin: number,
}

local function template(): Data
	local now = os.time()
	return {
		schema = SCHEMA,
		critters = {},
		index = {},
		indexClaimed = {},
		nextCritterId = 1,
		pen = {},
		penTier = 1,
		penExtra = 0,
		receipts = {},
		shop = {},
		boardTier = 1,
		settings = {},
		bounce = 0,
		highestLayerReached = 1,
		abilities = {},
		coins = 0,
		feathers = 0,
		goldenFeathers = {},
		secrets = {},
		dashes = {},
		quests = {},
		delivered = 0,
		firstJoin = now,
		lastJoin = now,
	}
end

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value :: any do
		copy[k] = deepCopy(v)
	end
	return copy :: any
end

-- Fills every field the template has and the save lacks (or has with the wrong type).
local function reconcile(data: any): Data
	if type(data) ~= "table" then
		return template()
	end
	for key, value in template() :: any do
		if type(data[key]) ~= type(value) then
			data[key] = value
		end
	end
	return data
end

-- Converts an older save to the current shape. Add a step here whenever SCHEMA goes up.
local function migrate(data: Data): Data
	if data.schema < 2 then
		-- 2: the critter index. Fill it from the critters the player already owns.
		for _, critter in data.critters do
			if type(critter) == "table" and type(critter.species) == "string" then
				PlayerData.noteDiscovery(data, critter.species, critter.size, critter.mutation, critter.caughtAt)
			end
		end
	end
	-- 3: data.abilities. reconcile() adds the empty table; AbilityService fills it from
	-- highestLayerReached on every load, so an older save never misses an ability it has earned.
	data.schema = SCHEMA
	return data
end

-- Records one delivered critter in data.index. Returns true if the species is new to the index.
function PlayerData.noteDiscovery(data: Data, species: string, size: number?, mutation: string?, at: number?): boolean
	local entry = data.index[species]
	local new = entry == nil
	if not entry then
		entry = { found = tonumber(at) or os.time(), delivered = 0, bestSize = 0, mutations = {} }
		data.index[species] = entry
	end
	entry.delivered += 1
	if type(size) == "number" and size > entry.bestSize then
		entry.bestSize = size
	end
	entry.mutations[if type(mutation) == "string" then mutation else "None"] = true
	return new
end

type Session = {
	data: Data,
	key: string,
	lastSave: number,
	saving: boolean,
	released: boolean,
	persist: boolean, -- false in memory mode, or after the lock was lost
	stored: Data?, -- the copy that last reached the DataStore
}

local store: DataStore? = nil
local mode = "memory"
local serverId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local sessions: { [Player]: Session } = {}
local loading: { [Player]: boolean } = {}
local loadedCallbacks: { (Player, Data) -> () } = {}

local function call<T>(label: string, fn: () -> T): (boolean, T | string)
	local wait = Config.Save.CallRetrySeconds
	local lastError = ""
	for attempt = 1, Config.Save.CallTries do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = tostring(result)
		warn(string.format("[PlayerData] %s failed (try %d/%d): %s", label, attempt, Config.Save.CallTries, lastError))
		if attempt < Config.Save.CallTries then
			task.wait(wait)
			wait *= 2
		end
	end
	return false, lastError
end

local function lockFree(lock: any): boolean
	if type(lock) ~= "table" then
		return true
	end
	if lock.server == serverId then
		return true
	end
	return os.time() - (tonumber(lock.at) or 0) >= Config.Save.LockStaleSeconds
end

local function finishLoad(player: Player, data: Data, persist: boolean)
	local session: Session = {
		data = data,
		key = KEY_PREFIX .. player.UserId,
		lastSave = os.clock(),
		saving = false,
		released = false,
		persist = persist,
	}
	sessions[player] = session
	player:SetAttribute("DataMode", if persist then "datastore" else "memory")
	player:SetAttribute("DataSaves", 0)
	for _, fn in loadedCallbacks do
		local ok, err = pcall(fn, player, data)
		if not ok then
			warn("[PlayerData] a loaded callback failed: " .. tostring(err))
		end
	end
	player:SetAttribute("DataLoaded", true)
	print(
		string.format(
			"[PlayerData] %s loaded (%s): %d critters, Bounce %d",
			player.Name,
			player:GetAttribute("DataMode"),
			#data.critters,
			data.bounce
		)
	)
end

local function save(player: Player, release: boolean): boolean
	local session = sessions[player]
	if not session or session.released then
		return true
	end
	while session.saving do
		task.wait()
	end
	if session.released then
		return true
	end
	if not session.persist or not store then
		if release then
			session.released = true
		end
		return true
	end
	session.saving = true
	local snapshot = deepCopy(session.data)
	local lost = false
	local ok, err = call("save " .. player.Name, function()
		return (store :: DataStore):UpdateAsync(session.key, function(old)
			old = if type(old) == "table" then old else {}
			if type(old.lock) == "table" and old.lock.server ~= serverId then
				-- Another server took this player over (ours was too slow): don't overwrite it.
				lost = true
				return nil
			end
			lost = false
			old.data = snapshot
			old.lock = if release then nil else { server = serverId, at = os.time() }
			return old
		end)
	end)
	session.saving = false
	session.lastSave = os.clock()
	if ok and not lost then
		session.stored = snapshot
	end
	if release then
		session.released = true
	end
	if player.Parent then
		player:SetAttribute("DataSaves", (player:GetAttribute("DataSaves") or 0) + 1)
		player:SetAttribute("DataLastSave", if ok and not lost then "ok" else "failed")
	end
	if lost then
		session.persist = false
		warn("[PlayerData] " .. player.Name .. "'s save is held by another server: stopped saving here")
		if player.Parent then
			player:Kick("Your game was opened on another server. Please rejoin.")
		end
		return false
	end
	if not ok then
		warn("[PlayerData] couldn't save " .. player.Name .. ": " .. tostring(err))
	end
	return ok
end

local function loadPlayer(player: Player)
	if loading[player] or sessions[player] then
		return
	end
	loading[player] = true
	local key = KEY_PREFIX .. player.UserId

	if not store then
		loading[player] = nil
		finishLoad(player, template(), false)
		return
	end

	for attempt = 0, Config.Save.LockRetries do
		if not player.Parent then
			loading[player] = nil
			return
		end
		local locked = false
		local saved: any = nil
		local ok, err = call("load " .. player.Name, function()
			return (store :: DataStore):UpdateAsync(key, function(old)
				old = if type(old) == "table" then old else {}
				if not lockFree(old.lock) then
					locked = true
					return nil
				end
				locked = false
				saved = old.data
				old.lock = { server = serverId, at = os.time() }
				return old
			end)
		end)
		if not ok then
			loading[player] = nil
			if RunService:IsStudio() then
				warn(
					"[PlayerData] DataStore unreachable in Studio, playing from memory (nothing saves): "
						.. tostring(err)
				)
				finishLoad(player, template(), false)
			else
				player:Kick("Couldn't load your save. Please rejoin in a moment.")
			end
			return
		end
		if not locked then
			loading[player] = nil
			local data = migrate(reconcile(saved))
			data.lastJoin = os.time()
			if not player.Parent then
				-- Left while loading: hand the lock straight back.
				sessions[player] = {
					data = data,
					key = key,
					lastSave = os.clock(),
					saving = false,
					released = false,
					persist = true,
				}
				save(player, true)
				sessions[player] = nil
				return
			end
			finishLoad(player, data, true)
			return
		end
		if attempt < Config.Save.LockRetries then
			print(
				string.format(
					"[PlayerData] %s's save is still in use elsewhere, waiting (%d)",
					player.Name,
					attempt + 1
				)
			)
			task.wait(Config.Save.LockRetrySeconds)
		end
	end
	loading[player] = nil
	player:Kick("Your save is still being written by another server. Please rejoin in a minute.")
end

-- The live data table, or nil until it has loaded. Change it in place; it's saved as it is.
function PlayerData.get(player: Player): Data?
	local session = sessions[player]
	return session and session.data
end

-- Calls fn(player, data) once per player when their data is loaded (now, for those already loaded).
function PlayerData.onLoaded(fn: (Player, Data) -> ())
	table.insert(loadedCallbacks, fn)
	for player, session in sessions do
		if not session.released then
			task.spawn(fn, player, session.data)
		end
	end
end

-- Saves now and keeps the lock. Returns false if the save failed.
function PlayerData.save(player: Player): boolean
	return save(player, false)
end

-- For Robux purchases: whether this player's save can still be written here.
function PlayerData.canStore(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and not session.released and (session.persist or RunService:IsStudio())
end

-- Saves until the receipt `purchaseId` (already in data.receipts) has really reached the DataStore.
-- Only then may Roblox be told the purchase was given. Yields.
function PlayerData.storeReceipt(player: Player, purchaseId: string): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	if not session.persist then
		return RunService:IsStudio() -- memory mode, for tests
	end
	local function stored(): boolean
		local copy = session.stored
		return copy ~= nil and table.find(copy.receipts, purchaseId) ~= nil
	end
	if not stored() then
		save(player, false)
	end
	return stored()
end

function PlayerData.mode(): string
	return mode
end

function PlayerData.start()
	local name = if RunService:IsStudio() then Config.Save.StudioStoreName else Config.Save.StoreName
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	if ok then
		store = result
		mode = "datastore"
	else
		warn("[PlayerData] no DataStore (" .. tostring(result) .. "): playing from memory, nothing saves")
	end

	Players.PlayerAdded:Connect(loadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player, true)
		sessions[player] = nil
	end)

	-- Autosave: each player every AutosaveSeconds (checked every few seconds, so they spread out).
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for player, session in sessions do
				if
					not session.released
					and not session.saving
					and now - session.lastSave >= Config.Save.AutosaveSeconds
				then
					task.spawn(save, player, false)
				end
			end
		end
	end)

	-- Shutdown: save everyone still here and wait (Roblox allows up to 30 s).
	game:BindToClose(function()
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return PlayerData
