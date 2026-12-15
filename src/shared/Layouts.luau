--[[
	Layouts: the course geometry of each layer as data. GrayboxBuilder (server, Studio-only) builds
	the parts from it, and the Studio test bots (client) read it to know where to walk and jump.
	Coordinates are studs. `top` values and path point heights are absolute (y), already offset by
	the layer's base height from Config.World.

	Pads: x, z are the center; sx, sz the footprint. Both layers' pads float (stepping stones in the
	sky); layer 1's islands themselves are in Islands.luau. The builder's audits measure the gaps from the built parts
	(docs/jump-measurements.md bands), so the numbers in comments here are design intent only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local Layouts = {}

local B1 = Config.World.Layers[1].baseY
local B2 = Config.World.Layers[2].baseY

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- Layer 1: Meadow Hills, three plateaus in a crescent round a cloud lake -----------------------------
--
-- Layer 1 is layout B, "Crescent Hills round a Cloud Lake" (docs/sky-islands-layer1.md): three
-- plateaus, one per zone, each at least 500 studs across, joined by cliffs into one horseshoe of
-- hills open to the south. The plateaus themselves (terrain and props) are built by IslandBuilder
-- from Islands.Layer1; this table is the course and its pieces: the Loop's stepping stones, the
-- landing terraces and gates at each cliff, the cliffs, the deposit boxes, the lake's POIs (mound,
-- hop lanes, Lake Leap), the Hill Slide, the ways down and the volumes.
--
--   Daisy (Loop)      top 100, south-west leg. The Loop's switchback climbs its south cliff from a
--                     start pad just past plot 1.
--   Windmill (Spur)   top 300, the north arc. Its cliff stands on Daisy's north arm; the Spur stage
--                     will climb it (Connor is designing it) from Daisy's gate to Windmill's terrace.
--   Hilltop (Summit)  top 500, east leg. Its cliff stands on Windmill's east arm; the Summit stage
--                     will climb it from Windmill's gate.
--
-- Pads float (style "float"), with a rock underside added by IslandBuilder. Each plateau is its
-- zone's spawn ledge: its landing terrace is the checkpoint, and the critters hide anywhere on it
-- (hiding spots in Islands).

local ISLAND_RADIUS = 250 -- each island's main lobe (Islands: lobes[1]); bumps take it past 500 across
-- A terrace sits this far into the rim, the rest sticks out over the edge.
local RIM_OVERLAP = 3
-- How much higher each island is than the one below it.
local ISLAND_RISE = 200
-- Rows in the Loop's switchback (8 stones, 24 studs up each): Daisy's top is 1 + 3 * (8 * rows + 1).
local LOOP_ROWS = 4

Layouts.Layer1 = {
	index = 1,
	folder = "Layer1_MeadowHills",
	base = B1,
	style = "float",
	species = "Puff",
	islandRadius = ISLAND_RADIUS,
	climb = {}, -- built below: the Loop's switchback
	spawnOffsets = {},
}

do
	local layout = Layouts.Layer1
	local climb = layout.climb

	-- The Loop (Daisy Loop): a tall switchback up Daisy's south cliff. From a start pad just north
	-- of the plot ring, rows of 8 stones run east and west, each row 11.5 studs from the last and
	-- every stone 3 up (Safe band: gaps 3.5, rises 3), so the climb goes up 4 rows (96 studs) in
	-- one 90-stud-wide strip. The last stone of each row is a rest pad and a checkpoint. A smaller
	-- twist stone at the top turns north, then a flat step onto Daisy's south terrace.
	table.insert(climb, { name = "Climb00_Start", x = -60, z = -190, sx = 12, sz = 12, top = B1 + 1, color = "start" })
	local rowZ = { -190, -178.5 }
	local n = 0
	for row = 1, LOOP_ROWS do
		for k = 1, 8 do
			n += 1
			local col = if row % 2 == 1 then k else 9 - k
			local rest = k == 8 and row < LOOP_ROWS
			table.insert(climb, {
				name = string.format("Climb%02d%s", n, if rest then "_Rest" else ""),
				x = -46.5 + (col - 1) * 11.5,
				z = rowZ[(row - 1) % 2 + 1],
				sx = 8,
				sz = 8,
				top = B1 + 1 + 3 * n,
				color = if rest then "rest" else "climb",
				checkpoint = rest or nil,
				zone = if rest then "Loop" else nil,
			})
		end
	end
	-- The twist: smaller, right above the first stone, and the route turns north.
	n += 1
	table.insert(climb, {
		name = string.format("Climb%02d_Twist", n),
		x = -46.5,
		z = -190,
		sx = 6,
		sz = 6,
		top = B1 + 1 + 3 * n,
		color = "twist",
	})
	-- Daisy's south terrace: the Loop's spawn ledge (checkpoint), level with the twist.
	table.insert(climb, {
		name = "ClimbTop_CritterLedge",
		x = -46.5,
		z = -202,
		sx = 12,
		sz = 12,
		top = B1 + 1 + 3 * n,
		color = "terrace",
	})
	local loopLedge = climb[#climb]
	loopLedge.checkpoint = true
	loopLedge.zone = "Loop"
	local R = ISLAND_RADIUS

	-- Layout B, "Crescent Hills round a Cloud Lake" (Connor, 2026-12-14; docs/sky-islands-layer1.md).
	-- One horseshoe of hills wrapped round a cloud lake and open to the south, toward the plaza. From
	-- above it reads as one landmass; from the side it's a spiral staircase of three plateaus: Daisy
	-- (the Loop, top 100) on the south-west leg, Windmill (the Spur, 300) on the north arc and
	-- Hilltop (the Summit, 500) on the east leg. Where two plateaus meet, the higher one ends in a
	-- cliff (a rock column down to the lower one's meadow); the stage between them climbs that face.

	-- Daisy: its rim passes through the Loop's terrace (unchanged since layout A).
	local daisyZ = (loopLedge.z - loopLedge.sz / 2 + RIM_OVERLAP) - math.sqrt(R * R - loopLedge.x ^ 2)
	local daisy = v(0, loopLedge.top, daisyZ)
	local windmill = v(470, daisy.Y + ISLAND_RISE, -1330)
	local hilltop = v(1080, windmill.Y + ISLAND_RISE, -640)
	local lake = v(520, B1, -760)
	layout.islandCenters = { Daisy = daisy, Windmill = windmill, Hilltop = hilltop }
	layout.lake = { center = lake, radius = 300 }

	-- The cliffs: on the higher plateau, a lobe that's solid rock all the way down to the lower
	-- plateau's meadow (Islands.placed adds it to the upper island's outline). `toward` is a point
	-- on the lower plateau the cliff faces: the stage's terrace sits on the cliff's lip that way,
	-- and its gate at the cliff's foot.
	layout.cliffs = {
		{ upper = "Windmill", lower = "Daisy", x = 60, z = -1080, r = 170, toward = { -10, -930 } },
		{ upper = "Hilltop", lower = "Windmill", x = 1000, z = -1000, r = 170, toward = { 930, -1110 } },
	}
	local tops = { Daisy = daisy.Y, Windmill = windmill.Y, Hilltop = hilltop.Y }
	local function cliffDir(cliff, turn: number?)
		local d = Vector3.new(cliff.toward[1] - cliff.x, 0, cliff.toward[2] - cliff.z).Unit
		if turn then
			d = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(d)
		end
		return d
	end
	local function onCliff(cliff, dist: number, turn: number?, top: number)
		local d = cliffDir(cliff, turn)
		return Vector3.new(cliff.x + d.X * dist, top, cliff.z + d.Z * dist)
	end
	for _, cliff in layout.cliffs do
		cliff.down = tops[cliff.upper] - tops[cliff.lower]
	end
	local spurCliff, summitCliff = layout.cliffs[1], layout.cliffs[2]

	-- The landing terraces on each cliff's lip (half over the edge, like the Loop's), and the stone
	-- gates at each cliff's foot where the Spur and Summit stages start (Connor is designing those).
	local function terrace(name, at: Vector3, size: number, extra)
		local pad = { name = name, x = at.X, z = at.Z, sx = size, sz = size, top = at.Y, color = "terrace" }
		for k, value in extra or {} do
			pad[k] = value
		end
		return pad
	end
	local spurLedge = terrace(
		"SpurLedge",
		onCliff(spurCliff, spurCliff.r + 3, nil, windmill.Y),
		12,
		{ checkpoint = true, zone = "Spur" }
	)
	local summitLedge = terrace(
		"SummitLedge",
		onCliff(summitCliff, summitCliff.r + 3, nil, hilltop.Y),
		12,
		{ checkpoint = true, zone = "Summit" }
	)
	local daisyGate = terrace("DaisySpurGate", onCliff(spurCliff, spurCliff.r + 28, nil, daisy.Y), 10)
	local windmillGate = terrace("WindmillSummitGate", onCliff(summitCliff, summitCliff.r + 28, nil, windmill.Y), 10)
	layout.gates = { daisyGate, windmillGate }

	-- Stray nooks: the Loop's is the Waterfall Cave in Daisy's west cliff (Islands.Layer1.Daisy.cave,
	-- its floor 20 under the meadow); the Spur's and Summit's wait on the meadow by their terraces.
	local function islandNook(name, x, z, top)
		return { name = name, x = x, z = z, sx = 6, sz = 6, top = top, onIsland = true }
	end
	local loopNook = islandNook("Loop_Nook", daisy.X - 314, daisy.Z + 50, daisy.Y - 20)
	local function inward(ledge, cliff, dist)
		local d = cliffDir(cliff)
		return ledge.x - d.X * dist, ledge.z - d.Z * dist
	end
	local sx, sz = inward(spurLedge, spurCliff, 40)
	local spurNook = islandNook("Spur_Nook", sx + 24, sz - 10, windmill.Y)
	local hx, hz = inward(summitLedge, summitCliff, 40)
	local summitNook = islandNook("Summit_Nook", hx + 20, hz + 14, hilltop.Y)

	-- Instant deposit boxes (Connor, 2026-12-14): a cloud mailbox by each zone's landing terrace.
	-- Drop a carried critter in and it's banked like a nest delivery (CarryService), and you keep
	-- hunting. Positions are on flat meadow, off the paths (island-local offsets).
	layout.depositBoxes = {
		{ zone = "Loop", x = daisy.X - 14, z = daisy.Z + 234, top = daisy.Y, facing = v(-46.5, daisy.Y, -202) },
		{ zone = "Spur", x = windmill.X - 445, z = windmill.Z + 395, top = windmill.Y },
		{ zone = "Summit", x = hilltop.X - 145, z = hilltop.Z - 484, top = hilltop.Y },
	}
	layout.depositBoxes[2].facing = v(spurLedge.x, windmill.Y, spurLedge.z)
	layout.depositBoxes[3].facing = v(summitLedge.x, hilltop.Y, summitLedge.z)

	-- The cloud lake's POIs -------------------------------------------------------------------------
	-- Giant Cloud Mound: a wide soft cloud in the lake's middle with a trampoline on top. It bounces
	-- you straight up (MoundBounce studs) but the apex stays well under Daisy's meadow and every rim
	-- is 300+ studs away, so it can never skip the course (GrayboxBuilder.auditLake checks both).
	layout.mound = {
		center = lake,
		radius = 46,
		top = B1 + 14,
		trampolineRadius = 17,
		bounce = 70, -- studs of rise above the trampoline at the top of a bounce
	}
	-- Cloud hops: two lanes of springy clouds between the plaza edge and the mound. Each cloud tosses
	-- you onto the next (the client works out the arc), so a lane takes a few seconds. Out: plaza ->
	-- mound. Back: mound -> plaza, and Daisy's Lake Leap lands on it too.
	local laneBearing = math.rad(46)
	local plazaPoint = v(235 * math.sin(laneBearing), B1, -235 * math.cos(laneBearing))
	local flat = Vector3.new(lake.X - plazaPoint.X, 0, lake.Z - plazaPoint.Z)
	local laneLength = flat.Magnitude
	local along = flat.Unit
	local side = Vector3.new(-along.Z, 0, along.X) -- toward the east; Daisy is on the -side
	local LANE_TOP = B1 + 12
	local function lanePoint(s: number, offset: number, top: number): Vector3
		local p = plazaPoint + along * s + side * offset
		return Vector3.new(p.X, top, p.Z)
	end
	local HOP_UP = 90
	local outPads = {}
	table.insert(outPads, { name = "HopOut00", at = lanePoint(0, 14, B1 + 1), size = 14 })
	for k = 1, 10 do
		table.insert(
			outPads,
			{ name = string.format("HopOut%02d", k), at = lanePoint(58 * k, 14, LANE_TOP), size = 12 }
		)
	end
	local moundLanding = Vector3.new(lake.X - along.X * 30, layout.mound.top, lake.Z - along.Z * 30)
	for i, pad in outPads do
		pad.hopTo = if i < #outPads then outPads[i + 1].at else moundLanding
		pad.hopUp = HOP_UP
	end
	local LEAP_S = 153
	local backPads = {}
	table.insert(
		backPads,
		{ name = "HopBack01", at = lanePoint(laneLength - layout.mound.radius - 8, -14, LANE_TOP), size = 14 }
	)
	for k = 11, 1, -1 do
		local leap = 51 * k == LEAP_S
		table.insert(backPads, {
			name = if leap then "HopBack_LeapLanding" else string.format("HopBack%02d", 13 - k),
			at = lanePoint(51 * k, -14, LANE_TOP),
			size = if leap then 26 else 12,
		})
	end
	local plazaLanding = lanePoint(-10, -14, B1)
	for i, pad in backPads do
		pad.hopTo = if i < #backPads then backPads[i + 1].at else plazaLanding
		pad.hopUp = HOP_UP
	end
	layout.hops = { out = outPads, back = backPads, plazaLanding = plazaLanding, along = along, side = side }

	-- Lake Leap: a wooden dock off Daisy's east rim, right over the back lane's big landing cloud.
	-- Walk off the end and drop onto it; it tosses you on toward the plaza.
	local leapPad = backPads[13 - LEAP_S / 51]
	local leapDir = Vector3.new(leapPad.at.X - daisy.X, 0, leapPad.at.Z - daisy.Z).Unit
	layout.lakeLeap = {
		from = Vector3.new(daisy.X + leapDir.X * (R - 10), daisy.Y, daisy.Z + leapDir.Z * (R - 10)),
		to = Vector3.new(daisy.X + leapDir.X * (R + 12), daisy.Y, daisy.Z + leapDir.Z * (R + 12)),
		width = 8,
		landing = leapPad.at,
	}

	-- Hill Slide: from Hilltop's south tip all the way down to the plaza's east edge. Standing on it
	-- carries you down (the client pushes you along at SlideSpeed); a short flat run-out at the end.
	local slideEndBearing = math.rad(72)
	local slideEnd = v(246 * math.sin(slideEndBearing), B1 + 0.6, -246 * math.cos(slideEndBearing))
	local slideStart = v(hilltop.X, hilltop.Y, hilltop.Z + R + 2)
	local runDir = Vector3.new(slideEnd.X - slideStart.X, 0, slideEnd.Z - slideStart.Z).Unit
	layout.slide = {
		top = slideStart - runDir * 14, -- the start platform's middle, on the meadow
		start = slideStart,
		rampEnd = Vector3.new(slideEnd.X - runDir.X * 30, B1 + 2, slideEnd.Z - runDir.Z * 30),
		finish = slideEnd,
		width = 10,
		speed = 85,
	}

	-- The plaza's invisible wall opens where the hop lanes and the slide come in (HubGround).
	layout.wallGaps = {
		{ x = plazaPoint.X, z = plazaPoint.Z, width = 80 },
		{ x = 257 * math.sin(slideEndBearing), z = -257 * math.cos(slideEndBearing), width = 30 },
	}

	-- Sky Swing on Windmill's north rim (scenery: the seat swings on every player's device).
	layout.skySwing = { x = windmill.X, z = windmill.Z - 228, top = windmill.Y, facing = v(0, 0, -1) }

	-- Places the island builders keep scenery off (world x, z, radius).
	layout.keepClear = {
		{ layout.slide.top.X, layout.slide.top.Z, 18 },
		{ layout.lakeLeap.from.X, layout.lakeLeap.from.Z, 16 },
		{ layout.skySwing.x, layout.skySwing.z, 20 },
		{ loopLedge.x, loopLedge.z, 14 },
		{ layout.lakeLeap.to.X, layout.lakeLeap.to.Z, 12 },
	}
	for _, box in layout.depositBoxes do
		table.insert(layout.keepClear, { box.x, box.z, 10 })
	end
	for _, pad in { spurLedge, summitLedge, daisyGate, windmillGate } do
		table.insert(layout.keepClear, { pad.x, pad.z, 14 })
	end

	-- Catch clouds (min, max corners), low over the ground (top 3.8): one sea under the whole
	-- crescent and the lake, reaching 200 studs past it, plus the strip under the Loop's stones. The
	-- plaza's ground (z > -200) stays clear. Past the hub's Baseplate the sea's floor is the only floor.
	layout.catchClouds = {
		{ name = "CatchCloud_Sea", min = v(-560, B1 - 6, -1780), max = v(1600, B1 + 3.8, -200) },
		-- 4.2, not 3.8: the plaza's paved path to the start pad runs under these stones, and a
		-- character standing on it has its root at ~3.8 (found 2026-12-14: a fall off the climb
		-- landed on the path just over a 3.8 top and kept its critter). The start pad's root is 4.4.
		{ name = "CatchCloud_LoopStones", min = v(-52, B1 - 6, -200), max = v(40, B1 + 4.2, -171) },
	}

	-- Extra route zones (the drop rule's "on the course" boxes): the Waterfall Cave under Daisy's
	-- west rim, the Lake Leap's drop, and the lanes, mound and slide (oriented boxes, built by
	-- Layer1Pois from the specs above).
	layout.routeBoxes = {
		{
			name = "WaterfallCave",
			min = v(daisy.X - 336, daisy.Y - 24, daisy.Z + 28),
			max = v(daisy.X - 256, daisy.Y + 4, daisy.Z + 72),
		},
	}
	do
		local a, b = layout.lakeLeap.to, leapPad.at
		table.insert(layout.routeBoxes, {
			name = "LakeLeapDrop",
			min = v(math.min(a.X, b.X) - 14, LANE_TOP - 3, math.min(a.Z, b.Z) - 14),
			max = v(math.max(a.X, b.X) + 14, daisy.Y + 12, math.max(a.Z, b.Z) + 14),
		})
	end

	local function walkway(name, ledge, from: Vector3, to: Vector3, dropTo: Vector3)
		return {
			name = name,
			from = ledge.name,
			top = ledge.top,
			width = 6,
			lipHeight = 1,
			points = { from, to },
			dropTo = dropTo,
		}
	end
	-- Ways down: a short walkway off each cliff's lip, 35 degrees round from the stage's face, out
	-- over the plateau below. Walk off the end and drop 200 studs onto it (a route zone, so a carried
	-- critter rides down with you).
	local function wayDown(name, cliff, ledge, upperTop, lowerTop)
		return walkway(
			name,
			ledge,
			onCliff(cliff, cliff.r - 10, -35, upperTop),
			onCliff(cliff, cliff.r + 16, -35, upperTop),
			onCliff(cliff, cliff.r + 22, -35, lowerTop)
		)
	end
	local function wayArch(cliff, top)
		local a = onCliff(cliff, cliff.r - 10, -35, top)
		local d = cliffDir(cliff, -35)
		local across = Vector3.new(-d.Z, 0, d.X) * 3.5
		return { a - across, a + across }
	end
	-- A stage arch across a gate, facing the cliff.
	local function gateArch(gate, cliff)
		local d = cliffDir(cliff)
		local across = Vector3.new(-d.Z, 0, d.X) * 3.5
		local at = Vector3.new(gate.x + d.X * 5, gate.top, gate.z + d.Z * 5)
		return { at - across, at + across }
	end

	layout.zones = {
		{
			name = "Loop",
			title = "Daisy Loop",
			island = "Daisy",
			pips = 1,
			color = "loopArch",
			pads = {}, -- the Loop's pads are layout.climb
			ledge = loopLedge,
			nooks = { loopNook },
			arch = { v(-66, climb[1].top, -193.5), v(-66, climb[1].top, -186.5) },
		},
		{
			name = "Spur",
			title = "Windmill Spur",
			island = "Windmill",
			pips = 2,
			color = "spurArch",
			pads = { spurLedge },
			ledge = spurLedge,
			nooks = { spurNook },
			arch = gateArch(daisyGate, spurCliff),
			wayDown = wayDown("SpurWayDown", spurCliff, spurLedge, windmill.Y, daisy.Y),
			wayDownArch = wayArch(spurCliff, windmill.Y),
			wayDownText = "walk off the end: a long drop to Daisy",
		},
		{
			name = "Summit",
			title = "Hilltop Summit",
			island = "Hilltop",
			pips = 3,
			color = "summitArch",
			pads = { summitLedge },
			ledge = summitLedge,
			nooks = { summitNook },
			arch = gateArch(windmillGate, summitCliff),
			wayDown = wayDown("SummitWayDown", summitCliff, summitLedge, hilltop.Y, windmill.Y),
			wayDownArch = wayArch(summitCliff, hilltop.Y),
			wayDownText = "walk off the end: a long drop to Windmill",
		},
	}
	for _, zone in layout.zones do
		if zone.wayDown then
			local start = zone.wayDown.points[1]
			table.insert(layout.keepClear, { start.X, start.Z, 12 })
		end
	end
	layout.zoneBoard = { x = -40, z = -178, top = B1 }
end

-- Layer 2: Kite Cliffs, layout B "Terraced Kite Town" -----------------------------------------------
--
-- One island (Connor's pick, 2026-12-15; docs/layer2-kite-town.md): a kite-makers' town stacked up
-- the south face of a mountain. The town is the climb: the course hops from rooftop to rooftop up
-- the streets, with string bridges between some roofs, and a bare rock peak on top. Five tiers, each
-- a plateau (Islands.Layer2) whose cliff stands on the one below, like a wedding cake pushed north:
--
--   Town         L        the broad south skirt: the lower town. The Sky Spring lands on its south
--                         edge; the Home Cloud is off its south-east rim. Loop critters hide among
--                         the drying lines on its west side.
--   TerraceLow   L + 60   upper town, first terrace. The Loop ends on its lip.
--   TerraceHigh  L + 128  upper town, second terrace (the Spur's rest pad is on its lip). Spur
--                         critters hide on its east rooftops' streets.
--   Shoulders    L + 200  the mountain's shoulders: the kite field (west) and the sail-loft lookout
--                         (east). The Spur ends on their lip.
--   Peak         L + 400  the bare rock peak and its crow's nest. The Summit ends on its lip; Summit
--                         critters hide up there.
--
-- L is the Sky Spring's landing ledge (Config.World.Layers[2].baseY). Every tier top is on the 4-stud
-- terrain grid. Rooftops are course pieces: plain blocks from their tier's street up to a roof at a
-- half-storey (4.5) multiple, footprints 12/16/20 wide by 14 deep (the kite-workshop kit replaces
-- them later). Each tier's rim passes through the spawn ledge (or rest pad) that ends the stage
-- below it, so the ledges sit on the lips like layer 1's terraces.

local L = B2
local TIERS = {
	Town = L,
	TerraceLow = L + 60,
	TerraceHigh = L + 128,
	Shoulders = L + 200,
	Peak = L + 400,
}
local ROOF_DEPTH = 14
-- Each tier's outline includes the tier above it grown by this much, so every tier shows as a ring.
local RING = 30
-- A spawn ledge or rest pad sits this far into the tier above (the rest hangs over the lip).
local LIP_OVERLAP = 3

Layouts.Layer2 = {
	index = 2,
	folder = "Layer2_KiteCliffs",
	base = B2,
	style = "float",
	species = "Flitwing",
	tiers = TIERS,
	-- Where a full Sky Spring launch lands (SkySpringService), and where the return cloud takes you.
	landing = { name = "LandingLedge", x = -18, z = -22, sx = 16, sz = 12, top = B2 },
	-- Below the threshold, a launch falls short onto this cloud (ShortfallMax + 20 below the ledge).
	shortfallCloud = { x = -18, z = -26, sx = 40, sz = 40 },
	climb = {}, -- layout B: the course is in `zones`
	spawnOffsets = {},
	boardTitle = "KITE CLIFFS · 3 ZONES",
}

do
	local layout = Layouts.Layer2
	local landing = layout.landing

	-- The gap each band uses for a rooftop step: Safe climbs a half storey over 3 (the band allows
	-- 3.25 at +4.5) or hops 4 flat; Standard climbs over 5 (its limit at +4.5) or hops 6 flat.
	local function gapFor(band: string, rise: number): number?
		if band == "Safe" then
			return if rise > 4 then 3 elseif rise > 2 then 3.5 else 4
		elseif band == "Standard" then
			return if rise > 4 then 5 elseif rise > 2 then 5.25 else 6
		end
		return nil -- the band's own gap
	end

	-- Lays a stage's rooftops. Each step is { band, dir, rise, width } (a rooftop, `width` along the
	-- street by ROOF_DEPTH), { "beam", dir, length } (a string bridge) or { "walk", dir, width } (the
	-- rooftop at the far end of a bridge, level with it).
	local function roofs(c, prefix: string, ground: number, steps)
		for i, step in steps do
			local name = string.format("%s%02d", prefix, i)
			local kind, dir = step[1], step[2]
			if kind == "beam" then
				c.beam(name .. "_String", dir, step[3])
			elseif kind == "walk" then
				c.walk(name, dir, { size = { step[3], ROOF_DEPTH }, bottom = ground, color = "roof" })
			else
				c.jump(name, dir, kind, step[3], {
					size = { step[4], ROOF_DEPTH },
					gap = gapFor(kind, step[3]),
					bottom = ground,
					color = "roof",
				})
			end
		end
	end

	-- The Loop (lower town): 17 rooftops in three streets from the landing ledge up to the first
	-- terrace's lip. Safe band, half-storey steps, two sprint gaps (6.5 flat, 12-16 studs of roof to
	-- run up on).
	local loop = ObbyKit.course(landing, "Loop")
	roofs(loop, "Loop_Roof", TIERS.Town, {
		{ "Safe", "N", 4.5, 16 },
		{ "Safe", "E", 4.5, 12 },
		{ "Safe", "E", 4.5, 20 },
		{ "Safe", "E", 0, 16 },
		{ "SprintSafe", "E", 0, 16 },
		{ "Safe", "N", 4.5, 16 },
		{ "Safe", "W", 4.5, 12 },
		{ "Safe", "W", 4.5, 16 },
		{ "Safe", "W", 0, 20 },
		{ "Safe", "W", 4.5, 12 },
		{ "Safe", "W", 4.5, 16 },
		{ "Safe", "N", 4.5, 16 },
		{ "Safe", "E", 4.5, 12 },
		{ "SprintSafe", "E", 0, 16 },
		{ "Safe", "E", 4.5, 16 },
		{ "Safe", "E", 4.5, 20 },
		{ "Safe", "E", 4.5, 12 },
	})
	local loopLedge = loop.ledge(
		"Loop_Ledge",
		"N",
		"Safe",
		TIERS.TerraceLow - loop.last.top,
		{ size = { 16, 12 }, color = "terrace" }
	)

	-- The Spur (upper town): rooftops on the first terrace up to the second terrace's lip (the rest
	-- pad), then rooftops on the second terrace up to the shoulders' lip. About half Standard, with
	-- string bridges (2-stud beams) between some roofs.
	local spur = ObbyKit.course(loopLedge, "Spur")
	roofs(spur, "Spur_Low", TIERS.TerraceLow, {
		{ "Standard", "N", 4.5, 16 },
		{ "Safe", "W", 4.5, 12 },
		{ "Standard", "W", 4.5, 16 },
		{ "beam", "W", 8 },
		{ "walk", "W", 12 },
		{ "Standard", "W", 4.5, 16 },
		{ "Safe", "N", 4.5, 16 },
		{ "Standard", "E", 4.5, 12 },
		{ "Safe", "E", 4.5, 20 },
		{ "Standard", "E", 0, 12 },
		{ "Safe", "E", 4.5, 16 },
		{ "Standard", "N", 4.5, 16 },
		{ "beam", "W", 10 },
		{ "walk", "W", 16 },
		{ "Safe", "W", 4.5, 12 },
		{ "Standard", "W", 4.5, 16 },
		{ "Safe", "W", 4.5, 12 },
		{ "Standard", "N", 4.5, 16 },
		{ "Safe", "E", 4.5, 12 },
		{ "Standard", "E", 4.5, 16 },
	})
	local spurRest = spur.rest(
		"Spur_Rest",
		"N",
		"Safe",
		TIERS.TerraceHigh - spur.last.top,
		{ size = { 12, 10 }, color = "terrace", nook = false }
	)
	spurRest.zone = "Spur"
	roofs(spur, "Spur_High", TIERS.TerraceHigh, {
		{ "Safe", "N", 4.5, 16 },
		{ "Standard", "E", 4.5, 12 },
		{ "beam", "E", 8 },
		{ "walk", "E", 16 },
		{ "Safe", "E", 4.5, 12 },
		{ "Standard", "E", 4.5, 16 },
		{ "Standard", "N", 4.5, 16 },
		{ "Safe", "W", 4.5, 20 },
		{ "Standard", "W", 0, 12 },
		{ "Standard", "W", 4.5, 16 },
		{ "Safe", "W", 4.5, 12 },
		{ "Standard", "N", 4.5, 12 },
		{ "beam", "E", 10 },
		{ "walk", "E", 16 },
		{ "Standard", "E", 4.5, 16 },
		{ "Safe", "E", 4.5, 12 },
		{ "Standard", "E", 4.5, 16 },
		{ "Safe", "N", 4.5, 16 },
		{ "Standard", "W", 4.5, 12 },
		{ "Safe", "W", 4.5, 16 },
	})
	local spurLedge = spur.ledge(
		"Spur_Ledge",
		"N",
		"Standard",
		TIERS.Shoulders - spur.last.top,
		{ size = { 16, 12 }, color = "terrace", gap = 5 }
	)

	-- The Summit (the bare peak): rock ledges floating in front of the peak's south face, a
	-- switchback in two lanes (rows run east and west, each turn hops between the lanes). Standard
	-- throughout (half-storey rises over 5-stud gaps onto 4x4 ledges), plus two Tight flat jumps (7.5
	-- onto 3x3). Up to the crow's-nest lip.
	local summit = ObbyKit.course(spurLedge, "Summit")
	local ROW_RISES = { 5, 4, 5, 4, 5, 4, 5, 4 } -- with the first jump and 7 turns: 44 rises of 4.5
	local TIGHT_AFTER = { [3] = 2, [6] = 3 } -- row -> in-row ledge the Tight flat jump follows
	local n = 1
	local function rock(dir: string, band: string, rise: number, opts)
		local o = opts or {}
		o.color = "rock"
		o.gap = o.gap or gapFor(band, rise)
		summit.jump(string.format("Summit_Rock%02d", n), dir, band, rise, o)
		n += 1
	end
	rock("N", "Standard", 4.5)
	-- Rows start west, so the switchback drifts toward the island's middle and the peak stands
	-- north-centre.
	local dir, lane = "W", "A"
	for row, count in ROW_RISES do
		for k = 1, count do
			rock(dir, "Standard", 4.5)
			if TIGHT_AFTER[row] == k then
				rock(dir, "Tight", 0, { size = { 3, 3 } })
			end
		end
		if row < #ROW_RISES then
			rock(if lane == "A" then "N" else "S", "Standard", 4.5)
			lane = if lane == "A" then "B" else "A"
			dir = if dir == "W" then "E" else "W"
		end
	end
	assert(lane == "B", "the Summit's last row must be in the inner lane")
	local summitLedge = summit.ledge(
		"Summit_Ledge",
		"N",
		"Standard",
		TIERS.Peak - summit.last.top,
		{ size = { 16, 12 }, color = "terrace", gap = 5 }
	)

	-- Tier outlines (world x, z, r; `down` = studs of solid cliff down to the tier below). Each
	-- tier's main lobe is centred straight north of the ledge on its lip, so its rim is furthest
	-- south there and recedes from the course everywhere else.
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
	local function withDown(lobe, down: number?)
		lobe.down = down
		return lobe
	end
	local function insideAny(lobes, x: number, z: number, margin: number): boolean
		for _, lobe in lobes do
			if (x - lobe[1]) ^ 2 + (z - lobe[2]) ^ 2 <= (lobe[3] - margin) ^ 2 then
				return true
			end
		end
		return false
	end
	-- Streets: a rooftop that hangs past its tier's round rim gets a small bump of tier under it, so
	-- the rim follows the street (GrayboxBuilder.auditTiers checks nothing else ends up in rock).
	local allPads = {}
	for _, list in { loop.pads, spur.pads, summit.pads } do
		for _, pad in list do
			table.insert(allPads, pad)
		end
	end
	local function streets(lobes, top: number, down: number?)
		for _, pad in allPads do
			if pad.bottom ~= top then
				continue
			end
			local hx, hz = pad.sx / 2, pad.sz / 2
			for _, c in { { -hx, -hz }, { hx, -hz }, { -hx, hz }, { hx, hz } } do
				if not insideAny(lobes, pad.x + c[1], pad.z + c[2], 1.5) then
					table.insert(lobes, { pad.x, pad.z, math.sqrt(hx * hx + hz * hz) + 4, down = down })
					break
				end
			end
		end
		return lobes
	end
	local peakMain = through(summitLedge, 55)
	local peakLobes = {
		withDown(peakMain, TIERS.Peak - TIERS.Shoulders),
		withDown({ peakMain[1] + 10, peakMain[2] - 40, 40 }, TIERS.Peak - TIERS.Shoulders),
	}
	local shoulderMain = through(spurLedge, 110)
	local shoulderDown = TIERS.Shoulders - TIERS.TerraceHigh
	local kiteField = { shoulderMain[1] - 150, shoulderMain[2] + 10, 70 }
	local sailLoft = { shoulderMain[1] + 145, shoulderMain[2] + 10, 60 }
	local shoulderLobes = {
		withDown(shoulderMain, shoulderDown),
		withDown(kiteField, shoulderDown),
		withDown(sailLoft, shoulderDown),
	}
	for _, lobe in grown(peakLobes, shoulderDown) do
		table.insert(shoulderLobes, lobe)
	end
	local highDown = TIERS.TerraceHigh - TIERS.TerraceLow
	-- The second terrace's east streets (the Spur's hunt), east of its rooftops.
	local eastStreets = { spurRest.x + 170, spurRest.z - 55, 75 }
	local highLobes = { withDown(through(spurRest, 160), highDown), withDown(eastStreets, highDown) }
	for _, lobe in grown(shoulderLobes, highDown) do
		table.insert(highLobes, lobe)
	end
	streets(highLobes, TIERS.TerraceHigh, highDown)
	local lowDown = TIERS.TerraceLow - TIERS.Town
	local lowLobes = { withDown(through(loopLedge, 200), lowDown) }
	for _, lobe in grown(highLobes, lowDown) do
		table.insert(lowLobes, lobe)
	end
	streets(lowLobes, TIERS.TerraceLow, lowDown)
	-- The town skirt: its rim passes just behind the landing ledge, centred east of it so the skirt
	-- is broad; plus a west lobe for the drying greens and an east one for the Home Cloud's rim.
	local townMain = { 30, landing.z - landing.sz / 2 + 1.5 - math.sqrt(260 ^ 2 - (landing.x - 30) ^ 2), 260 }
	local townLobes = {
		townMain,
		{ townMain[1] - 190, townMain[2] + 120, 90 },
		{ townMain[1] + 180, townMain[2] + 110, 90 },
	}
	for _, lobe in grown(lowLobes) do
		table.insert(townLobes, lobe)
	end
	layout.islandLobes = {
		Town = townLobes,
		TerraceLow = lowLobes,
		TerraceHigh = highLobes,
		Shoulders = shoulderLobes,
		Peak = peakLobes,
	}
	layout.islandCenters = {
		Town = v(townMain[1], TIERS.Town, townMain[2]),
		TerraceLow = v(lowLobes[1][1], TIERS.TerraceLow, lowLobes[1][2]),
		TerraceHigh = v(highLobes[1][1], TIERS.TerraceHigh, highLobes[1][2]),
		Shoulders = v(shoulderMain[1], TIERS.Shoulders, shoulderMain[2]),
		Peak = v(peakMain[1], TIERS.Peak, peakMain[2]),
	}
	-- Hiding spots (world x, z; Islands.Layer2 makes them island-local): three hunt clusters of five,
	-- each spot marked by a kite post. Loop: the drying greens on the lower town's west side.
	-- Spur: the second terrace's east streets. Summit: round the crow's nest on the peak.
	local function around(cx: number, cz: number, offsets, note: string)
		local out = {}
		for _, o in offsets do
			table.insert(out, { cx + o[1], cz + o[2], note = note })
		end
		return out
	end
	local town = townLobes[2]
	local peak = peakMain
	layout.hideSpots = {
		Town = around(
			town[1] + 10,
			town[2] + 10,
			{ { 30, 40 }, { -5, 25 }, { -40, 5 }, { 0, -30 }, { 40, -10 } },
			"lower town drying greens"
		),
		TerraceHigh = around(
			eastStreets[1],
			eastStreets[2],
			{ { -25, -20 }, { 20, -30 }, { -15, 25 }, { 30, 15 }, { 0, -2 } },
			"upper terrace east streets"
		),
		Peak = around(
			peak[1],
			peak[2],
			{ { -30, 5 }, { 30, -5 }, { -20, -40 }, { 20, -55 }, { 5, 25 } },
			"on the peak, round the crow's nest"
		),
	}
	-- Stray nooks: a spot just off each cluster.
	layout.strayNooks = {
		Loop = { town[1] + 45, town[2] + 45 },
		Spur = { eastStreets[1] + 40, eastStreets[2] - 5 },
		Summit = { peak[1] - 35, peak[2] - 25 },
	}
	layout.crowsNest = { x = peak[1], z = peak[2] - 15, top = TIERS.Peak }
	layout.kiteField = { x = kiteField[1], z = kiteField[2], r = kiteField[3], top = TIERS.Shoulders }
	layout.sailLoft = { x = sailLoft[1], z = sailLoft[2], r = sailLoft[3], top = TIERS.Shoulders }

	-- Which tier a stage's rooftops stand on (GrayboxBuilder.auditTiers checks each one is on it).
	layout.tierOrder = { "Town", "TerraceLow", "TerraceHigh", "Shoulders", "Peak" }

	-- Home deck and Home Cloud: off the town's south-east rim. Step on the cloud to ride to the plaza.
	local se = Vector3.new(1, 0, 1).Unit
	local deckAt = Vector3.new(townMain[1], 0, townMain[2]) + se * (townMain[3] + 2)
	layout.deck = { name = "HomeDeck", x = deckAt.X, z = deckAt.Z, sx = 24, sz = 16, top = L }
	layout.homeCloud = { name = "HomeCloud", x = deckAt.X + 4, z = deckAt.Z + 3, sx = 8, sz = 8, top = L + 0.6 }

	-- Stage arches: across the first jump of each stage, on the pad it leaves.
	local function archOn(pad)
		local z = pad.z - pad.sz / 2 + 1
		return { v(pad.x - 3.5, pad.top, z), v(pad.x + 3.5, pad.top, z) }
	end

	-- Ways down: a walkway off the side of each spawn ledge along the lip, out past the stage's
	-- rooftops, then a drop onto the tier below (a route zone, so a carried critter rides down).
	local function stageExtent(pads, ground: number?)
		local minX, maxX = math.huge, -math.huge
		for _, pad in pads do
			if ground == nil or pad.bottom == ground or pad.bottom == nil then
				minX = math.min(minX, pad.x - pad.sx / 2)
				maxX = math.max(maxX, pad.x + pad.sx / 2)
			end
		end
		return minX, maxX
	end
	local function wayDown(name, ledge, side: number, pads, lowerTop: number)
		local minX, maxX = stageExtent(pads)
		local edge = ledge.x + side * ledge.sx / 2
		local endX = if side > 0 then maxX + 18 else minX - 18
		local z = ledge.z + 1
		return {
			name = name,
			from = ledge.name,
			top = ledge.top,
			width = 6,
			lipHeight = 1,
			points = { v(edge, ledge.top, z), v(endX, ledge.top, z) },
			dropTo = v(endX + side * 6, lowerTop, z + 4),
		}
	end
	local function wayArch(spec)
		local a = spec.points[1]
		local d = (spec.points[2] - a).Unit
		a += d * 3
		local across = Vector3.new(-d.Z, 0, d.X) * 3.5
		return { a - across, a + across }
	end

	-- Hide spots, deposit boxes and stray nooks are in Islands.Layer2 (island-local); these are the
	-- stages.
	local loopWay = wayDown("LoopWayDown", loopLedge, 1, loop.pads, TIERS.Town)
	local spurWay = wayDown("SpurWayDown", spurLedge, 1, spur.pads, TIERS.TerraceHigh)
	local summitWay = wayDown("SummitWayDown", summitLedge, 1, summit.pads, TIERS.Shoulders)

	-- A deposit box (Cloud Mailbox) on the meadow beside each spawn ledge: in from the lip, on the
	-- side away from the way down.
	local tierLobes = {}
	for name, top in TIERS do
		tierLobes[top] = layout.islandLobes[name]
	end
	-- On the tier at `top` (4 in from its rim), clear of every higher tier, and `clear` studs from
	-- every course piece that reaches down near that height.
	local function openMeadow(x: number, z: number, top: number, clear: number): boolean
		if not insideAny(tierLobes[top], x, z, 4) then
			return false
		end
		for t, lobes in tierLobes do
			if t > top and insideAny(lobes, x, z, -4) then
				return false
			end
		end
		for _, pad in allPads do
			local dx = math.max(math.abs(x - pad.x) - pad.sx / 2, 0)
			local dz = math.max(math.abs(z - pad.z) - pad.sz / 2, 0)
			if math.sqrt(dx * dx + dz * dz) < clear and (pad.bottom or pad.top - 3) <= top + 12 then
				return false
			end
		end
		return true
	end
	local function boxBeside(zone, ledge, side: number)
		-- Try spots round the ledge on its meadow, nearest first, favouring `side`.
		for _, d in { 8, 12, 16, 20, 26, 32 } do
			for _, o in { { side, -1 }, { side, -0.5 }, { -side, -1 }, { side, 0 }, { -side, -0.5 }, { 0, -1 } } do
				local x = ledge.x + o[1] * (ledge.sx / 2 + d)
				local z = ledge.z - ledge.sz / 2 + o[2] * d
				if openMeadow(x, z, ledge.top, 5) then
					return {
						zone = zone,
						layer = 2,
						x = x,
						z = z,
						top = ledge.top,
						facing = v(ledge.x, ledge.top, ledge.z),
					}
				end
			end
		end
		error("no meadow for the " .. zone .. " deposit box")
	end
	layout.depositBoxes = {
		boxBeside("Loop", loopLedge, -1),
		boxBeside("Spur", spurLedge, -1),
		boxBeside("Summit", summitLedge, -1),
	}

	local function nookAt(zone: string, top: number)
		local at = layout.strayNooks[zone]
		return { name = zone .. "_Nook", x = at[1], z = at[2], sx = 6, sz = 6, top = top, onIsland = true }
	end

	layout.zones = {
		{
			name = "Loop",
			title = "Kite Town Loop",
			island = "Town",
			anchor = landing.name,
			pips = 1,
			color = "loopArch",
			pads = loop.pads,
			ledge = loopLedge,
			nooks = { nookAt("Loop", TIERS.Town) },
			arch = archOn(landing),
			wayDown = loopWay,
			wayDownArch = wayArch(loopWay),
			wayDownText = "walk off the end: drop to the lower town",
			extraIslands = { { name = "TerraceLow", anchor = loopLedge.name } },
		},
		{
			name = "Spur",
			title = "Rooftop Strings Spur",
			island = "TerraceHigh",
			anchor = spurRest.name,
			pips = 2,
			color = "spurArch",
			pads = spur.pads,
			ledge = spurLedge,
			nooks = { nookAt("Spur", TIERS.TerraceHigh) },
			arch = archOn(loopLedge),
			wayDown = spurWay,
			wayDownArch = wayArch(spurWay),
			wayDownText = "walk off the end: drop to the upper terrace",
			extraIslands = { { name = "Shoulders", anchor = spurLedge.name } },
		},
		{
			name = "Summit",
			title = "Crow's Nest Summit",
			island = "Peak",
			anchor = summitLedge.name,
			pips = 3,
			color = "summitArch",
			pads = summit.pads,
			ledge = summitLedge,
			nooks = { nookAt("Summit", TIERS.Peak) },
			arch = archOn(spurLedge),
			wayDown = summitWay,
			wayDownArch = wayArch(summitWay),
			wayDownText = "walk off the end: a long drop to the kite field",
		},
	}

	-- Places the island builders keep scenery off (world x, z, radius): every course piece, the
	-- landing, the deck, the boxes and the ways down.
	layout.keepClear = {
		{ landing.x, landing.z, 12 },
		{ layout.deck.x, layout.deck.z, 16 },
	}
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			table.insert(layout.keepClear, { pad.x, pad.z, math.max(pad.sx, pad.sz) / 2 + 3 })
		end
		for _, p in zone.wayDown.points do
			table.insert(layout.keepClear, { p.X, p.Z, 8 })
		end
		table.insert(layout.keepClear, { zone.wayDown.dropTo.X, zone.wayDown.dropTo.Z, 10 })
	end
	for _, box in layout.depositBoxes do
		table.insert(layout.keepClear, { box.x, box.z, 8 })
	end

	-- The zone board, on the lower town's street just west of the first rooftop.
	layout.zoneBoard = { x = landing.x - 18, z = landing.z - 16, top = L }

	-- Catch clouds: the CatchCloud volume (drop rule) from 60 to 8 below the town, round the whole
	-- island and 150 studs past it, and a soft cloud floor 50 below that returns you to the landing
	-- ledge. They leave out the Sky Spring's flight column and the fall-short descent (x < -6,
	-- z > -32), as before.
	local minX, maxX = townMain[1] - 480, townMain[1] + 480
	layout.catchClouds = {
		{ name = "CatchCloud_North", min = v(minX, B2 - 60, townMain[2] - 480), max = v(maxX, B2 - 8, -32) },
		{ name = "CatchCloud_South", min = v(-6, B2 - 60, -32), max = v(maxX, B2 - 8, 150) },
		{ name = "CatchCloud_SouthWest", min = v(minX, B2 - 60, -32), max = v(-60, B2 - 8, 150) },
	}
	layout.returnCloudTop = B2 - 50
end

return Layouts
