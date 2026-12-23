--[[
	RaftersLayout: the course geometry of layer 3, Rainbow Rafters (docs/layer3-rainbow-rafters.md).
	Layouts.Layer3 is this table; it has the same shape as Layouts.Layer2.

	The place: the attic of the sky, where rainbows are made, dyed and hung up to dry. A ring of
	meadow round a shallow mirror lake, a timber rain loft on its west side, and one colossal rainbow
	from the west shore to the east shore, right over the lake. The rainbow is the Summit: you climb
	its west haunch, walk its crown to the Cloud Loft, and slide home down a ribbon.

	  Shore    L        the ring and the lake (Loop critters hide here). The Sky Spring lands on its
	                    south edge, looking straight at the lake and the rainbow.
	  Terrace  L + 48   the dye terrace, west. The Loop ends on its lip.
	  Garden   L + 88   the prism garden, north-west. The Spur's rest pad is on its lip, on the far
	                    side of the rainbow; Spur critters hide here.
	  (Eaves)  L + 128  a timber deck in the rain loft's rafters, not an island: the Spur ends here.
	  Loft     L + 280  the Cloud Loft on the rainbow's crown. Summit critters hide here.

	New here: double jump unlocks on this layer (ObbyKit's Double bands), and prism bridges, beams of
	light that are only solid part of the time (Config.PrismBridge).

	Everything is in world studs; L is Config.World.Layers[3].baseY. North is -z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local L = Config.World.Layers[3].baseY
local TIERS = { Shore = L, Terrace = L + 48, Garden = L + 88, Loft = L + 280 }
local RING = 26 -- each tier's outline includes the tier above it grown by this much
local LIP_OVERLAP = 3

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local layout = {
	index = 3,
	folder = "Layer3_RainbowRafters",
	base = L,
	style = "float",
	species = "Puddlehop",
	skyName = "Rainbow Rafters",
	tiers = TIERS,
	tierOrder = { "Shore", "Terrace", "Garden", "Loft" },
	landing = { name = "LandingLedge", x = -18, z = -12, sx = 18, sz = 12, top = L },
	shortfallCloud = { x = -18, z = -16, sx = 40, sz = 40 },
	climb = {},
	spawnOffsets = {},
	boardTitle = "RAINBOW RAFTERS · 3 ZONES",
}
local landing = layout.landing

-- The lake: ankle deep. Its bed is 4 under the meadow (one terrain step), its surface 3.4 under.
layout.lake = { x = 0, z = -232, r = 108, bed = L - 4, surface = L - 3.4 }

-- The rainbow: a half ellipse in the plane z = ARC.z, feet on the west and east shores. `a` and `h`
-- are its outer half width and height, `band` the thickness of one colour, `depth` its width.
-- It is light (you jump through it) except for the crown between `walkFrom` and `walkTo`, whose top
-- you walk on. The crown is flattened onto the loft at its middle.
local ARC = { x = 0, z = -225, a = 205, h = 280, band = 3.6, bands = 7, depth = 8, walkFrom = -72, walkTo = 14 }
layout.arc = ARC

-- Height over L of the rainbow's top edge at x.
local function arcTop(x: number): number
	local u = math.clamp((x - ARC.x) / ARC.a, -1, 1)
	return ARC.h * math.sqrt(1 - u * u)
end

-- The Loop: along the south shore to the west, over the dye works, up to the terrace's lip. Mostly
-- Safe and Standard; three double jumps (the first one low over the grass, right after the landing)
-- and one prism bridge.
local loop = ObbyKit.course(landing, "Loop")
do
	local function j(name, dir, band, rise, size, gap, look, cross)
		return loop.jump(
			"Loop_" .. name,
			dir,
			band,
			rise,
			{ size = size, gap = gap, look = look, color = look, cross = cross }
		)
	end
	j("Vat01", "N", "Safe", 3, { 8, 8 }, 3.5, "vat")
	j("Vat02", "N", "DoubleSafe", 0, { 9, 9 }, 9, "vat")
	j("Plank03", "W", "Safe", 3, { 8, 6 }, 3.5, "plank")
	j("Spool04", "W", "DoubleSafe", 8, { 8, 8 }, 4, "spool")
	j("Plank05", "W", "Standard", 1, { 8, 6 }, 5.5, "plank")
	loop.prism("Loop_Prism06", "W", 13, "A")
	loop.walk("Loop_Plank07", "W", { size = { 8, 8 }, color = "plank", look = "plank" })
	j("Vat08", "N", "Standard", 2, { 8, 8 }, 5.5, "vat")
	j("Spool09", "W", "DoubleSafe", 7.5, { 8, 8 }, 5, "spool")
	j("Plank10", "W", "SprintSafe", 0, { 12, 6 }, 6.5, "plank")
	j("Plank11", "W", "SprintStandard", 0, { 8, 6 }, 8.5, "plank")
	j("Vat12", "N", "Safe", 2, { 8, 8 }, 3.5, "vat")
	j("Spool13", "W", "DoubleStandard", 5, { 8, 8 }, 9.5, "spool")
	j("Plank14", "W", "Standard", 1, { 6, 8 }, 5.5, "plank")
	loop.prism("Loop_Prism15", "W", 12, "B")
	loop.walk("Loop_Plank16", "W", { size = { 7, 8 }, color = "plank", look = "plank" })
	j("Plank17", "N", "Standard", 2.5, { 8, 6 }, 5.5, "plank")
	j("Vat18", "N", "DoubleSafe", 5, { 8, 8 }, 7, "vat")
	j("Vat19", "N", "Safe", 3.5, { 8, 8 }, 3.5, "vat")
end
local loopLedge =
	loop.ledge("Loop_Ledge", "N", "Safe", TIERS.Terrace - loop.last.top, { size = { 18, 12 }, gap = 3, color = "deck" })

-- The Spur: up through the rain loft's rafters. First half inside the south frame, round the great
-- prism; then through the rainbow to the rest pad on the garden's lip; second half in the north
-- frame, up to the Eaves.
local spur = ObbyKit.course(loopLedge, "Spur")
local function sj(name, dir, band, rise, size, gap, look, cross)
	return spur.jump(
		"Spur_" .. name,
		dir,
		band,
		rise,
		{ size = size, gap = gap, look = look, color = look, cross = cross }
	)
end
sj("Rafter01", "N", "Standard", 2, { 6, 6 }, 5.5, "rafter")
sj("Bucket02", "E", "DoubleStandard", 5, { 6, 6 }, 9.5, "bucket")
sj("Rafter03", "E", "Standard", 2, { 5, 7 }, 5.5, "rafter")
spur.prism("Spur_Prism04", "N", 13, "A")
spur.walk("Spur_Rafter05", "N", { size = { 5, 5 }, color = "rafter", look = "rafter" })
spur.prism("Spur_Prism06", "N", 13, "B")
spur.walk("Spur_Rafter07", "N", { size = { 7, 5 }, color = "rafter", look = "rafter" })
sj("Spool08", "N", "DoubleStandard", 6, { 6, 6 }, 8.5, "spool")
sj("Rafter09", "W", "DoubleStandard", 7, { 10, 5 }, 8, "rafter")
sj("Rafter10", "W", "SprintStandard", 0, { 8, 5 }, 7.5, "rafter")
sj("Bucket11", "W", "Standard", 3, { 6, 6 }, 5, "bucket")
sj("Rafter12", "N", "DoubleStandard", 5, { 6, 6 }, 8, "rafter")
sj("Rafter13", "N", "Standard", 2, { 6, 6 }, 5.5, "rafter")
sj("Spool14", "E", "DoubleSafe", 5, { 9, 10 }, 7, "spool", ARC.z + 11)
-- Straight through the rainbow.
local spurRest = spur.rest(
	"Spur_Rest",
	"N",
	"DoubleStandard",
	TIERS.Garden - spur.last.top,
	{ size = { 14, 10 }, gap = 11, color = "deck", nook = false, cross = -184 }
)
sj("Rafter15", "N", "Standard", 3, { 6, 6 }, 5, "rafter")
sj("Bucket16", "W", "DoubleStandard", 6, { 6, 6 }, 9, "bucket")
sj("Rafter17", "W", "DoubleSafe", 8, { 6, 8 }, 4, "rafter")
spur.prism("Spur_Prism18", "N", 13, "B")
spur.walk("Spur_Rafter19", "N", { size = { 6, 6 }, color = "rafter", look = "rafter" })
sj("Spool20", "E", "DoubleStandard", 7, { 7, 7 }, 8.5, "spool")
sj("Rafter21", "E", "SprintStandard", 0, { 10, 5 }, 7.5, "rafter")
sj("Bucket22", "E", "DoubleTight", 1, { 6, 6 }, 12, "bucket")
sj("Rafter23", "S", "Standard", 2.5, { 6, 6 }, 5.5, "rafter")
sj("Rafter24", "S", "DoubleStandard", 10, { 6, 6 }, 7, "rafter")
local spurLedge = spur.ledge(
	"Spur_Ledge",
	"W",
	"Standard",
	TIERS.Shore + 128 - spur.last.top,
	{ size = { 22, 18 }, gap = 5, color = "deck", cross = ARC.z - 14 }
)

-- The Summit: up the rainbow's west haunch, jumping through it from side to side (each crossing a
-- double jump), then onto the crown and along it to the loft. Pads sit SIDE either side of the
-- rainbow's plane and follow its top edge up.
local summit = ObbyKit.course(spurLedge, "Summit")
local summitRest
do
	local SIDE = 7
	local side = -1 -- -1 north of the rainbow (where the Eaves are), 1 south
	local n = 0
	local function add(kind, dir, band, rise, size, gap, look, cross)
		n += 1
		return summit.jump(
			string.format("Summit_%s%02d", kind, n),
			dir,
			band,
			rise,
			{ size = size, gap = gap, look = look, color = look, cross = cross }
		)
	end
	-- Along the rainbow on the side it's on.
	local function along(kind, band, rise, size, gap, look)
		return add(kind, "E", band, rise, size, gap, look, ARC.z + side * SIDE)
	end
	-- Through the rainbow to the other side, `dx` further along.
	local function through(rise: number, dx: number, look: string)
		side = -side
		return add(
			"Cushion",
			if side > 0 then "S" else "N",
			"DoubleStandard",
			rise,
			{ 5, 5 },
			SIDE * 2 - 5,
			look,
			summit.last.x + dx
		)
	end
	local function bridge(length: number, group: string)
		n += 1
		summit.prism(string.format("Summit_Prism%02d", n), "E", length, group)
		n += 1
		summit.walk(
			string.format("Summit_Cushion%02d", n),
			"E",
			{ size = { 5, 5 }, color = "cushion", look = "cushion" }
		)
	end
	along("Cushion", "Standard", 3, { 5, 5 }, 5, "cushion")
	local bridges = 0
	local guard = 0
	while summit.last.top - L < 262 and guard < 60 do
		guard += 1
		local last = summit.last
		local h = last.top - L
		if not summitRest and h >= 196 then
			n += 1
			summitRest = summit.rest("Summit_Rest", "E", "Standard", 1, {
				size = { 9, 9 },
				gap = 5.5,
				color = "deck",
				nook = false,
				cross = ARC.z + side * (SIDE + 2),
			})
			continue
		end
		local room = arcTop(last.x + 4) - 5 - h
		if room > 5 then
			-- As far along as keeps the next pad near the top edge, 2.6 to 7.
			local rise = 7.5
			local dx = 2.6
			while dx < 7 and arcTop(last.x + dx) - 6 < h + rise do
				dx += 0.2
			end
			through(rise, dx, "cushion")
		elseif bridges < 2 and h > 176 and last.x < -110 then
			bridges += 1
			bridge(12, if bridges == 1 then "A" else "B")
		else
			along("Spool", "DoubleStandard", math.clamp(math.floor(room + 3), 1, 6), { 5, 5 }, 9.5, "spool")
		end
	end
	assert(summitRest, "no rest pad on the Summit")
	-- Onto the crown, which is solid from here on.
	local last = summit.last
	local crownX = last.x + last.sx / 2 + 5 + 4
	ARC.walkFrom = crownX - 3
	n += 1
	summit.jump(
		"Summit_Crown",
		"E",
		"DoubleStandard",
		math.min(math.floor(arcTop(crownX - 3) * 2 + 0.5) / 2 - (last.top - L), 9),
		{
			size = { 8, 9 },
			gap = 5,
			look = "crown",
			color = "cushion",
			cross = ARC.z,
		}
	)
end

-- The Loft's ledge, at the middle of the crown (you walk up to it, so it isn't jumped to).
local summitLedge = {
	name = "Summit_Ledge",
	x = 0,
	z = ARC.z - ARC.depth / 2 - 7,
	sx = 18,
	sz = 14,
	top = TIERS.Loft,
	color = "deck",
	checkpoint = true,
	zone = "Summit",
}
table.insert(summit.pads, summitLedge)

-- Tier outlines { x, z, r } (world), `down` = studs of solid cliff to the tier below.
local function through(ledge, r: number)
	return { ledge.x, ledge.z - ledge.sz / 2 + LIP_OVERLAP - r, r }
end
local function grown(lobes, down: number?)
	local out = {}
	for _, lobe in lobes do
		table.insert(out, { lobe[1], lobe[2], lobe[3] + RING, down = down })
	end
	return out
end
local function withDown(lobes, down: number)
	for _, lobe in lobes do
		lobe.down = down
	end
	return lobes
end
local gardenDown = TIERS.Garden - TIERS.Terrace
local terraceDown = TIERS.Terrace - TIERS.Shore
local gardenMain = through(spurRest, 78)
local garden = withDown({
	gardenMain,
	{ gardenMain[1] - 62, gardenMain[2] - 30, 56 },
	{ gardenMain[1] + 66, gardenMain[2] - 48, 52 },
}, gardenDown)
local terraceMain = through(loopLedge, 76)
local terrace = withDown({ terraceMain, { terraceMain[1] - 34, terraceMain[2] - 46, 66 } }, terraceDown)
for _, lobe in grown(garden, terraceDown) do
	table.insert(terrace, lobe)
end
local shoreMain = through(landing, 232)
local shore = {
	shoreMain,
	{ 178, -190, 96 }, -- east shore: the rainbow's foot and the drying meadow
	{ 60, -430, 120 }, -- north shore
	{ -120, -110, 100 }, -- south-west: the dye works
}
for _, lobe in grown(terrace) do
	table.insert(shore, lobe)
end
local loftMain = { 0, summitLedge.z - summitLedge.sz / 2 + LIP_OVERLAP - 50, 50 }
local loft = { loftMain, { 46, loftMain[2] - 10, 34 }, { -46, loftMain[2] - 6, 34 }, { 6, loftMain[2] - 40, 36 } }
layout.islandLobes = { Shore = shore, Terrace = terrace, Garden = garden, Loft = loft }
layout.islandCenters = {
	Shore = v(shoreMain[1], TIERS.Shore, shoreMain[2]),
	Terrace = v(terraceMain[1], TIERS.Terrace, terraceMain[2]),
	Garden = v(gardenMain[1], TIERS.Garden, gardenMain[2]),
	Loft = v(loftMain[1], TIERS.Loft, loftMain[2]),
}

-- Hiding spots. In the lake `y` is its bed. (Islands.Layer3 says what each island's critters hide in.)
local WET = { "Lily" }
local bed = layout.lake.bed
layout.hideSpots = {
	Shore = {
		{ 30, -170, y = bed, kinds = WET, note = "south shallows" },
		{ -40, -185, y = bed, kinds = WET, note = "south-west shallows" },
		{ 70, -225, y = bed, kinds = WET, note = "east shallows" },
		{ -62, -262, y = bed, kinds = WET, note = "west shallows" },
		{ 8, -290, y = bed, kinds = WET, note = "under the crown" },
		{ 48, -304, y = bed, kinds = WET, note = "north shallows" },
		{ 60, -70, note = "south meadow" },
		{ 150, -190, note = "east meadow" },
		{ 215, -215, note = "past the rainbow's foot" },
		{ 170, -300, note = "north-east meadow" },
		{ 95, -420, note = "north shore" },
		{ 10, -460, note = "far north" },
		{ 90, -120, note = "drying meadow" },
		{ -90, -30, note = "dye works yard" },
	},
	Garden = {},
	Loft = {},
}
local function ring(list, cx: number, cz: number, offsets, note: string)
	for _, o in offsets do
		table.insert(list, { cx + o[1], cz + o[2], note = note })
	end
end
ring(
	layout.hideSpots.Garden,
	gardenMain[1],
	gardenMain[2],
	{ { 50, -20 }, { 44, 22 }, { 20, -52 }, { -20, -50 }, { 5, -22 } },
	"prism garden"
)
ring(layout.hideSpots.Garden, garden[2][1], garden[2][2], { { -28, -10 }, { -8, -36 }, { -32, 20 } }, "west beds")
ring(layout.hideSpots.Garden, garden[3][1], garden[3][2], { { 20, -8 }, { 6, -30 }, { 28, 16 } }, "east beds")
ring(
	layout.hideSpots.Loft,
	loftMain[1],
	loftMain[2],
	{ { 30, 18 }, { -30, 20 }, { 56, -8 }, { -58, -6 }, { 16, -52 }, { -20, -34 }, { 40, -30 }, { 0, -8 } },
	"cloud loft"
)
layout.strayNooks = {
	Loop = { 215, -165 },
	Spur = { garden[2][1] - 38, garden[2][2] + 4 },
	Summit = { loftMain[1] - 62, loftMain[2] - 18 },
}

-- Home deck and Home Cloud, on the south-east rim.
do
	local se = Vector3.new(1, 0, 1).Unit
	local at = v(shoreMain[1], 0, shoreMain[2]) + se * (shoreMain[3] + 2)
	layout.deck = { name = "HomeDeck", x = at.X, z = at.Z, sx = 24, sz = 16, top = L }
	layout.homeCloud = { name = "HomeCloud", x = at.X + 4, z = at.Z + 3, sx = 8, sz = 8, top = L + 0.6 }
end

-- The Rainbow Slide: the Summit's way down. A ribbon off the loft's north side that curls round the
-- east of the lake, through the rainbow near its foot, and down onto the south-east shore. Points
-- are its centreline, evenly spaced, at a steady slope; then a flat run-out.
do
	local cx, cz = ARC.x, ARC.z
	local a0, a1 = math.rad(90), math.rad(-38) -- anticlockwise from east, seen from above
	local r0 = cz - (loft[4][2] - loft[4][3]) -- the loft's north edge
	local r1 = 180
	local flat = {}
	local STEPS = 200
	for i = 0, STEPS do
		local t = i / STEPS
		local a = a0 + (a1 - a0) * t
		-- Out past the loft first, then in to the shore.
		local r = r0 + (r1 - r0) * t + 34 * math.sin(math.pi * t)
		table.insert(flat, v(cx + math.cos(a) * r, 0, cz - math.sin(a) * r))
	end
	local total = 0
	local at = { 0 }
	for i = 2, #flat do
		total += (flat[i] - flat[i - 1]).Magnitude
		at[i] = total
	end
	local top, bottom = TIERS.Loft + 0.5, TIERS.Shore + 1
	local pieces = 40
	local points = {}
	local k = 1
	for i = 0, pieces do
		local want = total * i / pieces
		while k < #flat - 1 and at[k + 1] < want do
			k += 1
		end
		local u = (want - at[k]) / (at[k + 1] - at[k])
		local p = flat[k]:Lerp(flat[k + 1], u)
		table.insert(points, v(p.X, top + (bottom - top) * i / pieces, p.Z))
	end
	local last, before = points[#points], points[#points - 1]
	local along = Vector3.new(last.X - before.X, 0, last.Z - before.Z).Unit
	layout.rainbowSlide = {
		name = "RainbowSlide",
		points = points,
		width = 10,
		speed = 64,
		length = total,
		runOut = last + along * 26,
	}
end

-- Ways down for the Loop and the Spur: a walkway off the ledge, then a drop onto the tier below.
local function wayDown(name: string, ledge, dir: Vector3, reach: number, lowerTop: number)
	local edge = v(ledge.x + dir.X * ledge.sx / 2, ledge.top, ledge.z + dir.Z * ledge.sz / 2)
	local out = edge + dir * reach
	return {
		name = name,
		from = ledge.name,
		top = ledge.top,
		width = 6,
		lipHeight = 1,
		points = { edge, out },
		dropTo = v(out.X + dir.X * 6, lowerTop, out.Z + dir.Z * 6),
	}
end
local function wayArch(spec)
	local a = spec.points[1]
	local d = (spec.points[2] - a).Unit
	a += d * 3
	local across = Vector3.new(-d.Z, 0, d.X) * 3.5
	return { a - across, a + across }
end
local loopWay = wayDown("LoopWayDown", loopLedge, v(-1, 0, 0), 48, TIERS.Shore)
local spurWay = wayDown("SpurWayDown", spurLedge, v(1, 0, 0), 34, TIERS.Garden)

local function archOn(pad, dir: Vector3)
	local at = v(pad.x + dir.X * (pad.sx / 2 - 1), pad.top, pad.z + dir.Z * (pad.sz / 2 - 1))
	local across = v(-dir.Z, 0, dir.X) * 3.5
	return { at - across, at + across }
end

-- Deposit boxes, beside each spawn ledge.
layout.depositBoxes = {
	{
		zone = "Loop",
		layer = 3,
		x = loopLedge.x + 17,
		z = loopLedge.z - 14,
		top = TIERS.Terrace,
		facing = v(loopLedge.x, 0, loopLedge.z),
	},
	{
		zone = "Spur",
		layer = 3,
		x = spurLedge.x - 7,
		z = spurLedge.z - 4.5,
		top = spurLedge.top,
		facing = v(spurLedge.x, 0, spurLedge.z + 4),
	},
	{
		zone = "Summit",
		layer = 3,
		x = summitLedge.x - 16,
		z = summitLedge.z - 12,
		top = TIERS.Loft,
		facing = v(summitLedge.x, 0, summitLedge.z),
	},
}

local function nookAt(zone: string, top: number)
	local at = layout.strayNooks[zone]
	return { name = zone .. "_Nook", x = at[1], z = at[2], sx = 6, sz = 6, top = top, onIsland = true }
end

layout.zones = {
	{
		name = "Loop",
		title = "Ribbon Loop",
		island = "Shore",
		anchor = landing.name,
		pips = 1,
		color = "loopArch",
		pads = loop.pads,
		ledge = loopLedge,
		nooks = { nookAt("Loop", TIERS.Shore) },
		arch = archOn(landing, v(0, 0, -1)),
		wayDown = loopWay,
		wayDownArch = wayArch(loopWay),
		wayDownText = "walk off the end: drop to the shore",
		extraIslands = { { name = "Terrace", anchor = loopLedge.name } },
	},
	{
		name = "Spur",
		title = "Prism Spur",
		island = "Garden",
		anchor = spurRest.name,
		pips = 2,
		color = "spurArch",
		pads = spur.pads,
		ledge = spurLedge,
		nooks = { nookAt("Spur", TIERS.Garden) },
		arch = archOn(loopLedge, v(0, 0, -1)),
		wayDown = spurWay,
		wayDownArch = wayArch(spurWay),
		wayDownText = "walk off the end: drop to the garden",
	},
	{
		name = "Summit",
		title = "Arc Summit",
		island = "Loft",
		anchor = summitLedge.name,
		pips = 3,
		color = "summitArch",
		pads = summit.pads,
		ledge = summitLedge,
		nooks = { nookAt("Summit", TIERS.Loft) },
		arch = archOn(spurLedge, v(1, 0, 0)),
		-- (No wayDown: the way down is the Rainbow Slide, RafterBuilder.)
	},
}

layout.zoneBoard = { x = landing.x + 20, z = landing.z - 14, top = L }
layout.summitRest = summitRest
layout.checkpointProgress = {
	[landing.name] = 0,
	[loopLedge.name] = 1,
	[spurRest.name] = 2,
	[spurLedge.name] = 3,
	[summitRest.name] = 4,
	[summitLedge.name] = 5,
}
layout.stickyCheckpoints = { [summitRest.name] = true }
-- The lift: a rain spout in the garden, back up to the Summit's rest pad.
layout.liftCloud = {
	name = "LiftCloud_Summit",
	x = garden[3][1] + 4,
	z = garden[3][2] + 30,
	sx = 8,
	sz = 8,
	top = TIERS.Garden + 0.6,
	to = summitRest.name,
	approach = v(0, 0, if summitRest.z < ARC.z then -1 else 1),
}
-- Taller than a jump over the pads the Shore's and Garden's route zones must reach (the rain loft).
layout.houseHeadroom = {}

-- The crown walk and the slide are route zones too (GrayboxBuilder.buildLayer3): { min, max }.
layout.routeBoxes = {
	{
		name = "RouteZone_Crown",
		min = v(ARC.walkFrom - 4, L + arcTop(ARC.walkFrom) - 6, ARC.z - 8),
		max = v(ARC.walkTo + 4, TIERS.Loft + 16, ARC.z + 8),
	},
}

-- Where the rain loft stands: A-frames along a north-south ridge, over the terrace and the garden.
layout.rainLoft = {
	x = (loopLedge.x + spurLedge.x) / 2,
	from = loopLedge.z - 14,
	to = spurLedge.z - 72,
	eaves = L + 118,
	ridge = L + 186,
	half = 58,
}
-- The great prism hangs in the middle of the Spur's first half.
layout.prism = { x = loopLedge.x + 8, z = loopLedge.z - 62, y = L + 74 }

-- Places scenery keeps off (world x, z, radius).
layout.keepClear = {
	{ landing.x, landing.z, 14 },
	{ layout.deck.x, layout.deck.z, 18 },
	{ layout.liftCloud.x, layout.liftCloud.z, 9 },
	{ layout.zoneBoard.x, layout.zoneBoard.z, 8 },
}
for _, zone in layout.zones do
	for _, pad in zone.pads do
		table.insert(layout.keepClear, { pad.x, pad.z, math.max(pad.sx, pad.sz) / 2 + 3 })
	end
	if zone.wayDown then
		for t = 0, 1, 0.25 do
			local p = zone.wayDown.points[1]:Lerp(zone.wayDown.points[2], t)
			table.insert(layout.keepClear, { p.X, p.Z, 7 })
		end
		table.insert(layout.keepClear, { zone.wayDown.dropTo.X, zone.wayDown.dropTo.Z, 9 })
	end
end
for _, box in layout.depositBoxes do
	table.insert(layout.keepClear, { box.x, box.z, 8 })
end
for _, spots in layout.hideSpots do
	for _, s in spots do
		table.insert(layout.keepClear, { s[1], s[2], 12 })
	end
end
for _, n in layout.strayNooks do
	table.insert(layout.keepClear, { n[1], n[2], 7 })
end
do
	local slide = layout.rainbowSlide
	for i = #slide.points - 9, #slide.points do
		table.insert(layout.keepClear, { slide.points[i].X, slide.points[i].Z, 11 })
	end
	table.insert(layout.keepClear, { slide.runOut.X, slide.runOut.Z, 12 })
end

-- Catch clouds, as on layer 2: 60 to 8 below the shore, round the whole island, leaving out the Sky
-- Spring's flight column and the fall-short descent (x -60 to -6, z over -32). Under them the soft
-- cloud floor that takes you back to the landing.
layout.catchClouds = {
	{ name = "CatchCloud_North", min = v(-560, L - 60, -760), max = v(480, L - 8, -32) },
	{ name = "CatchCloud_South", min = v(-6, L - 60, -32), max = v(480, L - 8, 170) },
	{ name = "CatchCloud_SouthWest", min = v(-560, L - 60, -32), max = v(-60, L - 8, 170) },
}
layout.returnCloudTop = L - 50

return layout
