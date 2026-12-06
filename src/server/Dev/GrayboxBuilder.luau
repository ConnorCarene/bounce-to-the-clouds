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
	the last two jumps, and the safe path home runs back south to the plaza along x = 27. The fast drop
leaves the ledge eastward, four jumps down, then a lane south to the hub ground (x ~52).

Layer 2 (Kite Cliffs) is a mock-up for the Sky Spring work: a landing ledge and a plateau at
Config.World.Layers[2].baseY above the plaza, a fall-short cloud below them and a Home Cloud.

	Helper volumes for the carry/drop task (invisible, CanCollide/CanTouch/CanQuery off, tagged):
	  RouteZone  - covers the climb, the safe path and the air gaps between them, with headroom
	  CatchCloud - the ground region under layer 1: falling off the route ends up in here
	  CritterSpawn - spawn markers on the critter ledge
	  SafeZone   - the hub ground (plaza and nest ring) and the layer-2 plateau, where the drop rule
               doesn't apply
  SkySpring  - launch pads on the plaza (attribute TargetLayer)
  HomeCloud  - pads that ride you down to the plaza (attribute Layer; Shortfall = true on the
               fall-short cloud)
  LandingLedge - where a full Sky Spring launch lands (attribute Layer)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local GrayboxBuilder = {}

local LAYER_BASE = Config.World.Layers[1].baseY
local LAYER2 = Config.World.Layers[2]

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
	fast = Color3.fromRGB(240, 140, 60),
	safeArch = Color3.fromRGB(70, 190, 90),
	fastArch = Color3.fromRGB(245, 140, 40),
	lane = Color3.fromRGB(235, 180, 120),
	sky = Color3.fromRGB(150, 205, 235),
	homeCloud = Color3.fromRGB(255, 255, 255),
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

-- The fast drop: an optional way down off the critter ledge (design-plan.md §4 "Ways down"). Four
-- jumps DOWN, 4 studs each, over 6-stud gaps onto 4x4 pads (Standard band, docs/jump-measurements.md),
-- then an 8x8 exit pad. Pillars from the ground, like the climb. It heads east first so it stays more
-- than 15.5 studs from the safe path (x = 27, lips at 23.25 and 30.75) at every height where a fall
-- could cross between them.
GrayboxBuilder.FastDrop = {
	{ name = "Fast01", x = 39.5, z = -88, sx = 4, sz = 4, top = 14 },
	{ name = "Fast02", x = 49.5, z = -88, sx = 4, sz = 4, top = 10 },
	{ name = "Fast03", x = 49.5, z = -78, sx = 4, sz = 4, top = 6 },
	{ name = "Fast04_Exit", x = 52.5, z = -66, sx = 8, sz = 8, top = 2 },
}
-- From the exit pad, a lane on the ground runs south out of the catch cloud to the hub, then to the
-- plaza edge.
GrayboxBuilder.FastLane = {
	Vector3.new(52.5, 0, -62),
	Vector3.new(52.5, 0, -28),
	Vector3.new(27.5, 0, -15),
}

-- Layer 2 mock-up, relative to its base height. Landing ledge: where a full launch lands. Plateau:
-- the layer's first big pad. Home Cloud: the ride back down. The fall-short cloud sits below the
-- ledge, out of the launch's rising column (the pad is at x -18, z 0).
GrayboxBuilder.Layer2 = {
	ledge = { x = -18, z = -22, sx = 16, sz = 12 },
	plateau = { x = -8, z = -48, sx = 52, sz = 40 },
	homeCloud = { x = 12, z = -60, sx = 8, sz = 8 },
	shortfallCloud = { x = -18, z = -26, sx = 40, sz = 40 },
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
local function helperVolume(name, cframe, size, tag, color, parent, layerIndex)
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
	part:SetAttribute("Layer", layerIndex or 1)
	return part
end

-- A floating label over a part (graybox signage).
local function label(part, text, color, offset)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(220, 44)
	billboard.StudsOffset = offset or Vector3.new(0, 4, 0)
	billboard.MaxDistance = 400
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBlack
	textLabel.Text = text
	textLabel.TextColor3 = color
	textLabel.TextStrokeTransparency = 0.2
	textLabel.Parent = billboard
	billboard.Parent = part
	return billboard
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
	-- The layer-2 Sky Spring pad (SkySpringService launches from it). The plan puts one pad per layer
	-- in a ring on the plaza; this is the first, in the ring's first slot.
	local skySpring = makePart({
		Name = "SkySpring_Layer2",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(-18, LAYER_BASE + 0.5, 0),
		Color = COLORS.skySpring,
		Parent = hub,
	})
	skySpring:SetAttribute("TargetLayer", 2)
	skySpring:SetAttribute("BounceThreshold", LAYER2.bounce)
	CollectionService:AddTag(skySpring, "SkySpring")
	label(skySpring, string.format("%s · %s", LAYER2.name, "1,000"), Color3.fromRGB(220, 200, 255))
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

local function buildFastDrop(layer)
	local fast = folder("FastDrop", layer)
	for _, pad in GrayboxBuilder.FastDrop do
		local height = pad.top - LAYER_BASE
		local part = makePart({
			Name = pad.name,
			Size = Vector3.new(pad.sx, height, pad.sz),
			Position = Vector3.new(pad.x, LAYER_BASE + height / 2, pad.z),
			Color = COLORS.fast,
			Parent = fast,
		})
		part:SetAttribute("Top", pad.top)
	end
	-- The lane: a flat strip on the ground (walk-through, no collision), with a low curb on its
	-- west side so players don't wander back into the catch cloud.
	local lane = GrayboxBuilder.FastLane
	for index = 1, #lane - 1 do
		local a, b = lane[index], lane[index + 1]
		local frame = CFrame.lookAt((a + b) / 2, b)
		makePart({
			Name = "Lane" .. index,
			Size = Vector3.new(8, 0.1, (b - a).Magnitude),
			CFrame = frame + Vector3.new(0, LAYER_BASE + 0.05, 0),
			Color = COLORS.lane,
			CanCollide = false,
			CanQuery = false,
			Parent = fast,
		})
	end
	local exitPad = GrayboxBuilder.FastDrop[#GrayboxBuilder.FastDrop]
	makePart({
		Name = "Curb",
		Size = Vector3.new(0.5, 1, lane[2].Z - (exitPad.z - exitPad.sz / 2)),
		Position = Vector3.new(exitPad.x - 4.25, LAYER_BASE + 0.5, ((exitPad.z - exitPad.sz / 2) + lane[2].Z) / 2),
		Color = COLORS.lip,
		Parent = fast,
	})

	-- The choice at the critter ledge: a green arch over the safe path's start and an orange arch
	-- over the fast drop's first jump, each with an icon as well as a color. Walk-through.
	local ledge = GrayboxBuilder.Climb[#GrayboxBuilder.Climb]
	local arches = folder("RouteArches", layer)
	local function arch(name, color, text, a, b, labelHeight)
		local model = folder(name, arches)
		local height = 9
		for _, base in { a, b } do
			makePart({
				Name = "Post",
				Size = Vector3.new(0.6, height, 0.6),
				Position = base + Vector3.new(0, height / 2, 0),
				Color = color,
				CanCollide = false,
				Parent = model,
			})
		end
		local beam = makePart({
			Name = "Beam",
			Size = Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.6),
			CFrame = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, height, 0),
			Color = color,
			CanCollide = false,
			Parent = model,
		})
		-- Different label heights so the two signs never overlap on screen.
		label(beam, text, color, Vector3.new(0, labelHeight, 0))
	end
	local safeStart = GrayboxBuilder.SafePath.points[1]
	arch(
		"SafeArch",
		COLORS.safeArch,
		"🛡 SAFE PATH",
		Vector3.new(safeStart.X - 4, ledge.top, safeStart.Z),
		Vector3.new(safeStart.X + 4, ledge.top, safeStart.Z),
		2.5
	)
	local edgeX = ledge.x + ledge.sx / 2
	arch(
		"FastArch",
		COLORS.fastArch,
		"⚡ FAST DROP",
		Vector3.new(edgeX - 0.3, ledge.top, ledge.z - 3.5),
		Vector3.new(edgeX - 0.3, ledge.top, ledge.z + 3.5),
		6
	)
end

local function buildLayer2(root)
	local spec = GrayboxBuilder.Layer2
	local base = LAYER2.baseY
	local layer = folder("Layer2_KiteCliffs", root)
	layer:SetAttribute("Layer", 2)
	layer:SetAttribute("BaseY", base)

	local function pad(name, s, color, thickness, top)
		return makePart({
			Name = name,
			Size = Vector3.new(s.sx, thickness, s.sz),
			Position = Vector3.new(s.x, top - thickness / 2, s.z),
			Color = color,
			Parent = layer,
		})
	end
	local ledge = pad("LandingLedge", spec.ledge, COLORS.ledge, 4, base)
	ledge:SetAttribute("Layer", 2)
	CollectionService:AddTag(ledge, "LandingLedge")
	label(ledge, "Kite Cliffs", COLORS.sky, Vector3.new(0, 6, 0))
	pad("Plateau", spec.plateau, COLORS.climb, 4, base)

	local home = pad("HomeCloud", spec.homeCloud, COLORS.homeCloud, 0.6, base + 0.6)
	home.Material = Enum.Material.Neon
	home:SetAttribute("Layer", 2)
	CollectionService:AddTag(home, "HomeCloud")
	label(home, "☁ HOME", COLORS.sky)

	-- Below the threshold a launch peaks short of the ledge and settles onto this cloud, which then
	-- rides you home.
	local cloudTop = base - Config.SkySpring.ShortfallMax - Config.SkySpring.ShortfallCloudBelow
	local shortfall = pad("ShortfallCloud", spec.shortfallCloud, COLORS.cloud, 2, cloudTop)
	shortfall:SetAttribute("Layer", 2)
	shortfall:SetAttribute("Shortfall", true)
	CollectionService:AddTag(shortfall, "HomeCloud")

	-- The plateau and ledge are a landing area for now (no route on layer 2 yet): no drops there.
	local minX = math.min(spec.ledge.x - spec.ledge.sx / 2, spec.plateau.x - spec.plateau.sx / 2) - 2
	local maxX = math.max(spec.ledge.x + spec.ledge.sx / 2, spec.plateau.x + spec.plateau.sx / 2) + 2
	local minZ = math.min(spec.ledge.z - spec.ledge.sz / 2, spec.plateau.z - spec.plateau.sz / 2) - 2
	local maxZ = math.max(spec.ledge.z + spec.ledge.sz / 2, spec.plateau.z + spec.plateau.sz / 2) + 2
	local safeZones = folder("SafeZones", layer)
	helperVolume(
		"SafeZone_Layer2Landing",
		CFrame.new((minX + maxX) / 2, base + 8, (minZ + maxZ) / 2),
		Vector3.new(maxX - minX, 24, maxZ - minZ),
		"SafeZone",
		COLORS.zone,
		safeZones,
		2
	)
	return layer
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

	-- Fast drop: one zone per jump (ledge to Fast01, then pad to pad), like the climb, and one for the
	-- exit pad and the lane out of the catch cloud.
	local fastPads = { climb[#climb] }
	for _, pad in GrayboxBuilder.FastDrop do
		table.insert(fastPads, pad)
	end
	for index = 1, #fastPads - 1 do
		local a, b = padBounds(fastPads[index]), padBounds(fastPads[index + 1])
		local minX, maxX = math.min(a.minX, b.minX), math.max(a.maxX, b.maxX)
		local minZ, maxZ = math.min(a.minZ, b.minZ), math.max(a.maxZ, b.maxZ)
		local minY = math.min(fastPads[index].top, fastPads[index + 1].top) - ROUTE_FLOOR_MARGIN
		local maxY = math.max(fastPads[index].top, fastPads[index + 1].top) + ROUTE_HEADROOM
		helperVolume(
			string.format("RouteZone_Fast%02d", index),
			CFrame.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2),
			Vector3.new(maxX - minX, maxY - minY, maxZ - minZ),
			"RouteZone",
			COLORS.zone,
			routeZones
		)
	end
	local exitPad = GrayboxBuilder.FastDrop[#GrayboxBuilder.FastDrop]
	local laneEnd = GrayboxBuilder.FastLane[2]
	local exitMinZ = exitPad.z - exitPad.sz / 2
	helperVolume(
		"RouteZone_FastExit",
		CFrame.new(exitPad.x, LAYER_BASE + 5, (exitMinZ + laneEnd.Z) / 2),
		Vector3.new(exitPad.sx + 2, 16, laneEnd.Z - exitMinZ),
		"RouteZone",
		COLORS.zone,
		routeZones
	)

	-- Catch clouds: the ground under layer 1, where falls off a route end up. Their tops are below the
	-- root height of a character standing on the start pad (1 + ~3.4), but above one standing on the
	-- ground (~3.4).
	-- A: the climb, ledge and safe path, plus ~13 studs around them (a running jump off the ledge
	--    lands about 10 studs out).
	-- B: the fast drop's first three pads, plus ~13 studs east of them. It stops at the exit pad's
	--    north edge: the exit pad (top 2) and the lane south of it are ordinary hub ground.
	local function catchCloud(name, catchMin, catchMax)
		helperVolume(
			name,
			CFrame.new((catchMin + catchMax) / 2),
			catchMax - catchMin,
			"CatchCloud",
			COLORS.catch,
			catchClouds
		)
		-- A visible soft-cloud floor so players can see where falls land.
		makePart({
			Name = name .. "Floor",
			Size = Vector3.new(catchMax.X - catchMin.X, 0.3, catchMax.Z - catchMin.Z),
			Position = Vector3.new((catchMin.X + catchMax.X) / 2, LAYER_BASE + 0.15, (catchMin.Z + catchMax.Z) / 2),
			Color = COLORS.cloud,
			Parent = catchClouds,
		})
	end
	catchCloud("CatchCloud_Layer1", Vector3.new(-26, LAYER_BASE - 6, -112), Vector3.new(44, LAYER_BASE + 3.8, -30))
	catchCloud(
		"CatchCloud_FastDrop",
		Vector3.new(44, LAYER_BASE - 6, -112),
		Vector3.new(68, LAYER_BASE + 3.8, exitMinZ)
	)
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
	buildFastDrop(layer)
	buildHelpers(layer)
	buildLayer2(root)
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

-- Standard band (docs/jump-measurements.md), for the fast drop's jumps down: gaps 5-7, landings at
-- least 4x4. Also measures how far each fast-drop pad is from the safe path's nearest lip, and the
-- safe path's height there, so the route separation can be checked (14.5 for a 5-stud drop, ~15.5
-- for 10).
GrayboxBuilder.StandardBand = { minGap = 5, maxGap = 7, minLanding = 4 }

function GrayboxBuilder.auditFastDrop()
	local layer = Workspace:FindFirstChild("Graybox")
	layer = layer and layer:FindFirstChild("Layer1_MeadowHills")
	assert(layer, "Workspace.Graybox is not built")
	local parts = { layer.Climb:FindFirstChild(GrayboxBuilder.Climb[#GrayboxBuilder.Climb].name) }
	for _, pad in GrayboxBuilder.FastDrop do
		table.insert(parts, layer.FastDrop:FindFirstChild(pad.name))
	end
	local band = GrayboxBuilder.StandardBand
	local lipEastX = GrayboxBuilder.SafePath.points[1].X + GrayboxBuilder.SafePath.width / 2 + 0.5
	local points = GrayboxBuilder.SafePath.points
	local function pathHeightAt(z)
		if z <= points[1].Z then
			return nil -- north of the safe path's start (the ledge itself)
		end
		for index = 1, #points - 1 do
			local a, b = points[index], points[index + 1]
			if z <= b.Z then
				return a.Y + (b.Y - a.Y) * (z - a.Z) / (b.Z - a.Z)
			end
		end
		return 0
	end
	local jumps, allOk = {}, true
	for index = 1, #parts - 1 do
		local a, b = parts[index], parts[index + 1]
		local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
		local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
		local gap = math.max(bMin.X - aMax.X, aMin.X - bMax.X, bMin.Z - aMax.Z, aMin.Z - bMax.Z)
		local drop = aMax.Y - bMax.Y
		local landing = math.min(b.Size.X, b.Size.Z)
		local ok = gap >= band.minGap and gap <= band.maxGap and landing >= band.minLanding and drop >= 0
		-- Separation from the safe path: the nearest point of the pad to the east lip, where the path
		-- exists alongside it.
		local separation = bMin.X - lipEastX
		local pathY = pathHeightAt(math.clamp(b.Position.Z, bMin.Z, bMax.Z))
		allOk = allOk and ok
		table.insert(jumps, {
			to = b.Name,
			gap = gap,
			drop = drop,
			landing = landing,
			ok = ok,
			separation = separation,
			safePathHeightAlongside = pathY,
		})
	end
	return jumps, allOk
end

return GrayboxBuilder
