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
local MeadowClimbs = require(ReplicatedStorage.Shared.MeadowClimbs)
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
	-- gates at each cliff's foot where the Spur and Summit climbs start.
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

	-- The climbs up the two cliffs, and a lift cloud beside each gate for anyone who has fallen off
	-- after reaching a rest pad.
	local function climbOf(stage, cliff, gate, ledge)
		local spec = table.clone(stage)
		spec.cliff, spec.gate, spec.ledge = cliff, gate, ledge
		return MeadowClimbs.build(spec)
	end
	local spurClimb = climbOf(MeadowClimbs.Spur, spurCliff, daisyGate, spurLedge)
	local summitClimb = climbOf(MeadowClimbs.Summit, summitCliff, windmillGate, summitLedge)
	layout.climbs = { spurClimb, summitClimb }
	layout.wheel = spurClimb.wheel
	layout.checkpointProgress = { [loopLedge.name] = 1 }
	layout.stickyCheckpoints = {}
	layout.liftClouds = {}
	local progress = 1
	for i, climb in layout.climbs do
		local cliff, gate = layout.cliffs[i], layout.gates[i]
		local to = {}
		gate.checkpoint = true
		gate.zone = ({ "Spur", "Summit" })[i]
		for _, pad in { gate, table.unpack(climb.rests) } do
			progress += 1
			layout.checkpointProgress[pad.name] = progress
			layout.stickyCheckpoints[pad.name] = true
			if pad ~= gate then
				table.insert(to, pad.name)
				-- The lift comes up on the side away from the rock.
				pad.approach = Vector3.new(pad.x - cliff.x, 0, pad.z - cliff.z).Unit
			end
		end
		progress += 1
		layout.checkpointProgress[({ spurLedge, summitLedge })[i].name] = progress
		-- The first sweep leaves on the other side of the gate.
		local at = onCliff(cliff, cliff.r + 30, -5, gate.top)
		table.insert(layout.liftClouds, {
			name = "LiftCloud_" .. gate.zone,
			x = at.X,
			z = at.Z,
			sx = 8,
			sz = 8,
			top = gate.top + 1.8, -- over the grass, still a step you walk up
			to = to,
		})
	end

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
	for _, lift in layout.liftClouds do
		table.insert(layout.keepClear, { lift.x, lift.z, 9 })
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

	local function withLedge(pads, ledge)
		local all = table.clone(pads)
		table.insert(all, ledge)
		return all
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
			pads = withLedge(spurClimb.pads, spurLedge),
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
			pads = withLedge(summitClimb.pads, summitLedge),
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
	-- Rooftops along an east-west street are staggered off the street line by up to 3 studs (the
	-- next roof still overlaps by 8+ of its 14-stud depth, so every jump stays straight; gaps along
	-- the street are unchanged). The roof a street turns onto sets the line.
	local STAGGER = { 2.5, -2, 1.5, -3, 3, -1, 2, -2.5, 0.5, -1.5, 3, -0.5 }
	local staggerAt = 0
	local streetRoofs = {}
	local function roofs(c, prefix: string, ground: number, steps)
		local lastDir, line = nil, nil
		for i, step in steps do
			local name = string.format("%s%02d", prefix, i)
			local kind, dir = step[1], step[2]
			local cross = nil
			if kind ~= "beam" and dir == lastDir and (dir == "E" or dir == "W") and line then
				-- Streets stack 3 studs apart, so a stagger that would crowd the street before (closer
				-- than 1.5) is halved or dropped.
				staggerAt += 1
				local want = STAGGER[(staggerAt - 1) % #STAGGER + 1]
				local width = if kind == "walk" then step[3] else step[4]
				local from = c.last
				local gap = if kind == "walk" then 0 else gapFor(kind, step[3]) or ObbyKit.Bands[kind].gap
				local x = from.x + ObbyKit.Dirs[dir].X * (from.sx / 2 + gap + width / 2)
				-- Away from the street the course turns onto next (it is built after this roof).
				local away = 0
				for k = i + 1, #steps do
					if steps[k][2] == "N" then
						away = 1
						break
					elseif steps[k][2] == "S" then
						away = -1
						break
					end
				end
				local tries = if away == 0
					then { want, -want, want / 2, -want / 2, 0 }
					else { away * math.abs(want), away * math.abs(want) / 2, 0 }
				for _, try in tries do
					local z = line + try
					local clear = true
					for _, other in streetRoofs do
						if
							other.bottom == ground
							and math.abs(other.x - x) < (other.sx + width) / 2 + 1.5
							and math.abs(other.z - z) < (other.sz + ROOF_DEPTH) / 2 + 1.5
							and other ~= from
						then
							clear = false
							break
						end
					end
					if clear or try == 0 then
						cross = z
						break
					end
				end
			end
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
					cross = cross,
				})
			end
			table.insert(streetRoofs, c.last)
			if dir ~= lastDir then
				lastDir = dir
				line = c.last.z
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

	-- The Summit (the bare peak): a spiral round the peak, about 1¼ turns, from the Spur's ledge on
	-- the shoulders (south) anticlockwise seen from above (east, north round the back, west, south
	-- again) up to the crow's-nest lip on the peak's east side, so the climb shows every side of the
	-- island. The pieces vary: rock ledges of a few shapes on Standard jumps of varied gap and rise,
	-- short Safe stairs, string bridges between rock spurs, ledge walks along the cliff with a sprint
	-- jump off the end, a rare hop down, and two kite-anchor posts (the Summit's two Tight jumps).
	-- Every pad hugs the peak's cliff (1.5 studs off it). Where the second lap runs over the first
	-- (the south-east quarter), the first runs SPIRAL_OUT further out, round the rock shelf under the
	-- second. A rock shelf runs under the whole route (layout.peakShelves, built by IslandBuilder):
	-- 11+ studs under the pads above it and stepping up 12 at a time, so it can't be climbed, and a
	-- fall onto it costs a few pads (walk back to its low end and hop on).
	local PEAK = { x = spurLedge.x - 24, z = spurLedge.z - 91 }
	local PEAK_LOBES = { { PEAK.x, PEAK.z, 55 }, { PEAK.x + 10, PEAK.z - 40, 40 } }
	-- Angles are anticlockwise from east, seen from above (y = -z), in radians.
	local function angleAt(x: number, z: number): number
		return math.atan2(-(z - PEAK.z), x - PEAK.x)
	end
	local function unwrap(a: number, near: number): number
		while a < near - math.pi do
			a += 2 * math.pi
		end
		while a > near + math.pi do
			a -= 2 * math.pi
		end
		return a
	end
	-- How far the peak's cliff is from PEAK along an angle.
	local function rimRadius(phi: number): number
		local dx, dz = math.cos(phi), -math.sin(phi)
		local best = 0
		for _, lobe in PEAK_LOBES do
			local ox, oz = lobe[1] - PEAK.x, lobe[2] - PEAK.z
			local b = ox * dx + oz * dz
			local disc = b * b - (ox * ox + oz * oz - lobe[3] ^ 2)
			if disc >= 0 then
				best = math.max(best, b + math.sqrt(disc))
			end
		end
		return best
	end
	-- The nearest any part of a pad comes to a point.
	local function rectDistance(x: number, z: number, sx: number, sz: number, px: number, pz: number): number
		local dx = math.max(math.abs(x - px) - sx / 2, 0)
		local dz = math.max(math.abs(z - pz) - sz / 2, 0)
		return math.sqrt(dx * dx + dz * dz)
	end
	-- The nearest any part of a pad comes to PEAK.
	local function innerRadius(x: number, z: number, sx: number, sz: number): number
		local dx = math.max(math.abs(x - PEAK.x) - sx / 2, 0)
		local dz = math.max(math.abs(z - PEAK.z) - sz / 2, 0)
		return math.sqrt(dx * dx + dz * dz)
	end

	local summit = ObbyKit.course(spurLedge, "Summit")
	local rng = Random.new(20261215)
	local CLEAR = 1.5 -- pads stand this far off the cliff
	local SPIRAL_OUT = 14
	local phi0 = angleAt(spurLedge.x, spurLedge.z)
	local PHI_STOP = 2 * math.pi - math.rad(14) -- the last pad before the lip
	local LAP1_END = PHI_STOP - 2 * math.pi -- under here, lap 1 runs round lap 2's shelf
	local function spiralOut(phi: number): number
		local fade = math.rad(20)
		return SPIRAL_OUT * math.clamp((LAP1_END + fade - phi) / fade, 0, 1)
	end
	local function wallRadius(phi: number): number
		return rimRadius(phi) + spiralOut(phi)
	end
	-- Whether a pad at (x, z) would stand closer than CLEAR to the cliff (the peak's lobes, or on
	-- lap 1 under lap 2, its shelf).
	local function intoCliff(x: number, z: number, sx: number, sz: number, a: number): boolean
		for _, lobe in PEAK_LOBES do
			if rectDistance(x, z, sx, sz, lobe[1], lobe[2]) < lobe[3] + CLEAR - 0.01 then
				return true
			end
		end
		return spiralOut(a) > 0 and innerRadius(x, z, sx, sz) < wallRadius(a) + CLEAR - 0.01
	end
	-- The height the route should be at by `phi`: a steady climb that leaves a last hop to the lip.
	local function heightAt(phi: number): number
		-- (It starts a jump up, so the first pads leave the meadow at once.)
		local f = math.clamp((phi - phi0) / (PHI_STOP - phi0), 0, 1)
		return TIERS.Shoulders + 4.5 + (TIERS.Peak - 3.5 - TIERS.Shoulders - 4.5) * f
	end
	local phi = phi0
	local n = 0
	local tights = 0
	local function tangent(a: number)
		return Vector3.new(-math.sin(a), 0, -math.cos(a))
	end
	-- Where a jump in `dir` from the last pad lands (centre x, z), with the cross position steered
	-- toward the spiral's radius. The cross shift keeps the two pads overlapping by 1.5 studs across
	-- the jump, so the gap measured along it is the real gap. nil if it doesn't move round the peak.
	local function landAt(dir: string, along: number, cross: number, gap: number, steer: boolean)
		local from = summit.last
		local d = ObbyKit.Dirs[dir]
		local x, z, sx, sz
		if d.X ~= 0 then
			sx, sz = along, cross
			x = from.x + d.X * (from.sx / 2 + gap + sx / 2)
			z = from.z
		else
			sx, sz = cross, along
			z = from.z + d.Z * (from.sz / 2 + gap + sz / 2)
			x = from.x
		end
		local a = unwrap(angleAt(x, z), phi)
		if a <= phi + 0.01 then
			return nil
		end
		if steer then
			local want = wallRadius(a) + CLEAR + cross / 2 + 0.5
			local fromCross = if d.X ~= 0 then from.sz else from.sx
			local shift = (fromCross + cross) / 2 - 1.5
			local best, bestErr
			for s = -shift, shift + 0.01, 0.25 do
				local cx, cz = x, z
				if d.X ~= 0 then
					cz = z + s
				else
					cx = x + s
				end
				local r = math.sqrt((cx - PEAK.x) ^ 2 + (cz - PEAK.z) ^ 2)
				local err = math.abs(r - want)
				if intoCliff(cx, cz, sx, sz, unwrap(angleAt(cx, cz), phi)) then
					err += 100
				end
				if not bestErr or err < bestErr then
					best, bestErr = s, err
				end
			end
			if d.X ~= 0 then
				z += best
			else
				x += best
			end
		end
		return x, z, sx, sz
	end
	-- The compass direction (and cross position) that best follows the spiral for a pad of this
	-- size, or only directions that run along the cliff without turning into it when `straight`.
	local function pick(along: number, cross: number, gap: number, straight: boolean?)
		local t = tangent(phi)
		local out = Vector3.new(math.cos(phi), 0, -math.sin(phi))
		local best
		for _, dir in { "N", "S", "E", "W" } do
			local d = ObbyKit.Dirs[dir]
			local dot = d:Dot(t)
			if dot < 0.15 or (straight and (dot < 0.88 or d:Dot(out) < -0.05)) then
				continue
			end
			local x, z, sx, sz = landAt(dir, along, cross, gap, not straight)
			if not x then
				continue
			end
			local a = unwrap(angleAt(x, z), phi)
			local r = math.sqrt((x - PEAK.x) ^ 2 + (z - PEAK.z) ^ 2)
			local err = math.abs(r - (wallRadius(a) + CLEAR + cross / 2 + 0.5)) + 2 * (1 - dot)
			if intoCliff(x, z, sx, sz, a) then
				err += 100
			end
			if not best or err < best.err then
				best = { dir = dir, x = x, z = z, sx = sx, sz = sz, err = err }
			end
		end
		return best
	end
	local function place(kind: string, choice, band: string, rise: number, gap: number, opts)
		n += 1
		local o = opts or {}
		o.gap = gap
		o.size = { choice.sx, choice.sz }
		o.cross = if ObbyKit.Dirs[choice.dir].X ~= 0 then choice.z else choice.x
		o.color = o.color or "rock"
		local name = string.format("Summit_%s%02d", kind, n)
		local pad
		if kind == "Rest" then
			name = "Summit_Rest"
			o.nook = false
			pad = summit.rest(name, choice.dir, band, rise, o)
		else
			pad = summit.jump(name, choice.dir, band, rise, o)
		end
		phi = unwrap(angleAt(pad.x, pad.z), phi)
		return pad
	end
	-- After a bridge or a sprint jump, the next jump carries on the same way (no turning back toward
	-- the pad before the bridge).
	local carryOn: string? = nil
	local SHAPES = { { 4, 4 }, { 4, 5 }, { 5, 4 }, { 5, 5 }, { 6, 4 }, { 4, 6 }, { 5, 6 } }
	-- A rock ledge on a Standard jump: the rise keeps the route on its climb (0.5-4.5, varied a
	-- little), the gap anywhere from 5 to just under the band's limit at that rise.
	local function rock(down: boolean?, fixedRise: number?)
		local shape = SHAPES[rng:NextInteger(1, #SHAPES)]
		local estimate = pick(shape[1], shape[2], 5.5)
		local ahead = unwrap(angleAt(estimate.x, estimate.z), phi)
		local rise
		if down then
			rise = -1.5
		else
			-- Never past the lip: at most 2 under it until the last hop.
			local room = TIERS.Peak - 2 - summit.last.top
			rise = heightAt(ahead) - summit.last.top + rng:NextNumber(-0.75, 0.75)
			rise = math.clamp(math.floor(rise * 2 + 0.5) / 2, math.min(0.5, room), math.min(4.5, room))
			rise = math.max(rise, -1.5)
		end
		rise = fixedRise or rise
		local limit = ObbyKit.maxGapFor("Standard", rise)
		local gap = math.floor(rng:NextNumber(5, math.max(5, limit - 0.3)) * 4) / 4
		local choice = pick(shape[1], shape[2], gap)
		if carryOn then
			local x, z, sx, sz = landAt(carryOn, shape[1], shape[2], gap, false)
			if x and not intoCliff(x, z, sx, sz, unwrap(angleAt(x, z), phi)) then
				choice = { dir = carryOn, x = x, z = z, sx = sx, sz = sz }
			end
			carryOn = nil
		end
		return place("Rock", choice, "Standard", rise, gap)
	end
	-- Three Safe steps up the cliff, 4 up each over 2.5 onto 5x5 treads.
	local function stairs()
		for _ = 1, 3 do
			place("Step", pick(5, 5, 2.5), "Safe", 4, 2.5, { color = "terrace" })
		end
	end
	-- A string bridge from a rock spur to the next: the spur (a Standard jump onto a 6-long rock),
	-- a 2-stud plank 10-13 long, flush with it, and the rock spur at the far end.
	local function bridge(): boolean
		local length = rng:NextInteger(10, 13)
		local spur = pick(6, 4, 5.25, true)
		if not spur then
			return false
		end
		place("Spur", spur, "Standard", math.clamp(heightAt(phi) - summit.last.top + 2, 0.5, 2), 5.25)
		n += 1
		summit.beam(string.format("Summit_Bridge%02d", n), spur.dir, length)
		n += 1
		summit.walk(
			string.format("Summit_Spur%02d", n),
			spur.dir,
			{ size = if ObbyKit.Dirs[spur.dir].X ~= 0 then { 6, 4 } else { 4, 6 }, color = "rock" }
		)
		phi = unwrap(angleAt(summit.last.x, summit.last.z), phi)
		carryOn = spur.dir
		return true
	end
	-- A ledge walk: a Standard jump onto a long narrow ledge along the cliff, then a sprint jump off
	-- its far end (its length is the run-up) onto a rock.
	local function ledgeWalk(): boolean
		local ledge = pick(14, 4, 5, true)
		if not ledge then
			return false
		end
		place("LedgeWalk", ledge, "Standard", math.clamp(heightAt(phi) - summit.last.top + 3, 0.5, 4.5), 5)
		local x, z, sx, sz = landAt(ledge.dir, 5, 5, 8, false)
		if x then
			place("Rock", { dir = ledge.dir, x = x, z = z, sx = sx, sz = sz }, "SprintStandard", 0, 8)
			carryOn = ledge.dir
		end
		return true
	end
	-- A kite-anchor post: a flat Tight jump onto a 3x3 post top.
	local function post()
		tights += 1
		place("Post", pick(3, 3, 7.5), "Tight", 0, 7.5, { color = "post" })
	end

	rock(false, 4.5)
	rock(false, 4.5)
	rock()
	local FEATURES = {
		"stairs",
		"bridge",
		"ledgeWalk",
		"post",
		"stairs",
		"bridge",
		"ledgeWalk",
		"stairs",
		"post",
		"bridge",
		"ledgeWalk",
		"stairs",
		"bridge",
	}
	local nextFeature = 1
	local untilFeature = rng:NextInteger(3, 4)
	local summitRest
	local guard = 0
	while (phi < PHI_STOP or summit.last.top < TIERS.Peak - 4.5) and guard < 200 do
		guard += 1
		if not summitRest and summit.last.top >= TIERS.Shoulders + (TIERS.Peak - TIERS.Shoulders) / 2 - 2 then
			-- Halfway up: the rest pad, a flat Standard hop on.
			local choice = pick(8, 8, gapFor("Standard", 0))
			summitRest = place("Rest", choice, "Standard", 0, gapFor("Standard", 0), { color = "terrace" })
			untilFeature = rng:NextInteger(3, 5)
			continue
		end
		local nearTop = phi > PHI_STOP - math.rad(35)
		untilFeature -= 1
		if untilFeature <= 0 and not nearTop and FEATURES[nextFeature] then
			local feature = FEATURES[nextFeature]
			local done = true
			if feature == "stairs" then
				if heightAt(phi + 0.5) - summit.last.top > 4 then
					stairs()
				else
					done = false
				end
			elseif feature == "bridge" then
				done = bridge()
			elseif feature == "ledgeWalk" then
				done = ledgeWalk()
			elseif feature == "post" then
				if tights < 2 then
					post()
				end
			end
			if done then
				nextFeature += 1
				untilFeature = rng:NextInteger(3, 5)
			else
				rock()
			end
		elseif not nearTop and summit.last.top > heightAt(phi) + 3 and rng:NextNumber() < 0.5 then
			rock(true)
		else
			rock()
		end
	end
	assert(summitRest, "no rest pad on the Summit")
	assert(summit.last.top >= TIERS.Peak - 4.5, "the Summit spiral ran out before the lip")
	-- The lip: a 14x12 ledge 4 studs onto the peak's rim, a last Standard hop up.
	local last = summit.last
	local final = pick(12, 14, 5) -- along, cross
	local finalRise = TIERS.Peak - last.top
	local summitLedge
	do
		local d = ObbyKit.Dirs[final.dir]
		local along, cross = 12, 14
		local gap = gapFor("Standard", finalRise)
		local x, z = final.x, final.z
		if d.X ~= 0 then
			x = last.x + d.X * (last.sx / 2 + gap + along / 2)
		else
			z = last.z + d.Z * (last.sz / 2 + gap + along / 2)
		end
		-- Slide it across toward the peak until its inner edge is 4 studs onto the rim.
		local inward = Vector3.new(PEAK.x - x, 0, PEAK.z - z)
		local step = if d.X ~= 0 then Vector3.new(0, 0, math.sign(inward.Z)) else Vector3.new(math.sign(inward.X), 0, 0)
		for _ = 1, 40 do
			local sx, sz = if d.X ~= 0 then along else cross, if d.X ~= 0 then cross else along
			local a = angleAt(x, z)
			if innerRadius(x, z, sx, sz) <= rimRadius(a) - 4 then
				break
			end
			x += step.X * 0.5
			z += step.Z * 0.5
		end
		summitLedge = summit.ledge("Summit_Ledge", final.dir, "Standard", finalRise, {
			size = if d.X ~= 0 then { along, cross } else { cross, along },
			color = "terrace",
			gap = gap,
			cross = if d.X ~= 0 then z else x,
		})
	end

	-- The rock under the route. Each pad belongs to a shelf step by its height: step k (top
	-- Shoulders + 12k) runs under the pads 11 to 23 studs above it (terrain comes out up to 2 above
	-- its fill). A run of pads on one step gets one shelf block per 14 studs of arc, a box along the
	-- spiral from 2 studs into the cliff to 5 past the pads' outer edges, solid down into the
	-- shoulders.
	local SHELF_STEP = 12
	local shelfOf = {}
	local runs = {}
	for _, pad in summit.pads do
		if pad.checkpoint and pad ~= summitRest then
			continue
		end
		local k = math.floor((pad.top - TIERS.Shoulders - 11) / SHELF_STEP)
		if k < 1 then
			continue
		end
		local run = runs[#runs]
		if not run or run.k ~= k then
			run = { k = k, pads = {} }
			table.insert(runs, run)
		end
		table.insert(run.pads, pad)
		shelfOf[pad.name] = k
	end
	layout.peakShelves = {}
	local apex = phi0
	local function corners(pad)
		local hx, hz = pad.sx / 2, pad.sz / 2
		return {
			{ pad.x - hx, pad.z - hz },
			{ pad.x + hx, pad.z - hz },
			{ pad.x - hx, pad.z + hz },
			{ pad.x + hx, pad.z + hz },
		}
	end
	for _, run in runs do
		local chunk = {}
		local function flush()
			if #chunk == 0 then
				return
			end
			local lo, hi, rOut = math.huge, -math.huge, 0
			for _, pad in chunk do
				local c0 = unwrap(angleAt(pad.x, pad.z), apex)
				for _, c in corners(pad) do
					local a = unwrap(angleAt(c[1], c[2]), c0)
					lo = math.min(lo, a)
					hi = math.max(hi, a)
					rOut = math.max(rOut, math.sqrt((c[1] - PEAK.x) ^ 2 + (c[2] - PEAK.z) ^ 2))
				end
			end
			local mid = (lo + hi) / 2
			local rIn = wallRadius(mid) - 2
			-- Lap 1 under lap 2: its shelf starts at lap 2's shelf (the cliff it runs round).
			if spiralOut(mid) > 0 then
				rIn = rimRadius(mid) + spiralOut(mid) - 3
			end
			rOut += 5
			-- Lap 2 over lap 1: its shelf (lap 1's cliff) stops 1.5 short of lap 1's pads' line.
			if spiralOut(lo - 2 * math.pi) > 0 then
				rOut = math.min(rOut, rimRadius(mid) + spiralOut(hi - 2 * math.pi + 0.05) - 1.5)
			end
			local half = (hi - lo) / 2 + 1.5 / rOut
			local length = 2 * rOut * math.sin(half)
			local rc = (rIn + rOut) / 2
			table.insert(layout.peakShelves, {
				name = string.format("Shelf%02d_%d", run.k, #layout.peakShelves + 1),
				x = PEAK.x + math.cos(mid) * rc,
				z = PEAK.z - math.sin(mid) * rc,
				yaw = mid + math.pi / 2,
				length = length,
				width = rOut - rIn,
				top = TIERS.Shoulders + SHELF_STEP * run.k,
				bottom = TIERS.Shoulders - 8,
				k = run.k,
			})
			chunk = {}
		end
		local startAt
		for _, pad in run.pads do
			local a = unwrap(angleAt(pad.x, pad.z), apex)
			apex = a
			if startAt and (a - startAt) * 60 > 14 then
				flush()
				startAt = nil
			end
			startAt = startAt or a
			table.insert(chunk, pad)
		end
		flush()
	end
	-- Outcrops: broken rock ledges on the cliff, well above the route where it passes (28+) and
	-- below the lip (16+), away from the stretch where the laps stack.
	layout.peakOutcrops = {}
	local routeAt = {}
	local around = phi0
	for _, pad in summit.pads do
		around = unwrap(angleAt(pad.x, pad.z), around)
		table.insert(routeAt, { around, pad.top })
	end
	for _, deg in { 25, 55, 85, 118, 150, 185, 215, 245 } do
		local a = math.rad(deg)
		local h
		for _, p in routeAt do
			if math.abs(p[1] - a) < math.rad(6) then
				h = math.max(h or -math.huge, p[2])
			end
		end
		if h then
			local top = math.min(h + rng:NextNumber(30, 60), TIERS.Peak - 16)
			top = math.floor(top / 4) * 4
			if top >= h + 28 then
				local r = rimRadius(a)
				local out = rng:NextNumber(3, 5)
				local rc = r + (out - 3) / 2
				table.insert(layout.peakOutcrops, {
					name = string.format("Outcrop%d", deg),
					x = PEAK.x + math.cos(a) * rc,
					z = PEAK.z - math.sin(a) * rc,
					yaw = a + math.pi / 2,
					length = rng:NextNumber(7, 11),
					width = out + 3,
					top = top,
					bottom = top - rng:NextNumber(5, 9),
				})
			end
		end
	end
	-- The foot: a broad rock skirt round the back of the peak (where the route is already high), in
	-- two steps up from the shoulders (an outer one 12-24 up, an inner one 36-48), so the mountain
	-- spreads out toward the bottom.
	-- (Not under the rest pad: the lift cloud's ride rises there.)
	layout.peakSkirt = {}
	local restAt = angleAt(summitRest.x, summitRest.z)
	for deg = 70, 255, 12 do
		local a = math.rad(deg + rng:NextNumber(-3, 3))
		if math.abs(unwrap(a, restAt) - restAt) < math.rad(22) then
			continue
		end
		local r = rimRadius(a)
		for step, spec in { { 24, 32, 1, 2 }, { 10, 16, 3, 4 } } do
			local width = rng:NextNumber(spec[1], spec[2])
			local rc = r - 2 + width / 2
			table.insert(layout.peakSkirt, {
				name = string.format("Skirt%d_%d", deg, step),
				x = PEAK.x + math.cos(a) * rc,
				z = PEAK.z - math.sin(a) * rc,
				yaw = a + math.pi / 2,
				length = 2 * (r + width) * math.sin(math.rad(8)),
				width = width,
				top = TIERS.Shoulders + 12 * rng:NextInteger(spec[3], spec[4]),
				bottom = TIERS.Shoulders - 8,
			})
		end
	end
	layout.peakCenter = { x = PEAK.x, z = PEAK.z }
	layout.summitWallRadius = wallRadius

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
	-- The peak: a sheer rock column from the shoulders up, round PEAK (the Summit spirals round it).
	local peakMain = table.clone(PEAK_LOBES[1])
	local peakLobes = {
		withDown(peakMain, TIERS.Peak - TIERS.Shoulders),
		withDown(table.clone(PEAK_LOBES[2]), TIERS.Peak - TIERS.Shoulders),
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
	-- More spots, on open ground found in the built map. `plain`: no kite post or drying line of its
	-- own (IslandBuilder), it uses what's there.
	local more = {
		Town = {
			{ 312, -450, "east streets" },
			{ 231, -106, "by the Home deck" },
			{ 62, -558, "north edge" },
			{ -224, -365, "west streets" },
			{ 310, -254, "east rocks" },
			{ 94, -53, "south houses" },
			{ 221, -498, "north-east rocks" },
		},
		TerraceHigh = {
			{ -158, -402, "west end" },
			{ 100, -494, "north rocks" },
			{ -32, -220, "south-west houses" },
			{ 237, -434, "east rocks" },
			{ -32, -445, "north-west green" },
			{ 276, -331, "east end" },
			{ 40, -256, "south houses" },
		},
		Peak = {
			{ 22, -320, "south-west of the crow's nest" },
			{ 75, -331, "south-east of the crow's nest" },
			{ 39, -355, "by the summit door" },
			{ 76, -386, "east door" },
			{ 39, -413, "north door" },
		},
	}
	for name, spots in more do
		for _, s in spots do
			table.insert(layout.hideSpots[name], { s[1], s[2], note = s[3], plain = true })
		end
	end
	-- Stray nooks: a spot just off each cluster.
	layout.strayNooks = {
		Loop = { town[1] + 45, town[2] + 45 },
		Spur = { eastStreets[1] + 40, eastStreets[2] - 5 },
		Summit = { peak[1] - 35, peak[2] - 25 },
	}
	-- The hidden cave (Connor, 2026-12-15): a gap behind big boulders at the foot of the town's
	-- north-east cliff (the wall up to the lower terrace) leads through a dog-leg tunnel into a
	-- little kite-maker's hideaway under the terrace, with a stray nook inside. `entrance` is the
	-- foot of the wall where the tunnel goes in; `forward` points into the cliff, `right` along it.
	-- Offsets below are (forward, right) from the entrance. The cave is sealed: its roof stays
	-- 30+ under the terrace above (GrayboxBuilder.auditTiers checks it).
	do
		local f = Vector3.new(-1, 0, 1).Unit
		local r = Vector3.new(1, 0, 1).Unit
		local entrance = v(262, TIERS.Town, -471)
		local function at(fwd: number, right: number): Vector3
			return entrance + f * fwd + r * right
		end
		layout.cave = {
			entrance = entrance,
			forward = f,
			right = r,
			-- The way in: from the street through the slot between the boulders, into the cliff, a
			-- jog to the right, then on into the cave. Carved as a chain of balls (smooth terrain
			-- keeps a round bore whatever the angle), `bore` wide, floored at the town's level.
			path = { { -17, 2.5 }, { -2, 2.5 }, { 3, 0.5 }, { 10, 0.5 }, { 13.5, 5 }, { 15, 9 }, { 24, 9 } },
			bore = 4.5,
			centre = at(29, 9),
			radius = 13,
			height = 16, -- floor to roof at the middle
			-- Boulders outside: { (fwd, right), radius, y over the ground }. The middle one hides the
			-- mouth; the slot to its right is the way in.
			boulders = {
				{ at = { -8, -2 }, r = 6.5, y = 3 },
				{ at = { -8, -2 }, r = 4.5, y = 8 },
				{ at = { -5, -12 }, r = 6, y = 2.5 },
				{ at = { -7, 11.5 }, r = 6.5, y = 3 },
				{ at = { -6, 13 }, r = 4.5, y = 8 },
			},
		}
		layout.cave.nook = at(31, 11)
	end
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
	-- The Summit's way down: off the lip's outer side, out past the spiral, a long drop onto the
	-- shoulders.
	local summitWay
	do
		local out = Vector3.new(summitLedge.x - PEAK.x, 0, summitLedge.z - PEAK.z)
		local alongX = math.abs(out.X) >= math.abs(out.Z)
		local side = if alongX then math.sign(out.X) else math.sign(out.Z)
		local reach = 0
		for _, pad in summit.pads do
			local r = math.sqrt((pad.x - PEAK.x) ^ 2 + (pad.z - PEAK.z) ^ 2) + math.max(pad.sx, pad.sz) / 2
			reach = math.max(reach, r)
		end
		local a, b, drop
		if alongX then
			local edge = summitLedge.x + side * summitLedge.sx / 2
			local endX = PEAK.x + side * (reach + 14)
			local z = summitLedge.z + 1
			a, b, drop = v(edge, TIERS.Peak, z), v(endX, TIERS.Peak, z), v(endX + side * 6, TIERS.Shoulders, z + 4)
		else
			local edge = summitLedge.z + side * summitLedge.sz / 2
			local endZ = PEAK.z + side * (reach + 14)
			local x = summitLedge.x + 1
			a, b, drop = v(x, TIERS.Peak, edge), v(x, TIERS.Peak, endZ), v(x + 4, TIERS.Shoulders, endZ + side * 6)
		end
		summitWay = {
			name = "SummitWayDown",
			from = summitLedge.name,
			top = summitLedge.top,
			width = 6,
			lipHeight = 1,
			points = { a, b },
			dropTo = drop,
		}
	end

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
		-- Off the Summit's rock round the peak, by 4.
		for _, list in { layout.peakShelves or {}, layout.peakSkirt or {} } do
			for _, rock in list do
				local dx, dz = x - rock.x, z - rock.z
				local ax, az = math.cos(rock.yaw), -math.sin(rock.yaw)
				local along = math.abs(dx * ax + dz * az) - rock.length / 2
				local across = math.abs(dx * math.sin(rock.yaw) + dz * math.cos(rock.yaw)) - rock.width / 2
				if math.max(along, across) < 4 then
					return false
				end
			end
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
	-- How close (x, z) comes to any way down's walkway.
	local function wayDistance(x: number, z: number): number
		local best = math.huge
		for _, way in { loopWay, spurWay, summitWay } do
			local a, b = way.points[1], way.points[2]
			local dx, dz = b.X - a.X, b.Z - a.Z
			local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
			best = math.min(best, math.sqrt((x - a.X - t * dx) ^ 2 + (z - a.Z - t * dz) ^ 2))
		end
		return best
	end
	local function boxBeside(zone, ledge, side: number, clear: number?, minD: number?)
		-- Try spots round the ledge on its meadow, nearest first, favouring `side`, `clear` studs
		-- from the course and 8 from every way down.
		for _, d in { 8, 12, 16, 20, 26, 32 } do
			if d < (minD or 0) then
				continue
			end
			for _, o in { { side, -1 }, { side, -0.5 }, { -side, -1 }, { side, 0 }, { -side, -0.5 }, { 0, -1 } } do
				local x = ledge.x + o[1] * (ledge.sx / 2 + d)
				local z = ledge.z - ledge.sz / 2 + o[2] * d
				if openMeadow(x, z, ledge.top, clear or 5) and wayDistance(x, z) >= 8 then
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
		-- (The Spur's box: well off the Summit's start, so its sign doesn't sit on the Summit's.)
		boxBeside("Spur", spurLedge, 1, 10, 16),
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
			nooks = {
				nookAt("Loop", TIERS.Town),
				{
					name = "Loop_CaveNook",
					x = layout.cave.nook.X,
					z = layout.cave.nook.Z,
					sx = 6,
					sz = 6,
					top = TIERS.Town,
					onIsland = true,
					cave = true,
				},
			},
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
			wayDownText = "walk off the end: a long drop to the shoulders",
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
	for _, list in { layout.peakShelves, layout.peakSkirt } do
		for _, rock in list do
			table.insert(layout.keepClear, { rock.x, rock.z, math.sqrt(rock.length ^ 2 + rock.width ^ 2) / 2 + 2 })
		end
	end

	-- The zone board, on the lower town's street just west of the first rooftop.
	layout.zoneBoard = { x = landing.x - 18, z = landing.z - 16, top = L }

	-- The lift cloud: on the shoulders' meadow under the Summit's rest pad (round the back of the
	-- peak). It carries a player whose checkpoint is the rest pad back up to it (SkySpringService
	-- checks that on the server; anyone else gets a toast).
	layout.summitRest = summitRest
	do
		local spots = {}
		for _, b in layout.depositBoxes do
			table.insert(spots, { b.x, b.z, 12 })
		end
		for _, zone in layout.zones do
			for _, p in zone.wayDown.points do
				table.insert(spots, { p.X, p.Z, 10 })
			end
			table.insert(spots, { zone.wayDown.dropTo.X, zone.wayDown.dropTo.Z, 14 })
		end
		-- Out from the peak past the rest pad, on the shoulders' meadow, clear of the spiral's rock
		-- shelf (so the ride rises clear of it), nearest first, then a little either side.
		local restAngle = angleAt(summitRest.x, summitRest.z)
		local found
		for _, r in { 82, 86, 90, 94, 98, 102, 106 } do
			for _, da in { 0, -6, 6, -12, 12, -18, 18 } do
				local a = restAngle + math.rad(da)
				local x, z = PEAK.x + math.cos(a) * r, PEAK.z - math.sin(a) * r
				local ok = openMeadow(x, z, TIERS.Shoulders, 10) and r >= wallRadius(a) + 24
				for _, sp in spots do
					if ok and (x - sp[1]) ^ 2 + (z - sp[2]) ^ 2 < sp[3] ^ 2 then
						ok = false
					end
				end
				if ok then
					found = { x, z }
					break
				end
			end
			if found then
				break
			end
		end
		assert(found, "no meadow for the Summit's lift cloud")
		layout.liftCloud = {
			name = "LiftCloud_Summit",
			x = found[1],
			z = found[2],
			sx = 8,
			sz = 8,
			top = TIERS.Shoulders + 0.6,
			to = summitRest.name,
			-- The ride rises beside the rest pad on this side (out from the peak), then over onto it.
			approach = Vector3.new(math.cos(restAngle), 0, -math.sin(restAngle)),
		}
		table.insert(layout.keepClear, { found[1], found[2], 10 })
	end
	-- Course order of layer 2's checkpoints (the part attribute Progress): a Sticky checkpoint is
	-- kept when a lower tier's checkpoint volume, or the checkpoint just before it, would replace it.
	layout.checkpointProgress = {
		[landing.name] = 0,
		[loopLedge.name] = 1,
		[spurRest.name] = 2,
		[spurLedge.name] = 3,
		[summitRest.name] = 4,
		[summitLedge.name] = 5,
	}
	layout.stickyCheckpoints = { [summitRest.name] = true }

	-- Houses: lower wings on the course's rooftops (so the streets' skyline steps instead of reading
	-- as one staircase) and cosmetic clusters round the island. Solid scenery, placed so none can
	-- skip a jump (GrayboxBuilder.auditTiers checks the same rules):
	--   - a wing is 4.5+ below its rooftop (its gable ridge 1.5+ below), touches no other pad, and
	--     is 12+ studs (past Tight sprint reach) from every pad a player on it could jump onto,
	--     except its own rooftop and the two it is jumped from and to
	--   - a cluster house is 14+ studs from every such pad
	--   - all stand on their tier's meadow, clear of the tier above, the hunt spots (with their
	--     kite posts and drying lines), nooks, boxes, ways down, the landing and the deck
	-- Each house: { name, kind = "wing" | "house", tier, x, z, sx, sz, yaw (degrees), bottom, top,
	-- roof = "gable" | "flat", ridge, of = rooftop name (wings), near = { pad names }, cluster }.
	-- IslandBuilder builds them, with bunting between neighbours and a few drying lines.
	local STOREY = 9
	local WING_CLEAR = 12
	local HOUSE_CLEAR = 14
	-- The hillside kit's roofs (art/environment/hillside-town-kit, PIECES.md): how far each stands
	-- over the house's top. A house's `ridge` is top + this, so the clearance checks see the roof.
	-- Chimneys sit on the back slope, below the ridge.
	local ROOF_HEIGHT = {
		Pitched = 8.4,
		SlateDormers = 8.4,
		CrossGable = 8.4,
		Hipped = 7.4,
		Mansard = 9.1,
		MansardRail = 11.6,
		TerraceParapet = 2.5,
	}
	local SCENERY_ROOFS =
		{ "Pitched", "SlateDormers", "CrossGable", "Hipped", "Mansard", "MansardRail", "TerraceParapet" }
	local houseRng = Random.new(20261215)
	local houses = {}
	local coursePads = { landing }
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			table.insert(coursePads, pad)
		end
	end
	local tierIndex = {}
	for i, name in layout.tierOrder do
		tierIndex[name] = i
	end
	local tierAtTop = {}
	for name, top in TIERS do
		tierAtTop[top] = name
	end
	local function extents(h)
		local yaw = math.rad(h.yaw or 0)
		local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
		-- `reach`: how far a corner turret stands proud of the footprint.
		local r = h.reach or 0
		return c * h.sx / 2 + s * h.sz / 2 + r, s * h.sx / 2 + c * h.sz / 2 + r
	end
	local function onTier(tierName: string, x: number, z: number, hx: number, hz: number, margin: number)
		local above = layout.tierOrder[tierIndex[tierName] + 1]
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
			local px, pz = x + c[1] * hx, z + c[2] * hz
			if not insideAny(layout.islandLobes[tierName], px, pz, margin) then
				return false
			end
			if above and insideAny(layout.islandLobes[above], px, pz, -margin) then
				return false
			end
		end
		return true
	end
	local avoid = {}
	local function avoidAt(x: number, z: number, r: number)
		table.insert(avoid, { x, z, r })
	end
	for _, spots in layout.hideSpots do
		for _, s in spots do
			avoidAt(s[1], s[2], 22)
		end
	end
	for _, n in layout.strayNooks do
		avoidAt(n[1], n[2], 12)
	end
	for _, b in layout.depositBoxes do
		avoidAt(b.x, b.z, 10)
	end
	for _, zone in layout.zones do
		for _, p in zone.wayDown.points do
			avoidAt(p.X, p.Z, 8)
		end
		avoidAt(zone.wayDown.dropTo.X, zone.wayDown.dropTo.Z, 14)
		for _, nook in zone.nooks do
			avoidAt(nook.x, nook.z, 12)
		end
	end
	avoidAt(landing.x, landing.z, 30)
	avoidAt(layout.cave.entrance.X - 4, layout.cave.entrance.Z - 4, 26)
	avoidAt(layout.deck.x, layout.deck.z, 24)
	avoidAt(layout.zoneBoard.x, layout.zoneBoard.z, 8)
	avoidAt(layout.crowsNest.x, layout.crowsNest.z, 16)
	avoidAt(layout.sailLoft.x, layout.sailLoft.z, 30)
	avoidAt(layout.kiteField.x, layout.kiteField.z, layout.kiteField.r * 0.4 + 8)
	avoidAt(layout.liftCloud.x, layout.liftCloud.z, 14)
	for _, list in { layout.peakShelves, layout.peakSkirt, layout.peakOutcrops } do
		for _, rock in list do
			avoidAt(rock.x, rock.z, math.sqrt(rock.length ^ 2 + rock.width ^ 2) / 2 + 4)
		end
	end
	local function clearOfAvoid(x: number, z: number, hx: number, hz: number, spotScale: number?)
		for _, a in avoid do
			local r = a[3]
			if spotScale and r == 22 then
				r *= spotScale
			end
			local dx = math.max(math.abs(x - a[1]) - hx, 0)
			local dz = math.max(math.abs(z - a[2]) - hz, 0)
			if dx * dx + dz * dz < r * r then
				return false
			end
		end
		return true
	end
	local function clearOfHouses(x: number, z: number, hx: number, hz: number, street: number)
		for _, h in houses do
			local bhx, bhz = extents(h)
			if math.abs(x - h.x) < hx + bhx + street and math.abs(z - h.z) < hz + bhz + street then
				return false
			end
		end
		return true
	end
	-- Pads a player standing on (x, z, top..ridge) could reach: anything up to 7.5 above the ridge
	-- and not below the house's street.
	local function clearOfPads(
		x: number,
		z: number,
		hx: number,
		hz: number,
		bottom: number,
		ridge: number,
		clear: number,
		near
	)
		for _, pad in coursePads do
			local dx = math.max(math.abs(x - pad.x) - hx - pad.sx / 2, 0)
			local dz = math.max(math.abs(z - pad.z) - hz - pad.sz / 2, 0)
			local gap = math.sqrt(dx * dx + dz * dz)
			if near and near[pad.name] then
				if near[pad.name] == "own" then
					continue
				end
				if gap < 1.5 then
					return false
				end
			elseif pad.top <= ridge + 7.5 and pad.top >= bottom and gap < clear then
				return false
			end
		end
		return true
	end
	local byFrom = {}
	for _, pad in coursePads do
		if pad.from then
			byFrom[pad.from] = pad
		end
	end
	local byName = {}
	for _, pad in coursePads do
		byName[pad.name] = pad
	end

	-- Wings on the rooftops: up to two each, on sides that face neither neighbour.
	local SIDES = { N = { 0, -1 }, S = { 0, 1 }, E = { 1, 0 }, W = { -1, 0 } }
	for _, pad in coursePads do
		if not pad.bottom or pad.beam or not tierAtTop[pad.bottom] then
			continue
		end
		local near = { [pad.name] = "own" }
		local blocked = {}
		local neighbours = {}
		table.insert(neighbours, byName[pad.from or ""])
		table.insert(neighbours, byFrom[pad.name])
		for _, other in neighbours do
			near[other.name] = "neighbour"
			local ox, oz = other.x - pad.x, other.z - pad.z
			if math.abs(ox) > math.abs(oz) then
				blocked[if ox > 0 then "E" else "W"] = true
			else
				blocked[if oz > 0 then "S" else "N"] = true
			end
		end
		local sides = {}
		for name in SIDES do
			if not blocked[name] then
				table.insert(sides, name)
			end
		end
		table.sort(sides)
		houseRng:Shuffle(sides)
		local wings = 0
		local want = if houseRng:NextNumber() < 0.8 then (if houseRng:NextNumber() < 0.4 then 2 else 1) else 0
		for _, side in sides do
			if wings >= want then
				break
			end
			local s = SIDES[side]
			local along = if s[1] ~= 0 then pad.sz else pad.sx
			for _ = 1, 6 do
				local a = ({ 6, 8, 10 })[houseRng:NextInteger(1, 3)]
				if a > along - 2 then
					continue
				end
				local d = ({ 6, 7, 9 })[houseRng:NextInteger(1, 3)]
				local off = houseRng:NextNumber(-(along - a) / 2, (along - a) / 2)
				local drop = ({ 4.5, 9, 9, 13.5 })[houseRng:NextInteger(1, 4)]
				local top = pad.top - drop
				if top - pad.bottom < 5 then
					drop, top = 4.5, pad.top - 4.5
					if top - pad.bottom < 5 then
						break
					end
				end
				local h = {
					kind = "wing",
					of = pad.name,
					tier = tierAtTop[pad.bottom],
					yaw = 0,
					bottom = pad.bottom,
					top = top,
				}
				h.front = side
				if s[1] ~= 0 then
					h.sx, h.sz = d, a
					h.x = pad.x + s[1] * (pad.sx / 2 + d / 2 - 1)
					h.z = pad.z + off
				else
					h.sx, h.sz = a, d
					h.x = pad.x + off
					h.z = pad.z + s[2] * (pad.sz / 2 + d / 2 - 1)
				end
				h.roof = if houseRng:NextNumber() < 0.6 then "gable" else "flat"
				h.ridge = if h.roof == "gable" then top + 3 else top
				local hx, hz = h.sx / 2, h.sz / 2
				if
					onTier(h.tier, h.x, h.z, hx, hz, 1)
					and clearOfAvoid(h.x, h.z, hx, hz, 0.6)
					and clearOfHouses(h.x, h.z, hx, hz, 1)
					and clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, WING_CLEAR, near)
				then
					h.near = {}
					for name in near do
						table.insert(h.near, name)
					end
					table.sort(h.near)
					h.name = string.format("%s_Wing%d", pad.name, wings + 1)
					table.insert(houses, h)
					wings += 1
					break
				end
			end
		end
	end

	-- Cosmetic clusters (world x, z, radius; `inner` keeps a middle free).
	local peakShelf = peakLobes[2]
	local CLUSTERS = {
		{ name = "EastSkirt", tier = "Town", x = 155, z = -80, r = 42, count = 9 },
		{ name = "WestSkirt", tier = "Town", x = -85, z = -75, r = 34, count = 7 },
		{ name = "TerraceWest", tier = "TerraceLow", x = -60, z = -150, r = 28, count = 6 },
		{ name = "TerraceEast", tier = "TerraceLow", x = 130, z = -145, r = 30, count = 7 },
		{ name = "UpperWest", tier = "TerraceHigh", x = -80, z = -250, r = 32, count = 7 },
		{ name = "KiteField", tier = "Shoulders", x = kiteField[1], z = kiteField[2], r = 66, inner = 36, count = 8 },
		{ name = "SailLoft", tier = "Shoulders", x = sailLoft[1], z = sailLoft[2], r = 56, inner = 30, count = 6 },
		{
			name = "PeakHamlet",
			tier = "Peak",
			x = peakShelf[1],
			z = peakShelf[2] - 10,
			r = 30,
			count = 4,
			small = true,
		},
	}
	-- Alleys: in each cluster (not the peak's hamlet), a 5-stud lane between two facing rows of
	-- houses, with a dog-leg (the lane jogs sideways 6 studs halfway) and a dead-end nook off it
	-- with crates and a drying line. Ground-level walking space only: the pavers are flat, and the
	-- houses and crates follow the cluster rules (14+ studs from any reachable pad). Each alley
	-- piece: { kind = "lane" | "jog" | "nook", cluster, tier, x, z, sx, sz, axis = "x" | "z", top }.
	local ALLEY = 5
	layout.alleys = {}
	local function overlapsList(list, x, z, hx, hz, street)
		for _, o in list do
			local ox, oz = extents(o)
			if math.abs(x - o.x) < hx + ox + street and math.abs(z - o.z) < hz + oz + street then
				return true
			end
		end
		return false
	end
	local function placeAlley(cl)
		local bottom = TIERS[cl.tier]
		for _ = 1, 60 do
			local alongX = houseRng:NextNumber() < 0.5
			local ux, uz = if alongX then 1 else 0, if alongX then 0 else 1
			local nx, nz = -uz, ux
			local angle = houseRng:NextNumber(0, 2 * math.pi)
			local rr = if cl.inner then (cl.inner + cl.r) / 2 else houseRng:NextNumber(0, cl.r * 0.35)
			local cx, cz = cl.x + math.cos(angle) * rr, cl.z + math.sin(angle) * rr
			local l1, l2 = houseRng:NextInteger(30, 38), houseRng:NextInteger(18, 24)
			local jog = if houseRng:NextNumber() < 0.5 then -6 else 6
			local sx0, sz0 = cx - ux * (l1 + l2) / 2, cz - uz * (l1 + l2) / 2
			local segs = {
				{ x = sx0, z = sz0, len = l1 },
				{ x = sx0 + ux * l1 + nx * jog, z = sz0 + uz * l1 + nz * jog, len = l2 },
			}
			local nookT, nookSide, nookDepth = l1 * 0.5, if houseRng:NextNumber() < 0.5 then -1 else 1, 7
			local pieces, cand = {}, {}
			local function rect(kind, x, z, along, across)
				table.insert(pieces, {
					kind = kind,
					cluster = cl.name,
					tier = cl.tier,
					x = x,
					z = z,
					sx = if alongX then along else across,
					sz = if alongX then across else along,
					axis = if alongX then "x" else "z",
					top = bottom,
				})
			end
			for _, seg in segs do
				rect("lane", seg.x + ux * seg.len / 2, seg.z + uz * seg.len / 2, seg.len, ALLEY)
			end
			-- The jog: a square of lane across the step between the two segments.
			local jx, jz = sx0 + ux * l1 + nx * jog / 2, sz0 + uz * l1 + nz * jog / 2
			table.insert(pieces, {
				kind = "jog",
				cluster = cl.name,
				tier = cl.tier,
				x = jx,
				z = jz,
				sx = ALLEY + math.abs(jog) * math.abs(nx),
				sz = ALLEY + math.abs(jog) * math.abs(nz),
				axis = if alongX then "x" else "z",
				top = bottom,
			})
			local nookX = sx0 + ux * nookT + nx * nookSide * (ALLEY / 2 + nookDepth / 2)
			local nookZ = sz0 + uz * nookT + nz * nookSide * (ALLEY / 2 + nookDepth / 2)
			rect("nook", nookX, nookZ, 4, nookDepth)
			pieces[#pieces].side = nookSide
			-- Houses lining both sides of each segment (a gap left for the nook).
			for si, seg in segs do
				for _, side in { -1, 1 } do
					local t = 0
					while t < seg.len - 6 do
						local w = ({ 12, 12, 16 })[houseRng:NextInteger(1, 3)]
						if t + w > seg.len then
							w = seg.len - t
						end
						if w < 10 then
							break
						end
						if si == 1 and side == nookSide and t < nookT + 2.5 and t + w > nookT - 2.5 then
							t = nookT + 2.5
							continue
						end
						local d = ({ 12, 14 })[houseRng:NextInteger(1, 2)]
						local off = ALLEY / 2 + d / 2
						local storeys = ({ 3, 3, 3.5, 4, 4.5, 5 })[houseRng:NextInteger(1, 6)]
						local h = {
							kind = "house",
							cluster = cl.name,
							tier = cl.tier,
							x = seg.x + ux * (t + w / 2) + nx * side * off,
							z = seg.z + uz * (t + w / 2) + nz * side * off,
							sx = if alongX then w else d,
							sz = if alongX then d else w,
							yaw = 0,
							bottom = bottom,
							alley = true,
							-- The front faces the lane.
							front = if alongX
								then (if side == 1 then "N" else "S")
								else (if side == 1 then "E" else "W"),
						}
						h.top = bottom + STOREY * storeys
						h.roof = SCENERY_ROOFS[houseRng:NextInteger(1, #SCENERY_ROOFS)]
						h.ridge = h.top + ROOF_HEIGHT[h.roof]
						table.insert(cand, h)
						t += w + houseRng:NextNumber(0.5, 2)
					end
				end
			end
			-- Crates at the nook's dead end.
			for k, o in { -0.9, 1 } do
				local size = if k == 1 then 3 else 2.5
				local c = {
					kind = "crate",
					cluster = cl.name,
					tier = cl.tier,
					x = sx0 + ux * (nookT + o) + nx * nookSide * (ALLEY / 2 + nookDepth - size / 2 - 0.3),
					z = sz0 + uz * (nookT + o) + nz * nookSide * (ALLEY / 2 + nookDepth - size / 2 - 0.3),
					sx = size,
					sz = size,
					yaw = 0,
					bottom = bottom,
				}
				c.top = bottom + size
				c.ridge = c.top
				c.roof = "flat"
				table.insert(cand, c)
			end
			-- Keep the houses that fit; the lanes must all fit.
			local ok = true
			for _, piece in pieces do
				local hx, hz = piece.sx / 2, piece.sz / 2
				if
					not onTier(cl.tier, piece.x, piece.z, hx, hz, 2)
					or not clearOfAvoid(piece.x, piece.z, hx, hz, 0.6)
					or overlapsList(houses, piece.x, piece.z, hx, hz, 0.5)
				then
					ok = false
					break
				end
			end
			if not ok then
				continue
			end
			local keep = {}
			for _, h in cand do
				local hx, hz = extents(h)
				local hitsLane = false
				for _, piece in pieces do
					if
						math.abs(h.x - piece.x) < hx + piece.sx / 2 - 0.01
						and math.abs(h.z - piece.z) < hz + piece.sz / 2 - 0.01
						and not (h.kind == "crate" and piece.kind == "nook")
					then
						hitsLane = true
					end
				end
				-- A tall alley house that would stand too near the course comes down a half storey at a
				-- time (to 3), then with a low hipped roof.
				local fits = clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, HOUSE_CLEAR)
				if h.kind == "house" then
					while not fits and h.top - h.bottom > STOREY * 3 + 0.01 do
						h.top -= STOREY / 2
						h.ridge = h.top + ROOF_HEIGHT[h.roof]
						fits = clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, HOUSE_CLEAR)
					end
					if not fits then
						h.roof = "Hipped"
						h.ridge = h.top + ROOF_HEIGHT.Hipped
						fits = clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, HOUSE_CLEAR)
					end
				end
				if
					not hitsLane
					and onTier(h.tier, h.x, h.z, hx, hz, 2)
					and clearOfAvoid(h.x, h.z, hx, hz, 0.6)
					and not overlapsList(houses, h.x, h.z, hx, hz, 1)
					and not overlapsList(keep, h.x, h.z, hx, hz, 0.2)
					and fits
				then
					table.insert(keep, h)
				end
			end
			local houseCount = 0
			for _, h in keep do
				if h.kind == "house" then
					houseCount += 1
				end
			end
			if houseCount >= 5 then
				local n, crates = 0, 0
				for _, h in keep do
					if h.kind == "house" then
						n += 1
						h.name = string.format("%s_AlleyHouse%d", cl.name, n)
					else
						crates += 1
						h.name = string.format("%s_Crate%d", cl.name, crates)
					end
					table.insert(houses, h)
				end
				for _, piece in pieces do
					table.insert(layout.alleys, piece)
				end
				return houseCount
			end
		end
		return 0
	end
	-- Landmarks from the hillside kit, placed before the clusters so they get their pick of the
	-- ground: a clock tower on a little square in the lower town (fountain, garden pockets, benches,
	-- lamps), and a bell tower on each terrace. Each piece is a layout house (kind "tower" or
	-- "prop", `piece` = the kit piece), so it gets the house rules: on its meadow, 14+ from every
	-- pad a player on it could reach, clear of the hunt spots, alleys and other houses.
	local function placeGroup(group, tierName, cx, cz, rMin, rMax, items)
		local bottom = TIERS[tierName]
		for _ = 1, 400 do
			local angle = houseRng:NextNumber(0, 2 * math.pi)
			local rr = houseRng:NextNumber(rMin, rMax)
			local x0, z0 = cx + math.cos(angle) * rr, cz + math.sin(angle) * rr
			local list = {}
			local ok = true
			for i, it in items do
				local h = {
					kind = it.kind,
					piece = it.piece,
					cluster = group,
					tier = tierName,
					x = x0 + it.dx,
					z = z0 + it.dz,
					sx = it.sx,
					sz = it.sz,
					yaw = 0,
					front = it.front,
					bottom = bottom,
					top = bottom + it.height,
					ridge = bottom + it.height,
					roof = "none",
					name = string.format("%s_%s%d", group, it.label, i),
				}
				local hx, hz = h.sx / 2, h.sz / 2
				if
					not onTier(tierName, h.x, h.z, hx, hz, 3)
					or not clearOfAvoid(h.x, h.z, hx, hz)
					or not clearOfHouses(h.x, h.z, hx, hz, 3)
					or overlapsList(layout.alleys, h.x, h.z, hx, hz, 3)
					or overlapsList(list, h.x, h.z, hx, hz, 1)
					or not clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, HOUSE_CLEAR)
				then
					ok = false
					break
				end
				table.insert(list, h)
			end
			if ok then
				for _, h in list do
					table.insert(houses, h)
				end
				return true
			end
		end
		return false
	end
	layout.houseClusters = {}
	for _, cl in CLUSTERS do
		local alleyHouses = if cl.small then 0 else placeAlley(cl)
		local placed = 0
		for _ = 1, 400 do
			if placed >= cl.count - math.floor(alleyHouses / 2) then
				break
			end
			local angle = houseRng:NextNumber(0, 2 * math.pi)
			local inner = (cl.inner or 0) / cl.r
			local rr = math.sqrt(houseRng:NextNumber(inner * inner, 1)) * cl.r
			local w = if cl.small
				then ({ 10, 12 })[houseRng:NextInteger(1, 2)]
				else ({ 12, 16, 20 })[houseRng:NextInteger(1, 3)]
			local d = if cl.small then 10 else 14
			local turned = houseRng:NextNumber() < 0.5
			local storeys = if cl.small
				then ({ 1, 1.5 })[houseRng:NextInteger(1, 2)]
				else ({ 3, 3, 3.5, 4, 4.5, 5 })[houseRng:NextInteger(1, 6)]
			local h = {
				kind = "house",
				cluster = cl.name,
				tier = cl.tier,
				x = cl.x + math.cos(angle) * rr,
				z = cl.z + math.sin(angle) * rr,
				sx = if turned then d else w,
				sz = if turned then w else d,
				yaw = houseRng:NextNumber(-6, 6),
				bottom = TIERS[cl.tier],
			}
			h.top = h.bottom + STOREY * storeys
			h.roof = SCENERY_ROOFS[houseRng:NextInteger(1, #SCENERY_ROOFS)]
			if cl.small and (h.roof == "MansardRail" or h.roof == "TerraceParapet") then
				h.roof = "Hipped"
			end
			h.ridge = h.top + ROOF_HEIGHT[h.roof]
			-- The front faces the cluster's middle (along the house's short side).
			if turned then
				h.front = if cl.x > h.x then "E" else "W"
			else
				h.front = if cl.z > h.z then "S" else "N"
			end
			-- Some of the bigger houses get a corner turret, 3 studs proud of the footprint.
			if not cl.small and storeys >= 3.5 and houseRng:NextNumber() < 0.3 then
				h.turret = true
				h.reach = 3
			end
			local hx, hz = extents(h)
			if
				onTier(h.tier, h.x, h.z, hx, hz, 3)
				and clearOfAvoid(h.x, h.z, hx, hz, if cl.small then 0.6 else nil)
				and clearOfHouses(h.x, h.z, hx, hz, 4)
				and not overlapsList(layout.alleys, h.x, h.z, hx, hz, 3)
				and clearOfPads(h.x, h.z, hx, hz, h.bottom, h.ridge, HOUSE_CLEAR)
			then
				placed += 1
				h.name = string.format("%s_House%d", cl.name, placed)
				table.insert(houses, h)
			end
		end
		table.insert(layout.houseClusters, {
			name = cl.name,
			tier = cl.tier,
			x = cl.x,
			z = cl.z,
			houses = placed + alleyHouses,
			alleyHouses = alleyHouses,
		})
	end
	layout.landmarks = {}
	layout.landmarks.clockTower = placeGroup("TownSquare", "Town", landing.x, landing.z - 40, 40, 150, {
		{
			kind = "tower",
			piece = "ClockTower",
			label = "ClockTower",
			dx = -10,
			dz = 0,
			sx = 9.5,
			sz = 9.5,
			height = 53.3,
			front = "E",
		},
		{ kind = "prop", piece = "Fountain", label = "Fountain", dx = 5, dz = 0, sx = 7.2, sz = 7.2, height = 5.6 },
		{ kind = "prop", piece = "GardenPocket", label = "Garden", dx = 5, dz = -11, sx = 6, sz = 6, height = 7.4 },
		{ kind = "prop", piece = "GardenPocket", label = "Garden", dx = 5, dz = 11, sx = 6, sz = 6, height = 7.4 },
		{
			kind = "prop",
			piece = "Bench",
			label = "Bench",
			dx = 13,
			dz = 0,
			sx = 1.8,
			sz = 4.2,
			height = 2.7,
			front = "W",
		},
		{ kind = "prop", piece = "StreetLamp", label = "Lamp", dx = -3, dz = -7, sx = 1.6, sz = 1.6, height = 8.1 },
		{ kind = "prop", piece = "StreetLamp", label = "Lamp", dx = -3, dz = 7, sx = 1.6, sz = 1.6, height = 8.1 },
	})
	local bellTower = function(group, tierName, cx, cz)
		return placeGroup(group, tierName, cx, cz, 0, 45, {
			{
				kind = "tower",
				piece = "BellTower",
				label = "BellTower",
				dx = 0,
				dz = 0,
				sx = 7.2,
				sz = 7.2,
				height = 34.8,
				front = "S",
			},
			{ kind = "prop", piece = "StreetLamp", label = "Lamp", dx = 5.5, dz = 4, sx = 1.6, sz = 1.6, height = 8.1 },
		})
	end
	layout.landmarks.bellTowerLow = bellTower("TerraceBells", "TerraceLow", 130, -145)
	layout.landmarks.bellTowerHigh = bellTower("UpperBells", "TerraceHigh", -80, -250)
	layout.houses = houses
	layout.houseClear = { wing = WING_CLEAR, house = HOUSE_CLEAR }
	-- How tall the houses stand above each tier (GrayboxBuilder raises the tier's route zone over
	-- them, so a player carrying a critter across a roof keeps it).
	layout.houseHeadroom = {}
	for _, h in houses do
		local above = h.ridge - h.bottom
		layout.houseHeadroom[h.tier] = math.max(layout.houseHeadroom[h.tier] or 0, above)
		local hx, hz = extents(h)
		table.insert(layout.keepClear, { h.x, h.z, math.sqrt(hx * hx + hz * hz) + 3 })
	end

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

-- Layer 3: Rainbow Rafters (its own module; docs/layer3-rainbow-rafters.md).
Layouts.Layer3 = require(ReplicatedStorage.Shared.RaftersLayout)

-- Layer 4: Thunder Shelf (its own module too; docs/layer4-thunder-shelf.md).
Layouts.Layer4 = require(ReplicatedStorage.Shared.ThunderLayout)

-- The zones of `layer` players can climb to, as zone name -> title. A Spur or Summit whose stage isn't
-- built yet (none of its pads has a `from`) isn't one: strays and Sky Shower stars stay out of it.
function Layouts.openZones(layer: number): { [string]: string }
	local open = {}
	local layout = (Layouts :: any)["Layer" .. layer]
	for _, zone in if layout then layout.zones else {} do
		local built = zone.name == "Loop"
		for _, pad in zone.pads do
			built = built or pad.from ~= nil
		end
		if built then
			open[zone.name] = zone.title
		end
	end
	return open
end

return Layouts
