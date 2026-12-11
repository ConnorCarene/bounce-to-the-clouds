--[[
	HubDecor: the paths and props on the hub's ground disc (built by HubGround.build into
	Workspace.HubGround.Decor).

	- A paved ring round the plaza with a rose border, a ring road in front of the twelve nest plots
	  with a short spur to each, spokes from the plaza east, south and west, a path to the Loop's
	  start pad, and paving along the safe path's and fast drop's walk-home lanes.
	- Props from the canal-house kit (street lamps, planters), plus simple wooden benches, round
	  flower beds with a little tree, bushes and trees out by the cloud edge, and flower patches.

	Directions are degrees clockwise from north (-Z, where Nest01 sits): 90 is east (+X).
	Paths sit a few hundredths of a stud apart in height so overlapping ones never flicker, all
	below the plaza's and the plots' tops (0.4). Flowers, bushes and leaves don't collide; trunks,
	lamps, planters and benches do. Every prop keeps clear of the pens (built at run time, so
	their footprints are worked out here from Config.Pen), the plots, the walk-home lanes, the
	Loop's start and anything already standing on the ground (stalls, NPCs, showcases).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local CanalHouses = require(script.Parent.CanalHouses)

local HubDecor = {}

local COLORS = {
	paver = Color3.fromRGB(230, 218, 194),
	paverLight = Color3.fromRGB(240, 232, 214),
	border = Color3.fromRGB(232, 163, 154),
	soil = Color3.fromRGB(150, 110, 78),
	bedEdge = Color3.fromRGB(214, 200, 174),
	trunk = Color3.fromRGB(122, 86, 60),
	wood = Color3.fromRGB(184, 136, 92),
	leaves = { Color3.fromRGB(104, 178, 84), Color3.fromRGB(138, 202, 98), Color3.fromRGB(120, 190, 120) },
	bush = { Color3.fromRGB(96, 168, 92), Color3.fromRGB(116, 184, 100) },
	flowers = {
		Color3.fromRGB(255, 190, 215),
		Color3.fromRGB(255, 226, 120),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(200, 180, 240),
		Color3.fromRGB(250, 160, 150),
	},
}

-- Ring road and plaza ring radii, studs.
local PLAZA_RADIUS = 30
local PLAZA_RING = 45
local ROAD_INNER, ROAD_OUTER = 112, 124
local PLOT_FRONT = 140

local rng: Random = Random.new(20261212)

local function polar(degrees: number, r: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(r * math.sin(a), 0, -r * math.cos(a))
end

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

local function soft(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- An upright disc (cylinders run along X) with its top at `top`.
local function disc(name: string, center: Vector3, radius: number, top: number, color, material, parent): BasePart
	return part({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, radius * 2, radius * 2),
		CFrame = CFrame.new(center.X, top - 0.2, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- Keep-out checks ---------------------------------------------------------------------------------

local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector2.new(b.X - a.X, b.Z - a.Z)
	local ap = Vector2.new(p.X - a.X, p.Z - a.Z)
	local t = if ab.Magnitude > 0 then math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (ap - ab * t).Magnitude
end

local paths: { { a: Vector3, b: Vector3, half: number } } = {}
local rects: { { cf: CFrame, hw: number, hd: number } } = {}
local spots: { { at: Vector3, r: number } } = {}
local lanes: { { a: Vector3, b: Vector3 } } = {}

-- Pens and plots: the pen sits on the plot's right-hand side (its local +X), BackShift behind it.
local function collectRects()
	local nests = Workspace:FindFirstChild("Graybox")
	nests = nests and nests:FindFirstChild("Hub")
	nests = nests and nests:FindFirstChild("NestPlots")
	if not nests then
		return
	end
	local width, depth = 0, 0
	for _, tier in Config.Pen.Tiers do
		width = math.max(width, tier.Size.X)
		depth = math.max(depth, tier.Size.Y)
	end
	for _, plot in nests:GetChildren() do
		if plot:IsA("BasePart") then
			table.insert(rects, { cf = plot.CFrame, hw = plot.Size.X / 2, hd = plot.Size.Z / 2 })
			local centerX = plot.Size.X / 2 + Config.Pen.Gap + width / 2
			table.insert(rects, {
				cf = plot.CFrame * CFrame.new(centerX, 0, Config.Pen.BackShift),
				hw = width / 2 + 1,
				hd = depth / 2 + 1,
			})
		end
	end
end

local function inRects(p: Vector3, margin: number): boolean
	for _, rect in rects do
		local l = rect.cf:PointToObjectSpace(Vector3.new(p.X, rect.cf.Position.Y, p.Z))
		if math.abs(l.X) < rect.hw + margin and math.abs(l.Z) < rect.hd + margin then
			return true
		end
	end
	return false
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

-- Something already standing on the ground here (a stall, an NPC, a showcase critter, a pad)?
local function occupied(p: Vector3, radius: number, ignore: { Instance }): boolean
	overlap.FilterDescendantsInstances = ignore
	local hits = Workspace:GetPartBoundsInBox(CFrame.new(p.X, 3, p.Z), Vector3.new(radius * 2, 5, radius * 2), overlap)
	for _, hit in hits do
		if hit.Position.Y + hit.Size.Y / 2 > 0.5 and hit.Transparency < 1 then
			return true
		end
	end
	return false
end

-- Free for a prop of this radius: off every path (by `pathMargin`), pen, plot, lane, spot and
-- anything standing on the ground, and inside the wall.
local function free(p: Vector3, radius: number, pathMargin: number, ignore: { Instance }): boolean
	local flat = Vector2.new(p.X, p.Z).Magnitude
	if flat < PLAZA_RADIUS + radius or flat > Config.HubGround.WallRadius - 6 - radius then
		return false
	end
	for _, path in paths do
		if segmentDistance(p, path.a, path.b) < path.half + radius + pathMargin then
			return false
		end
	end
	for _, lane in lanes do
		if segmentDistance(p, lane.a, lane.b) < 6 + radius then
			return false
		end
	end
	for _, spot in spots do
		if (Vector2.new(p.X - spot.at.X, p.Z - spot.at.Z)).Magnitude < spot.r + radius then
			return false
		end
	end
	return not inRects(p, radius + 2) and not occupied(p, radius, ignore)
end

-- Paths -------------------------------------------------------------------------------------------

local pathCount = 0

-- A flat paved strip from a to b. Each strip sits a hair higher than the last (up to 0.06 over
-- 0.12), so overlapping strips never share a plane.
local function slab(name: string, a: Vector3, b: Vector3, width: number, color, parent, noKeep: boolean?)
	pathCount += 1
	local top = 0.12 + (pathCount % 7) * 0.01
	local flatA, flatB = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	local length = (flatB - flatA).Magnitude
	part({
		Name = name,
		Size = Vector3.new(width, 0.4, length + width * 0.3),
		CFrame = CFrame.lookAt((flatA + flatB) / 2, flatB) + Vector3.new(0, top - 0.2, 0),
		Color = color,
		Material = Enum.Material.Cobblestone,
		CastShadow = false,
		Parent = parent,
	})
	if not noKeep then
		table.insert(paths, { a = flatA, b = flatB, half = width / 2 })
	end
end

local function polyline(name: string, points: { Vector3 }, width: number, color, parent)
	for i = 1, #points - 1 do
		slab(name, points[i], points[i + 1], width, color, parent)
	end
end

local function buildPaths(parent: Instance)
	local folderPaths = folder("Paths", parent)
	-- The plaza's ring: a rose border, then cream paving out to the plaza's edge.
	disc("PlazaBorder", Vector3.zero, PLAZA_RING + 1.5, 0.1, COLORS.border, Enum.Material.Brick, folderPaths)
	disc("PlazaRing", Vector3.zero, PLAZA_RING, 0.12, COLORS.paver, Enum.Material.Cobblestone, folderPaths)

	-- The ring road in front of the plots.
	local mid, width = (ROAD_INNER + ROAD_OUTER) / 2, ROAD_OUTER - ROAD_INNER
	local segments = 72
	for i = 0, segments - 1 do
		local a0, a1 = i * 360 / segments, (i + 1) * 360 / segments
		slab("RingRoad", polar(a0, mid), polar(a1, mid), width, COLORS.paver, folderPaths)
	end
	-- A spur to each plot's front edge.
	for i = 0, 11 do
		slab("PlotSpur", polar(i * 30, ROAD_OUTER - 1), polar(i * 30, PLOT_FRONT + 1), 6, COLORS.paver, folderPaths)
	end
	-- Spokes from the plaza ring to the ring road: east, south (behind the spawn) and west. North
	-- is the stalls' backs and the walk-home lanes.
	for _, angle in { 90, 180, 270 } do
		slab("Spoke", polar(angle, PLAZA_RING - 1), polar(angle, ROAD_INNER + 1), 10, COLORS.paver, folderPaths)
	end
	-- The path to the Loop's start pad, between Nest12 and Nest01's pen.
	local graybox = Workspace:FindFirstChild("Graybox")
	local start = graybox and graybox:FindFirstChild("Climb00_Start", true) :: BasePart?
	if start and start:IsA("BasePart") then
		local pad = start.Position
		polyline(
			"LoopPath",
			{ polar(338, mid), polar(339, 176), Vector3.new(pad.X, 0, pad.Z) },
			6,
			COLORS.paver,
			folderPaths
		)
		table.insert(spots, { at = pad, r = math.max(start.Size.X, start.Size.Z) / 2 + 3 })
	end
	-- Paving along the walk-home lanes, from the safe path's and the fast drop's landings.
	local layout = Layouts.Layer1
	for _, lane in { layout.safeLane, layout.fastLane } do
		if lane then
			for i = 1, #lane - 1 do
				slab("HomeLane", lane[i], lane[i + 1], 9, COLORS.paverLight, folderPaths)
				table.insert(lanes, { a = lane[i], b = lane[i + 1] })
			end
		end
	end
	for _, drop in layout.homeDrops or {} do
		table.insert(spots, { at = (drop.min + drop.max) / 2, r = 12 })
	end
end

-- Props -------------------------------------------------------------------------------------------

local function bench(at: Vector3, facing: Vector3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "Bench"
	local cf = CFrame.lookAt(at, Vector3.new(facing.X, at.Y, facing.Z))
	local function plank(offset: Vector3, size: Vector3, color)
		part({
			Name = "Plank",
			Size = size,
			CFrame = cf * CFrame.new(offset),
			Color = color,
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	plank(Vector3.new(0, 1.6, 0), Vector3.new(6, 0.4, 1.8), COLORS.wood)
	plank(Vector3.new(0, 2.8, 0.85), Vector3.new(6, 1.6, 0.3), COLORS.wood)
	for _, x in { -2.5, 2.5 } do
		plank(Vector3.new(x, 0.75, 0), Vector3.new(0.4, 1.5, 1.6), COLORS.trunk)
	end
	m.Parent = parent
end

local function tree(at: Vector3, size: number, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local height = 6 * size
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, 1.2 * size, 1.2 * size),
		CFrame = CFrame.new(at.X, height / 2, at.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = COLORS.trunk,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	for i = 1, 3 do
		local d = rng:NextNumber(5, 7) * size
		local offset = Vector3.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(-0.5, 1.5), rng:NextNumber(-1.5, 1.5))
			* size
		soft(part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * d,
			Position = Vector3.new(at.X, height + (i - 1) * 0.6 * size, at.Z) + offset,
			Color = COLORS.leaves[rng:NextInteger(1, #COLORS.leaves)],
			Material = Enum.Material.SmoothPlastic,
			Parent = m,
		}))
	end
	m.Parent = parent
end

local function bush(at: Vector3, size: number, parent: Instance)
	for _ = 1, rng:NextInteger(2, 3) do
		local d = rng:NextNumber(2.5, 4) * size
		soft(part({
			Name = "Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * d,
			Position = at + Vector3.new(rng:NextNumber(-1.5, 1.5) * size, d * 0.3, rng:NextNumber(-1.5, 1.5) * size),
			Color = COLORS.bush[rng:NextInteger(1, #COLORS.bush)],
			Parent = parent,
		}))
	end
end

local function flowers(at: Vector3, radius: number, count: number, parent: Instance, baseTop: number)
	local color = COLORS.flowers[rng:NextInteger(1, #COLORS.flowers)]
	for _ = 1, count do
		local a = rng:NextNumber(0, 2 * math.pi)
		local r = math.sqrt(rng:NextNumber()) * radius
		if rng:NextNumber() < 0.35 then
			color = COLORS.flowers[rng:NextInteger(1, #COLORS.flowers)]
		end
		local d = rng:NextNumber(0.9, 1.4)
		soft(part({
			Name = "Flower",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * d,
			Position = at + Vector3.new(math.cos(a) * r, baseTop + d * 0.45, math.sin(a) * r),
			Color = color,
			CastShadow = false,
			Parent = parent,
		}))
	end
end

-- A round bed: a cream edge, soil, a little tree in the middle and flowers round it.
local function flowerBed(at: Vector3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "FlowerBed"
	disc("Edge", at, 8, 0.45, COLORS.bedEdge, Enum.Material.Cobblestone, m)
	disc("Soil", at, 7, 0.55, COLORS.soil, Enum.Material.Ground, m)
	tree(at, 0.8, m)
	flowers(at, 6.2, 26, m, 0.55)
	m.Parent = parent
end

local function buildProps(parent: Instance, ignore: { Instance })
	local props = folder("Props", parent)
	local placed = 0
	local function try(p: Vector3, radius: number, margin: number, place: () -> ())
		if free(p, radius, margin, ignore) then
			place()
			table.insert(spots, { at = p, r = radius })
			placed += 1
		end
	end

	-- Street lamps: on the ring road's outer edge between the plots, along the spokes, and four on
	-- the plaza ring's edge.
	for i = 0, 11 do
		local p = polar(i * 30 + 15, ROAD_OUTER + 2)
		try(p, 1, -10, function()
			CanalHouses.prop("lamp", CFrame.lookAt(p, Vector3.zero), props)
		end)
	end
	for _, angle in { 90, 180, 270 } do
		for _, r in { 68, 96 } do
			for _, side in { -1, 1 } do
				local p = polar(angle, r) + polar(angle + 90, 7.5 * side)
				try(p, 1, -10, function()
					CanalHouses.prop("lamp", CFrame.lookAt(p, polar(angle, r)), props)
				end)
			end
		end
	end
	for _, angle in { 125, 235, 305 } do
		local p = polar(angle, PLAZA_RING + 3.5)
		try(p, 1, 0, function()
			CanalHouses.prop("lamp", CFrame.lookAt(p, Vector3.zero), props)
		end)
	end

	-- Planters flanking each spoke where it leaves the plaza ring.
	for _, angle in { 90, 180, 270 } do
		for _, side in { -1, 1 } do
			local p = polar(angle, PLAZA_RING + 4) + polar(angle + 90, 7.5 * side)
			try(p, 2, -10, function()
				CanalHouses.prop("planter", CFrame.lookAt(p, p + polar(angle, 1)), props)
			end)
		end
	end

	-- Benches on the plaza ring, facing the middle.
	for _, angle in { 115, 150, 210, 245 } do
		local p = polar(angle, PLAZA_RING - 5)
		if free(p, 3.5, -50, ignore) then
			bench(p, Vector3.zero, props)
			table.insert(spots, { at = p, r = 3.5 })
			placed += 1
		end
	end

	-- Flower beds with a tree, one in each quarter between the plaza and the ring road.
	for _, angle in { 45, 135, 225, 315 } do
		for _, nudge in { 0, 12, -12, 24, -24 } do
			local p = polar(angle + nudge, 80)
			if free(p, 8, 2, ignore) then
				flowerBed(p, props)
				table.insert(spots, { at = p, r = 8 })
				placed += 1
				break
			end
		end
	end

	-- Out by the cloud edge, between the plots: a tree or a bush clump, in turn.
	for i = 0, 11 do
		for _, r in { 214, 228, 200 } do
			local p = polar(i * 30 + 15 + rng:NextNumber(-3, 3), r)
			if free(p, 5, 2, ignore) then
				if i % 2 == 0 then
					tree(p, rng:NextNumber(1, 1.3), props)
				else
					bush(p, 1.3, props)
				end
				table.insert(spots, { at = p, r = 5 })
				placed += 1
				break
			end
		end
	end

	-- Bush clumps and flower patches dotted over the grass.
	for _ = 1, 36 do
		local r = if rng:NextNumber() < 0.5 then rng:NextNumber(52, 106) else rng:NextNumber(176, 240)
		local p = polar(rng:NextNumber(0, 360), r)
		if free(p, 3, 2, ignore) then
			if rng:NextNumber() < 0.35 then
				bush(p, rng:NextNumber(0.8, 1.1), props)
			else
				flowers(p, 2.5, rng:NextInteger(6, 10), props, 0)
			end
			table.insert(spots, { at = p, r = 3 })
			placed += 1
		end
	end
	return placed
end

-- Builds Decor under `root` (Workspace.HubGround, not yet parented). Returns the number of props.
function HubDecor.build(root: Instance): number
	rng = Random.new(20261212)
	pathCount = 0
	table.clear(paths)
	table.clear(rects)
	table.clear(spots)
	table.clear(lanes)
	collectRects()
	local decor = folder("Decor", root)
	buildPaths(decor)
	local ignore: { Instance } = { root }
	for _, name in { "Baseplate", "Terrain", "HubGround" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(ignore, found)
		end
	end
	return buildProps(decor, ignore)
end

return HubDecor
