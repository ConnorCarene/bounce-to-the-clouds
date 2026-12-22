--[[
	Playground: builds the bounce clouds and golden feathers of PlaygroundConfig into
	Workspace.Playground.Layer<n> (docs/sky-playground.md). Studio-only developer tool. Its folder is
	its own, so rebuilding the graybox or the islands leaves it alone, and the other way round. Run it
	again after changing either:

	    require(game.ServerScriptService.Server.Dev.Playground).build(1) -- and (2)

	Every point is measured against the built map: it moves to the nearest flat, open ground at the
	height the data expects, clear of the hiding spots. Every hop's arc is swept with a sphere, and
	made higher until nothing is in the way. build() returns a list of what it couldn't place.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local PlaygroundConfig = require(ReplicatedStorage.Shared.PlaygroundConfig)

local Playground = {}

local PAD_RADIUS = 4.5
local PAD_HEIGHT = 0.7
local HOP_SPEED = 115 -- studs a second across, which sets how long (and high) a hop is
local MIN_HOP_SECONDS = 1.1
local STAND = 3 -- a root's height over the floor, near enough for the sweep
local SWEEP_RADIUS = 2.4 -- wide enough that a roof brushed in passing doesn't count as a landing
local LAUNCH_EDGE = 4 -- players set off from anywhere on the cloud, so the sweep tries its edges too
local LAND_BESIDE = 10 -- a hop lands this far short of the next cloud

local SKY = Color3.fromRGB(190, 226, 255)
local WHITE = Color3.fromRGB(250, 252, 255)
local PUFF = Color3.fromRGB(150, 206, 255)
local GOLD = Color3.fromRGB(255, 205, 70)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

-- The ground at x, z if it's within `slack` of height y, else nil.
local function groundAt(x: number, z: number, y: number, slack: number): Vector3?
	-- Start just over the tallest allowed ground, so caves work; anything overhead is the open check's job.
	local hit = Workspace:Raycast(Vector3.new(x, y + slack + 1, z), Vector3.new(0, -(2 * slack + 2), 0), params)
	return if hit and hit.Normal.Y > 0.8 and hit.Material ~= Enum.Material.Water then hit.Position else nil
end

-- The nearest place to (x, z) with `radius` of flat, open ground, at most `reach` studs away, `gap`
-- clear of every point in `avoid`.
local function findSpot(
	x: number,
	z: number,
	y: number,
	slack: number,
	radius: number,
	reach: number,
	avoid: { { at: Vector3, gap: number } }
): Vector3?
	for ring = 0, reach, 2 do
		local steps = if ring == 0 then 1 else math.ceil(ring * math.pi)
		for k = 1, steps do
			local a = k / steps * 2 * math.pi
			local px, pz = x + math.cos(a) * ring, z + math.sin(a) * ring
			local ground = groundAt(px, pz, y, slack)
			local ok = ground ~= nil
			for i = 1, 6 do
				if not ok then
					break
				end
				local e = i / 6 * 2 * math.pi
				local edge = groundAt(px + math.cos(e) * radius, pz + math.sin(e) * radius, y, slack)
				ok = edge ~= nil and math.abs(edge.Y - (ground :: Vector3).Y) < 1.6
			end
			if ok and ground then
				for _, other in avoid do
					if ((other.at - ground) * Vector3.new(1, 0, 1)).Magnitude < other.gap then
						ok = false
						break
					end
				end
				local box = CFrame.new(ground + Vector3.new(0, 5.2, 0))
				if ok and #Workspace:GetPartBoundsInBox(box, Vector3.new(radius * 2, 6, radius * 2), overlap) == 0 then
					return ground
				end
			end
		end
	end
	return nil
end

-- True if nothing solid is on the arc from `from` to `target` (both root positions).
local function arcClear(from: Vector3, velocity: Vector3, seconds: number): boolean
	local g = Workspace.Gravity
	local function at(t: number): Vector3
		return from + velocity * t - Vector3.new(0, g * t * t / 2, 0)
	end
	local last = at(seconds * 0.05)
	for i = 2, 38 do
		local t = seconds * i / 40
		local nextPoint = at(t)
		if Workspace:Spherecast(last, SWEEP_RADIUS, nextPoint - last, params) then
			return false
		end
		last = nextPoint
	end
	return true
end

-- The launch velocity and flight time rising at `up` studs/s, as Bouncers.arc works them out.
local function launch(from: Vector3, target: Vector3, up: number): (Vector3?, number)
	local g = Workspace.Gravity
	local under = up * up - 2 * g * (target.Y - from.Y)
	if under < 0 then
		return nil, 0
	end
	local seconds = (up + math.sqrt(under)) / g
	return Vector3.new((target.X - from.X) / seconds, up, (target.Z - from.Z) / seconds), seconds
end

-- The rise speed of a hop from `from` to `target` (ground points) that's clear from the middle of the
-- cloud and from all round its edge, or nil.
local function hopUp(from: Vector3, target: Vector3): (number?, Vector3, number)
	local g = Workspace.Gravity
	local flat = (target - from) * Vector3.new(1, 0, 1)
	local seconds = math.max(flat.Magnitude / HOP_SPEED, MIN_HOP_SECONDS)
	local stand = Vector3.new(0, STAND, 0)
	for _ = 1, 8 do
		local up = g * seconds / 2 + (target.Y - from.Y) / seconds
		local clear = up > 20
		for i = 0, 8 do
			if not clear then
				break
			end
			local a = i / 8 * 2 * math.pi
			local edge = if i == 0 then Vector3.zero else Vector3.new(math.cos(a), 0, math.sin(a)) * LAUNCH_EDGE
			local start = from + edge + stand
			local velocity, time = launch(start, target + stand, up)
			clear = velocity ~= nil and arcClear(start, velocity, time)
		end
		if clear then
			return up, Vector3.new(flat.X / seconds, up, flat.Z / seconds), seconds
		end
		seconds *= 1.12
	end
	return nil, Vector3.zero, 0
end

local function sign(parent: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(190, 40)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.MaxDistance = 140
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = parent
end

-- A bounce cloud at `from` that throws you to `target`, a golden hoop to fly through, and a route
-- zone round the arc so a carried critter comes along.
local function bounceCloud(name: string, from: Vector3, target: Vector3, layer: number, parent: Instance): BasePart?
	local up, velocity, seconds = hopUp(from, target)
	if not up then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	local pad = part({
		Name = "Pad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(PAD_HEIGHT, PAD_RADIUS * 2, PAD_RADIUS * 2),
		CFrame = CFrame.new(from + Vector3.new(0, PAD_HEIGHT / 2 - 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = SKY,
		Material = Enum.Material.Neon,
		CanCollide = true,
		CanQuery = true,
		Parent = model,
	})
	pad:SetAttribute("HopTo", target)
	pad:SetAttribute("HopUp", up)
	pad:SetAttribute("SoftLand", true)
	CollectionService:AddTag(pad, "Bouncer")
	for i = 1, 9 do
		local a = i / 9 * 2 * math.pi
		part({
			Name = "Puff",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (2.4 + (i % 3) * 0.5),
			Position = from + Vector3.new(math.cos(a) * PAD_RADIUS, 0.3, math.sin(a) * PAD_RADIUS),
			-- Sky blue, not white: white puffs on the ground are where critters hide.
			Color = if i % 3 == 0 then WHITE else PUFF,
			Parent = model,
		})
	end
	-- The hoop, a fifth of the way along, square to the flight.
	local t = seconds * 0.2
	local center = from + Vector3.new(0, STAND, 0) + velocity * t - Vector3.new(0, Workspace.Gravity * t * t / 2, 0)
	local heading = velocity - Vector3.new(0, Workspace.Gravity * t, 0)
	local hoop = CFrame.lookAt(center, center + heading)
	for i = 1, 12 do
		local a = i / 12 * 2 * math.pi
		part({
			Name = "Hoop",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.1,
			Position = (hoop * CFrame.new(math.cos(a) * 6, math.sin(a) * 6, 0)).Position,
			Color = GOLD,
			Material = Enum.Material.Neon,
			Parent = model,
		})
	end
	model.PrimaryPart = pad

	local flat = (target - from) * Vector3.new(1, 0, 1)
	local low = math.min(from.Y, target.Y) - 4
	local high = from.Y + STAND + up * up / (2 * Workspace.Gravity) + 8
	local mid = Vector3.new((from.X + target.X) / 2, (low + high) / 2, (from.Z + target.Z) / 2)
	local zone = part({
		Name = "RouteZone",
		Size = Vector3.new(16, high - low, flat.Magnitude + 16),
		CFrame = CFrame.lookAt(mid, mid + flat),
		Transparency = 1,
		Parent = model,
	})
	zone:SetAttribute("Layer", layer)
	CollectionService:AddTag(zone, "RouteZone")
	model.Parent = parent
	return pad
end

-- A golden feather: a curved plume of ellipsoids on a quill, round an invisible tagged middle.
local function goldenFeather(id: string, layer: number, ground: Vector3, parent: Instance)
	local model = Instance.new("Model")
	model.Name = id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = CFrame.new(ground + Vector3.new(0, 3.2, 0))
	local core = part({ Name = "Core", Size = Vector3.one, CFrame = base, Transparency = 1, Parent = model })
	core:SetAttribute("FeatherId", id)
	core:SetAttribute("Layer", layer)
	local tilt = base * CFrame.Angles(0, 0, math.rad(-18))
	for i, vane in { { -0.9, 1.0, 1.7 }, { 0.1, 1.35, 2.2 }, { 1.2, 1.0, 1.9 }, { 2.0, 0.55, 1.2 } } do
		local p = part({
			Name = "Vane" .. i,
			Size = Vector3.new(vane[2], vane[3], 0.3),
			CFrame = tilt * CFrame.new(0.12 * i * i * 0.4, vane[1], 0) * CFrame.Angles(0, 0, math.rad(-5 * i)),
			Color = if i % 2 == 0 then GOLD else Color3.fromRGB(255, 226, 120),
			Material = Enum.Material.Neon,
			Parent = model,
		})
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	part({
		Name = "Quill",
		Size = Vector3.new(0.16, 3.4, 0.36),
		CFrame = tilt * CFrame.new(0, -0.6, 0),
		Color = Color3.fromRGB(255, 250, 225),
		Parent = model,
	})
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 4
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.LightEmission = 0.8
	sparkle.Parent = core
	model.PrimaryPart = core
	model.Parent = parent
	CollectionService:AddTag(core, "GoldenFeather")
end

-- Builds one floor. Returns the problems found and how many clouds and feathers it placed.
function Playground.build(layer: number): ({ string }, number, number)
	local floor
	for _, candidate in PlaygroundConfig.Floors do
		if candidate.layer == layer then
			floor = candidate
		end
	end
	assert(floor, "no playground for layer " .. layer)
	local layout = (Layouts :: any)["Layer" .. layer]
	local origin = if floor.island then layout.islandCenters[floor.island] else Vector3.zero
	local top = origin.Y + floor.top

	local root = Workspace:FindFirstChild("Playground") or Instance.new("Folder")
	root.Name = "Playground"
	root.Parent = Workspace
	local old = root:FindFirstChild("Layer" .. layer)
	if old then
		old:Destroy()
	end
	local out = Instance.new("Folder")
	out.Name = "Layer" .. layer
	out.Parent = root
	local clouds, feathers = Instance.new("Folder"), Instance.new("Folder")
	clouds.Name = "BounceClouds"
	feathers.Name = "GoldenFeathers"
	clouds.Parent = out
	feathers.Parent = out
	local ignore = { root }
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	overlap.FilterDescendantsInstances = ignore

	local problems: { string } = {}
	local avoid: { { at: Vector3, gap: number } } = {}
	for _, tag in { "HideSpot", "DepositBox", "StrayNook", "Checkpoint" } do
		for _, thing in CollectionService:GetTagged(tag) do
			if thing:IsA("BasePart") and thing:GetAttribute("Layer") == layer then
				table.insert(avoid, { at = thing.Position, gap = if tag == "HideSpot" then 15 else 12 })
			end
		end
	end
	local function near(point, radius: number, reach: number, offset: Vector3?, avoiding): Vector3?
		local shift = offset or Vector3.zero
		return findSpot(
			origin.X + point[1] + shift.X,
			origin.Z + point[2] + shift.Z,
			top + (point.y or 0),
			point.slack or 6,
			radius,
			reach,
			avoiding
		)
	end

	local cloudCount = 0
	for _, route in floor.hops do
		-- First every cloud, then the landings between them.
		local spots: { Vector3 | false } = {}
		for i, point in route.points do
			local last = i == #route.points
			local spot = near(point, if last then 2.5 else PAD_RADIUS, 24, nil, avoid)
			spots[i] = spot or false
			if spot then
				table.insert(avoid, { at = spot, gap = 9 })
			else
				table.insert(problems, string.format("%s: no ground for cloud %d", route.title, i))
			end
		end
		for i = 1, #spots - 1 do
			local from, to = spots[i], spots[i + 1]
			if not from or not to then
				continue
			end
			local target: Vector3? = to
			if i + 1 < #spots then
				local back = ((from - to) * Vector3.new(1, 0, 1)).Unit * LAND_BESIDE
				local point = route.points[i + 1]
				local at = {
					to.X - origin.X,
					to.Z - origin.Z,
					y = point.y,
					slack = point.slack,
				}
				target = near(at, 2, 8, back, { { at = to, gap = PAD_RADIUS + 3 } })
			end
			local name = string.format("%s%02d", string.gsub(route.title, " ", ""), i)
			local pad = target and bounceCloud(name, from, target, layer, clouds)
			if pad then
				cloudCount += 1
				if i == 1 then
					sign(pad, "BOUNCE: " .. route.title)
				end
			else
				table.insert(problems, string.format("%s: no clear hop from cloud %d", route.title, i))
			end
		end
	end

	local featherCount = 0
	for _, point in floor.feathers do
		local spot: Vector3?
		if point.cave then
			-- Inside layer 2's hidden cave, on its floor.
			local c = layout.cave.centre
			spot = findSpot(c.X, c.Z, top, 6, 1, 8, {})
		else
			spot = near(point, 1, 20, nil, avoid)
		end
		if spot then
			goldenFeather(point.id, layer, spot, feathers)
			featherCount += 1
		else
			table.insert(problems, "no ground for feather " .. point.id)
		end
	end
	return problems, cloudCount, featherCount
end

return Playground
