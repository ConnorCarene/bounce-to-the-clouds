--[[
	CloudDisguise: brings the hunt's clouds to life on each player's device (visual only).

	HuntService puts out Models tagged "CloudDisguise": a critter's cloud and its decoys. Every
	cloud bobs gently; a wisp ("Kind" = "Wisp") floats and drifts in a small loop. The critter's
	cloud also shows its tell ("Tell" attribute), now and then, so it takes a moment of watching:
	  Nub   the little nub on top twitches
	  Feet  two blue feet poke out, shuffle, and tuck back in
	  Zzz   z's float up in short bursts (SleepZzz)
	The other hiding spots (Kind = a name in src/shared/HidingSpots) stand still but for the breeze.
	The critter's own one has the tell "Peek": its parts move the way HidingSpots says (petals open,
	a cap lifts...) and the critter's bits show.
	On floor 4 every hiding spot crackles ("Crackle" attribute, Config.Hunt.Crackle): the critter's own
	one on a steady "Beat", the others whenever they like ("Stray").
	A cloud with "Shimmer" (a mutated critter) glints every few seconds.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local HidingSpots = require(ReplicatedStorage.Shared.HidingSpots)
local SleepZzz = require(script.Parent.SleepZzz)

local CloudDisguise = {}

local TAG = "CloudDisguise"
local ANIMATE_WITHIN = 160 -- studs from the camera

local LUMP_BOB = 0.05 -- studs at scale 1
local LUMP_SWAY_DEG = 1.5
local WISP_BOB = 0.3
local WISP_DRIFT = 0.45 -- radius of the wisp's drift loop, studs at scale 1

local NUB_EVERY = NumberRange.new(1.5, 4)
local NUB_TIME = 0.45
local FEET_HIDDEN = NumberRange.new(3, 7)
local FEET_OUT = NumberRange.new(1.2, 2.2)
local FEET_MOVE = 0.22 -- seconds to poke out or tuck in
local PEEK_MOVE = 0.35
local PEEK_SHOWS = 0.15 -- how far into a peek the critter's own bits appear
local ZZZ_ON = 2.5
local ZZZ_OFF = NumberRange.new(2.5, 5)
local GLINT_EVERY = NumberRange.new(3, 6)

local rng = Random.new()
local clouds: { [Model]: any } = {}

local function makeGlint(parent: BasePart): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Glint"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.5, 0.8)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Color = ColorSequence.new(Color3.fromHex("FFF6C8"))
	emitter.Parent = parent
	return emitter
end

-- Little sparks, thrown out all round the spot.
local function makeCrackle(parent: BasePart, scale: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Crackle"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.25, 0.45)
	emitter.Speed = NumberRange.new(7 * scale, 11 * scale)
	emitter.Drag = 5
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.LightEmission = 0.8
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(0.55 * scale, 0)
	emitter.Squash = NumberSequence.new(1.4)
	emitter.Color = ColorSequence.new(Config.Hunt.Crackle.Color)
	emitter.Parent = parent
	return emitter
end

local function add(model: Instance)
	if not model:IsA("Model") or clouds[model] then
		return
	end
	local pivot = model:GetPivot()
	local c = {
		pivot = pivot,
		kind = model:GetAttribute("Kind") or "Lump",
		tell = model:GetAttribute("Tell"),
		scale = model:GetAttribute("CloudScale") or 1,
		phase = rng:NextNumber(0, 2 * math.pi),
		parts = {},
		rest = {},
		roles = {},
		cframes = {},
		timer = 0,
		tellAge = -1,
		prop = HidingSpots.KINDS[model:GetAttribute("Kind")],
		groups = {},
		spun = rng:NextNumber(0, 360),
		shown = false,
		feetState = "hidden",
		zzz = nil,
		glint = nil,
		glintTimer = rng:NextNumber(GLINT_EVERY.Min, GLINT_EVERY.Max),
		crackle = nil,
		crackleTimer = rng:NextNumber(0, Config.Hunt.Crackle.Beat),
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(c.parts, part)
			table.insert(c.rest, pivot:ToObjectSpace(part.CFrame))
			local role = if part.Name == "Tell_Nub"
				then "nub"
				elseif string.find(part.Name, "Tell_Foot") then "foot"
				else "cloud"
			table.insert(c.roles, role)
			if c.prop then
				table.insert(c.groups, HidingSpots.groupOf(part.Name))
			end
		end
	end
	if c.tell == "Nub" then
		c.timer = rng:NextNumber(NUB_EVERY.Min, NUB_EVERY.Max)
	elseif c.tell == "Feet" or c.tell == "Peek" then
		c.timer = rng:NextNumber(FEET_HIDDEN.Min, FEET_HIDDEN.Max)
	elseif c.tell == "Zzz" and model.PrimaryPart then
		c.zzz = SleepZzz.new(model.PrimaryPart, c.scale * 0.8)
		c.timer = rng:NextNumber(0.5, 2)
	end
	if model:GetAttribute("Shimmer") and model.PrimaryPart then
		c.glint = makeGlint(model.PrimaryPart)
	end
	if model:GetAttribute("Crackle") and model.PrimaryPart then
		c.crackle = makeCrackle(model.PrimaryPart, c.scale)
		c.steady = model:GetAttribute("Crackle") == "Beat"
	end
	clouds[model] = c
end

local function remove(model: Instance)
	local c = clouds[model :: Model]
	if c then
		if c.zzz then
			c.zzz:destroy()
		end
		clouds[model :: Model] = nil
	end
end

local function moveTime(c): number
	return if c.tell == "Peek" then PEEK_MOVE else FEET_MOVE
end

-- 0 = tucked in, 1 = all the way out
local function feetOut(c): number
	if c.feetState == "out" then
		return 1
	elseif c.feetState == "poking" then
		return 1 - math.max(0, c.timer) / moveTime(c)
	elseif c.feetState == "tucking" then
		return math.max(0, c.timer) / moveTime(c)
	end
	return 0
end

local function updateTell(c, dt: number)
	c.timer -= dt
	if c.tell == "Nub" then
		if c.tellAge >= 0 then
			c.tellAge += dt
			if c.tellAge > NUB_TIME then
				c.tellAge = -1
			end
		elseif c.timer <= 0 then
			c.tellAge = 0
			c.timer = rng:NextNumber(NUB_EVERY.Min, NUB_EVERY.Max)
		end
	elseif c.tell == "Feet" or c.tell == "Peek" then
		c.tellAge += dt
		if c.timer <= 0 then
			if c.feetState == "hidden" then
				c.feetState, c.timer = "poking", moveTime(c)
			elseif c.feetState == "poking" then
				c.feetState, c.timer = "out", rng:NextNumber(FEET_OUT.Min, FEET_OUT.Max)
			elseif c.feetState == "out" then
				c.feetState, c.timer = "tucking", moveTime(c)
			else
				c.feetState, c.timer = "hidden", rng:NextNumber(FEET_HIDDEN.Min, FEET_HIDDEN.Max)
			end
		end
	elseif c.zzz then
		if c.timer <= 0 then
			c.zzz.active = not c.zzz.active
			c.timer = if c.zzz.active then ZZZ_ON else rng:NextNumber(ZZZ_OFF.Min, ZZZ_OFF.Max)
		end
		c.zzz:update(dt)
	end
end

-- A hiding spot that isn't a cloud: the breeze, and the critter's peek.
local function stepProp(c, dt: number, now: number)
	local prop, s = c.prop, c.scale * c.prop.scale
	local t = now + c.phase
	local peek = 0
	if c.tell == "Peek" then
		local x = feetOut(c)
		peek = x * x * (3 - 2 * x)
	end
	local shown = peek > PEEK_SHOWS
	local changed = shown ~= c.shown
	c.shown = shown

	local lean = math.sin(t * 0.9) * prop.sway + math.sin(t * 14) * (prop.rock or 0) * peek
	local base = c.pivot * CFrame.Angles(0, 0, math.rad(lean))
	local wind = math.sin(t * 1.7) * 0.6 + math.sin(t * 2.9) * 0.4
	local offsets = {}
	for group, pose in prop.groups do
		if pose.spin then
			c.spun = (c.spun + pose.spin * (1 - 2.5 * peek) * dt) % 360
		end
		local o = HidingSpots.offset(pose, peek, wind, c.spun)
		offsets[group] = o.Rotation + o.Position * s
	end
	for i, part in c.parts do
		local offset = offsets[c.groups[i]]
		c.cframes[i] = base * (if offset then offset * c.rest[i] else c.rest[i])
		if changed and HidingSpots.isTell(part.Name) then
			part.Transparency = if shown then 0 else 1
		end
	end
	workspace:BulkMoveTo(c.parts, c.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function step(c, dt: number, now: number)
	updateTell(c, dt)
	if c.glint then
		c.glintTimer -= dt
		if c.glintTimer <= 0 then
			c.glintTimer = rng:NextNumber(GLINT_EVERY.Min, GLINT_EVERY.Max)
			c.glint:Emit(2)
		end
	end

	if c.crackle then
		c.crackleTimer -= dt
		if c.crackleTimer <= 0 then
			local cfg = Config.Hunt.Crackle
			-- (Adding to the timer keeps the beat exact whatever the frame rate; one that was out of
			-- sight for a while starts afresh.)
			local wait = if c.steady then cfg.Beat else rng:NextNumber(cfg.Stray.Min, cfg.Stray.Max)
			c.crackleTimer = math.max(c.crackleTimer + wait, 0.1)
			c.crackle:Emit(9)
		end
	end

	if c.prop then
		stepProp(c, dt, now)
		return
	end

	local s = c.scale
	local t = now + c.phase
	local base
	if c.kind == "Wisp" then
		local drift = Vector3.new(math.cos(t * 0.35), 0, math.sin(t * 0.35)) * WISP_DRIFT * s
		base = c.pivot
			* CFrame.new(drift + Vector3.new(0, math.sin(t * 1.1) * WISP_BOB * s, 0))
			* CFrame.Angles(0, 0, math.rad(math.sin(t * 0.7) * 3))
	else
		base = c.pivot
			* CFrame.new(0, (math.sin(t * 1.4) * 0.5 + 0.5) * LUMP_BOB * s, 0)
			* CFrame.Angles(0, 0, math.rad(math.sin(t * 0.9) * LUMP_SWAY_DEG))
	end

	local out = if c.tell == "Feet" then feetOut(c) else 0
	for i, part in c.parts do
		local rest = c.rest[i]
		local role = c.roles[i]
		if role == "nub" and c.tellAge >= 0 then
			local a = c.tellAge
			local hop = math.abs(math.sin(a / NUB_TIME * math.pi)) * 0.18 * s
			local jiggle = math.sin(a * 45) * 0.07 * s * (1 - a / NUB_TIME)
			rest = CFrame.new(jiggle, hop, 0) * rest
		elseif role == "foot" and out > 0 then
			local poke = part:GetAttribute("PokeOut")
			if typeof(poke) == "Vector3" then
				local side = if rest.Position.X < 0 then 0 else math.pi
				local tap = if c.feetState == "out" then math.max(0, math.sin(c.tellAge * 9 + side)) * 0.1 * s else 0
				rest = CFrame.new(poke * out + Vector3.new(0, tap, 0)) * rest
			end
		end
		c.cframes[i] = base * rest
	end
	workspace:BulkMoveTo(c.parts, c.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function CloudDisguise.start()
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local camera = workspace.CurrentCamera
		local eye = camera and camera.CFrame.Position or Vector3.zero
		for model, c in clouds do
			if model.Parent and (c.pivot.Position - eye).Magnitude < ANIMATE_WITHIN then
				step(c, dt, now)
			end
		end
	end)
end

return CloudDisguise
