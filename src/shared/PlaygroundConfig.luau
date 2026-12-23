--[[
	PlaygroundConfig: the bounce clouds and golden feathers on the islands, as data
	(docs/sky-playground.md). src/server/Dev/Playground builds them into Workspace.Playground, and
	moves each one to the nearest clear ground, so the points here only need to be roughly right.

	Points are { x, z, y? }. x and z are studs from the island's center when the floor has `island`
	(Daisy; a hop chain or feather can name another), else world studs. y is the ground's height over the floor's `top` (default 0): the
	builder only accepts ground within `slack` (default 6) of it, so a point never lands on a roof.

	hops: chains of bounce clouds. A player is tossed from each point to the next along a fixed arc and
	lands beside the next cloud, so they can stop there or carry on. The last point is only a landing.
	`title` is the sign over the first cloud.

	feathers: { x, z, y?, id }. Each id is saved in data.goldenFeathers, so never reuse or rename one.
]]

local PlaygroundConfig = {}

export type Point = { [any]: any }
export type Floor = {
	layer: number,
	name: string,
	island: string?,
	top: number,
	hops: { { title: string, island: string?, points: { Point } } },
	feathers: { Point },
}

PlaygroundConfig.Floors = {
	{
		layer = 1,
		name = "Meadow Hills",
		island = "Daisy",
		top = 0, -- over the island's own top
		hops = {
			{
				title = "Giant Tree",
				points = { { -75, 200 }, { -95, 70 }, { -30, 22, y = 32, slack = 9 } },
			},
			{
				title = "North Meadow",
				points = { { 25, -62, y = 32, slack = 9 }, { 5, -205 }, { -95, -360, slack = 9 } },
			},
			{
				-- Round the six small floating islands off the west side, and back to the north arm.
				title = "Floating Islands",
				points = {
					{ -185, 135 },
					{ -300, 150, y = -30, slack = 9 },
					{ -400, -40, y = 10, slack = 9 },
					{ -330, -120, y = 40, slack = 9 },
					{ -420, -250, y = -25, slack = 9 },
					{ -300, -420, y = 60, slack = 9 },
					{ -230, -560, y = 20, slack = 9 },
					{ -110, -500 },
				},
			},
			{
				-- From the west meadow past the barn and the orchard to the north rim.
				title = "Farm Tour",
				island = "Windmill",
				points = { { -400, 180 }, { -290, 30 }, { -190, -90 }, { -120, -215 }, { 20, -190 }, { 130, -225 } },
			},
			{
				-- From the north arm down the east side of the summit hill to the south-east meadow.
				title = "Hilltop Tour",
				island = "Hilltop",
				points = { { -110, -390 }, { 20, -330 }, { 75, -215 }, { 165, -30 }, { 235, 90 }, { 90, 210 } },
			},
		},
		feathers = {
			{ -58, 208, id = "L1_Terrace" }, -- in plain sight at the top of the Loop
			{ 14, -44, y = 36, slack = 9, id = "L1_GiantTree" },
			{ -314, 40, y = -20, slack = 3, id = "L1_WaterfallCave" },
			{ 216, 136, slack = 3, id = "L1_LakeLeap" },
			{ 45, -285, id = "L1_NorthLookout" },
			{ 105, -435, id = "L1_FarBoulders" },
			{ -292, 158, y = -30, slack = 9, id = "L1_Floating1" },
			{ -406, -34, y = 10, slack = 9, id = "L1_Floating2" },
			{ -320, -112, y = 40, slack = 9, id = "L1_Floating3" },
			{ -412, -242, y = -25, slack = 9, id = "L1_Floating4" },
			{ -288, -410, y = 60, slack = 9, id = "L1_Floating5" },
			{ -222, -552, y = 20, slack = 9, id = "L1_Floating6" },
			{ -268, -33, island = "Windmill", id = "L1_BarnMeadow" },
			{ -415, 198, island = "Windmill", id = "L1_WestFarm" },
			{ 110, 138, island = "Windmill", id = "L1_WheatFields" },
			{ -80, -190, island = "Windmill", id = "L1_Orchard" },
			{ 341, -61, island = "Windmill", id = "L1_EastRim" },
			{ 45, -55, y = 34, slack = 9, island = "Windmill", id = "L1_UnderTheSails" },
			{ -62, -464, island = "Hilltop", id = "L1_NorthArm" },
			{ -190, -160, island = "Hilltop", id = "L1_PineWood" },
			{ 280, 94, island = "Hilltop", id = "L1_SunriseRim" },
			{ 160, 120, island = "Hilltop", id = "L1_LakeSide" },
			{ 20, -60, y = 60, slack = 9, island = "Hilltop", id = "L1_Summit" },
			{ -235, -40, y = 54, slack = 3, island = "Hilltop", id = "L1_CastleLookout" },
		},
	},
	{
		layer = 2,
		name = "Kite Cliffs",
		top = 1024,
		hops = {
			{
				-- Round the lower town's rim, past each group of hiding spots. The hill bulges out between
				-- them, so the points follow the rim closely enough for each arc to miss it.
				title = "Round the Town",
				points = {
					{ -65, -62 },
					{ -175, -90 },
					{ -217, -296 },
					{ -224, -372 },
					{ -207, -440 },
					{ -130, -500 },
					{ 20, -556 },
					{ 108, -561 },
					{ 190, -505 },
					{ 262, -490 },
					{ 322, -434 },
					{ 342, -365 },
					{ 318, -225 },
					{ 262, -130 },
					{ 195, -75 },
					{ 115, -52 },
				},
			},
		},
		feathers = {
			{ -45, -45, id = "L2_Landing" },
			{ -215, -160, id = "L2_DryingGreens" },
			{ -232, -340, id = "L2_WestStreets" },
			{ 95, -560, id = "L2_NorthEdge" },
			{ 335, -420, id = "L2_EastStreets" },
			{ 262, -471, id = "L2_HiddenCave", cave = true },
			{ 120, -100, y = 60, id = "L2_LowerTerrace" },
			{ -165, -380, y = 128, id = "L2_WestTerrace" },
			{ 125, -500, y = 128, id = "L2_NorthRocks" },
			{ -130, -365, y = 200, id = "L2_KiteField" },
			{ 250, -365, y = 200, id = "L2_SailLoft" },
			{ 53, -420, y = 400, id = "L2_Peak" },
		},
	},
	{
		layer = 3,
		name = "Rainbow Rafters",
		top = 2048,
		hops = {
			{
				-- From the landing round the east shore to the far side of the lake.
				title = "Round the Lake",
				points = { { 40, -52 }, { 128, -112 }, { 172, -262 }, { 118, -372 }, { 20, -420 } },
			},
		},
		feathers = {
			{ -45, -18, id = "L3_Landing" }, -- in plain sight
			{ 0, -232, y = -4, slack = 3, id = "L3_MidLake" },
			{ 222, -238, id = "L3_RainbowsEnd" }, -- where else
			{ 60, -505, id = "L3_FarShore" },
			{ -150, -60, id = "L3_DyeWorks" },
			{ -205, -180, y = 48, id = "L3_DyeTerrace" },
			{ -338, -348, id = "L3_BehindTheLoft" },
			{ -262, -362, y = 88, id = "L3_GardenWest" },
			{ -98, -388, y = 88, id = "L3_GardenEast" },
			{ -170, -234, y = 128, slack = 3, id = "L3_Eaves" },
			{ -62, -300, y = 280, slack = 3, id = "L3_CloudLoftWest" },
			{ 60, -305, y = 280, slack = 3, id = "L3_CloudLoftEast" },
		},
	},
	{
		layer = 4,
		name = "Thunder Shelf",
		top = 3072,
		hops = {
			{
				-- From the landing round the west of the kettle to the far meadow.
				title = "Round the Kettle",
				points = { { -45, -100 }, { -112, -135 }, { -158, -225 }, { -140, -345 }, { -62, -415 } },
			},
		},
		feathers = {
			{ 14, -20, id = "L4_Landing" }, -- in plain sight
			{ -98, -262, id = "L4_UnderTheSpout" },
			{ -262, -215, id = "L4_WestRim" },
			{ -80, -530, id = "L4_FarMeadow" },
			{ 178, -60, id = "L4_CrateYard" },
			{ 12, -300, id = "L4_BehindTheKettle" },
			{ 150, -160, y = 48, id = "L4_CellarSteps" },
			{ 88, -145, y = 48, id = "L4_CellarCorner" },
			{ 205, -330, y = 88, id = "L4_RackEast" },
			{ 60, -368, y = 88, id = "L4_RackBack" },
			{ -78, -318, y = 280, slack = 3, id = "L4_ThunderheadWest" },
			{ 48, -335, y = 280, slack = 3, id = "L4_ThunderheadEast" },
		},
	},
} :: { Floor }

-- The floor an id belongs to.
function PlaygroundConfig.floorOf(id: string): Floor?
	for _, floor in PlaygroundConfig.Floors do
		for _, feather in floor.feathers do
			if feather.id == id then
				return floor
			end
		end
	end
	return nil
end

return PlaygroundConfig
