--[[
	Layouts: the graybox geometry of each layer as data. GrayboxBuilder (server, Studio-only) builds
	the parts from it, and the Studio test bots (client) read it to know where to walk and jump.
	Coordinates are studs. `top` values and path point heights are absolute (y), already offset by
	the layer's base height from Config.World.

	Pads: x, z are the center; sx, sz the footprint. Layer 1's pads are pillars from the ground;
	layer 2's float (they're sky islands). The builder's audits measure the gaps from the built parts
	(docs/jump-measurements.md bands), so the numbers in comments here are design intent only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Layouts = {}

local B1 = Config.World.Layers[1].baseY
local B2 = Config.World.Layers[2].baseY

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- Layer 1: Meadow Hills, on the ground north of the plaza ------------------------------------------

Layouts.Layer1 = {
	index = 1,
	folder = "Layer1_MeadowHills",
	base = B1,
	style = "pillar",
	species = "Puff",
	-- The climb, in order. The last pad is the critter ledge.
	climb = {
		{ name = "Climb00_Start", x = 0, z = -42, sx = 12, sz = 12, top = B1 + 1, color = "start" },
		{ name = "Climb01", x = 0, z = -54, sx = 8, sz = 8, top = B1 + 3, color = "climb" },
		{ name = "Climb02", x = 0, z = -65, sx = 8, sz = 8, top = B1 + 6, color = "climb" },
		{ name = "Climb03", x = 0, z = -76, sx = 8, sz = 8, top = B1 + 9, color = "climb" },
		{ name = "Climb04", x = 0, z = -88, sx = 8, sz = 8, top = B1 + 11, color = "climb" },
		-- The twist (~70%): the route turns east and takes its biggest rise onto a smaller pad.
		{ name = "Climb05_Twist", x = 10.5, z = -88, sx = 6, sz = 6, top = B1 + 15, color = "twist" },
		{ name = "Climb06_CritterLedge", x = 23.5, z = -88, sx = 16, sz = 12, top = B1 + 18, color = "ledge" },
	},
	-- The safe path home: switchbacks. It leaves the ledge north, crosses behind the climb on a
	-- bridge (11+ studs from the climb's last pads, so it's no shortcut up), then zigzags down the
	-- west side and ends on the ground at (-44, -30), outside the catch cloud. Ramps at most 13.2°.
	-- About 186 studs; with the lane, ~3x the fast drop's time (bot: docs/layer2-kite-cliffs.md).
	safePath = {
		width = 6,
		lipHeight = 1,
		points = {
			v(20, B1 + 18, -94), -- the critter ledge's north edge
			v(20, B1 + 18, -106),
			v(-20, B1 + 15, -106), -- bridge behind the climb
			v(-20, B1 + 7, -66),
			v(-32, B1 + 7, -66),
			v(-32, B1 + 3, -83), -- switchback, back north
			v(-44, B1 + 3, -83),
			v(-44, B1 + 0, -30), -- ground, south of the catch cloud
		},
	},
	-- Ground lane (flat strip, no collision) from the safe path's end to the plaza edge.
	safeLane = { v(-44, B1, -30), v(-24.8, B1, -16.9) },
	-- The fast drop: straight south off the ledge toward the plaza. Four jumps DOWN, 4 studs each,
	-- over 6-stud gaps onto 4x4 pads (Standard band), then an 8x8 exit pad. 40+ studs from every part
	-- of the safe path.
	fastDrop = {
		{ name = "Fast01", x = 27, z = -74, sx = 4, sz = 4, top = B1 + 14 },
		{ name = "Fast02", x = 27, z = -64, sx = 4, sz = 4, top = B1 + 10 },
		{ name = "Fast03", x = 27, z = -54, sx = 4, sz = 4, top = B1 + 6 },
		{ name = "Fast04_Exit", x = 27, z = -42, sx = 8, sz = 8, top = B1 + 2 },
	},
	fastLane = { v(27, B1, -38), v(17.4, B1, -24.5) },
	-- Arches at the ledge: green over the safe path's first step (north edge), orange over the fast
	-- drop's first jump (south edge).
	safeArch = { v(16.5, B1 + 18, -94), v(23.5, B1 + 18, -94) },
	fastArch = { v(23.5, B1 + 18, -82), v(30.5, B1 + 18, -82) },
	spawnOffsets = { v(-4, 0, 3), v(1, 0, -3), v(5, 0, 3) },
	-- Catch clouds (min, max corners): the ground under the ledge, safe path and fast drop, plus
	-- ~12 studs around them. They stop at z -46 so the fast drop's exit pad steps out onto plain hub
	-- ground. They leave out a strip (x -48..-40) under the safe path's last leg: that leg ramps from
	-- 3 studs high down to the ground, and a catch cloud under it would catch players walking on it.
	catchClouds = {
		{ name = "CatchCloud_Layer1", min = v(-40, B1 - 6, -122), max = v(44, B1 + 3.8, -46) },
		{ name = "CatchCloud_West", min = v(-58, B1 - 6, -122), max = v(-48, B1 + 3.8, -46) },
	},
}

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
