--[[
	CritterRoll: what a caught critter turns out to be, and how its disguise hints at it.

	Every critter hiding at a spawn is rolled when it appears (server only, see HuntService):
	  size      1..8, an index into CritterRoll.SIZES (Tiny .. Titanic)
	  mutation  nil or a key of CritterRoll.MUTATIONS
	  bucket    the rough size the disguise cloud shows: "small", "medium" or "large"
	  surprise  true if the real size is one tier above the bucket ("bigger than it looked!")

	The odds live in Config.Hunt so they can be tuned (and published) in one place. This module
	also holds the look of each size and mutation, so the server's carried critter and the client's
	reveal agree.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MutationTextures = require(ReplicatedStorage.Shared.MutationTextures)
local Species = require(ReplicatedStorage.Shared.Species)

local CritterRoll = {}

export type Roll = {
	species: string,
	size: number,
	mutation: string?,
	bucket: string,
	surprise: boolean,
}

-- Size tiers, smallest first. scale is applied with Model:ScaleTo.
CritterRoll.SIZES = {
	{ name = "Tiny", scale = 0.6 },
	{ name = "Small", scale = 0.8 },
	{ name = "Big", scale = 1.0 },
	{ name = "Huge", scale = 2.5 }, -- 7 studs, taller than an avatar
	{ name = "Giant", scale = 8.0 }, -- 23 studs: obnoxiously huge, on purpose
	-- Past Giant each size doubles (Connor, 2026-12-18: "obnoxiously big").
	{ name = "Massive", scale = 16.0 }, -- 46 studs
	{ name = "Colossal", scale = 32.0 }, -- 92 studs
	{ name = "Titanic", scale = 64.0 }, -- 184 studs: taller than most of the map
}

-- Mutations recolour the critter's slots (see art/puff/puff-variants.md). sparkle adds a
-- Sparkles effect in that colour; callout is the colour of the reveal text. Optional:
--   face       recolours eyes and mouth (Galaxy's navy eyes vanish on its dark body)
--   highlight  recolours the eye highlights
--   glow       { bright, dim }: Neon outline + light, pulsed by the client (MutationGlow)
-- A mutation with baked textures (MutationTextures) also gets them on top of the recolour.
CritterRoll.MUTATIONS = {
	Sunny = {
		palette = { Body = "FFE38A", Feet = "E0A43A", Outline = "C9932E", Blush = "FFB38A" },
		callout = "FFD23F",
	},
	Stormy = {
		palette = { Body = "B9C3D6", Feet = "56617A", Outline = "6F7C99", Blush = "C7B8E0" },
		callout = "8FA3C9",
	},
	Rainbow = {
		palette = { Body = "FFD6EC", Feet = "8FD3FF", Outline = "C9A3F0", Blush = "FFB38A" },
		callout = "FF7AC8",
		sparkle = "FFFFFF",
	},
	Galaxy = {
		palette = { Body = "4B3A8C", Feet = "1E1640", Outline = "2A2160", Blush = "D58BFF" },
		callout = "B98CFF",
		sparkle = "D9C8FF",
		face = "F3ECFF",
		highlight = "B98CFF",
		glow = { "B98CFF", "5A2CB8" },
	},
}

-- Which colour slot each part belongs to.
CritterRoll.SLOTS = {
	Puff_Body = "Body",
	Tuft_Nub = "Body",
	Tuft_Triple = "Body",
	Puff_FootL = "Feet",
	Puff_FootR = "Feet",
	Puff_Outline = "Outline",
	Puff_Outline_Triple = "Outline",
	Puff_Blush = "Blush",
}

local function weightedPick(rng: Random, weights: { number }): number
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	for i, w in weights do
		r -= w
		if r < 0 then
			return i
		end
	end
	return #weights
end

-- The buckets a size can be shown in honestly.
function CritterRoll.bucketsFor(size: number): { string }
	local list = {}
	for _, name in Config.Hunt.BucketOrder do
		local bucket = Config.Hunt.Buckets[name]
		if table.find(bucket.sizes, size) then
			table.insert(list, name)
		end
	end
	return list
end

-- A bucket whose largest size is exactly one below `size`, for a surprise reveal, or nil.
function CritterRoll.surpriseBucketFor(size: number): string?
	for _, name in Config.Hunt.BucketOrder do
		local sizes = Config.Hunt.Buckets[name].sizes
		if sizes[#sizes] == size - 1 then
			return name
		end
	end
	return nil
end

-- Rolls a critter. `luck` multiplies the mutation odds (skill ledges). `force` (Studio testing)
-- may set any of size, mutation, surprise. `sizeWeights` replaces Config.Hunt.SizeWeights (zones).
function CritterRoll.roll(
	rng: Random,
	species: string,
	luck: number?,
	force: { [string]: any }?,
	sizeWeights: { number }?
): Roll
	local hunt = Config.Hunt
	local size = weightedPick(rng, sizeWeights or hunt.SizeWeights)

	local mutation: string? = nil
	local r = rng:NextNumber()
	for _, entry in hunt.MutationOdds do
		local chance = entry.chance * (luck or 1)
		if r < chance then
			mutation = entry.name
			break
		end
		r -= chance
	end

	local surprise = rng:NextNumber() < hunt.SurpriseChance
	if force then
		size = force.size or size
		if force.mutation ~= nil then
			mutation = if force.mutation == "" then nil else force.mutation
		end
		if force.surprise ~= nil then
			surprise = force.surprise
		end
	end

	local bucket: string
	local surpriseBucket = surprise and CritterRoll.surpriseBucketFor(size)
	if surpriseBucket then
		bucket = surpriseBucket
	else
		surprise = false
		local honest = CritterRoll.bucketsFor(size)
		bucket = honest[rng:NextInteger(1, #honest)]
	end

	return { species = species, size = size, mutation = mutation, bucket = bucket, surprise = surprise }
end

-- The odds row for a zone name (Config.Hunt.Zones), the Loop's when the name is unknown or nil.
function CritterRoll.zoneOdds(zone: string?)
	local zones = Config.Hunt.Zones
	return zones[zone or "Loop"] or zones.Loop
end

-- Picks which of a layer's species a spawn gets, by the zone's Config.Hunt.RarityWeights (the
-- Loop's when the zone is unknown or nil). comingSoon species are left out. nil if the layer has
-- no species list.
function CritterRoll.pickSpecies(rng: Random, layer: number, zone: string?): string?
	local floor = Species.floor(layer)
	if not floor then
		return nil
	end
	local byRarity: { [string]: { string } } = {}
	for _, info in floor.species do
		if not info.comingSoon then
			byRarity[info.rarity] = byRarity[info.rarity] or {}
			table.insert(byRarity[info.rarity], info.name)
		end
	end
	local all = Config.Hunt.RarityWeights
	local odds = all[zone or "Loop"] or all.Loop
	local groups, weights = {}, {}
	for _, rarity in Species.RARITIES do
		local names, weight = byRarity[rarity.name], odds[rarity.name]
		if names and weight then
			table.insert(groups, names)
			table.insert(weights, weight)
		end
	end
	if #groups == 0 then
		return nil
	end
	local names = groups[weightedPick(rng, weights)]
	return names[rng:NextInteger(1, #names)]
end

-- The zone one step harder than `zone` (a stray's odds), or nil if `zone` is already the hardest.
function CritterRoll.zoneAbove(zone: string): string?
	local order = Config.Hunt.ZoneOrder
	local index = table.find(order, zone)
	return index and order[index + 1] or nil
end

-- Rolls a critter with a zone's odds. `extraLuck` multiplies the zone's mutation luck.
function CritterRoll.rollZone(
	rng: Random,
	species: string,
	zone: string?,
	force: { [string]: any }?,
	extraLuck: number?
): Roll
	local odds = CritterRoll.zoneOdds(zone)
	return CritterRoll.roll(rng, species, odds.MutationLuck * (extraLuck or 1), force, odds.SizeWeights)
end

-- "Giant Rainbow Puff", "Tiny Puff".
function CritterRoll.describe(roll: Roll): string
	local parts = { CritterRoll.SIZES[roll.size].name }
	if roll.mutation then
		table.insert(parts, roll.mutation)
	end
	table.insert(parts, roll.species)
	return table.concat(parts, " ")
end

-- A rare enough catch to call out to everyone nearby.
function CritterRoll.isRare(roll: Roll): boolean
	return roll.mutation ~= nil or roll.size >= Config.Hunt.RareSizeFrom or roll.surprise
end

-- Parts of the face keep their colours on every species, so the critter still has eyes.
local FACE_WORDS = {
	"eye",
	"pupil",
	"iris",
	"shine",
	"highlight",
	"gloss",
	"mouth",
	"brow",
	"lash",
	"tongue",
	"teeth",
	"tooth",
	"face",
}

-- The colour slot of a part on a species with no SLOTS entry (every critter but Puff so far),
-- guessed from its name: nil = leave it alone (the face), "Tint" = take the mutation's body hue
-- at the part's own brightness, so two-tone and banded critters keep their pattern.
local function guessSlot(name: string): string?
	local lower = string.lower(name)
	for _, word in FACE_WORDS do
		if string.find(lower, word, 1, true) then
			return nil
		end
	end
	if string.find(lower, "outline", 1, true) then
		return "Outline"
	elseif string.find(lower, "blush", 1, true) or string.find(lower, "cheek", 1, true) then
		return "Blush"
	end
	return "Tint"
end

local function tint(original: Color3, body: Color3): Color3
	local h, s, v = body:ToHSV()
	local _, _, ov = original:ToHSV()
	-- keep light parts light and dark parts dark, in the mutation's colour
	return Color3.fromHSV(h, s, math.clamp(v * (0.45 + 0.55 * ov), 0, 1))
end

-- Tag on models whose outline the client pulses (src/client/Critters/MutationGlow.luau).
CritterRoll.GLOW_TAG = "MutationGlow"

local function isFace(name: string): boolean
	local lower = string.lower(name)
	for _, word in FACE_WORDS do
		if string.find(lower, word, 1, true) then
			return true
		end
	end
	return false
end

-- Recolours a critter model for its mutation, puts on its baked textures (if any) and adds
-- sparkles and glow. No mutation leaves it as is. Puff's parts have exact slots (SLOTS); other
-- species are recoloured by guessSlot. Call it once per model.
function CritterRoll.applyMutation(model: Instance, mutation: string?)
	local look = mutation and CritterRoll.MUTATIONS[mutation]
	if not look or not mutation then
		return
	end
	local body = Color3.fromHex(look.palette.Body)
	local biggest: BasePart? = nil
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local slot = CritterRoll.SLOTS[part.Name] or guessSlot(part.Name)
		if slot == "Tint" then
			part.Color = tint(part.Color, body)
		elseif slot and look.palette[slot] then
			part.Color = Color3.fromHex(look.palette[slot])
		end
		if slot and (not biggest or part.Size.Magnitude > biggest.Size.Magnitude) then
			biggest = part
		end
		if look.face and isFace(part.Name) and not string.find(string.lower(part.Name), "tongue", 1, true) then
			local highlight = string.find(string.lower(part.Name), "highlight", 1, true)
			part.Color = Color3.fromHex(if highlight and look.highlight then look.highlight else look.face)
		end
		if look.glow and slot == "Outline" then
			part.Material = Enum.Material.Neon
			part.Color = Color3.fromHex(look.glow[1])
		end
	end
	if MutationTextures.hasTextures(mutation) then
		MutationTextures.apply(model, mutation)
	end
	local sparkleOn = model:FindFirstChild("Puff_Body", true) or biggest
	if look.sparkle and sparkleOn then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromHex(look.sparkle)
		sparkles.Parent = sparkleOn
	end
	if look.glow and sparkleOn and sparkleOn:IsA("BasePart") then
		local light = Instance.new("PointLight")
		light.Name = "MutationGlow"
		light.Color = Color3.fromHex(look.glow[1])
		light.Range = math.min(sparkleOn.Size.Magnitude * 1.2, 60)
		light.Brightness = 0.6
		light.Shadows = false
		light.Parent = sparkleOn
		model:SetAttribute("GlowBright", Color3.fromHex(look.glow[1]))
		model:SetAttribute("GlowDim", Color3.fromHex(look.glow[2]))
		model:AddTag(CritterRoll.GLOW_TAG)
	end
end

-- Turns a copy of a critter template into an inert decoration: no tags (so CritterMotion leaves it
-- alone), no collisions, no prompts.
function CritterRoll.makeInert(model: Model)
	for _, tag in model:GetTags() do
		model:RemoveTag(tag)
	end
	for _, d in model:GetDescendants() do
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		elseif d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
end

return CritterRoll
