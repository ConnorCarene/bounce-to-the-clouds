--[[
	CritterInventory: the critters each player owns (every one they've delivered to their nest).

	Kept in memory for this session only: nothing is saved yet. Saving comes in week 4
	(design-plan.md §8 "Saving": one table per player in one DataStore entry). Each record is a
	plain table of numbers and strings, so the list can go into that table as it is:

	  { id = 7, species = "Puff", size = 5, mutation = "Galaxy" | nil }

	ids count up per player and are never reused, so the pen (PenService) can refer to a critter
	by id. Selling and merging (later) will remove records with CritterInventory.remove.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)

local CritterInventory = {}

export type Record = {
	id: number,
	species: string,
	size: number,
	mutation: string?,
}

type Owned = {
	nextId: number,
	byId: { [number]: Record },
}

local owned: { [Player]: Owned } = {}

local addedEvent = Instance.new("BindableEvent")
-- Fires (player, record) after a critter is added.
CritterInventory.Added = addedEvent.Event

local function get(player: Player): Owned
	local entry = owned[player]
	if not entry then
		entry = { nextId = 1, byId = {} }
		owned[player] = entry
	end
	return entry
end

-- Adds a delivered critter and returns its record.
function CritterInventory.add(player: Player, roll: CritterRoll.Roll): Record
	local entry = get(player)
	local record: Record = {
		id = entry.nextId,
		species = roll.species,
		size = roll.size,
		mutation = roll.mutation,
	}
	entry.nextId += 1
	entry.byId[record.id] = record
	addedEvent:Fire(player, record)
	return record
end

function CritterInventory.remove(player: Player, id: number)
	local entry = owned[player]
	if entry then
		entry.byId[id] = nil
	end
end

function CritterInventory.get(player: Player, id: number): Record?
	local entry = owned[player]
	return entry and entry.byId[id]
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
	local entry = owned[player]
	if entry then
		for _, record in entry.byId do
			table.insert(list, record)
		end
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
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
end

return CritterInventory
