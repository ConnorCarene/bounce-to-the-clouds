--[[
	HidingSpots: the things critters hide in besides clouds, and how each one moves when its critter
	peeks out. HuntService puts them out; CloudDisguise animates them on each player's device.

	Each kind is a model in ServerStorage.HidingSpots.<kind>, 1 stud = 1 unit, pivot on the ground
	point, facing -Z (sources: hides.py and build_hides.py in the project files). Its parts are named
	<kind>_<group>_<colour or Outline>, and a group moves as one. Groups starting with "Tell" are the
	critter's own bits: hidden until it peeks, and left out of decoys. A kind with no model in the
	place is skipped, and a cloud goes there instead.

	  layer   the layer it belongs on (Islands.hideSpots `kinds` says which spots)
	  noun    "Just a <noun>..." when a decoy is poked; the prompt shows it with a capital
	  scale   its size beside a cloud of the same bucket
	  puff    colour of the puffs when it bursts
	  bits    what flies out of it when it bursts (Config.Burst.Bits)
	  sway    how far it rocks in the breeze, degrees
	  groups  group -> pose, in the model's space at scale 1. A pose turns the group by `turn`
	          degrees about `axis` through `hinge` and slides it by `slide`, all the way at full
	          peek. `hide` is the other way round: the offset it's tucked away by when not peeking.
	          `wind` rocks the group that many degrees about the same hinge and axis.
	          `spin` turns it that many degrees a second, and backwards while peeking.
	  float   for kinds that stand in water: { water = its depth, with a little to spare; pad = the
	          floating part's height at scale 1 }. A small one is lifted until it floats.
	  rock    degrees the whole thing jiggles while peeking
]]

local HidingSpots = {}

export type Pose = {
	hinge: Vector3?,
	axis: Vector3?,
	turn: number?,
	slide: Vector3?,
	hide: Vector3?,
	wind: number?,
	spin: number?,
}

export type Kind = {
	layer: number,
	noun: string,
	scale: number,
	puff: Color3,
	bits: string,
	sway: number,
	rock: number?,
	float: { water: number, pad: number }?,
	groups: { [string]: Pose },
}

HidingSpots.KINDS = {
	-- The two front petals drift open; two eyes look out.
	Bloom = {
		layer = 1,
		noun = "flower",
		scale = 0.9,
		puff = Color3.fromHex("FBCBDA"),
		bits = "Petals",
		sway = 2.5,
		groups = {
			PetalL = { hinge = Vector3.new(0, 1.15, 0), axis = Vector3.new(-0.866, 0, -0.5), turn = 50 },
			PetalR = { hinge = Vector3.new(0, 1.15, 0), axis = Vector3.new(-0.866, 0, 0.5), turn = 50 },
		},
	},
	-- The cap tips back like a lid (far enough to see the eyes from a player's height).
	Toadstool = {
		layer = 1,
		noun = "toadstool",
		scale = 0.9,
		puff = Color3.fromHex("B7A0E6"),
		bits = "Spores",
		sway = 0.8,
		groups = {
			Cap = {
				hinge = Vector3.new(0, 1.5, 1.1),
				axis = Vector3.new(-1, 0, 0),
				turn = -26,
				slide = Vector3.new(0, 0.12, 0),
			},
		},
	},
	-- A white head pops up on top, blue feet poke out underneath and it rocks a little.
	Bale = {
		layer = 1,
		noun = "hay bale",
		scale = 0.9,
		puff = Color3.fromHex("E3C799"),
		bits = "Straw",
		sway = 0,
		rock = 2.5,
		groups = {
			TellFeet = { hide = Vector3.new(0, 0, 0.8) },
			TellHead = { hide = Vector3.new(0, -1.1, 0) },
			TellFace = { hide = Vector3.new(0, -1.1, 0) },
		},
	},
	-- The tail swings round against the wind.
	KitePost = {
		layer = 2,
		noun = "kite",
		scale = 0.75,
		puff = Color3.fromHex("F27B6B"),
		bits = "Scraps",
		sway = 0.6,
		groups = {
			Tail = { hinge = Vector3.new(-0.1, 1.6, 0), axis = Vector3.new(0, 1, 0), turn = -165, wind = 9 },
		},
	},
	-- The cloth lifts at the front; two eyes peek out.
	Basket = {
		layer = 2,
		noun = "basket",
		scale = 0.9,
		puff = Color3.fromHex("FFF7EC"),
		bits = "Scraps",
		sway = 0,
		groups = {
			Cloth = {
				hinge = Vector3.new(0, 1.62, 1.2),
				axis = Vector3.new(-1, 0, 0),
				turn = -14,
				slide = Vector3.new(0, 0.34, 0),
			},
		},
	},
	-- The wheel spins backwards; ears and eyes pop out of the moss.
	Pinwheel = {
		layer = 2,
		noun = "pinwheel",
		scale = 0.8,
		puff = Color3.fromHex("8CC58A"),
		bits = "Leaves",
		sway = 0,
		groups = {
			Wheel = { hinge = Vector3.new(0, 3, -0.16), axis = Vector3.new(0, 0, 1), spin = 70 },
			TellEars = { hide = Vector3.new(0, -0.75, 0) },
			TellFace = { hide = Vector3.new(0, -0.75, 0) },
		},
	},
	-- A head comes up out of the water, ripples round it.
	Puddle = {
		layer = 3,
		noun = "puddle",
		scale = 0.95,
		puff = Color3.fromHex("BFE6F5"),
		bits = "Drops",
		sway = 0,
		groups = {
			TellHead = { hide = Vector3.new(0, -0.95, 0) },
			TellFace = { hide = Vector3.new(0, -0.95, 0) },
			TellFeet = { hide = Vector3.new(0, -0.6, 0) },
		},
	},
	-- Someone looks over the rim of the rain barrel, and it rocks.
	Barrel = {
		layer = 3,
		noun = "rain barrel",
		scale = 0.9,
		puff = Color3.fromHex("8FD3EC"),
		bits = "Drops",
		sway = 0,
		rock = 2,
		groups = {
			TellHead = { slide = Vector3.new(0, 0.4, 0), hide = Vector3.new(0, -1.25, 0) },
			TellFace = { slide = Vector3.new(0, 0.4, 0), hide = Vector3.new(0, -1.25, 0) },
		},
	},
	-- The umbrella tips back; whoever was up inside it drops down to look.
	Brolly = {
		layer = 3,
		noun = "umbrella",
		scale = 0.9,
		puff = Color3.fromHex("F08FB0"),
		bits = "Scraps",
		sway = 1.2,
		groups = {
			Canopy = {
				hinge = Vector3.new(0, 1.2, 1.3),
				axis = Vector3.new(-1, 0, 0),
				turn = -24,
				slide = Vector3.new(0, 0.1, 0),
			},
			TellHead = { hide = Vector3.new(0, 0.8, 0.35) },
			TellFace = { hide = Vector3.new(0, 0.8, 0.35) },
			TellFeet = { hide = Vector3.new(0, 1.3, 0.8) },
		},
	},
	-- The lily pad lifts at the front, and a head comes up clear of the water.
	Lily = {
		layer = 3,
		noun = "lily pad",
		float = { water = 0.72, pad = 0.5 },
		scale = 0.95,
		puff = Color3.fromHex("A5DDB4"),
		bits = "Leaves",
		sway = 0.4,
		groups = {
			Pad = {
				hinge = Vector3.new(0, 0.55, 1.4),
				axis = Vector3.new(-1, 0, 0),
				turn = -32,
				slide = Vector3.new(0, 0.1, 0),
			},
			TellHead = { slide = Vector3.new(0, 0.5, -0.25), hide = Vector3.new(0, -0.95, 0.3) },
			TellFace = { slide = Vector3.new(0, 0.5, -0.25), hide = Vector3.new(0, -0.95, 0.3) },
		},
	},
	-- The skin lifts off the drum, and two eyes look out of the dark.
	Drum = {
		layer = 4,
		noun = "drum",
		scale = 0.9,
		puff = Color3.fromHex("9C89BC"),
		bits = "Sparks",
		sway = 0,
		rock = 1.5,
		groups = {
			Lid = {
				hinge = Vector3.new(0, 1.6, 1.2),
				axis = Vector3.new(-1, 0, 0),
				turn = -14,
				slide = Vector3.new(0, 0.42, 0),
			},
			TellHead = { hide = Vector3.new(0, -0.45, 0) },
			TellFace = { hide = Vector3.new(0, -0.45, 0) },
		},
	},
	-- The lid tips back; somebody grey pops up out of the jar.
	StormJar = {
		layer = 4,
		noun = "storm jar",
		scale = 0.9,
		puff = Color3.fromHex("CDE9EA"),
		bits = "Sparks",
		sway = 0,
		groups = {
			Lid = { hinge = Vector3.new(0, 2, 0.8), axis = Vector3.new(-1, 0, 0), turn = -26 },
			TellHead = { hide = Vector3.new(0, -0.8, 0) },
			TellFace = { hide = Vector3.new(0, -0.8, 0) },
		},
	},
	-- The lid rattles up as if it were boiling.
	Kettle = {
		layer = 4,
		noun = "kettle",
		scale = 0.9,
		puff = Color3.fromHex("F0B78C"),
		bits = "Sparks",
		sway = 0,
		rock = 2,
		groups = {
			Lid = {
				hinge = Vector3.new(0, 1.6, 0.7),
				axis = Vector3.new(-1, 0, 0),
				turn = -24,
				slide = Vector3.new(0, 0.18, 0),
			},
			TellHead = { hide = Vector3.new(0, -0.55, 0) },
			TellFace = { hide = Vector3.new(0, -0.55, 0) },
		},
	},
} :: { [string]: Kind }

-- The group a part belongs to, from its name: "Bloom_PetalL_Outline" -> "PetalL".
function HidingSpots.groupOf(partName: string): string
	return string.split(partName, "_")[2] or "Still"
end

-- True for the critter's own bits.
function HidingSpots.isTell(partName: string): boolean
	return string.sub(HidingSpots.groupOf(partName), 1, 4) == "Tell"
end

-- What to call it: "cloud", "flower"...
function HidingSpots.noun(kind: string): string
	local info = HidingSpots.KINDS[kind]
	return if info then info.noun else "cloud"
end

-- The prompt's label: "Cloud", "Hay bale"...
function HidingSpots.label(kind: string): string
	local noun = HidingSpots.noun(kind)
	return string.upper(string.sub(noun, 1, 1)) .. string.sub(noun, 2)
end

-- How far a group has moved from rest, in the model's space at scale 1. `peek` is 0 (hiding) to 1
-- (peeking); `wind` is -1 to 1; `spun` is how far a spinning group has turned, degrees.
function HidingSpots.offset(pose: Pose, peek: number, wind: number, spun: number): CFrame
	local move = (pose.slide or Vector3.zero) * peek + (pose.hide or Vector3.zero) * (1 - peek)
	local degrees = (pose.turn or 0) * peek + (pose.wind or 0) * wind + (if pose.spin then spun else 0)
	if degrees == 0 or not pose.axis then
		return CFrame.new(move)
	end
	local hinge = pose.hinge or Vector3.zero
	return CFrame.new(move + hinge) * CFrame.fromAxisAngle(pose.axis, math.rad(degrees)) * CFrame.new(-hinge)
end

return HidingSpots
