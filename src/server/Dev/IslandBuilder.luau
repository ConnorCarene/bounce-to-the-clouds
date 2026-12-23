--[[
	IslandBuilder: builds the look of the big sky islands (docs/sky-islands-layer1.md) from
	ReplicatedStorage.Shared.Islands: terrain for each island (grass top, sandstone cliffs, rock
	spires underneath, hills, ponds), and parts for the stone paths, trees, buildings, waterfalls,
	cloud shrubs, flowers and the cloud sea. It also dresses the course's stepping stones (built by
	GrayboxBuilder) with rock undersides. Studio-only developer tool: the result is owned by the
	place, so run it in Edit mode and save the place.

	Run from the Studio command bar (Edit mode):
		require(game.ServerScriptService.Server.Dev.IslandBuilder).buildAll()
	buildAll() rebuilds Workspace.Graybox (the course and its gameplay pieces) first, then the islands
	in Workspace.SkyIslands. build() alone redoes only the islands' look. Both replace what's there,
	and the islands' terrain region is cleared first, so a rebuild after editing Islands.luau is clean.

	Everything here is scenery: gameplay (hiding spots, spawns, checkpoints, route zones, catch
	clouds) is GrayboxBuilder's, from the same data. Scenery parts that could get in the way of a
	jump (canopies, flowers, waterfalls, clouds) have no collision.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local CanalHouses = require(script.Parent.CanalHouses)
local ClimbDresser = require(script.Parent.ClimbDresser)
local MapTidy = require(script.Parent.MapTidy)
local NatureKit = require(script.Parent.NatureKit)
local SurveyFixes = require(script.Parent.SurveyFixes)

local IslandBuilder = {}

local terrain = Workspace.Terrain

local GRASS = Enum.Material.Grass
local CLIFF = Enum.Material.Sandstone
local SPIRE = Enum.Material.Rock
local WATER = Enum.Material.Water

-- Floor 1's palette: bright pastel meadow, warm cliffs (Islands' reference art).
local MATERIAL_COLORS = {
	[GRASS] = Color3.fromRGB(120, 196, 92),
	[CLIFF] = Color3.fromRGB(196, 156, 116),
	[SPIRE] = Color3.fromRGB(150, 128, 112),
}

local COLORS = {
	paver = Color3.fromRGB(222, 212, 192),
	trunk = Color3.fromRGB(122, 86, 60),
	leaves = { Color3.fromRGB(104, 178, 84), Color3.fromRGB(88, 160, 76), Color3.fromRGB(138, 202, 98) },
	pine = { Color3.fromRGB(62, 130, 84), Color3.fromRGB(76, 146, 92) },
	wall = Color3.fromRGB(246, 238, 220),
	timber = Color3.fromRGB(140, 98, 66),
	roof = Color3.fromRGB(214, 104, 82),
	roofBlue = Color3.fromRGB(92, 140, 200),
	barnWall = Color3.fromRGB(196, 78, 66),
	barnRoof = Color3.fromRGB(92, 82, 80),
	door = Color3.fromRGB(120, 82, 56),
	window = Color3.fromRGB(170, 215, 245),
	stone = Color3.fromRGB(190, 182, 170),
	cloud = Color3.fromRGB(248, 250, 255),
	cloudShade = Color3.fromRGB(232, 238, 250),
	water = Color3.fromRGB(150, 210, 250),
	foam = Color3.fromRGB(240, 250, 255),
	wheat = Color3.fromRGB(232, 204, 102),
	soil = Color3.fromRGB(150, 110, 78),
	hay = Color3.fromRGB(232, 200, 120),
	petal = Color3.fromRGB(255, 255, 255),
	petalPink = Color3.fromRGB(255, 190, 215),
	heart = Color3.fromRGB(255, 214, 72),
	sail = Color3.fromRGB(244, 234, 210),
	gazeboRoof = Color3.fromRGB(96, 170, 160),
	gold = Color3.fromRGB(240, 200, 90),
	boulder = Color3.fromRGB(176, 160, 146),
}

local rng = Random.new(20261209)

local PATH_WIDTH = 6

local function part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "ClassName" and key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent
	return p
end

-- Scenery that never blocks or catches anything.
local function ghost(props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return part(props)
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function ball(position: Vector3, diameter: number, color: Color3, parent: Instance, solid: boolean?): BasePart
	local props = {
		Name = "Ball",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * diameter,
		Position = position,
		Color = color,
		Parent = parent,
	}
	return if solid then part(props) else ghost(props)
end

-- A vertical cylinder part (Roblox cylinders run along X, so it's turned upright).
local function column(base: Vector3, height: number, diameter: number, color: Color3, parent: Instance, solid: boolean?)
	local props = {
		Name = "Column",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Parent = parent,
	}
	return if solid == false then ghost(props) else part(props)
end

local function jitter(amount: number): number
	return rng:NextNumber(-amount, amount)
end

-- Island geometry helpers ------------------------------------------------------------------------

local function insideLobes(island, x: number, z: number, margin: number?): boolean
	for _, lobe in island.lobes do
		local dx, dz = x - lobe[1], z - lobe[2]
		if dx * dx + dz * dz <= (lobe[3] - (margin or 0)) ^ 2 then
			return true
		end
	end
	return false
end

-- Height of the meadow (top plus any hill) at x, z.
local function groundY(island, x: number, z: number): number
	local y = island.top
	for _, hill in island.hills or {} do
		local d = math.sqrt((x - hill[1]) ^ 2 + (z - hill[2]) ^ 2)
		if d < hill[3] then
			y = math.max(y, island.top + hill[4] * (1 - (d / hill[3]) ^ 2))
		end
	end
	return y
end

local function bounds(island)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, lobe in island.lobes do
		minX = math.min(minX, lobe[1] - lobe[3])
		maxX = math.max(maxX, lobe[1] + lobe[3])
		minZ = math.min(minZ, lobe[2] - lobe[3])
		maxZ = math.max(maxZ, lobe[2] + lobe[3])
	end
	return minX, maxX, minZ, maxZ
end

-- Terrain ------------------------------------------------------------------------------------------

local function clearTerrain(island)
	local minX, maxX, minZ, maxZ = bounds(island)
	local hillTop = 0
	for _, hill in island.hills or {} do
		hillTop = math.max(hillTop, hill[4])
	end
	local bottom = island.top - island.depth - 8
	local top = island.top + hillTop + 8
	terrain:FillBlock(
		CFrame.new((minX + maxX) / 2, (bottom + top) / 2, (minZ + maxZ) / 2),
		Vector3.new(maxX - minX + 16, top - bottom, maxZ - minZ + 16),
		Enum.Material.Air
	)
end

local function buildTerrain(island)
	local top = island.top
	local depth = island.depth
	for _, lobe in island.lobes do
		local x, z, r = lobe[1], lobe[2], lobe[3]
		if lobe.down then
			-- A cliff between two plateaus (Layouts.cliffs): solid sandstone from the grass all the way
			-- down to the lower plateau's meadow, rock ribs down its face, and a short rocky cone under
			-- whatever part of it hangs past the lower plateau.
			local down = lobe.down
			terrain:FillCylinder(
				CFrame.new(x, top - 2 - down / 2, z),
				down,
				r - 0.5,
				if island.cap == "rock" then SPIRE else CLIFF
			)
			-- (Not on the bare peak: the Summit spirals round it, and its rock is laid out in
			-- Layouts.Layer2.peakShelves / peakOutcrops so the audit can check every ledge.)
			for _ = 1, if island.cap == "rock" then 0 else math.floor(r / 9) do
				local angle = rng:NextNumber(0, math.pi * 2)
				local length = rng:NextNumber(0.4, 0.9) * down
				local rib = rng:NextNumber(5, 10)
				terrain:FillCylinder(
					CFrame.new(
						x + math.cos(angle) * (r - rib * 0.6),
						top - 6 - length / 2,
						z + math.sin(angle) * (r - rib * 0.6)
					),
					length,
					rib,
					SPIRE
				)
			end
			local base = top - down
			for k = 1, 4 do
				local f = k / 4
				local reach = f * 60
				terrain:FillCylinder(
					CFrame.new(x + jitter(r * 0.05), base - reach / 2, z + jitter(r * 0.05)),
					reach,
					math.max(r * 0.9 * (1 - f) ^ 0.7, 2.5),
					SPIRE
				)
			end
			continue
		end
		-- Cliff body: a straight sandstone face below the grass, then nested cylinders, each deeper
		-- and narrower, that terrain smoothing rounds into a rocky cone. Nothing goes below
		-- top - depth.
		terrain:FillCylinder(CFrame.new(x, top - 6, z), 8, r - 0.5, CLIFF)
		local layers = 6
		for k = 1, layers do
			local f = k / layers
			local reach = 6 + f * (depth - 6)
			local radius = math.max(r * 0.95 * (1 - f) ^ 0.7, 2.5)
			local cx, cz = x + jitter(r * 0.06), z + jitter(r * 0.06)
			terrain:FillCylinder(
				CFrame.new(cx, top - 2 - reach / 2, cz),
				reach,
				radius,
				if f < 0.5 then CLIFF else SPIRE
			)
		end
		-- Hanging spires around the underside.
		for _ = 1, math.clamp(math.floor(r / 14), 2, 16) do
			local angle = rng:NextNumber(0, math.pi * 2)
			local dist = rng:NextNumber(0.3, 0.65) * r
			local sx, sz = x + math.cos(angle) * dist, z + math.sin(angle) * dist
			local length = rng:NextNumber(0.6, 0.95) * depth
			local radius = math.max(rng:NextNumber(0.14, 0.2) * r, 2.5)
			for k = 1, 3 do
				local f = k / 3
				local reach = 6 + f * (length - 6)
				terrain:FillCylinder(
					CFrame.new(sx, top - 2 - reach / 2, sz),
					reach,
					math.max(radius * (1 - f * 0.6), 2),
					SPIRE
				)
			end
		end
	end
	-- The grass top last, so it caps every lobe cleanly. Two voxels deep: flattenTop leaves the top
	-- voxel half full, and a half-full grass voxel over rock renders as rock (seen in Studio,
	-- 2026-12-09), so the one under it is grass too. On the rim it reads as a band of turf.
	local cap = if island.cap == "rock" then SPIRE else GRASS
	for _, lobe in island.lobes do
		terrain:FillCylinder(CFrame.new(lobe[1], top - 4, lobe[2]), 8, lobe[3], cap)
	end
	-- Hills: nested grass cylinders, each a stud taller and narrower (a dome that stays inside the
	-- island's outline).
	for _, hill in island.hills or {} do
		local x, z, r, h = hill[1], hill[2], hill[3], hill[4]
		for k = 1, h do
			local radius = r * math.sqrt(1 - (k - 1) / h)
			local height = k + 2
			terrain:FillCylinder(CFrame.new(x, top - 2 + height / 2, z), height, radius, GRASS)
		end
	end
	-- Ponds: water set into the meadow.
	for _, pond in island.ponds or {} do
		terrain:FillCylinder(CFrame.new(pond[1], top - 3.5, pond[2]), 7, pond[3], WATER)
	end
end

-- Terrain's surface over a full 4-stud voxel comes out 2 studs above the voxel's top, and fills
-- by cylinder are always whole voxels. So after the fills, every column whose top voxel is the
-- layer just under the island's top (and has air above) is set half full, which puts the meadow
-- exactly at the top, flush with the stone terraces and gates (measured in Studio, 2026-12-09).
-- Hills, being taller, keep their shape. Needs `top` on the 4-stud grid.
local function flattenTop(island)
	assert(island.top % 4 == 0, "an island's top must be a multiple of 4")
	local minX, maxX, minZ, maxZ = bounds(island)
	local layer = island.top - 4
	local region = Region3.new(Vector3.new(minX - 8, layer, minZ - 8), Vector3.new(maxX + 8, layer + 8, maxZ + 8))
		:ExpandToGrid(4)
	local materials, occupancies = terrain:ReadVoxels(region, 4)
	local regionBottom = region.CFrame.Position.Y - region.Size.Y / 2
	local yi = math.floor((layer - regionBottom) / 4 + 0.5) + 1
	local size = materials.Size
	if yi < 1 or yi + 1 > size.Y then
		return
	end
	for x = 1, size.X do
		for z = 1, size.Z do
			local m = materials[x][yi][z]
			if m ~= Enum.Material.Air and materials[x][yi + 1][z] == Enum.Material.Air then
				occupancies[x][yi][z] = math.min(occupancies[x][yi][z], 0.5)
			end
		end
	end
	terrain:WriteVoxels(region, 4, materials, occupancies)
end

-- With Studio's shorelines terrain, water lives in its own channel: a water fill no longer
-- replaces solid voxels, and WriteVoxels in flattenTop wipes it. That left the ponds and the
-- canal as grass (found 2026-12-11). So the water goes back in after flattening; streams are filled later
-- by waterfalls().
local function refillWater(island)
	-- Water only fills empty space now, so each basin is dug out (air) before it's filled.
	for _, pond in island.ponds or {} do
		local cf = CFrame.new(pond[1], island.top - 3.5, pond[2])
		terrain:FillCylinder(cf + Vector3.new(0, 4, 0), 15, pond[3], Enum.Material.Air)
		terrain:FillCylinder(cf, 7, pond[3], WATER)
	end
	for _, c in (island.village and island.village.canals) or {} do
		local cf = CFrame.new((c.x0 + c.x1) / 2, island.top - 4, (c.z0 + c.z1) / 2)
		local size = Vector3.new(c.x1 - c.x0, 8, c.z1 - c.z0)
		terrain:FillBlock(cf + Vector3.new(0, 4, 0), size + Vector3.new(0, 8, 0), Enum.Material.Air)
		terrain:FillBlock(cf, size, WATER)
	end
end

-- Canal village ---------------------------------------------------------------------------------------

local function inCanal(island, x: number, z: number, margin: number): boolean
	for _, c in (island.village and island.village.canals) or {} do
		if x > c.x0 - margin and x < c.x1 + margin and z > c.z0 - margin and z < c.z1 + margin then
			return true
		end
	end
	return false
end

-- Everything the village covers, as rectangles { cf, hw, hd } for makeSpace: the house rows, the
-- square and the canals with their quays. Street pieces are small and sit inside these.
local function villageRects(island)
	local rects = {}
	local v = island.village
	if not v then
		return rects
	end
	local function box(x0: number, z0: number, x1: number, z1: number)
		table.insert(rects, {
			cf = CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2),
			hw = (x1 - x0) / 2,
			hd = (z1 - z0) / 2,
		})
	end
	for _, row in v.rows or {} do
		table.insert(rects, CanalHouses.rowFootprint(row))
	end
	if v.square then
		box(v.square.x0, v.square.z0, v.square.x1, v.square.z1)
	end
	for _, c in v.canals or {} do
		box(c.x0 - 3, c.z0 - 3, c.x1 + 3, c.z1 + 3)
	end
	return rects
end

-- Canals: the meadow dug out down to the grass's bottom and filled with water, like the ponds
-- (flattenTop then leaves the top layer half full, so the water sits about 2 studs below the
-- meadow). Edges must be on the 4-stud grid, or the water bleeds into the grass.
local function carveCanals(island)
	for _, c in (island.village and island.village.canals) or {} do
		local cf = CFrame.new((c.x0 + c.x1) / 2, island.top - 4, (c.z0 + c.z1) / 2)
		local size = Vector3.new(c.x1 - c.x0, 8, c.z1 - c.z0)
		terrain:FillBlock(cf, size + Vector3.new(0, 8, 0), Enum.Material.Air)
		terrain:FillBlock(cf, size, WATER)
	end
end

-- The village's look: paved square, canal quays, the house rows and the street pieces.
local function buildVillage(island, parent: Instance)
	local v = island.village
	if not v then
		return
	end
	local root = folder("CanalVillage", parent)
	local y = island.top
	if v.square then
		local sq = v.square
		ghost({
			Name = "Square",
			Size = Vector3.new(sq.x1 - sq.x0, 0.6, sq.z1 - sq.z0),
			CFrame = CFrame.new((sq.x0 + sq.x1) / 2, y + 0.15, (sq.z0 + sq.z1) / 2),
			Color = COLORS.paver,
			Material = Enum.Material.Cobblestone,
			CanQuery = true, -- the floor raycasts (hunt clouds, checkpoints) may stand on it
			Parent = root,
		})
	end
	-- Quays: a stone wall down each side of the water and a coping strip along the top.
	for _, c in v.canals or {} do
		local quay = model("Quay", root)
		local cx, cz = (c.x0 + c.x1) / 2, (c.z0 + c.z1) / 2
		local length, width = c.x1 - c.x0, c.z1 - c.z0
		local sides = {
			{ CFrame.new(cx, 0, c.z0), length },
			{ CFrame.new(cx, 0, c.z1), length },
			{ CFrame.new(c.x0, 0, cz) * CFrame.Angles(0, math.rad(90), 0), width + 1.6 },
			{ CFrame.new(c.x1, 0, cz) * CFrame.Angles(0, math.rad(90), 0), width + 1.6 },
		}
		for _, side in sides do
			local base, long = side[1], side[2]
			part({
				Name = "QuayWall",
				Size = Vector3.new(long, 6, 1),
				CFrame = base + Vector3.new(0, y - 3, 0),
				Color = COLORS.stone,
				Material = Enum.Material.Cobblestone,
				Parent = quay,
			})
			part({
				Name = "Coping",
				Size = Vector3.new(long + 1.6, 0.5, 1.6),
				CFrame = base + Vector3.new(0, y + 0.25, 0),
				Color = COLORS.paver,
				Material = Enum.Material.Slate,
				Parent = quay,
			})
		end
	end
	local rows = folder("Houses", root)
	for _, row in v.rows or {} do
		CanalHouses.row(row, y, rows)
	end
	local street = folder("Street", root)
	for _, p in v.props or {} do
		local py = y + (if p.kind == "footbridge" then 0 else 0.5)
		CanalHouses.prop(p.kind, CFrame.new(p.x, py, p.z) * CFrame.Angles(0, math.rad(p.rot or 0), 0), street)
	end
end

-- Paths: flat stone pavers along each polyline, with round joints.
local function buildPaths(island, parent: Instance)
	local paths = folder("Paths", parent)
	local width = PATH_WIDTH
	for _, line in island.paths or {} do
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			-- In pieces of about 10 studs, each on the meadow (or hill) under its ends.
			local flatA, flatB = Vector3.new(a[1], 0, a[2]), Vector3.new(b[1], 0, b[2])
			local pieces = math.max(1, math.ceil((flatB - flatA).Magnitude / 10))
			for k = 0, pieces - 1 do
				local p0 = flatA:Lerp(flatB, k / pieces)
				local p1 = flatA:Lerp(flatB, (k + 1) / pieces)
				if inCanal(island, p0.X, p0.Z, 1) or inCanal(island, p1.X, p1.Z, 1) then
					continue -- a footbridge crosses here
				end
				local pa = Vector3.new(p0.X, groundY(island, p0.X, p0.Z) + 0.1, p0.Z)
				local pb = Vector3.new(p1.X, groundY(island, p1.X, p1.Z) + 0.1, p1.Z)
				ghost({
					Name = "Paver",
					Size = Vector3.new(width, 0.6, (pb - pa).Magnitude + 0.4),
					CFrame = CFrame.lookAt((pa + pb) / 2, pb),
					Color = COLORS.paver,
					Material = Enum.Material.Cobblestone,
					CanQuery = true, -- the floor raycasts (hunt clouds, checkpoints) may stand on it
					Parent = paths,
				})
			end
		end
		for _, point in line do
			ghost({
				Name = "Joint",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.6, width, width),
				CFrame = CFrame.new(point[1], groundY(island, point[1], point[2]) + 0.1, point[2])
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = COLORS.paver,
				Material = Enum.Material.Cobblestone,
				CanQuery = true,
				Parent = paths,
			})
		end
	end
	-- Stone steps up a hill: one slab per stud of rise, following the hill's slope.
	for _, steps in island.steps or {} do
		local a = Vector3.new(steps.from[1], 0, steps.from[2])
		local b = Vector3.new(steps.to[1], 0, steps.to[2])
		local rise = groundY(island, steps.to[1], steps.to[2]) - groundY(island, steps.from[1], steps.from[2])
		local run = math.sqrt((steps.to[1] - steps.from[1]) ^ 2 + (steps.to[2] - steps.from[2]) ^ 2)
		local count = math.max(math.ceil(rise), math.ceil(run / 2.5), 2)
		local dir = (b - a).Unit
		for i = 0, count do
			local p = a + (b - a) * (i / count)
			local y = groundY(island, p.X, p.Z)
			part({
				Name = "Step",
				Size = Vector3.new(PATH_WIDTH, 1, 2.2),
				CFrame = CFrame.lookAt(Vector3.new(p.X, y - 0.2, p.Z), Vector3.new(p.X, y - 0.2, p.Z) + dir),
				Color = COLORS.paver,
				Material = Enum.Material.Slate,
				Parent = paths,
			})
		end
	end
end

-- Trees -------------------------------------------------------------------------------------------

local function roundTree(position: Vector3, size: number, parent: Instance)
	local tree = model("Tree", parent)
	local height = 10 * size
	column(position - Vector3.new(0, 1, 0), height + 1, 1.8 * size, COLORS.trunk, tree).Material = Enum.Material.Wood
	local crown = position + Vector3.new(0, height + 1.5 * size, 0)
	ball(crown, 9 * size, COLORS.leaves[1], tree)
	for i = 1, 5 do
		local angle = i * math.pi * 2 / 5 + jitter(0.4)
		local offset =
			Vector3.new(math.cos(angle) * 3.6 * size, jitter(1.2) * size - 0.8 * size, math.sin(angle) * 3.6 * size)
		ball(crown + offset, rng:NextNumber(5.2, 6.8) * size, COLORS.leaves[rng:NextInteger(1, 3)], tree)
	end
	ball(crown + Vector3.new(jitter(1), 3.2 * size, jitter(1)), 5.5 * size, COLORS.leaves[3], tree)
	return tree
end

-- The Daisy island's big tree (the reference art's centerpiece): a thick leaning trunk, two
-- branches and a wide crown.
local function heroTree(position: Vector3, size: number, parent: Instance)
	local tree = model("HeroTree", parent)
	local height = 14 * size
	local trunk = column(position - Vector3.new(0, 1, 0), height + 1, 3 * size, COLORS.trunk, tree)
	trunk.Material = Enum.Material.Wood
	-- root flare
	column(position - Vector3.new(0, 1, 0), 2.5, 5 * size, COLORS.trunk, tree).Material = Enum.Material.Wood
	local crownBase = position + Vector3.new(0, height, 0)
	for _, branch in { { 1, 0.45 }, { -1, 0.6 } } do
		local tip = crownBase + Vector3.new(branch[1] * 6 * size, 3 * size, branch[2] * 3 * size)
		local from = crownBase - Vector3.new(0, 2 * size, 0)
		part({
			Name = "Branch",
			Size = Vector3.new(1.6 * size, 1.6 * size, (tip - from).Magnitude),
			CFrame = CFrame.lookAt((from + tip) / 2, tip),
			Color = COLORS.trunk,
			Material = Enum.Material.Wood,
			Parent = tree,
		})
	end
	local crown = crownBase + Vector3.new(0, 5 * size, 0)
	ball(crown, 14 * size, COLORS.leaves[1], tree)
	for i = 1, 8 do
		local angle = i * math.pi * 2 / 8 + jitter(0.3)
		local offset = Vector3.new(math.cos(angle) * 7 * size, jitter(2) * size - size, math.sin(angle) * 7 * size)
		ball(crown + offset, rng:NextNumber(7.5, 10) * size, COLORS.leaves[rng:NextInteger(1, 3)], tree)
	end
	ball(crown + Vector3.new(0, 5 * size, 0), 9 * size, COLORS.leaves[3], tree)
	return tree
end

local function pineTree(position: Vector3, size: number, parent: Instance)
	local tree = model("Pine", parent)
	column(position - Vector3.new(0, 1, 0), 5 * size, 1.4 * size, COLORS.trunk, tree).Material = Enum.Material.Wood
	local y = 4 * size
	for i, d in { 8, 6.4, 4.8, 3.2 } do
		ball(position + Vector3.new(0, y, 0), d * size, COLORS.pine[(i % 2) + 1], tree)
		y += d * size * 0.55
	end
	return tree
end

-- Buildings ---------------------------------------------------------------------------------------

-- A house body: walls, a gable roof (a square prism turned 45° and half sunk into the walls), a
-- door and windows on the front (-Z in `cf`), and a chimney.
local function house(
	cf: CFrame,
	w: number,
	h: number,
	d: number,
	wallColor: Color3,
	roofColor: Color3,
	parent: Instance
)
	local m = model("House", parent)
	part({
		Name = "Foundation",
		Size = Vector3.new(w + 0.8, 1.2, d + 0.8),
		CFrame = cf * CFrame.new(0, 0, 0),
		Color = COLORS.stone,
		Material = Enum.Material.Cobblestone,
		Parent = m,
	})
	part({
		Name = "Walls",
		Size = Vector3.new(w, h, d),
		CFrame = cf * CFrame.new(0, h / 2, 0),
		Color = wallColor,
		Parent = m,
	})
	-- Timber corners.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part({
				Name = "Timber",
				Size = Vector3.new(0.6, h, 0.6),
				CFrame = cf * CFrame.new(sx * w / 2, h / 2, sz * d / 2),
				Color = COLORS.timber,
				Material = Enum.Material.Wood,
				Parent = m,
			})
		end
	end
	local side = d / math.sqrt(2) + 0.8
	part({
		Name = "Roof",
		Size = Vector3.new(w + 1.6, side, side),
		CFrame = cf * CFrame.new(0, h, 0) * CFrame.Angles(math.rad(45), 0, 0),
		Color = roofColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	part({
		Name = "Door",
		Size = Vector3.new(math.min(2.4, w * 0.25), math.min(4.2, h * 0.55), 0.3),
		CFrame = cf * CFrame.new(0, math.min(4.2, h * 0.55) / 2, -d / 2 - 0.1),
		Color = COLORS.door,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	for _, sx in { -1, 1 } do
		part({
			Name = "Window",
			Size = Vector3.new(1.8, 1.8, 0.3),
			CFrame = cf * CFrame.new(sx * w * 0.3, h * 0.6, -d / 2 - 0.1),
			Color = COLORS.window,
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Parent = m,
		})
		part({
			Name = "Window",
			Size = Vector3.new(0.3, 1.8, 1.8),
			CFrame = cf * CFrame.new(sx * (w / 2 + 0.1), h * 0.6, 0),
			Color = COLORS.window,
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Parent = m,
		})
	end
	part({
		Name = "Chimney",
		Size = Vector3.new(1.4, 4, 1.4),
		CFrame = cf * CFrame.new(w * 0.3, h + d * 0.35, d * 0.15),
		Color = COLORS.stone,
		Material = Enum.Material.Brick,
		Parent = m,
	})
	return m
end

local function cottage(cf: CFrame, s: number, parent: Instance)
	local m = house(cf, 12 * s, 8 * s, 10 * s, COLORS.wall, COLORS.roof, parent)
	m.Name = "Cottage"
	return m
end

local function barn(cf: CFrame, s: number, parent: Instance)
	local m = house(cf, 14 * s, 10 * s, 18 * s, COLORS.barnWall, COLORS.barnRoof, parent)
	m.Name = "Barn"
	return m
end

local function well(cf: CFrame, parent: Instance)
	local m = model("Well", parent)
	column(cf.Position - Vector3.new(0, 0.5, 0), 3, 4.5, COLORS.stone, m).Material = Enum.Material.Cobblestone
	ghost({
		Name = "Water",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 3.4, 3.4),
		CFrame = CFrame.new(cf.Position + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.water,
		Parent = m,
	})
	for _, sx in { -1, 1 } do
		part({
			Name = "Post",
			Size = Vector3.new(0.4, 5, 0.4),
			CFrame = cf * CFrame.new(sx * 2, 2.5, 0),
			Color = COLORS.timber,
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	part({
		Name = "Roof",
		Size = Vector3.new(5.6, 2.6, 2.6),
		CFrame = cf * CFrame.new(0, 5.2, 0) * CFrame.Angles(math.rad(45), 0, 0),
		Color = COLORS.roof,
		Parent = m,
	})
	return m
end

-- The windmill: a tapered tower, a cap, and four sails on a hub at the front (-Z in `cf`), all
-- `s` times the base size. The sails are a Model tagged Spin, which every player's device turns
-- (src/client/Visuals/Spinners).
local function windmill(cf: CFrame, s: number, parent: Instance)
	local m = model("Windmill", parent)
	column(cf.Position - Vector3.new(0, 1, 0), 13 * s, 9 * s, COLORS.wall, m)
	column(cf.Position + Vector3.new(0, 12 * s, 0), 7 * s, 7.4 * s, COLORS.wall, m)
	ball(cf.Position + Vector3.new(0, 19 * s, 0), 8 * s, COLORS.roof, m, true)
	part({
		Name = "Door",
		Size = Vector3.new(2.6, 4.4, 0.4),
		CFrame = cf * CFrame.new(0, 2.2, -4.4 * s),
		Color = COLORS.door,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	for i = 1, 3 do
		part({
			Name = "Window",
			Size = Vector3.new(1.8, 2.4, 0.4),
			CFrame = cf * CFrame.new(0, (4 + i * 3.2) * s, -(4.4 - i * 0.25) * s),
			Color = COLORS.window,
			Material = Enum.Material.Glass,
			Parent = m,
		})
	end
	local hubCf = cf * CFrame.new(0, 17 * s, -4.6 * s)
	local sails = model("Sails", m)
	local hub = ghost({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6 * s, 2.2 * s, 2.2 * s),
		CFrame = hubCf * CFrame.Angles(0, math.rad(90), 0),
		Color = COLORS.timber,
		Parent = sails,
	})
	for i = 0, 3 do
		local arm = hubCf * CFrame.Angles(0, 0, math.rad(i * 90 + 20))
		ghost({
			Name = "Arm",
			Size = Vector3.new(0.6 * s, 15 * s, 0.4 * s),
			CFrame = arm * CFrame.new(0, 8 * s, -0.4 * s),
			Color = COLORS.timber,
			Material = Enum.Material.Wood,
			Parent = sails,
		})
		ghost({
			Name = "Sail",
			Size = Vector3.new(3.4 * s, 11 * s, 0.2 * s),
			CFrame = arm * CFrame.new(1.9 * s, 9 * s, -0.7 * s), -- in front of the arm, not flush with it
			Color = COLORS.sail,
			Material = Enum.Material.Fabric,
			Parent = sails,
		})
	end
	sails.PrimaryPart = hub
	sails.WorldPivot = hubCf
	sails:SetAttribute("SpinSpeed", 25)
	CollectionService:AddTag(sails, "Spin")
	return m
end

-- The Hilltop pavilion (the second reference's gazebo): a stone floor, eight posts, a three-tier
-- round roof and a gold finial, all `s` times the base size.
local function gazebo(cf: CFrame, s: number, parent: Instance)
	local m = model("Pavilion", parent)
	column(cf.Position - Vector3.new(0, 0.8, 0), 1.4, 16 * s, COLORS.stone, m).Material = Enum.Material.Slate
	for i = 0, 7 do
		local angle = i * math.pi / 4
		part({
			Name = "Post",
			Size = Vector3.new(0.8 * s, 8 * s, 0.8 * s),
			Position = cf.Position + Vector3.new(math.cos(angle) * 6.6 * s, 0.4 + 4 * s, math.sin(angle) * 6.6 * s),
			Color = COLORS.wall,
			Parent = m,
		})
	end
	local y = 0.6 + 8 * s
	for _, tier in { { 17, 1 }, { 12.5, 1.4 }, { 8, 1.6 } } do
		column(cf.Position + Vector3.new(0, y, 0), tier[2] * s, tier[1] * s, COLORS.gazeboRoof, m)
		y += tier[2] * s
	end
	ball(cf.Position + Vector3.new(0, y + 0.8 * s, 0), 2 * s, COLORS.gold, m, true)
	return m
end

-- The Summit's Cloud Castle (Hilltop's west rim, over the lake). `cf` is the castle's center on its
-- courtyard floor, facing its gate (rot 270 = gate to the east, into the island). A cloud plinth
-- 110 across that hangs over the cliff (carveCastle clears terrain above it), a 72-stud square curtain
-- wall with four round corner towers (cone roofs at the front, puff domes at the back), a gate
-- between two little towers, a cloud fountain in the courtyard, and a round keep about 85 tall.
-- A spiral stair outside the keep climbs to its lookout balcony (50 up), which ends on the lake side.
local CASTLE = {
	half = 36, -- curtain wall's centerline, from the center
	plinth = 110,
	wallHeight = 18,
	keep = Vector3.new(0, 0, 6), -- the keep's center, toward the back
	keepHeight = 70,
	balcony = 50,
	lookoutAngle = 90, -- where the stair reaches the balcony, in the castle's frame (+Z: the back)
	colors = {
		wall = Color3.fromRGB(238, 244, 255),
		shade = Color3.fromRGB(214, 226, 248),
		lilac = Color3.fromRGB(196, 180, 240),
		sky = Color3.fromRGB(168, 204, 246),
		gold = Color3.fromRGB(246, 214, 128),
		window = Color3.fromRGB(96, 128, 196),
		paving = Color3.fromRGB(228, 228, 244),
		flag = Color3.fromRGB(255, 168, 200),
		water = Color3.fromRGB(150, 210, 250),
	},
}

local function castle(cf: CFrame, rampBottomY: number, parent: Instance)
	local C = CASTLE.colors
	local m = model("CloudCastle", parent)
	-- Always streamed in: it's the layer's landmark, seen from Daisy and the lake ~1,000 studs away.
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local function at(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end
	local function block(name: string, size: Vector3, frame: CFrame, color: Color3, solid: boolean?)
		local props = { Name = name, Size = size, CFrame = frame, Color = color, Parent = m }
		return if solid == false then ghost(props) else part(props)
	end
	local function puffAt(position: Vector3, d: number)
		local b = ball(position, d, if rng:NextNumber() < 0.3 then COLORS.cloudShade else COLORS.cloud, m)
		b.CastShadow = false
		return b
	end
	-- A stepped cone roof (or a puff dome) on a round tower whose top is at `top`.
	local function cone(top: Vector3, diameter: number, color: Color3)
		local y = 0
		for i, f in { 1.15, 0.92, 0.7, 0.5, 0.3, 0.14 } do
			local h = if i == 1 then 2 else 3
			column(top + Vector3.new(0, y, 0), h, diameter * f, if i == 1 then C.gold else color, m)
			y += h
		end
		ball(top + Vector3.new(0, y + 1, 0), 2.4, C.gold, m, true)
	end
	local function dome(top: Vector3, diameter: number)
		column(top, 1.6, diameter * 1.12, C.gold, m)
		puffAt(top + Vector3.new(0, diameter * 0.35, 0), diameter * 0.95)
		for i = 0, 5 do
			local a = i * math.pi / 3
			puffAt(
				top + Vector3.new(math.cos(a) * diameter * 0.38, 1.5, math.sin(a) * diameter * 0.38),
				diameter * 0.45
			)
		end
	end
	local function windows(center: Vector3, radius: number, heights: { number }, every: number)
		for _, h in heights do
			for k = 0, 360 / every - 1 do
				local a = math.rad(k * every + h * 7)
				local frame = CFrame.new(center + Vector3.new(math.cos(a) * radius, h, math.sin(a) * radius))
					* CFrame.Angles(0, -a, 0)
				block("Window", Vector3.new(0.4, 4.2, 2.2), frame, C.window, false)
				block("Sill", Vector3.new(0.8, 0.4, 2.8), frame * CFrame.new(0.2, -2.2, 0), C.gold, false)
			end
		end
	end
	local function tower(x: number, z: number, diameter: number, height: number, roof: string)
		local base = at(x, 0, z)
		column(base, height, diameter, C.wall, m)
		column(base + Vector3.new(0, height - 2, 0), 2, diameter + 1.6, C.shade, m)
		windows(base, diameter / 2 + 0.05, { height * 0.45, height * 0.75 }, 120)
		for i = 0, 3 do
			local a = i * math.pi / 2 + 0.4
			puffAt(
				base + Vector3.new(math.cos(a) * diameter * 0.55, 1, math.sin(a) * diameter * 0.55),
				rng:NextNumber(6, 9)
			)
		end
		if roof == "cone" then
			cone(base + Vector3.new(0, height, 0), diameter + 2, if x < 0 then C.lilac else C.sky)
		else
			dome(base + Vector3.new(0, height, 0), diameter + 2)
		end
	end

	-- The cloud plinth and the courtyard paving.
	local plinth = column(at(0, -14, 0), 14, CASTLE.plinth, COLORS.cloud, m)
	plinth.Name = "Plinth"
	local paving = block(
		"Courtyard",
		Vector3.new(CASTLE.half * 2 - 4, 0.4, CASTLE.half * 2 - 4),
		cf * CFrame.new(0, 0.2, 0),
		C.paving
	)
	paving.Material = Enum.Material.Slate
	-- Cloud banks round the base: a roll on the rim and a lower row hanging off it.
	for k = 0, 59 do
		local a = k * math.pi * 2 / 60 + rng:NextNumber(-0.03, 0.03)
		local r = CASTLE.plinth / 2
		if math.abs(a - math.rad(270)) < 0.16 then
			continue -- keep the approach ramp clear
		end
		puffAt(at(math.cos(a) * (r - 1), rng:NextNumber(-2.5, 0.5), math.sin(a) * (r - 1)), rng:NextNumber(10, 16))
		puffAt(at(math.cos(a) * (r + 1), rng:NextNumber(-11, -6), math.sin(a) * (r + 1)), rng:NextNumber(12, 18))
	end

	-- The approach ramp from the summit steps up onto the plinth, in front of the gate.
	local rampTop = at(0, 0, -CASTLE.plinth / 2 + 1)
	local rampFoot = at(0, 0, -CASTLE.plinth / 2 - 14)
	rampFoot = Vector3.new(rampFoot.X, rampBottomY, rampFoot.Z)
	local ramp = block(
		"Ramp",
		Vector3.new(14, 1, (rampTop - rampFoot).Magnitude),
		CFrame.lookAt((rampTop + rampFoot) / 2, rampTop) * CFrame.new(0, -0.5, 0),
		C.paving
	)
	ramp.Material = Enum.Material.Slate
	for _, side in { -1, 1 } do
		for t = 0, 1, 0.25 do
			puffAt(
				rampFoot:Lerp(rampTop, t) + (cf.RightVector * side * 8.5) + Vector3.new(0, 0.5, 0),
				rng:NextNumber(4, 6)
			)
		end
	end

	-- The curtain wall, with merlons, and a gate in the front (-Z) wall.
	local h, half, gate = CASTLE.wallHeight, CASTLE.half, 6
	local function wallRun(x0: number, z0: number, x1: number, z1: number)
		local from, to = at(x0, h / 2, z0), at(x1, h / 2, z1)
		local length = (to - from).Magnitude
		local frame = CFrame.lookAt((from + to) / 2, to)
		block("Wall", Vector3.new(4, h, length), frame, C.wall)
		block("Trim", Vector3.new(4.6, 1, length), frame * CFrame.new(0, h / 2 - 2.5, 0), C.lilac, false)
		local count = math.floor(length / 5)
		for i = 0, count - 1 do
			local t = (i + 0.5) / count - 0.5
			block("Merlon", Vector3.new(4.2, 3, 2.6), frame * CFrame.new(0, h / 2 + 1.5, t * length), C.wall)
		end
	end
	local inner = half - 7 -- stop at the corner towers
	wallRun(-inner, -half, -gate, -half)
	wallRun(gate, -half, inner, -half)
	wallRun(-inner, half, inner, half)
	wallRun(-half, -inner, -half, inner)
	wallRun(half, -inner, half, inner)
	-- The gate: a lintel over the opening, gold trim, two little towers and a puff garland.
	local lintel = at(0, h - 2.5, -half)
	block("Lintel", Vector3.new(gate * 2 + 1, 5, 4), CFrame.new(lintel) * cf.Rotation, C.wall)
	block("GateTrim", Vector3.new(gate * 2, 1, 4.4), CFrame.new(at(0, h - 5.4, -half)) * cf.Rotation, C.gold, false)
	for _, side in { -1, 1 } do
		block(
			"GateTrim",
			Vector3.new(1, h - 5, 4.4),
			CFrame.new(at(side * (gate - 0.4), (h - 5) / 2, -half)) * cf.Rotation,
			C.gold,
			false
		)
		tower(side * 10.5, -half - 1, 9, 26, "dome")
	end
	for i = -3, 3 do
		puffAt(at(i * 2.2, h + 0.5 + (3 - math.abs(i)) * 0.6, -half - 2.2), 3.6)
	end

	-- Corner towers: cones at the front, puff domes at the back.
	tower(-half, -half, 14, 36, "cone")
	tower(half, -half, 14, 36, "cone")
	tower(-half, half, 14, 34, "dome")
	tower(half, half, 14, 34, "dome")

	-- The courtyard's cloud fountain, between the gate and the keep.
	local fountain = at(0, 0, -16)
	column(fountain, 1.6, 12, C.paving, m).Material = Enum.Material.Slate
	column(fountain + Vector3.new(0, 1.6, 0), 0.2, 10.4, C.water, m, false).Transparency = 0.2
	column(fountain, 4, 2, C.gold, m)
	for i = 0, 4 do
		puffAt(fountain + Vector3.new(0, 4.5 + i * 1.6, 0), 4.6 - i * 0.6)
	end

	-- The keep.
	local keep = at(CASTLE.keep.X, 0, CASTLE.keep.Z)
	local kh = CASTLE.keepHeight
	column(keep, kh, 26, C.wall, m).Name = "Keep"
	column(keep + Vector3.new(0, kh - 2, 0), 2.4, 28, C.shade, m)
	windows(keep, 13.05, { 10, 26, 52 }, 60)
	block(
		"KeepDoor",
		Vector3.new(0.4, 9, 6),
		CFrame.new(at(CASTLE.keep.X, 4.5, CASTLE.keep.Z - 13.05)) * cf.Rotation * CFrame.Angles(0, math.rad(90), 0),
		C.window,
		false
	)
	cone(keep + Vector3.new(0, kh, 0), 30, C.lilac)
	local poleBase = keep + Vector3.new(0, kh + 18, 0)
	column(poleBase, 8, 0.5, C.gold, m, false)
	block("Flag", Vector3.new(0.2, 3, 5), CFrame.new(poleBase + Vector3.new(0, 6.5, 2.6)) * cf.Rotation, C.flag, false)

	-- The lookout balcony, round the keep at 44 up, with a railing open where the stair arrives.
	local by = CASTLE.balcony
	local balcony = column(keep + Vector3.new(0, by - 1.5, 0), 1.5, 34, C.paving, m)
	balcony.Name = "Lookout"
	balcony.Material = Enum.Material.Slate
	column(keep + Vector3.new(0, by - 3.5, 0), 2, 30, C.gold, m, false)
	-- The stair: 36 steps out from the keep (radius 17 to 23), climbing to the balcony over 310
	-- degrees and ending at the back (the lake side). Angles are in the castle's own frame.
	local steps = 36
	local endAngle = CASTLE.lookoutAngle
	local startAngle = endAngle + 310
	for k = 0, steps - 1 do
		local a = math.rad(startAngle - (k + 1) * 310 / steps)
		local top = (k + 1) * by / steps
		local frame = cf
			* CFrame.new(CASTLE.keep.X + math.cos(a) * 20, top - 1, CASTLE.keep.Z + math.sin(a) * 20)
			* CFrame.Angles(0, -a, 0)
		local step = block("Step", Vector3.new(6, 2, 3.8), frame, if k % 2 == 0 then C.wall else C.shade)
		step.Name = "LookoutStep"
		if k % 3 == 0 then
			block("StepTrim", Vector3.new(0.6, 0.6, 3.8), frame * CFrame.new(3, 1.2, 0), C.gold, false)
		end
	end
	for k = 0, 23 do
		local deg = k * 15
		if math.abs(((deg - endAngle + 180) % 360) - 180) > 16 then
			local a = math.rad(deg)
			local frame = cf
				* CFrame.new(CASTLE.keep.X + math.cos(a) * 16.4, by + 1.6, CASTLE.keep.Z + math.sin(a) * 16.4)
				* CFrame.Angles(0, -a, 0)
			block("RailPost", Vector3.new(0.6, 3.2, 0.6), frame, C.gold)
			block("Rail", Vector3.new(0.5, 0.5, 4.4), frame * CFrame.new(0, 1.6, 2.15), C.gold)
		end
	end
	m:SetAttribute("LookoutY", (cf * CFrame.new(0, by, 0)).Position.Y)
	return m
end

-- Clears the hilltop's terrain over a castle's plinth (after flattenTop, which would put it back).
local function carveCastle(b)
	-- From one voxel below the floor: a full voxel's surface shows 2 studs above it, which would
	-- poke through the courtyard paving. The plinth part fills the gap.
	terrain:FillCylinder(CFrame.new(b.x, b.y - 4 + 62, b.z), 124, CASTLE.plinth / 2 + 1, Enum.Material.Air)
end

local function haystack(position: Vector3, parent: Instance)
	local m = model("Haystack", parent)
	column(position - Vector3.new(0, 0.5, 0), 3, 4.4, COLORS.hay, m).Material = Enum.Material.Fabric
	ball(position + Vector3.new(0, 2.6, 0), 4.4, COLORS.hay, m, true).Material = Enum.Material.Fabric
	return m
end

local function crops(island, spec, parent: Instance)
	local m = model("Field", parent)
	local cf = CFrame.new(spec.x, island.top, spec.z) * CFrame.Angles(0, math.rad(spec.rot or 0), 0)
	part({
		Name = "Soil",
		Size = Vector3.new(spec.w, 0.6, spec.d),
		CFrame = cf * CFrame.new(0, 0.1, 0),
		Color = COLORS.soil,
		Material = Enum.Material.Ground,
		Parent = m,
	})
	for i = 1, spec.rows do
		local z = -spec.d / 2 + (i - 0.5) * spec.d / spec.rows
		ghost({
			Name = "Row",
			Size = Vector3.new(spec.w - 1, 1.6, 1.4),
			CFrame = cf * CFrame.new(0, 1, z),
			Color = COLORS.wheat,
			Material = Enum.Material.Grass,
			Parent = m,
		})
	end
	return m
end

-- Cloud shrubs: white puff clusters the disguised critters blend into. Solid, so the hunt's
-- clouds never spawn inside one.
local GROUND_CLOUD_WIDTH = { Nat_CloudGround_A = 4.6, Nat_CloudGround_B = 6, Nat_CloudGround_C = 7.5 }

local function cloudShrub(position: Vector3, size: number, parent: Instance)
	if NatureKit.available() then
		-- The kit's ground cloud, about as wide as the old puff cluster (7 * size), made solid.
		local piece = NatureKit.pick(NatureKit.GROUND_CLOUDS, rng)
		local m = NatureKit.place(
			piece,
			NatureKit.yawed(position + Vector3.new(0, 0.3, 0), rng),
			parent,
			7 * size / GROUND_CLOUD_WIDTH[piece]
		)
		if m then
			m.Name = "CloudShrub"
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and not string.find(p.Name, "Outline") then
					p.CanCollide = true
					p.CanQuery = true
					p.CollisionFidelity = Enum.CollisionFidelity.Hull
				end
			end
			return m
		end
	end
	local m = model("CloudShrub", parent)
	local count = rng:NextInteger(3, 5)
	for i = 1, count do
		local angle = i * math.pi * 2 / count + jitter(0.5)
		local d = rng:NextNumber(2.4, 3.8) * size
		local offset = if i == 1
			then Vector3.zero
			else Vector3.new(math.cos(angle) * 1.5 * size, 0, math.sin(angle) * 1.5 * size)
		ball(
			position + offset + Vector3.new(0, d * 0.32, 0),
			d,
			if i % 2 == 0 then COLORS.cloudShade else COLORS.cloud,
			m,
			true
		)
	end
	return m
end

local function daisies(island, patch, parent: Instance)
	local m = model("Daisies", parent)
	if NatureKit.available() then
		-- The kit's clumps hold about three flowers each.
		NatureKit.flowerPatch(
			Vector3.new(patch[1], 0, patch[2]),
			patch[3],
			math.max(2, math.ceil(patch[4] / 3)),
			m,
			rng,
			function(x, z)
				return groundY(island, x, z)
			end,
			0.2,
			1.3
		)
		return m
	end
	for _ = 1, patch[4] do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * patch[3]
		local x, z = patch[1] + math.cos(angle) * dist, patch[2] + math.sin(angle) * dist
		local y = groundY(island, x, z)
		local petal = if rng:NextNumber() < 0.2 then COLORS.petalPink else COLORS.petal
		ball(Vector3.new(x, y + 0.45, z), 0.9, petal, m)
		ball(Vector3.new(x, y + 0.75, z), 0.4, COLORS.heart, m)
	end
	return m
end

-- Water: a stream from the pond to the rim and a waterfall from there down to the cloud sea.
local function waterfalls(island, parent: Instance)
	local f = folder("Waterfalls", parent)
	for _, pond in island.ponds or {} do
		if not pond.fall then
			continue
		end
		local from = Vector3.new(pond[1], 0, pond[2])
		local dir = (Vector3.new(pond.fall[1], 0, pond.fall[2]) - from).Unit
		-- March out to the rim.
		local rim = from
		for step = 0, 1600 do
			local p = from + dir * step * 0.5
			if not insideLobes(island, p.X, p.Z) then
				rim = p
				break
			end
		end
		local streamStart = from + dir * (pond[3] - 1)
		local length = (rim - streamStart).Magnitude
		if length > 0.5 then
			local streamCf = CFrame.lookAt(streamStart, rim) * CFrame.new(0, island.top - 2, -length / 2)
			terrain:FillBlock(streamCf * CFrame.new(0, 2, 0), Vector3.new(6, 6, length), Enum.Material.Air)
			terrain:FillBlock(streamCf, Vector3.new(6, 2, length), WATER)
		end
		local top = island.top - 0.4
		local bottom = 1
		local height = top - bottom
		local face = CFrame.lookAt(rim, rim + dir) * CFrame.new(0, 0, -1.2)
		local sheetCf = CFrame.new(face.Position.X, (top + bottom) / 2, face.Position.Z) * face.Rotation
		ghost({
			Name = "Waterfall",
			Size = Vector3.new(12, height, 0.6),
			CFrame = sheetCf,
			Color = COLORS.water,
			Transparency = 0.25,
			Parent = f,
		})
		for i = -1, 1 do
			ghost({
				Name = "Streak",
				Size = Vector3.new(0.5, height, 0.7),
				CFrame = sheetCf * CFrame.new(i * 3.6 + jitter(0.3), 0, 0),
				Color = COLORS.foam,
				Transparency = 0.45,
				Parent = f,
			})
		end
		for i = -1, 1 do
			ball(face.Position + face.RightVector * i * 3.8 + Vector3.new(0, top, 0), 4.4, COLORS.foam, f)
		end
		-- Spray where it meets the clouds.
		local spray = ghost({
			Name = "Spray",
			Size = Vector3.new(6, 1, 3),
			Position = Vector3.new(face.Position.X, bottom + 1, face.Position.Z),
			Transparency = 1,
			Parent = f,
		})
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(COLORS.foam)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 8) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(1.5, 2.5)
		emitter.Rate = 12
		emitter.Speed = NumberRange.new(2, 4)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Parent = spray
	end
	return f
end

-- Places a solid kit piece (rock, stump, log) unless it would touch a solid part of the course
-- (Workspace.Graybox: stones, gates, ramps, ledges), so scenery never changes a jump.
local function placeClear(piece: string, cf: CFrame, parent: Instance, scale: number?): Model?
	local m = NatureKit.place(piece, cf, parent, scale)
	local graybox = Workspace:FindFirstChild("Graybox")
	if not m or not graybox then
		return m
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { graybox }
	local box, size = m:GetBoundingBox()
	for _, hit in Workspace:GetPartBoundsInBox(box, size + Vector3.new(3, 3, 3), params) do
		if hit.CanCollide then
			m:Destroy()
			return nil
		end
	end
	return m
end

-- Boulders along the rim, half sunk.
local function boulders(island, parent: Instance)
	local f = folder("Boulders", parent)
	for _, lobe in island.lobes do
		for _ = 1, math.floor(lobe[3] / 10) do
			local angle = rng:NextNumber(0, math.pi * 2)
			local x = lobe[1] + math.cos(angle) * (lobe[3] - 2.5)
			local z = lobe[2] + math.sin(angle) * (lobe[3] - 2.5)
			-- only on the outer rim, not inside another lobe
			if not insideLobes(island, x + math.cos(angle) * 4, z + math.sin(angle) * 4) then
				if NatureKit.available() then
					local list = if rng:NextNumber() < 0.3 then NatureKit.ROCKS else NatureKit.SMALL_ROCKS
					placeClear(
						NatureKit.pick(list, rng),
						NatureKit.yawed(Vector3.new(x, island.top, z), rng),
						f,
						rng:NextNumber(0.9, 1.3)
					)
					continue
				end
				ball(Vector3.new(x, island.top - 0.3, z), rng:NextNumber(2, 4), COLORS.boulder, f, true).Material =
					Enum.Material.Rock
			end
		end
	end
	return f
end

-- Scatter -----------------------------------------------------------------------------------------
-- Groves, orchards, lone trees, cloud-shrub meadows and flower patches are placed at random (seeded,
-- so a rebuild gives the same island), each kept off the paths, ponds, buildings, fields, and the
-- hiding spots' open floor.

local function segmentDistance(x: number, z: number, a, b): number
	local ax, az, bx, bz = a[1], a[2], b[1], b[2]
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1) else 0
	local px, pz = ax + dx * t, az + dz * t
	return math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
end

-- A placement checker for one island. `taken` collects what's been placed so far.
local function makeSpace(island)
	local taken = {} -- { x, z, r }
	local village = villageRects(island)
	local space = {}
	function space.free(x: number, z: number, r: number, opts: { [string]: any }?): boolean
		local o = opts or {}
		if not insideLobes(island, x, z, o.rimMargin or 14) then
			return false
		end
		-- Layer 2's tiers: not under a higher tier's rock.
		for _, lobe in island.rockAbove or {} do
			if (x - lobe[1]) ^ 2 + (z - lobe[2]) ^ 2 <= (lobe[3] + r + 4) ^ 2 then
				return false
			end
		end
		for _, pond in island.ponds or {} do
			if math.sqrt((x - pond[1]) ^ 2 + (z - pond[2]) ^ 2) < pond[3] + 6 + r then
				return false
			end
			if pond.fall and segmentDistance(x, z, pond, pond.fall) < 6 + r then
				return false
			end
		end
		local spotClear = o.spotClear or 12
		for _, spot in island.hideSpots or {} do
			if math.sqrt((x - spot[1]) ^ 2 + (z - spot[2]) ^ 2) < spotClear + r then
				return false
			end
		end
		local pathClear = PATH_WIDTH / 2 + 2 + r
		for _, line in island.paths or {} do
			for i = 1, #line - 1 do
				if segmentDistance(x, z, line[i], line[i + 1]) < pathClear then
					return false
				end
			end
		end
		for _, steps in island.steps or {} do
			if segmentDistance(x, z, steps.from, steps.to) < pathClear + 2 then
				return false
			end
		end
		for _, b in island.buildings or {} do
			local reach = (
				if b.kind == "windmill"
					then 12
					elseif b.kind == "gazebo" then 11
					elseif b.kind == "castle" then CASTLE.plinth / 2 + 16 -- the ramp too
					else 13
			) * (b.scale or 1)
			if math.sqrt((x - b.x) ^ 2 + (z - b.z) ^ 2) < reach + 4 + r then
				return false
			end
		end
		for _, rect in village do
			if CanalHouses.inRect(rect, x, z, 4 + r) then
				return false
			end
		end
		-- The course's spots and POIs (Layouts.keepClear) and the Waterfall Cave's stairs.
		for _, c in island.keepClear or {} do
			if math.sqrt((x - c[1]) ^ 2 + (z - c[2]) ^ 2) < c[3] + r then
				return false
			end
		end
		local stairs = island.cave and island.cave.stairs
		if
			stairs
			and x > stairs.x0 - 6 - r
			and x < stairs.x1 + 6 + r
			and z > stairs.z0 - 6 - r
			and z < stairs.z1 + 6 + r
		then
			return false
		end
		for _, c in island.crops or {} do
			if math.abs(x - c.x) < c.w / 2 + 4 + r and math.abs(z - c.z) < c.d / 2 + 4 + r then
				return false
			end
		end
		for _, h in island.haystacks or {} do
			if math.sqrt((x - h[1]) ^ 2 + (z - h[2]) ^ 2) < 4 + r then
				return false
			end
		end
		for _, t in taken do
			if math.sqrt((x - t[1]) ^ 2 + (z - t[2]) ^ 2) < t[3] + r then
				return false
			end
		end
		return true
	end
	function space.take(x: number, z: number, r: number)
		table.insert(taken, { x, z, r })
	end
	-- A free point within `r` of (x, z), or nil after `tries`.
	function space.near(x: number, z: number, within: number, r: number, opts, tries: number?)
		for _ = 1, tries or 30 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local dist = math.sqrt(rng:NextNumber()) * within
			local px, pz = x + math.cos(angle) * dist, z + math.sin(angle) * dist
			if space.free(px, pz, r, opts) then
				return px, pz
			end
		end
		return nil
	end
	return space
end

local function placeTree(island, kind: string, x: number, z: number, size: number, y: number?, parent: Instance)
	local position = Vector3.new(x, y or groundY(island, x, z), z)
	if NatureKit.available() then
		-- Kit trees at about the old trees' heights (round ~18 * size, hero ~24 * size). Round trees
		-- come as plain, blossom or fruit for variety; orchards ask for "fruit".
		if kind == "hero" then
			NatureKit.landmark(position, 24 * size, parent, rng)
			return
		end
		local family = kind
		if kind == "round" then
			local roll = rng:NextNumber()
			family = if roll < 0.2 then "blossom" elseif roll < 0.32 then "fruit" else "round"
		end
		NatureKit.tree(family, position, 18 * size, parent, rng)
		return
	end
	if kind == "hero" then
		heroTree(position, size, parent)
	elseif kind == "pine" then
		pineTree(position, size, parent)
	else
		roundTree(position, size, parent)
	end
end

local function scatterTrees(island, space, parent: Instance)
	for _, t in island.trees or {} do
		placeTree(island, t.kind or "round", t[1], t[2], t[3], t.y, parent)
		space.take(t[1], t[2], (if t.kind == "hero" then 9 else 5) * t[3])
	end
	for _, o in island.orchards or {} do
		for row = 1, o.rows do
			for col = 1, o.cols do
				local x = o.x + (col - (o.cols + 1) / 2) * o.spacing
				local z = o.z + (row - (o.rows + 1) / 2) * o.spacing
				if space.free(x, z, 3) then
					placeTree(island, "fruit", x, z, rng:NextNumber(0.8, 0.95), nil, parent)
					space.take(x, z, 4)
				end
			end
		end
	end
	for _, g in island.groves or {} do
		for _ = 1, g[4] do
			local kind = g.kind or "round"
			if kind == "mixed" then
				kind = if rng:NextNumber() < 0.5 then "pine" else "round"
			end
			local size = if kind == "pine" then rng:NextNumber(1.1, 1.8) else rng:NextNumber(1, 1.6)
			local x, z = space.near(g[1], g[2], g[3], 4 * size)
			if x then
				placeTree(island, kind, x, z, size, nil, parent)
				space.take(x, z, 4 * size)
			end
		end
	end
	local minX, maxX, minZ, maxZ = bounds(island)
	for _ = 1, island.scatterTrees or 0 do
		for _ = 1, 40 do
			local x, z = rng:NextNumber(minX, maxX), rng:NextNumber(minZ, maxZ)
			local size = rng:NextNumber(0.9, 1.5)
			if space.free(x, z, 10 * size) then
				placeTree(island, if rng:NextNumber() < 0.25 then "pine" else "round", x, z, size, nil, parent)
				space.take(x, z, 5 * size)
				break
			end
		end
	end
end

local function scatterShrubs(island, space, parent: Instance)
	-- Every hiding spot gets two or three shrubs just past its open floor, so a disguised critter
	-- there sits among look-alikes.
	for _, spot in island.hideSpots or {} do
		local count = rng:NextInteger(2, 3)
		local start = rng:NextNumber(0, math.pi * 2)
		for i = 1, count do
			local angle = start + i * math.pi * 2 / count + jitter(0.5)
			local dist = rng:NextNumber(9, 12)
			local x, z = spot[1] + math.cos(angle) * dist, spot[2] + math.sin(angle) * dist
			if space.free(x, z, 2, { spotClear = 8, rimMargin = 6 }) then
				local size = rng:NextNumber(0.9, 1.3)
				cloudShrub(Vector3.new(x, groundY(island, x, z) - 0.3, z), size, parent)
				space.take(x, z, 3 * size)
			end
		end
	end
	for _, field in island.shrubFields or {} do
		for _ = 1, field[4] do
			local x, z = space.near(field[1], field[2], field[3], 3, { spotClear = 9, rimMargin = 6 })
			if x then
				local size = rng:NextNumber(0.8, 1.5)
				cloudShrub(Vector3.new(x, groundY(island, x, z) - 0.3, z), size, parent)
				space.take(x, z, 3 * size)
			end
		end
	end
end

local function scatterFlowers(island, parent: Instance)
	for _, patch in island.flowers or {} do
		daisies(island, patch, parent)
	end
	local minX, maxX, minZ, maxZ = bounds(island)
	for _ = 1, island.scatterFlowers or 0 do
		for _ = 1, 20 do
			local x, z = rng:NextNumber(minX, maxX), rng:NextNumber(minZ, maxZ)
			if insideLobes(island, x, z, 12) then
				daisies(island, { x, z, rng:NextNumber(6, 12), rng:NextInteger(6, 12) }, parent)
				break
			end
		end
	end
end

-- Nature-kit extras: reeds round the ponds and lily pads on them, stumps, logs and mushroom rings
-- in the groves, and rock clusters over the open meadow. Placed through `space`, so they keep off
-- paths, steps, hiding spots, buildings and the village like the trees do. Only reeds and lilies
-- (no collision) go in the ponds' clear ring.
local function natureExtras(island, space, parent: Instance)
	if not NatureKit.available() then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = false
	for _, pond in island.ponds or {} do
		local px, pz, pr = pond[1], pond[2], pond[3]
		local hit = Workspace:Raycast(Vector3.new(px, island.top + 20, pz), Vector3.new(0, -40, 0), params)
		local water = if hit and hit.Material == WATER then hit.Position.Y else island.top - 0.5
		local fallDir = if pond.fall
			then (Vector3.new(pond.fall[1], 0, pond.fall[2]) - Vector3.new(px, 0, pz)).Unit
			else nil
		for i = 1, math.floor(pr * 0.8) do
			local a = i * 2 * math.pi / math.floor(pr * 0.8) + jitter(0.15)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			if fallDir and dir:Dot(fallDir) > 0.85 then
				continue -- leave the stream's mouth open
			end
			local r = pr + rng:NextNumber(0.3, 1.8)
			local x, z = px + dir.X * r, pz + dir.Z * r
			if rng:NextNumber() < 0.7 then
				NatureKit.place(
					NatureKit.pick(NatureKit.REEDS, rng),
					NatureKit.yawed(Vector3.new(x, island.top, z), rng),
					parent
				)
			end
		end
		for _ = 1, math.max(1, math.floor(pr / 3)) do
			local a = rng:NextNumber(0, 2 * math.pi)
			local r = math.sqrt(rng:NextNumber()) * pr * 0.65
			NatureKit.place(
				NatureKit.pick(NatureKit.LILIES, rng),
				NatureKit.yawed(Vector3.new(px + math.cos(a) * r, water, pz + math.sin(a) * r), rng),
				parent
			)
		end
	end
	for _, g in island.groves or {} do
		for k = 1, 3 do
			local x, z = space.near(g[1], g[2], g[3] + 6, 4)
			if x then
				local list = if k == 1 then NatureKit.MUSHROOMS elseif k == 2 then NatureKit.STUMPS else NatureKit.LOGS
				placeClear(
					NatureKit.pick(list, rng),
					NatureKit.yawed(Vector3.new(x, groundY(island, x, z), z), rng),
					parent
				)
				space.take(x, z, 4)
			end
		end
	end
	local minX, maxX, minZ, maxZ = bounds(island)
	for _ = 1, math.floor((island.scatterTrees or 0) / 2) do
		for _ = 1, 30 do
			local x, z = rng:NextNumber(minX, maxX), rng:NextNumber(minZ, maxZ)
			if space.free(x, z, 7) then
				local cluster = model("Rocks", parent)
				local y = groundY(island, x, z)
				local big = if rng:NextNumber() < 0.4 then NatureKit.BOULDERS else NatureKit.ROCKS
				placeClear(NatureKit.pick(big, rng), NatureKit.yawed(Vector3.new(x, y, z), rng), cluster)
				for _ = 1, rng:NextInteger(1, 2) do
					local a = rng:NextNumber(0, 2 * math.pi)
					local sx, sz = x + math.cos(a) * 5, z + math.sin(a) * 5
					placeClear(
						NatureKit.pick(NatureKit.SMALL_ROCKS, rng),
						NatureKit.yawed(Vector3.new(sx, groundY(island, sx, sz), sz), rng),
						cluster
					)
				end
				local a = rng:NextNumber(0, 2 * math.pi)
				local qx, qz = x + math.cos(a) * 4, z + math.sin(a) * 4
				placeClear(
					NatureKit.pick(NatureKit.PEBBLES, rng),
					NatureKit.yawed(Vector3.new(qx, groundY(island, qx, qz), qz), rng),
					cluster
				)
				space.take(x, z, 8)
				break
			end
		end
	end
end

-- Sub-islands: small floating islands round a main island, each a little island of its own (grass
-- top, cliff, spires, a small hill) with a tree or two, cloud shrubs and boulders.
local function buildSubIslands(island, parent: Instance)
	local subs = island.subIslands
	if not subs or #subs == 0 then
		return
	end
	local f = folder("SubIslands", parent)
	for i, sub in subs do
		local x, z, r = sub[1], sub[2], sub[3]
		local angle = rng:NextNumber(0, math.pi * 2)
		local mini = {
			top = sub.top,
			depth = math.floor(r * 1.4),
			lobes = {
				{ x, z, r },
				{ x + math.cos(angle) * r * 0.55, z + math.sin(angle) * r * 0.55, r * 0.6 },
			},
			hills = { { x + jitter(r * 0.2), z + jitter(r * 0.2), r * 0.55, math.max(2, math.floor(r / 7)) } },
		}
		clearTerrain(mini)
		buildTerrain(mini)
		flattenTop(mini)
		local m = model(string.format("SubIsland%d", i), f)
		local trees = if r >= 30 then 2 elseif r >= 22 then 1 else 0
		for k = 1, trees do
			local a = angle + math.pi + k * 1.3
			local tx, tz = x + math.cos(a) * r * 0.35, z + math.sin(a) * r * 0.35
			local kind = if rng:NextNumber() < 0.4 then "pine" else "round"
			placeTree(mini, kind, tx, tz, rng:NextNumber(0.9, 1.3), nil, m)
		end
		for k = 1, rng:NextInteger(1, 3) do
			local a = angle + k * 2.1
			local sx, sz = x + math.cos(a) * r * 0.6, z + math.sin(a) * r * 0.6
			cloudShrub(Vector3.new(sx, groundY(mini, sx, sz) - 0.3, sz), rng:NextNumber(0.9, 1.3), m)
		end
		boulders(mini, m)
	end
end

-- The Waterfall Cave (Daisy's `cave`): a solid rock block in the west cliff, a room dug out of it
-- behind the pond's waterfall, a mouth through the cliff face, and stone stairs down from the
-- meadow. The Loop's stray nook is on its floor (Layouts).
local function carveCave(island, parent: Instance)
	local cave = island.cave
	if not cave then
		return
	end
	local floorY = island.top + cave.floor
	local room, mouth, stairs = cave.room, cave.mouth, cave.stairs
	local function block(x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, material)
		terrain:FillBlock(
			CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			material
		)
	end
	-- The rock round it, flush with the cliff face (the waterfall stays just outside).
	block(room.x0 - 3, room.z0 - 8, stairs.x1, room.z1 + 8, floorY - 12, island.top - 6, CLIFF)
	-- The room, its mouth out through the cliff face, and the stairwell.
	block(room.x0, room.z0, room.x1, room.z1, floorY, floorY + cave.height, Enum.Material.Air)
	block(room.x0 - 12, mouth.z0, room.x0 + 2, mouth.z1, floorY, floorY + cave.height - 2, Enum.Material.Air)
	local f = model("WaterfallCave", parent)
	local run = stairs.x1 - stairs.x0
	local count = -cave.floor
	for i = 0, count - 1 do
		-- step i: from the meadow (x1) down toward the room (x0), one stud lower each
		local x = stairs.x1 - (i + 0.5) * run / count
		local y = island.top - i - 1
		block(x - run / count / 2, stairs.z0, x + run / count / 2, stairs.z1, y, island.top + 2, Enum.Material.Air)
		part({
			Name = "Step",
			Size = Vector3.new(run / count + 0.2, 1, stairs.z1 - stairs.z0),
			Position = Vector3.new(x, y - 0.5, (stairs.z0 + stairs.z1) / 2),
			Color = COLORS.paver,
			Material = Enum.Material.Slate,
			Parent = f,
		})
	end
	-- The room's floor and a soft glow so it isn't pitch dark.
	part({
		Name = "CaveFloor",
		Size = Vector3.new(room.x1 - room.x0, 1, room.z1 - room.z0),
		Position = Vector3.new((room.x0 + room.x1) / 2, floorY - 0.5, (room.z0 + room.z1) / 2),
		Color = COLORS.stone,
		Material = Enum.Material.Slate,
		Parent = f,
	})
	local lamp = ghost({
		Name = "Glow",
		Size = Vector3.new(1, 1, 1),
		Position = Vector3.new((room.x0 + room.x1) / 2, floorY + cave.height - 3, (room.z0 + room.z1) / 2),
		Transparency = 1,
		Parent = f,
	})
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(200, 230, 255)
	light.Parent = lamp
	for i = 1, 6 do
		ball(
			Vector3.new(room.x0 + 3, floorY + 1, room.z0 + i * (room.z1 - room.z0) / 7),
			rng:NextNumber(2, 3.5),
			COLORS.boulder,
			f,
			true
		).Material =
			Enum.Material.Rock
	end
end

-- Cloud banks: white puffs that spill over the plateau's lip and down its cliffs. Big cascades down
-- the cliffs between plateaus (kept off the stage faces and course spots), smaller tufts round the
-- outer rims. Scenery only (no collision).
local function cloudBanks(island, parent: Instance)
	local f = folder("CloudBanks", parent)
	local function nearCourse(x: number, z: number, margin: number): boolean
		for _, c in island.keepClear or {} do
			if math.sqrt((x - c[1]) ^ 2 + (z - c[2]) ^ 2) < c[3] + margin then
				return true
			end
		end
		return false
	end
	for _, lobe in island.lobes do
		local x, z, r = lobe[1], lobe[2], lobe[3]
		local count = math.floor(2 * math.pi * r / 50)
		for k = 1, count do
			local a = (k + rng:NextNumber(-0.3, 0.3)) * 2 * math.pi / count
			local dx, dz = math.cos(a), math.sin(a)
			local px, pz = x + dx * (r + 1), z + dz * (r + 1)
			-- only the outer lip (not a seam with another lobe), and not every spot
			if insideLobes(island, x + dx * (r + 10), z + dz * (r + 10)) or rng:NextNumber() < 0.3 then
				continue
			end
			if nearCourse(px, pz, if lobe.down then 50 else 25) then
				continue
			end
			-- A roll of cloud along the lip, then a spill down the face that widens as it falls.
			local tx, tz = -dz, dx -- along the rim
			local function puff(along: number, out: number, y: number, d: number)
				ball(
					Vector3.new(px + dx * out + tx * along, y, pz + dz * out + tz * along),
					d,
					if rng:NextNumber() < 0.3 then COLORS.cloudShade else COLORS.cloud,
					f
				).CastShadow =
					false
			end
			for i = -1, 1 do
				puff(
					i * rng:NextNumber(6, 9),
					rng:NextNumber(0, 3),
					island.top + rng:NextNumber(-1.5, 1),
					rng:NextNumber(12, 18)
				)
			end
			local drop = if lobe.down then lobe.down * rng:NextNumber(0.35, 0.85) else rng:NextNumber(12, 34)
			local n = math.floor(drop / 9) + 1
			for i = 1, n do
				local t = i / n
				local spread = 6 + t * 10
				for _ = 1, if lobe.down then 3 else 2 do
					puff(
						rng:NextNumber(-spread, spread),
						2 + t * 8 + rng:NextNumber(0, 3),
						island.top - t * drop + rng:NextNumber(-2, 2),
						rng:NextNumber(12, 20) * (1 - t * 0.25)
					)
				end
			end
		end
	end
	return f
end

-- One island -----------------------------------------------------------------------------------------

local function buildIsland(name: string, parent: Instance, layerKey: string?)
	local island = Islands.placed(layerKey or "Layer1", name)
	buildTerrain(island)
	carveCanals(island)
	local root = folder(name, parent)
	carveCave(island, root)
	root:SetAttribute("Zone", island.zone)
	root:SetAttribute("Title", island.title)
	buildPaths(island, root)

	local buildings = folder("Buildings", root)
	for _, b in island.buildings or {} do
		local y = b.y or groundY(island, b.x, b.z)
		local cf = CFrame.new(b.x, y, b.z) * CFrame.Angles(0, math.rad(b.rot or 0), 0)
		if b.kind == "cottage" then
			cottage(cf, b.scale or 1, buildings)
		elseif b.kind == "barn" then
			barn(cf, b.scale or 1, buildings)
		elseif b.kind == "windmill" then
			windmill(cf, b.scale or 1, buildings)
		elseif b.kind == "gazebo" then
			gazebo(cf, b.scale or 1, buildings)
		elseif b.kind == "castle" then
			local foot = (cf * CFrame.new(0, 0, -CASTLE.plinth / 2 - 14)).Position
			castle(cf, groundY(island, foot.X, foot.Z), buildings)
		elseif b.kind == "well" then
			well(cf, buildings)
		end
	end
	for _, spec in island.crops or {} do
		crops(island, spec, buildings)
	end
	buildVillage(island, root)
	for _, h in island.haystacks or {} do
		haystack(Vector3.new(h[1], groundY(island, h[1], h[2]), h[2]), buildings)
	end

	local space = makeSpace(island)
	scatterShrubs(island, space, folder("CloudShrubs", root))
	scatterTrees(island, space, folder("Trees", root))
	scatterFlowers(island, folder("Flowers", root))
	flattenTop(island)
	for _, b in island.buildings or {} do
		if b.kind == "castle" then
			carveCastle(b)
		end
	end
	refillWater(island)
	waterfalls(island, root)
	boulders(island, root)
	natureExtras(island, space, folder("Nature", root))
	cloudBanks(island, root)
	buildSubIslands(island, root)

	-- Feature slots: empty anchors for later features (mini-obbies, secrets, NPCs).
	local slots = folder("FeatureSlots", root)
	for _, slot in island.featureSlots or {} do
		local anchor = ghost({
			Name = slot.name,
			Size = Vector3.new(2, 2, 2),
			Position = Vector3.new(slot.x, slot.y or groundY(island, slot.x, slot.z), slot.z),
			Transparency = 1,
			Parent = slots,
		})
		anchor:SetAttribute("Note", slot.note)
		CollectionService:AddTag(anchor, "FeatureSlot")
	end
	return root
end

-- The course's stones: rock undersides so they read as little floating islands. Scenery only.
local function dressStones(layout, parent: Instance)
	local graybox = Workspace:FindFirstChild("Graybox")
	local layer = graybox and graybox:FindFirstChild(layout.folder)
	if not layer then
		return
	end
	local undersides = folder("StoneUndersides", parent)
	for _, f in { "Climb", "Spur", "Summit", "FastDrop", "Gates" } do
		local group = layer:FindFirstChild(f)
		if not group then
			continue
		end
		for _, pad in group:GetChildren() do
			-- (The Spur's and Summit's climbs are ClimbDresser's.)
			if not pad:IsA("BasePart") or pad:GetAttribute("Climb") then
				continue
			end
			-- Island terraces and gates sit in the island's terrain: stone, no underside.
			if f == "Gates" or pad.Name:find("Ledge") then
				pad.Material = Enum.Material.Cobblestone
				continue
			end
			pad.Material = if pad.Name:find("Rest") then Enum.Material.Slate else Enum.Material.Grass
			local top = pad.Position.Y + pad.Size.Y / 2
			local d = math.min(pad.Size.X, pad.Size.Z)
			ball(Vector3.new(pad.Position.X, top - 3 - d * 0.22, pad.Position.Z), d * 0.98, COLORS.boulder, undersides).Material =
				Enum.Material.Rock
			ball(
				Vector3.new(pad.Position.X + jitter(0.4), top - 3 - d * 0.75, pad.Position.Z + jitter(0.4)),
				d * 0.55,
				COLORS.boulder,
				undersides
			).Material =
				Enum.Material.Rock
		end
	end
	-- The safe path and the ways down read as wooden sky bridges.
	for _, name in { "SafePath", "SpurWayDown", "SummitWayDown" } do
		local path = layer:FindFirstChild(name)
		for _, p in if path then path:GetDescendants() else {} do
			if p:IsA("BasePart") and p.Transparency < 1 then
				p.Material = Enum.Material.WoodPlanks
				p.Color = if p.Name == "Lip" then COLORS.timber else Color3.fromRGB(206, 172, 128)
			end
		end
	end
end

-- The cloud sea: soft white puffs over the catch clouds, low near the plot ring and big out in the
-- sea. Its floor is solid: past the hub's Baseplate there's nothing else to land on, and a fall
-- has to come to rest inside the catch cloud for CheckpointService to see it.
-- Only a puff's cap shows, so the sea uses few, wide puffs: a cap's radius is about sqrt(rise * d),
-- and the spacing keeps neighbours touching. (Every puff is drawn in full; the first version's
-- 2,950 were the plaza's heaviest scenery, 2026-12-22.)
local SEA_NEAR = 520 -- from the plaza; past this the puffs are bigger and further apart
local SEA_PUFFS = {
	near = { spacing = 44, d = { 62, 90 }, rise = { 5, 9 } },
	far = { spacing = 60, d = { 95, 130 }, rise = { 6, 10 } },
	stones = { spacing = 9, d = { 8, 13 }, rise = { 3.5, 5 } }, -- under the Loop's first stones
	lake = { spacing = 30, d = { 48, 78 }, rise = { 5, 10 } },
}

local function cloudSea(layout, parent: Instance)
	local seaRng = Random.new(20261222)
	local sea = folder("CloudSea", parent)
	local placed = {}
	for _, name in Islands.Order.Layer1 do
		table.insert(placed, Islands.placed("Layer1", name))
	end
	local function underIsland(x: number, z: number): boolean
		for _, island in placed do
			if insideLobes(island, x, z, 30) then
				return true
			end
		end
		return false
	end
	-- Fills a rectangle with one kind of puff, where `keep` says so.
	local function fill(kind, minX: number, maxX: number, minZ: number, maxZ: number, keep: (number, number) -> boolean)
		local x = minX + kind.spacing / 2
		while x < maxX do
			local z = minZ + kind.spacing / 2
			while z < maxZ do
				if keep(x, z) then
					local d = seaRng:NextNumber(kind.d[1], kind.d[2])
					local wobble = kind.spacing * 0.3
					ball(
						Vector3.new(
							x + seaRng:NextNumber(-wobble, wobble),
							seaRng:NextNumber(kind.rise[1], kind.rise[2]) - d / 2,
							z + seaRng:NextNumber(-wobble, wobble)
						),
						d,
						if seaRng:NextNumber() < 0.3 then COLORS.cloudShade else COLORS.cloud,
						sea
					).CastShadow =
						false
				end
				z += kind.spacing
			end
			x += kind.spacing
		end
	end
	for _, cloud in layout.catchClouds do
		local minX, maxX = cloud.min.X, cloud.max.X
		local minZ, maxZ = cloud.min.Z, cloud.max.Z
		part({
			Name = "CloudFloor",
			Size = Vector3.new(maxX - minX, 0.4, maxZ - minZ),
			Position = Vector3.new((minX + maxX) / 2, 0.25, (minZ + maxZ) / 2),
			Color = COLORS.cloudShade,
			Material = Enum.Material.SmoothPlastic,
			CastShadow = false,
			Parent = sea,
		})
		if cloud.name == "CatchCloud_Sea" then
			fill(SEA_PUFFS.near, minX, maxX, minZ, maxZ, function(x, z)
				return x * x + z * z < SEA_NEAR ^ 2 and not underIsland(x, z)
			end)
			fill(SEA_PUFFS.far, minX, maxX, minZ, maxZ, function(x, z)
				return x * x + z * z >= SEA_NEAR ^ 2 and not underIsland(x, z)
			end)
		else
			fill(SEA_PUFFS.stones, minX, maxX, minZ, maxZ, function()
				return true
			end)
		end
	end
	-- The cloud lake inside the crescent: taller puffs (their tops stay under the hop clouds at 12),
	-- heaped up round the Giant Cloud Mound.
	local lake = layout.lake
	if lake then
		local c, radius = lake.center, lake.radius
		fill(SEA_PUFFS.lake, c.X - radius, c.X + radius, c.Z - radius, c.Z + radius, function(x, z)
			return (x - c.X) ^ 2 + (z - c.Z) ^ 2 <= radius * radius and not underIsland(x, z)
		end)
	end
	return sea
end

-- Redoes only floor 1's cloud sea.
function IslandBuilder.rebuildCloudSea()
	local layer = Workspace.SkyIslands:FindFirstChild("Layer1_MeadowHills")
	assert(layer, "build floor 1 first")
	local old = layer:FindFirstChild("CloudSea")
	if old then
		old:Destroy()
	end
	return cloudSea(Layouts.Layer1, layer)
end

-- Clears every bit of terrain in layer 1's sky (above the hub ground), so a rebuild after moving the
-- plateaus leaves nothing behind. In chunks: one huge FillBlock is slow and can fail.
local LAYER1_REGION = { min = Vector3.new(-900, 4, -2000), max = Vector3.new(1900, 700, -170) }
local function clearLayer()
	local CHUNK = 256
	local lo, hi = LAYER1_REGION.min, LAYER1_REGION.max
	local x = lo.X
	while x < hi.X do
		local z = lo.Z
		local x1 = math.min(x + CHUNK, hi.X)
		while z < hi.Z do
			local z1 = math.min(z + CHUNK, hi.Z)
			terrain:FillBlock(
				CFrame.new((x + x1) / 2, (lo.Y + hi.Y) / 2, (z + z1) / 2),
				Vector3.new(x1 - x, hi.Y - lo.Y, z1 - z),
				Enum.Material.Air
			)
			z = z1
		end
		x = x1
	end
end

function IslandBuilder.destroy()
	local existing = Workspace:FindFirstChild("SkyIslands")
	if existing then
		existing:Destroy()
	end
end

-- Builds (or rebuilds) Workspace.SkyIslands: every island of layer 1, the stones' dressing and the
-- cloud sea. Needs Workspace.Graybox built first (for the stones).
function IslandBuilder.build()
	IslandBuilder.destroy()
	rng = Random.new(20261209)
	for material, color in MATERIAL_COLORS do
		terrain:SetMaterialColor(material, color)
	end
	terrain.Decoration = true
	local root = Instance.new("Folder")
	root.Name = "SkyIslands"
	local layer1 = folder("Layer1_MeadowHills", root)
	clearLayer()
	for _, name in Islands.Order.Layer1 do
		buildIsland(name, layer1)
	end
	dressStones(Layouts.Layer1, layer1)
	cloudSea(Layouts.Layer1, layer1)
	root.Parent = Workspace
	MapTidy.run(layer1)
	SurveyFixes.run(1)
	ClimbDresser.run()
	return root
end

-- Layer 2: Terraced Kite Town ------------------------------------------------------------------------
-- The tiers' terrain (Islands.Layer2 / Layouts.Layer2.islandLobes) and graybox-level props: kite
-- posts at every hiding spot, drying lines on the lower town's greens, kites over the kite field,
-- the sail loft on the east shoulder and the crow's nest on the peak, cloud banks over every tier's
-- edge, and the course pieces' dressing (rock ledges, rope bridges, stone ledges, wooden ways down).
-- The rooftops stay plain blocks (in a few tones, with windows) until the kite-workshop kit
-- replaces them; lower wings and cosmetic house clusters (Layouts.houses) stagger the town.

local KITE_COLORS = {
	Color3.fromRGB(255, 110, 100),
	Color3.fromRGB(255, 200, 80),
	Color3.fromRGB(110, 180, 255),
	Color3.fromRGB(150, 220, 120),
	Color3.fromRGB(220, 130, 230),
}

-- A thin rope (a ghost part) between two points.
local function rope(a: Vector3, b: Vector3, parent: Instance, color: Color3?)
	return ghost({
		Name = "Rope",
		Size = Vector3.new(0.15, 0.15, (b - a).Magnitude),
		CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = color or COLORS.sail,
		Parent = parent,
	})
end

-- A diamond kite at `at`, facing `facing`, with a ribbon tail.
local function kite(at: Vector3, facing: Vector3, size: number, color: Color3, parent: Instance)
	local m = model("Kite", parent)
	local cf = CFrame.lookAt(at, at + facing) * CFrame.Angles(0, 0, math.rad(45))
	ghost({ Name = "Sail", Size = Vector3.new(size, size, 0.15), CFrame = cf, Color = color, Parent = m })
	ghost({
		Name = "Spar",
		Size = Vector3.new(0.2, size * 1.4, 0.2),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(45)),
		Color = COLORS.timber,
		Parent = m,
	})
	for k = 1, 4 do
		ghost({
			Name = "Tail",
			Size = Vector3.new(0.5, 0.25, 0.1),
			CFrame = CFrame.lookAt(at, at + facing)
				* CFrame.new(0, -size * 0.7 - k * 0.9, 0)
				* CFrame.Angles(0, 0, math.rad(if k % 2 == 0 then 25 else -25)),
			Color = KITE_COLORS[(k % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	return m
end

-- A kite post: a pole with a little kite flying off it on a string. Marks a hiding spot.
local function kitePost(base: Vector3, parent: Instance, k: number)
	local m = model("KitePost", parent)
	column(base, 7, 0.5, COLORS.timber, m, true).Name = "Pole"
	local top = base + Vector3.new(0, 7, 0)
	local angle = k * 1.7
	local at = top + Vector3.new(math.cos(angle) * 6, 6, math.sin(angle) * 6)
	rope(top, at, m)
	kite(at, Vector3.new(math.cos(angle), 0, math.sin(angle)), 2.2, KITE_COLORS[(k % #KITE_COLORS) + 1], m)
	return m
end

-- A drying line: two posts and a rope with kite sails and cloth pegged on it.
local function dryingLine(a: Vector3, b: Vector3, parent: Instance, k: number)
	local m = model("DryingLine", parent)
	for _, p in { a, b } do
		column(p, 6, 0.4, COLORS.timber, m, true).Name = "Post"
	end
	local ta, tb = a + Vector3.new(0, 5.6, 0), b + Vector3.new(0, 5.6, 0)
	rope(ta, tb, m)
	local n = math.floor((b - a).Magnitude / 3)
	for i = 1, n - 1 do
		local p = ta:Lerp(tb, i / n) - Vector3.new(0, 1.1, 0)
		local hungKite = (i + k) % 4 == 0
		ghost({
			Name = if hungKite then "HungKite" else "Cloth",
			Size = if hungKite then Vector3.new(1.7, 1.7, 0.1) else Vector3.new(1.8, 2, 0.1),
			CFrame = CFrame.lookAt(p, p + (tb - ta):Cross(Vector3.yAxis))
				* (if hungKite then CFrame.Angles(0, 0, math.rad(45)) else CFrame.new()),
			Color = KITE_COLORS[((i + k) % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	return m
end

-- Scenery kites (Connor, 2026-12-15: "more kites"). They fly high on long strings from rooftop
-- masts, the kite field, the sail loft and the crow's nest, never from a short post at ledge
-- height (that's the hunt's hiding-spot marker), and keep away from the hunt clusters and the
-- course. Few parts each (string, sail, two to four tail bits), ghosts, all downwind. Each is a
-- Sway model pivoted on its tether; Spinners bobs it on players' devices.
local WIND = Vector3.new(0.8, 0, -0.6).Unit
local KITE_SHAPES = { "diamond", "delta", "box", "tail" }

local function sceneryKite(
	tether: Vector3,
	height: number,
	out: number,
	size: number,
	shape: string,
	k: number,
	parent: Instance
)
	local m = model("SceneryKite", parent)
	local at = tether + WIND * out + Vector3.new(0, height, 0)
	local color = KITE_COLORS[(k % #KITE_COLORS) + 1]
	local accent = KITE_COLORS[((k + 2) % #KITE_COLORS) + 1]
	local face = CFrame.lookAt(at, at - WIND)
	rope(tether, at, m)
	local tails = 2
	if shape == "delta" then
		for _, side in { -1, 1 } do
			ghost({
				Name = "Sail",
				ClassName = "WedgePart",
				Size = Vector3.new(0.15, size, size * 0.55),
				CFrame = face
					* CFrame.new(side * size * 0.27, 0, 0)
					* CFrame.Angles(0, math.rad(if side == 1 then 90 else -90), 0),
				Color = if side == 1 then color else accent,
				Parent = m,
			})
		end
		tails = 1
	elseif shape == "box" then
		for i, dy in { size * 0.3, -size * 0.3 } do
			ghost({
				Name = "Cell",
				Size = Vector3.new(size * 0.5, size * 0.32, size * 0.5),
				CFrame = face * CFrame.new(0, dy, 0),
				Color = if i == 1 then color else accent,
				Transparency = 0.15,
				Parent = m,
			})
		end
		tails = 1
	else
		ghost({
			Name = "Sail",
			Size = Vector3.new(size, size, 0.15),
			CFrame = face * CFrame.Angles(0, 0, math.rad(45)),
			Color = color,
			Parent = m,
		})
		tails = if shape == "tail" then 4 else 2
	end
	for i = 1, tails do
		ghost({
			Name = "Tail",
			Size = Vector3.new(size * 0.18, size * 0.5, 0.1),
			CFrame = face
				* CFrame.new(0, -size * 0.75 - (i - 0.5) * size * 0.5, 0)
				* CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 20 else -20)),
			Color = KITE_COLORS[((i + k) % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	m.WorldPivot = CFrame.lookAt(tether, tether + WIND)
	m:SetAttribute("SwayAngle", 1.5 + (k % 3) * 0.75)
	m:SetAttribute("SwayPhase", k * 1.37)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "Sway")
	return m
end

-- Laundry or cloth on a line between two points (no posts): across alleys and nooks.
local function clothLine(a: Vector3, b: Vector3, parent: Instance, k: number)
	local m = model("ClothLine", parent)
	rope(a, b, m)
	local n = math.max(2, math.floor((b - a).Magnitude / 2.4))
	for i = 1, n - 1 do
		local p = a:Lerp(b, i / n) - Vector3.new(0, 1, 0)
		ghost({
			Name = "Cloth",
			Size = Vector3.new(1.4, 1.8, 0.1),
			CFrame = CFrame.lookAt(p, p + (b - a):Cross(Vector3.yAxis)),
			Color = KITE_COLORS[((i + k) % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	return m
end

local function crowsNest(spec, parent: Instance)
	local m = model("CrowsNest", parent)
	local base = Vector3.new(spec.x, spec.top, spec.z)
	column(base, 26, 2.4, COLORS.timber, m, true).Name = "Mast"
	local deck = base + Vector3.new(0, 24, 0)
	part({
		Name = "Basket",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, 9, 9),
		CFrame = CFrame.new(deck + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(150, 104, 70),
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	column(deck + Vector3.new(0, 3, 0), 12, 0.4, COLORS.timber, m, true).Name = "Flagpole"
	ghost({
		Name = "Pennant",
		Size = Vector3.new(0.1, 2.4, 5),
		CFrame = CFrame.new(deck + Vector3.new(0, 13.5, 2.5)),
		Color = KITE_COLORS[1],
		Parent = m,
	})
	-- Kites tethered to the mast, flying high over the peak.
	for k = 1, 3 do
		local a = k * 2.1
		local at = deck + Vector3.new(math.cos(a) * 18, 16 + k * 5, math.sin(a) * 18)
		rope(deck + Vector3.new(0, 2, 0), at, m)
		kite(at, Vector3.new(math.cos(a), 0, math.sin(a)), 4, KITE_COLORS[k + 1], m)
	end
	return m
end

local function sailLoft(spec, parent: Instance)
	local m = model("SailLoft", parent)
	local base = Vector3.new(spec.x, spec.top, spec.z)
	part({
		Name = "Loft",
		Size = Vector3.new(16, 16, 22),
		CFrame = CFrame.new(base + Vector3.new(0, 8, 0)),
		Color = COLORS.wall,
		Parent = m,
	})
	part({
		Name = "Roof",
		ClassName = "WedgePart",
		Size = Vector3.new(16, 6, 11),
		CFrame = CFrame.new(base + Vector3.new(0, 19, -5.5)),
		Color = COLORS.roofBlue,
		Parent = m,
	})
	part({
		Name = "Roof",
		ClassName = "WedgePart",
		Size = Vector3.new(16, 6, 11),
		CFrame = CFrame.new(base + Vector3.new(0, 19, 5.5)) * CFrame.Angles(0, math.rad(180), 0),
		Color = COLORS.roofBlue,
		Parent = m,
	})
	-- Sails hung out to dry on the gable ends, and a lookout platform on the east side.
	for _, side in { -1, 1 } do
		ghost({
			Name = "Sail",
			Size = Vector3.new(0.1, 10, 8),
			CFrame = CFrame.new(base + Vector3.new(side * 8.6, 9, 0)),
			Color = COLORS.sail,
			Parent = m,
		})
	end
	part({
		Name = "Lookout",
		Size = Vector3.new(10, 1, 10),
		CFrame = CFrame.new(base + Vector3.new(16, 12, 0)),
		Color = Color3.fromRGB(196, 158, 112),
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	for _, c in { { 12, -4 }, { 12, 4 }, { 20, -4 }, { 20, 4 } } do
		column(base + Vector3.new(c[1], 0, c[2]), 11.5, 0.8, COLORS.timber, m, true).Name = "Stilt"
	end
	return m
end

local function kiteField(spec, parent: Instance)
	local m = model("KiteField", parent)
	for k = 1, 6 do
		local a = k * 1.05
		local stake = Vector3.new(spec.x + math.cos(a) * spec.r * 0.4, spec.top, spec.z + math.sin(a) * spec.r * 0.4)
		column(stake, 1.2, 0.4, COLORS.timber, m, true).Name = "Stake"
		local at = stake + Vector3.new(math.cos(a + 0.6) * 20, 34 + (k % 3) * 9, math.sin(a + 0.6) * 20)
		rope(stake + Vector3.new(0, 1.2, 0), at, m)
		kite(at, Vector3.new(math.cos(a), 0, math.sin(a)), 5 + (k % 2) * 2, KITE_COLORS[(k % #KITE_COLORS) + 1], m)
	end
	return m
end

-- The course pieces' look: rock ledges on the Summit, rope bridges, stone spawn ledges and rest pad,
-- wooden ways down. Rooftops keep the graybox look.
local function dressLayer2(layout, parent: Instance)
	local graybox = Workspace:FindFirstChild("Graybox")
	local layer = graybox and graybox:FindFirstChild(layout.folder)
	if not layer then
		return
	end
	local undersides = folder("RockUndersides", parent)
	for _, zone in layout.zones do
		local f = layer:FindFirstChild(zone.name)
		for _, pad in if f then f:GetChildren() else {} do
			if not pad:IsA("BasePart") then
				continue
			end
			if pad.Name:find("Ledge") or pad.Name:find("Rest") then
				pad.Material = Enum.Material.Cobblestone
			elseif pad.Name:find("String") then
				pad.Material = Enum.Material.WoodPlanks
				pad.Color = Color3.fromRGB(206, 172, 128)
			elseif pad.Name:find("Rock") then
				pad.Material = Enum.Material.Slate
				local top = pad.Position.Y + pad.Size.Y / 2
				local d = math.min(pad.Size.X, pad.Size.Z)
				ball(
					Vector3.new(pad.Position.X, top - 2.5 - d * 0.2, pad.Position.Z),
					d * 1.05,
					COLORS.boulder,
					undersides
				).Material =
					Enum.Material.Rock
			end
		end
		local way = layer:FindFirstChild(zone.wayDown.name)
		for _, p in if way then way:GetDescendants() else {} do
			if p:IsA("BasePart") and p.Transparency < 1 then
				p.Material = Enum.Material.WoodPlanks
				p.Color = if p.Name == "Lip" then COLORS.timber else Color3.fromRGB(206, 172, 128)
			end
		end
	end
	local landing = layer:FindFirstChild(layout.landing.name)
	if landing then
		landing.Material = Enum.Material.Cobblestone
	end
end

-- Graybox houses (Layouts.Layer2.houses): plaster block, gable or flat roof, door and windows,
-- sometimes a chimney. Wings hang off the course's rooftops; the rest stand in the clusters.
local PLASTER = {
	Color3.fromRGB(246, 238, 220),
	Color3.fromRGB(250, 228, 190),
	Color3.fromRGB(220, 232, 244),
	Color3.fromRGB(244, 214, 210),
	Color3.fromRGB(226, 236, 206),
}
local ROOFS = {
	COLORS.roof,
	COLORS.roofBlue,
	Color3.fromRGB(110, 100, 98),
	COLORS.gazeboRoof,
	Color3.fromRGB(196, 132, 74),
}
local ROOFTOP_TONES = {
	Color3.fromRGB(214, 104, 82),
	Color3.fromRGB(200, 92, 74),
	Color3.fromRGB(226, 128, 92),
	Color3.fromRGB(190, 110, 90),
}

local function pick(list, k: number)
	return list[(k - 1) % #list + 1]
end

-- Windows (and a door, at street level) on a block's two long faces: ghost panes just proud of the
-- wall, one row per storey.
local function windows(base: CFrame, sx: number, height: number, sz: number, parent: Instance, door: boolean)
	local long, short = sx, sz
	local turn = CFrame.new()
	if sz > sx then
		long, short = sz, sx
		turn = CFrame.Angles(0, math.rad(90), 0)
	end
	local frame = base * turn
	local rows = math.max(1, math.floor((height - 2) / 9 + 0.5))
	local cols = math.max(1, math.floor(long / 6))
	for _, side in { -1, 1 } do
		for row = 1, rows do
			local y = -height / 2 + (row - 1) * 9 + 5
			if y + 1.5 > height / 2 - 0.5 then
				break
			end
			for col = 1, cols do
				local x = -long / 2 + (col - 0.5) * long / cols
				local isDoor = door and side == 1 and row == 1 and col == math.ceil(cols / 2)
				ghost({
					Name = if isDoor then "Door" else "Window",
					Size = if isDoor then Vector3.new(3, 6, 0.2) else Vector3.new(2.4, 3, 0.2),
					CFrame = frame * CFrame.new(x, if isDoor then -height / 2 + 3 else y, side * (short / 2 + 0.1)),
					Color = if isDoor then COLORS.door else COLORS.window,
					Parent = parent,
				})
			end
		end
	end
end

local function house(h, parent: Instance, k: number)
	local m = model(h.name, parent)
	if h.kind == "crate" then
		part({
			Name = "Crate",
			Size = Vector3.new(h.sx, h.top - h.bottom, h.sz),
			CFrame = CFrame.new(h.x, (h.top + h.bottom) / 2, h.z) * CFrame.Angles(0, math.rad(k * 17 % 20), 0),
			Color = Color3.fromRGB(176, 128, 84),
			Material = Enum.Material.WoodPlanks,
			Parent = m,
		})
		return m
	end
	local height = h.top - h.bottom
	local base = CFrame.new(h.x, h.bottom + height / 2, h.z) * CFrame.Angles(0, math.rad(h.yaw), 0)
	part({
		Name = "Body",
		Size = Vector3.new(h.sx, height, h.sz),
		CFrame = base,
		Color = pick(PLASTER, k),
		Material = Enum.Material.Plaster,
		Parent = m,
	})
	windows(base, h.sx, height, h.sz, m, h.kind == "house")
	local roofColor = pick(ROOFS, k * 7 + 3)
	if h.roof == "gable" then
		-- Two wedges meeting on a ridge along the long side, a stud of eave all round.
		local long, short = h.sx, h.sz
		local turn = CFrame.new()
		if h.sz > h.sx then
			long, short = h.sz, h.sx
			turn = CFrame.Angles(0, math.rad(90), 0)
		end
		local rise = h.ridge - h.top
		local top = base * CFrame.new(0, height / 2 + rise / 2, 0) * turn
		local half = short / 2 + 0.5
		for _, side in { -1, 1 } do
			part({
				Name = "Roof",
				ClassName = "WedgePart",
				Size = Vector3.new(long + 1, rise, half),
				CFrame = top
					* CFrame.new(0, 0, side * half / 2)
					* CFrame.Angles(0, if side == 1 then math.rad(180) else 0, 0),
				Color = roofColor,
				Parent = m,
			})
		end
		if h.kind == "house" and k % 3 == 0 then
			part({
				Name = "Chimney",
				Size = Vector3.new(1.6, rise + 2, 1.6),
				CFrame = top * CFrame.new(long / 4, 1, short / 4),
				Color = COLORS.stone,
				Material = Enum.Material.Brick,
				Parent = m,
			})
		end
	else
		part({
			Name = "Cap",
			Size = Vector3.new(h.sx + 0.6, 0.6, h.sz + 0.6),
			CFrame = base * CFrame.new(0, height / 2 + 0.3, 0),
			Color = roofColor,
			Parent = m,
		})
	end
	return m
end

-- Bunting: a rope between two points with little pennants hanging off it.
local function bunting(a: Vector3, b: Vector3, parent: Instance, k: number)
	local m = model("Bunting", parent)
	rope(a, b, m)
	local n = math.max(2, math.floor((b - a).Magnitude / 2.2))
	local along = (b - a).Unit
	local face = along:Cross(Vector3.yAxis)
	for i = 1, n - 1 do
		local p = a:Lerp(b, i / n) - Vector3.new(0, 0.6, 0)
		ghost({
			Name = "Pennant",
			ClassName = "WedgePart",
			Size = Vector3.new(0.1, 1.2, 1),
			CFrame = CFrame.lookAt(p, p + face) * CFrame.Angles(0, math.rad(90), math.rad(180)),
			Color = KITE_COLORS[((i + k) % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	-- Two kite tails streaming off the line.
	for _, u in { 1 / 3, 2 / 3 } do
		local p = a:Lerp(b, u) - Vector3.new(0, 1.4, 0)
		ghost({
			Name = "KiteTail",
			Size = Vector3.new(0.3, 2, 0.1),
			CFrame = CFrame.lookAt(p, p + face) * CFrame.Angles(0, 0, math.rad(12)),
			Color = KITE_COLORS[((k + 3) % #KITE_COLORS) + 1],
			Parent = m,
		})
	end
	return m
end

-- Layer 2's houses from the hillside kit (HillTown), when ServerStorage.HillTownKit is in the place;
-- the graybox blocks above otherwise. The kit's meshes are visual only: invisible blocks the size
-- of the layout's house (and roof wedges) are what you bump into and stand on, so the layout's
-- clearance rules (GrayboxBuilder.auditTiers) still describe what's built.
local HillTown = require(script.Parent.HillTown)
local FRONT_YAW = { N = 0, S = math.pi, E = -math.pi / 2, W = math.pi / 2 }
local FAR_CLUSTERS = { SailLoft = true, KiteField = true, PeakHamlet = true, TerraceWest = true }
local KIT_GROUNDS = { "Door", "KiteShop", "Shop", "Door", "Arcade", "Door" }
local KIT_PROPS = {
	Fountain = "Hill_Fountain_A",
	GardenPocket = "Hill_GardenPocket_A",
	Bench = "Hill_Bench_A",
	StreetLamp = "Hill_StreetLamp_A",
}
local function hasHillKit(): boolean
	return game:GetService("ServerStorage"):FindFirstChild("HillTownKit") ~= nil
end
local function streamAsOne(m: Model, lod: boolean)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if lod then
		m.LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	end
end
local function kitHouse(h, parent: Instance, k: number)
	local front = h.front or "N"
	local turned = front == "E" or front == "W"
	local cf = CFrame.new(h.x, h.bottom, h.z) * CFrame.Angles(0, math.rad(h.yaw or 0) + FRONT_YAW[front], 0)
	local m
	if h.kind == "crate" then
		m = Instance.new("Model")
		m.Name = h.name
		local c = HillTown.piece("Hill_CrateStack_4", cf * CFrame.Angles(0, math.rad(k * 17 % 20), 0), m)
		HillTown.stretch(c, c:GetPivot(), h.sx / 4, (h.top - h.bottom) / 4.5, h.sz / 4)
		HillTown.solid(
			"Body",
			Vector3.new(h.sx, h.top - h.bottom, h.sz),
			CFrame.new(h.x, (h.top + h.bottom) / 2, h.z) * CFrame.Angles(0, math.rad(k * 17 % 20), 0),
			m
		)
		m.Parent = parent
	elseif h.kind == "tower" then
		m = if h.piece == "ClockTower" then HillTown.clockTower(cf, parent) else HillTown.bellTower(cf, parent)
		m.Name = h.name
	elseif h.kind == "prop" then
		m = Instance.new("Model")
		m.Name = h.name
		HillTown.piece(KIT_PROPS[h.piece], cf, m)
		local w, d = h.sx, h.sz
		if h.piece == "StreetLamp" then
			w, d = 0.8, 0.8
		end
		HillTown.solid("Body", Vector3.new(w, h.top - h.bottom, d), CFrame.new(h.x, (h.top + h.bottom) / 2, h.z), m)
		m.Parent = parent
	else
		local wing = h.kind == "wing"
		local spec = {
			name = h.name,
			w = if turned then h.sz else h.sx,
			d = if turned then h.sx else h.sz,
			height = h.top - h.bottom,
			k = k,
			color = pick(HillTown.PLASTER_ORDER, k * 3 + 1),
			stone = k % 4 == 1,
			turret = h.turret,
		}
		if wing then
			spec.roof = if h.roof == "gable" then "Gable" else "Flat"
			spec.rise = h.ridge - h.top
			spec.exactHeight = true
			spec.ground = "Plain"
			spec.small = true
			spec.dress = 1
		else
			spec.roof = h.roof
			spec.ground = if h.cluster == "PeakHamlet" then "Door" else pick(KIT_GROUNDS, k)
			spec.small = h.cluster == "PeakHamlet"
			spec.back = not h.alley
			-- Phone budget: the cosmetic houses' window clip-ons go without outlines, and the
			-- far-off clusters (seen from the course only at a distance) without any.
			spec.plainFacade = true
			spec.noOutline = FAR_CLUSTERS[h.cluster] == true
		end
		m = HillTown.house(cf, spec, parent)
	end
	streamAsOne(m, h.kind ~= "wing")
	return m
end

-- The houses, bunting between near neighbours in each cluster (eave to eave) and across the
-- course's streets (rooftop to rooftop, well over head height, never solid), and a couple of drying
-- lines per cluster.
local function buildHouses(layout, parent: Instance)
	local f = folder("Houses", parent)
	local wings = folder("RooftopWings", f)
	local byCluster = {}
	local build = if hasHillKit() then kitHouse else house
	for k, h in layout.houses or {} do
		if h.kind == "wing" then
			build(h, wings, k)
		else
			local cf = byCluster[h.cluster] or folder(h.cluster, f)
			byCluster[h.cluster] = cf
			build(h, cf, k)
		end
	end
	local deco = folder("Bunting", f)
	local lines = folder("DryingLines", f)
	local k = 0
	for _, cl in layout.houseClusters or {} do
		local list = {}
		for _, h in layout.houses do
			if h.cluster == cl.name then
				table.insert(list, h)
			end
		end
		local dried = 0
		for i, a in list do
			local best, bestD = nil, math.huge
			for j, b in list do
				local d = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
				if j ~= i and d < bestD then
					best, bestD = b, d
				end
			end
			if best and bestD < 36 and (i % 2 == 1 or bestD < 24) then
				k += 1
				local pa = Vector3.new(a.x, a.top + 0.5, a.z)
				local pb = Vector3.new(best.x, best.top + 0.5, best.z)
				bunting(pa, pb, deco, k)
				-- A drying line in the street between them, wall to wall.
				local dir = Vector3.new(best.x - a.x, 0, best.z - a.z)
				local reachA = if math.abs(dir.X) > math.abs(dir.Z) then a.sx / 2 else a.sz / 2
				local reachB = if math.abs(dir.X) > math.abs(dir.Z) then best.sx / 2 else best.sz / 2
				local streetGap = bestD - reachA - reachB
				if dried < 2 and streetGap > 7 and streetGap < 22 then
					local u = dir.Unit
					local base = layout.tiers[a.tier]
					local la = Vector3.new(a.x, base, a.z) + u * (reachA + 2)
					local lb = Vector3.new(best.x, base, best.z) - u * (reachB + 2)
					if (lb - la).Magnitude > 4 then
						dryingLine(la, lb, lines, k)
						dried += 1
					end
				end
			end
		end
	end
	-- Across the course's streets: rooftops in neighbouring streets, joined high over the deck.
	local roofs = {}
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			if pad.bottom and not pad.beam then
				table.insert(roofs, pad)
			end
		end
	end
	local n = 0
	for i, a in roofs do
		for j = i + 2, #roofs do
			local b = roofs[j]
			if
				a.bottom == b.bottom
				and math.abs(a.x - b.x) < 6
				and math.abs(a.z - b.z) > 12
				and math.abs(a.z - b.z) < 24
			then
				n += 1
				if n % 2 == 1 then
					k += 1
					bunting(Vector3.new(a.x, a.top + 9, a.z), Vector3.new(b.x, b.top + 9, b.z), deco, k)
				end
				break
			end
		end
	end
end

-- The course's rooftops, string bridges and rest pads from the hillside kit. The graybox pads stay
-- where they are as the (now invisible) collision, so every landing is exactly where it was and the
-- course's audits are unchanged; the kit house's walkable top (an attic band, a terrace riser, or a
-- roof terrace sunk flush) is level with the pad's top. Fronts face downhill (+Z).
local function kitCourse(layout, course: Instance, parent: Instance)
	local f = folder("CourseHouses", parent)
	local bridges = folder("StringBridges", parent)
	local k = 0
	for _, zone in layout.zones do
		local zf = course:FindFirstChild(zone.name)
		for _, pad in zone.pads do
			local p = zf and zf:FindFirstChild(pad.name)
			if not (p and p:IsA("BasePart")) then
				continue
			end
			if pad.beam then
				HillTown.stringBridge(p, bridges)
				p.Transparency = 1
			elseif pad.name == "Summit_Rest" or pad.name == "Spur_Rest" then
				HillTown.restPad(p, bridges)
				p.Transparency = 1
			elseif pad.bottom then
				k += 1
				for _, c in p:GetChildren() do
					if c.Name == "Window" or c.Name == "Door" then
						c:Destroy()
					end
				end
				local m = HillTown.house(CFrame.new(pad.x, pad.bottom, pad.z) * CFrame.Angles(0, math.pi, 0), {
					name = pad.name,
					w = pad.sx,
					d = pad.sz,
					height = pad.top - pad.bottom,
					roof = "Walk",
					k = k,
					ground = pick({ "KiteShop", "Door", "Shop", "Door", "Arcade" }, k),
					color = pick(HillTown.PLASTER_ORDER, k * 2),
					stone = k % 3 == 0,
					solid = false,
					back = true,
					plainFacade = true,
				}, f)
				streamAsOne(m, false)
				p.Transparency = 1
			end
		end
	end
	return f
end

-- The course's rooftops in a few terracotta tones, with ghost windows on their walls.
local function dressRooftops(layout, layer: Instance)
	local k = 0
	for _, zone in layout.zones do
		local f = layer:FindFirstChild(zone.name)
		for _, pad in zone.pads do
			if not pad.bottom or pad.beam then
				continue
			end
			local p = f and f:FindFirstChild(pad.name)
			if p and p:IsA("BasePart") then
				k += 1
				p.Color = pick(ROOFTOP_TONES, k * 3)
				p.Material = Enum.Material.Plaster
				windows(p.CFrame, p.Size.X, p.Size.Y - 3, p.Size.Z, p, false)
			end
		end
	end
end

-- Alleys (Layouts.Layer2.alleys): cobbles in the ground, with bunting and laundry strung across
-- the lanes overhead (ghosts, well over head height) and a cloth line across each nook.
local function buildAlleys(layout, parent: Instance)
	local f = folder("Alleys", parent)
	local k = 0
	for _, a in layout.alleys or {} do
		local m = model(string.format("%s_%s", a.cluster, a.kind), f)
		-- Cobbles in the terrain itself (a paver part would have the meadow's grass poking through).
		local region = Region3.new(
			Vector3.new(a.x - a.sx / 2, a.top - 4, a.z - a.sz / 2),
			Vector3.new(a.x + a.sx / 2, a.top + 2, a.z + a.sz / 2)
		):ExpandToGrid(4)
		for _, grass in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground } do
			terrain:ReplaceMaterial(region, 4, grass, Enum.Material.Cobblestone)
		end
		local alongX = a.axis == "x"
		if a.kind == "lane" then
			local len = if alongX then a.sx else a.sz
			local width = if alongX then a.sz else a.sx
			local t = -len / 2 + 4
			while t < len / 2 - 2 do
				k += 1
				local mid = Vector3.new(a.x, a.top + 11 + (k % 2) * 1.5, a.z)
					+ (if alongX then Vector3.new(t, 0, 0) else Vector3.new(0, 0, t))
				local across = if alongX then Vector3.new(0, 0, width / 2 + 0.6) else Vector3.new(width / 2 + 0.6, 0, 0)
				if k % 2 == 0 then
					bunting(mid - across, mid + across, m, k)
				else
					clothLine(mid - across, mid + across, m, k)
				end
				t += 7
			end
		elseif a.kind == "nook" then
			local width = if alongX then a.sx else a.sz
			local mid = Vector3.new(a.x, a.top + 7.5, a.z)
			local across = if alongX then Vector3.new(width / 2 + 0.6, 0, 0) else Vector3.new(0, 0, width / 2 + 0.6)
			k += 1
			clothLine(mid - across, mid + across, m, k)
		end
	end
	return f
end

-- Kites everywhere but the hunt clusters and the course: from masts on every other cluster house,
-- more over the kite field, and big show kites high over the terraces and the peak.
local function buildSceneryKites(layout, parent: Instance)
	local f = folder("SceneryKites", parent)
	local spots = {}
	for _, list in layout.hideSpots do
		for _, s in list do
			table.insert(spots, s)
		end
	end
	local pads = { layout.landing }
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			table.insert(pads, pad)
		end
	end
	local function clear(p: Vector3, fromSpots: number, fromPads: number): boolean
		for _, s in spots do
			if (p.X - s[1]) ^ 2 + (p.Z - s[2]) ^ 2 < fromSpots * fromSpots then
				return false
			end
		end
		for _, pad in pads do
			local dx = math.max(math.abs(p.X - pad.x) - pad.sx / 2, 0)
			local dz = math.max(math.abs(p.Z - pad.z) - pad.sz / 2, 0)
			if dx * dx + dz * dz < fromPads * fromPads then
				return false
			end
		end
		return true
	end
	local count = 0
	local function fly(tether: Vector3, height: number, out: number, size: number, k: number, padClear: number?)
		local at = tether + WIND * out + Vector3.new(0, height, 0)
		if not clear(tether, 25, padClear or 20) or not clear(at, 25, padClear or 20) then
			return
		end
		count += 1
		sceneryKite(tether, height, out, size, KITE_SHAPES[(k % #KITE_SHAPES) + 1], k, f)
	end
	-- Masts on every other cluster house (not the crates or the rooftop wings beside the course).
	local k = 0
	for i, h in layout.houses or {} do
		if h.kind == "house" and i % 2 == 0 then
			k += 1
			local base = Vector3.new(h.x, h.ridge, h.z)
			column(base - Vector3.new(0, 0.5, 0), 4.5, 0.35, COLORS.timber, f, false).Name = "KiteMast"
			fly(base + Vector3.new(0, 4, 0), 18 + (k % 4) * 5, 10 + (k % 3) * 3, 2.6 + (k % 3) * 0.6, k)
		end
	end
	-- More over the kite field, higher than its own.
	local field = layout.kiteField
	for j = 1, 8 do
		local a = j * 0.79 + 0.3
		local stake =
			Vector3.new(field.x + math.cos(a) * field.r * 0.55, field.top, field.z + math.sin(a) * field.r * 0.55)
		fly(stake, 40 + (j % 4) * 8, 18, 4.5 + (j % 2) * 1.5, j + 20)
	end
	-- Show kites: big, high over the terraces and the peak, from the sail loft's lookout, the crow's
	-- nest and the clusters.
	local loft = layout.sailLoft
	local nest = layout.crowsNest
	local tethers = {
		Vector3.new(loft.x + 16, loft.top + 12.5, loft.z),
		Vector3.new(nest.x, nest.top + 26, nest.z),
	}
	for _, c in layout.houseClusters or {} do
		if c.houses > 0 then
			table.insert(tethers, Vector3.new(c.x, layout.tiers[c.tier], c.z))
		end
	end
	for j, t in tethers do
		fly(t, 70 + (j % 3) * 20, 30, 10 + (j % 3) * 1.5, j + 40, 30)
	end
	return f, count
end

-- Layer 2's sky, above layer 1's region: cleared in chunks before a rebuild.
local function clearRegion(lo: Vector3, hi: Vector3)
	local CHUNK = 256
	local x = lo.X
	while x < hi.X do
		local z = lo.Z
		local x1 = math.min(x + CHUNK, hi.X)
		while z < hi.Z do
			local z1 = math.min(z + CHUNK, hi.Z)
			terrain:FillBlock(
				CFrame.new((x + x1) / 2, (lo.Y + hi.Y) / 2, (z + z1) / 2),
				Vector3.new(x1 - x, hi.Y - lo.Y, z1 - z),
				Enum.Material.Air
			)
			z = z1
		end
		x = x1
	end
end

-- Builds (or rebuilds) layer 2's tiers in Workspace.SkyIslands.Layer2_KiteCliffs, leaving layer 1
-- alone. Needs Workspace.Graybox's layer 2 built first (for the course dressing).
-- Layer 2's autumn ground (Connor, 2026-12-15: "more orange and yellow ... sort of fall colors").
-- A terrain material's colour is global (Terrain:SetMaterialColor), and layer 1 and the hub are
-- Grass, so layer 2's meadows are repainted in materials nothing else uses: LeafyGrass (lower town
-- and terraces, warm amber-orange) and Ground (the shoulders and kite field, russet). Rock, the
-- sandstone cliffs and the cobbled alleys keep their colours.
local AUTUMN_GROUND = {
	Town = Enum.Material.LeafyGrass,
	TerraceLow = Enum.Material.LeafyGrass,
	TerraceHigh = Enum.Material.LeafyGrass,
	Shoulders = Enum.Material.Ground,
}
local AUTUMN_COLORS = {
	[Enum.Material.LeafyGrass] = Color3.fromRGB(201, 124, 52), -- amber-orange
	[Enum.Material.Ground] = Color3.fromRGB(186, 98, 50), -- russet
}
-- Leaves on layer 2's trees and bushes: burnt orange, russet, red and amber, with a little wheat.
local AUTUMN_LEAVES = {
	Color3.fromRGB(214, 116, 44),
	Color3.fromRGB(168, 72, 40),
	Color3.fromRGB(190, 58, 42),
	Color3.fromRGB(222, 150, 60),
	Color3.fromRGB(204, 96, 36),
	Color3.fromRGB(230, 196, 128),
}
local function autumnGround(placed)
	for material, color in AUTUMN_COLORS do
		terrain:SetMaterialColor(material, color)
	end
	for _, island in placed do
		local material = AUTUMN_GROUND[island.name]
		if material then
			local minX, maxX, minZ, maxZ = bounds(island)
			local region = Region3.new(
				Vector3.new(minX - 8, island.top - 16, minZ - 8),
				Vector3.new(maxX + 8, island.top + 24, maxZ + 8)
			):ExpandToGrid(4)
			terrain:ReplaceMaterial(region, 4, GRASS, material)
		end
	end
end
-- Green leaves on layer 2's trees, bushes and flowers' stems turn autumn colours (anything clearly
-- green: more green than red and blue by 20).
local function autumnLeaves(root: Instance)
	local k = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d.Color
			local r, g, b = c.R * 255, c.G * 255, c.B * 255
			if g > r + 20 and g > b + 20 then
				k += 1
				d.Color = AUTUMN_LEAVES[k % #AUTUMN_LEAVES + 1]
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
		end
	end
	return k
end

-- The Summit's rock round the peak (Layouts.Layer2.peakShelves, peakOutcrops): the spiral shelf
-- under the route, a rock box per stretch, each a step of 12 higher than the one before, solid down
-- into the shoulders and topped with a sandstone path; and broken ledges on the cliff above it.
-- Every box is in the layout so GrayboxBuilder.auditTiers can check none lets you skip pads.
-- The hidden cave (Layouts.Layer2.cave): boulders of rock terrain at the foot of the cliff hide a
-- dog-leg tunnel into a small domed cave with a russet floor, lit by a warm wall lamp, with a
-- kite-maker's bits (a kite rack, a reel, crates, a kite pinned to the wall) and a cloud puff.
local function buildCave(layout, parent: Instance)
	local cave = layout.cave
	if not cave then
		return nil
	end
	local f = folder("HiddenCave", parent)
	local base = cave.entrance
	local look = CFrame.lookAt(base, base + cave.forward)
	local function at(fwd: number, right: number, y: number): CFrame
		local p = base + cave.forward * fwd + cave.right * right + Vector3.new(0, y, 0)
		return CFrame.lookAt(p, p + cave.forward)
	end
	-- The cave: a dome carved out, the floor filled back flat at the town's level.
	local floorY = base.Y
	local c = cave.centre
	terrain:FillBall(Vector3.new(c.X, floorY + 2, c.Z), cave.radius, Enum.Material.Air)
	terrain:FillBall(Vector3.new(c.X, floorY + 4, c.Z), cave.radius - 2, Enum.Material.Air)
	terrain:FillBlock(
		CFrame.new(c.X, floorY - 3.5, c.Z) * look.Rotation,
		Vector3.new(cave.radius * 2 + 6, 6, cave.radius * 2 + 6),
		Enum.Material.Ground
	)
	-- The boulders outside.
	for _, b in cave.boulders do
		local p = (at(b.at[1], b.at[2], b.y)).Position
		terrain:FillBall(p, b.r, Enum.Material.Rock)
	end
	-- The way in, bored after the boulders so it cuts the slot between them: balls every 1.5
	-- along the path, then the floor filled back flat.
	for i = 1, #cave.path - 1 do
		local a, b = cave.path[i], cave.path[i + 1]
		local pa, pb = at(a[1], a[2], 0).Position, at(b[1], b[2], 0).Position
		local n = math.max(1, math.ceil((pb - pa).Magnitude / 1.5))
		for k = 0, n do
			local q = pa:Lerp(pb, k / n)
			terrain:FillBall(q + Vector3.new(0, cave.bore, 0), cave.bore, Enum.Material.Air)
			terrain:FillBall(q + Vector3.new(0, cave.bore + 3, 0), cave.bore - 0.5, Enum.Material.Air)
		end
		local mid = (pa + pb) / 2
		local cf = CFrame.lookAt(mid, pb + Vector3.new(0, 0, 0.001))
		terrain:FillBlock(
			cf * CFrame.new(0, -3.5, 0),
			Vector3.new(cave.bore * 2 + 2, 6, (pb - pa).Magnitude + 4),
			Enum.Material.Ground
		)
	end
	-- Inside: dressing on the floor round the walls (kit pieces, visual only).
	local inside = Instance.new("Model")
	inside.Name = "Hideaway"
	inside.Parent = f
	local mid = CFrame.lookAt(Vector3.new(c.X, floorY, c.Z), Vector3.new(c.X, floorY, c.Z) - cave.forward)
	local function put(name: string, cf: CFrame)
		local ok, m = pcall(HillTown.piece, name, cf, inside)
		return ok and m or nil
	end
	-- Back wall (deeper in): the kite rack and the reel; a crate stack to one side.
	put("Hill_KiteRack_A", mid * CFrame.new(-3, 0, 9.5))
	put("Hill_KiteReel_A", mid * CFrame.new(4, 0, 8.5) * CFrame.Angles(0, math.rad(20), 0))
	put("Hill_CrateStack_4", mid * CFrame.new(-8.5, 0, 5) * CFrame.Angles(0, math.rad(12), 0))
	put("Hill_FlyingKite_Single", mid * CFrame.new(1, 6, 10.5))
	put("Hill_SmokePuff_A", mid * CFrame.new(7.5, 0.2, -3))
	put("Hill_Bench_A", mid * CFrame.new(-7, 0, -4) * CFrame.Angles(0, math.rad(70), 0))
	-- The lamp: a warm glow from a lantern on a post by the rack.
	local lamp = put("Hill_StreetLamp_A", mid * CFrame.new(-1, 0, 6.5))
	local glow = Instance.new("Part")
	glow.Name = "LampGlow"
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.Transparency = 1
	glow.Size = Vector3.new(1, 1, 1)
	glow.CFrame = mid * CFrame.new(-1, 7.5, 6.5)
	glow.Parent = inside
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 120)
	light.Range = 22
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = glow
	-- A dimmer glow at the tunnel's bend, so the way in isn't pitch black.
	local bend = glow:Clone()
	bend.Name = "BendGlow"
	bend.CFrame = at(13.5, 5, 6)
	bend.PointLight.Range = 12
	bend.PointLight.Brightness = 1
	bend.Parent = inside
	inside.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	f:SetAttribute("Built", lamp ~= nil)
	return f
end

local function buildPeakRock(layout)
	local function box(rock, material)
		local height = rock.top - rock.bottom
		terrain:FillBlock(
			CFrame.new(rock.x, rock.bottom + height / 2, rock.z) * CFrame.Angles(0, rock.yaw, 0),
			Vector3.new(rock.length, height, rock.width),
			material
		)
	end
	-- The skirt, then the shelves low to high, so each higher one's cliff stands on the one below.
	for _, rock in layout.peakSkirt or {} do
		box(rock, SPIRE)
	end
	local shelves = table.clone(layout.peakShelves or {})
	table.sort(shelves, function(a, b)
		return a.top < b.top
	end)
	for _, shelf in shelves do
		box(shelf, SPIRE)
		box({
			x = shelf.x,
			z = shelf.z,
			yaw = shelf.yaw,
			length = shelf.length,
			width = shelf.width,
			top = shelf.top,
			bottom = shelf.top - 4,
		}, CLIFF)
	end
	for _, rock in layout.peakOutcrops or {} do
		box(rock, SPIRE)
	end
end

-- Puffs along the outer edges of the catch clouds' floor, so from above it ends in cloud and not in
-- a straight line. The Sky Spring's flight column (the gap in the south) stays clear.
function IslandBuilder.buildLayer2CloudEdge(parent: Instance?)
	local layout = Layouts.Layer2
	local layer = parent or Workspace.SkyIslands[layout.folder]
	local old = layer:FindFirstChild("CloudEdge")
	if old then
		old:Destroy()
	end
	local edge = folder("CloudEdge", layer)
	local edgeRng = Random.new(20261222)
	local y = layout.returnCloudTop
	local function line(x0: number, z0: number, x1: number, z1: number)
		local count = math.max(1, math.floor(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 40))
		for i = 0, count do
			local t = i / count
			local d = edgeRng:NextNumber(60, 100)
			ball(
				Vector3.new(
					x0 + (x1 - x0) * t + edgeRng:NextNumber(-12, 12),
					y - d * 0.36,
					z0 + (z1 - z0) * t + edgeRng:NextNumber(-12, 12)
				),
				d,
				if i % 3 == 0 then COLORS.cloudShade else COLORS.cloud,
				edge
			).CastShadow =
				false
		end
	end
	local north, south, southWest = layout.catchClouds[1], layout.catchClouds[2], layout.catchClouds[3]
	local minX, maxX, minZ, maxZ = north.min.X, north.max.X, north.min.Z, south.max.Z
	line(minX, minZ, maxX, minZ)
	line(minX, minZ, minX, maxZ)
	line(maxX, minZ, maxX, maxZ)
	line(minX, maxZ, southWest.max.X - 50, maxZ)
	line(south.min.X + 50, maxZ, maxX, maxZ)
	return edge
end

function IslandBuilder.buildLayer2()
	rng = Random.new(20261215)
	local layout = Layouts.Layer2
	local root = Workspace:FindFirstChild("SkyIslands")
	if not root then
		root = Instance.new("Folder")
		root.Name = "SkyIslands"
		root.Parent = Workspace
	end
	local old = root:FindFirstChild(layout.folder)
	if old then
		old:Destroy()
	end
	local layer = folder(layout.folder, root)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local placed = {}
	for _, name in Islands.Order.Layer2 do
		local island = Islands.placed("Layer2", name)
		table.insert(placed, island)
		local a, b, c, d = bounds(island)
		minX, maxX, minZ, maxZ = math.min(minX, a), math.max(maxX, b), math.min(minZ, c), math.max(maxZ, d)
	end
	local town = placed[1]
	clearRegion(
		Vector3.new(minX - 16, town.top - town.depth - 24, minZ - 16),
		Vector3.new(maxX + 16, placed[#placed].top + 16, maxZ + 16)
	)
	for _, island in placed do
		buildIsland(island.name, layer, "Layer2")
	end
	buildPeakRock(layout)
	autumnGround(placed)
	local recoloured = 0
	for _, island in placed do
		local root = layer:FindFirstChild(island.name)
		if root then
			recoloured += autumnLeaves(root)
		end
	end
	layer:SetAttribute("AutumnLeaves", recoloured)
	buildCave(layout, layer)
	local props = folder("Props", layer)
	local posts = folder("KitePosts", props)
	local k = 0
	for _, island in placed do
		for _, spot in island.hideSpots or {} do
			if spot.plain then
				continue
			end
			k += 1
			local a = k * 2.4
			kitePost(Vector3.new(spot[1] + math.cos(a) * 6, island.top, spot[2] + math.sin(a) * 6), posts, k)
		end
	end
	if town.dryingLines then
		local lines = folder("DryingLines", props)
		for i, spot in town.hideSpots or {} do
			if spot.plain then
				continue
			end
			local a = i * 1.3
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local c = Vector3.new(spot[1], town.top, spot[2]) + side * 12
			dryingLine(c - dir * 7, c + dir * 7, lines, i)
		end
	end
	crowsNest(layout.crowsNest, props)
	sailLoft(layout.sailLoft, props)
	kiteField(layout.kiteField, props)
	dressLayer2(layout, layer)
	buildHouses(layout, layer)
	buildAlleys(layout, layer)
	local _, kites = buildSceneryKites(layout, layer)
	layer:SetAttribute("SceneryKites", kites)
	local graybox = Workspace:FindFirstChild("Graybox")
	local course = graybox and graybox:FindFirstChild(layout.folder)
	if course then
		if hasHillKit() then
			kitCourse(layout, course, layer)
		else
			dressRooftops(layout, course)
		end
	end
	IslandBuilder.buildLayer2CloudEdge(layer)
	MapTidy.run(layer)
	return layer
end

-- The pieces RafterBuilder (layer 3) builds with too.
IslandBuilder.kit = {
	part = part,
	ghost = ghost,
	folder = folder,
	model = model,
	ball = ball,
	column = column,
	rope = rope,
	bounds = bounds,
	insideLobes = insideLobes,
	buildTerrain = buildTerrain,
	flattenTop = flattenTop,
	cloudBanks = cloudBanks,
	clearRegion = clearRegion,
	materials = { grass = GRASS, cliff = CLIFF, spire = SPIRE },
	-- Restarts the random numbers, so a rebuild comes out the same.
	seed = function(n: number)
		rng = Random.new(n)
	end,
}

-- Every layer: the course and gameplay pieces (GrayboxBuilder), then the islands.
function IslandBuilder.buildAll()
	local GrayboxBuilder = require(script.Parent.GrayboxBuilder)
	GrayboxBuilder.build()
	local root = IslandBuilder.build()
	IslandBuilder.buildLayer2()
	require(script.Parent.RafterBuilder).build()
	require(script.Parent.ThunderBuilder).build()
	return root
end

-- Layer 2 only: its graybox folder and its tiers. Layer 1 and the hub are left as they are.
function IslandBuilder.buildLayer2All()
	local GrayboxBuilder = require(script.Parent.GrayboxBuilder)
	GrayboxBuilder.buildLayer(2)
	return IslandBuilder.buildLayer2()
end

return IslandBuilder
