--[[
	Species: every critter species, by floor (layer), with its rarity. The critter index
	(IndexService on the server, CritterIndex on the client) is built from this list.

	design-plan.md §4: each layer will have 6 species (3 Common, then Uncommon, Rare, Epic); at
	launch each has 3. Only Puff and Flitwing spawn so far. The others are placeholders
	(placeholder = true): they hold their slot in the index as ??? until their model and spawns
	exist. To make one real, give it a model in ReplicatedStorage.CritterModels and a spawn with
	its Species attribute, then drop the placeholder flag.

	reward: what claiming a complete floor in the index gives (IndexService). Coins have no use yet.
]]

local Species = {}

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Secret"

export type SpeciesInfo = {
	name: string,
	rarity: Rarity,
	placeholder: boolean?,
}

export type Floor = {
	layer: number,
	name: string,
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
		species = {
			{ name = "Puff", rarity = "Common" },
			{ name = "Dandelune", rarity = "Common", placeholder = true },
			{ name = "Bumbleburr", rarity = "Common", placeholder = true },
		},
		reward = { coins = 500 },
	},
	{
		layer = 2,
		name = "Kite Cliffs",
		species = {
			{ name = "Flitwing", rarity = "Common" },
			{ name = "Gustling", rarity = "Common", placeholder = true },
			{ name = "Kitetail", rarity = "Common", placeholder = true },
		},
		reward = { coins = 1500 },
	},
} :: { Floor }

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
