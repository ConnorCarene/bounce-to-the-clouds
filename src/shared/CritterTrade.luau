--[[
	CritterTrade: the rules for selling and combining critters (Config.Trade, docs/sell-combine.md).
	Pure and shared, so the menu shows exactly the price, odds and critters the server will use.

	  CritterTrade.price(critter)                 Coins for selling one
	  CritterTrade.chance(size)                   0..1 that a combine works, nil at the biggest size
	  CritterTrade.spares(critters, pen, like)    ids of the same kind that aren't in the pen
	  CritterTrade.pick(critters, pen, like)      which critters a combine would use, or nil

	Same kind = same species, size and mutation. A critter bought in the Shop is never sold or used in
	a combine, whatever its kind (ShopConfig says why). A combine uses spares first and only takes from the
	pen when there aren't enough. The first id picked is the one the player always keeps: it grows
	when the combine works and stays as it was when it fails. If the pen lends any, that's a pen
	critter, so it keeps its slot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Income = require(ReplicatedStorage.Shared.Income)

local CritterTrade = {}

export type Kind = Income.CritterLike & { bought: boolean? }
type Owned = Kind & { id: number }

function CritterTrade.same(a: Kind, b: Kind): boolean
	return a.species == b.species
		and a.size == b.size
		and a.mutation == b.mutation
		and (a.bought == true) == (b.bought == true)
end

function CritterTrade.price(critter: Kind): number
	return math.max(1, math.floor(Income.perSecond(critter) * Config.Trade.SellSeconds))
end

function CritterTrade.chance(size: number): number?
	return Config.Trade.CombineChance[size]
end

-- Every id of this kind: those outside the pen and those in it, oldest first.
local function split(critters: { Owned }, pen: { number }, like: Kind): ({ number }, { number })
	local spares, penned = {}, {}
	if like.bought then
		return spares, penned
	end
	for _, critter in critters do
		if CritterTrade.same(critter, like) then
			table.insert(if table.find(pen, critter.id) then penned else spares, critter.id)
		end
	end
	table.sort(spares)
	table.sort(penned)
	return spares, penned
end

function CritterTrade.spares(critters: { Owned }, pen: { number }, like: Kind): { number }
	return (split(critters, pen, like))
end

-- The ids a combine would use (the first is the keeper) and how many of them are in the pen, or
-- nil if there are too few of the kind.
function CritterTrade.pick(critters: { Owned }, pen: { number }, like: Kind): ({ number }?, number)
	local spares, penned = split(critters, pen, like)
	local need = Config.Trade.CombineCount
	if #spares + #penned < need then
		return nil, 0
	end
	local fromPen = math.max(0, need - #spares)
	local ids = {}
	for i = 1, fromPen do
		table.insert(ids, penned[i])
	end
	for i = 1, need - fromPen do
		table.insert(ids, spares[i])
	end
	return ids, fromPen
end

return CritterTrade
