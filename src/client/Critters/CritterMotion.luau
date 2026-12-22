--[[
	CritterMotion: makes critter models wander, bobble, nap and react to being petted.
	Runs on each player's device and is visual only: the server never sees the motion.

	Any Model tagged "Critter" (CollectionService) is animated. The model's pivot must sit on
	the ground under its centre (floaters: anywhere under the body), and the model must face
	world -Z when it is tagged. Set the model's ModelStreamingMode to Atomic so it streams in
	whole; parts that stream in late are still picked up.

	How each species moves is set in CritterRigs (gait, legs, tails, wings, hinge points):
	  - biped (Puff): parts named *Foot* stay planted while idle and take quick alternating
	    steps while walking. The body bounces once per step and waddles.
	  - quad (Fluffkin, Diamondback): four legs step in diagonal pairs, each turning about its
	    own hinge (or shuffling, for stubby feet). The body bobs on top of them.
	  - hover (Drifflet, Flitwing): floats above the ground with a slow bob, leans into its
	    glide and banks into turns. Wings flap; tails sway and trail behind.
	  - slither (Ribboneel): lies down and slithers like a snake while it moves (a wave runs
	    down its spine bones, head held up), and stands back up on its tail coil when it stops.
	  Fluffkin also leans forward onto its front paws and crawls like a cat while it moves.
	Every other part is the body: while idle it bobbles (sways, rises and settles).

	Each critter loops: idle for a few seconds, then either moves to a random spot near where
	it started, or (sometimes) dozes off for a while: sleepy face, slow breathing, z's floating
	up. While awake it blinks now and then.

	A "Pet" prompt sits on the body part. Petting turns the critter to face you and plays one of
	three reactions: a happy wiggle (Blink face; a critter with a "wave" paw waves it), a startled
	hop (Surprised) or an excited double hop with a spin (Excited). Petting a sleeping critter
	wakes it up. Face swapping is in CritterFace; the z's are in SleepZzz.

	Optional attributes on the model:
	  Species      (string)          which CritterRigs entry to use. Default: name up to "_".
	  WanderRadius (number, studs)   how far from home it may roam. Default 3 + 3 * scale.
	  WanderSpeed  (number, studs/s) moving speed at scale 1. Default from CritterRigs, else 3.
	  Wander       (bool)            set false for idle bobble only (no walking).
	  SleepChance  (number, 0-1)     chance each idle spell ends in a nap. Default 0.25.
	  Pettable     (bool)            set false to hide the Pet prompt.
	  HoldPose     (string)          testing: "walk" or "sleep" holds that pose on the spot.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CritterFace = require(script.Parent.CritterFace)
local CritterRigs = require(script.Parent.CritterRigs)
local SleepZzz = require(script.Parent.SleepZzz)

local CritterMotion = {}

local TAG = "Critter"

-- Idle bobble (body only; feet stay put)
local IDLE_SWAY_DEG = 6 -- side-to-side tilt
local IDLE_NOD_DEG = 2 -- slight forward/back tilt, at half the sway rate
local IDLE_SWAY_HZ = 0.8
local IDLE_LIFT = 0.07 -- studs at scale 1: body rises and settles twice per sway
local IDLE_TIME = NumberRange.new(1.5, 4.5)

-- Walk: quick alternating steps (biped values; CritterRigs can override per species)
local STEP_HZ = 2.6 -- full stride cycles per second at scale 1 (one step per foot each cycle)
local STRIDE = 0.2 -- studs at scale 1: how far each foot swings forward and back
local FOOT_LIFT = 0.12 -- studs at scale 1
local FOOT_TILT_DEG = 25 -- toe lifts while the foot swings forward
local BODY_BOUNCE = 0.09 -- studs at scale 1, once per step
local WADDLE_DEG = 5
local LEAN_DEG = 5 -- leans forward while walking
local HIP_HEIGHT = 0.3 -- studs at scale 1: the body tilts around this point above the ground

-- Hover: floaters bob slowly, lean into the glide and bank into turns
local HOVER_BOB = 0.18 -- studs at scale 1
local HOVER_BOB_HZ = 0.35
local HOVER_LEAN_DEG = 12
local HOVER_BANK = 0.35 -- radians of roll per radian/s of turning
local HOVER_BANK_MAX_DEG = 22
local FLAP_HZ = 3 -- wing beats per second at scale 1 (twice as fast while moving)

-- Naps
local SLEEP_CHANCE = 0.25 -- chance that an idle spell ends in a nap instead of a walk
local SLEEP_TIME = NumberRange.new(6, 12)
local SLEEP_BREATH_HZ = 0.3 -- slow breathing
local SLEEP_BREATH_LIFT = 0.06 -- studs at scale 1
local SLEEP_SWAY_DEG = 2
local SLEEP_DROOP_DEG = 7 -- nods forward while asleep
local SLEEP_SINK = 0.4 -- floaters drift this fraction of their hover height down while asleep

-- Blinking while awake
local BLINK_EVERY = NumberRange.new(2, 5)
local BLINK_TIME = 0.13

-- Petting
local PET_DISTANCE = 10 -- studs at scale 1 (bigger critters can be petted from further away)
local REACT_TIME = { Blink = 1.3, Surprised = 1.1, Excited = 1.4 }
local REACTIONS = { "Blink", "Surprised", "Excited" }
local HOP_HEIGHT = 0.6 -- studs at scale 1

local TURN_RATE = 6 -- how fast it turns to face its heading (higher = snappier)
local BLEND_RATE = 6 -- how fast it eases between idle and walk
local HEIGHT_RATE = 4 -- how fast it eases up and down to the ground (or hover) height
local POSE_RATE = 3 -- how fast it lies down / stands up (Ribboneel) or crouches (Fluffkin)

local rng = Random.new()
local critters: { [Model]: any } = {}

local function groundY(position: Vector3, ignore: Model): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore }
	local hit = workspace:Raycast(position + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position.Y
end

local function turnToward(c, wantYaw: number, rate: number, dt: number): number
	local diff = (wantYaw - c.yaw + math.pi) % (2 * math.pi) - math.pi
	local turn = diff * math.min(1, rate * dt)
	c.yaw += turn
	c.turnSpeed = if dt > 0 then turn / dt else 0
	return diff
end

local function goIdle(c, idleTime: NumberRange)
	c.state = "idle"
	c.timer = rng:NextNumber(idleTime.Min, idleTime.Max)
end

local function pet(c)
	if c.state == "react" then
		return
	end
	-- a sleeping critter is always startled awake
	local kind = if c.state == "sleep" then "Surprised" else REACTIONS[rng:NextInteger(1, #REACTIONS)]
	c.state = "react"
	c.reaction = kind
	c.reactAge = 0
	c.timer = REACT_TIME[kind]
	if c.prompt then
		c.prompt.Enabled = false
	end
	-- face whoever petted it
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local to = (root.Position - c.position) * Vector3.new(1, 0, 1)
		if to.Magnitude > 0.01 then
			c.faceYaw = math.atan2(-to.X, -to.Z)
		end
	end
end

-- The Pet prompt and the z's hang off the body part, so they move with it.
local function attachExtras(model: Model, c, part: BasePart)
	if c.bodyPart then
		return
	end
	local wanted = c.rig.bodyPart
	if wanted then
		if part.Name ~= wanted then
			return
		end
	elseif not string.find(part.Name, "Body") or c.index[part].limb then
		return
	end
	c.bodyPart = part
	c.zzz = SleepZzz.new(part, c.scale)

	if model:GetAttribute("Pettable") ~= false then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PetPrompt"
		prompt.ActionText = "Pet"
		prompt.ObjectText = CritterRigs.speciesOf(model)
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = PET_DISTANCE * math.max(1, c.scale)
		prompt.RequiresLineOfSight = false
		-- sit the prompt just above the head so it doesn't cover the face
		local anchor = Instance.new("Attachment")
		anchor.Name = "PetPromptAttachment"
		anchor.Position = Vector3.new(0, part.Size.Y * 0.5 + 0.4 * c.scale, 0)
		anchor.Parent = part
		prompt.Parent = anchor
		c.prompt = prompt
		table.insert(
			c.connections,
			prompt.Triggered:Connect(function()
				pet(c)
			end)
		)
	end
end

-- The part's CFrame relative to an upright, unrotated root at the critter's rest pivot.
-- Parts can stream in after the model does; they arrive at their rest pose, so this works
-- for them too.
local function track(model: Model, c, part: Instance)
	if not part:IsA("BasePart") or c.index[part] then
		return
	end
	local localCf = c.restRotation * c.restPivot:ToObjectSpace(part.CFrame)
	local _, limb = CritterRigs.limbFor(c.rig, part.Name)
	local entry = {
		part = part,
		localCf = localCf,
		limb = limb,
		-- bipeds (no limbs table): parts named *Foot* step
		foot = c.rig.limbs == nil and string.find(part.Name, "Foot") ~= nil,
		side = if localCf.Position.X >= 0 then 1 else -1,
		-- lying-down rigs: spine-skinned parts lie flat, everything else is the head
		lieHead = c.rig.lie ~= nil and not c.rig.lie.bodyParts[part.Name],
	}
	c.index[part] = entry
	table.insert(c.entries, entry)
	c.dirty = true
	c.face = nil -- re-apply the face in case this part is one of its pieces
	attachExtras(model, c, part)
end

local function untrack(c, part: Instance)
	local entry = c.index[part]
	if entry then
		c.index[part] = nil
		table.remove(c.entries, table.find(c.entries, entry))
		c.dirty = true
	end
end

-- Spine bones for slither gaits, in chain order. Spine01 (the neck) stays still.
-- Each bone bends about the model's Z axis (across the S-curve), worked out in its own space.
local function findSpine(model: Model): ({ Bone }, { Vector3 })
	local found = {}
	for _, d in model:GetDescendants() do
		local n = d:IsA("Bone") and tonumber(string.match(d.Name, "^Spine(%d+)$"))
		if n and n > 1 then
			table.insert(found, { bone = d, n = n })
		end
	end
	table.sort(found, function(a, b)
		return a.n < b.n
	end)
	local list, axes = {}, {}
	local across = model:GetPivot().ZVector
	for i, b in found do
		list[i] = b.bone
		axes[i] = b.bone.WorldCFrame:VectorToObjectSpace(across).Unit
	end
	return list, axes
end

local function add(model: Instance)
	if not model:IsA("Model") or critters[model] then
		return
	end
	local pivot = model:GetPivot()
	local scale = model:GetScale()
	local rig = CritterRigs.get(model)
	local hover = rig.gait == "hover"

	local c = {
		rig = rig,
		hover = hover,
		restPivot = pivot,
		restRotation = pivot.Rotation, -- e.g. the import fix; yaw and motion go on top
		home = pivot.Position,
		position = pivot.Position,
		wantY = pivot.Position.Y,
		hoverHeight = 0,
		yaw = 0,
		turnSpeed = 0,
		bank = 0,
		scale = scale,
		radius = model:GetAttribute("WanderRadius") or (3 + 3 * scale),
		speed = (model:GetAttribute("WanderSpeed") or rig.speed or 3) * math.sqrt(scale),
		stepHz = rig.stepHz or STEP_HZ,
		wander = model:GetAttribute("Wander") ~= false,
		sleepChance = model:GetAttribute("SleepChance") or SLEEP_CHANCE,
		state = "idle",
		timer = rng:NextNumber(IDLE_TIME.Min, IDLE_TIME.Max),
		target = pivot.Position,
		walkBlend = 0,
		sleepBlend = 0,
		phase = rng:NextNumber(0, math.pi * 2), -- so critters don't bobble in sync
		stepPhase = 0,
		flapPhase = rng:NextNumber(0, math.pi * 2),
		tailPhase = 0,
		tailTurn = 0,
		sleepPhase = 0,
		blinkTimer = rng:NextNumber(BLINK_EVERY.Min, BLINK_EVERY.Max),
		reaction = nil,
		reactAge = 0,
		faceYaw = nil,
		face = nil,
		entries = {},
		index = {},
		parts = {},
		cframes = {},
		dirty = true,
		connections = {},
		spine = {},
		spineAxes = {},
		lieBlend = 0,
		crawlBlend = 0,
		bodyPitch = 0,
		bodyAnim = CFrame.identity,
	}
	if rig.spine then
		c.spine, c.spineAxes = findSpine(model)
	end
	if hover then
		-- float at least minHover above whatever is below
		local floor = groundY(pivot.Position, model) or (pivot.Position.Y - 1)
		c.hoverHeight = math.max(pivot.Position.Y - floor, (rig.minHover or 0.8) * scale)
		c.wantY = floor + c.hoverHeight
	end
	critters[model] = c
	for _, part in model:GetDescendants() do
		track(model, c, part)
	end
	table.insert(
		c.connections,
		model.DescendantAdded:Connect(function(part)
			track(model, c, part)
		end)
	)
	table.insert(
		c.connections,
		model.DescendantRemoving:Connect(function(part)
			untrack(c, part)
		end)
	)
end

local function remove(model: Instance)
	local c = critters[model :: Model]
	if c then
		for _, connection in c.connections do
			connection:Disconnect()
		end
		if c.zzz then
			c.zzz:destroy()
		end
		if c.prompt then
			c.prompt:Destroy()
		end
		for _, bone in c.spine do
			bone.Transform = CFrame.identity
		end
		critters[model :: Model] = nil
	end
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function pickTarget(c)
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(0.35, 1) * c.radius
	return c.home + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
end

local function updateState(model: Model, c, dt: number)
	c.timer -= dt
	c.turnSpeed = 0
	-- Studio/testing: HoldPose = "walk" or "sleep" freezes it in that pose on the spot
	local hold = model:GetAttribute("HoldPose")
	if hold == "walk" or hold == "sleep" then
		c.state = hold
		c.timer = 1
		return
	end
	if c.state == "idle" and c.timer <= 0 then
		if rng:NextNumber() < c.sleepChance then
			c.state = "sleep"
			c.timer = rng:NextNumber(SLEEP_TIME.Min, SLEEP_TIME.Max)
		elseif c.wander then
			local target = pickTarget(c)
			local y = groundY(target, model)
			c.target = Vector3.new(target.X, if y then y + c.hoverHeight else c.position.Y, target.Z)
			c.state = "walk"
		else
			goIdle(c, IDLE_TIME)
		end
	elseif c.state == "sleep" and c.timer <= 0 then
		goIdle(c, IDLE_TIME)
	elseif c.state == "react" then
		c.reactAge += dt
		if c.faceYaw then
			turnToward(c, c.faceYaw, TURN_RATE * 1.5, dt)
		end
		if c.timer <= 0 then
			c.faceYaw = nil
			if c.prompt then
				c.prompt.Enabled = true
			end
			goIdle(c, NumberRange.new(1.5, 3)) -- linger a moment before wandering off
		end
	elseif c.state == "walk" then
		local toTarget = (c.target - c.position) * Vector3.new(1, 0, 1)
		local dist = toTarget.Magnitude
		if dist < 0.1 then
			goIdle(c, IDLE_TIME)
		else
			local dir = toTarget / dist
			-- turn toward the heading, and only move once roughly facing it
			-- (floaters start gliding while still turning)
			local diff = turnToward(c, math.atan2(-dir.X, -dir.Z), TURN_RATE, dt)
			local facing = math.clamp(1 - math.abs(diff) / (if c.hover then math.pi else math.pi / 2), 0, 1)
			if c.rig.lie then
				facing *= smooth(c.lieBlend) -- lie down first, then slither off
			end
			local move = math.min(dist, c.speed * facing * dt)
			local newPos = c.position + dir * move
			c.position = Vector3.new(newPos.X, c.position.Y, newPos.Z)
			c.wantY = c.target.Y
		end
	end
	c.position += Vector3.new(0, (c.wantY - c.position.Y) * math.min(1, HEIGHT_RATE * dt), 0)
end

-- Extra motion for a pet reaction: hop (whole critter, feet too), spin, and body tilt.
local function reactionPose(c): (number, number, number, number)
	local t = c.reactAge
	local kind = c.reaction
	local hop, spin, roll, pitch = 0, 0, 0, 0
	if kind == "Blink" then
		-- happy wiggle, leaning into the pet, settling down
		local decay = math.clamp(1 - t / REACT_TIME.Blink, 0, 1)
		roll = math.sin(t * 16) * math.rad(10) * decay
		pitch = math.rad(6) * math.sin(math.min(t / 0.25, 1) * math.pi / 2) * decay
		hop = math.abs(math.sin(t * 8)) * 0.08 * decay
	elseif kind == "Surprised" then
		-- jolt straight up, leaning back, then a little shiver on landing
		if t < 0.45 then
			hop = math.sin(t / 0.45 * math.pi) * HOP_HEIGHT
			pitch = -math.rad(12) * math.sin(t / 0.45 * math.pi)
		else
			local after = t - 0.45
			roll = math.sin(after * 40) * math.rad(4) * math.max(0, 1 - after / 0.35)
		end
	elseif kind == "Excited" then
		-- two bouncy hops with a full spin across them
		if t < 0.9 then
			hop = math.abs(math.sin(t / 0.45 * math.pi)) * HOP_HEIGHT * 0.8
			spin = smooth(t / 0.9) * math.pi * 2
		end
		roll = math.sin(t * 12) * math.rad(5) * math.max(0, 1 - t / REACT_TIME.Excited)
	end
	return hop, spin, roll, pitch
end

local function updateFace(model: Model, c, dt: number)
	local face
	if c.state == "sleep" then
		face = "Sleepy"
	elseif c.state == "react" then
		face = c.reaction
	else
		c.blinkTimer -= dt
		if c.blinkTimer <= 0 then
			if c.blinkTimer < -BLINK_TIME then
				c.blinkTimer = rng:NextNumber(BLINK_EVERY.Min, BLINK_EVERY.Max)
			end
			face = "Blink"
		else
			face = "Happy"
		end
	end
	if face ~= c.face then
		c.face = face
		CritterFace.set(model, face)
	end
end

-- A turn about a hinge point (model space, already scaled).
local function about(hinge: Vector3, rotation: CFrame): CFrame
	return CFrame.new(hinge) * rotation * CFrame.new(-hinge)
end

-- Pose of one limb relative to the frame it hangs off (body or ground).
-- w = walk blend, s = scale.
local function limbPose(c, limb, w: number, s: number, now: number): CFrame
	local hinge = limb.hinge * s
	local side = if limb.hinge.X >= 0 then 1 else -1
	local kind = limb.kind
	if kind == "leg" then
		local ph = c.stepPhase + (limb.phase or 0) * 2 * math.pi
		local swing = math.sin(ph) -- +1 = fully forward
		local lifted = math.max(0, math.cos(ph)) -- lifted while swinging forward
		local up = lifted * (limb.lift or FOOT_LIFT) * s * w
		local pose
		if limb.mode == "slide" then
			-- stubby foot: shuffle forward and back, toe tipping up as it swings forward
			pose = CFrame.new(0, up, -swing * (limb.amp or STRIDE) * s * w)
				* about(hinge, CFrame.Angles(lifted * math.rad(limb.tilt or FOOT_TILT_DEG) * w, 0, 0))
		elseif limb.reach then
			-- leg hung off a leaning body: undo the body's tilt so it points down again, then
			-- angle it forward until the foot reaches the ground from where the shoulder now is
			local L = limb.reach * s
			local restAngle = math.acos(math.clamp(hinge.Y / L, -1, 1))
			local shoulderY = (c.bodyAnim * hinge).Y
			local reachAngle = math.acos(math.clamp((shoulderY - up) / L, -1, 1)) - restAngle
			pose = about(hinge, CFrame.Angles(-c.bodyPitch, 0, 0))
				* CFrame.new(0, up, 0)
				* about(hinge, CFrame.Angles(reachAngle + swing * math.rad(limb.amp or 20) * w, 0, 0))
		else
			-- long leg: swing about the hip/shoulder (+X rotation moves the foot forward)
			pose = CFrame.new(0, up, 0) * about(hinge, CFrame.Angles(swing * math.rad(limb.amp or 20) * w, 0, 0))
		end
		-- a happy pet makes the "wave" paw wave
		if limb.wave and c.state == "react" and c.reaction == "Blink" then
			local t = c.reactAge
			local raise = smooth(t / 0.25) * smooth((REACT_TIME.Blink - t) / 0.3)
			local waggle = math.sin(t * 14) * math.rad(18)
			pose = about(hinge, CFrame.Angles(math.rad(40) * raise, 0, side * (math.rad(115) + waggle) * raise)) * pose
		end
		return pose
	elseif kind == "wing" then
		local flap = math.sin(c.flapPhase * (limb.hz or FLAP_HZ) / FLAP_HZ)
			* math.rad(limb.amp or 25)
			* (1 - 0.6 * c.sleepBlend)
		return about(hinge, CFrame.Angles(0, 0, side * flap))
	elseif kind == "tail" then
		-- tailPhase is accumulated in step() (a phase of now * rate would race while the rate blends)
		local t = c.tailPhase * (limb.hz or 0.6) + c.phase
		local calm = (1 - 0.7 * c.sleepBlend) * (1 + w)
		local yaw = math.sin(t) * math.rad(limb.yaw or 0) * calm - c.tailTurn * 0.08
		local roll = math.sin(t * 0.8 + 1) * math.rad(limb.roll or 0) * calm
		-- trailing: +X rotation leans a standing tail back (+Z) and swings a hanging one forward (-Z)
		local pitch = math.sin(t * 1.3) * math.rad(limb.pitch or 0) * calm + math.rad(limb.trail or 0) * w
		return about(hinge, CFrame.Angles(pitch, math.clamp(yaw, -0.6, 0.6), roll))
	end
	return CFrame.identity
end

local function step(model: Model, c, dt: number, now: number)
	updateState(model, c, dt)
	updateFace(model, c, dt)
	if c.zzz then
		c.zzz.active = c.state == "sleep"
		c.zzz:update(dt)
	end

	local rig = c.rig
	local gait = rig.gait or "biped"
	local walkGoal = if c.state == "walk" then 1 else 0
	c.walkBlend += (walkGoal - c.walkBlend) * math.min(1, BLEND_RATE * dt)
	local sleepGoal = if c.state == "sleep" then 1 else 0
	-- dozing off is gentle; waking up is quick
	local sleepRate = if sleepGoal > c.sleepBlend then 1.5 else BLEND_RATE * 1.5
	c.sleepBlend += (sleepGoal - c.sleepBlend) * math.min(1, sleepRate * dt)
	local poseGoal = if c.state == "walk" then 1 else 0
	if rig.lie then
		c.lieBlend += (poseGoal - c.lieBlend) * math.min(1, POSE_RATE * dt)
	end
	if rig.crawl then
		c.crawlBlend += (poseGoal - c.crawlBlend) * math.min(1, POSE_RATE * dt)
	end
	local w = c.walkBlend
	local sl = c.sleepBlend
	local s = c.scale
	local awake = 1 - sl

	local hop, spin, reactRoll, reactPitch = 0, 0, 0, 0
	if c.state == "react" then
		hop, spin, reactRoll, reactPitch = reactionPose(c)
	end

	-- keep stepping only while walking, so feet settle back in place when it stops
	if w > 0.01 then
		c.stepPhase += dt * c.stepHz * 2 * math.pi / math.sqrt(s)
	end
	c.tailPhase += dt * 2 * math.pi * (1 + w) / math.sqrt(s)
	-- tails follow turns smoothly; raw per-frame turn speed is noisy
	c.tailTurn += (c.turnSpeed - c.tailTurn) * math.min(1, 5 * dt)
	c.flapPhase += dt * 2 * math.pi * FLAP_HZ * (1 + w) * (1 - 0.6 * sl) / math.sqrt(s)

	-- body: idle bobble, gait motion and sleep breathing, blended
	local idleT = now * IDLE_SWAY_HZ * 2 * math.pi / math.sqrt(s) + c.phase
	local idleRoll = math.sin(idleT) * math.rad(IDLE_SWAY_DEG)
	local idlePitch = math.sin(idleT * 0.5) * math.rad(IDLE_NOD_DEG)
	local idleLift = (1 - math.cos(idleT * 2)) * 0.5 * IDLE_LIFT * s

	c.sleepPhase += dt * SLEEP_BREATH_HZ * 2 * math.pi / math.sqrt(s)
	local breath = (1 - math.cos(c.sleepPhase)) * 0.5
	local sleepRoll = math.sin(c.sleepPhase * 0.5) * math.rad(SLEEP_SWAY_DEG)
	local sleepPitch = math.rad(SLEEP_DROOP_DEG) * (0.8 + 0.2 * breath)
	local sleepLift = breath * SLEEP_BREATH_LIFT * s

	local gaitRoll, gaitPitch, gaitLift, rootLift = 0, 0, 0, 0
	if gait == "hover" then
		-- slow float, lean into the glide, bank into turns; sink a little while asleep
		local bobT = now * HOVER_BOB_HZ * 2 * math.pi / math.sqrt(s) + c.phase
		rootLift = math.sin(bobT) * HOVER_BOB * s * (1 - 0.5 * sl) - SLEEP_SINK * c.hoverHeight * sl
		local bankGoal =
			math.clamp(-c.turnSpeed * HOVER_BANK, -math.rad(HOVER_BANK_MAX_DEG), math.rad(HOVER_BANK_MAX_DEG))
		c.bank += (bankGoal - c.bank) * math.min(1, 4 * dt)
		gaitPitch = -math.rad(HOVER_LEAN_DEG)
		idleRoll *= 0.5
		idleLift = 0
	elseif gait == "slither" then
		-- springy bounces on the tail coil while getting up or down, none once lying flat
		local upright = 1 - c.lieBlend
		gaitLift = math.abs(math.sin(c.stepPhase)) * (rig.bounce or 0.3) * s * upright * 0.4
		gaitRoll = math.sin(c.stepPhase) * math.rad(4) * upright
		gaitPitch = 0
	elseif gait == "quad" then
		-- two footfalls per stride: bob twice, rock gently
		gaitLift = math.abs(math.sin(c.stepPhase * 2)) * (rig.bounce or BODY_BOUNCE) * s
		gaitRoll = math.sin(c.stepPhase) * math.rad(3)
		gaitPitch = -math.rad(3) + math.sin(c.stepPhase * 2) * math.rad(2)
	else
		gaitLift = math.abs(math.sin(c.stepPhase)) * (rig.bounce or BODY_BOUNCE) * s
		gaitRoll = math.sin(c.stepPhase) * math.rad(WADDLE_DEG)
		gaitPitch = -math.rad(LEAN_DEG)
	end

	local root = CFrame.new(c.position + Vector3.new(0, hop * s + rootLift, 0)) * CFrame.Angles(0, c.yaw + spin, 0)
	local roll = (idleRoll * awake + sleepRoll * sl) * (1 - w) + gaitRoll * w + c.bank + reactRoll
	local pitch = (idlePitch * awake + sleepPitch * sl) * (1 - w) + gaitPitch * w + reactPitch
	local lift = (idleLift * awake + sleepLift * sl) * (1 - w) + gaitLift * w
	local hip = (rig.hip or HIP_HEIGHT) * s
	local bodyAnim = CFrame.new(0, lift + hip, 0) * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -hip, 0)
	local crawl = rig.crawl
	if crawl then
		-- lean forward onto the front paws (rear rises), like a cat on the prowl
		local lean = -math.rad(crawl.lean) * smooth(c.crawlBlend)
		bodyAnim = CFrame.new(0, lift, 0)
			* about(crawl.pivot * s, CFrame.Angles(lean, 0, 0))
			* CFrame.new(0, -lift, 0)
			* bodyAnim
		pitch += lean
	end
	c.bodyPitch = pitch
	c.bodyAnim = bodyAnim
	local bodyFrame = root * bodyAnim

	-- lying down: the spine-skinned body tips forward onto the ground; the head stays up,
	-- carried on the end of the neck, and looks from side to side as it slithers
	local lie = rig.lie
	local lieCf, headCf
	if lie then
		local k = smooth(c.lieBlend)
		local neck = lie.neck * s
		lieCf = CFrame.new(0, lie.lift * s * k, 0) * CFrame.Angles(-math.rad(lie.angle) * k, 0, 0)
		local neckNow = lieCf * neck
		local look = math.sin(now * 2.2 + c.phase) * math.rad(12) * k * w
		headCf = CFrame.new(neckNow - neck) * about(neck, CFrame.Angles(math.rad(8) * k, look, 0))
	end

	if c.dirty then
		c.parts = table.create(#c.entries)
		for i, entry in c.entries do
			c.parts[i] = entry.part
		end
		c.cframes = table.create(#c.entries)
		c.dirty = false
	end

	local cframes = c.cframes
	for i, entry in c.entries do
		local localCf = entry.localCf
		local limb = entry.limb
		if limb then
			local base = if limb.attach == "body" then bodyFrame else root
			cframes[i] = base * limbPose(c, limb, w, s, now) * localCf
		elseif lieCf then
			cframes[i] = bodyFrame * (if entry.lieHead then headCf else lieCf) * localCf
		elseif entry.foot then
			-- biped feet: alternate steps, planted when idle
			local ph = c.stepPhase + (if entry.side > 0 then 0 else math.pi)
			local swing = math.sin(ph) -- +1 = foot fully forward
			local up = math.max(0, math.cos(ph)) -- lifted while swinging forward
			local center = localCf.Position
			local footAnim = CFrame.new(0, up * FOOT_LIFT * s * w, -swing * STRIDE * s * w)
				* CFrame.new(center)
				* CFrame.Angles(up * math.rad(FOOT_TILT_DEG) * w, 0, 0)
				* CFrame.new(-center)
			cframes[i] = root * footAnim * localCf
		else
			cframes[i] = bodyFrame * localCf
		end
	end

	workspace:BulkMoveTo(c.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)

	-- slither: a side-to-side wave runs down the spine; big and quick while lying down
	-- and slithering, a gentle sway while standing
	local spine = rig.spine
	if spine and #c.spine > 0 then
		local k = c.lieBlend
		local amp = math.rad((spine.amp or 6) * (1 - k) + (spine.slitherAmp or spine.amp or 6) * k) * (1 - 0.7 * sl)
		c.wavePhase = (c.wavePhase or c.phase) + dt * (0.8 + 1.6 * k) * 2 * math.pi / math.sqrt(s)
		for i, bone in c.spine do
			local a = math.sin(c.wavePhase - i * (spine.wave or 0.7)) * amp
			bone.Transform = CFrame.fromAxisAngle(c.spineAxes[i], a)
		end
	end
end

function CritterMotion.start()
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		for model, c in critters do
			if model.Parent then
				step(model, c, dt, now)
			end
		end
	end)
end

return CritterMotion
