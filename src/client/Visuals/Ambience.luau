--[[
	Ambience: small moving things that make the map feel alive, all on each player's own device
	(the server never sees them). Tuning in Shared.AmbienceConfig.

	- Wind: sets Workspace.GlobalWind, which sways terrain grass and pushes the particles below.
	- Flutter: bunting pennants, kite tails and washing on the lines swing about their string;
	  deposit box flags wave about their pole; the clock tower's kite vane turns to and fro.
	  Found by name as they stream in, moved 20 times a second and only near the camera.
	- Smoke from chimneys, mist at the foot of waterfalls (found by name).
	- Cloud wisps drifting round every island just under the rim, and over the hub's cloud floor.
	- Flocks of little birds circling over the plaza, the lake and the islands (client parts).
	- Leaves falling round you on floor 2 (autumn), petals on floors 1 (spring) and 3.

	Phone budget: everything far away is switched off (emitters disabled, nothing moved), checked
	every CullEvery seconds. In Studio the per-frame cost is kept in the LocalPlayer attribute
	AmbienceMs (a running average, milliseconds).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AmbienceConfig = require(ReplicatedStorage.Shared.AmbienceConfig)
local Islands = require(ReplicatedStorage.Shared.Islands)
local SkyThemes = require(script.Parent.SkyThemes)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local Ambience = {}

type Swinger = {
	part: BasePart,
	base: CFrame,
	-- Turns base into the moved CFrame for an angle (radians).
	pose: (base: CFrame, angle: number) -> CFrame,
	amp: number,
	phase: number,
	range: number,
	vane: boolean?,
}

type Culled = { emitter: ParticleEmitter, at: Vector3, range: number }

local swingers: { [BasePart]: Swinger } = {}
local culled: { Culled } = {}
local folder: Folder

local function seq(...: number): NumberSequence
	local points = { ... }
	local keys = {}
	for i = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[i], points[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function emitter(props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 1
	e.WindAffectsDrag = true
	e.Enabled = false
	for key, value in props do
		(e :: any)[key] = value
	end
	return e
end

local function addCulled(e: ParticleEmitter, at: Vector3, range: number)
	table.insert(culled, { emitter = e, at = at, range = range })
end

-- An invisible anchor for an emitter or a sound, not part of the game world.
local function anchor(name: string, cframe: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cframe
	part.Parent = folder
	return part
end

local wind = AmbienceConfig.Wind
local windDir = if wind.Magnitude > 0 then Vector3.new(wind.X, 0, wind.Z).Unit else Vector3.xAxis

local function phaseAt(p: Vector3): number
	-- Along the wind, so waves travel downwind.
	return p:Dot(windDir) * 0.22 + (p.X * 0.013 - p.Z * 0.017)
end

-- Things on a string: swing about the string (the part's top edge, along its long flat axis).
local function addFlutter(part: BasePart)
	if swingers[part] then
		return
	end
	local size = part.Size
	local half = size.Y / 2
	local hingeZ = size.X < size.Z
	local cfg = AmbienceConfig.Flutter
	swingers[part] = {
		part = part,
		base = part.CFrame,
		amp = math.rad(cfg.Angle) * (if part.Name == "Cloth" or part.Name == "HungKite" then 0.6 else 1),
		phase = phaseAt(part.Position),
		range = cfg.Range,
		pose = function(base, angle)
			local hinge = base * CFrame.new(0, half, 0)
			local turn = if hingeZ then CFrame.Angles(0, 0, angle) else CFrame.Angles(angle, 0, 0)
			return hinge * turn * CFrame.new(0, -half, 0)
		end,
	}
end

-- A small flag on a pole: waves about the pole's side of the flag.
local function addFlag(part: BasePart, pole: BasePart)
	if swingers[part] then
		return
	end
	local base = part.CFrame
	local reach = if part.Size.Z >= part.Size.X
		then Vector3.new(0, 0, part.Size.Z / 2)
		else Vector3.new(part.Size.X / 2, 0, 0)
	local a, b = base:PointToWorldSpace(reach), base:PointToWorldSpace(-reach)
	local edge = if (a - pole.Position).Magnitude < (b - pole.Position).Magnitude then a else b
	local cfg = AmbienceConfig.Flags
	swingers[part] = {
		part = part,
		base = base,
		amp = math.rad(cfg.Angle),
		phase = phaseAt(part.Position),
		range = cfg.Range,
		pose = function(cf, angle)
			return CFrame.new(edge) * CFrame.Angles(0, angle, 0) * CFrame.new(-edge) * cf
		end,
	}
end

-- The clock tower's vane: kite, tail and the kite's outline turn about the rod.
local function addVane(part: BasePart, rod: BasePart)
	if swingers[part] then
		return
	end
	local axis = rod.Position
	local cfg = AmbienceConfig.Vane
	swingers[part] = {
		part = part,
		base = part.CFrame,
		amp = math.rad(cfg.Angle),
		phase = 0,
		range = cfg.Range,
		vane = true,
		pose = function(cf, angle)
			return CFrame.new(axis) * CFrame.Angles(0, angle, 0) * CFrame.new(-axis) * cf
		end,
	}
end

local function addSmoke(part: BasePart)
	if part:FindFirstChild("AmbienceSmoke") then
		return
	end
	local cfg = AmbienceConfig.Smoke
	local top = part.Position + Vector3.new(0, part.ExtentsSize.Y / 2 + 0.2, 0)
	local at = Instance.new("Attachment")
	at.Name = "AmbienceSmoke"
	at.Parent = part
	at.WorldCFrame = CFrame.new(top)
	local e = emitter({
		Texture = SMOKE,
		Color = ColorSequence.new(cfg.Color),
		Size = seq(0, 1, 0.3, 2.6, 1, 6),
		Transparency = seq(0, 1, 0.06, 0.25, 0.55, 0.55, 1, 1),
		Lifetime = NumberRange.new(5, 7),
		Rate = cfg.Rate,
		Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(8, 8),
		-- Rises, leaning downwind (drag pulls it toward the wind, so keep it light).
		Acceleration = Vector3.new(0, 1.6, 0),
		Drag = 0.2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-20, 20),
	})
	e.Parent = at
	addCulled(e, top, cfg.Range)
end

-- Spray all down a waterfall (its foot is usually hidden in the cloud sea).
local function addMist(part: BasePart)
	if part:FindFirstChild("AmbienceMist") then
		return
	end
	local cfg = AmbienceConfig.Mist
	local e = emitter({
		Name = "AmbienceMist",
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(250, 252, 255)),
		Size = seq(0, 4, 1, 11),
		Transparency = seq(0, 1, 0.2, 0.65, 1, 1),
		Lifetime = NumberRange.new(2.5, 4),
		Rate = cfg.Rate * math.clamp(part.ExtentsSize.Y / 25, 1, 4),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 1,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-15, 15),
		LightEmission = 0.2,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	e.Parent = part
	addCulled(e, part.Position, cfg.Range + part.ExtentsSize.Y / 2)
end

-- Works out what an instance is from its name (they stream in, so this runs as they arrive).
local function consider(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local name = instance.Name
	local parent = instance.Parent
	if parent == nil or instance:IsDescendantOf(folder) then
		return
	end
	if AmbienceConfig.Flutter.Parts[name] and AmbienceConfig.Flutter.Holders[parent.Name] then
		addFlutter(instance)
	elseif name == "Flag" then
		local pole = parent:FindFirstChild("FlagPole")
		if pole and pole:IsA("BasePart") then
			addFlag(instance, pole)
		end
	elseif
		name == "Hill_ClockTower_Spire_VaneKite_Coral"
		or name == "Hill_ClockTower_Spire_VaneTail_White"
		or name == "Hill_ClockTower_Spire_Outline_CoralLine"
	then
		local rod = parent:FindFirstChild("Hill_ClockTower_Spire_VaneRod_Iron")
		if rod and rod:IsA("BasePart") then
			addVane(instance, rod)
		end
	elseif name == "Chimney" or name:match("^Hill_Chimney_%a+_Pots?_Clay$") then
		addSmoke(instance)
	elseif name == "Waterfall" and parent.Name == "Waterfalls" then
		addMist(instance)
	end
end

local function islandRing(layerKey: string, name: string): (Vector3?, number)
	local ok, island = pcall(Islands.placed, layerKey, name)
	if not ok or not island then
		return nil, 0
	end
	local center: Vector3 = island.center
	local radius = 0
	for _, lobe in island.lobes or {} do
		local x, z, r = lobe[1] or lobe.x, lobe[2] or lobe.z, lobe[3] or lobe.r
		if x and z and r then
			radius = math.max(radius, Vector2.new(x - center.X, z - center.Z).Magnitude + r)
		end
	end
	return center, if radius > 0 then radius else 250
end

local function wispEmitter(parent: Instance, at: Vector3)
	local cfg = AmbienceConfig.Wisps
	local e = emitter({
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255)),
		Size = seq(0, 16, 0.5, 30, 1, 38),
		Transparency = seq(0, 1, 0.25, 0.55, 0.75, 0.6, 1, 1),
		Lifetime = NumberRange.new(18, 26),
		Rate = cfg.Rate,
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 0.25,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-3, 3),
		LightEmission = 0.15,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	e.Parent = parent
	addCulled(e, at, cfg.Range)
end

local function buildWisps()
	local cfg = AmbienceConfig.Wisps
	for layerKey, names in cfg.Islands do
		for _, name in names do
			local center, radius = islandRing(layerKey, name)
			if center then
				local ring = radius + cfg.Out
				local count = math.max(6, math.floor(2 * math.pi * ring / cfg.Spacing))
				for i = 1, count do
					local angle = (i + 0.37 * (i % 3)) / count * 2 * math.pi
					local at = Vector3.new(
						center.X + math.cos(angle) * ring,
						center.Y - cfg.Below,
						center.Z + math.sin(angle) * ring
					)
					local part = anchor(
						"Wisps_" .. name,
						CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z)),
						Vector3.new(110, 30, 50)
					)
					wispEmitter(part, at)
				end
			end
		end
	end
	local hub = cfg.Hub
	for i = 1, hub.count do
		local angle = i / hub.count * 2 * math.pi
		local at = Vector3.new(math.cos(angle) * hub.radius, hub.y, math.sin(angle) * hub.radius)
		local part = anchor("Wisps_Hub", CFrame.lookAt(at, Vector3.new(0, at.Y, 0)), Vector3.new(150, 6, 60))
		wispEmitter(part, at)
	end
end

type Bird = { body: Part, left: Part, right: Part, radius: number, angle: number, lift: number, seed: number }
type Flock = { center: Vector3, birds: { Bird }, radius: number }

local function birdPart(name: string, size: Vector3): Part
	local part = anchor(name, CFrame.new(), size)
	part.Transparency = 0
	part.Color = AmbienceConfig.Birds.Color
	part.Material = Enum.Material.SmoothPlastic
	return part
end

local function buildBirds(): { Flock }
	local cfg = AmbienceConfig.Birds
	local rng = Random.new(1207)
	local flocks = {}
	for _, spec in cfg.Flocks do
		local center: Vector3? = spec.center
		if spec.island then
			local ok, island = pcall(Islands.placed, spec.island[1], spec.island[2])
			if ok and island then
				center = island.center + Vector3.new(0, spec.up or 50, 0)
			end
		end
		if center then
			local flock: Flock = { center = center, birds = {}, radius = spec.radius }
			for i = 1, spec.count do
				table.insert(flock.birds, {
					body = birdPart("Bird", Vector3.new(0.9, 0.7, 2.6)),
					left = birdPart("Wing", Vector3.new(3, 0.18, 1.3)),
					right = birdPart("Wing", Vector3.new(3, 0.18, 1.3)),
					radius = spec.radius * rng:NextNumber(0.7, 1.1),
					angle = (i / spec.count) * 2 * math.pi * 0.35 + rng:NextNumber(0, 0.3),
					lift = rng:NextNumber(-8, 8),
					seed = rng:NextNumber(0, 100),
				})
			end
			table.insert(flocks, flock)
		end
	end
	return flocks
end

local function fallEmitters(anchorPart: Part, texture: string, list, sizeMin: number, sizeMax: number)
	local out = {}
	for _, spec in list do
		local e = emitter({
			Texture = texture,
			Color = ColorSequence.new(spec.color),
			-- Each one a random size between sizeMin and sizeMax (a keypoint envelope).
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, (sizeMin + sizeMax) / 2, (sizeMax - sizeMin) / 2),
				NumberSequenceKeypoint.new(1, (sizeMin + sizeMax) / 2, (sizeMax - sizeMin) / 2),
			}),
			Transparency = seq(0, 1, 0.08, 0, 0.85, 0, 1, 1),
			Lifetime = NumberRange.new(8, 11),
			Rate = spec.rate,
			Speed = NumberRange.new(0, 0.5),
			Acceleration = Vector3.new(0, -3, 0),
			Drag = 1.1,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-140, 140),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		e.Parent = anchorPart
		table.insert(out, e)
	end
	return out
end

function Ambience.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientAmbience"
	folder.Parent = Workspace

	Workspace.GlobalWind = AmbienceConfig.Wind

	-- Things already here, then things as they stream in.
	task.spawn(function()
		local all = Workspace:GetDescendants()
		for i, instance in all do
			consider(instance)
			if i % 4000 == 0 then
				task.wait()
			end
		end
	end)
	Workspace.DescendantAdded:Connect(consider)

	buildWisps()
	local flocks = buildBirds()

	-- Leaves and petals fall out of a box that follows the camera.
	local fallCfg = AmbienceConfig.Fall
	local fallBox = anchor("FallBox", CFrame.new(0, -500, 0), fallCfg.Box)
	local leaves = fallEmitters(fallBox, fallCfg.Leaf, fallCfg.Leaves, 0.55, 0.85)
	local petals = fallEmitters(fallBox, fallCfg.Petal, fallCfg.Petals, 0.35, 0.5)
	local blossom = fallEmitters(fallBox, fallCfg.Petal, fallCfg.Blossom, 0.35, 0.5)
	local sparks = fallEmitters(fallBox, "rbxasset://textures/particles/sparkles_main.dds", fallCfg.Sparks, 0.25, 0.4)

	local function cameraPos(): Vector3
		local camera = Workspace.CurrentCamera
		return if camera then camera.CFrame.Position else Vector3.zero
	end

	-- Distance culling, a couple of times a second.
	local nearFlocks: { Flock } = {}
	task.spawn(function()
		while true do
			local eye = cameraPos()
			for _, item in culled do
				local on = (item.at - eye).Magnitude < item.range
				if item.emitter.Enabled ~= on then
					item.emitter.Enabled = on
				end
			end
			for part in swingers do
				if not part:IsDescendantOf(Workspace) then
					swingers[part] = nil
				end
			end
			table.clear(nearFlocks)
			for _, flock in flocks do
				if (flock.center - eye).Magnitude < AmbienceConfig.Birds.Range + flock.radius then
					table.insert(nearFlocks, flock)
				end
			end
			local floor = SkyThemes.floorPosition(eye.Y)
			for _, e in leaves do
				e.Enabled = floor >= 1.6 and floor <= 2.4
			end
			for _, e in blossom do
				e.Enabled = floor > 2.4 and floor <= 3.4
			end
			for _, e in sparks do
				e.Enabled = floor > 3.4
			end
			for _, e in petals do
				e.Enabled = floor <= 1.4
			end
			task.wait(AmbienceConfig.CullEvery)
		end
	end)

	local studio = RunService:IsStudio()
	local cost = 0
	local clock = 0
	local flutterStep = 1 / AmbienceConfig.Flutter.Rate
	local flutterClock, birdClock = 0, 0
	local birdStep = 1 / AmbienceConfig.Birds.Rate
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	local birdSpeed = AmbienceConfig.Birds.Speed

	RunService.RenderStepped:Connect(function(dt)
		local t0 = os.clock()
		clock += dt
		flutterClock += dt
		birdClock += dt
		local eye = cameraPos()
		fallBox.CFrame = CFrame.new(eye + Vector3.new(0, fallCfg.Above, 0))
		table.clear(parts)
		table.clear(frames)

		if flutterClock >= flutterStep then
			flutterClock = 0
			-- Gusts: the whole wind swells and eases.
			local gust = 0.65 + 0.35 * math.sin(clock * 0.37) * math.sin(clock * 0.11 + 1)
			for part, s in swingers do
				if (s.base.Position - eye).Magnitude < s.range then
					local wave = 0.62 * math.sin(clock * 2.6 + s.phase) + 0.38 * math.sin(clock * 5.9 + s.phase * 1.7)
					local angle
					if s.vane then
						-- The vane: slow swings with a little hunting.
						angle = s.amp * (0.8 * math.sin(clock * 0.23) + 0.2 * math.sin(clock * 1.3))
					else
						angle = s.amp * gust * (0.35 + 0.65 * wave)
					end
					table.insert(parts, part)
					table.insert(frames, s.pose(s.base, angle))
				end
			end
		end

		if birdClock >= birdStep and #nearFlocks > 0 then
			birdClock = 0
			for _, flock in nearFlocks do
				for _, bird in flock.birds do
					local omega = birdSpeed / bird.radius
					local a = bird.angle + clock * omega
					local bob = math.sin(clock * 0.31 + bird.seed) * 6 + bird.lift
					local pos = flock.center + Vector3.new(math.cos(a) * bird.radius, bob, math.sin(a) * bird.radius)
					local ahead = flock.center
						+ Vector3.new(
							math.cos(a + 0.05) * bird.radius,
							bob + math.cos(clock * 0.31 + bird.seed) * 0.3,
							math.sin(a + 0.05) * bird.radius
						)
					-- Bank into the circle; flap in bursts, glide between.
					local body = CFrame.lookAt(pos, ahead) * CFrame.Angles(0, 0, math.rad(-18))
					local flapping = math.clamp(math.sin(clock * 0.8 + bird.seed) * 2 + 0.6, 0.1, 1)
					local wing = math.rad(10 + 32 * flapping * math.sin(clock * 11 + bird.seed))
					table.insert(parts, bird.body)
					table.insert(frames, body)
					table.insert(parts, bird.left)
					table.insert(
						frames,
						body * CFrame.new(-0.4, 0.15, 0) * CFrame.Angles(0, 0, -wing) * CFrame.new(-1.5, 0, 0)
					)
					table.insert(parts, bird.right)
					table.insert(
						frames,
						body * CFrame.new(0.4, 0.15, 0) * CFrame.Angles(0, 0, wing) * CFrame.new(1.5, 0, 0)
					)
				end
			end
		end

		if #parts > 0 then
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end

		if studio then
			cost = cost * 0.95 + (os.clock() - t0) * 1000 * 0.05
			local player = Players.LocalPlayer
			if player then
				player:SetAttribute("AmbienceMs", cost)
			end
		end
	end)
end

return Ambience
