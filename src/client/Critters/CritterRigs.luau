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
	                   tilt = degrees the toe tips up as it swings (slide; default 25).
	            "tail" sways about the hinge. yaw / roll / pitch = idle sway in degrees about
	                   each axis, hz = sway rate, trail = degrees it swings back while moving
	                   (negative for a tail that hangs down: +pitch would swing it forward).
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
				trail = -22, -- it hangs down, so back is negative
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

	-- The five extra critters of each floor. Hinges are measured on the models in
	-- art/critters/models-extra (built by build_critters_extra.py).

	-- all the feet on one side are one part, so the sides shuffle in turn and stay flat (tilt = 0)
	Cloudapillar = {
		gait = "quad",
		stepHz = 2.2,
		speed = 1.1,
		bounce = 0.04,
		hip = 0.4,
		limbs = {
			Cloudapillar_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.3, 0.19, 0.13),
				phase = 0,
				amp = 0.1,
				lift = 0.06,
				tilt = 0,
			},
			Cloudapillar_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.3, 0.19, 0.13),
				phase = 0.5,
				amp = 0.1,
				lift = 0.06,
				tilt = 0,
			},
		},
	},

	Moomulus = {
		gait = "quad",
		stepHz = 1.8,
		speed = 1.8,
		bounce = 0.06,
		hip = 0.7,
		limbs = {
			Moomulus_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.45, -0.25, 0.9),
				phase = 0,
				amp = 20,
				lift = 0.1,
			},
			Moomulus_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.45, 0.94, 0.9),
				phase = 0,
				amp = 20,
				lift = 0.1,
			},
			Moomulus_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.45, -0.25, 0.9),
				phase = 0.5,
				amp = 20,
				lift = 0.1,
			},
			Moomulus_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.45, 0.94, 0.9),
				phase = 0.5,
				amp = 20,
				lift = 0.1,
			},
			Moomulus_Tail = {
				kind = "tail",
				hinge = B(0, 1.4, 1.42),
				yaw = 14,
				roll = 8,
				hz = 0.7,
				trail = 0,
				attach = "body",
			},
		},
	},

	Nimbee = {
		gait = "hover",
		speed = 3,
		minHover = 0.7,
		limbs = {
			Nimbee_WingL = { kind = "wing", hinge = B(0.5, 0.18, 1.84), amp = 22, hz = 4, attach = "body" },
			Nimbee_WingR = { kind = "wing", hinge = B(-0.5, 0.18, 1.84), amp = 22, hz = 4, attach = "body" },
		},
	},

	Alpuffa = {
		gait = "quad",
		stepHz = 2.2,
		speed = 2.2,
		bounce = 0.08,
		hip = 0.8,
		limbs = {
			Alpuffa_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.37, -0.25, 0.85),
				phase = 0,
				amp = 22,
				lift = 0.12,
			},
			Alpuffa_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.37, 0.7, 0.85),
				phase = 0,
				amp = 22,
				lift = 0.12,
			},
			Alpuffa_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.37, -0.25, 0.85),
				phase = 0.5,
				amp = 22,
				lift = 0.12,
			},
			Alpuffa_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.37, 0.7, 0.85),
				phase = 0.5,
				amp = 22,
				lift = 0.12,
			},
			Alpuffa_Tail = {
				kind = "tail",
				hinge = B(0, 1, 1.5),
				yaw = 14,
				roll = 6,
				hz = 1.2,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- slow swimmer: the flukes beat up and down, the fins paddle
	Billowhale = {
		gait = "hover",
		speed = 1.4,
		minHover = 0.7,
		limbs = {
			Billowhale_FinL = { kind = "wing", hinge = B(1.1, -0.65, 0.65), amp = 12, hz = 0.5, attach = "body" },
			Billowhale_FinR = { kind = "wing", hinge = B(-1.1, -0.65, 0.65), amp = 12, hz = 0.5, attach = "body" },
			Billowhale_Tail = {
				kind = "tail",
				hinge = B(0, 1.73, 1.7),
				pitch = 12,
				yaw = 3,
				hz = 0.5,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- short legs, quick steps; the tail stands up, so it wags with roll
	Dachsock = {
		gait = "quad",
		stepHz = 3,
		speed = 2.4,
		bounce = 0.05,
		hip = 0.6,
		limbs = {
			Dachsock_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.38, -0.41, 0.65),
				phase = 0,
				amp = 24,
				lift = 0.08,
			},
			Dachsock_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.34, 1.23, 0.65),
				phase = 0,
				amp = 24,
				lift = 0.08,
			},
			Dachsock_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.38, -0.41, 0.65),
				phase = 0.5,
				amp = 24,
				lift = 0.08,
			},
			Dachsock_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.34, 1.23, 0.65),
				phase = 0.5,
				amp = 24,
				lift = 0.08,
			},
			Dachsock_Tail = {
				kind = "tail",
				hinge = B(0, 1.9, 1.15),
				roll = 14,
				yaw = 6,
				hz = 1.6,
				trail = 8,
				attach = "body",
			},
		},
	},

	-- the kite tail stands up behind it and leans back while it scurries
	Skirrel = {
		gait = "biped",
		stepHz = 2.8,
		speed = 2.6,
		bounce = 0.1,
		hip = 0.3,
		limbs = {
			Skirrel_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.38, -0.5, 0.3),
				phase = 0,
				amp = 0.16,
				lift = 0.12,
			},
			Skirrel_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.38, -0.5, 0.3),
				phase = 0.5,
				amp = 0.16,
				lift = 0.12,
			},
			Skirrel_Tail = {
				kind = "tail",
				hinge = B(0, 0.43, 0.55),
				roll = 5,
				yaw = 5,
				pitch = 2,
				hz = 0.5,
				trail = 6,
				attach = "body",
			},
		},
	},

	-- body and wings are one part, so it glides; only the string tail moves
	Deltaray = {
		gait = "hover",
		speed = 2.8,
		minHover = 1.1,
		limbs = {
			Deltaray_Tail = {
				kind = "tail",
				hinge = B(0, 0.45, 0.97),
				yaw = 16,
				pitch = 4,
				hz = 0.6,
				trail = -4,
				attach = "body",
			},
		},
	},

	-- arms swing against the feet
	Frillow = {
		gait = "biped",
		stepHz = 2.6,
		speed = 2.4,
		bounce = 0.09,
		hip = 0.3,
		limbs = {
			Frillow_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.48, -0.6, 0.3),
				phase = 0,
				amp = 0.16,
				lift = 0.12,
			},
			Frillow_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.48, -0.6, 0.3),
				phase = 0.5,
				amp = 0.16,
				lift = 0.12,
			},
			Frillow_ArmL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.52, -0.65, 1.3),
				phase = 0.5,
				amp = 14,
				lift = 0,
				attach = "body",
			},
			Frillow_ArmR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.52, -0.65, 1.3),
				phase = 0,
				amp = 14,
				lift = 0,
				attach = "body",
			},
			Frillow_Tail = {
				kind = "tail",
				hinge = B(0, 0.05, 0.5),
				yaw = 12,
				hz = 0.6,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- too small to fly: it waddles and flutters its kite wings
	Drakite = {
		gait = "biped",
		stepHz = 2,
		speed = 1.8,
		bounce = 0.08,
		hip = 0.3,
		limbs = {
			Drakite_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.58, -0.85, 0.3),
				phase = 0,
				amp = 0.15,
				lift = 0.12,
			},
			Drakite_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.58, -0.85, 0.3),
				phase = 0.5,
				amp = 0.15,
				lift = 0.12,
			},
			Drakite_WingL = { kind = "wing", hinge = B(0.55, 0, 1.65), amp = 14, hz = 2, attach = "body" },
			Drakite_WingR = { kind = "wing", hinge = B(-0.55, 0, 1.65), amp = 14, hz = 2, attach = "body" },
			Drakite_Tail = {
				kind = "tail",
				hinge = B(0, 0.15, 0.5),
				yaw = 10,
				hz = 0.5,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- Floor 3's Drizzle family. Hinges are measured on the models in art/critters/rainbow-rafters
	-- (built by build_critters_drizzle.py).

	-- high, slow hops
	-- hops: its feet and thighs leave the ground with the body
	Puddlehop = {
		gait = "biped",
		stepHz = 1.8,
		speed = 2.2,
		bounce = 0.28,
		hip = 0.4,
		limbs = {
			Puddlehop_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.89, -0.1, 0.3),
				phase = 0,
				amp = 0.18,
				lift = 0.06,
				tilt = 8,
				attach = "body",
			},
			Puddlehop_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.89, -0.1, 0.3),
				phase = 0,
				amp = 0.18,
				lift = 0.06,
				tilt = 8,
				attach = "body",
			},
			Puddlehop_ArmL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.6, -0.5, 1.1),
				phase = 0.5,
				amp = 14,
				lift = 0,
				attach = "body",
			},
			Puddlehop_ArmR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.6, -0.5, 1.1),
				phase = 0.5,
				amp = 14,
				lift = 0,
				attach = "body",
			},
		},
	},

	-- no feet: it slides along, stretching a little
	Dripsnail = {
		gait = "quad",
		stepHz = 0.9,
		speed = 0.8,
		bounce = 0.03,
		hip = 0.2,
	},

	-- paddles along on its big digging hands
	Prismole = {
		gait = "quad",
		stepHz = 2.4,
		speed = 1.8,
		bounce = 0.06,
		hip = 0.5,
		limbs = {
			Prismole_ArmL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.75, -0.5, 0.45),
				phase = 0,
				amp = 0.2,
				lift = 0.14,
			},
			Prismole_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.62, 0.75, 0.25),
				phase = 0,
				amp = 0.14,
				lift = 0.08,
			},
			Prismole_ArmR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.75, -0.5, 0.45),
				phase = 0.5,
				amp = 0.2,
				lift = 0.14,
			},
			Prismole_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.62, 0.75, 0.25),
				phase = 0.5,
				amp = 0.14,
				lift = 0.08,
			},
			Prismole_Tail = {
				kind = "tail",
				hinge = B(0, 1.18, 0.6),
				yaw = 16,
				roll = 4,
				hz = 1.1,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- stamps along in its boots
	Wellyduck = {
		gait = "biped",
		stepHz = 2.6,
		speed = 2,
		bounce = 0.1,
		hip = 0.5,
		limbs = {
			Wellyduck_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.36, -0.1, 0.6),
				phase = 0,
				amp = 0.18,
				lift = 0.18,
			},
			Wellyduck_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.36, -0.1, 0.6),
				phase = 0.5,
				amp = 0.18,
				lift = 0.18,
			},
			Wellyduck_WingL = { kind = "wing", hinge = B(0.68, 0, 1.35), amp = 12, hz = 1.5, attach = "body" },
			Wellyduck_WingR = { kind = "wing", hinge = B(-0.68, 0, 1.35), amp = 12, hz = 1.5, attach = "body" },
		},
	},

	-- the "wings" are its gills
	Drizzolotl = {
		gait = "quad",
		stepHz = 2.2,
		speed = 1.9,
		bounce = 0.06,
		hip = 0.6,
		limbs = {
			Drizzolotl_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.48, -0.75, 0.65),
				phase = 0,
				amp = 22,
				lift = 0.1,
			},
			Drizzolotl_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.48, 0.22, 0.65),
				phase = 0,
				amp = 22,
				lift = 0.1,
			},
			Drizzolotl_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.48, -0.75, 0.65),
				phase = 0.5,
				amp = 22,
				lift = 0.1,
			},
			Drizzolotl_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.48, 0.22, 0.65),
				phase = 0.5,
				amp = 22,
				lift = 0.1,
			},
			Drizzolotl_WingL = { kind = "wing", hinge = B(0.66, -0.95, 1.35), amp = 7, hz = 0.7, attach = "body" },
			Drizzolotl_WingR = { kind = "wing", hinge = B(-0.66, -0.95, 1.35), amp = 7, hz = 0.7, attach = "body" },
			Drizzolotl_Tail = {
				kind = "tail",
				hinge = B(0, 0.6, 0.8),
				yaw = 16,
				hz = 0.8,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- drifts under its umbrella; the frills and the handle hang and swing
	Brollyfish = {
		gait = "hover",
		speed = 1.8,
		minHover = 1.0,
		limbs = {
			Brollyfish_Tail = {
				kind = "tail",
				hinge = B(0, 0, 1.6),
				roll = 8,
				pitch = 6,
				hz = 0.5,
				trail = -14, -- it hangs down, so back is negative
				attach = "body",
			},
		},
	},

	-- trots with its arms swinging against its boots
	Raincoon = {
		gait = "biped",
		stepHz = 2.4,
		speed = 2.3,
		bounce = 0.09,
		hip = 0.5,
		limbs = {
			Raincoon_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.38, -0.5, 0.55),
				phase = 0,
				amp = 0.18,
				lift = 0.14,
			},
			Raincoon_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.38, -0.5, 0.55),
				phase = 0.5,
				amp = 0.18,
				lift = 0.14,
			},
			Raincoon_ArmL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.55, -0.45, 1.45),
				phase = 0.5,
				amp = 16,
				lift = 0,
				attach = "body",
			},
			Raincoon_ArmR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.55, -0.45, 1.45),
				phase = 0,
				amp = 16,
				lift = 0,
				attach = "body",
			},
			Raincoon_Tail = {
				kind = "tail",
				hinge = B(0, 0.2, 0.5),
				yaw = 12,
				roll = 4,
				hz = 0.6,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- flops along on its flippers
	Drizzlesaur = {
		gait = "quad",
		stepHz = 1.5,
		speed = 1.6,
		bounce = 0.08,
		hip = 0.4,
		limbs = {
			Drizzlesaur_LegFL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.7, -0.6, 0.45),
				phase = 0,
				amp = 0.18,
				lift = 0.1,
			},
			Drizzlesaur_LegBR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.7, 0.5, 0.45),
				phase = 0,
				amp = 0.18,
				lift = 0.1,
			},
			Drizzlesaur_LegFR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.7, -0.6, 0.45),
				phase = 0.5,
				amp = 0.18,
				lift = 0.1,
			},
			Drizzlesaur_LegBL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.7, 0.5, 0.45),
				phase = 0.5,
				amp = 0.18,
				lift = 0.1,
			},
			Drizzlesaur_Tail = {
				kind = "tail",
				hinge = B(0, 0.7, 0.5),
				yaw = 14,
				hz = 0.5,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- Thunder Shelf. Hinges measured on the models in art/critters/thunder-shelf.

	-- stomps: each step is a little boom
	Boomlet = {
		gait = "biped",
		stepHz = 2,
		speed = 1.6,
		bounce = 0.1,
		hip = 0.4,
		limbs = {
			Boomlet_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.42, -0.2, 0.3),
				phase = 0,
				amp = 0.16,
				lift = 0.18,
			},
			Boomlet_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.42, -0.2, 0.3),
				phase = 0.5,
				amp = 0.16,
				lift = 0.18,
			},
		},
	},

	-- scurries, its bolt of a tail flicking
	Zaprat = {
		gait = "biped",
		stepHz = 3.2,
		speed = 2.8,
		bounce = 0.07,
		hip = 0.5,
		limbs = {
			Zaprat_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.36, -0.55, 0.25),
				phase = 0,
				amp = 0.18,
				lift = 0.12,
			},
			Zaprat_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.36, -0.55, 0.25),
				phase = 0.5,
				amp = 0.18,
				lift = 0.12,
			},
			Zaprat_ArmL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.55, -0.7, 1.12),
				phase = 0.5,
				amp = 14,
				lift = 0,
				attach = "body",
			},
			Zaprat_ArmR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.55, -0.7, 1.12),
				phase = 0,
				amp = 14,
				lift = 0,
				attach = "body",
			},
			Zaprat_Tail = {
				kind = "tail",
				hinge = B(0, 0.45, 0.55),
				yaw = 16,
				roll = 5,
				hz = 1.5,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- a steady trot under a lot of fleece
	Sparkram = {
		gait = "quad",
		stepHz = 2,
		speed = 2,
		bounce = 0.06,
		hip = 0.7,
		limbs = {
			Sparkram_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.49, -0.4, 0.95),
				phase = 0,
				amp = 20,
				lift = 0.1,
			},
			Sparkram_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.49, 0.8, 0.95),
				phase = 0,
				amp = 20,
				lift = 0.1,
			},
			Sparkram_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.49, -0.4, 0.95),
				phase = 0.5,
				amp = 20,
				lift = 0.1,
			},
			Sparkram_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.49, 0.8, 0.95),
				phase = 0.5,
				amp = 20,
				lift = 0.1,
			},
			Sparkram_Tail = {
				kind = "tail",
				hinge = B(0, 1.4, 1.55),
				yaw = 12,
				roll = 6,
				hz = 1.3,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- flutters
	Wattbat = {
		gait = "hover",
		speed = 2.8,
		minHover = 1.0,
		limbs = {
			Wattbat_WingL = { kind = "wing", hinge = B(0.75, 0.28, 1.1), amp = 26, hz = 2.6, attach = "body" },
			Wattbat_WingR = { kind = "wing", hinge = B(-0.75, 0.28, 1.1), amp = 26, hz = 2.6, attach = "body" },
		},
	},

	-- waddles, hugging its spark
	Ohmster = {
		gait = "biped",
		stepHz = 2.8,
		speed = 1.9,
		bounce = 0.08,
		hip = 0.5,
		limbs = {
			Ohmster_FootL = {
				kind = "leg",
				mode = "slide",
				hinge = B(0.48, -0.3, 0.25),
				phase = 0,
				amp = 0.14,
				lift = 0.12,
			},
			Ohmster_FootR = {
				kind = "leg",
				mode = "slide",
				hinge = B(-0.48, -0.3, 0.25),
				phase = 0.5,
				amp = 0.14,
				lift = 0.12,
			},
			Ohmster_Tail = {
				kind = "tail",
				hinge = B(0, 0.95, 0.63),
				yaw = 14,
				hz = 1.8,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- a quick, high-stepping trot
	Zebolt = {
		gait = "quad",
		stepHz = 2.6,
		speed = 3,
		bounce = 0.1,
		hip = 0.8,
		limbs = {
			Zebolt_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.36, -0.37, 1.0),
				phase = 0,
				amp = 26,
				lift = 0.14,
			},
			Zebolt_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.36, 0.79, 1.0),
				phase = 0,
				amp = 26,
				lift = 0.14,
			},
			Zebolt_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.36, -0.37, 1.0),
				phase = 0.5,
				amp = 26,
				lift = 0.14,
			},
			Zebolt_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.36, 0.79, 1.0),
				phase = 0.5,
				amp = 26,
				lift = 0.14,
			},
			Zebolt_Tail = {
				kind = "tail",
				hinge = B(0, 1.0, 1.45),
				yaw = 16,
				roll = 6,
				hz = 1.2,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- heavy on its feet
	Boomceros = {
		gait = "quad",
		stepHz = 1.5,
		speed = 1.6,
		bounce = 0.07,
		hip = 0.8,
		limbs = {
			Boomceros_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.6, -0.24, 1.0),
				phase = 0,
				amp = 17,
				lift = 0.09,
			},
			Boomceros_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.6, 1.11, 1.0),
				phase = 0,
				amp = 17,
				lift = 0.09,
			},
			Boomceros_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.6, -0.24, 1.0),
				phase = 0.5,
				amp = 17,
				lift = 0.09,
			},
			Boomceros_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.6, 1.11, 1.0),
				phase = 0.5,
				amp = 17,
				lift = 0.09,
			},
			Boomceros_Tail = {
				kind = "tail",
				hinge = B(0, 1.55, 1.4),
				yaw = 14,
				roll = 8,
				hz = 0.8,
				trail = 0,
				attach = "body",
			},
		},
	},

	-- long slow strides
	Dynamoose = {
		gait = "quad",
		stepHz = 1.5,
		speed = 2,
		bounce = 0.08,
		hip = 1,
		limbs = {
			Dynamoose_LegFL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.43, -0.07, 1.2),
				phase = 0,
				amp = 20,
				lift = 0.12,
			},
			Dynamoose_LegBR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.43, 1.17, 1.2),
				phase = 0,
				amp = 20,
				lift = 0.12,
			},
			Dynamoose_LegFR = {
				kind = "leg",
				mode = "swing",
				hinge = B(-0.43, -0.07, 1.2),
				phase = 0.5,
				amp = 20,
				lift = 0.12,
			},
			Dynamoose_LegBL = {
				kind = "leg",
				mode = "swing",
				hinge = B(0.43, 1.17, 1.2),
				phase = 0.5,
				amp = 20,
				lift = 0.12,
			},
			Dynamoose_Tail = {
				kind = "tail",
				hinge = B(0, 1.45, 1.68),
				yaw = 14,
				hz = 1.4,
				trail = 0,
				attach = "body",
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
