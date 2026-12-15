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

-- Layer 2: Kite Cliffs, floating at Config.World.Layers[2].baseY above the plaza ---------------------

-- Layer 2 opens with an easy run of jumps off the Sky Spring's landing ledge, then introduces a truss
-- climb on its own (a safe pad below, a big landing on top, no jump-offs from it), then a combo
-- (jump, turn, jump), the hardest jump (gap 4, +4, 5x5) at ~80% of the way, and an easy finish onto
-- the critter ledge. Safe band throughout (gaps 3-4.5, rises at most 4, landings 5x5 or bigger).
Layouts.Layer2 = {
	index = 2,
	folder = "Layer2_KiteCliffs",
	base = B2,
	style = "float",
	species = "Flitwing",
	-- Where a full Sky Spring launch lands (SkySpringService), and where the catch cloud returns you.
	landing = { name = "LandingLedge", x = -18, z = -22, sx = 16, sz = 12, top = B2 },
	-- The landing ledge, a bridge east, and the Home deck where both ways down end.
	bridge = { name = "Bridge", x = -4, z = -22, sx = 12, sz = 6, top = B2 },
	deck = { name = "HomeDeck", x = 14, z = -22, sx = 24, sz = 14, top = B2 },
	homeCloud = { name = "HomeCloud", x = 14, z = -22, sx = 8, sz = 8, top = B2 + 0.6 },
	-- Below the threshold, a launch falls short onto this cloud (ShortfallMax + 20 below the ledge).
	shortfallCloud = { x = -18, z = -26, sx = 40, sz = 40 },
	climb = {
		{ name = "C1", x = -18, z = -34, sx = 6, sz = 6, top = B2 + 2, color = "climb" },
		{ name = "C2", x = -18, z = -43, sx = 6, sz = 6, top = B2 + 4, color = "climb" },
		{ name = "C3", x = -18, z = -52, sx = 6, sz = 6, top = B2 + 6, color = "climb" },
		{ name = "TrussPad", x = -18, z = -63, sx = 10, sz = 10, top = B2 + 7, color = "start" },
		-- The truss's top: a 16-stud cliff whose south face carries the truss.
		{
			name = "TrussTop",
			x = -18,
			z = -75,
			sx = 14,
			sz = 14,
			top = B2 + 23,
			bottom = B2 + 4,
			color = "cliff",
			truss = true,
		},
		{ name = "K1", x = -4, z = -75, sx = 6, sz = 6, top = B2 + 26, color = "climb" },
		{ name = "K2", x = -4, z = -85, sx = 6, sz = 6, top = B2 + 29, color = "climb" },
		{ name = "K3", x = 6, z = -85, sx = 5, sz = 5, top = B2 + 31, color = "climb" },
		-- The hardest jump: gap 4, +4, onto 5x5.
		{ name = "K4_Hard", x = 15, z = -85, sx = 5, sz = 5, top = B2 + 35, color = "twist" },
		{ name = "CritterLedge", x = 28.5, z = -85, sx = 16, sz = 12, top = B2 + 36, color = "ledge" },
	},
	-- The truss: on the TrussPad, against TrussTop's south face. Climbed by walking into it.
	truss = { name = "Truss", x = -18, z = -67, bottom = B2 + 7, top = B2 + 23 },
	-- An optional skill ledge (Tight band: a flat 7.5-stud gap) north of the critter ledge, with one
	-- spawn marker for better rare odds later (attribute SkillLedge = true).
	skillLedge = { name = "SkillLedge", x = 28.5, z = -101, sx = 5, sz = 5, top = B2 + 36, color = "twist" },
	-- Safe path: switchbacks east of the ledge, then a walkway west to the Home deck. 16+ studs from
	-- the fast drop. Ramps 16° or less. About 208 studs, ~3x the fast drop's time.
	safePath = {
		width = 6,
		lipHeight = 1,
		points = {
			v(36.5, B2 + 36, -85), -- the critter ledge's east edge
			v(46, B2 + 36, -85),
			v(46, B2 + 26, -50),
			v(57, B2 + 26, -50),
			v(57, B2 + 16, -85),
			v(68, B2 + 16, -85),
			v(68, B2 + 6, -50),
			v(68, B2 + 3, -22),
			v(26, B2 + 0, -22), -- the Home deck's east edge
		},
	},
	-- Fast drop: south off the ledge, five jumps DOWN, 5 studs each, over 6-stud gaps onto 4x4 pads
	-- (Standard band; a -5 jump reaches 10.5), then a step off the last pad down onto the Home deck.
	fastDrop = {
		{ name = "Fast01", x = 24, z = -71, sx = 4, sz = 4, top = B2 + 31 },
		{ name = "Fast02", x = 24, z = -61, sx = 4, sz = 4, top = B2 + 26 },
		{ name = "Fast03", x = 24, z = -51, sx = 4, sz = 4, top = B2 + 21 },
		{ name = "Fast04", x = 24, z = -41, sx = 4, sz = 4, top = B2 + 16 },
		{ name = "Fast05", x = 24, z = -31, sx = 4, sz = 4, top = B2 + 11 },
	},
	safeArch = { v(36.2, B2 + 36, -88.5), v(36.2, B2 + 36, -81.5) },
	fastArch = { v(20.5, B2 + 36, -79.2), v(27.5, B2 + 36, -79.2) },
	spawnOffsets = { v(-4, 0, 3), v(1, 0, -3), v(5, 0, 3) },
	-- Catch clouds under the layer: the CatchCloud volume (drop rule) from 60 to 8 below the base,
	-- and a soft cloud floor 50 below that returns you to the landing ledge. They leave out the Sky
	-- Spring's flight column and the fall-short descent (x < -6, z > -32).
	catchClouds = {
		{ name = "CatchCloud_North", min = v(-32, B2 - 60, -118), max = v(88, B2 - 8, -32) },
		{ name = "CatchCloud_South", min = v(-6, B2 - 60, -32), max = v(88, B2 - 8, -8) },
	},
	returnCloudTop = B2 - 50,
}

return Layouts
