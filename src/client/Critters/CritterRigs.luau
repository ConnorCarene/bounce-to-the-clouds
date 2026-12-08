--[[
	CritterRigs: how each species moves. CritterMotion reads these to animate critter models.

	Each entry is keyed by species: the model's "Species" attribute, or its name up to the first
	"_" (so "Fluffkin" and "Fluffkin_12" both match). A species with no entry moves like Puff.

	Fields (all optional):
	  gait      "biped"   two feet that shuffle (Puff). Parts named *Foot* are the feet.
	            "quad"    four legs stepping in diagonal pairs (Fluffkin, Diamondback).
	            "hover"   floats and glides; no feet (Drifflet, Flitwing).
	            "slither" bounces along on its tail coil with a side-to-side spine wave
	                      (Ribboneel; needs Bones named Spine01..SpineNN).
	  stepHz    stride cycles per second at scale 1
	  speed     wander speed in studs/s at scale 1 (the WanderSpeed attribute wins)
	  bounce    body bounce per step, studs at scale 1
	  hip       the body tilts around this height above the pivot, studs at scale 1
	  minHover  hover gaits: lowest float height of the pivot above the ground
	  bodyPart  part that carries the Pet prompt and the z's (default: first part named *Body*)
	  limbs     parts that move on their own. Keyed by part name; any part named
	            "<name>_Something" (outline, pads, bows) moves with it.
	    kind    "leg"  steps with the gait. phase = when in the stride it steps (0..1).
	                   mode "swing" turns about the hinge (long legs, arms); "slide" lifts and
	                   shuffles forward like Puff's feet (stubby feet).
	                   amp = swing angle in degrees (swing) or stride in studs (slide).
	                   lift = studs the foot lifts at scale 1.
	            "tail" sways about the hinge. yaw / roll / pitch = idle sway in degrees about
	                   each axis, hz = sway rate, trail = degrees it swings back while moving.
	            "wing" flaps about the hinge. amp = flap angle in degrees, hz = idle flap rate
	                   (doubles while moving).
	    hinge   pivot point, in model space at scale 1 (see B below)
	    attach  "body" (follows the body's bob and tilt) or "ground" (default for legs)
	    wave    this paw waves when the critter is happy-petted
	  spine     slither: { amp / slitherAmp = degrees per bone upright / lying, wave = radians
	            between bones }. Bends about the model's Z axis (across the S-curve).
	  lie       slither: lies down to move (see Ribboneel)
	  crawl     quad: { lean = degrees, pivot } leans forward about pivot while moving; legs with
	            reach (studs, hinge to foot bottom) stretch to keep touching the ground

	Hinge points come from the Hinge_* empties in each critter's Blender scene
	(art/critters-src/build_<name>.py). B converts Blender coordinates (the critter faces -Y,
	Z up, 1 unit = 1 stud) to Roblox model space (faces -Z, Y up).
]]

local function B(x: number, y: number, z: number): Vector3
	return Vector3.new(-x, z, y)
end

local CritterRigs = {}

CritterRigs.SPECIES = {
	Puff = {
		gait = "biped",
	},

	Fluffkin = {
		gait = "quad",
		stepHz = 2.4,
		speed = 2,
		bounce = 0.08,
		hip = 0.6,
		-- while moving it leans forward onto its front paws (rear up) and crawls like a cat
		crawl = { lean = 40, pivot = B(0, -0.45, 0) },
		limbs = {
			-- front paws swing from the shoulders and stretch to keep reaching the ground
			-- (reach = shoulder to paw bottom); hind feet shuffle
			Fluffkin_PawL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.28, -0.34, 0.98),
				phase = 0,
				amp = 22,
				lift = 0.14,
				reach = 1.08,
				attach = "body",
			},
			Fluffkin_PawR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.28, -0.34, 0.98),
				phase = 0.5,
				amp = 22,
				lift = 0.14,
				reach = 1.08,
				attach = "body",
				wave = true,
			},
			Fluffkin_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.5, -0.35, 0.32),
				phase = 0.5,
				amp = 0.16,
				lift = 0.12,
			},
			Fluffkin_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.5, -0.35, 0.32),
				phase = 0,
				amp = 0.16,
				lift = 0.12,
			},
			Fluffkin_Tail = {
				kind = "tail",
				hinge = B(0.45, 0.55, 0.42),
				yaw = 10,
				roll = 4,
				hz = 0.7,
				trail = 8,
				attach = "body",
			},
		},
	},

	Diamondback = {
		gait = "quad",
		stepHz = 1.5, -- a slow, stubborn plod
		speed = 1.6,
		bounce = 0.05,
		hip = 0.5,
		limbs = {
			Diamondback_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.62, -0.58, 0.55),
				phase = 0,
				amp = 22,
				lift = 0.12,
			},
			Diamondback_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.62, 0.8, 0.55),
				phase = 0,
				amp = 22,
				lift = 0.12,
			},
			Diamondback_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.62, -0.58, 0.55),
				phase = 0.5,
				amp = 22,
				lift = 0.12,
			},
			Diamondback_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.62, 0.8, 0.55),
				phase = 0.5,
				amp = 22,
				lift = 0.12,
			},
			Diamondback_Tail = {
				kind = "tail",
				hinge = B(0.3, 1.05, 0.5),
				yaw = 14,
				hz = 0.5,
				trail = 10,
				attach = "body",
			},
		},
	},

	Drifflet = {
		gait = "hover",
		speed = 2.2,
		minHover = 0.8,
		limbs = {
			Drifflet_Tail = {
				kind = "tail",
				hinge = B(0.65, 0.35, 0.7),
				yaw = 12,
				roll = 6,
				hz = 0.45,
				trail = 12,
				attach = "body",
			},
		},
	},

	Flitwing = {
		gait = "hover",
		speed = 3,
		minHover = 0.6,
		bodyPart = "Flitwing_Coral",
		limbs = {
			Flitwing_WingL = { kind = "wing", hinge = B(0.56, 0, 1.82), amp = 28, hz = 3, attach = "body" },
			Flitwing_WingR = { kind = "wing", hinge = B(-0.56, 0, 1.82), amp = 28, hz = 3, attach = "body" },
			-- the kite string hangs from the body and trails behind like a pendulum
			Flitwing_Tail = {
				kind = "tail",
				hinge = B(0, 0, 1.02),
				roll = 16,
				pitch = 5,
				hz = 1.1,
				trail = 22,
				attach = "body",
			},
		},
	},

	Ribboneel = {
		gait = "slither",
		stepHz = 1.6,
		speed = 1.5,
		bounce = 0.35,
		hip = 0.4,
		bodyPart = "Ribboneel_Head",
		-- side-to-side bend of each spine bone, about the axis across the S-curve (model Z)
		spine = { amp = 8, slitherAmp = 16, wave = 0.8 },
		-- while moving it lies down along the ground (the S-curve becomes a slithering snake)
		-- and its head stays up; it stands back up on its tail coil when it stops.
		-- neck = where the head meets the body (Spine01), in model space.
		lie = {
			angle = 78,
			lift = 0.38,
			neck = Vector3.new(-0.04, 1.98, 0.12),
			bodyParts = {
				RootPart = true,
				Ribboneel_Body = true,
				Ribboneel_Bands = true,
				Ribboneel_NeckBelly = true,
				Ribboneel_BodyOutline = true,
			},
		},
	},
}

local DEFAULT = CritterRigs.SPECIES.Puff

function CritterRigs.speciesOf(model: Model): string
	return model:GetAttribute("Species") or string.match(model.Name, "^[^_]+") or model.Name
end

function CritterRigs.get(model: Model)
	return CritterRigs.SPECIES[CritterRigs.speciesOf(model)] or DEFAULT
end

-- The limb a part belongs to: its own entry, or the entry it is named after
-- ("Fluffkin_PawL_Outline" moves with "Fluffkin_PawL").
function CritterRigs.limbFor(rig, partName: string): (string?, any)
	local limbs = rig.limbs
	if not limbs then
		return nil, nil
	end
	if limbs[partName] then
		return partName, limbs[partName]
	end
	for name, limb in limbs do
		if string.sub(partName, 1, #name + 1) == name .. "_" then
			return name, limb
		end
	end
	return nil, nil
end

return CritterRigs
