--[[
	Income: how many Coins per second a critter earns (design-plan.md §4, Config.Economy).

	  Income.perSecond(critter) = FloorBase[home floor] x Rarity x Size x Mutation

	A critter is anything with species, size (index into CritterRoll.SIZES) and mutation (nil or
	a CritterRoll.MUTATIONS key): an inventory record or a roll. Shared, so the server's payout and
	the client's menu always agree. An unknown species earns as a floor 1 Common.

	Income.format(n) gives the short form the HUD uses: 950, 12.4K, 3.1M, 2.5B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Species = require(ReplicatedStorage.Shared.Species)

local Income = {}

export type CritterLike = { species: string, size: number, mutation: string? }

function Income.floorBase(layer: number): number
	local econ = Config.Economy
	local list = econ.FloorBase
	if layer <= #list then
		return list[math.max(layer, 1)]
	end
	return list[#list] * econ.FloorGrowth ^ (layer - #list)
end

function Income.perSecond(critter: CritterLike): number
	local econ = Config.Economy
	local info, floor = Species.get(critter.species)
	local layer = if floor then floor.layer else 1
	local rarity = if info then econ.Rarity[info.rarity] or 1 else 1
	local size = econ.Size[critter.size] or 1
	local mutation = if critter.mutation then econ.Mutation[critter.mutation] or 1 else 1
	return Income.floorBase(layer) * rarity * size * mutation
end

-- Sum of perSecond over a list of critters, times Config.Economy.GlobalMultiplier.
function Income.total(critters: { CritterLike }): number
	local sum = 0
	for _, critter in critters do
		sum += Income.perSecond(critter)
	end
	return sum * Config.Economy.GlobalMultiplier
end

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

-- 950 -> "950", 1.5 -> "1.5", 1081 -> "1,081", 12400 -> "12.4K", 3100000 -> "3.1M".
function Income.format(n: number): string
	if n < 10000 then
		if n == math.floor(n) then
			-- Exact below 10K, with a thousands comma: 1,081.
			local text = tostring(n)
			return if n >= 1000 then text:sub(1, -4) .. "," .. text:sub(-3) else text
		end
		return (string.format("%.1f", n):gsub("%.0$", ""))
	end
	local i = 0
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	local text = if n >= 100 then string.format("%d", math.floor(n)) else string.format("%.1f", math.floor(n * 10) / 10)
	return (text:gsub("%.0$", "")) .. SUFFIXES[i]
end

return Income
