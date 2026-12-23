--[[
	MenuAlerts: when the Critters tile shows its red "!" (docs/menu-alerts.md). Pure, so it can be
	tested outside Roblox. The Index and Quests alerts are one field each in what the server sends.

	  MenuAlerts.critterActions(critters, pen)  what there is to do in the Critters menu now, as a
	                                            set of keys
	  MenuAlerts.unseen(actions, seen)          whether any of them is new, and the seen set with
	                                            the ones that are gone dropped

	Neither action is one everybody wants (a combine can fail, and a favourite may stay in the pen),
	so opening the menu counts as seeing them. A key that goes away and comes back is new again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterTrade = require(ReplicatedStorage.Shared.CritterTrade)
local Income = require(ReplicatedStorage.Shared.Income)

local MenuAlerts = {}

type Owned = Income.CritterLike & { id: number, bought: boolean? }
type Set = { [string]: boolean }

-- "best|ids": Equip best would put these critters in the pen.
-- "combine|kind": there are enough spares of this kind to combine without touching the pen.
function MenuAlerts.critterActions(critters: { Owned }, pen: { number }): Set
	local actions: Set = {}
	local best, changed = Income.bestPen(critters, pen)
	if changed then
		local incoming = {}
		for _, id in best do
			if id ~= 0 and not table.find(pen, id) then
				table.insert(incoming, id)
			end
		end
		table.sort(incoming)
		actions["best|" .. table.concat(incoming, ",")] = true
	end
	local counts: { [string]: number } = {}
	for _, critter in critters do
		if not critter.bought and CritterTrade.chance(critter.size) and not table.find(pen, critter.id) then
			local kind = string.format("%s|%d|%s", critter.species, critter.size, critter.mutation or "None")
			counts[kind] = (counts[kind] or 0) + 1
			if counts[kind] >= Config.Trade.CombineCount then
				actions["combine|" .. kind] = true
			end
		end
	end
	return actions
end

function MenuAlerts.unseen(actions: Set, seen: Set): (boolean, Set)
	local new = false
	local still: Set = {}
	for key in actions do
		if seen[key] then
			still[key] = true
		else
			new = true
		end
	end
	return new, still
end

return MenuAlerts
