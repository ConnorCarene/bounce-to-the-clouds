--[[
	Species: every critter species, by floor (layer), with its rarity and family. The critter
	index (IndexService on the server, CritterIndex on the client) is built from this list.

	Each layer has 8 species (5 Common, then Uncommon, Rare, Epic), all from the layer's home
	family: Cloud on Meadow Hills, Kite on Kite Cliffs, Drizzle on Rainbow Rafters, Thunder on Thunder Shelf. All have models (Workspace.CritterShowcase).
	Spawns roll any species on their layer's list, by rarity (CritterRoll.pickSpecies). Mark one
	comingSoon to keep it out of the sky (the index shows "Not in the sky yet" until found).

	reward: what claiming a complete floor in the index gives (IndexService).
]]

local Species = {}

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Secret"

export type SpeciesInfo = {
	name: string,
	rarity: Rarity,
	family: string,
	comingSoon: boolean?, -- never spawns yet
}

export type Floor = {
	layer: number,
	name: string,
	family: string, -- the floor's home family
	species: { SpeciesInfo },
	reward: { coins: number },
}

-- Rarities, commonest first. color is the index card's background.
Species.RARITIES = {
	{ name = "Common", color = Color3.fromRGB(88, 196, 92) },
	{ name = "Uncommon", color = Color3.fromRGB(56, 140, 235) },
	{ name = "Rare", color = Color3.fromRGB(160, 82, 230) },
	{ name = "Epic", color = Color3.fromRGB(245, 150, 40) },
	{ name = "Legendary", color = Color3.fromRGB(245, 205, 50) },
	{ name = "Secret", color = Color3.fromRGB(235, 70, 120) },
}

Species.FLOORS = {
	{
		layer = 1,
		name = "Meadow Hills",
		family = "Cloud",
		species = {
			{ name = "Puff", rarity = "Common", family = "Cloud" },
			{ name = "Drifflet", rarity = "Common", family = "Cloud" },
			{ name = "Fluffkin", rarity = "Common", family = "Cloud" },
			{ name = "Cloudapillar", rarity = "Common", family = "Cloud" },
			{ name = "Moomulus", rarity = "Common", family = "Cloud" },
			{ name = "Nimbee", rarity = "Uncommon", family = "Cloud" },
			{ name = "Alpuffa", rarity = "Rare", family = "Cloud" },
			{ name = "Billowhale", rarity = "Epic", family = "Cloud" },
		},
		reward = { coins = 500 },
	},
	{
		layer = 2,
		name = "Kite Cliffs",
		family = "Kite",
		species = {
			{ name = "Flitwing", rarity = "Common", family = "Kite" },
			{ name = "Ribboneel", rarity = "Common", family = "Kite" },
			{ name = "Diamondback", rarity = "Common", family = "Kite" },
			{ name = "Dachsock", rarity = "Common", family = "Kite" },
			{ name = "Skirrel", rarity = "Common", family = "Kite" },
			{ name = "Deltaray", rarity = "Uncommon", family = "Kite" },
			{ name = "Frillow", rarity = "Rare", family = "Kite" },
			{ name = "Drakite", rarity = "Epic", family = "Kite" },
		},
		reward = { coins = 25_000 }, -- x50 per floor, like income (Config.Economy)
	},
	{
		layer = 3,
		name = "Rainbow Rafters",
		family = "Drizzle",
		species = {
			{ name = "Puddlehop", rarity = "Common", family = "Drizzle" },
			{ name = "Dripsnail", rarity = "Common", family = "Drizzle" },
			{ name = "Prismole", rarity = "Common", family = "Drizzle" },
			{ name = "Wellyduck", rarity = "Common", family = "Drizzle" },
			{ name = "Drizzolotl", rarity = "Common", family = "Drizzle" },
			{ name = "Brollyfish", rarity = "Uncommon", family = "Drizzle" },
			{ name = "Raincoon", rarity = "Rare", family = "Drizzle" },
			{ name = "Drizzlesaur", rarity = "Epic", family = "Drizzle" },
		},
		reward = { coins = 1_250_000 },
	},
	{
		layer = 4,
		name = "Thunder Shelf",
		family = "Thunder",
		species = {
			{ name = "Boomlet", rarity = "Common", family = "Thunder" },
			{ name = "Zaprat", rarity = "Common", family = "Thunder" },
			{ name = "Sparkram", rarity = "Common", family = "Thunder" },
			{ name = "Wattbat", rarity = "Common", family = "Thunder" },
			{ name = "Ohmster", rarity = "Common", family = "Thunder" },
			{ name = "Zebolt", rarity = "Uncommon", family = "Thunder" },
			{ name = "Boomceros", rarity = "Rare", family = "Thunder" },
			{ name = "Dynamoose", rarity = "Epic", family = "Thunder" },
		},
		reward = { coins = 62_500_000 },
	},
} :: { Floor }

-- Critter families (design-plan.md §4 "Critter roster"). The index shows a family as a small
-- labelled badge, never as a colour, so it can't be confused with rarity.
Species.FAMILIES = {
	Cloud = { label = "Cloud", badge = Color3.fromRGB(235, 245, 255), ink = Color3.fromRGB(60, 110, 170) },
	Kite = { label = "Kite", badge = Color3.fromRGB(255, 236, 200), ink = Color3.fromRGB(190, 90, 40) },
	Drizzle = { label = "Drizzle", badge = Color3.fromRGB(212, 238, 246), ink = Color3.fromRGB(56, 104, 150) },
	Thunder = { label = "Thunder", badge = Color3.fromRGB(222, 212, 240), ink = Color3.fromRGB(88, 66, 140) },
}

-- species name -> { info, floor }
local byName: { [string]: { info: SpeciesInfo, floor: Floor } } = {}
for _, floor in Species.FLOORS do
	for _, info in floor.species do
		byName[info.name] = { info = info, floor = floor }
	end
end

function Species.get(name: string): (SpeciesInfo?, Floor?)
	local entry = byName[name]
	if entry then
		return entry.info, entry.floor
	end
	return nil, nil
end

function Species.floor(layer: number): Floor?
	for _, floor in Species.FLOORS do
		if floor.layer == layer then
			return floor
		end
	end
	return nil
end

function Species.rarityColor(rarity: string): Color3
	for _, r in Species.RARITIES do
		if r.name == rarity then
			return r.color
		end
	end
	return Species.RARITIES[1].color
end

function Species.total(): number
	local n = 0
	for _, floor in Species.FLOORS do
		n += #floor.species
	end
	return n
end

return Species
