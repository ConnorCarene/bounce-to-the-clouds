--[[
	GrayboxBuilder: builds the graybox (ground hub, layer 1 "Meadow Hills", layer 2 "Kite Cliffs") as
	plain anchored parts in Workspace.Graybox, from the layout data in ReplicatedStorage.Shared.Layouts.
	Studio-only developer tool. The geometry it makes is owned by the place (Studio), not by Rojo, so
	run it once in Edit mode and save the place.

	Run from the Studio command bar (Edit mode):
		require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()
	It replaces any existing Workspace.Graybox. GrayboxBuilder.audit(layerIndex) measures every jump
	on a layer's climb from the built parts against the Safe band, and auditFastDrop(layerIndex) the
	fast drop against the Standard band plus its distance from the safe path
	(docs/jump-measurements.md).

	Coordinates: studs. The Baseplate's top is y = 0, and the template SpawnLocation at the origin is in
	the middle of the plaza. Layer 1 is on the ground north of the plaza. Layer 2 floats at
	Config.World.Layers[2].baseY above it, reached with the Sky Spring.

	Tags (helper volumes are invisible, with CanCollide/CanTouch/CanQuery off):
	  RouteZone    - the climbs, the safe paths, the fast drops and the air gaps between pads
	  CatchCloud   - where falls off a layer end up (drops a carried critter)
	  SafeZone     - the hub ground, and layer 2's landing ledge, bridge and Home deck
	  CritterSpawn - critter spawn markers (attributes Layer, Species; SkillLedge on the skill ledge)
	  SkySpring    - launch pads on the plaza (attribute TargetLayer)
	  LandingLedge - where a full Sky Spring launch lands (attribute Layer)
	  HomeCloud    - pads that ride you down to the plaza (Shortfall = true on the fall-short cloud)
	  ReturnCloud  - the soft cloud floor under a sky layer: it carries you back up to the layer's
	                 landing ledge (attribute ReturnTo)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local GrayboxBuilder = {}

GrayboxBuilder.Layouts = Layouts

local HUB_BASE = Config.World.Layers[1].baseY
local LAYER2 = Config.World.Layers[2]

-- Headroom for route zones: standing root height (~3.4) + jump apex (7.2) + 3 studs, rounded up.
local ROUTE_HEADROOM = 14
local ROUTE_FLOOR_MARGIN = 3
local FLOAT_THICKNESS = 3

-- Nest plots sit on a ring this far from the plaza center, clear of layer 1's catch cloud.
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
	cliff = Color3.fromRGB(150, 160, 175),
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
	truss = Color3.fromRGB(120, 120, 130),
	deck = Color3.fromRGB(200, 225, 240),
}

-- Back-compat names used by older tools.
GrayboxBuilder.Climb = Layouts.Layer1.climb
GrayboxBuilder.SafePath = Layouts.Layer1.safePath
GrayboxBuilder.FastDrop = Layouts.Layer1.fastDrop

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
local function helperVolume(name, cframe, size, tag, parent, layerIndex)
	local part = makePart({
		Name = name,
		CFrame = cframe,
		Size = size,
		Color = if tag == "CatchCloud" then COLORS.catch else COLORS.zone,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	CollectionService:AddTag(part, tag)
	part:SetAttribute("Layer", layerIndex)
	return part
end

local function boxVolume(name, min, max, tag, parent, layerIndex)
	return helperVolume(name, CFrame.new((min + max) / 2), max - min, tag, parent, layerIndex)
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

local function padBounds(pad)
	return {
		minX = pad.x - pad.sx / 2,
		maxX = pad.x + pad.sx / 2,
		minZ = pad.z - pad.sz / 2,
		maxZ = pad.z + pad.sz / 2,
	}
end

-- A pad: a pillar from the layer's base (layer 1) or a floating slab (sky layers).
local function buildPad(pad, layout, parent, color)
	local bottom = pad.bottom or if layout.style == "pillar" then layout.base else pad.top - FLOAT_THICKNESS
	local height = pad.top - bottom
	local part = makePart({
		Name = pad.name,
		Size = Vector3.new(pad.sx, height, pad.sz),
		Position = Vector3.new(pad.x, bottom + height / 2, pad.z),
		Color = color or COLORS[pad.color or "climb"] or COLORS.climb,
		Parent = parent,
	})
	part:SetAttribute("Top", pad.top)
	return part
end

-- A route zone over one jump: both pads and the gap between them, from 3 below the lower top to 14
-- above the higher one.
local function jumpZone(name, a, b, parent, layerIndex)
	local ab, bb = padBounds(a), padBounds(b)
	local minX, maxX = math.min(ab.minX, bb.minX), math.max(ab.maxX, bb.maxX)
	local minZ, maxZ = math.min(ab.minZ, bb.minZ), math.max(ab.maxZ, bb.maxZ)
	local minY = math.min(a.top, b.top) - ROUTE_FLOOR_MARGIN
	local maxY = math.max(a.top, b.top) + ROUTE_HEADROOM
	return boxVolume(
		name,
		Vector3.new(minX, minY, minZ),
		Vector3.new(maxX, maxY, maxZ),
		"RouteZone",
		parent,
		layerIndex
	)
end

local function padZone(name, pad, parent, layerIndex)
	local b = padBounds(pad)
	return boxVolume(
		name,
		Vector3.new(b.minX, pad.top - ROUTE_FLOOR_MARGIN, b.minZ),
		Vector3.new(b.maxX, pad.top + ROUTE_HEADROOM, b.maxZ),
		"RouteZone",
		parent,
		layerIndex
	)
end

-- A path of ramps and landings through `spec.points` (centerline of the walking surface), `width`
-- wide, with low lips on both sides. At each corner, a square corner pad with lips on its two outer
-- sides; segment lips stop short of corners so the turn stays open. Optional supports to the ground.
local function buildPath(name, spec, layout, parent)
	local path = folder(name, parent)
	local points, width, lipHeight = spec.points, spec.width, spec.lipHeight
	local last = #points
	local function lip(cframe, length, partParent)
		makePart({
			Name = "Lip",
			Size = Vector3.new(0.5, lipHeight, length),
			CFrame = cframe,
			Color = COLORS.lip,
			Parent = partParent,
		})
	end
	for index = 1, last - 1 do
		local a, b = points[index], points[index + 1]
		local length = (b - a).Magnitude
		local frame = CFrame.lookAt((a + b) / 2, b)
		local isRamp = math.abs(b.Y - a.Y) > 0.01
		local segment = makePart({
			Name = string.format("%s%d", if isRamp then "Ramp" else "Landing", index),
			Size = Vector3.new(width, 1, length),
			CFrame = frame * CFrame.new(0, -0.5, 0),
			Color = COLORS.path,
			Parent = path,
		})
		local run = ((b - a) * Vector3.new(1, 0, 1)).Magnitude
		segment:SetAttribute("SlopeDegrees", math.deg(math.atan2(math.abs(b.Y - a.Y), run)))
		-- Lips stop half a width short of corners (interior points).
		local trimStart = if index > 1 then width / 2 + 0.5 else 0
		local trimEnd = if index + 1 < last then width / 2 + 0.5 else 0
		local lipLength = length - trimStart - trimEnd
		local lipCenter = (trimStart - trimEnd) / 2 -- along the segment, from its middle toward b
		for _, side in { -1, 1 } do
			-- CFrame.lookAt faces -Z toward b, so "toward b" is -Z in the segment's frame.
			lip(
				frame * CFrame.new(side * (width / 2 + 0.25), lipHeight / 2, -lipCenter),
				math.max(lipLength, 0.5),
				segment
			)
		end
	end
	-- Corner pads.
	for index = 2, last - 1 do
		local corner = points[index]
		local inDir = ((corner - points[index - 1]) * Vector3.new(1, 0, 1)).Unit
		local outDir = ((points[index + 1] - corner) * Vector3.new(1, 0, 1)).Unit
		if inDir:Dot(outDir) < 0.99 then
			local pad = makePart({
				Name = "Corner" .. index,
				Size = Vector3.new(width, 1, width),
				CFrame = CFrame.lookAt(corner, corner + outDir) * CFrame.new(0, -0.5, 0),
				Color = COLORS.path,
				Parent = path,
			})
			-- Outer sides: straight ahead (continuing inDir) and behind the outgoing direction.
			for _, normal in { inDir, -outDir } do
				local center = corner + normal * (width / 2 + 0.25) + Vector3.new(0, lipHeight / 2, 0)
				lip(CFrame.lookAt(center, center + normal:Cross(Vector3.yAxis)), width + 1, pad)
			end
		end
	end
	-- Supports from the ground under each point (layer 1), so the path reads as a solid structure.
	if layout.style == "pillar" then
		for index, point in points do
			local height = point.Y - layout.base - 1
			if height > 1 then
				makePart({
					Name = "Support" .. index,
					Size = Vector3.new(2, height, 2),
					Position = Vector3.new(point.X, layout.base + height / 2, point.Z),
					Color = COLORS.lip,
					Parent = path,
				})
			end
		end
	end
	return path
end

local function pathZones(prefix, spec, parent, layerIndex)
	local points = spec.points
	local width = spec.width + 2
	local pathHeadroom = 10
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local frame = CFrame.lookAt((a + b) / 2, b)
		-- Longer than the segment by half a width plus 1 at each end, so corners are covered.
		helperVolume(
			string.format("%s%d", prefix, index),
			frame * CFrame.new(0, (pathHeadroom - ROUTE_FLOOR_MARGIN) / 2, 0),
			Vector3.new(width, pathHeadroom + ROUTE_FLOOR_MARGIN, (b - a).Magnitude + spec.width + 2),
			"RouteZone",
			parent,
			layerIndex
		)
	end
end

-- A flat strip on the ground through `points` (walk-through, no collision): a guide line.
local function buildLane(name, points, parent)
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		makePart({
			Name = name .. index,
			Size = Vector3.new(8, 0.1, (b - a).Magnitude),
			CFrame = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, 0.05, 0),
			Color = COLORS.lane,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
end

-- The choice at the critter ledge: a green arch over the safe path's first step and an orange arch
-- over the fast drop's first jump, each with an icon as well as a color. Walk-through.
local function buildArches(layout, parent)
	local arches = folder("RouteArches", parent)
	local function arch(name, color, text, ends, labelHeight)
		local model = folder(name, arches)
		local height = 9
		local a, b = ends[1], ends[2]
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
	arch("SafeArch", COLORS.safeArch, "🛡 SAFE PATH", layout.safeArch, 2.5)
	arch("FastArch", COLORS.fastArch, "⚡ FAST DROP", layout.fastArch, 6)
end

local function spawnMarker(name, position, layout, parent)
	local marker = makePart({
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Position = position,
		Color = COLORS.critter,
		Transparency = 0.3,
		CanCollide = false,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	})
	marker:SetAttribute("Layer", layout.index)
	marker:SetAttribute("Species", layout.species)
	CollectionService:AddTag(marker, "CritterSpawn")
	return marker
end

local function buildHub(parent)
	local hub = folder("Hub", parent)

	-- Springboard plaza: a round pad around the shared spawn.
	makePart({
		Name = "Plaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 60, 60),
		CFrame = CFrame.new(0, HUB_BASE + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.plaza,
		Parent = hub,
	})
	makePart({
		Name = "Springboard",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(18, HUB_BASE + 0.5, 0),
		Color = COLORS.springboard,
		Parent = hub,
	})
	-- The layer-2 Sky Spring pad (SkySpringService launches from it). The plan puts one pad per layer
	-- in a ring on the plaza; this is the first, in the ring's first slot.
	local skySpring = makePart({
		Name = "SkySpring_Layer2",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(-18, HUB_BASE + 0.5, 0),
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
		CFrame = CFrame.new(0, HUB_BASE + 40, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.column,
		Transparency = 0.85,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = hub,
	})

	-- Hub SafeZone: the ground around the plaza and the nest ring, where the drop rule doesn't apply.
	-- From 6 below the ground to 14 above it, so jumping on the hub stays inside. It only counts for
	-- players standing on (or jumping from) the ground: MaxFloorY leaves out layer 1's pads and paths
	-- above it, which have their own route zones.
	local safeZones = folder("SafeZones", hub)
	local half = NEST_RING_RADIUS + 20
	local hubZone = boxVolume(
		"SafeZone_Hub",
		Vector3.new(-half, HUB_BASE - 6, -half),
		Vector3.new(half, HUB_BASE + 14, half),
		"SafeZone",
		safeZones,
		1
	)
	hubZone:SetAttribute("MaxFloorY", HUB_BASE + 4.5)

	-- Ring of 12 nest plots. Plot 1 is due north; they go clockwise seen from above.
	local nests = folder("NestPlots", hub)
	for index = 1, 12 do
		local angle = math.rad((index - 1) * 30)
		local position = Vector3.new(NEST_RING_RADIUS * math.sin(angle), HUB_BASE, -NEST_RING_RADIUS * math.cos(angle))
		local facing = CFrame.lookAt(position, Vector3.new(0, HUB_BASE, 0))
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

-- Climb, critter spawns, safe path, fast drop, arches and their route zones: the same for every layer.
local function buildRoutes(layout, layer)
	local index = layout.index
	local routeZones = folder("RouteZones", layer)

	local climb = folder("Climb", layer)
	for _, pad in layout.climb do
		buildPad(pad, layout, climb)
	end
	local ledge = layout.climb[#layout.climb]
	local spawns = folder("CritterSpawns", layer)
	for spawnIndex, offset in layout.spawnOffsets do
		spawnMarker(
			string.format("CritterSpawn%d", spawnIndex),
			Vector3.new(ledge.x, ledge.top + 1.5, ledge.z) + offset,
			layout,
			spawns
		)
	end

	buildPath("SafePath", layout.safePath, layout, layer)
	local fast = folder("FastDrop", layer)
	for _, pad in layout.fastDrop do
		buildPad(pad, layout, fast, COLORS.fast)
	end
	buildArches(layout, layer)

	-- Route zones: climb jumps, the critter ledge, the safe path and the fast drop's jumps.
	for i = 1, #layout.climb - 1 do
		jumpZone(string.format("RouteZone_Climb%02d", i), layout.climb[i], layout.climb[i + 1], routeZones, index)
	end
	padZone("RouteZone_CritterLedge", ledge, routeZones, index)
	pathZones("RouteZone_SafePath", layout.safePath, routeZones, index)
	local fastChain = { ledge }
	for _, pad in layout.fastDrop do
		table.insert(fastChain, pad)
	end
	for i = 1, #fastChain - 1 do
		jumpZone(string.format("RouteZone_Fast%02d", i), fastChain[i], fastChain[i + 1], routeZones, index)
	end
	return routeZones, fast
end

local function buildLayer1(root)
	local layout = Layouts.Layer1
	local layer = folder(layout.folder, root)
	layer:SetAttribute("Layer", layout.index)
	layer:SetAttribute("BaseY", layout.base)
	local _, fast = buildRoutes(layout, layer)
	buildLane("SafeLane", layout.safeLane, layer.SafePath)
	buildLane("FastLane", layout.fastLane, fast)

	-- Catch clouds: the CatchCloud volume plus a visible soft-cloud floor on the ground. Their tops
	-- are below the root height of a character standing on the start pad (1 + ~3.4), but above one
	-- standing on the ground (~3.4).
	local catchClouds = folder("CatchClouds", layer)
	for _, cloud in layout.catchClouds do
		boxVolume(cloud.name, cloud.min, cloud.max, "CatchCloud", catchClouds, layout.index)
		makePart({
			Name = cloud.name .. "Floor",
			Size = Vector3.new(cloud.max.X - cloud.min.X, 0.3, cloud.max.Z - cloud.min.Z),
			Position = Vector3.new(
				(cloud.min.X + cloud.max.X) / 2,
				layout.base + 0.15,
				(cloud.min.Z + cloud.max.Z) / 2
			),
			Color = COLORS.cloud,
			Parent = catchClouds,
		})
	end
	return layer
end

local function buildLayer2(root)
	local layout = Layouts.Layer2
	local base = layout.base
	local layer = folder(layout.folder, root)
	layer:SetAttribute("Layer", layout.index)
	layer:SetAttribute("BaseY", base)

	-- Landing ledge (Sky Spring), bridge, Home deck and Home Cloud.
	local landing = buildPad(layout.landing, layout, layer, COLORS.ledge)
	landing:SetAttribute("Layer", 2)
	CollectionService:AddTag(landing, "LandingLedge")
	label(landing, "Kite Cliffs", COLORS.sky, Vector3.new(0, 6, 0))
	buildPad(layout.bridge, layout, layer, COLORS.deck)
	local deck = buildPad(layout.deck, layout, layer, COLORS.deck)
	label(deck, "Home deck", COLORS.sky, Vector3.new(0, 9, 0))
	local home = buildPad(layout.homeCloud, layout, layer, COLORS.homeCloud)
	home.Size = Vector3.new(home.Size.X, 0.6, home.Size.Z)
	home.Position = Vector3.new(layout.homeCloud.x, layout.homeCloud.top - 0.3, layout.homeCloud.z)
	home.Material = Enum.Material.Neon
	home:SetAttribute("Layer", 2)
	CollectionService:AddTag(home, "HomeCloud")
	label(home, "☁ HOME", COLORS.sky)

	-- Below the threshold a launch peaks short of the ledge and settles onto this cloud, which then
	-- rides you home.
	local s = layout.shortfallCloud
	local cloudTop = base - Config.SkySpring.ShortfallMax - Config.SkySpring.ShortfallCloudBelow
	local shortfall = makePart({
		Name = "ShortfallCloud",
		Size = Vector3.new(s.sx, 2, s.sz),
		Position = Vector3.new(s.x, cloudTop - 1, s.z),
		Color = COLORS.cloud,
		Parent = layer,
	})
	shortfall:SetAttribute("Layer", 2)
	shortfall:SetAttribute("Shortfall", true)
	CollectionService:AddTag(shortfall, "HomeCloud")

	-- Climb, critter ledge, both ways down and their zones.
	local routeZones = buildRoutes(layout, layer)
	jumpZone("RouteZone_Climb00", layout.landing, layout.climb[1], routeZones, 2)

	-- The truss: on the TrussPad, against TrussTop's south face. Climbing it is in a route zone too.
	local t = layout.truss
	local truss = Instance.new("TrussPart")
	truss.Name = t.name
	truss.Anchored = true
	truss.Size = Vector3.new(2, t.top - t.bottom, 2)
	truss.Position = Vector3.new(t.x, (t.top + t.bottom) / 2, t.z)
	truss.Color = COLORS.truss
	truss.Parent = layer.Climb
	boxVolume(
		"RouteZone_Truss",
		Vector3.new(t.x - 4, t.bottom - ROUTE_FLOOR_MARGIN, t.z - 3),
		Vector3.new(t.x + 4, t.top + ROUTE_HEADROOM, t.z + 3),
		"RouteZone",
		routeZones,
		2
	)

	-- The optional skill ledge (Tight band) with its own spawn marker.
	local skill = layout.skillLedge
	buildPad(skill, layout, layer.Climb)
	local marker =
		spawnMarker("CritterSpawnSkill", Vector3.new(skill.x, skill.top + 1.5, skill.z), layout, layer.CritterSpawns)
	marker:SetAttribute("SkillLedge", true)
	marker.Color = Color3.fromRGB(255, 170, 230)
	label(marker, "★ skill", Color3.fromRGB(255, 170, 230), Vector3.new(0, 3, 0))
	jumpZone("RouteZone_Skill", layout.climb[#layout.climb], skill, routeZones, 2)

	-- The last fast-drop pad steps off onto the Home deck.
	local lastFast = layout.fastDrop[#layout.fastDrop]
	jumpZone("RouteZone_FastToDeck", lastFast, layout.deck, routeZones, 2)

	-- SafeZones: the landing ledge, the bridge and the Home deck (no drop rule there).
	local safeZones = folder("SafeZones", layer)
	local function safeOver(name, pads)
		local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
		for _, pad in pads do
			local b = padBounds(pad)
			minX, maxX = math.min(minX, b.minX), math.max(maxX, b.maxX)
			minZ, maxZ = math.min(minZ, b.minZ), math.max(maxZ, b.maxZ)
		end
		boxVolume(
			name,
			Vector3.new(minX - 1, base - 4, minZ),
			Vector3.new(maxX + 1, base + 16, maxZ + 1),
			"SafeZone",
			safeZones,
			2
		)
	end
	safeOver("SafeZone_Landing", { layout.landing })
	safeOver("SafeZone_HomeDeck", { layout.bridge, layout.deck })

	-- Catch clouds: the CatchCloud volume (drop rule) and, below it, a soft cloud floor that
	-- carries you back up to the landing ledge.
	local catchClouds = folder("CatchClouds", layer)
	local returnTo = Vector3.new(layout.landing.x, layout.landing.top, layout.landing.z)
	for _, cloud in layout.catchClouds do
		boxVolume(cloud.name, cloud.min, cloud.max, "CatchCloud", catchClouds, 2)
		local floor = makePart({
			Name = cloud.name .. "Floor",
			Size = Vector3.new(cloud.max.X - cloud.min.X, 2, cloud.max.Z - cloud.min.Z),
			Position = Vector3.new(
				(cloud.min.X + cloud.max.X) / 2,
				layout.returnCloudTop - 1,
				(cloud.min.Z + cloud.max.Z) / 2
			),
			Color = COLORS.cloud,
			Transparency = 0.2,
			Parent = catchClouds,
		})
		floor:SetAttribute("Layer", 2)
		floor:SetAttribute("ReturnTo", returnTo)
		CollectionService:AddTag(floor, "ReturnCloud")
	end
	return layer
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
	buildLayer1(root)
	buildLayer2(root)
	root.Parent = Workspace
	return root
end

local function layerFolder(layout)
	local graybox = Workspace:FindFirstChild("Graybox")
	local layer = graybox and graybox:FindFirstChild(layout.folder)
	assert(layer, "Workspace.Graybox is not built")
	return layer
end

local function measure(a, b)
	local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
	local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
	local gap = math.max(bMin.X - aMax.X, aMin.X - bMax.X, bMin.Z - aMax.Z, aMin.Z - bMax.Z)
	return gap, bMax.Y - aMax.Y, math.min(b.Size.X, b.Size.Z)
end

-- Safe band (docs/jump-measurements.md), as tightened for layers 1-2: flat gaps 2-5, rises at most
-- 4, landings at least 5x5. The truss is not a jump and is skipped.
GrayboxBuilder.SafeBand = { minGap = 2, maxGap = 5, maxRise = 4, minLanding = 5 }

function GrayboxBuilder.audit(layerIndex)
	local layout = if layerIndex == 2 then Layouts.Layer2 else Layouts.Layer1
	local layer = layerFolder(layout)
	local parts = {}
	if layout.landing then
		table.insert(parts, layer:FindFirstChild(layout.landing.name))
	end
	for _, pad in layout.climb do
		table.insert(parts, layer.Climb:FindFirstChild(pad.name))
	end
	local band = GrayboxBuilder.SafeBand
	local jumps, allSafe = {}, true
	for i = 1, #parts - 1 do
		local a, b = parts[i], parts[i + 1]
		local gap, rise, landing = measure(a, b)
		local isTruss = b.Name == "TrussTop"
		local safe = isTruss
			or (gap >= band.minGap and gap <= band.maxGap and rise <= band.maxRise and landing >= band.minLanding)
		allSafe = allSafe and safe
		table.insert(jumps, {
			from = a.Name,
			to = b.Name,
			gap = gap,
			rise = rise,
			landing = landing,
			safe = safe,
			truss = isTruss or nil,
		})
	end
	return jumps, allSafe
end

-- Distance (horizontal) from a point to a polyline (segments first..last), and its height there.
local function nearestOnPath(points, p, first, last)
	local best, bestY = math.huge, nil
	local flatP = Vector3.new(p.X, 0, p.Z)
	for i = first or 1, (last or #points) - 1 do
		local a, b = points[i], points[i + 1]
		local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
		local ab = fb - fa
		local t = math.clamp((flatP - fa):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (flatP - (fa + ab * t)).Magnitude
		if d < best then
			best, bestY = d, a.Y + (b.Y - a.Y) * t
		end
	end
	return best, bestY
end

-- Standard band, for the fast drops' jumps down: gaps 5-7, landings at least 4x4. Also measures how
-- far each fast-drop pad is from the safe path's nearest lip, and the path's height there (the
-- separation rule: 14.5 for a 5-stud drop, ~15.5 for 10). Both routes start on the critter ledge
-- and (on layer 2) end on the Home deck, so `separationMid` leaves out the path's first and last
-- segments, which run along those shared ends.
GrayboxBuilder.StandardBand = { minGap = 5, maxGap = 7, minLanding = 4 }

function GrayboxBuilder.auditFastDrop(layerIndex)
	local layout = if layerIndex == 2 then Layouts.Layer2 else Layouts.Layer1
	local layer = layerFolder(layout)
	local parts = { layer.Climb:FindFirstChild(layout.climb[#layout.climb].name) }
	for _, pad in layout.fastDrop do
		table.insert(parts, layer.FastDrop:FindFirstChild(pad.name))
	end
	local band = GrayboxBuilder.StandardBand
	local half = layout.safePath.width / 2 + 0.5
	local jumps, allOk = {}, true
	for i = 1, #parts - 1 do
		local a, b = parts[i], parts[i + 1]
		local gap, rise, landing = measure(a, b)
		local ok = gap >= band.minGap and gap <= band.maxGap and landing >= band.minLanding and rise <= 0
		-- Nearest approach of the pad's footprint corners/center to the safe path's lip.
		local separation, pathY, separationMid = math.huge, nil, math.huge
		local n = #layout.safePath.points
		for _, offset in
			{
				Vector3.zero,
				Vector3.new(b.Size.X / 2, 0, b.Size.Z / 2),
				Vector3.new(-b.Size.X / 2, 0, b.Size.Z / 2),
				Vector3.new(b.Size.X / 2, 0, -b.Size.Z / 2),
				Vector3.new(-b.Size.X / 2, 0, -b.Size.Z / 2),
			}
		do
			local d, y = nearestOnPath(layout.safePath.points, b.Position + offset)
			if d - half < separation then
				separation, pathY = d - half, y
			end
			if n > 3 then
				separationMid =
					math.min(separationMid, nearestOnPath(layout.safePath.points, b.Position + offset, 2, n - 1) - half)
			end
		end
		allOk = allOk and ok
		table.insert(jumps, {
			to = b.Name,
			gap = gap,
			drop = -rise,
			landing = landing,
			ok = ok,
			separation = separation,
			separationMid = separationMid,
			safePathHeightThere = pathY,
		})
	end
	return jumps, allOk
end

return GrayboxBuilder
