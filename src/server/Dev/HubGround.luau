--[[
	HubGround: the floor at hub level. A solid round ground disc round the spawn (Config.HubGround
	.Radius), and outside it a puffy cloud floor, plus an invisible wall at the cloud edge.

	- The old Baseplate stays (other code expects a part called Baseplate) but becomes the cloud
	  floor: white, smooth, its top just under the ground disc's.
	- Workspace.HubGround: Ground (the disc, a soft meadow green), Decor (paths and props, HubDecor),
	  CloudWall (invisible,
	  collides, no queries, so the camera and clicks pass through it), CloudEdge (small puffs along
	  the rim), CloudField (bigger puffs out to the Baseplate's edge).
	- Puffs don't collide (the floor under them does), cast no shadow and can't be queried or
	  touched, so they cost little beyond drawing. The layer-1 cloud sea (IslandBuilder) already
	  covers its own rectangle under the islands, so the field leaves that out.

	Rebuild from the command bar: require(game.ServerScriptService.Server.Dev.HubGround).build()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local HubDecor = require(script.Parent.HubDecor)

local HubGround = {}

local COLORS = {
	ground = Color3.fromRGB(126, 190, 100),
	cloud = Color3.fromRGB(248, 250, 255),
	cloudShade = Color3.fromRGB(232, 238, 250),
}

-- The Baseplate's old size: the cloud field reaches out to its edges.
local HALF_EXTENT = 1024

local rng: Random = Random.new(20261211)

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent
	return p
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- A soft cloud puff: no collision, queries, touches or shadow.
local function puff(x: number, z: number, diameter: number, rise: number, floorTop: number, parent: Instance)
	part({
		Name = "Puff",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * diameter,
		Position = Vector3.new(x, floorTop - diameter / 2 + rise, z),
		Color = if rng:NextNumber() < 0.3 then COLORS.cloudShade else COLORS.cloud,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- The layer-1 cloud sea's rectangle (its own puffs and floor are there already).
local function seaRect(): (Vector3?, Vector3?)
	for _, cloud in Layouts.Layer1.catchClouds do
		if cloud.name == "CatchCloud_Sea" then
			return cloud.min, cloud.max
		end
	end
	return nil, nil
end

function HubGround.destroy()
	local existing = Workspace:FindFirstChild("HubGround")
	if existing then
		existing:Destroy()
	end
end

-- Builds (or rebuilds) Workspace.HubGround and turns the Baseplate into the cloud floor.
function HubGround.build()
	HubGround.destroy()
	rng = Random.new(20261211)
	local cfg = Config.HubGround
	local radius = cfg.Radius
	local cloudTop = cfg.CloudFloorTop

	local root = Instance.new("Folder")
	root.Name = "HubGround"

	-- The cloud floor: the Baseplate, white and smooth, its top just under the ground's.
	local base = Workspace:FindFirstChild("Baseplate") :: BasePart?
	if base then
		local texture = base:FindFirstChildOfClass("Texture")
		if texture then
			texture:Destroy()
		end
		base.Size = Vector3.new(HALF_EXTENT * 2, 16, HALF_EXTENT * 2)
		base.Position = Vector3.new(0, cloudTop - 8, 0)
		base.Material = Enum.Material.SmoothPlastic
		base.Color = COLORS.cloudShade
		base.CastShadow = false
	end

	-- The ground disc: a soft meadow, top at y = 0. Cylinders run along X, so it's turned upright.
	part({
		Name = "Ground",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(16, radius * 2, radius * 2),
		CFrame = CFrame.new(0, -8, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Grass,
		Color = COLORS.ground,
		Parent = root,
	})

	-- Paths, the plaza's paved ring and the props on the ground.
	HubDecor.build(root)

	-- The invisible wall at the cloud edge.
	local wall = folder("CloudWall", root)
	local segments = cfg.WallSegments
	local step = 2 * math.pi / segments
	local length = 2 * cfg.WallRadius * math.tan(step / 2) + 0.5
	-- Gaps where layer 1's hop lanes and Hill Slide come in (Layouts.Layer1.wallGaps).
	local gaps = Layouts.Layer1.wallGaps or {}
	for i = 0, segments - 1 do
		local angle = i * step
		local x, z = math.cos(angle) * cfg.WallRadius, math.sin(angle) * cfg.WallRadius
		local at = Vector3.new(x, cfg.WallHeight / 2, z)
		local open = false
		for _, gap in gaps do
			if math.sqrt((x - gap.x) ^ 2 + (z - gap.z) ^ 2) < gap.width / 2 + length / 2 then
				open = true
			end
		end
		if open then
			continue
		end
		part({
			Name = "Wall",
			Size = Vector3.new(length, cfg.WallHeight, 2),
			CFrame = CFrame.lookAt(at, Vector3.new(0, at.Y, 0)),
			Transparency = 1,
			CanCollide = true,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = wall,
		})
	end

	-- The rim: small puffs spilling a few studs onto the ground, then a row of medium ones.
	local edge = folder("CloudEdge", root)
	local function ring(r: number, spacing: number, minD: number, maxD: number, minRise: number, maxRise: number)
		local count = math.floor(2 * math.pi * r / spacing)
		for i = 0, count - 1 do
			local angle = (i + rng:NextNumber(-0.3, 0.3)) / count * 2 * math.pi
			local rr = r + rng:NextNumber(-2, 2)
			local floorTop = if rr < radius then 0 else cloudTop
			puff(
				math.cos(angle) * rr,
				math.sin(angle) * rr,
				rng:NextNumber(minD, maxD),
				rng:NextNumber(minRise, maxRise),
				floorTop,
				edge
			)
		end
	end
	ring(radius - 4, 6, 7, 11, 2.5, 4)
	ring(radius + 3, 7, 10, 15, 3.5, 6)
	ring(radius + 14, 12, 18, 26, 5, 8)

	-- The field: medium puffs close in, big rolling ones further out, to the Baseplate's edge.
	local field = folder("CloudField", root)
	local seaMin, seaMax = seaRect()
	local function inSea(x: number, z: number): boolean
		return seaMin ~= nil and seaMax ~= nil and x > seaMin.X and x < seaMax.X and z > seaMin.Z and z < seaMax.Z
	end
	local nearOuter = radius + 160
	local function scatter(spacing: number, keep: (number) -> boolean, minD, maxD, minRise, maxRise, wobble)
		local x = -HALF_EXTENT + spacing / 2
		while x < HALF_EXTENT do
			local z = -HALF_EXTENT + spacing / 2
			while z < HALF_EXTENT do
				local px = x + rng:NextNumber(-wobble, wobble) * spacing
				local pz = z + rng:NextNumber(-wobble, wobble) * spacing
				local r = math.sqrt(px * px + pz * pz)
				if keep(r) and not inSea(px, pz) then
					puff(px, pz, rng:NextNumber(minD, maxD), rng:NextNumber(minRise, maxRise), cloudTop, field)
				end
				z += spacing
			end
			x += spacing
		end
	end
	scatter(30, function(r)
		return r > radius + 24 and r <= nearOuter
	end, 30, 46, 6, 11, 0.4)
	scatter(64, function(r)
		return r > nearOuter
	end, 60, 120, 8, 20, 0.5)

	root.Parent = Workspace
	return root
end

return HubGround
