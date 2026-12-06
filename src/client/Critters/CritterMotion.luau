--[[
	CritterMotion: makes critter models wander, bobble, nap and react to being petted.
	Runs on each player's device and is visual only: the server never sees the motion.

	Any Model tagged "Critter" (CollectionService) is animated. The model's pivot must sit on
	the ground under its centre, and the model must face world -Z when it is tagged
	(Puff does after the import fix in art/puff/puff-variants.md). Set the model's
	ModelStreamingMode to Atomic so it streams in whole; parts that stream in late are still
	picked up.

	Parts are animated in two groups:
	  - Feet: any part whose name contains "Foot". They stay planted while idle, and step
	    in turn while walking (quick little shuffling steps, lifting the toe as each foot swings
	    forward). Left and right are worked out from where each foot sits.
	  - Body: every other part (body, outline, face, tuft, accessories). While idle it bobbles
	    on top of the feet, swaying from side to side and rising and settling. While walking it
	    bounces once per step and waddles a little.

	Each critter loops: idle for a few seconds, then either walks to a random spot near where
	it started, or (sometimes) dozes off for a while: sleepy face, slow breathing, z's floating
	up. While awake it blinks now and then.

	A "Pet" prompt sits on the body part (a part whose name contains "Body"). Petting turns the
	critter to face you and plays one of three reactions: a happy wiggle (Blink face), a startled
	hop (Surprised) or an excited double hop with a spin (Excited). Petting a sleeping critter
	wakes it up. Face swapping is in CritterFace; the z's are in SleepZzz.

	Optional attributes on the model:
	  WanderRadius (number, studs)  how far from home it may roam. Default 3 + 3 * scale.
	  WanderSpeed  (number, studs/s) walking speed at scale 1. Default 3.
	  Wander       (bool)            set false for idle bobble only (no walking).
	  SleepChance  (number, 0-1)     chance each idle spell ends in a nap. Default 0.25.
	  Pettable     (bool)            set false to hide the Pet prompt.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CritterFace = require(script.Parent.CritterFace)
local SleepZzz = require(script.Parent.SleepZzz)

local CritterMotion = {}

local TAG = "Critter"

-- Idle bobble (body only; feet stay put)
local IDLE_SWAY_DEG = 6 -- side-to-side tilt
local IDLE_NOD_DEG = 2 -- slight forward/back tilt, at half the sway rate
local IDLE_SWAY_HZ = 0.8
local IDLE_LIFT = 0.07 -- studs at scale 1: body rises and settles twice per sway
local IDLE_TIME = NumberRange.new(1.5, 4.5)

-- Walk: quick alternating steps
local STEP_HZ = 2.6 -- full stride cycles per second at scale 1 (one step per foot each cycle)
local STRIDE = 0.2 -- studs at scale 1: how far each foot swings forward and back
local FOOT_LIFT = 0.12 -- studs at scale 1
local FOOT_TILT_DEG = 25 -- toe lifts while the foot swings forward
local BODY_BOUNCE = 0.09 -- studs at scale 1, once per step
local WADDLE_DEG = 5
local LEAN_DEG = 5 -- leans forward while walking
local HIP_HEIGHT = 0.3 -- studs at scale 1: the body tilts around this point above the ground

-- Naps
local SLEEP_CHANCE = 0.25 -- chance that an idle spell ends in a nap instead of a walk
local SLEEP_TIME = NumberRange.new(6, 12)
local SLEEP_BREATH_HZ = 0.3 -- slow breathing
local SLEEP_BREATH_LIFT = 0.06 -- studs at scale 1
local SLEEP_SWAY_DEG = 2
local SLEEP_DROOP_DEG = 7 -- nods forward while asleep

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
	c.yaw += diff * math.min(1, rate * dt)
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
	if c.bodyPart or not string.find(part.Name, "Body") then
		return
	end
	c.bodyPart = part
	c.zzz = SleepZzz.new(part, c.scale)

	if model:GetAttribute("Pettable") ~= false then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PetPrompt"
		prompt.ActionText = "Pet"
		prompt.ObjectText = string.match(model.Name, "^[^_]+") or model.Name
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
	local entry = {
		part = part,
		localCf = localCf,
		foot = string.find(part.Name, "Foot") ~= nil,
		side = if localCf.Position.X >= 0 then 1 else -1,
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

local function add(model: Instance)
	if not model:IsA("Model") or critters[model] then
		return
	end
	local pivot = model:GetPivot()
	local scale = model:GetScale()

	local c = {
		restPivot = pivot,
		restRotation = pivot.Rotation, -- e.g. the import fix; yaw and motion go on top
		home = pivot.Position,
		position = pivot.Position,
		yaw = 0,
		scale = scale,
		radius = model:GetAttribute("WanderRadius") or (3 + 3 * scale),
		speed = (model:GetAttribute("WanderSpeed") or 3) * math.sqrt(scale),
		wander = model:GetAttribute("Wander") ~= false,
		sleepChance = model:GetAttribute("SleepChance") or SLEEP_CHANCE,
		state = "idle",
		timer = rng:NextNumber(IDLE_TIME.Min, IDLE_TIME.Max),
		target = pivot.Position,
		walkBlend = 0,
		sleepBlend = 0,
		phase = rng:NextNumber(0, math.pi * 2), -- so critters don't bobble in sync
		stepPhase = 0,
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
	}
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
		critters[model :: Model] = nil
	end
end

local function pickTarget(c)
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(0.35, 1) * c.radius
	return c.home + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
end

local function updateState(model: Model, c, dt: number)
	c.timer -= dt
	if c.state == "idle" and c.timer <= 0 then
		if rng:NextNumber() < c.sleepChance then
			c.state = "sleep"
			c.timer = rng:NextNumber(SLEEP_TIME.Min, SLEEP_TIME.Max)
		elseif c.wander then
			local target = pickTarget(c)
			local y = groundY(target, model)
			c.target = Vector3.new(target.X, y or c.home.Y, target.Z)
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
			local diff = turnToward(c, math.atan2(-dir.X, -dir.Z), TURN_RATE, dt)
			local facing = math.clamp(1 - math.abs(diff) / (math.pi / 2), 0, 1)
			local move = math.min(dist, c.speed * facing * dt)
			local newPos = c.position + dir * move
			local y = c.position.Y + (c.target.Y - c.position.Y) * math.min(1, 8 * dt)
			c.position = Vector3.new(newPos.X, y, newPos.Z)
		end
	end
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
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

local function step(model: Model, c, dt: number, now: number)
	updateState(model, c, dt)
	updateFace(model, c, dt)
	if c.zzz then
		c.zzz.active = c.state == "sleep"
		c.zzz:update(dt)
	end

	local walkGoal = if c.state == "walk" then 1 else 0
	c.walkBlend += (walkGoal - c.walkBlend) * math.min(1, BLEND_RATE * dt)
	local sleepGoal = if c.state == "sleep" then 1 else 0
	-- dozing off is gentle; waking up is quick
	local sleepRate = if sleepGoal > c.sleepBlend then 1.5 else BLEND_RATE * 1.5
	c.sleepBlend += (sleepGoal - c.sleepBlend) * math.min(1, sleepRate * dt)
	local w = c.walkBlend
	local sl = c.sleepBlend
	local s = c.scale

	local hop, spin, reactRoll, reactPitch = 0, 0, 0, 0
	if c.state == "react" then
		hop, spin, reactRoll, reactPitch = reactionPose(c)
	end
	local root = CFrame.new(c.position + Vector3.new(0, hop * s, 0)) * CFrame.Angles(0, c.yaw + spin, 0)

	-- body: idle bobble, walk bounce and sleep breathing, blended
	local idleT = now * IDLE_SWAY_HZ * 2 * math.pi / math.sqrt(s) + c.phase
	local idleRoll = math.sin(idleT) * math.rad(IDLE_SWAY_DEG)
	local idlePitch = math.sin(idleT * 0.5) * math.rad(IDLE_NOD_DEG)
	local idleLift = (1 - math.cos(idleT * 2)) * 0.5 * IDLE_LIFT * s

	c.sleepPhase += dt * SLEEP_BREATH_HZ * 2 * math.pi / math.sqrt(s)
	local breath = (1 - math.cos(c.sleepPhase)) * 0.5
	local sleepRoll = math.sin(c.sleepPhase * 0.5) * math.rad(SLEEP_SWAY_DEG)
	local sleepPitch = math.rad(SLEEP_DROOP_DEG) * (0.8 + 0.2 * breath)
	local sleepLift = breath * SLEEP_BREATH_LIFT * s

	-- keep stepping only while walking, so feet settle back in place when it stops
	if w > 0.01 then
		c.stepPhase += dt * STEP_HZ * 2 * math.pi / math.sqrt(s)
	end
	local bounce = math.abs(math.sin(c.stepPhase)) * BODY_BOUNCE * s
	local waddle = math.sin(c.stepPhase) * math.rad(WADDLE_DEG)

	local awake = 1 - sl
	local roll = (idleRoll * awake + sleepRoll * sl) * (1 - w) + waddle * w + reactRoll
	local pitch = (idlePitch * awake + sleepPitch * sl) * (1 - w) - math.rad(LEAN_DEG) * w + reactPitch
	local lift = (idleLift * awake + sleepLift * sl) * (1 - w) + bounce * w
	local hip = HIP_HEIGHT * s
	local bodyAnim = CFrame.new(0, lift + hip, 0) * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -hip, 0)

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
		if entry.foot then
			-- feet: alternate steps, planted when idle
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
			cframes[i] = root * bodyAnim * localCf
		end
	end

	workspace:BulkMoveTo(c.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
