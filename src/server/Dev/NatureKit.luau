--[[
	NatureKit: places pieces from Connor's Claude Design nature kit (trees, bushes, flowers, rocks,
	clouds; art/environment/nature-kit/, 73 GLBs) from the templates in ServerStorage.NatureKit.

	Each template is a Model named after its piece (Nat_TreeRound_M, Nat_Boulder_B...), recoloured
	from the mesh names, with its pivot at the kit's origin: the ground point under the trunk or the
	middle, base at y 0 sinking to -0.5 (LilyPads: the water surface; CliffChunk: the grass line).
	The piece's front is the pivot's LookVector. Each MeshPart carries attributes `Part` (Trunk,
	Crown...) and `ColorName`. Trunks, logs, stumps, rocks and bed borders collide; leaves, flowers,
	grass and outline shells don't.

	Studio-only developer tool, used by IslandBuilder and HubDecor.
]]

local ServerStorage = game:GetService("ServerStorage")

local NatureKit = {}

-- Heights (studs, at scale 1) from the kit's sizes.csv, used to pick the variant nearest a wanted
-- height before scaling.
local HEIGHTS = {
	Nat_TreeRound_S = 14.3,
	Nat_TreeRound_M = 20.6,
	Nat_TreeRound_L = 26.5,
	Nat_TreeCone_S = 16.7,
	Nat_TreeCone_M = 22.7,
	Nat_TreeCone_L = 30.7,
	Nat_TreeBlossom_A = 16.5,
	Nat_TreeBlossom_B = 19.1,
	Nat_TreeBlossom_C = 22.5,
	Nat_TreeFruit_A = 15.3,
	Nat_TreeFruit_B = 17.4,
	Nat_TreeFruit_C = 19.1,
	Nat_TreeLandmark_A = 40.8,
}

local FAMILIES = {
	round = { "Nat_TreeRound_S", "Nat_TreeRound_M", "Nat_TreeRound_L" },
	pine = { "Nat_TreeCone_S", "Nat_TreeCone_M", "Nat_TreeCone_L" },
	blossom = { "Nat_TreeBlossom_A", "Nat_TreeBlossom_B", "Nat_TreeBlossom_C" },
	fruit = { "Nat_TreeFruit_A", "Nat_TreeFruit_B", "Nat_TreeFruit_C" },
}

NatureKit.BUSHES =
	{ "Nat_BushRound_A", "Nat_BushRound_B", "Nat_BushRound_C", "Nat_BushBerry_A", "Nat_BushBerry_B", "Nat_BushBerry_C" }
NatureKit.DAISIES = { "Nat_DaisyClump_A", "Nat_DaisyClump_B", "Nat_DaisyClump_C" }
NatureKit.TULIPS = { "Nat_TulipClump_Pink", "Nat_TulipClump_Coral", "Nat_TulipClump_Lavender" }
NatureKit.SMALL_ROCKS = { "Nat_RockSmall_A", "Nat_RockSmall_B", "Nat_RockSmall_C", "Nat_RockMoss_A", "Nat_RockMoss_B" }
NatureKit.ROCKS = { "Nat_RockMedium_A", "Nat_RockMedium_B", "Nat_RockMedium_C", "Nat_RockMoss_B", "Nat_RockMoss_C" }
NatureKit.BOULDERS = { "Nat_Boulder_A", "Nat_Boulder_B", "Nat_Boulder_C" }
NatureKit.PEBBLES = { "Nat_Pebbles_A", "Nat_Pebbles_B", "Nat_Pebbles_C" }
NatureKit.GROUND_CLOUDS = { "Nat_CloudGround_A", "Nat_CloudGround_B", "Nat_CloudGround_C" }
NatureKit.REEDS = { "Nat_Reeds_A", "Nat_Reeds_B", "Nat_Reeds_C" }
NatureKit.LILIES = { "Nat_LilyPads_A", "Nat_LilyPads_B", "Nat_LilyPads_C" }
NatureKit.MUSHROOMS = { "Nat_MushroomRing_A", "Nat_MushroomRing_B", "Nat_MushroomRing_C" }
NatureKit.STUMPS = { "Nat_Stump_A", "Nat_Stump_B", "Nat_Stump_C" }
NatureKit.LOGS = { "Nat_Log_A", "Nat_Log_B", "Nat_Log_C" }
NatureKit.GRASS = { "Nat_GrassTuft_A", "Nat_GrassTuft_B", "Nat_GrassTuft_C" }

function NatureKit.available(): boolean
	return ServerStorage:FindFirstChild("NatureKit") ~= nil
end

function NatureKit.pick(list: { string }, rng: Random): string
	return list[rng:NextInteger(1, #list)]
end

-- A clone of `piece` scaled by `scale` round its origin, pivoted to `cf` (y = ground) and parented.
-- Returns nil if the kit isn't in the place.
function NatureKit.place(piece: string, cf: CFrame, parent: Instance, scale: number?): Model?
	local kit = ServerStorage:FindFirstChild("NatureKit")
	local template = kit and kit:FindFirstChild(piece)
	if not template then
		warn("NatureKit: missing " .. piece)
		return nil
	end
	local m = template:Clone() :: Model
	if scale and math.abs(scale - 1) > 1e-3 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- Ground CFrame at `position` with a random yaw.
function NatureKit.yawed(position: Vector3, rng: Random): CFrame
	return CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
end

-- A tree of `family` ("round", "pine", "blossom", "fruit") about `height` studs tall: the variant
-- nearest that height (with a little randomness), scaled to it.
function NatureKit.tree(family: string, position: Vector3, height: number, parent: Instance, rng: Random): Model?
	local list = FAMILIES[family] or FAMILIES.round
	local best, bestDiff = list[1], math.huge
	for _, piece in list do
		local diff = math.abs(math.log(HEIGHTS[piece] / height)) + rng:NextNumber(0, 0.15)
		if diff < bestDiff then
			best, bestDiff = piece, diff
		end
	end
	local m = NatureKit.place(best, NatureKit.yawed(position, rng), parent, height / HEIGHTS[best])
	if m then
		m.Name = "Tree"
	end
	return m
end

function NatureKit.landmark(position: Vector3, height: number, parent: Instance, rng: Random): Model?
	local m = NatureKit.place(
		"Nat_TreeLandmark_A",
		NatureKit.yawed(position, rng),
		parent,
		height / HEIGHTS.Nat_TreeLandmark_A
	)
	if m then
		m.Name = "HeroTree"
	end
	return m
end

-- A patch of flower clumps (daisies, with some tulips) scattered within `radius` of `center`.
-- `groundAt(x, z)` gives the ground height; `scale` sizes the clumps (default 1, about 2 studs).
-- Returns the number placed.
function NatureKit.flowerPatch(
	center: Vector3,
	radius: number,
	count: number,
	parent: Instance,
	rng: Random,
	groundAt: (number, number) -> number,
	tulipShare: number?,
	scale: number?
): number
	local placed = 0
	local tulip = NatureKit.pick(NatureKit.TULIPS, rng)
	for _ = 1, count do
		local a = rng:NextNumber(0, 2 * math.pi)
		local r = math.sqrt(rng:NextNumber()) * radius
		local x, z = center.X + math.cos(a) * r, center.Z + math.sin(a) * r
		local piece = if rng:NextNumber() < (tulipShare or 0.25) then tulip else NatureKit.pick(NatureKit.DAISIES, rng)
		if
			NatureKit.place(
				piece,
				NatureKit.yawed(Vector3.new(x, groundAt(x, z), z), rng),
				parent,
				rng:NextNumber(0.9, 1.2) * (scale or 1)
			)
		then
			placed += 1
		end
	end
	return placed
end

return NatureKit
