--[[
	GrayboxBuilder: builds the week-1 graybox (ground hub + layer 1 "Meadow Hills") as plain anchored
	parts in Workspace.Graybox. Studio-only developer tool; the geometry it makes is owned by the place
	(Studio), not by Rojo, so run it once in Edit mode and save the place.

	Run from the Studio command bar (Edit mode):
		require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()
	It replaces any existing Workspace.Graybox. GrayboxBuilder.audit() measures every jump on the climb
	from the built parts and checks it against the Safe band (docs/jump-measurements.md).

	Coordinates: studs. The Baseplate's top is y = 0 and the template SpawnLocation at the origin is the
	shared spawn (in the middle of the plaza). The climb runs north (-Z) from the plaza, turns east for
	the last two jumps, and the safe path home runs back south to the plaza along x = 27.

	Helper volumes for the carry/drop task (invisible, CanCollide/CanTouch/CanQuery off, tagged):
	  RouteZone  - covers the climb, the safe path and the air gaps between them, with headroom
	  CatchCloud - the ground region under layer 1: falling off the route ends up in here
	  CritterSpawn - spawn markers on the critter ledge
	  SafeZone   - the hub ground (plaza and nest ring), where the drop rule doesn't apply
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local GrayboxBuilder = {}

local LAYER_BASE = Config.World.Layers[1].baseY

-- Headroom for route zones: standing root height (~3.4) + jump apex (7.2) + 3 studs, rounded up.
local ROUTE_HEADROOM = 14
local ROUTE_FLOOR_MARGIN = 3

-- Nest plots sit on a ring this far from the plaza center, clear of layer 1's catch cloud (which
-- reaches z = -112).
local NEST_RING_RADIUS = 150

local COLORS = {
	plaza = Color3.fromRGB(200, 200, 205),
	nest = Color3.fromRGB(196, 160, 112),
	nestBox = Color3.fromRGB(120, 84, 52),
	springboard = Color3.fromRGB(245, 150, 60),
	skySpring = Color3.fromRGB(150, 110, 220),
	column = Color3.fromRGB(170, 200, 255),
	start = Color3.fromRGB(150, 205, 120),
	climb = Color3.fromRGB(110, 185, 90),
	twist = Color3.fromRGB(235, 205, 80),
	ledge = Color3.fromRGB(170, 225, 140),
	path = Color3.fromRGB(215, 190, 140),
	lip = Color3.fromRGB(150, 125, 90),
	cloud = Color3.fromRGB(245, 248, 255),
	critter = Color3.fromRGB(255, 230, 90),
	zone = Color3.fromRGB(80, 160, 255),
	catch = Color3.fromRGB(255, 90, 90),
}

-- The climb, in order. Each pad is a pillar from the ground up to `top`.
-- x, z are the pad center; sx, sz the footprint. Gaps/rises are measured by audit(), not trusted here.
GrayboxBuilder.Climb = {
	{ name = "Climb00_Start", x = 0, z = -42, sx = 12, sz = 12, top = 1, color = "start" },
	{ name = "Climb01", x = 0, z = -54, sx = 8, sz = 8, top = 3, color = "climb" },
	{ name = "Climb02", x = 0, z = -65, sx = 8, sz = 8, top = 6, color = "climb" },
	{ name = "Climb03", x = 0, z = -76, sx = 8, sz = 8, top = 9, color = "climb" },
	{ name = "Climb04", x = 0, z = -88, sx = 8, sz = 8, top = 11, color = "climb" },
	-- The twist (~70%): the route turns east and takes its biggest rise onto a smaller pad.
	{ name = "Climb05_Twist", x = 10.5, z = -88, sx = 6, sz = 6, top = 15, color = "twist" },
	{ name = "Climb06_CritterLedge", x = 23.5, z = -88, sx = 16, sz = 12, top = 18, color = "ledge" },
}

-- The safe path home: ramps and a rest landing, each segment from one top point to the next.
-- Points are the centerline of the walking surface.
GrayboxBuilder.SafePath = {
	width = 6,
	lipHeight = 1,
	points = {
		Vector3.new(27, 18, -82), -- south edge of the critter ledge
		Vector3.new(27, 9, -52), -- rest landing (north edge)
		Vector3.new(27, 9, -42), -- rest landing (south edge)
		Vector3.new(27, 0, -12), -- ground, at the plaza's edge
	},
}

local function makePart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		part[key] = value
	end
	return part
end

local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- An invisible helper volume that physics and raycasts ignore.
local function helperVolume(name, cframe, size, tag, color, parent)
	local part = makePart({
		Name = name,
		CFrame = cframe,
		Size = size,
		Color = color,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	CollectionService:AddTag(part, tag)
	part:SetAttribute("Layer", 1)
	return part
end

-- Axis-aligned bounds of a climb pad's top surface.
local function padBounds(pad)
	return {
		minX = pad.x - pad.sx / 2,
		maxX = pad.x + pad.sx / 2,
		minZ = pad.z - pad.sz / 2,
		maxZ = pad.z + pad.sz / 2,
	}
end

local function buildHub(parent)
	local hub = folder("Hub", parent)

	-- Springboard plaza: a round pad around the shared spawn.
	makePart({
		Name = "Plaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 60, 60),
		CFrame = CFrame.new(0, LAYER_BASE + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.plaza,
		Parent = hub,
	})
	makePart({
		Name = "Springboard",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(18, LAYER_BASE + 0.5, 0),
		Color = COLORS.springboard,
		Parent = hub,
	})
	-- Placeholder only: the Sky Spring that will launch players to layer 2 (no logic yet).
	local skySpring = makePart({
		Name = "SkySpring_Layer2",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(-18, LAYER_BASE + 0.5, 0),
		Color = COLORS.skySpring,
		Parent = hub,
	})
	skySpring:SetAttribute("TargetLayer", 2)
	-- The footprint of the shared sky column above the plaza (visual marker, no collision).
	makePart({
		Name = "SkyColumnBase",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(80, 60, 60),
		CFrame = CFrame.new(0, LAYER_BASE + 40, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.column,
		Transparency = 0.85,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = hub,
	})

	-- Hub SafeZone: the ground around the plaza and the nest ring, where the drop rule doesn't apply.
	-- From 6 below the ground to 14 above it, so jumping on the hub stays inside.
	local safeZones = folder("SafeZones", hub)
	local safe = makePart({
		Name = "SafeZone_Hub",
		Size = Vector3.new(2 * NEST_RING_RADIUS + 40, 20, 2 * NEST_RING_RADIUS + 40),
		Position = Vector3.new(0, LAYER_BASE + 4, 0),
		Color = COLORS.zone,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = safeZones,
	})
	CollectionService:AddTag(safe, "SafeZone")

	-- Ring of 12 nest plots. Plot 1 is due north; they go clockwise seen from above.
	local nests = folder("NestPlots", hub)
	for index = 1, 12 do
		local angle = math.rad((index - 1) * 30)
		local position =
			Vector3.new(NEST_RING_RADIUS * math.sin(angle), LAYER_BASE, -NEST_RING_RADIUS * math.cos(angle))
		local facing = CFrame.lookAt(position, Vector3.new(0, LAYER_BASE, 0))
		local plot = makePart({
			Name = string.format("Nest%02d", index),
			Size = Vector3.new(20, 0.4, 20),
			CFrame = facing + Vector3.new(0, 0.2, 0),
			Color = COLORS.nest,
			Parent = nests,
		})
		plot:SetAttribute("PlotIndex", index)
		makePart({
			Name = "NestBox",
			Size = Vector3.new(6, 2, 6),
			CFrame = facing * CFrame.new(0, 1, -4),
			Color = COLORS.nestBox,
			Parent = plot,
		})
	end
end

local function buildClimb(layer)
	local climb = folder("Climb", layer)
	for _, pad in GrayboxBuilder.Climb do
		local height = pad.top - LAYER_BASE
		local part = makePart({
			Name = pad.name,
			Size = Vector3.new(pad.sx, height, pad.sz),
			Position = Vector3.new(pad.x, LAYER_BASE + height / 2, pad.z),
			Color = COLORS[pad.color],
			Parent = climb,
		})
		part:SetAttribute("Top", pad.top)
	end

	-- Critter spawn markers on the ledge (2-3 per the brief; 3 here).
	local spawns = folder("CritterSpawns", layer)
	local ledge = GrayboxBuilder.Climb[#GrayboxBuilder.Climb]
	for index, offset in { Vector3.new(-4, 0, 3), Vector3.new(1, 0, -3), Vector3.new(5, 0, 3) } do
		local marker = makePart({
			Name = string.format("CritterSpawn%d", index),
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2, 2, 2),
			Position = Vector3.new(ledge.x, ledge.top + 1.5, ledge.z) + offset,
			Color = COLORS.critter,
			Transparency = 0.3,
			CanCollide = false,
			CanTouch = false,
			CastShadow = false,
			Parent = spawns,
		})
		marker:SetAttribute("Layer", 1)
		marker:SetAttribute("Species", "Puff")
		CollectionService:AddTag(marker, "CritterSpawn")
	end
end

local function buildSafePath(layer)
	local path = folder("SafePath", layer)
	local spec = GrayboxBuilder.SafePath
	local points = spec.points
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local length = (b - a).Magnitude
		local frame = CFrame.lookAt((a + b) / 2, b)
		local isRamp = math.abs(b.Y - a.Y) > 0.01
		local segment = makePart({
			Name = string.format("%s%d", if isRamp then "Ramp" else "Landing", index),
			Size = Vector3.new(spec.width, 1, length),
			CFrame = frame * CFrame.new(0, -0.5, 0),
			Color = COLORS.path,
			Parent = path,
		})
		local run = ((b - a) * Vector3.new(1, 0, 1)).Magnitude
		segment:SetAttribute("SlopeDegrees", math.deg(math.atan2(math.abs(b.Y - a.Y), run)))
		-- Low lips on both sides.
		for _, side in { -1, 1 } do
			makePart({
				Name = "Lip",
				Size = Vector3.new(0.5, spec.lipHeight, length),
				CFrame = frame * CFrame.new(side * (spec.width / 2 + 0.25), spec.lipHeight / 2, 0),
				Color = COLORS.lip,
				Parent = segment,
			})
		end
	end
	-- Supports under the rest landing, so it reads as a solid structure.
	local landingTop = points[2].Y
	makePart({
		Name = "LandingSupport",
		Size = Vector3.new(spec.width, landingTop - LAYER_BASE - 1, (points[3] - points[2]).Magnitude),
		Position = Vector3.new(
			points[2].X,
			LAYER_BASE + (landingTop - LAYER_BASE - 1) / 2,
			(points[2].Z + points[3].Z) / 2
		),
		Color = COLORS.lip,
		Parent = path,
	})
end

local function buildHelpers(layer)
	local routeZones = folder("RouteZones", layer)
	local catchClouds = folder("CatchClouds", layer)

	-- Climb: one zone per jump, covering both pads and the gap between them.
	local climb = GrayboxBuilder.Climb
	for index = 1, #climb - 1 do
		local a, b = padBounds(climb[index]), padBounds(climb[index + 1])
		local minX, maxX = math.min(a.minX, b.minX), math.max(a.maxX, b.maxX)
		local minZ, maxZ = math.min(a.minZ, b.minZ), math.max(a.maxZ, b.maxZ)
		local minY = math.min(climb[index].top, climb[index + 1].top) - ROUTE_FLOOR_MARGIN
		local maxY = math.max(climb[index].top, climb[index + 1].top) + ROUTE_HEADROOM
		helperVolume(
			string.format("RouteZone_Climb%02d", index),
			CFrame.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2),
			Vector3.new(maxX - minX, maxY - minY, maxZ - minZ),
			"RouteZone",
			COLORS.zone,
			routeZones
		)
	end
	local ledge = climb[#climb]
	helperVolume(
		"RouteZone_CritterLedge",
		CFrame.new(ledge.x, ledge.top + (ROUTE_HEADROOM - ROUTE_FLOOR_MARGIN) / 2, ledge.z),
		Vector3.new(ledge.sx, ROUTE_HEADROOM + ROUTE_FLOOR_MARGIN, ledge.sz),
		"RouteZone",
		COLORS.zone,
		routeZones
	)

	-- Safe path: one zone per segment, following its slope, 1 stud wider than the lips.
	local points = GrayboxBuilder.SafePath.points
	local width = GrayboxBuilder.SafePath.width + 2
	local pathHeadroom = 10
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local frame = CFrame.lookAt((a + b) / 2, b)
		helperVolume(
			string.format("RouteZone_SafePath%d", index),
			frame * CFrame.new(0, (pathHeadroom - ROUTE_FLOOR_MARGIN) / 2, 0),
			Vector3.new(width, pathHeadroom + ROUTE_FLOOR_MARGIN, (b - a).Magnitude + 2),
			"RouteZone",
			COLORS.zone,
			routeZones
		)
	end

	-- Catch cloud: the ground under layer 1 (climb, ledge, ramps) plus ~14 studs around it, since a
	-- running jump off the ledge lands about 10 studs out. Its top is below the root height of a
	-- character standing on the start pad (1 + ~3.4), but above one standing on the ground (~3.4).
	local catchMin = Vector3.new(-26, LAYER_BASE - 6, -112)
	local catchMax = Vector3.new(54, LAYER_BASE + 3.8, -30)
	helperVolume(
		"CatchCloud_Layer1",
		CFrame.new((catchMin + catchMax) / 2),
		catchMax - catchMin,
		"CatchCloud",
		COLORS.catch,
		catchClouds
	)
	-- A visible soft-cloud floor so players can see where falls land.
	makePart({
		Name = "CatchCloudFloor",
		Size = Vector3.new(catchMax.X - catchMin.X, 0.3, catchMax.Z - catchMin.Z),
		Position = Vector3.new((catchMin.X + catchMax.X) / 2, LAYER_BASE + 0.15, (catchMin.Z + catchMax.Z) / 2),
		Color = COLORS.cloud,
		Parent = catchClouds,
	})
end

function GrayboxBuilder.destroy()
	local existing = Workspace:FindFirstChild("Graybox")
	if existing then
		existing:Destroy()
	end
end

-- Builds (or rebuilds) Workspace.Graybox and returns it.
function GrayboxBuilder.build()
	GrayboxBuilder.destroy()
	local root = Instance.new("Folder")
	root.Name = "Graybox"
	buildHub(root)
	local layer = folder("Layer1_MeadowHills", root)
	layer:SetAttribute("Layer", 1)
	layer:SetAttribute("BaseY", LAYER_BASE)
	buildClimb(layer)
	buildSafePath(layer)
	buildHelpers(layer)
	root.Parent = Workspace
	return root
end

-- Safe band from docs/jump-measurements.md, as the brief tightens it for layer 1:
-- flat gaps 2-4, rises at most 4, landings at least 5x5.
GrayboxBuilder.SafeBand = { minGap = 2, maxGap = 4, maxRise = 4, minLanding = 5 }

-- Measures every jump on the climb from the built parts. Returns a list of jumps and whether all
-- are inside the Safe band.
function GrayboxBuilder.audit()
	local climbFolder = Workspace:FindFirstChild("Graybox")
	climbFolder = climbFolder and climbFolder:FindFirstChild("Layer1_MeadowHills")
	climbFolder = climbFolder and climbFolder:FindFirstChild("Climb")
	assert(climbFolder, "Workspace.Graybox is not built")
	local parts = {}
	for _, pad in GrayboxBuilder.Climb do
		table.insert(parts, climbFolder:FindFirstChild(pad.name))
	end
	local band = GrayboxBuilder.SafeBand
	local jumps, allSafe = {}, true
	for index = 1, #parts - 1 do
		local a, b = parts[index], parts[index + 1]
		local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
		local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
		local gapX = math.max(bMin.X - aMax.X, aMin.X - bMax.X)
		local gapZ = math.max(bMin.Z - aMax.Z, aMin.Z - bMax.Z)
		local gap = math.max(gapX, gapZ)
		local rise = bMax.Y - aMax.Y
		local landing = math.min(b.Size.X, b.Size.Z)
		local safe = gap >= band.minGap and gap <= band.maxGap and rise <= band.maxRise and landing >= band.minLanding
		allSafe = allSafe and safe
		table.insert(jumps, { from = a.Name, to = b.Name, gap = gap, rise = rise, landing = landing, safe = safe })
	end
	return jumps, allSafe
end

return GrayboxBuilder
