--[[
	MapTidy: settles a built floor onto the terrain it really got (docs/floors-1-2-polish.md).

	IslandBuilder works out heights from the island data, but smoothed terrain comes out up to a few
	studs different, and an island's props don't know about the next plateau's rock. This measures the
	terrain instead and fixes what doesn't fit:
	  - paths, joints and steps come up out of the ground, over the crop soil, and wheat rows are cut
	    where a path runs through them
	  - the grass under paving is repainted, so no blades grow through it
	  - trees, rocks and flowers sit on the ground; anything sealed in rock, over water or hanging over
	    an edge goes
	  - street lamps, planters and bike racks stand on the paving
	  - doubled path joints and empty folders go

	It uses no random numbers and changes nothing on a second run, so it works on the saved map in
	place as well as at the end of a build:
		require(game.ServerScriptService.Server.Dev.MapTidy).run(workspace.SkyIslands.Layer1_MeadowHills)
	Studio-only developer tool (Edit mode).
]]

local Workspace = game:GetService("Workspace")

local MapTidy = {}

local terrain = Workspace.Terrain

local VOXEL = 4
-- Terrain under paving: a material no floor uses otherwise (a terrain material's colour is global).
local VERGE = Enum.Material.Pavement
local VERGE_COLOR = Color3.fromRGB(204, 190, 158)

-- How far each kind's top stands over the highest ground under it, and how thick it is.
local PAVING = {
	Paver = { clear = 0.35, thick = 1.4 },
	Joint = { clear = 0.38, thick = 1.4 }, -- a hair over the pavers it overlaps
	Step = { clear = 0.25, thick = 2 },
}
local OVER_SOIL = 0.08
local STREET = { Ams_StreetLamp_Std = true, Ams_Planter_Std = true, Ams_BikeRack_Std = true }
-- Containers whose children are props of their own.
local GROUPS = { Daisies = true, Rocks = true }

local function rayParams(include: { Instance }, ignoreWater: boolean): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	params.IgnoreWater = ignoreWater
	return params
end

-- Whether the voxel at `point` is rock or soil.
local function solidAt(point: Vector3): boolean
	local corner = Vector3.new(
		math.floor(point.X / VOXEL) * VOXEL,
		math.floor(point.Y / VOXEL) * VOXEL,
		math.floor(point.Z / VOXEL) * VOXEL
	)
	local materials, occupancy = terrain:ReadVoxels(Region3.new(corner, corner + Vector3.one * VOXEL), VOXEL)
	local material = materials[1][1][1]
	return material ~= Enum.Material.Air and material ~= Enum.Material.Water and occupancy[1][1][1] >= 0.5
end

-- Ground height under `point`, looking down from `above` it. nil if there's none within `reach` below
-- the point, or `above` is itself inside the ground.
local function groundUnder(point: Vector3, above: number, reach: number, params: RaycastParams): (number?, boolean)
	local from = point + Vector3.new(0, above, 0)
	if solidAt(from) then
		return nil, false
	end
	local hit = Workspace:Raycast(from, Vector3.new(0, -(above + reach), 0), params)
	if not hit then
		return nil, false
	end
	return hit.Position.Y, hit.Material == Enum.Material.Water
end

local function boxOf(thing: Instance): (CFrame, Vector3)
	if thing:IsA("Model") then
		return thing:GetBoundingBox()
	end
	local p = thing :: BasePart
	return p.CFrame, p.Size
end

local function isKitPiece(thing: Instance): boolean
	local first = thing:FindFirstChildWhichIsA("BasePart", true)
	return thing:IsA("Model") and first ~= nil and first:GetAttribute("Part") ~= nil
end

-- Paving ---------------------------------------------------------------------------------------------

-- A paving part's flat axes: its top's centre, up, and half sizes across and along.
local function slab(p: BasePart)
	if p.Name == "Joint" then
		-- An upright cylinder: its X axis is up.
		local r = p.Size.Y / 2
		return p.CFrame.RightVector, p.Size.X, p.CFrame.UpVector * r, p.CFrame.LookVector * r
	end
	return p.CFrame.UpVector, p.Size.Y, p.CFrame.RightVector * p.Size.X / 2, p.CFrame.LookVector * p.Size.Z / 2
end

local function settlePaving(p: BasePart, ground: RaycastParams, soil: RaycastParams): boolean
	local rule = PAVING[p.Name]
	local up, thick, across, along = slab(p)
	if up.Y < 0 then
		up = -up
	end
	local top = p.Position + up * thick / 2
	local lift = 0
	for _, a in { -0.95, 0, 0.95 } do
		for _, b in { -0.95, -0.5, 0, 0.5, 0.95 } do
			if p.Name == "Joint" and a * a + b * b > 1 then
				continue
			end
			local at = top + across * a + along * b
			local from = at + Vector3.new(0, 10, 0)
			local reach = Vector3.new(0, -14, 0)
			local hit = Workspace:Raycast(from, reach, ground)
			if hit then
				lift = math.max(lift, hit.Position.Y + rule.clear - at.Y)
			end
			local field = Workspace:Raycast(from, reach, soil)
			if field then
				lift = math.max(lift, field.Position.Y + OVER_SOIL - at.Y)
			end
		end
	end
	local moved = lift > 0.01
	if moved or math.abs(thick - rule.thick) > 0.01 then
		if p.Name == "Joint" then
			p.Size = Vector3.new(rule.thick, p.Size.Y, p.Size.Z)
		else
			p.Size = Vector3.new(p.Size.X, rule.thick, p.Size.Z)
		end
		local newTop = if moved then top + Vector3.new(0, lift, 0) else top
		p.CFrame = p.CFrame.Rotation + (newTop - up * rule.thick / 2)
	end
	return moved
end

-- Repaints the grass voxels under a flat part (its footprint and a stud round it).
local function paintUnder(p: BasePart, done: { [Vector3]: boolean })
	local _, _, across, along = slab(p)
	local centre = p.Position
	local acrossUnit, alongUnit = across.Unit, along.Unit
	local halfA, halfB = across.Magnitude + 1, along.Magnitude + 1
	local reach = halfA + halfB
	local x0, x1 = math.floor((centre.X - reach) / VOXEL), math.floor((centre.X + reach) / VOXEL)
	local z0, z1 = math.floor((centre.Z - reach) / VOXEL), math.floor((centre.Z + reach) / VOXEL)
	local level = math.floor(centre.Y / VOXEL)
	local slack = math.ceil((math.abs(along.Y) + math.abs(across.Y)) / VOXEL)
	for x = x0, x1 do
		for z = z0, z1 do
			local offset = Vector3.new((x + 0.5) * VOXEL - centre.X, 0, (z + 0.5) * VOXEL - centre.Z)
			if math.abs(offset:Dot(acrossUnit)) > halfA or math.abs(offset:Dot(alongUnit)) > halfB then
				continue
			end
			local key = Vector3.new(x, level, z)
			if done[key] then
				continue
			end
			done[key] = true
			local low = Vector3.new(x * VOXEL, (level - 2 - slack) * VOXEL, z * VOXEL)
			local high = Vector3.new((x + 1) * VOXEL, (level + 2 + slack) * VOXEL, (z + 1) * VOXEL)
			terrain:ReplaceMaterial(Region3.new(low, high), VOXEL, Enum.Material.Grass, VERGE)
		end
	end
end

-- Cuts a crop row where paving crosses it.
local function cutRow(row: BasePart, paving: { BasePart }): boolean
	local half = row.Size.X / 2
	local close = {}
	for _, p in paving do
		local _, _, across, along = slab(p)
		if (p.Position - row.Position).Magnitude < half + across.Magnitude + along.Magnitude + 2 then
			table.insert(close, { at = p.Position, across = across, along = along, round = p.Name == "Joint" })
		end
	end
	local function blocked(t: number): boolean
		local at = row.CFrame:PointToWorldSpace(Vector3.new(t, 0, 0))
		for _, c in close do
			local offset = (at - c.at) * Vector3.new(1, 0, 1)
			if c.round then
				if offset.Magnitude < c.along.Magnitude + 1 then
					return true
				end
			elseif
				math.abs(offset:Dot(c.across.Unit)) < c.across.Magnitude + 1
				and math.abs(offset:Dot(c.along.Unit)) < c.along.Magnitude + 1
			then
				return true
			end
		end
		return false
	end
	local pieces, start, cut = {}, nil, false
	local count = math.floor(row.Size.X * 2)
	for i = 0, count do
		local t = -half + i / count * row.Size.X
		if blocked(t) then
			cut = true
			if start then
				table.insert(pieces, { start, t })
			end
			start = nil
		elseif not start then
			start = t
		end
	end
	if not cut then
		return false
	end
	if start then
		table.insert(pieces, { start, half })
	end
	for _, piece in pieces do
		local length = piece[2] - piece[1]
		if length > 1.5 then
			local part = row:Clone()
			part.Size = Vector3.new(length, row.Size.Y, row.Size.Z)
			part.CFrame = row.CFrame * CFrame.new((piece[1] + piece[2]) / 2, 0, 0)
			part.Parent = row.Parent
		end
	end
	row:Destroy()
	return true
end

-- Props ----------------------------------------------------------------------------------------------

-- Whether the terrain hides a thing completely: its top and all four sides are inside.
local function sealed(cf: CFrame, size: Vector3): boolean
	if not solidAt(cf.Position + Vector3.new(0, size.Y * 0.48, 0)) then
		return false
	end
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if not solidAt(cf.Position + side * math.max(size.X, size.Z) * 0.45) then
			return false
		end
	end
	return true
end

-- How many of a rock's five footprint points have ground close under them.
local function supported(cf: CFrame, size: Vector3, params: RaycastParams): number
	local count = 0
	for _, offset in { { 0, 0 }, { 0.35, 0 }, { -0.35, 0 }, { 0, 0.35 }, { 0, -0.35 } } do
		local at = cf.Position + Vector3.new(offset[1] * size.X, 0, offset[2] * size.Z)
		if Workspace:Raycast(at + Vector3.new(0, size.Y, 0), Vector3.new(0, -(size.Y * 1.5 + 3), 0), params) then
			count += 1
		end
	end
	return count
end

local function settleProp(thing: Instance, params: RaycastParams, report)
	local cf, size = boxOf(thing)
	if sealed(cf, size) then
		thing:Destroy()
		report.sealed += 1
		return
	end
	if not isKitPiece(thing) then
		return
	end
	local name = thing.Name
	if name:find("Lily") or name:find("Reeds") or name:find("Cloud") and name ~= "CloudShrub" then
		return
	end
	local m = thing :: Model
	local pivot = m:GetPivot()
	local y, water = groundUnder(pivot.Position, 6, 14, params)
	local isRock = name:find("Rock") or name:find("Boulder") or name:find("Pebbles")
	if (not y and not solidAt(pivot.Position + Vector3.new(0, 6, 0))) or water then
		thing:Destroy()
		report.adrift += 1
		return
	end
	-- (Ground more than 6 over the pivot but not over the whole piece: a tree half in a cliff. Left.)
	if y and math.abs(y - pivot.Position.Y) > 0.5 then
		m:PivotTo(pivot + Vector3.new(0, y - pivot.Position.Y, 0))
		report.settled += 1
	end
	if isRock then
		local box, extent = m:GetBoundingBox()
		if supported(box, extent, params) < 4 then
			thing:Destroy()
			report.adrift += 1
		end
	end
end

local function eachProp(container: Instance, visit: (Instance) -> ())
	for _, child in container:GetChildren() do
		if child:IsA("Folder") or GROUPS[child.Name] or child.Name:find("^SubIsland") then
			eachProp(child, visit)
		elseif child:IsA("Model") or child:IsA("BasePart") then
			visit(child)
		end
	end
end

-- Everything -----------------------------------------------------------------------------------------

-- Tidies one floor's folder in Workspace.SkyIslands. Returns how much of each it did.
function MapTidy.run(layer: Instance): { [string]: number }
	local report = {
		paving = 0,
		joints = 0,
		rows = 0,
		painted = 0,
		sealed = 0,
		adrift = 0,
		settled = 0,
		street = 0,
		empty = 0,
		tallestRiser = 0,
	}
	terrain:SetMaterialColor(VERGE, VERGE_COLOR)
	local onGround = rayParams({ terrain }, true)
	local onSurface = rayParams({ terrain }, false)

	for _, island in layer:GetChildren() do
		local paths = island:FindFirstChild("Paths")
		local paving: { BasePart } = {}
		local soils: { Instance } = {}
		local rows: { BasePart } = {}
		for _, d in island:GetDescendants() do
			if d:IsA("BasePart") and d.Parent and d.Parent.Name == "Field" then
				table.insert(if d.Name == "Soil" then soils else rows, d)
			end
		end
		local onSoil = rayParams(soils, true)
		local joints: { Vector3 } = {}
		for _, p in if paths then paths:GetChildren() else {} do
			if not p:IsA("BasePart") or not PAVING[p.Name] then
				continue
			end
			if p.Name == "Joint" then
				local double = false
				for _, other in joints do
					double = double or ((other - p.Position) * Vector3.new(1, 0, 1)).Magnitude < 0.1
				end
				if double then
					p:Destroy()
					report.joints += 1
					continue
				end
				table.insert(joints, p.Position)
			end
			table.insert(paving, p)
		end

		local painted = {}
		local lastStep: BasePart? = nil
		for _, p in paving do
			if settlePaving(p, onGround, onSoil) then
				report.paving += 1
			end
			paintUnder(p, painted)
			if p.Name == "Step" then
				local previous = lastStep
				if previous and ((previous.Position - p.Position) * Vector3.new(1, 0, 1)).Magnitude < 4 then
					report.tallestRiser = math.max(report.tallestRiser, math.abs(p.Position.Y - previous.Position.Y))
				end
				lastStep = p
			end
		end
		for _, row in rows do
			if cutRow(row, paving) then
				report.rows += 1
			end
		end

		local village = island:FindFirstChild("CanalVillage")
		if village then
			local square = village:FindFirstChild("Square")
			if square then
				paintUnder(square :: BasePart, painted)
			end
			local stands: { Instance } = { terrain }
			for _, d in village:GetChildren() do
				if d.Name == "Square" or d.Name == "Quay" then
					table.insert(stands, d)
				end
			end
			if paths then
				table.insert(stands, paths)
			end
			local onStands = rayParams(stands, false)
			local street = village:FindFirstChild("Street")
			for _, prop in if street then street:GetChildren() else {} do
				if not STREET[prop.Name] or not prop:IsA("Model") then
					continue
				end
				local box, size = prop:GetBoundingBox()
				local bottom = box.Position - Vector3.new(0, size.Y / 2, 0)
				local y = groundUnder(bottom, 2, 6, onStands)
				if y and math.abs(y - bottom.Y) > 0.1 then
					prop:PivotTo(prop:GetPivot() + Vector3.new(0, y - bottom.Y, 0))
					report.street += 1
				end
			end
		end
		for _ in painted do
			report.painted += 1
		end

		for _, name in { "Trees", "Nature", "Flowers", "Boulders", "CloudShrubs", "CloudBanks", "SubIslands" } do
			local container = island:FindFirstChild(name)
			if container then
				eachProp(container, function(thing)
					settleProp(thing, onSurface, report)
				end)
			end
		end
	end

	-- Innermost first, so a folder of empty folders goes too.
	local all = layer:GetDescendants()
	for i = #all, 1, -1 do
		local d = all[i]
		if (d:IsA("Folder") or d.ClassName == "Model") and #d:GetChildren() == 0 then
			d:Destroy()
			report.empty += 1
		end
	end
	return report
end

return MapTidy
