--[[
	ThunderLayout: the course geometry of layer 4, Thunder Shelf (docs/layer4-thunder-shelf.md).
	Layouts.Layer4 is this table; it has the same shape as Layouts.Layer3.

	The place: the pantry shelf where the sky keeps its thunder. Storms brew in a colossal copper
	kettle in the middle of the meadow, lightning is bottled in jars, and thunder is kept in drums.

	  Moss    L        the meadow round the Great Kettle (Loop critters hide here). The Sky Spring
	                   lands on its south edge, looking straight at the kettle.
	  Cellar  L + 48   the terrace on the east side. The Loop ends on its lip.
	  Rack    L + 88   the jar garden behind it. The Spur's rest pad is on its lip; Spur critters
	                   hide here.
	  (Top)   L + 128  the top board of the Pantry, a giant set of shelves: the Spur ends here.
	  Anvil   L + 280  the thunderhead over the kettle's steam. Summit critters hide here.

	New here: wind lanes (gusts on a steady beat: Config.Gusts, src/client/Movement/WindLanes) and thunder drums that throw you to
	the next pad (Bouncer parts, like floor 1's bounce clouds). No jump needs the wind: every gap is
	inside its ObbyKit band in still air.

	Everything is in world studs; L is Config.World.Layers[4].baseY. North is -z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local L = Config.World.Layers[4].baseY
local TIERS = { Moss = L, Cellar = L + 48, Rack = L + 88, Anvil = L + 280 }
local RING = 26 -- each tier's outline includes the tier above it grown by this much
local LIP_OVERLAP = 3

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local layout = {
	index = 4,
	folder = "Layer4_ThunderShelf",
	base = L,
	style = "float",
	species = "Boomlet",
	skyName = "Thunder Shelf",
	tiers = TIERS,
	tierOrder = { "Moss", "Cellar", "Rack", "Anvil" },
	landing = { name = "LandingLedge", x = -18, z = -12, sx = 18, sz = 12, top = L },
	shortfallCloud = { x = -18, z = -16, sx = 40, sz = 40 },
	climb = {},
	spawnOffsets = {},
	boardTitle = "THUNDER SHELF · 3 ZONES",
}
local landing = layout.landing

-- The Great Kettle: `r` its widest radius, `top` the top of its handle. The Summit goes round the
-- steam over it.
layout.kettle = { x = -20, z = -215, r = 55, top = L + 113, scale = 26 }
local KETTLE = layout.kettle

-- Wind lanes: { name, first, last, dir, push, offset }. `first` and `last` are the pads they run from
-- and to; the gust blows toward `dir`. `offset` shifts the lane's beat, seconds.
local lanes = {}
-- Crates that stand on a pad's windward edge: stand behind one and the gust misses you.
local shelters = {}

-- A course whose jumps are named after what you land on.
local function namer(course, prefix: string)
	local n = 0
	local function name(kind: string): string
		n += 1
		return string.format("%s_%s%02d", prefix, kind, n)
	end
	local out = {}
	function out.jump(kind, dir, band, rise, size, gap, cross)
		local look = string.lower(kind)
		return course.jump(
			name(kind),
			dir,
			band,
			rise,
			{ size = size, gap = gap, look = look, color = look, cross = cross }
		)
	end
	-- A jump onto a thunder drum, then its throw onto the next pad.
	function out.drum(dir, band, rise, gap, throw)
		out.jump("Drum", dir, band, rise, { 9, 9 }, gap)
		local look = string.lower(throw.kind)
		return course.toss(name(throw.kind), throw.dir, throw.gap, throw.rise, {
			size = throw.size or { 10, 10 },
			look = look,
			color = look,
			cross = throw.cross,
		})
	end
	return out
end

-- `corner`: the crate goes to that end of the edge, off the line of a next jump that leaves over it.
local function shelter(pad, dir: string, corner: string?)
	table.insert(shelters, {
		pad = pad.name,
		x = pad.x,
		z = pad.z,
		sx = pad.sx,
		sz = pad.sz,
		top = pad.top,
		dir = dir,
		corner = corner,
	})
end

-- The Loop: off the landing, east along the south shore past the first wind lane, thrown up by the
-- first drum, and up to the Cellar's lip. Mostly Safe and Standard.
local loop = ObbyKit.course(landing, "Loop")
do
	local c = namer(loop, "Loop")
	c.jump("Crate", "N", "Safe", 3, { 8, 8 }, 3.5)
	c.jump("Jar", "N", "DoubleSafe", 5, { 8, 8 }, 6)
	c.jump("Plank", "E", "Safe", 1, { 10, 8 }, 4)
	-- The first gusts: broad boards, a soft push, and a crate to stand behind.
	local first = c.jump("Plank", "E", "Standard", 0, { 12, 9 }, 5.5)
	shelter(c.jump("Plank", "E", "Standard", 0, { 12, 9 }, 5.5), "N")
	local last = c.jump("Plank", "E", "Standard", 0, { 12, 9 }, 5.5)
	table.insert(lanes, { name = "Shore", first = first, last = last, dir = "S", push = 7, offset = 0 })
	c.jump("Cup", "E", "Safe", 3, { 8, 8 }, 3.5)
	c.drum("N", "Standard", 1, 5.5, { kind = "Shelf", dir = "E", gap = 18, rise = 17 })
	c.jump("Jar", "N", "DoubleSafe", 6, { 8, 8 }, 6)
	c.jump("Plank", "E", "SprintSafe", 0, { 12, 7 }, 6.5)
	c.jump("Plank", "E", "SprintStandard", 0, { 9, 7 }, 8.5)
	c.jump("Crate", "N", "Standard", 2, { 7, 7 }, 5.5)
	c.jump("Jar", "N", "DoubleStandard", 6, { 7, 7 }, 8.5)
	c.jump("Cup", "W", "Standard", 1.5, { 7, 7 }, 5.5)
end
local loopLedge = loop.ledge(
	"Loop_Ledge",
	"N",
	"Safe",
	TIERS.Cellar - loop.last.top,
	{ size = { 18, 12 }, gap = 3.5, color = "deck" }
)

-- The Spur: up the front of the Pantry, from shelf to shelf. Its wind lanes blow outward, off the
-- shelves; the crates on them are the shelter.
local spur = ObbyKit.course(loopLedge, "Spur")
local s = namer(spur, "Spur")
do
	s.jump("Shelf", "N", "Standard", 2, { 7, 7 }, 5.5)
	s.jump("Jar", "E", "DoubleStandard", 6, { 6, 6 }, 8.5)
	local first = s.jump("Shelf", "N", "Standard", 1, { 8, 9 }, 5.5)
	shelter(s.jump("Shelf", "N", "Standard", 0, { 8, 9 }, 5.5), "E")
	local last = s.jump("Shelf", "N", "SprintSafe", 0, { 8, 9 }, 6.5)
	table.insert(lanes, { name = "Shelves", first = first, last = last, dir = "W", push = 9, offset = 1.5 })
	s.jump("Cup", "W", "DoubleStandard", 6, { 6, 6 }, 8.5)
	s.drum("W", "Standard", 1, 5.5, { kind = "Shelf", dir = "N", gap = 16, rise = 16 })
	s.jump("Jar", "E", "Standard", 2, { 6, 6 }, 5.5)
end
local spurRest = spur.rest(
	"Spur_Rest",
	"N",
	"DoubleStandard",
	TIERS.Rack - spur.last.top,
	{ size = { 14, 10 }, gap = 8, color = "deck", nook = false }
)
do
	s.jump("Crate", "N", "Standard", 3, { 6, 6 }, 5)
	s.jump("Jar", "W", "DoubleStandard", 7, { 6, 6 }, 8.5)
	local first = s.jump("Shelf", "W", "Standard", 1, { 9, 7 }, 5.5)
	shelter(s.jump("Shelf", "W", "SprintStandard", 0, { 9, 7 }, 8), "N")
	local last = s.jump("Shelf", "W", "Standard", 1, { 9, 7 }, 5.5)
	table.insert(lanes, { name = "HighShelves", first = first, last = last, dir = "S", push = 10, offset = 3 })
	s.jump("Cup", "S", "DoubleStandard", 7, { 6, 6 }, 8.5)
	s.jump("Drum", "S", "Standard", 1, { 9, 9 }, 5.5)
end
local spurLedge = spur.toss(
	"Spur_Ledge",
	"S",
	16,
	TIERS.Moss + 128 - spur.last.top,
	{ size = { 22, 18 }, color = "deck", checkpoint = true }
)

-- The Summit: west to the steam over the Great Kettle, then once round it: south side, west side,
-- north side, and out onto the thunderhead. Storm clouds to jump on, three great drums, two wind lanes.
local summit = ObbyKit.course(spurLedge, "Summit")
local summitRest
do
	local c = namer(summit, "Summit")
	c.jump("Storm", "W", "Standard", 2, { 6, 6 }, 5.5)
	c.jump("Storm", "W", "DoubleStandard", 6, { 6, 6 }, 9)
	c.jump("Storm", "S", "DoubleStandard", 6, { 6, 6 }, 9)
	c.jump("Storm", "S", "Standard", 2, { 6, 6 }, 5.5)
	c.drum("W", "DoubleStandard", 4, 9, { kind = "Storm", dir = "W", gap = 20, rise = 27 })
	-- Gusts out of the steam, toward the edge.
	local first = c.jump("Storm", "W", "Standard", 1, { 8, 8 }, 5.5)
	shelter(c.jump("Storm", "W", "DoubleStandard", 2, { 8, 8 }, 9.5), "N", "W")
	table.insert(lanes, { name = "Steam", first = first, last = summit.last, dir = "S", push = 10, offset = 0.8 })
	c.jump("Storm", "N", "DoubleStandard", 7, { 6, 6 }, 9)
	summitRest =
		summit.rest("Summit_Rest", "N", "Standard", 1, { size = { 9, 9 }, gap = 5.5, color = "deck", nook = false })
	c.drum("N", "DoubleStandard", 5, 9, { kind = "Storm", dir = "N", gap = 20, rise = 28 })
	c.jump("Storm", "E", "DoubleTight", 3, { 6, 6 }, 12)
	local high = c.jump("Storm", "E", "DoubleStandard", 6, { 7, 7 }, 8.5)
	shelter(c.jump("Storm", "E", "Standard", 1, { 7, 7 }, 5.5), "S", "E")
	table.insert(lanes, { name = "Crown", first = high, last = summit.last, dir = "N", push = 11, offset = 2.2 })
	c.jump("Storm", "N", "DoubleStandard", 7, { 6, 6 }, 8.5)
	c.jump("Storm", "W", "DoubleStandard", 7, { 6, 6 }, 8.5)
	c.jump("Storm", "N", "DoubleStandard", 6, { 6, 6 }, 8.5)
	c.jump("Drum", "E", "Standard", 1, { 9, 9 }, 5.5)
end
local summitLedge = summit.toss(
	"Summit_Ledge",
	"N",
	17,
	TIERS.Anvil - summit.last.top,
	{ size = { 18, 14 }, color = "deck", checkpoint = true }
)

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
local rackDown = TIERS.Rack - TIERS.Cellar
local cellarDown = TIERS.Cellar - TIERS.Moss
local rackMain = through(spurRest, 70)
local rack = withDown({
	rackMain,
	{ rackMain[1] + 58, rackMain[2] - 24, 54 },
	{ rackMain[1] - 40, rackMain[2] - 54, 50 },
}, rackDown)
local cellarMain = through(loopLedge, 74)
local cellar = withDown({ cellarMain, { cellarMain[1] + 40, cellarMain[2] - 40, 62 } }, cellarDown)
for _, lobe in grown(rack, cellarDown) do
	table.insert(cellar, lobe)
end
local mossMain = through(landing, 232)
local moss = {
	mossMain,
	{ -190, -205, 92 }, -- west meadow: where the lightning slide comes down
	{ -80, -440, 112 }, -- north meadow
	{ 120, -110, 96 }, -- south-east: the crate yard
}
for _, lobe in grown(cellar) do
	table.insert(moss, lobe)
end
local anvilMain = { summitLedge.x, summitLedge.z - summitLedge.sz / 2 + LIP_OVERLAP - 50, 50 }
local anvil = {
	anvilMain,
	{ anvilMain[1] + 48, anvilMain[2] - 8, 34 },
	{ anvilMain[1] - 48, anvilMain[2] - 6, 34 },
	{ anvilMain[1] + 4, anvilMain[2] - 40, 36 },
}
layout.islandLobes = { Moss = moss, Cellar = cellar, Rack = rack, Anvil = anvil }
layout.islandCenters = {
	Moss = v(mossMain[1], TIERS.Moss, mossMain[2]),
	Cellar = v(cellarMain[1], TIERS.Cellar, cellarMain[2]),
	Rack = v(rackMain[1], TIERS.Rack, rackMain[2]),
	Anvil = v(anvilMain[1], TIERS.Anvil, anvilMain[2]),
}

-- Hiding spots. (Islands.Layer4 says what each island's critters hide in.)
layout.hideSpots = {
	Moss = {
		{ 25, -75, note = "south meadow" },
		{ -30, -120, note = "before the kettle" },
		{ -100, -50, note = "south-west meadow" },
		{ -110, -150, note = "west meadow" },
		{ -170, -255, note = "far west" },
		{ -225, -190, note = "west rim" },
		{ -120, -320, note = "behind the kettle" },
		{ -30, -350, note = "north of the kettle" },
		{ -110, -420, note = "north meadow" },
		{ -40, -480, note = "far north" },
		{ 0, -430, note = "north-east meadow" },
		{ 152, -92, note = "below the cellar" },
		{ 110, -55, note = "crate yard" },
		{ -90, -235, note = "beside the kettle" },
	},
	Rack = {},
	Anvil = {},
}
local function ring(list, cx: number, cz: number, offsets, note: string)
	for _, o in offsets do
		table.insert(list, { cx + o[1], cz + o[2], note = note })
	end
end
ring(
	layout.hideSpots.Rack,
	rackMain[1],
	rackMain[2],
	{ { 42, 18 }, { 26, -20 }, { 4, -50 }, { 48, -14 }, { 8, 26 } },
	"jar garden"
)
ring(layout.hideSpots.Rack, rack[2][1], rack[2][2], { { 24, 8 }, { 10, -28 }, { 28, -14 } }, "east rows")
ring(layout.hideSpots.Rack, rack[3][1], rack[3][2], { { -24, -10 }, { 2, -28 }, { -22, 14 } }, "back rows")
ring(
	layout.hideSpots.Anvil,
	anvilMain[1],
	anvilMain[2],
	{ { 30, 18 }, { -28, 22 }, { 58, -6 }, { -60, -4 }, { 16, -52 }, { -20, -34 }, { 40, -28 }, { 0, -8 } },
	"thunderhead"
)
layout.strayNooks = {
	Loop = { -235, -230 },
	Spur = { rack[2][1] + 36, rack[2][2] - 2 },
	Summit = { anvilMain[1] + 64, anvilMain[2] - 18 },
}

-- Home deck and Home Cloud, on the south-west rim.
do
	local sw = Vector3.new(-0.6, 0, 0.8).Unit
	local at = v(mossMain[1], 0, mossMain[2]) + sw * (mossMain[3] + 2)
	layout.deck = { name = "HomeDeck", x = at.X, z = at.Z, sx = 24, sz = 16, top = L }
	layout.homeCloud = { name = "HomeCloud", x = at.X - 4, z = at.Z + 3, sx = 8, sz = 8, top = L + 0.6 }
end

-- The Lightning Bolt: the Summit's way down. A zigzag slide off the thunderhead's west end, down over
-- the west meadow. Corners are rounded; points are its centreline, evenly spaced, at a steady slope.
do
	local west = anvil[3]
	local corners = {
		v(west[1] - west[3] + 1, 0, west[2]),
		v(-242, 0, -312),
		v(-122, 0, -226),
		v(-248, 0, -140),
		v(-72, 0, -80),
	}
	local RADIUS = 22
	local flat = { corners[1] }
	for i = 2, #corners - 1 do
		local p = corners[i]
		local a, b = (corners[i - 1] - p).Unit, (corners[i + 1] - p).Unit
		-- The arc that touches both legs, `cut` back from the corner.
		local half = math.acos(math.clamp(a:Dot(b), -1, 1)) / 2
		local cut = RADIUS / math.tan(half)
		local middle = p + (a + b).Unit * (RADIUS / math.sin(half))
		local from, to = p + a * cut - middle, p + b * cut - middle
		local sweep = math.pi - 2 * half
		for k = 0, 12 do
			local t = k / 12
			local w = math.sin(sweep)
			table.insert(flat, middle + from * (math.sin((1 - t) * sweep) / w) + to * (math.sin(t * sweep) / w))
		end
	end
	table.insert(flat, corners[#corners])
	local total = 0
	local at = { 0 }
	for i = 2, #flat do
		total += (flat[i] - flat[i - 1]).Magnitude
		at[i] = total
	end
	local top, bottom = TIERS.Anvil + 0.5, TIERS.Moss + 1
	local pieces = 84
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
	layout.lightningSlide = {
		name = "LightningSlide",
		points = points,
		width = 11,
		speed = 66,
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
local loopWay = wayDown("LoopWayDown", loopLedge, v(-1, 0, 0), 44, TIERS.Moss)
local spurWay = wayDown("SpurWayDown", spurLedge, v(1, 0, 0), 12, TIERS.Cellar)

local function archOn(pad, dir: Vector3)
	local at = v(pad.x + dir.X * (pad.sx / 2 - 1), pad.top, pad.z + dir.Z * (pad.sz / 2 - 1))
	local across = v(-dir.Z, 0, dir.X) * 3.5
	return { at - across, at + across }
end

-- Deposit boxes, beside each spawn ledge.
layout.depositBoxes = {
	{
		zone = "Loop",
		layer = 4,
		x = loopLedge.x + 17,
		z = loopLedge.z - 14,
		top = TIERS.Cellar,
		facing = v(loopLedge.x, 0, loopLedge.z),
	},
	{
		zone = "Spur",
		layer = 4,
		x = spurLedge.x + 7,
		z = spurLedge.z + 5,
		top = spurLedge.top,
		facing = v(spurLedge.x, 0, spurLedge.z - 4),
	},
	{
		zone = "Summit",
		layer = 4,
		x = summitLedge.x - 16,
		z = summitLedge.z - 12,
		top = TIERS.Anvil,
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
		title = "Drumroll Loop",
		island = "Moss",
		anchor = landing.name,
		pips = 1,
		color = "loopArch",
		pads = loop.pads,
		ledge = loopLedge,
		nooks = { nookAt("Loop", TIERS.Moss) },
		arch = archOn(landing, v(0, 0, -1)),
		wayDown = loopWay,
		wayDownArch = wayArch(loopWay),
		wayDownText = "walk off the end: drop to the meadow",
		extraIslands = { { name = "Cellar", anchor = loopLedge.name } },
	},
	{
		name = "Spur",
		title = "Gust Spur",
		island = "Rack",
		anchor = spurRest.name,
		pips = 2,
		color = "spurArch",
		pads = spur.pads,
		ledge = spurLedge,
		nooks = { nookAt("Spur", TIERS.Rack) },
		arch = archOn(loopLedge, v(0, 0, -1)),
		wayDown = spurWay,
		wayDownArch = wayArch(spurWay),
		wayDownText = "walk off the end: drop to the cellar",
	},
	{
		name = "Summit",
		title = "Stormcap Summit",
		island = "Anvil",
		anchor = summitLedge.name,
		pips = 3,
		color = "summitArch",
		pads = summit.pads,
		ledge = summitLedge,
		nooks = { nookAt("Summit", TIERS.Anvil) },
		arch = archOn(spurLedge, v(-1, 0, 0)),
		-- (No wayDown: the way down is the Lightning Bolt, ThunderPieces.)
	},
}

layout.zoneBoard = { x = landing.x - 20, z = landing.z - 14, top = L }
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
-- The lift: a puff of steam in the jar garden, back up to the Summit's rest pad.
layout.liftCloud = {
	name = "LiftCloud_Summit",
	x = rackMain[1] + 30,
	z = rackMain[2] + 44,
	sx = 8,
	sz = 8,
	top = TIERS.Rack + 0.6,
	to = summitRest.name,
	approach = v(-1, 0, 0),
}
layout.houseHeadroom = {}

-- Wind lanes as boxes: `min`/`max` round their pads, from a little under them to jump height over them,
-- and WIDE studs past them on both sides so a jumping player stays in the wind.
do
	local WIDE, OVER, UNDER = 5, 16, 1
	layout.windLanes = {}
	for _, lane in lanes do
		local a, b = ObbyKit.bounds(lane.first), ObbyKit.bounds(lane.last)
		table.insert(layout.windLanes, {
			name = "WindLane_" .. lane.name,
			-- A windsock on the first pad's corner.
			sock = v(lane.first.x - lane.first.sx / 2 + 0.7, lane.first.top, lane.first.z - lane.first.sz / 2 + 0.7),
			dir = ObbyKit.Dirs[lane.dir],
			push = lane.push,
			offset = lane.offset,
			min = v(
				math.min(a.minX, b.minX) - (if lane.dir == "N" or lane.dir == "S" then 0 else WIDE),
				math.min(lane.first.top, lane.last.top) - UNDER,
				math.min(a.minZ, b.minZ) - (if lane.dir == "E" or lane.dir == "W" then 0 else WIDE)
			),
			max = v(
				math.max(a.maxX, b.maxX) + (if lane.dir == "N" or lane.dir == "S" then 0 else WIDE),
				math.max(lane.first.top, lane.last.top) + OVER,
				math.max(a.maxZ, b.maxZ) + (if lane.dir == "E" or lane.dir == "W" then 0 else WIDE)
			),
		})
	end
	-- Windbreaks: a crate 3 wide and 4 tall on the edge the wind comes from. `dir` is the windward side.
	layout.windbreaks = {}
	for _, w in shelters do
		local d = ObbyKit.Dirs[w.dir] + (if w.corner then ObbyKit.Dirs[w.corner] else Vector3.zero)
		table.insert(layout.windbreaks, {
			name = "Windbreak_" .. w.pad,
			x = w.x + d.X * (w.sx / 2 - 1.6),
			z = w.z + d.Z * (w.sz / 2 - 1.6),
			top = w.top,
			size = 3,
			tall = 4.2,
		})
	end
end

-- Places scenery keeps off (world x, z, radius).
layout.keepClear = {
	{ landing.x, landing.z, 14 },
	{ KETTLE.x, KETTLE.z, KETTLE.r + 10 },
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
	for _, spot in spots do
		table.insert(layout.keepClear, { spot[1], spot[2], 12 })
	end
end
for _, n in layout.strayNooks do
	table.insert(layout.keepClear, { n[1], n[2], 7 })
end
do
	local slide = layout.lightningSlide
	for i = #slide.points - 12, #slide.points do
		table.insert(layout.keepClear, { slide.points[i].X, slide.points[i].Z, 11 })
	end
	table.insert(layout.keepClear, { slide.runOut.X, slide.runOut.Z, 12 })
end

-- Catch clouds, as on layer 3: 60 to 8 below the meadow, round the whole island, leaving out the launch
-- columns (x -60 to -6, z over -32). Under them the soft cloud floor that takes you back to the landing.
layout.catchClouds = {
	{ name = "CatchCloud_North", min = v(-560, L - 60, -760), max = v(480, L - 8, -32) },
	{ name = "CatchCloud_South", min = v(-6, L - 60, -32), max = v(480, L - 8, 170) },
	{ name = "CatchCloud_SouthWest", min = v(-560, L - 60, -32), max = v(-60, L - 8, 170) },
}
layout.returnCloudTop = L - 50

return layout
