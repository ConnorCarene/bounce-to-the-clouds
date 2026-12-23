--[[
	AmbienceConfig: tuning for the ambient motion and sound that make the map feel alive
	(src/client/Visuals/Ambience and AmbientSound). Everything here runs on each player's own
	device; the server never sees it.

	Sounds are Roblox-licensed Creator Store audio (ProSoundEffects), free for any experience.
	Textures: leaf and petal are ours (art/environment/ambience in the research folder).
]]

local AmbienceConfig = {}

-- Global wind (Workspace.GlobalWind, studs a second). Sways terrain grass and pushes every
-- particle that has WindAffectsDrag (smoke, wisps, leaves, petals).
AmbienceConfig.Wind = Vector3.new(6, 0, -3)

-- How often the distance checks run (emitters and spot sounds on/off), seconds.
AmbienceConfig.CullEvery = 0.5

-- Things that hang off a string and flap in the wind: bunting pennants, kite tails, washing.
AmbienceConfig.Flutter = {
	-- Model names that hold fluttering parts, and the part names inside them that flutter.
	Holders = { Bunting = true, DryingLine = true, ClothLine = true },
	Parts = { Pennant = true, KiteTail = true, Cloth = true, HungKite = true },
	-- Swing each way about the string, degrees.
	Angle = 16,
	-- Updates a second, and only within this many studs of the camera.
	Rate = 20,
	Range = 170,
}

-- Small flags on a pole (the deposit box flags) wave about the pole.
AmbienceConfig.Flags = { Angle = 22, Range = 170 }

-- The clock tower's kite weathervane turns to and fro in the wind.
AmbienceConfig.Vane = { Angle = 35, Range = 400 }

-- Chimney smoke. Chimneys are found by name (the hillside kit's pots, the layer 1 barn's chimney).
AmbienceConfig.Smoke = {
	Range = 450,
	Rate = 1.6,
	Color = Color3.fromRGB(240, 236, 230),
}

-- Mist at the foot of the layer 1 waterfalls.
AmbienceConfig.Mist = { Range = 500, Rate = 5 }

-- Cloud wisps drifting round each island just under the rim, and over the hub's cloud floor.
AmbienceConfig.Wisps = {
	Range = 1500,
	-- One emitter per this many studs of rim.
	Spacing = 170,
	-- Out from the island's edge, and down from its top, studs.
	Out = 30,
	Below = 35,
	Rate = 0.22,
	Islands = {
		Layer1 = { "Daisy", "Windmill", "Hilltop" },
		Layer2 = { "Town", "TerraceLow", "TerraceHigh", "Shoulders", "Peak" },
		Layer3 = { "Shore", "Garden", "Loft" },
		Layer4 = { "Moss", "Rack", "Anvil" },
	},
	-- The hub's cloud floor ring (Config.HubGround: the ground disc is r 260).
	Hub = { radius = 330, y = 6, count = 12 },
}

-- Little flocks circling over places. center is where they circle, radius how wide.
AmbienceConfig.Birds = {
	Range = 650,
	Rate = 30,
	Speed = 16,
	Color = Color3.fromRGB(62, 66, 84),
	Flocks = {
		{ name = "Plaza", center = Vector3.new(0, 75, 0), radius = 90, count = 5 },
		{ name = "Lake", center = Vector3.new(520, 150, -760), radius = 200, count = 6 },
		{ island = { "Layer1", "Daisy" }, up = 55, radius = 140, count = 5 },
		{ island = { "Layer1", "Windmill" }, up = 55, radius = 140, count = 4 },
		{ island = { "Layer1", "Hilltop" }, up = 60, radius = 130, count = 5 },
		{ island = { "Layer2", "Town" }, up = 70, radius = 120, count = 5 },
		{ island = { "Layer2", "Peak" }, up = 45, radius = 90, count = 4 },
		{ island = { "Layer3", "Shore" }, up = 60, radius = 120, count = 5 },
		{ island = { "Layer4", "Moss" }, up = 150, radius = 170, count = 4 },
	},
}

-- Falling leaves (floor 2, autumn) and drifting petals (floor 1, spring), round the camera.
AmbienceConfig.Fall = {
	Leaf = "rbxassetid://93561573193987",
	Petal = "rbxassetid://86016712138802",
	-- Box over the camera that they fall out of, studs.
	Box = Vector3.new(100, 4, 100),
	Above = 28,
	Leaves = {
		{ color = Color3.fromRGB(232, 128, 44), rate = 3.5 },
		{ color = Color3.fromRGB(196, 74, 40), rate = 2.5 },
		{ color = Color3.fromRGB(242, 190, 64), rate = 2.5 },
	},
	Petals = {
		{ color = Color3.fromRGB(255, 196, 214), rate = 2.5 },
		{ color = Color3.fromRGB(255, 246, 236), rate = 1.8 },
	},
	-- Floor 3: petals again, in the rainbow's colours.
	Blossom = {
		{ color = Color3.fromRGB(206, 186, 255), rate = 1.6 },
		{ color = Color3.fromRGB(176, 226, 255), rate = 1.2 },
		{ color = Color3.fromRGB(255, 196, 222), rate = 1.2 },
	},
	-- Floor 4: sparks drifting off the jars.
	Sparks = {
		{ color = Color3.fromRGB(150, 245, 215), rate = 1.2 },
		{ color = Color3.fromRGB(255, 206, 170), rate = 0.8 },
	},
}

-- Ambient sound. Beds are long loops that play everywhere at a volume set by where you are;
-- spots are 3D sounds on things in the world (only playing when you're near).
local function id(n: number): string
	return "rbxassetid://" .. n
end

AmbienceConfig.Sound = {
	-- How fast bed volumes follow where you are (fraction of the way a second).
	Fade = 0.6,
	-- Master volume for all of it (a SoundGroup, so a settings toggle can mute it later).
	Volume = 1,
	Beds = {
		-- Spawn plaza: busy morning birds.
		PlazaBirds = { id = id(9112831666), volume = 0.22, zone = "Plaza" },
		PlazaSoft = { id = id(9113444532), volume = 0.2, zone = "Plaza" },
		-- Meadow Hills (floor 1 islands): peaceful birds, breeze in the leaves.
		MeadowBirds = { id = id(9113444532), volume = 0.32, zone = "Meadow" },
		MeadowLeaves = { id = id(9116258071), volume = 0.14, zone = "Meadow" },
		-- Kite Town (floor 2, autumn): rustling leaves, distant mountain birds.
		TownLeaves = { id = id(9116258282), volume = 0.3, zone = "Town" },
		TownBirds = { id = id(9112832297), volume = 0.2, zone = "Town" },
		-- Rainbow Rafters (floor 3): soft birds after the rain, a little breeze.
		RaftersBirds = { id = id(9113444532), volume = 0.2, zone = "Rafters" },
		RaftersLeaves = { id = id(9116258071), volume = 0.12, zone = "Rafters" },
		-- Thunder Shelf (floor 4): a steady breeze, no birds to speak of.
		ShelfLeaves = { id = id(9116258071), volume = 0.16, zone = "Shelf" },
		ShelfWind = { id = id(9114057104), volume = 0.12, zone = "Shelf" },
		-- Wind: rises between floors (flying up), up high on the Hilltop and the Peak.
		Wind = { id = id(9113286969), volume = 0.45, zone = "Wind" },
		HighWind = { id = id(9114057104), volume = 0.4, zone = "HighWind" },
	},
	Spots = {
		-- name test -> sound
		Waterfall = { id = id(9120552671), volume = 0.55, min = 18, max = 150 },
		Fountain = { id = id(9120557412), volume = 0.4, min = 8, max = 60 },
		Chimes = { id = id(9120750051), volume = 0.45, min = 10, max = 90 },
	},
	-- Plaza: full inside this radius of the hub centre (floor 1, low down), fading out by PlazaFade.
	PlazaRadius = 270,
	PlazaFade = 140,
	PlazaTop = 80,
}

return AmbienceConfig
