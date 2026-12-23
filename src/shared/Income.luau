--[[
	Income: how many Coins per second a critter earns (design-plan.md §4, Config.Economy).

	  Income.perSecond(critter) = FloorBase[home floor] x Rarity x Size x Mutation

	A critter is anything with species, size (index into CritterRoll.SIZES) and mutation (nil or
	a CritterRoll.MUTATIONS key): an inventory record or a roll. Shared, so the server's payout and
	the client's menu always agree. An unknown species earns as a floor 1 Common.

	Income.bestPen(critters, pen) picks the pen that earns the most ("Equip best").

	Income.format(n) gives the short form the HUD uses: 950, 1.0K, 12.4K, 3.1M, 2.5B ... 4.2Qi.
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

-- The pen that earns the most: a new slot list (critter ids, 0 = empty) as long as `pen`, holding
-- the highest earners of `critters`, and whether it differs from `pen`. Ties keep the critter
-- that's already in the pen, then the newest. A critter that stays keeps its slot, so it isn't
-- rebuilt; the new ones take the freed slots, best first.
function Income.bestPen(critters: { CritterLike & { id: number } }, pen: { number }): ({ number }, boolean)
	local inPen: { [number]: boolean } = {}
	for _, id in pen do
		inPen[id] = true
	end
	local ranked = {}
	for _, critter in critters do
		table.insert(ranked, { id = critter.id, income = Income.perSecond(critter) })
	end
	table.sort(ranked, function(a, b)
		if a.income ~= b.income then
			return a.income > b.income
		end
		local pa, pb = inPen[a.id] == true, inPen[b.id] == true
		if pa ~= pb then
			return pa
		end
		return a.id > b.id
	end)
	local stays: { [number]: boolean } = {}
	local incoming: { number } = {}
	for i = 1, math.min(#pen, #ranked) do
		local id = ranked[i].id
		if inPen[id] then
			stays[id] = true
		else
			table.insert(incoming, id)
		end
	end
	local slots: { number } = {}
	local changed = false
	local nextIn = 1
	for i, id in pen do
		if stays[id] then
			slots[i] = id
		else
			slots[i] = incoming[nextIn] or 0
			nextIn += 1
			changed = changed or slots[i] ~= id
		end
	end
	return slots, changed
end

-- Thousand, million, billion, trillion, quadrillion, quintillion, sextillion, septillion,
-- octillion, nonillion, decillion. Past the last, scientific notation.
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 950 -> "950", 1.5 -> "1.5", 1081 -> "1.0K", 12400 -> "12.4K", 3100000 -> "3.1M", 4.2e18 -> "4.2Qi".
function Income.format(n: number): string
	if n ~= n or n == math.huge then
		return "∞"
	end
	if n < 1000 then
		if n == math.floor(n) then
			return tostring(n)
		end
		return (string.format("%.1f", n):gsub("%.0$", ""))
	end
	if n >= 1e36 then
		return (string.format("%.1e", n):gsub("e%+", "e"))
	end
	local i = 0
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	-- Always one decimal (Connor, 2026-12-14), cut down rather than rounded so it never shows
	-- more than you have: 1081 -> 1.0K, 999999 -> 999.9K.
	return string.format("%.1f", math.floor(n * 10 + 1e-9) / 10) .. SUFFIXES[i]
end

return Income
