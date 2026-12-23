--[[
	SecretsConfig: each floor's lighthouse, song stones, hidden find and hoop dash, as data
	(docs/secrets.md). src/server/Dev/SecretsBuilder builds them into Workspace.Secrets.

	Points are { x, z, y?, slack? } as in PlaygroundConfig: studs from the island's centre when the floor
	has `island`, else world studs, with y over the floor's `top`. The builder moves each one to the
	nearest open, flat ground, so they only need to be roughly right.

	Secret ids ("L1_Light", "L1_Song", "L1_Find") and dash ids ("L1") are saved in player data: never
	rename or reuse one.
]]

local SecretsConfig = {}

export type Point = { [any]: any }
export type Floor = {
	layer: number,
	name: string,
	island: string?,
	top: number,
	light: { at: Point, title: string, hint: string },
	song: { at: Point, stones: number, tune: { number }, hint: string },
	find: { at: Point, kind: string, prompt: string, line: string, hint: string },
	dash: { title: string, points: { Point } },
}

-- Feathers (the currency), once each.
SecretsConfig.Rewards = {
	Light = 5,
	Song = 3,
	Find = 2,
	-- All of the secrets on every floor.
	All = 20,
	-- For each medal the first time you earn it or a better one: gold straight away pays all three.
	Medal = { 1, 2, 3 },
}

SecretsConfig.Medals = { "Bronze", "Silver", "Gold" }

-- The hoop dash. Medal times are the route's length at running speed times these.
SecretsConfig.Dash = {
	Pace = { Gold = 1.12, Silver = 1.35, Bronze = 1.8 },
	-- Studs between hoops, along the route.
	Spacing = 38,
	-- How close to a hoop's middle counts as through it. The server allows a little more, because its
	-- copy of the player lags.
	Reach = 7,
	ServerReach = 9,
	-- Standing this close to the start pad's middle gets you ready; the clock starts as you leave it.
	PadRadius = 5,
	-- A run ends this long after the bronze time, or this far from the next hoop.
	Grace = 1.25,
	LostDistance = 170,
}

-- How close to a lighthouse's lamp lights it, and to a song stone's middle counts as on it (server).
SecretsConfig.LampReach = 7
SecretsConfig.StoneReach = 9

-- Semitones over the first stone: any order of a pentatonic scale sounds like a tune.
SecretsConfig.Scale = { 0, 2, 4, 7, 9 }

SecretsConfig.Floors = {
	{
		layer = 1,
		name = "Meadow Hills",
		island = "Daisy",
		top = 0,
		light = {
			at = { 150, -40 },
			title = "Meadow Light",
			hint = "A lighthouse in a meadow? Somebody should light it.",
		},
		song = {
			at = { -140, -120 },
			stones = 4,
			tune = { 1, 3, 2, 4 },
			hint = "Four stones in the grass hum when you walk past.",
		},
		find = {
			at = { 205, 95 },
			kind = "Duck",
			prompt = "Squeak",
			line = "Squeak! He has guarded this shore since the clouds were small.",
			hint = "Something yellow keeps watch over the lake.",
		},
		dash = {
			title = "Daisy Dash",
			points = { { -40, 180 }, { -140, 90 }, { -150, -17 }, { -40, -130 }, { 60, -149 }, { 140, 20 } },
		},
	},
	{
		layer = 2,
		name = "Kite Cliffs",
		top = 1024,
		light = { at = { -190, -250 }, title = "Kite Light", hint = "Kites can't find their way home in the dark." },
		song = {
			at = { -215, -118 },
			stones = 4,
			tune = { 2, 4, 1, 3, 2 },
			hint = "Out west, past the washing lines, the ground knows a song.",
		},
		find = {
			at = { 300, -300 },
			kind = "Plane",
			prompt = "Unfold",
			line = 'It says: "If found, please throw again."',
			hint = "Not everything that flies here has a string.",
		},
		dash = {
			title = "Rooftown Dash",
			points = { { 90, -60 }, { 150, -106 }, { 260, -135 }, { 315, -230 }, { 335, -370 }, { 260, -480 } },
		},
	},
	{
		layer = 3,
		name = "Rainbow Rafters",
		top = 2048,
		light = { at = { 190, -330 }, title = "Rainbow Light", hint = "Seven colours, and one lamp still dark." },
		song = {
			at = { -130, -110 },
			stones = 5,
			tune = { 1, 3, 5, 2, 4, 1 },
			hint = "Rain taught five stones a tune.",
		},
		find = {
			at = { -300, -300 },
			kind = "Sock",
			prompt = "Pick up",
			line = "One sock, bone dry. Its twin is still out there, somewhere.",
			hint = "Every attic has exactly one of these.",
		},
		dash = {
			title = "Lakeside Dash",
			points = { { 30, -45 }, { 110, -85 }, { 165, -170 }, { 180, -270 }, { 130, -370 }, { 40, -430 } },
		},
	},
	{
		layer = 4,
		name = "Thunder Shelf",
		top = 3072,
		light = { at = { -210, -290 }, title = "Thunder Light", hint = "Thunder is easier to find with a light on." },
		song = {
			at = { -60, -480 },
			stones = 5,
			tune = { 5, 2, 4, 1, 3, 5, 3 },
			hint = "Past the kettle, five stones hold one long tune.",
		},
		find = {
			at = { 160, -110 },
			kind = "Teacup",
			prompt = "Stir",
			line = "A storm in a teacup. Technically, the whole forecast.",
			hint = "The smallest storm on the shelf is already poured.",
		},
		dash = {
			title = "Kettle Dash",
			points = { { -50, -60 }, { -125, -120 }, { -165, -215 }, { -135, -330 }, { -70, -410 }, { 0, -400 } },
		},
	},
} :: { Floor }

SecretsConfig.Kinds = { "Light", "Song", "Find" }

function SecretsConfig.id(layer: number, kind: string): string
	return "L" .. layer .. "_" .. kind
end

-- How many secrets there are on all floors.
function SecretsConfig.total(): number
	return #SecretsConfig.Floors * #SecretsConfig.Kinds
end

function SecretsConfig.floor(layer: number): Floor?
	for _, floor in SecretsConfig.Floors do
		if floor.layer == layer then
			return floor
		end
	end
	return nil
end

-- The next step of a song: how far along `tune` you are after stepping on `stone` with `progress` notes
-- right, and whether that finished it. A wrong stone starts you over, on that stone if it's the first note.
function SecretsConfig.press(tune: { number }, progress: number, stone: number): (number, boolean)
	if tune[progress + 1] == stone then
		return progress + 1, progress + 1 == #tune
	end
	return if tune[1] == stone then 1 else 0, false
end

-- The medal for a time: 3 gold, 2 silver, 1 bronze, 0 none.
function SecretsConfig.medal(seconds: number, gold: number, silver: number, bronze: number): number
	return if seconds <= gold then 3 elseif seconds <= silver then 2 elseif seconds <= bronze then 1 else 0
end

return SecretsConfig
