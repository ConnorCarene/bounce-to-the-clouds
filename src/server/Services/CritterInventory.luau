--[[
	CritterInventory: the critters each player owns (every one they've delivered to their nest).

	The list lives in the player's save (PlayerData: data.critters), so it lasts between visits.
	Each record is a plain table, as PlayerData.Critter describes:

	  { id = 7, species = "Puff", size = 5, mutation = "Galaxy" | nil, zone = "Summit" | nil,
	    stray = true | nil, bought = true | nil, caughtAt = os.time() }

	ids count up per player and are never reused, so the pen (PenService) can refer to a critter
	by id. Selling and combining (TradeService) remove records with CritterInventory.remove, and a
	combine that works grows the kept one with CritterInventory.grow.

	Until a player's save has loaded, and once they own Config.Save.MaxCritters, canAdd says no
	and add refuses: CarryService checks canAdd before a catch, so a critter is never lost on the
	way home.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local ShopConfig = require(ReplicatedStorage.Shared.ShopConfig)
local PlayerData = require(script.Parent.PlayerData)

local CritterInventory = {}

export type Record = PlayerData.Critter

-- id -> record, for the players whose save has loaded (the records are the ones in the save).
local indexes: { [Player]: { [number]: Record } } = {}

local addedEvent = Instance.new("BindableEvent")
-- Fires (player, record) after a critter is added.
CritterInventory.Added = addedEvent.Event

local grownEvent = Instance.new("BindableEvent")
-- Fires (player, record) after a critter grew one size (a combine that worked).
CritterInventory.Grown = grownEvent.Event

local function valid(record: any): boolean
	return type(record) == "table"
		and type(record.id) == "number"
		and type(record.species) == "string"
		and type(record.size) == "number"
		and CritterRoll.SIZES[record.size] ~= nil
		and (record.mutation == nil or CritterRoll.MUTATIONS[record.mutation] ~= nil)
end

-- Builds the id index from a freshly loaded save, dropping any record that's damaged.
local function onLoaded(player: Player, data: PlayerData.Data)
	local index = {}
	local kept = {}
	local highest = 0
	for _, record in data.critters do
		if valid(record) and not index[record.id] then
			index[record.id] = record
			table.insert(kept, record)
			highest = math.max(highest, record.id)
		else
			warn("[CritterInventory] dropped a damaged critter record for " .. player.Name)
		end
	end
	data.critters = kept
	data.nextCritterId = math.max(data.nextCritterId, highest + 1)
	indexes[player] = index
end

-- Whether a new critter can be added now, and if not, a message for the player.
function CritterInventory.canAdd(player: Player): (boolean, string?)
	local data = PlayerData.get(player)
	if not data or not indexes[player] then
		return false, "Still loading your critters..."
	end
	if #data.critters >= Config.Save.MaxCritters then
		return false, string.format("Collection full (%d). Sell or combine some", Config.Save.MaxCritters)
	end
	return true, nil
end

-- Puts a record in the collection under the next free id.
local function insert(player: Player, record: Record): Record
	local data = PlayerData.get(player) :: PlayerData.Data
	record.id = data.nextCritterId
	data.nextCritterId += 1
	table.insert(data.critters, record)
	indexes[player][record.id] = record
	addedEvent:Fire(player, record)
	return record
end

-- Adds a delivered critter and returns its record, or nil if canAdd says no.
-- `zone` and `stray` say where it was caught (the spawn's Zone and Stray attributes).
function CritterInventory.add(player: Player, roll: CritterRoll.Roll, zone: string?, stray: boolean?): Record?
	if not CritterInventory.canAdd(player) then
		return nil
	end
	return insert(player, {
		id = 0,
		species = roll.species,
		size = roll.size,
		mutation = roll.mutation,
		zone = zone,
		stray = if stray then true else nil,
		caughtAt = os.time(),
	})
end

-- Adds a critter bought in the Shop. It was paid for, so a full collection doesn't stop it.
function CritterInventory.addBought(player: Player, critter: ShopConfig.Bought): Record?
	if not CritterInventory.ready(player) then
		return nil
	end
	return insert(player, {
		id = 0,
		species = critter.species,
		size = critter.size,
		mutation = critter.mutation,
		caughtAt = os.time(),
		bought = true,
	})
end

function CritterInventory.remove(player: Player, id: number)
	local data = PlayerData.get(player)
	local index = indexes[player]
	if not (data and index and index[id]) then
		return
	end
	index[id] = nil
	for i, record in data.critters do
		if record.id == id then
			table.remove(data.critters, i)
			break
		end
	end
end

-- Makes a critter one size bigger, in place. Does nothing at the biggest size.
function CritterInventory.grow(player: Player, id: number)
	local index = indexes[player]
	local record = index and index[id]
	if record and CritterRoll.SIZES[record.size + 1] then
		record.size += 1
		grownEvent:Fire(player, record)
	end
end

function CritterInventory.get(player: Player, id: number): Record?
	local index = indexes[player]
	return index and index[id]
end

-- Whether the player's critters have loaded.
function CritterInventory.ready(player: Player): boolean
	return indexes[player] ~= nil
end

function CritterInventory.count(player: Player): number
	local data = PlayerData.get(player)
	return if data then #data.critters else 0
end

-- How showy a critter is: mutation first (rarer is higher), then size. Higher is better.
function CritterInventory.score(record: Record): number
	local rank = 0
	local odds = Config.Hunt.MutationOdds
	for i, mutation in odds do
		if mutation.name == record.mutation then
			rank = #odds - i + 1
		end
	end
	return rank * 10 + record.size
end

-- Every critter the player owns, best first (ties: newest first).
function CritterInventory.list(player: Player): { Record }
	local list = {}
	local data = PlayerData.get(player)
	if data then
		list = table.clone(data.critters)
	end
	table.sort(list, function(a, b)
		local sa, sb = CritterInventory.score(a), CritterInventory.score(b)
		if sa ~= sb then
			return sa > sb
		end
		return a.id > b.id
	end)
	return list
end

function CritterInventory.describe(record: Record): string
	return CritterRoll.describe({
		species = record.species,
		size = record.size,
		mutation = record.mutation,
		bucket = "",
		surprise = false,
	})
end

function CritterInventory.start()
	PlayerData.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		indexes[player] = nil
	end)
end

return CritterInventory
