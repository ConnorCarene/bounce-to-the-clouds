--[[
	Islands: the big sky islands as data (docs/sky-islands-layer1.md). One main island per zone, each
	at least 500 studs across; the obby stages in Layouts join them. IslandBuilder (server,
	Studio-only) builds the terrain and props from this table, and GrayboxBuilder reads the hiding
	spots and the island outlines for the gameplay pieces (spawn markers, hiding spots, route zones,
	checkpoint volumes).

	Coordinates here are LOCAL to the island: studs from its center, x east, z south (north is -z).
	Where each island sits is the course's business: Layouts.Layer<n>.islandCenters gives each
	island's center, with y = its meadow height (`top`). Islands.placed() turns an island into world
	coordinates; the builders only ever use that.

	Per island:
	  lobes       { x, z, r }: circles that together make the island's outline. The first is the
	              main body (radius 250); the rest are bumps that break up its rim. A lobe's
	              underside tapers into rock spires `depth` below the top.
	  hills       { x, z, r, h }: grassy rises on top (stepped cylinders, so they stay inside the
	              island and never poke out of its sides).
	  ponds       { x, z, r }: water set into the meadow. `fall` sends a stream toward { x, z } out
	              to the rim and a waterfall from there down into the cloud sea.
	  paths       polylines of { x, z } (stone pavers), joining the landing, gates and landmarks.
	  steps       { from, to, rise }: stone steps up a hill, `rise` studs over the meadow at the top.
	  trees       hand-placed trees { x, z, size, kind, y? } kind = "round" | "hero" | "pine"; y is
	              studs over the meadow (for a tree on a hill top).
	  groves      { x, z, r, n, kind? }: n trees scattered within r (kind "pine", "round" or "mixed").
	  orchards    { x, z, rows, cols, spacing }: a grid of round fruit trees.
	  scatterTrees  how many lone trees to scatter over the open meadow.
	  buildings   { kind, x, z, rot (degrees: 0 faces north, 90 west, 180 south, 270 east), y?, scale? }:
	              "cottage", "barn", "windmill", "gazebo", "well".
	  crops       { x, z, w, d, rows }: fields of wheat.
	  haystacks   { x, z }.
	  shrubFields { x, z, r, n }: meadows of cloud shrubs, the white puff clusters the disguised
	              critters blend into. Every hiding spot also gets two or three shrubs of its own.
	  flowers     { x, z, r, n }: a patch of n daisies within r. `scatterFlowers` more random patches.
	  hideSpots   { x, z, note }: where this island's critters can hide. Each spawn marker hops to a
	              random free spot whenever it rolls a new critter. Each is on flat meadow (off every
	              hill) with ~10 studs of open floor around it for the decoy clouds.
	  spawns      how many critters hide on the island at once (the zone's spawn count).
	  featureSlots { name, x, z, y?, note }: empty anchors where later features go (mini-obbies,
	              secrets, an NPC). IslandBuilder puts an invisible part there; nothing uses it yet.

	Keep the course's spots on the rim clear (the stage terraces, gates and bridge landings that
	Layouts puts there): the notes on each island say where they are.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layouts = require(ReplicatedStorage.Shared.Layouts)

local Islands = {}

Islands.Layer1 = {
	-- Daisy island (Loop): a meadow village round a big hill with the giant tree on top.
	-- Course spots on the rim: the Loop's terrace (21, 252) south; the fast drop's gate (100, 232)
	-- and the safe path (160, 192) south-east; the Spur's gate (252, 0) east; the bridge down from
	-- Windmill lands at (228, 60).
	Daisy = {
		zone = "Loop",
		title = "Daisy Loop",
		depth = 18, -- keeps the spires above the cloud sea's floor (the island is only 24 up)
		lobes = {
			{ 0, 0, 250 },
			{ -190, -160, 90 },
			{ 40, -250, 70 },
			{ -260, 40, 70 },
			{ -150, 200, 60 },
		},
		hills = {
			{ 0, -20, 80, 16 }, -- the big tree's hill
			{ -150, -80, 40, 6 },
			{ 120, -150, 45, 8 },
			{ -60, -190, 35, 5 },
		},
		ponds = {
			{ -180, 60, 28, fall = { -330, 60 } },
			{ 160, -40, 18, fall = { 300, -140 } },
		},
		paths = {
			-- the Loop's terrace up to the village green, then on to the big hill
			{ { 21, 244 }, { 30, 196 }, { 40, 160 }, { 20, 90 }, { 0, 62 } },
			-- the east road: green to the Spur's gate
			{ { 40, 160 }, { 110, 120 }, { 180, 60 }, { 230, 10 }, { 247, 0 } },
			-- off the east road to the fast drop and the safe path
			{ { 110, 120 }, { 120, 180 }, { 100, 226 } },
			{ { 120, 180 }, { 160, 186 } },
			-- the west road to the pond
			{ { 20, 90 }, { -80, 80 }, { -145, 66 } },
			-- the ring road round the big hill
			{
				{ -80, 80 },
				{ -140, -40 },
				{ -110, -140 },
				{ -20, -150 },
				{ 60, -200 },
				{ 140, -110 },
				{ 200, -30 },
				{ 180, 60 },
			},
			-- the Windmill bridge's landing
			{ { 224, 60 }, { 180, 60 } },
		},
		steps = {
			{ from = { 0, 62 }, to = { 0, -8 }, rise = 16 },
		},
		trees = {
			{ 0, -20, 3, kind = "hero", y = 16 },
		},
		groves = {
			{ -170, -150, 60, 16, kind = "mixed" },
			{ 40, -235, 40, 8 },
			{ -225, -10, 30, 6 },
			{ 200, -110, 35, 8 },
			{ -130, 190, 35, 7 },
		},
		scatterTrees = 30,
		buildings = {
			{ kind = "well", x = 40, z = 160 },
			{ kind = "cottage", x = 8, z = 160, rot = 270 },
			{ kind = "cottage", x = 72, z = 160, rot = 90 },
			{ kind = "cottage", x = 40, z = 128, rot = 180, scale = 1.2 },
			{ kind = "cottage", x = 14, z = 190, rot = 315, scale = 0.9 },
			{ kind = "cottage", x = 68, z = 128, rot = 135, scale = 0.9 },
			{ kind = "cottage", x = -40, z = 110, rot = 270, scale = 0.8 },
			{ kind = "gazebo", x = -150, z = -80, y = 6, scale = 0.8 },
		},
		shrubFields = {
			{ -60, -110, 30, 12 }, -- the cloud meadow north-west of the hill
			{ 150, 60, 20, 6 },
			{ -120, 150, 20, 6 },
		},
		flowers = {
			{ 40, 160, 22, 30 },
			{ -100, 40, 20, 18 },
			{ 100, -60, 20, 18 },
		},
		scatterFlowers = 24,
		hideSpots = {
			{ -40, 200, note = "south-west edge of the village" },
			{ 90, 195, note = "by the fast-drop road" },
			{ -110, 115, note = "on the west road" },
			{ -200, 120, note = "south-west meadow" },
			{ -210, -40, note = "west grove's edge" },
			{ -100, -160, note = "north-west, past the cloud meadow" },
			{ -60, -120, note = "in the cloud meadow" },
			{ 0, -150, note = "north of the big hill" },
			{ 60, -215, note = "north rim" },
			{ 170, -90, note = "north-east meadow" },
			{ 205, 95, note = "where the Windmill bridge lands" },
			{ 150, 30, note = "east road" },
			{ -120, 20, note = "west of the big hill" },
			{ 105, 0, note = "east foot of the big hill" },
		},
		spawns = 3,
		featureSlots = {
			{
				name = "HeroTreeClimb",
				x = 0,
				z = -20,
				y = 16,
				note = "climb the giant tree's branches: a short mini-obby to a lookout",
			},
			{ name = "CloudMeadowHop", x = -60, z = -120, note = "puff-to-puff hopping over the cloud meadow" },
			{ name = "VillageNPC", x = 40, z = 150, note = "a villager who explains the hunt" },
			{
				name = "UndersideLedges",
				x = -230,
				z = -100,
				y = -10,
				note = "ledges round the underside: a secret nook",
			},
			{ name = "NorthLookout", x = 40, z = -280, note = "a rock lookout on the north point" },
		},
	},

	-- Windmill island (Spur): farmland, a big windmill on its hill, a barnyard, an orchard and a
	-- patchwork of wheat fields. Course spots on the rim: the Spur's terrace (-253, 0) west; the
	-- bridge down to Daisy starts at (-233, 60); the Summit's gate (0, -252) north; the bridge down
	-- from Hilltop lands at (60, -235).
	Windmill = {
		zone = "Spur",
		title = "Windmill Spur",
		depth = 110,
		lobes = {
			{ 0, 0, 250 },
			{ 250, 40, 90 },
			{ 150, 200, 80 },
			{ -60, 250, 70 },
			{ 200, -170, 60 },
		},
		hills = {
			{ 40, -20, 70, 14 }, -- windmill hill
			{ -140, 140, 40, 6 },
			{ 180, -60, 35, 5 },
		},
		ponds = {
			{ 200, -5, 22, fall = { 360, 30 } },
			{ -150, 60, 14 },
		},
		paths = {
			-- the Spur's terrace to the barnyard and the windmill hill
			{ { -240, 0 }, { -160, 10 }, { -90, 20 }, { -30, -20 } },
			-- north to the Summit's gate
			{ { -90, 20 }, { -40, -110 }, { -10, -200 }, { 0, -246 } },
			-- out to the fields
			{ { -30, -20 }, { -20, 60 }, { 40, 82 }, { 112, 140 }, { 200, 140 } },
			-- the bridge down to Daisy
			{ { -160, 10 }, { -200, 55 }, { -226, 60 } },
			-- the Hilltop bridge's landing
			{ { 60, -228 }, { 30, -180 }, { -10, -200 } },
			-- the ring road east
			{ { 200, 140 }, { 240, 60 }, { 230, -60 }, { 130, -150 }, { 30, -180 } },
		},
		steps = {
			{ from = { -30, -20 }, to = { 14, -20 }, rise = 14 },
		},
		buildings = {
			{ kind = "windmill", x = 40, z = -20, y = 14, rot = 90, scale = 2.5 },
			{ kind = "barn", x = -90, z = -40, rot = 90, scale = 1.5 },
			{ kind = "cottage", x = -60, z = -85, rot = 180, scale = 1.2 },
			{ kind = "cottage", x = -135, z = -60, rot = 270 },
			{ kind = "well", x = -110, z = 10 },
		},
		crops = {
			{ x = 80, z = 110, w = 48, d = 34, rows = 8 },
			{ x = 140, z = 110, w = 36, d = 40, rows = 9 },
			{ x = 80, z = 165, w = 48, d = 34, rows = 8 },
			{ x = 140, z = 170, w = 36, d = 36, rows = 8 },
		},
		haystacks = {
			{ -110, -12 },
			{ -68, -8 },
			{ -122, -32 },
			{ 112, 140 },
			{ 170, 140 },
			{ 112, 84 },
		},
		orchards = {
			{ x = -80, z = -170, rows = 4, cols = 6, spacing = 18 },
		},
		groves = {
			{ 200, -150, 40, 8 },
			{ -80, 230, 40, 8 },
			{ 260, 60, 40, 8, kind = "mixed" },
		},
		scatterTrees = 22,
		shrubFields = {
			{ -190, -60, 24, 9 },
			{ 230, 120, 20, 6 },
		},
		flowers = {
			{ -170, 110, 20, 16 },
			{ 20, 120, 16, 12 },
		},
		scatterFlowers = 20,
		hideSpots = {
			{ -200, -30, note = "by the landing terrace" },
			{ -170, 90, note = "west meadow by the duck pond" },
			{ -60, 150, note = "south meadow" },
			{ 20, 125, note = "beside the first field" },
			{ 110, 215, note = "south of the fields" },
			{ 200, 100, note = "east of the fields" },
			{ 240, -20, note = "past the pond" },
			{ 150, -140, note = "north-east" },
			{ 60, -160, note = "north of the windmill hill" },
			{ 10, -110, note = "between the orchard and the windmill" },
			{ -170, -130, note = "west of the orchard" },
			{ -55, -50, note = "behind the barn" },
			{ -120, 40, note = "farmyard" },
			{ 90, 60, note = "below the windmill hill" },
		},
		spawns = 3,
		featureSlots = {
			{
				name = "WindmillBladesRide",
				x = 40,
				z = -20,
				y = 60,
				note = "ride or hop the windmill's turning blades",
			},
			{ name = "BarnLoft", x = -90, z = -40, y = 14, note = "a loft parkour inside the barn" },
			{ name = "HayBaleHop", x = 110, z = 140, note = "a hay-bale hop across the fields" },
			{ name = "OrchardMaze", x = -80, z = -170, note = "a hedge maze or fruit hunt in the orchard" },
			{ name = "WaterfallCave", x = 300, z = 20, y = -10, note = "a nook behind the waterfall" },
		},
	},

	-- Hilltop island (Summit): the top of the layer. A tall summit hill with a pavilion on it, a
	-- lake, twin waterfalls off the north point and pine woods. Course spots on the rim: the
	-- Summit's terrace (0, 253) south; the bridge down to Windmill starts at (60, 235).
	Hilltop = {
		zone = "Summit",
		title = "Hilltop Summit",
		depth = 130,
		lobes = {
			{ 0, 0, 250 },
			{ 0, -260, 90 },
			{ -200, -150, 80 },
			{ 190, -170, 70 },
			{ -260, 60, 70 },
			{ 250, 80, 70 },
		},
		hills = {
			{ 0, -40, 100, 24 }, -- the summit hill, pavilion on top
			{ -170, 120, 40, 8 },
			{ 120, -60, 40, 6 },
		},
		ponds = {
			{ 110, 110, 40, fall = { 260, 230 } }, -- the lake
			{ -60, -235, 22, fall = { -60, -400 } }, -- twin falls off the north point
			{ 60, -235, 20, fall = { 80, -400 } },
		},
		paths = {
			-- the Summit's terrace to the summit steps
			{ { 0, 245 }, { 0, 150 }, { 0, 64 } },
			-- the ring road
			{
				{ 0, 150 },
				{ 70, 165 },
				{ 160, 160 },
				{ 200, 60 },
				{ 180, -100 },
				{ 60, -175 },
				{ -60, -175 },
				{ -170, -90 },
				{ -200, 40 },
				{ -120, 150 },
				{ 0, 150 },
			},
			-- the bridge down to Windmill
			{ { 0, 200 }, { 55, 228 } },
		},
		steps = {
			{ from = { 0, 62 }, to = { 0, -22 }, rise = 24 },
		},
		trees = {},
		groves = {
			{ -180, -20, 70, 22, kind = "pine" },
			{ -190, -160, 50, 12, kind = "pine" },
			{ 200, -170, 40, 8, kind = "pine" },
			{ -250, 70, 40, 7, kind = "mixed" },
			{ 120, 200, 30, 5 },
		},
		scatterTrees = 24,
		buildings = {
			{ kind = "gazebo", x = 0, z = -40, y = 24, scale = 2 },
			{ kind = "cottage", x = -120, z = 175, rot = 135 },
			{ kind = "cottage", x = 210, z = 30, rot = 90, scale = 0.9 },
		},
		shrubFields = {
			{ -40, 180, 22, 8 },
			{ 150, -150, 22, 7 },
		},
		flowers = {
			{ 60, 190, 20, 14 },
			{ -130, 40, 20, 14 },
			{ 0, -190, 18, 12 },
		},
		scatterFlowers = 18,
		hideSpots = {
			{ -60, 200, note = "by the landing" },
			{ 60, 185, note = "between the landing and the lake" },
			{ 170, 40, note = "east of the lake" },
			{ 225, -20, note = "east rim" },
			{ 100, -150, note = "north-east" },
			{ 0, -190, note = "between the twin falls" },
			{ -120, -130, note = "edge of the north-west pines" },
			{ -200, -60, note = "a clearing in the west pines" },
			{ -130, 40, note = "west meadow" },
			{ -95, 140, note = "by the old cottage" },
			{ 120, 0, note = "between the hills" },
			{ -30, 110, note = "south foot of the summit" },
			{ 235, 90, note = "east point" },
			{ 165, -165, note = "north-east point" },
		},
		spawns = 3,
		featureSlots = {
			{
				name = "PavilionRoof",
				x = 0,
				z = -40,
				y = 50,
				note = "a jump to the pavilion roof for a rare-spawn perch",
			},
			{ name = "CliffSteps", x = -320, z = 60, y = -8, note = "hidden stepping stones down the west cliff" },
			{ name = "LakeIsland", x = 110, z = 110, note = "stepping stones across the lake" },
			{ name = "TwinFallsCave", x = 0, z = -300, y = -12, note = "a cave between the twin falls" },
			{ name = "PineWoodsObby", x = -180, z = -20, note = "a log-and-stump run through the pines" },
		},
	},
}

-- The islands of a layer in zone order (Loop, Spur, Summit).
Islands.Order = { Layer1 = { "Daisy", "Windmill", "Hilltop" } }

local function moved(point, cx: number, cz: number)
	local copy = table.clone(point)
	copy[1] += cx
	copy[2] += cz
	return copy
end

local function movedSpec(spec, cx: number, cz: number, top: number)
	local copy = table.clone(spec)
	copy.x += cx
	copy.z += cz
	if copy.y then
		copy.y += top
	end
	return copy
end

-- An island in world coordinates: every x, z moved by its center from Layouts, `top` set, and the
-- `y` fields (studs over the meadow) made absolute. Steps get absolute `bottom` and `top`.
function Islands.placed(layerKey: string, name: string)
	local island = Islands[layerKey][name]
	assert(island, "no island " .. tostring(name))
	local center = Layouts[layerKey].islandCenters[name]
	local cx, cz, top = center.X, center.Z, center.Y
	local out = table.clone(island)
	out.name = name
	out.center = center
	out.top = top
	local function list(key, fn)
		if island[key] then
			local result = {}
			for i, item in island[key] do
				result[i] = fn(item)
			end
			out[key] = result
		end
	end
	local function point(item)
		local copy = moved(item, cx, cz)
		if copy.y then
			copy.y += top
		end
		if copy.fall then
			copy.fall = moved(copy.fall, cx, cz)
		end
		return copy
	end
	local function spec(item)
		return movedSpec(item, cx, cz, top)
	end
	for _, key in { "lobes", "hills", "ponds", "trees", "groves", "shrubFields", "flowers", "hideSpots", "haystacks" } do
		list(key, point)
	end
	for _, key in { "buildings", "crops", "orchards", "featureSlots" } do
		list(key, spec)
	end
	list("paths", function(line)
		local result = {}
		for i, p in line do
			result[i] = moved(p, cx, cz)
		end
		return result
	end)
	list("steps", function(s)
		return {
			from = moved(s.from, cx, cz),
			to = moved(s.to, cx, cz),
			bottom = top,
			top = top + s.rise,
		}
	end)
	return out
end

return Islands
