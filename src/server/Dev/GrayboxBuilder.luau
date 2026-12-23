--[[
	GrayboxBuilder: builds the graybox (ground hub, layers 1 "Meadow Hills", 2 "Kite Cliffs", 3 "Rainbow Rafters") as
	plain anchored parts in Workspace.Graybox, from the layout data in ReplicatedStorage.Shared.Layouts.
	Studio-only developer tool. The geometry it makes is owned by the place (Studio), not by Rojo, so
	run it once in Edit mode and save the place.

	Run from the Studio command bar (Edit mode):
		require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()
	It replaces any existing Workspace.Graybox. GrayboxBuilder.auditZones(layerIndex) measures every
	jump of a zoned layer (layer 1: Loop, Spur, Summit) against the ObbyKit band it was declared with.
	GrayboxBuilder.audit(layerIndex) measures every jump
	on a layer's climb from the built parts against the Safe band, and auditFastDrop(layerIndex) the
	fast drop against the Standard band plus its distance from the safe path
	(docs/jump-measurements.md).

	Coordinates: studs. The Baseplate's top is y = 0, and the template SpawnLocation at the origin is in
	the middle of the plaza. Layer 1 is three sky islands north of the plaza, joined by floating
	stepping stones (the islands' terrain and props are IslandBuilder's; this builds the course and
	the gameplay pieces, docs/sky-islands-layer1.md). Layer 2 floats at
	Config.World.Layers[2].baseY above it, reached with the Sky Spring.

	Tags (helper volumes are invisible, with CanCollide/CanTouch/CanQuery off):
	  RouteZone    - the climbs, the safe paths, the fast drops and the air gaps between pads
	  CatchCloud   - where falls off a layer end up (drops a carried critter)
	  SafeZone     - the hub ground, and layer 2's landing ledge, bridge and Home deck
	  CritterSpawn - critter spawn markers (attributes Layer, Species; Zone)
	  Checkpoint   - spawn ledges and rest pads (attributes Layer, Zone): a fall returns you to the
	                 last one you stood on (CheckpointService)
	  HideSpot     - invisible markers where an island's critters can hide (attributes Layer, Zone,
	                 HideGroup, Kinds: what else than a cloud suits it); spawn
	                 markers with the same HideGroup hop between them (HuntService)
	  CheckpointVolume - over each island lobe; its Anchor (ObjectValue) is the zone's ledge, which
	                 becomes your checkpoint while you stand anywhere on the island
	  StrayNook    - invisible markers on stray nooks (attributes Layer, Zone, ZoneTitle, Species):
	                 where StrayService puts stray critters
	  LiftCloud    - carries you up to the rest pad you had reached (attribute LiftTo: which ones)
	  PuffStone    - pads that give way under you (client Movement/PuffStones)
	  MillWheel    - the Spur's wheel (client Movement/MillWheel)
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
local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local MeadowClimbs = require(ReplicatedStorage.Shared.MeadowClimbs)
local ClimbPieces = require(script.Parent.ClimbPieces)
local Layer1Pois = require(script.Parent.Layer1Pois)
local RafterPieces = require(script.Parent.RafterPieces)
local ThunderPieces = require(script.Parent.ThunderPieces)
local SpawnLayout = require(script.Parent.SpawnLayout)

local GrayboxBuilder = {}

GrayboxBuilder.Layouts = Layouts

local HUB_BASE = Config.World.Layers[1].baseY

-- Headroom for route zones: standing root height (~3.4) + jump apex (7.2) + 3 studs, rounded up.
local ROUTE_HEADROOM = 14
local ROUTE_FLOOR_MARGIN = 3
local FLOAT_THICKNESS = 3

-- Nest plots sit on a ring this far from the plaza center, clear of layer 1's catch cloud.
local NEST_RING_RADIUS = 150

local COLORS = {
	plaza = Color3.fromRGB(240, 232, 214),
	nest = Color3.fromRGB(196, 160, 112),
	nestBox = Color3.fromRGB(120, 84, 52),
	skySpring = Color3.fromRGB(150, 110, 220),
	skySpringSoon = Color3.fromRGB(205, 198, 222),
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
	rest = Color3.fromRGB(120, 200, 200),
	nook = Color3.fromRGB(230, 200, 240),
	walkway = Color3.fromRGB(200, 205, 225),
	loopArch = Color3.fromRGB(90, 200, 110),
	spurArch = Color3.fromRGB(70, 150, 245),
	summitArch = Color3.fromRGB(170, 100, 235),
	wayDownArch = Color3.fromRGB(70, 190, 90),
	board = Color3.fromRGB(60, 70, 90),
	terrace = Color3.fromRGB(214, 204, 186),
	roof = Color3.fromRGB(214, 128, 96),
	beam = Color3.fromRGB(236, 224, 196),
	rock = Color3.fromRGB(150, 140, 134),
	post = Color3.fromRGB(150, 104, 64), -- the Summit's kite-anchor posts
	-- Layer 3's pads (RafterBuilder dresses them)
	vat = Color3.fromRGB(240, 143, 176),
	spool = Color3.fromRGB(233, 203, 163),
	plank = Color3.fromRGB(222, 190, 150),
	rafter = Color3.fromRGB(214, 178, 136),
	bucket = Color3.fromRGB(127, 211, 192),
	cushion = Color3.fromRGB(250, 251, 255),
	prism = Color3.fromRGB(196, 236, 255),
	-- Floor 1's climbs (ClimbDresser dresses them; plank and rock are above)
	hay = Color3.fromRGB(236, 204, 122),
	log = Color3.fromRGB(150, 108, 74),
	-- Layer 4's (ThunderBuilder dresses them)
	crate = Color3.fromRGB(201, 155, 115),
	jar = Color3.fromRGB(205, 233, 234),
	cup = Color3.fromRGB(246, 231, 207),
	shelf = Color3.fromRGB(190, 146, 110),
	drum = Color3.fromRGB(246, 231, 207),
	storm = Color3.fromRGB(156, 137, 188),
	puff = Color3.fromRGB(255, 178, 214), -- gives way: pink, so it isn't taken for a bounce cloud (blue)
	castle = Color3.fromRGB(240, 236, 250),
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
	return ObbyKit.bounds(pad)
end

-- A pad: a pillar from the layer's base (layer 1) or a floating slab (sky layers).
local function buildPad(pad, layout, parent, color)
	local bottom = pad.bottom
		or if pad.beam then pad.top - 1 elseif layout.style == "pillar" then layout.base else pad.top - FLOAT_THICKNESS
	local height = pad.top - bottom
	local part = makePart({
		Name = pad.name,
		Size = Vector3.new(pad.sx, height, pad.sz),
		CFrame = CFrame.new(pad.x, bottom + height / 2, pad.z) * CFrame.Angles(0, pad.yaw or 0, 0),
		Color = color or COLORS[pad.color or "climb"] or COLORS.climb,
		Parent = parent,
	})
	part:SetAttribute("Top", pad.top)
	return part
end

-- How far a route zone reaches over a pad. From layer 3 on there's the double jump, twice as high.
local function headroom(layerIndex): number
	return if layerIndex >= 3 then ROUTE_HEADROOM + 8 else ROUTE_HEADROOM
end

-- A route zone over one jump: both pads and the gap between them, from 3 below the lower top to
-- `headroom` above the higher one.
local function jumpZone(name, a, b, parent, layerIndex)
	local ab, bb = padBounds(a), padBounds(b)
	local minX, maxX = math.min(ab.minX, bb.minX), math.max(ab.maxX, bb.maxX)
	local minZ, maxZ = math.min(ab.minZ, bb.minZ), math.max(ab.maxZ, bb.maxZ)
	local minY = math.min(a.top, b.top) - ROUTE_FLOOR_MARGIN
	local maxY = math.max(a.top, b.top) + headroom(layerIndex)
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
		Vector3.new(b.maxX, pad.top + headroom(layerIndex), b.maxZ),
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
	-- Walkways high over other routes (the zones' ways down) have none: a post would block them.
	if layout.style == "pillar" and not spec.noSupports then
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
	if layout.safeArch then
		arch("SafeArch", COLORS.safeArch, "🛡 SAFE PATH", layout.safeArch, 2.5)
	end
	if layout.fastArch then
		arch("FastArch", COLORS.fastArch, "⚡ FAST DROP", layout.fastArch, 6)
	end
end

local function spawnMarker(name, position, layout, parent, zone)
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
	if zone then
		marker:SetAttribute("Zone", zone)
	end
	CollectionService:AddTag(marker, "CritterSpawn")
	return marker
end

local function withCommas(n: number): string
	local text = tostring(n)
	while true do
		local out, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = out
		if count == 0 then
			return text
		end
	end
end

-- The Sky Spring pads (SkySpringService launches from them), one spot per sky layer round the plaza
-- (SpawnLayout.PADS). A layer that isn't in Config yet gets a flat slab with no tag instead, so its
-- spot shows but does nothing. Replaces the pads `hub` already has.
local function buildSkySprings(hub)
	for _, child in hub:GetChildren() do
		if string.match(child.Name, "^SkySpring_Layer") or string.match(child.Name, "^SkySpringSpot_Layer") then
			child:Destroy()
		end
	end
	local size = SpawnLayout.PAD_SIZE
	for index, spec in SpawnLayout.PADS do
		local at = SpawnLayout.padCFrame(spec.angle)
		local info = Config.World.Layers[spec.layer]
		if not info then
			local spot = makePart({
				Name = "SkySpringSpot_Layer" .. spec.layer,
				Size = Vector3.new(size, 0.4, size),
				CFrame = at + Vector3.new(0, HUB_BASE + 0.2, 0),
				Color = COLORS.skySpringSoon,
				Parent = hub,
			})
			local soon = label(spot, string.format("Floor %d\nSoon", spec.layer), Color3.fromRGB(235, 232, 245))
			soon.Size = UDim2.fromOffset(70, 36)
			soon.StudsOffset = Vector3.new(0, 2.5, 0)
			soon.MaxDistance = 120
			continue
		end
		local pad = makePart({
			Name = "SkySpring_Layer" .. spec.layer,
			Size = Vector3.new(size, 1, size),
			CFrame = at + Vector3.new(0, HUB_BASE + 0.5, 0),
			Color = COLORS.skySpring,
			Parent = hub,
		})
		pad:SetAttribute("TargetLayer", spec.layer)
		pad:SetAttribute("BounceThreshold", info.bounce)
		CollectionService:AddTag(pad, "SkySpring")
		-- Neighbours' labels sit at different heights, so they don't run into each other.
		label(
			pad,
			string.format("%s\n%s", info.name, withCommas(info.bounce)),
			Color3.fromRGB(220, 200, 255),
			Vector3.new(0, if index % 2 == 1 then 4 else 6.5, 0)
		)
	end
end

-- The hub SafeZone's box ends this far from the plaza's middle on every side.
local HUB_SAFE_HALF = NEST_RING_RADIUS + 20
-- The Loop approach's west edge: past the start pad (its west side is x = -66) and Bramblewick's stall.
local LOOP_APPROACH_WEST = -90
-- Landing there from more than this much higher drops the critter, studs: over a jump off the first
-- stones, well under the 48 of the lowest other stone at that end.
local LOOP_APPROACH_FALL = 10

-- The ground round the Loop's start pad and under its first stones, past the hub SafeZone's edge, so
-- walking up to the start and back keeps a carried critter (Connor, 2026-12-22). A fall off the stones
-- still drops it: over their catch cloud that's checked first, and west of it MaxFallIn
-- makes the landing count as off-route (the quickest falls beat Config.Carry.OffRouteGrace).
local function buildLoopApproach(safeZones)
	for _, cloud in Layouts.Layer1.catchClouds do
		if cloud.name == "CatchCloud_LoopStones" then
			local approach = boxVolume(
				"SafeZone_LoopApproach",
				Vector3.new(LOOP_APPROACH_WEST, HUB_BASE - 6, cloud.min.Z),
				Vector3.new(cloud.max.X, HUB_BASE + 14, -HUB_SAFE_HALF),
				"SafeZone",
				safeZones,
				1
			)
			approach:SetAttribute("MaxFloorY", HUB_BASE + 4.5)
			approach:SetAttribute("MaxFallIn", LOOP_APPROACH_FALL)
		end
	end
end

local function buildHub(parent)
	local hub = folder("Hub", parent)

	-- The plaza: a round pad around the shared spawn.
	makePart({
		Name = "Plaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 60, 60),
		CFrame = CFrame.new(0, HUB_BASE + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.plaza,
		Parent = hub,
	})
	buildSkySprings(hub)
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
	local half = HUB_SAFE_HALF
	local hubZone = boxVolume(
		"SafeZone_Hub",
		Vector3.new(-half, HUB_BASE - 6, -half),
		Vector3.new(half, HUB_BASE + 14, half),
		"SafeZone",
		safeZones,
		1
	)
	hubZone:SetAttribute("MaxFloorY", HUB_BASE + 4.5)
	buildLoopApproach(safeZones)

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
	-- Island gates (layer 1): stone pads flush with an island's rim where a stage or route leaves.
	local gates = {}
	if layout.gates then
		local gateFolder = folder("Gates", layer)
		for _, gate in layout.gates do
			gates[gate.name] = gate
			buildPad(gate, layout, gateFolder, COLORS[gate.color])
		end
	end
	local spawns = folder("CritterSpawns", layer)
	for spawnIndex, offset in layout.spawnOffsets do
		spawnMarker(
			string.format("CritterSpawn%d", spawnIndex),
			Vector3.new(ledge.x, ledge.top + 1.5, ledge.z) + offset,
			layout,
			spawns,
			ledge.zone
		)
	end

	-- Layer 1's layout B has no safe path or fast drop (deposit boxes, the lake and the slide
	-- replaced them); layer 2 still has both.
	if layout.safePath then
		buildPath("SafePath", layout.safePath, layout, layer)
	end
	local fast = folder("FastDrop", layer)
	for _, pad in layout.fastDrop or {} do
		buildPad(pad, layout, fast, COLORS.fast)
	end
	buildArches(layout, layer)

	-- Route zones: climb jumps, the critter ledge, the safe path and the fast drop's jumps.
	for i = 1, #layout.climb - 1 do
		jumpZone(string.format("RouteZone_Climb%02d", i), layout.climb[i], layout.climb[i + 1], routeZones, index)
	end
	padZone("RouteZone_CritterLedge", ledge, routeZones, index)
	if layout.safePath then
		pathZones("RouteZone_SafePath", layout.safePath, routeZones, index)
	end
	for _, box in layout.routeBoxes or {} do
		boxVolume("RouteZone_" .. box.name, box.min, box.max, "RouteZone", routeZones, index)
	end
	-- Drops home (layer 1, whose island is too high to ramp down from): the air from the safe
	-- path's end and the fast drop's exit pad down to the hub ground.
	for _, drop in layout.homeDrops or {} do
		boxVolume("RouteZone_" .. drop.name, drop.min, drop.max, "RouteZone", routeZones, index)
	end
	local fastChain = { gates[layout.fastStart] or ledge }
	for _, pad in layout.fastDrop or {} do
		table.insert(fastChain, pad)
	end
	for i = 1, #fastChain - 1 do
		jumpZone(string.format("RouteZone_Fast%02d", i), fastChain[i], fastChain[i + 1], routeZones, index)
	end
	return routeZones, fast
end

-- A zone's published odds in one line, for its arch and the zone board: "Giant 3% · Huge 10% ·
-- mutation 13%". Read from Config.Hunt.Zones, so a tuning change shows up on the next build.
local function oddsLine(zoneName)
	local odds = Config.Hunt.Zones[zoneName]
	local total = 0
	for _, w in odds.SizeWeights do
		total += w
	end
	local mutation = 0
	for _, entry in Config.Hunt.MutationOdds do
		mutation += entry.chance * odds.MutationLuck
	end
	local function pct(x)
		return if x >= 0.1 then string.format("%d%%", math.floor(x * 100 + 0.5)) else string.format("%.1f%%", x * 100)
	end
	return string.format(
		"Giant %s · Huge %s · mutation %s",
		pct(odds.SizeWeights[5] / total),
		pct(odds.SizeWeights[4] / total),
		pct(mutation)
	)
end

local function pipsText(count)
	return string.rep("◆", count) .. string.rep("◇", 3 - count)
end

-- A walk-through arch (two posts and a beam, no collision) between two ground points, with a
-- two-line sign: `title` big, `subtitle` small.
local function zoneArch(name, ends, color, title, subtitle, parent, maxDistance)
	local model = folder(name, parent)
	local height = 9
	local a, b = ends[1], ends[2]
	for _, base in { a, b } do
		makePart({
			Name = "Post",
			Size = Vector3.new(0.6, height, 0.6),
			Position = base + Vector3.new(0, height / 2, 0),
			Color = color,
			CanCollide = false,
			CanQuery = false,
			Parent = model,
		})
	end
	local beam = makePart({
		Name = "Beam",
		Size = Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.6),
		CFrame = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, height, 0),
		Color = color,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(300, 62)
	billboard.StudsOffset = Vector3.new(0, 3.5, 0)
	-- Way-down signs only show up close, so they don't crowd the stage arches from afar.
	billboard.MaxDistance = maxDistance or 250
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = billboard
	for i, text in { title, subtitle } do
		local line = Instance.new("TextLabel")
		line.Name = if i == 1 then "Title" else "Subtitle"
		line.Size = UDim2.fromScale(1, if i == 1 then 0.62 else 0.38)
		line.BackgroundTransparency = 1
		line.TextScaled = true
		line.Font = if i == 1 then Enum.Font.GothamBlack else Enum.Font.GothamBold
		line.Text = text
		line.TextColor3 = if i == 1 then color else Color3.new(1, 1, 1)
		line.TextStrokeTransparency = 0.2
		line.Parent = billboard
	end
	billboard.Parent = beam
	return model
end

local function tagCheckpoint(part, layoutIndex, zone)
	CollectionService:AddTag(part, "Checkpoint")
	part:SetAttribute("Layer", layoutIndex)
	part:SetAttribute("Zone", zone)
end

-- An invisible marker on a stray nook, where StrayService puts a stray critter.
local function strayNook(nookPad, layout, zone, parent)
	local marker = makePart({
		Name = "StrayNook_" .. nookPad.name,
		Size = Vector3.new(2, 2, 2),
		Position = Vector3.new(nookPad.x, nookPad.top + 1.5, nookPad.z),
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	marker:SetAttribute("Layer", layout.index)
	marker:SetAttribute("Zone", zone.name)
	marker:SetAttribute("ZoneTitle", zone.title)
	marker:SetAttribute("Species", layout.species)
	CollectionService:AddTag(marker, "StrayNook")
	return marker
end

-- A zone's way down: a flat walkway with lips (open at its far end) and a route zone over the
-- drop from its end onto the ledge below.
local function buildWayDown(spec, layout, parent, routeZones)
	local path = buildPath(spec.name, {
		points = spec.points,
		width = spec.width,
		lipHeight = spec.lipHeight,
		noSupports = true,
	}, layout, parent)
	for _, part in path:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Lip" then
			part.Color = COLORS.walkway
		end
	end
	pathZones("RouteZone_" .. spec.name, spec, routeZones, layout.index)
	-- The drop: from the walkway's end out to past the landing point, from the ledge below up to
	-- the walkway's headroom.
	local last = spec.points[#spec.points]
	local land = spec.dropTo
	local half = spec.width / 2 + 2
	local min =
		Vector3.new(math.min(last.X, land.X) - half, land.Y - ROUTE_FLOOR_MARGIN, math.min(last.Z, land.Z) - half)
	local max = Vector3.new(math.max(last.X, land.X) + half, last.Y + 10, math.max(last.Z, land.Z) + half)
	boxVolume("RouteZone_" .. spec.name .. "Drop", min, max, "RouteZone", routeZones, layout.index)
	return path
end

-- An island's hiding spots and spawn markers (Islands.luau hideSpots, spawns). The spawns hop between
-- the spots with the same HideGroup.
local function buildHuntMarkers(zone, layout, layer, island)
	local index = layout.index
	local group = string.format("L%d_%s", index, zone.name)
	local floorY = island.top
	local spots = layer:FindFirstChild("HideSpots") or folder("HideSpots", layer)
	for i, spot in island.hideSpots or {} do
		local marker = makePart({
			Name = string.format("HideSpot_%s%d", zone.name, i),
			Size = Vector3.new(2, 2, 2),
			Position = Vector3.new(spot[1], (spot.y or floorY) + 1.5, spot[2]),
			Transparency = 1,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
			Parent = spots,
		})
		marker:SetAttribute("Layer", index)
		marker:SetAttribute("Zone", zone.name)
		marker:SetAttribute("HideGroup", group)
		marker:SetAttribute("Note", spot.note)
		local kinds = spot.kinds or island.kinds
		marker:SetAttribute("Kinds", if kinds then table.concat(kinds, ",") else nil)
		CollectionService:AddTag(marker, "HideSpot")
	end
	for i = 1, island.spawns or 0 do
		local spot = island.hideSpots[i]
		local marker = spawnMarker(
			string.format("CritterSpawn_%s%d", zone.name, i),
			Vector3.new(spot[1], (spot.y or floorY) + 1.5, spot[2]),
			layout,
			layer.CritterSpawns,
			zone.name
		)
		marker:SetAttribute("HideGroup", group)
	end
end

-- An island's gameplay pieces (Islands.placed("Layer<n>", zone.island); the terrain and props are
-- IslandBuilder's): its hiding spots (tag HideSpot) and spawn markers, which HuntService moves
-- between the spots, and over each lobe of its outline a route zone and a checkpoint volume. A
-- checkpoint volume (tag CheckpointVolume) has an Anchor pointing at the zone's ledge, so standing
-- anywhere on the island sets the ledge as your checkpoint (CheckpointService).
local function buildIslandPieces(zone, layout, layer, routeZones, ledgePart, islandName: string?, withHunt: boolean?)
	local index = layout.index
	local island = Islands.placed("Layer" .. index, islandName or zone.island)
	assert(island, "no island " .. tostring(islandName or zone.island))
	local floorY = island.top
	if withHunt ~= false then
		buildHuntMarkers(zone, layout, layer, island)
	end
	local hillTop = 0
	for _, hill in island.hills or {} do
		hillTop = math.max(hillTop, hill[4])
	end
	local volumes = layer:FindFirstChild("CheckpointVolumes") or folder("CheckpointVolumes", layer)
	for i, lobe in island.lobes do
		local x, z, r = lobe[1], lobe[2], lobe[3]
		-- Over layer 2's houses too (Layouts.houseHeadroom), so a carried critter stays on a roof.
		local houseTop = if layout.houseHeadroom then layout.houseHeadroom[island.name] or 0 else 0
		boxVolume(
			string.format("RouteZone_%sIsland%d", island.name, i),
			Vector3.new(x - r, floorY - ROUTE_FLOOR_MARGIN, z - r),
			Vector3.new(x + r, floorY + math.max(hillTop, houseTop) + ROUTE_HEADROOM, z + r),
			"RouteZone",
			routeZones,
			index
		)
		local volume = boxVolume(
			string.format("CheckpointVolume_%s%d", island.name, i),
			Vector3.new(x - r, floorY - ROUTE_FLOOR_MARGIN, z - r),
			Vector3.new(x + r, floorY + hillTop + 6, z + r),
			"CheckpointVolume",
			volumes,
			index
		)
		volume:SetAttribute("Zone", zone.name)
		local anchor = Instance.new("ObjectValue")
		anchor.Name = "Anchor"
		anchor.Value = ledgePart
		anchor.Parent = volume
	end
end

-- Layer 1's zones (Layouts.Layer1.zones): the Spur and Summit stages, their spawn ledges, rest
-- pads and stray nooks, the stage arches, the ways down, the zone board, and their route zones.
-- The Loop's own pads are the climb (buildRoutes); this adds its arch, nook and checkpoint.
local function buildZones(layout, layer, routeZones)
	local index = layout.index
	local arches = folder("ZoneArches", layer)
	local nooks = folder("StrayNooks", layer)
	local byName = {}
	for _, pad in layout.climb do
		byName[pad.name] = pad
	end
	for _, gate in layout.gates or {} do
		byName[gate.name] = gate
	end
	if layout.landing then
		byName[layout.landing.name] = layout.landing
	end
	-- The Loop's rest pads are checkpoints too.
	for _, pad in layout.climb do
		if pad.checkpoint then
			tagCheckpoint(layer.Climb[pad.name], index, "Loop")
		end
	end
	for _, zone in layout.zones do
		local zoneFolder = if zone.name == "Loop" and index == 1 then layer.Climb else folder(zone.name, layer)
		for _, pad in zone.pads do
			byName[pad.name] = pad
			-- (Floor 1's climbs are ClimbPieces'.)
			if pad.climb then
				continue
			end
			local part = buildPad(pad, layout, zoneFolder, COLORS[pad.color or "climb"])
			part:SetAttribute("Zone", zone.name)
			part:SetAttribute("Band", pad.band)
			if pad.checkpoint then
				tagCheckpoint(part, index, zone.name)
			end
			-- A pad with no `from` stands alone (an island's landing terrace while its stage isn't
			-- built): no jump into it.
			if pad.from and not layout.climbs then
				local from = byName[pad.from]
				jumpZone(string.format("RouteZone_%s", pad.name), from, pad, routeZones, index)
			end
		end
		-- Spawn ledge: checkpoint and spawns (the Loop's spawns are made by buildRoutes).
		local ledgePart = zoneFolder:FindFirstChild(zone.ledge.name)
		tagCheckpoint(ledgePart, index, zone.name)
		ledgePart:SetAttribute("Zone", zone.name)
		if not (zone.name == "Loop" and index == 1) then
			padZone("RouteZone_" .. zone.ledge.name, zone.ledge, routeZones, index)
		end
		if zone.island then
			-- The island's checkpoint: the zone's ledge, or (layer 2, where the hunt island is at the
			-- foot of the stage) the pad named by `anchor`.
			local anchorPart = if zone.anchor then layer:FindFirstChild(zone.anchor, true) else ledgePart
			assert(anchorPart, "no anchor " .. tostring(zone.anchor))
			buildIslandPieces(zone, layout, layer, routeZones, anchorPart)
			for _, extra in zone.extraIslands or {} do
				local extraAnchor = layer:FindFirstChild(extra.anchor, true)
				assert(extraAnchor, "no anchor " .. tostring(extra.anchor))
				buildIslandPieces(zone, layout, layer, routeZones, extraAnchor, extra.name, false)
			end
		elseif zone.name ~= "Loop" then
			for i, offset in zone.spawnOffsets do
				spawnMarker(
					string.format("CritterSpawn_%s%d", zone.name, i),
					Vector3.new(zone.ledge.x, zone.ledge.top + 1.5, zone.ledge.z) + offset,
					layout,
					layer.CritterSpawns,
					zone.name
				)
			end
		end
		-- Stray nooks: a rest pad is one already; the Loop's is its own pad beside the path.
		for _, nookPad in zone.nooks do
			-- An island nook (`onIsland`) is just a spot on the meadow: no pad.
			if not byName[nookPad.name] and not nookPad.onIsland then
				byName[nookPad.name] = nookPad
				local part = buildPad(nookPad, layout, zoneFolder, COLORS.nook)
				part:SetAttribute("Zone", zone.name)
				jumpZone("RouteZone_" .. nookPad.name, byName[nookPad.from], nookPad, routeZones, index)
			end
			strayNook(nookPad, layout, zone, nooks)
		end
		-- The stage's arch, with its pips and odds.
		zoneArch(
			zone.name .. "Arch",
			zone.arch,
			COLORS[zone.color],
			string.format("%s %s", pipsText(zone.pips), string.upper(zone.title)),
			oddsLine(zone.name),
			arches
		)
		if zone.wayDown then
			buildWayDown(zone.wayDown, layout, layer, routeZones)
			zoneArch(
				zone.name .. "WayDownArch",
				zone.wayDownArch,
				COLORS.wayDownArch,
				"⬇ WAY DOWN",
				zone.wayDownText or "to the Daisy Loop ledge: safe path or fast drop",
				arches,
				45
			)
		end
	end

	-- The zone board beside the start pad: all three zones, their odds, and any stray that's out
	-- (StrayService writes the Strays line).
	local b = layout.zoneBoard
	local board = makePart({
		Name = "ZoneBoard",
		Size = Vector3.new(0.6, 7, 12),
		CFrame = CFrame.new(b.x, b.top + 3.5 + 1, b.z) * CFrame.Angles(0, math.rad(-90), 0),
		Color = COLORS.board,
		Parent = layer,
	})
	board:SetAttribute("Layer", index)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Right -- faces +Z, toward the plaza
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = gui
	local function line(name, text, color, height)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.Size = UDim2.new(1, 0, 0, height)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.Text = text
		t.TextColor3 = color
		t.LayoutOrder = #gui:GetChildren()
		t.Parent = gui
		return t
	end
	line("Header", layout.boardTitle or "MEADOW HILLS · 3 ZONES", Color3.new(1, 1, 1), 40)
	for i, zone in layout.zones do
		line(
			"Zone" .. i,
			string.format("%s %s\n%s", pipsText(zone.pips), zone.title, oddsLine(zone.name)),
			COLORS[zone.color],
			64
		)
	end
	line("Strays", "No strays out", Color3.fromRGB(255, 230, 150), 32)
	gui.Parent = board
	makePart({
		Name = "ZoneBoardPost",
		Size = Vector3.new(0.6, 1, 0.6),
		Position = Vector3.new(b.x, b.top + 0.5, b.z),
		Color = COLORS.board,
		Parent = board,
	})
end

-- A lift cloud: back up to a rest pad you had reached (SkySpringService checks it's your checkpoint).
local function buildLift(spec, layout, parent, text)
	local lift = buildPad(spec, layout, parent, COLORS.homeCloud)
	lift.Size = Vector3.new(lift.Size.X, 0.6, lift.Size.Z)
	lift.Position = Vector3.new(spec.x, spec.top - 0.3, spec.z)
	lift.Material = Enum.Material.Neon
	lift:SetAttribute("Layer", layout.index)
	lift:SetAttribute("LiftTo", if typeof(spec.to) == "table" then table.concat(spec.to, ",") else spec.to)
	if spec.approach then
		lift:SetAttribute("LiftApproach", spec.approach)
	end
	CollectionService:AddTag(lift, "LiftCloud")
	label(lift, text, COLORS.sky)
	return lift
end

-- The order of a layer's checkpoints and which ones stick (CheckpointService).
local function orderCheckpoints(layout, layer)
	for name, progress in layout.checkpointProgress or {} do
		local part = layer:FindFirstChild(name, true)
		if part and CollectionService:HasTag(part, "Checkpoint") then
			part:SetAttribute("Progress", progress)
			part:SetAttribute("Sticky", (layout.stickyCheckpoints or {})[name] == true)
		else
			warn("[GrayboxBuilder] no checkpoint part " .. name)
		end
	end
end

local function buildClimbPieces(layer)
	ClimbPieces.build(Layouts.Layer1, layer, {
		makePart = makePart,
		helperVolume = helperVolume,
		buildPad = buildPad,
		jumpZone = jumpZone,
		tagCheckpoint = tagCheckpoint,
		buildLift = buildLift,
		orderCheckpoints = orderCheckpoints,
		colors = COLORS,
	})
end

local function buildLayer1(root)
	local layout = Layouts.Layer1
	local layer = folder(layout.folder, root)
	layer:SetAttribute("Layer", layout.index)
	layer:SetAttribute("BaseY", layout.base)
	local routeZones, fast = buildRoutes(layout, layer)
	buildZones(layout, layer, routeZones)
	buildClimbPieces(layer)
	if layout.safeLane then
		buildLane("SafeLane", layout.safeLane, layer.SafePath)
	end
	if layout.fastLane then
		buildLane("FastLane", layout.fastLane, fast)
	end
	-- Layout B's pieces: deposit boxes, the lake's mound and hop lanes, the Lake Leap, the Hill
	-- Slide and the Sky Swing.
	Layer1Pois.build(layout, layer, routeZones, {
		makePart = makePart,
		helperVolume = helperVolume,
		boxVolume = boxVolume,
		label = label,
		folder = folder,
	})

	-- Catch clouds: the CatchCloud volume plus a visible soft-cloud floor on the ground. Their tops
	-- are below the root height of a character standing on the start pad (1 + ~3.4), but above one
	-- standing on the ground (~3.4).
	local catchClouds = folder("CatchClouds", layer)
	for _, cloud in layout.catchClouds do
		boxVolume(cloud.name, cloud.min, cloud.max, "CatchCloud", catchClouds, layout.index)
		-- With islands, IslandBuilder dresses the catch clouds as a cloud sea instead.
		if layout.gates then
			continue
		end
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

-- A sky layer (Layouts.Layer2, docs/layer2-kite-town.md; Layouts.Layer3,
-- docs/layer3-rainbow-rafters.md): the landing
-- ledge, the Home deck and Home Cloud, the fall-short cloud, the three stages (rooftops, string
-- bridges, rock ledges) with their arches, ways down and the tiers' gameplay pieces (buildZones),
-- the deposit boxes, the safe zones and the catch and return clouds. The tiers' terrain and props
-- are IslandBuilder's.
local function buildSkyLayer(layout, root)
	local index = layout.index
	local base = layout.base
	local layer = folder(layout.folder, root)
	layer:SetAttribute("Layer", layout.index)
	layer:SetAttribute("BaseY", base)
	folder("Climb", layer)
	folder("CritterSpawns", layer)
	local routeZones = folder("RouteZones", layer)

	-- Landing ledge (Sky Spring), Home deck and Home Cloud.
	local landing = buildPad(layout.landing, layout, layer, COLORS.terrace)
	landing:SetAttribute("Layer", index)
	CollectionService:AddTag(landing, "LandingLedge")
	-- The lower town's checkpoint (its CheckpointVolumes anchor here): a fall off the town puts you
	-- back on the landing ledge, not on a ledge further up.
	tagCheckpoint(landing, index, "Loop")
	label(landing, Config.World.Layers[index].name, COLORS.sky, Vector3.new(0, 6, 0))
	local deck = buildPad(layout.deck, layout, layer, COLORS.deck)
	label(deck, "Home deck", COLORS.sky, Vector3.new(0, 9, 0))
	local home = buildPad(layout.homeCloud, layout, layer, COLORS.homeCloud)
	home.Size = Vector3.new(home.Size.X, 0.6, home.Size.Z)
	home.Position = Vector3.new(layout.homeCloud.x, layout.homeCloud.top - 0.3, layout.homeCloud.z)
	home.Material = Enum.Material.Neon
	home:SetAttribute("Layer", index)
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
	shortfall:SetAttribute("Layer", index)
	shortfall:SetAttribute("Shortfall", true)
	CollectionService:AddTag(shortfall, "HomeCloud")

	-- The stages, their arches and ways down, the tiers' hiding spots, spawns, route zones and
	-- checkpoint volumes, the stray nooks and the zone board.
	buildZones(layout, layer, routeZones)
	-- The deposit boxes (Cloud Mailboxes), the same as layer 1's.
	Layer1Pois.build(layout, layer, routeZones, {
		makePart = makePart,
		helperVolume = helperVolume,
		boxVolume = boxVolume,
		label = label,
		folder = folder,
	})

	-- Layer 3's rainbow, its slide and the prism bridges.
	if layout.arc then
		RafterPieces.build(layout, layer, routeZones, {
			makePart = makePart,
			helperVolume = helperVolume,
			folder = folder,
			zoneArch = zoneArch,
		})
	end
	-- Layer 4's drums, wind lanes, windbreaks and slide.
	if layout.windLanes then
		ThunderPieces.build(layout, layer, routeZones, {
			makePart = makePart,
			helperVolume = helperVolume,
			folder = folder,
			zoneArch = zoneArch,
		})
	end
	for _, box in layout.routeBoxes or {} do
		boxVolume(box.name, box.min, box.max, "RouteZone", routeZones, index)
	end

	-- Checkpoint order and the Summit rest pad's stickiness (CheckpointService), and the lift cloud
	-- on the shoulders that carries you back up to the rest pad (SkySpringService checks you've
	-- reached it).
	orderCheckpoints(layout, layer)
	if layout.liftCloud then
		buildLift(layout.liftCloud, layout, layer, "☁ LIFT TO THE REST PAD")
	end

	-- SafeZones: the landing ledge and the Home deck (no drop rule there).
	local safeZones = folder("SafeZones", layer)
	for _, pad in { layout.landing, layout.deck } do
		local b = padBounds(pad)
		boxVolume(
			"SafeZone_" .. pad.name,
			Vector3.new(b.minX - 1, base - 4, b.minZ - 1),
			Vector3.new(b.maxX + 1, base + 16, b.maxZ + 1),
			"SafeZone",
			safeZones,
			index
		)
	end

	-- Catch clouds: the CatchCloud volume (drop rule) and, below it, a soft cloud floor that
	-- carries you back up to the landing ledge.
	local catchClouds = folder("CatchClouds", layer)
	local returnTo = Vector3.new(layout.landing.x, layout.landing.top, layout.landing.z)
	for _, cloud in layout.catchClouds do
		boxVolume(cloud.name, cloud.min, cloud.max, "CatchCloud", catchClouds, index)
		local floor = makePart({
			Name = cloud.name .. "Floor",
			Size = Vector3.new(cloud.max.X - cloud.min.X, 2, cloud.max.Z - cloud.min.Z),
			Position = Vector3.new(
				(cloud.min.X + cloud.max.X) / 2,
				layout.returnCloudTop - 1,
				(cloud.min.Z + cloud.max.Z) / 2
			),
			Color = COLORS.cloud,
			-- (Layers 3 and 4 have a cloud sea there instead: RafterBuilder, ThunderBuilder.)
			Transparency = if index >= 3 then 1 else 0.45,
			CastShadow = false,
			Parent = catchClouds,
		})
		floor:SetAttribute("Layer", index)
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
	buildSkyLayer(Layouts.Layer2, root)
	buildSkyLayer(Layouts.Layer3, root)
	buildSkyLayer(Layouts.Layer4, root)
	root.Parent = Workspace
	return root
end

-- Replaces the built hub's Loop approach SafeZone, and nothing else.
function GrayboxBuilder.buildLoopApproach()
	local root = Workspace:FindFirstChild("Graybox")
	local safeZones = root and root.Hub.SafeZones
	assert(safeZones, "Workspace.Graybox is missing: run GrayboxBuilder.build()")
	local old = safeZones:FindFirstChild("SafeZone_LoopApproach")
	if old then
		old:Destroy()
	end
	buildLoopApproach(safeZones)
end

-- Rebuilds the Sky Spring pads and the slabs on the spots of floors to come (after a new layer goes
-- in, or a change to SpawnLayout.PADS).
function GrayboxBuilder.buildSkySprings()
	local root = Workspace:FindFirstChild("Graybox")
	assert(root and root:FindFirstChild("Hub"), "Workspace.Graybox is not built")
	buildSkySprings(root.Hub)
end

-- Rebuilds one sky layer's folder in the existing Workspace.Graybox, leaving the hub and the other
-- layers as they are.
function GrayboxBuilder.buildLayer(layerIndex: number)
	assert(layerIndex >= 2, "only the sky layers rebuild on their own")
	local layout = Layouts["Layer" .. layerIndex]
	local root = Workspace:FindFirstChild("Graybox")
	assert(root, "Workspace.Graybox is not built")
	local old = root:FindFirstChild(layout.folder)
	if old then
		old:Destroy()
	end
	local layer = buildSkyLayer(layout, root)
	if layerIndex ~= 2 then
		return layer
	end
	-- If the islands already carry the hillside kit's course dressing (IslandBuilder.kitCourse:
	-- kit houses, string bridges and rest pads built round these pads), the new pads must be
	-- invisible like the ones they replace. A visible pad top sits exactly on the kit deck it is
	-- dressed as, and the two flicker against each other (z-fighting) as the camera moves.
	local islands = Workspace:FindFirstChild("SkyIslands")
	local dressed = islands
		and islands:FindFirstChild(Layouts.Layer2.folder)
		and islands[Layouts.Layer2.folder]:FindFirstChild("CourseHouses")
	if dressed then
		for _, zone in Layouts.Layer2.zones do
			local zf = layer:FindFirstChild(zone.name)
			for _, pad in zone.pads do
				local part = zf and zf:FindFirstChild(pad.name)
				if
					part
					and part:IsA("BasePart")
					and (pad.beam or pad.bottom or pad.name == "Summit_Rest" or pad.name == "Spur_Rest")
				then
					part.Transparency = 1
				end
			end
		end
	end
	return layer
end

local function layerFolder(layout)
	local graybox = Workspace:FindFirstChild("Graybox")
	local layer = graybox and graybox:FindFirstChild(layout.folder)
	assert(layer, "Workspace.Graybox is not built")
	return layer
end

-- Builds (or rebuilds) floor 1's Spur and Summit climbs in the built Workspace.Graybox, leaving
-- everything else as it is. ClimbDresser.run() dresses them.
function GrayboxBuilder.buildClimbs()
	buildClimbPieces(layerFolder(Layouts.Layer1))
end

-- Problems in floor 1's climbs that a jump-by-jump audit doesn't see: headroom, tosses that hit
-- something, shortcuts (MeadowClimbs.check). An empty list is a pass.
function GrayboxBuilder.auditClimbs(): ({ string }, boolean)
	local layout = Layouts.Layer1
	local problems = {}
	for i, climb in layout.climbs do
		for _, text in MeadowClimbs.check(climb, layout.cliffs[i], layout.gates[i], layout.zones[i + 1].ledge) do
			table.insert(problems, text)
		end
	end
	return problems, #problems == 0
end

-- Replaces a layer's hiding spots and island spawn markers in the built Workspace.Graybox, leaving
-- everything else as it is. Use it after changing hideSpots or spawns. Returns how many of each.
function GrayboxBuilder.buildHunt(layerIndex: number)
	local layout = Layouts["Layer" .. layerIndex]
	local layer = layerFolder(layout)
	local spots = layer:FindFirstChild("HideSpots")
	if spots then
		spots:Destroy()
	end
	local spawns = layer:FindFirstChild("CritterSpawns") or folder("CritterSpawns", layer)
	for _, marker in spawns:GetChildren() do
		if marker:GetAttribute("HideGroup") then
			marker:Destroy()
		end
	end
	for _, zone in layout.zones do
		if zone.island then
			local island = Islands.placed("Layer" .. layerIndex, zone.island)
			assert(island, "no island " .. zone.island)
			buildHuntMarkers(zone, layout, layer, island)
		end
	end
	spots = layer:FindFirstChild("HideSpots")
	return if spots then #spots:GetChildren() else 0, #spawns:GetChildren()
end

-- A built pad as ObbyKit sees it.
local function padOf(part: BasePart)
	local x = part.CFrame.RightVector
	return {
		x = part.Position.X,
		z = part.Position.Z,
		sx = part.Size.X,
		sz = part.Size.Z,
		yaw = math.atan2(-x.Z, x.X),
	}
end

local function measure(a, b)
	-- (Floor 1's climbs turn their pads round the cliff.)
	if a:GetAttribute("Climb") or b:GetAttribute("Climb") then
		local rise = (b.Position.Y + b.Size.Y / 2) - (a.Position.Y + a.Size.Y / 2)
		return ObbyKit.gap(padOf(a), padOf(b)), rise, math.min(b.Size.X, b.Size.Z)
	end
	local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
	local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
	local gx = math.max(bMin.X - aMax.X, aMin.X - bMax.X)
	local gz = math.max(bMin.Z - aMax.Z, aMin.Z - bMax.Z)
	-- Apart on both axes (a corner-to-corner jump): the real gap is the diagonal.
	local gap = if gx > 0 and gz > 0 then math.sqrt(gx * gx + gz * gz) else math.max(gx, gz)
	return gap, bMax.Y - aMax.Y, math.min(b.Size.X, b.Size.Z)
end

-- Safe band (docs/jump-measurements.md), as tightened for layers 1-2: flat gaps 2-5, rises at most
-- 4, landings at least 5x5. The truss is not a jump and is skipped.
GrayboxBuilder.SafeBand = { minGap = 2, maxGap = 5, maxRise = 4, minLanding = 5 }

function GrayboxBuilder.audit(layerIndex)
	local layout = Layouts["Layer" .. layerIndex]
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

-- Every jump of a zoned layer's stages (and the Loop's nook), measured from the built parts against
-- the band each pad was declared with in Layouts (ObbyKit bands): gap inside the band's range and
-- under its limit at that rise (ObbyKit.maxGapFor), landing at least the band's size. Sprint bands
-- also need ObbyKit.RunUp studs of take-off pad along the jump; a Beam step (onto or off a string
-- bridge) must touch and be level. Layer 1's Loop climb is audit(1). Returns the list and whether
-- all pass.
function GrayboxBuilder.auditZones(layerIndex)
	local layout = Layouts["Layer" .. layerIndex]
	local layer = layerFolder(layout)
	local jumps, allOk = {}, true
	for _, zone in layout.zones or {} do
		local pads = table.clone(zone.pads)
		for _, nook in zone.nooks do
			if not table.find(pads, nook) then
				table.insert(pads, nook)
			end
		end
		for _, pad in pads do
			if not pad.from or pad.onIsland then
				continue
			end
			local a = layer:FindFirstChild(pad.from, true)
			local b = layer:FindFirstChild(pad.name, true)
			local gap, rise, landing = measure(a, b)
			local band = ObbyKit.Bands[pad.band]
			local limit = if band.ride then band.maxGap else ObbyKit.maxGapFor(pad.band, rise)
			local ok, runUp
			if band.ride then
				ok = gap <= band.maxGap and rise > 0 and rise <= band.maxRise and landing >= band.minLanding
			elseif band.walk then
				ok = math.abs(gap) <= 0.05 and math.abs(rise) <= 0.05 and landing >= band.minLanding
			else
				ok = gap >= band.minGap - 0.01 and limit ~= nil and gap <= limit + 0.01 and landing >= band.minLanding
				if band.sprint then
					local d = b.Position - a.Position
					runUp = if math.abs(d.X) > math.abs(d.Z) then a.Size.X else a.Size.Z
					ok = ok and runUp >= ObbyKit.RunUp
				end
			end
			allOk = allOk and ok
			table.insert(jumps, {
				zone = zone.name,
				from = a.Name,
				to = b.Name,
				band = pad.band,
				gap = gap,
				rise = rise,
				landing = landing,
				limit = limit,
				runUp = runUp,
				ok = ok,
			})
		end
	end
	return jumps, allOk
end

-- Layer 2's tiers against its course, from the layout data and the tiers' outlines (Islands.placed):
--   - every rooftop stands on its tier (all four corners inside its outline, 1 stud in) and clear
--     of every higher tier's rock; every floating pad is clear of every tier above its top
--   - no two pieces overlap
--   - every hiding spot, stray nook, deposit box and way-down landing is on its tier's open meadow:
--     inside its outline, clear of higher tiers, and 10+ studs from any rooftop (hiding spots need
--     open floor for the decoys)
--   - shortcuts: two course pads 3+ steps apart, at most 9.5 apart and at most 7 higher, flagged
--     (not a failure; for the report)
-- Returns a report { problems = {...}, shortcuts = {...} } and whether there are no problems.
function GrayboxBuilder.auditTiers(layerIndex)
	assert(layerIndex == 2, "only layer 2 has tiers")
	local layout = Layouts.Layer2
	local tiers = {}
	for _, name in Islands.Order.Layer2 do
		table.insert(tiers, Islands.placed("Layer2", name))
	end
	local function inside(tier, x, z, margin)
		for _, lobe in tier.lobes do
			if (x - lobe[1]) ^ 2 + (z - lobe[2]) ^ 2 <= (lobe[3] - margin) ^ 2 then
				return true
			end
		end
		return false
	end
	local function corners(pad)
		local hx, hz = pad.sx / 2, pad.sz / 2
		return {
			{ pad.x - hx, pad.z - hz },
			{ pad.x + hx, pad.z - hz },
			{ pad.x - hx, pad.z + hz },
			{ pad.x + hx, pad.z + hz },
			{ pad.x, pad.z },
		}
	end
	local problems, shortcuts = {}, {}
	local all = {}
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			table.insert(all, pad)
		end
	end
	for _, pad in all do
		if pad.bottom then
			local own
			for _, tier in tiers do
				if math.abs(tier.top - pad.bottom) < 0.01 then
					own = tier
				end
			end
			if not own then
				table.insert(problems, pad.name .. ": no tier at its street height")
				continue
			end
			for _, c in corners(pad) do
				if not inside(own, c[1], c[2], 1) then
					table.insert(
						problems,
						string.format("%s: corner (%.0f, %.0f) off %s", pad.name, c[1], c[2], own.name)
					)
					break
				end
			end
		end
		local bottom = pad.bottom or (pad.top - 3)
		for _, tier in tiers do
			-- Ledges and the rest pad sit on a rim on purpose: only check what's above their top.
			if tier.top > bottom + 0.01 and not (pad.checkpoint and tier.top <= pad.top + 0.01) then
				for _, c in corners(pad) do
					if inside(tier, c[1], c[2], -1) then
						table.insert(problems, string.format("%s: inside %s's rock", pad.name, tier.name))
						break
					end
				end
			end
		end
	end
	-- Overlaps between pieces.
	for i = 1, #all do
		for j = i + 1, #all do
			local a, b = all[i], all[j]
			local ox = math.min(a.x + a.sx / 2, b.x + b.sx / 2) - math.max(a.x - a.sx / 2, b.x - b.sx / 2)
			local oz = math.min(a.z + a.sz / 2, b.z + b.sz / 2) - math.max(a.z - a.sz / 2, b.z - b.sz / 2)
			local ay0, by0 = a.bottom or a.top - 3, b.bottom or b.top - 3
			local oy = math.min(a.top, b.top) - math.max(ay0, by0)
			if ox > 0.01 and oz > 0.01 and oy > 0.01 then
				table.insert(problems, string.format("%s overlaps %s", a.name, b.name))
			end
		end
	end
	-- Spots on open meadow.
	local function onMeadow(what: string, tierName: string, x: number, z: number, clear: number)
		local own
		for _, tier in tiers do
			if tier.name == tierName then
				own = tier
			end
		end
		if not inside(own, x, z, 4) then
			table.insert(problems, string.format("%s: off %s", what, tierName))
		end
		for _, tier in tiers do
			if tier.top > own.top and inside(tier, x, z, -4) then
				table.insert(problems, string.format("%s: inside %s's rock", what, tier.name))
			end
		end
		for _, pad in all do
			local dx = math.max(math.abs(x - pad.x) - pad.sx / 2, 0)
			local dz = math.max(math.abs(z - pad.z) - pad.sz / 2, 0)
			if math.sqrt(dx * dx + dz * dz) < clear and (pad.bottom or pad.top - 3) <= own.top + 12 then
				table.insert(problems, string.format("%s: %.1f from %s", what, math.sqrt(dx * dx + dz * dz), pad.name))
			end
		end
	end
	local tierAt = {}
	for _, tier in tiers do
		tierAt[tier.top] = tier.name
	end
	for name, spots in layout.hideSpots do
		for i, spot in spots do
			onMeadow(string.format("hide spot %s%d", name, i), name, spot[1], spot[2], 10)
		end
	end
	for _, zone in layout.zones do
		for _, nook in zone.nooks do
			if not nook.cave then
				onMeadow(nook.name, tierAt[nook.top], nook.x, nook.z, 6)
			end
		end
		local land = zone.wayDown.dropTo
		onMeadow(zone.wayDown.name .. " landing", tierAt[land.Y], land.X, land.Z, 4)
	end
	-- The hidden cave (Layouts.Layer2.cave): sealed under the tier above. Every point of its roof
	-- (and its tunnels' far ends) is 4+ inside the upper tier's rock and 20+ under its top, so it
	-- never opens onto the terrace; and no pad a player could reach is near the boulders.
	if layout.cave then
		local cave = layout.cave
		local own, above
		for i, tier in tiers do
			if tier.top == cave.entrance.Y then
				own = tier
				above = tiers[i + 1]
			end
		end
		local roofY = cave.entrance.Y + cave.height
		for a = 0, 330, 30 do
			local x = cave.centre.X + math.cos(math.rad(a)) * cave.radius
			local z = cave.centre.Z + math.sin(math.rad(a)) * cave.radius
			if not (above and inside(above, x, z, 4)) then
				table.insert(
					problems,
					string.format("cave wall at (%.0f, %.0f) not under %s", x, z, above and above.name or "?")
				)
			end
		end
		if above and roofY > above.top - 20 then
			table.insert(problems, string.format("cave roof %.0f within 20 of %s", roofY, above.name))
		end
		for _, b in cave.boulders do
			local p = cave.entrance + cave.forward * b.at[1] + cave.right * b.at[2]
			local topY = cave.entrance.Y + b.y + b.r
			for _, pad in all do
				local dx = math.max(math.abs(p.X - pad.x) - pad.sx / 2 - b.r, 0)
				local dz = math.max(math.abs(p.Z - pad.z) - pad.sz / 2 - b.r, 0)
				if pad.top <= topY + 7.5 and pad.top >= own.top and math.sqrt(dx * dx + dz * dz) < 14 then
					table.insert(problems, string.format("cave boulder near %s", pad.name))
				end
			end
		end
	end
	for _, box in layout.depositBoxes do
		onMeadow("deposit box " .. box.zone, tierAt[box.top], box.x, box.z, 3)
	end
	if layout.liftCloud then
		local lift = layout.liftCloud
		onMeadow(lift.name, "Shoulders", lift.x, lift.z, 8)
	end
	-- Houses (Layouts.houses): on their tier's meadow, overlapping nothing, and unable to skip a
	-- jump: a wing stays 4.5 below its rooftop (ridge 1.5 below) and 12+ from every pad a player on
	-- it could reach (bar its rooftop and that rooftop's two neighbours, which it may not touch); a
	-- cluster house stays 14+ from every such pad. Hiding spots keep 10+ studs of open floor.
	local byName = { [layout.landing.name] = layout.landing }
	for _, pad in all do
		byName[pad.name] = pad
	end
	local function halfExtents(h)
		local c, s = math.abs(math.cos(math.rad(h.yaw))), math.abs(math.sin(math.rad(h.yaw)))
		local r = h.reach or 0 -- a corner turret, proud of the footprint
		return c * h.sx / 2 + s * h.sz / 2 + r, s * h.sx / 2 + c * h.sz / 2 + r
	end
	local pads = table.clone(all)
	table.insert(pads, layout.landing)
	local houses = layout.houses or {}
	for i, h in houses do
		local hx, hz = halfExtents(h)
		local own
		for _, tier in tiers do
			if tier.name == h.tier then
				own = tier
			end
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 } } do
			local px, pz = h.x + c[1] * hx, h.z + c[2] * hz
			if not inside(own, px, pz, 0.5) then
				table.insert(problems, string.format("%s: off %s", h.name, h.tier))
				break
			end
			local hit = false
			for _, tier in tiers do
				if tier.top > own.top and inside(tier, px, pz, -0.5) then
					table.insert(problems, string.format("%s: inside %s's rock", h.name, tier.name))
					hit = true
				end
			end
			if hit then
				break
			end
		end
		local near = {}
		for _, name in h.near or {} do
			near[name] = true
		end
		if h.kind == "wing" then
			local roof = byName[h.of]
			if h.top > roof.top - 4.5 + 0.01 or h.ridge > roof.top - 1.5 + 0.01 then
				table.insert(problems, string.format("%s: too tall for %s", h.name, h.of))
			end
		end
		local clear = if h.kind == "wing" then layout.houseClear.wing else layout.houseClear.house
		for _, pad in pads do
			if pad.name == h.of then
				continue
			end
			local dx = math.max(math.abs(h.x - pad.x) - hx - pad.sx / 2, 0)
			local dz = math.max(math.abs(h.z - pad.z) - hz - pad.sz / 2, 0)
			local gap = math.sqrt(dx * dx + dz * dz)
			if near[pad.name] then
				if gap < 1.5 - 0.01 then
					table.insert(problems, string.format("%s: touches %s", h.name, pad.name))
				end
			elseif pad.top <= h.ridge + 7.5 and pad.top >= h.bottom and gap < clear - 0.01 then
				table.insert(problems, string.format("%s: %.1f from %s (needs %d)", h.name, gap, pad.name, clear))
			end
		end
		for j = i + 1, #houses do
			local o = houses[j]
			local ox, oz = halfExtents(o)
			if math.abs(h.x - o.x) < hx + ox and math.abs(h.z - o.z) < hz + oz then
				table.insert(problems, string.format("%s overlaps %s", h.name, o.name))
			end
		end
		for name, spots in layout.hideSpots do
			for k, spot in spots do
				local dx = math.max(math.abs(spot[1] - h.x) - hx, 0)
				local dz = math.max(math.abs(spot[2] - h.z) - hz, 0)
				if name == h.tier and dx * dx + dz * dz < 100 then
					table.insert(problems, string.format("%s: on hide spot %s%d", h.name, name, k))
				end
			end
		end
	end
	-- Alleys (Layouts.alleys): flat pavers on their tier, clear of the tier above, and no house on
	-- them (crates only in their nook). Crates are in layout.houses, so they had the house checks.
	for _, piece in layout.alleys or {} do
		local label = string.format("%s alley %s at (%.0f, %.0f)", piece.cluster, piece.kind, piece.x, piece.z)
		local own
		for _, tier in tiers do
			if tier.name == piece.tier then
				own = tier
			end
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 } } do
			local px, pz = piece.x + c[1] * piece.sx / 2, piece.z + c[2] * piece.sz / 2
			if not inside(own, px, pz, 0.5) then
				table.insert(problems, label .. ": off " .. piece.tier)
				break
			end
			local hit = false
			for _, tier in tiers do
				if tier.top > own.top and inside(tier, px, pz, -0.5) then
					table.insert(problems, string.format("%s: inside %s's rock", label, tier.name))
					hit = true
				end
			end
			if hit then
				break
			end
		end
		for _, h in houses do
			local hx, hz = halfExtents(h)
			if
				math.abs(h.x - piece.x) < hx + piece.sx / 2 - 0.01
				and math.abs(h.z - piece.z) < hz + piece.sz / 2 - 0.01
				and not (h.kind == "crate" and piece.kind == "nook")
			then
				table.insert(problems, string.format("%s: %s stands on it", label, h.name))
			end
		end
	end
	-- The Summit's spiral round the peak (Layouts.Layer2.peakShelves, peakOutcrops): no pad in the
	-- rock or under an outcrop, and no way to skip 2+ pads, either by jumping (or dropping) from a
	-- pad to one 3+ further on (say from one lap to the next), or by getting onto a rock surface (a
	-- shelf step, an outcrop, the shoulders or the peak top) from one pad and off it onto a pad 3+
	-- further on. Reach is generous: SprintTight's 11.5 plus 2 on the flat, scaled by the time in
	-- the air for a rise (up to the 7.2 jump height, plus 0.3) or a drop. Terrain comes out up to 2
	-- studs above its fill, so a rock top counts 2 higher.
	local summitZone
	for _, zone in layout.zones do
		if zone.name == "Summit" and layout.peakShelves then
			summitZone = zone
		end
	end
	local checked = { pairs = 0, surfaces = 0 }
	if summitZone then
		local V = math.sqrt(2 * Workspace.Gravity * 7.5)
		local function air(rise: number): number?
			local d = V * V - 2 * Workspace.Gravity * rise
			return if d < 0 then nil else (V + math.sqrt(d)) / Workspace.Gravity
		end
		local AIR0 = air(0)
		local function reach(rise: number): number?
			local t = air(rise)
			return t and 13.5 * t / AIR0
		end
		local function quad(cx, cz, yaw, hx, hz)
			local ax, az = math.cos(yaw), -math.sin(yaw)
			local bx, bz = math.sin(yaw), math.cos(yaw)
			return {
				{ cx + ax * hx + bx * hz, cz + az * hx + bz * hz },
				{ cx - ax * hx + bx * hz, cz - az * hx + bz * hz },
				{ cx - ax * hx - bx * hz, cz - az * hx - bz * hz },
				{ cx + ax * hx - bx * hz, cz + az * hx - bz * hz },
			}
		end
		local function segDist(px, pz, a, b)
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((px - a[1]) * dx + (pz - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			return math.sqrt((px - a[1] - t * dx) ^ 2 + (pz - a[2] - t * dz) ^ 2)
		end
		local function cross(o, a, b)
			return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
		end
		local function inQuad(p, q)
			local sign = 0
			for i = 1, 4 do
				local c = cross(q[i], q[i % 4 + 1], p)
				if c ~= 0 then
					if sign == 0 then
						sign = math.sign(c)
					elseif math.sign(c) ~= sign then
						return false
					end
				end
			end
			return true
		end
		local function quadDist(A, B): number
			for _, p in A do
				if inQuad(p, B) then
					return 0
				end
			end
			for _, p in B do
				if inQuad(p, A) then
					return 0
				end
			end
			local best = math.huge
			for i = 1, 4 do
				local a1, a2 = A[i], A[i % 4 + 1]
				for j = 1, 4 do
					local b1, b2 = B[j], B[j % 4 + 1]
					local d1, d2 = cross(a1, a2, b1), cross(a1, a2, b2)
					local d3, d4 = cross(b1, b2, a1), cross(b1, b2, a2)
					if d1 * d2 < 0 and d3 * d4 < 0 then
						return 0
					end
					best = math.min(best, segDist(a1[1], a1[2], b1, b2), segDist(b1[1], b1[2], a1, a2))
				end
			end
			return best
		end
		local function circleDist(A, cx, cz, r): number
			local p = { cx, cz }
			if inQuad(p, A) then
				return 0
			end
			local best = math.huge
			for i = 1, 4 do
				best = math.min(best, segDist(cx, cz, A[i], A[i % 4 + 1]))
			end
			return math.max(best - r, 0)
		end
		local route = { byName[summitZone.pads[1].from] }
		for _, pad in summitZone.pads do
			table.insert(route, pad)
		end
		local padQuads = {}
		for i, pad in route do
			padQuads[i] = quad(pad.x, pad.z, 0, pad.sx / 2, pad.sz / 2)
		end
		-- Pad to pad.
		for i = 1, #route do
			for j = i + 3, #route do
				checked.pairs += 1
				local r = reach(route[j].top - route[i].top)
				local d = quadDist(padQuads[i], padQuads[j])
				if r and d <= r then
					table.insert(
						problems,
						string.format(
							"Summit skip: %s -> %s (skips %d): %.1f apart, rise %.1f (reach %.1f)",
							route[i].name,
							route[j].name,
							j - i - 1,
							d,
							route[j].top - route[i].top,
							r
						)
					)
				end
			end
		end
		-- Rock surfaces.
		local surfaces = {}
		for _, list in { layout.peakShelves, layout.peakOutcrops or {}, layout.peakSkirt or {} } do
			for _, rock in list do
				table.insert(surfaces, {
					name = rock.name,
					top = rock.top + 2,
					bottom = rock.bottom,
					quad = quad(rock.x, rock.z, rock.yaw, rock.length / 2, rock.width / 2),
					outcrop = list == layout.peakOutcrops,
				})
			end
		end
		for _, tier in tiers do
			if tier.name == "Shoulders" or tier.name == "Peak" then
				table.insert(surfaces, { name = tier.name, top = tier.top, lobes = tier.lobes })
			end
		end
		for _, surface in surfaces do
			checked.surfaces += 1
			local firstOn, lastOff
			for i, pad in route do
				local d
				if surface.lobes then
					d = math.huge
					for _, lobe in surface.lobes do
						d = math.min(d, circleDist(padQuads[i], lobe[1], lobe[2], lobe[3]))
					end
				else
					d = quadDist(padQuads[i], surface.quad)
					local low = pad.bottom or pad.top - 3
					if d < 1 and low < surface.top and pad.top > surface.bottom then
						table.insert(problems, string.format("%s: in the rock of %s", pad.name, surface.name))
					end
					if surface.outcrop and d < 2 and surface.bottom < pad.top + 14 then
						table.insert(problems, string.format("%s: %s is over it", pad.name, surface.name))
					end
				end
				local on = reach(surface.top - pad.top)
				if on and d <= on and not firstOn then
					firstOn = i
				end
				local off = reach(pad.top - surface.top)
				if off and d <= off then
					lastOff = i
				end
			end
			if firstOn and lastOff and lastOff - firstOn >= 3 then
				table.insert(
					problems,
					string.format(
						"Summit skip via %s (top %.0f): on from %s, off onto %s",
						surface.name,
						surface.top,
						route[firstOn].name,
						route[lastOff].name
					)
				)
			end
		end
	end
	-- Shortcuts.
	for i = 1, #all do
		for j = i + 3, #all do
			local a, b = all[i], all[j]
			if a.beam or b.beam then
				continue
			end
			local gx = math.max(math.abs(a.x - b.x) - (a.sx + b.sx) / 2, 0)
			local gz = math.max(math.abs(a.z - b.z) - (a.sz + b.sz) / 2, 0)
			local gap = math.max(gx, gz)
			local rise = b.top - a.top
			if gap <= 9.5 and rise <= 7 and rise > -40 then
				table.insert(
					shortcuts,
					string.format("%s -> %s (skips %d): gap %.1f, rise %.1f", a.name, b.name, j - i - 1, gap, rise)
				)
			end
		end
	end
	return { problems = problems, shortcuts = shortcuts, summitChecks = checked }, #problems == 0
end

-- The lake's Giant Cloud Mound can never skip the course: the top of a bounce (from the built
-- trampoline, plus how high a character's feet already are) stays under the lowest plateau's meadow
-- minus a margin, and the nearest plateau rim is farther than any drift in the air at sprint speed
-- (Config.Abilities.Sprint, or 30 if that is lower) for the whole bounce. Returns a report and whether both hold.
function GrayboxBuilder.auditLake(layerIndex)
	local layout = Layouts["Layer" .. layerIndex]
	if not layout.mound then
		return {}, true
	end
	local layer = layerFolder(layout)
	local trampoline = layer:FindFirstChild("MoundTrampoline", true)
	assert(trampoline, "no MoundTrampoline built")
	local g = Workspace.Gravity
	local top = trampoline:GetAttribute("TopY")
	local rise = trampoline:GetAttribute("BounceHeight")
	local apex = top + rise
	local airTime = 2 * math.sqrt(2 * rise / g)
	local speed = math.max(Config.Abilities.Sprint.Speed, 30)
	local drift = speed * airTime
	local lowestTop, nearestRim = math.huge, math.huge
	for _, name in Islands.Order.Layer1 do
		local island = Islands.placed("Layer1", name)
		lowestTop = math.min(lowestTop, island.top)
		for _, lobe in island.lobes do
			local d = math.sqrt((lobe[1] - trampoline.Position.X) ^ 2 + (lobe[2] - trampoline.Position.Z) ^ 2) - lobe[3]
			nearestRim = math.min(nearestRim, d)
		end
	end
	local heightOk = apex < lowestTop - 6
	local reachOk = nearestRim > drift + trampoline.Size.Y
	return {
		apex = apex,
		lowestPlateau = lowestTop,
		nearestRim = nearestRim,
		drift = drift,
		heightOk = heightOk,
		reachOk = reachOk,
	},
		heightOk and reachOk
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
	local layout = Layouts["Layer" .. layerIndex]
	if not layout.fastDrop or not layout.safePath then
		return {}, true -- layout B: no fast drop
	end
	local layer = layerFolder(layout)
	local parts = {
		if layout.fastStart
			then layer.Gates:FindFirstChild(layout.fastStart)
			else layer.Climb:FindFirstChild(layout.climb[#layout.climb].name),
	}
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
