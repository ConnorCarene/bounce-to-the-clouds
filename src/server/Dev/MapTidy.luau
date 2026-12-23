--[[
	MapTidy: settles a built floor onto the terrain it really got (docs/floors-1-2-polish.md).

	IslandBuilder works out heights from the island data, but smoothed terrain comes out up to a few
	studs different, and an island's props don't know about the next plateau's rock. This measures the
	terrain instead and fixes what doesn't fit:
	  - paths, joints and steps come up out of the ground, over the crop soil; paths tilt with it, steep
	    flights of steps are evened out, slabs meet end to end, and a path corner out past the island's edge is made solid
	  - wheat rows are cut where a path runs through them
	  - the grass under paving is repainted, so no blades grow through it
	  - rocks that hang out past an island's edge are drawn back in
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
local MAX_THICK = 5
local WADE = 1 -- a slab standing this far over the ground somewhere is made solid
local MAX_RISER = 1.8 -- a character walks up this without jumping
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

-- A slab's outline seen from above: which way it runs, and its half width and length. Tilting it with
-- `lay` keeps this the same, so a second run measures the same ground.
local function outline(p: BasePart): (Vector3, Vector3, number, number)
	local _, _, across, along = slab(p)
	local heading = (along * Vector3.new(1, 0, 1)).Unit
	local side = heading:Cross(Vector3.yAxis)
	if p.Name == "Joint" then
		return heading, side, p.Size.Y / 2, p.Size.Y / 2
	end
	return heading, side, math.abs(across:Dot(side)), along:Dot(heading)
end

-- Where a paver or joint should lie: its top is a plane, `top` high at its middle.
type Bed = {
	part: BasePart,
	heading: Vector3,
	side: Vector3,
	halfWidth: number,
	halfLength: number,
	top: number,
	slopeSide: number,
	slopeAlong: number,
	spots: { { number } }, -- { across, along, ground height }
}

-- The plane along the slope of the ground under a paver or joint (a level one would hang in the air on
-- the low side of a hill), or nil where there's no plain ground to lie on.
local function bedFor(p: BasePart, onGround: RaycastParams, onSoil: RaycastParams): Bed?
	local rule = PAVING[p.Name]
	local heading, side, halfWidth, halfLength = outline(p)
	local centre = p.Position
	local spots = {}
	local mean, slopeSide, slopeAlong, sideSum, alongSum = 0, 0, 0, 0, 0
	for _, a in { -0.95, 0, 0.95 } do
		for _, b in { -0.95, -0.5, 0, 0.5, 0.95 } do
			if p.Name == "Joint" and a * a + b * b > 1 then
				continue
			end
			local x, z = a * halfWidth, b * halfLength
			local from = centre + side * x + heading * z + Vector3.new(0, 10, 0)
			local hit = Workspace:Raycast(from, Vector3.new(0, -20, 0), onGround)
			if not hit then
				return nil
			end
			local y = hit.Position.Y
			local field = Workspace:Raycast(from, Vector3.new(0, -20, 0), onSoil)
			if field then
				y = math.max(y, field.Position.Y + OVER_SOIL - rule.clear)
			end
			table.insert(spots, { x, z, y })
			-- The spots are even about the centre, so each slope of the best plane is a plain ratio.
			mean += y
			slopeSide += x * y
			slopeAlong += z * y
			sideSum += x * x
			alongSum += z * z
		end
	end
	mean /= #spots
	slopeSide /= sideSum
	slopeAlong /= alongSum
	if math.max(math.abs(slopeSide), math.abs(slopeAlong)) > 1.2 then
		return nil
	end
	local above = 0
	for _, spot in spots do
		above = math.max(above, spot[3] - (mean + slopeSide * spot[1] + slopeAlong * spot[2]))
	end
	return {
		part = p,
		heading = heading,
		side = side,
		halfWidth = halfWidth,
		halfLength = halfLength,
		top = mean + above + rule.clear,
		slopeSide = slopeSide,
		slopeAlong = slopeAlong,
		spots = spots,
	}
end

-- Neighbouring slabs each follow their own ground, so on a bend or the foot of a hill their ends would
-- stand at different heights. Brings the ends that meet up to the highest of them.
local function joinBeds(beds: { Bed })
	local ends = {}
	for _, bed in beds do
		if bed.part.Name == "Paver" then
			for _, way in { -1, 1 } do
				local at = bed.part.Position + bed.heading * way * bed.halfLength
				local y = bed.top + bed.slopeAlong * way * bed.halfLength
				table.insert(ends, { bed = bed, way = way, x = at.X, z = at.Z, y = y })
			end
		end
	end
	local function highest(x: number, z: number, y: number, reach: number): number
		local best = y
		for _, other in ends do
			if math.abs(other.x - x) < reach and math.abs(other.z - z) < reach and math.abs(other.y - y) < 5 then
				best = math.max(best, other.y)
			end
		end
		return best
	end
	-- (All worked out before any is moved: raising one never pulls the next one up after it.)
	local raised: { [Bed]: { [number]: number } } = {}
	for _, e in ends do
		raised[e.bed] = raised[e.bed] or {}
		raised[e.bed][e.way] = highest(e.x, e.z, e.y, 1.5)
	end
	for _, bed in beds do
		local to = raised[bed]
		if to then
			local slope = (to[1] - to[-1]) / (2 * bed.halfLength)
			if math.abs(slope) <= 1.2 then
				bed.top, bed.slopeAlong = (to[1] + to[-1]) / 2, slope
			end
		else
			local at = bed.part.Position
			local over = PAVING.Joint.clear - PAVING.Paver.clear
			bed.top = math.max(bed.top, highest(at.X, at.Z, bed.top, 1.5) + over)
		end
	end
end

-- Puts a paver or joint on its bed. Returns whether it moved.
local function lay(bed: Bed): boolean
	local p, heading, side = bed.part, bed.heading, bed.side
	local halfWidth, halfLength = bed.halfWidth, bed.halfLength
	local slopeSide, slopeAlong = bed.slopeSide, bed.slopeAlong
	local centre = p.Position
	local up = (Vector3.yAxis - side * slopeSide - heading * slopeAlong).Unit
	local look = (heading + Vector3.new(0, slopeAlong, 0)).Unit
	local right = look:Cross(up)
	-- Thick enough to reach the ground everywhere under it: no gap to see through on the low side.
	local tall = 0
	for _, spot in bed.spots do
		tall = math.max(tall, bed.top + slopeSide * spot[1] + slopeAlong * spot[2] - spot[3])
	end
	local deep = math.clamp((tall + 0.4) * up.Y, PAVING[p.Name].thick, MAX_THICK)
	-- Paths aren't solid (you walk on the ground just under them), but here you'd wade in the stone.
	if tall > WADE then
		p.CanCollide = true
	end
	local at = Vector3.new(centre.X, bed.top - deep / 2 / up.Y, centre.Z)
	local size, cf
	if p.Name == "Joint" then
		size = Vector3.new(deep, p.Size.Y, p.Size.Z)
		cf = CFrame.fromMatrix(at, up, -right, -look)
	else
		size = Vector3.new(2 * halfWidth / math.abs(right:Dot(side)), deep, 2 * halfLength / look:Dot(heading))
		cf = CFrame.fromMatrix(at, right, up, -look)
	end
	local _, thick = slab(p)
	local moved = (at - centre).Magnitude > 0.02
		or (cf.LookVector - p.CFrame.LookVector).Magnitude > 0.005
		or (cf.RightVector - p.CFrame.RightVector).Magnitude > 0.005
	if moved or math.abs(thick - deep) > 0.01 then
		p.Size, p.CFrame = size, cf
	end
	return moved
end

-- Steps, and paving with no plain ground to lie on: only comes up out of what's over it.
local function settlePaving(p: BasePart, ground: RaycastParams, soil: RaycastParams): boolean
	if p.Name ~= "Step" then
		-- A path corner out past the island's edge: paths aren't solid, so you'd fall through it.
		if not Workspace:Raycast(p.Position + Vector3.new(0, 10, 0), Vector3.new(0, -30, 0), ground) then
			p.CanCollide = true
		end
	end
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

-- How far a step is below the next one up: the nearest higher step (a saved map lists them in any order).
local function riserOver(p: BasePart, steps: { BasePart }): number
	local nearest, rise = 4, 0
	for _, other in steps do
		local offset = other.Position - p.Position
		local distance = (offset * Vector3.new(1, 0, 1)).Magnitude
		if offset.Y > 0.05 and distance < nearest then
			nearest, rise = distance, offset.Y
		end
	end
	return rise
end

-- Evens out a flight on steep ground, from the top down: steps too far below the next come up.
-- Returns how many moved and the tallest riser left.
local function evenSteps(steps: { BasePart }): (number, number)
	table.sort(steps, function(a, b)
		return a.Position.Y > b.Position.Y
	end)
	local moved, tallest = 0, 0
	for _, p in steps do
		local rise = riserOver(p, steps)
		if rise > MAX_RISER + 0.01 then
			p.CFrame += Vector3.new(0, rise - MAX_RISER, 0)
			moved += 1
			rise = MAX_RISER
		end
		tallest = math.max(tallest, rise)
	end
	return moved, tallest
end

-- Repaints the grass voxels under a flat part (its footprint and a stud round it).
local function paintUnder(p: BasePart, done: { [Vector3]: boolean })
	local _, _, across, along = slab(p)
	local centre = p.Position
	local alongUnit, acrossUnit, halfWidth, halfLength = outline(p)
	local halfA, halfB = halfWidth + 1, halfLength + 1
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
	local pieces, start, last, cut = {}, nil, 0, false
	local count = math.floor(row.Size.X * 2)
	for i = 0, count do
		local t = -half + i / count * row.Size.X
		if blocked(t) then
			cut = true
			if start then
				table.insert(pieces, { start, last }) -- ends on a clear point, or the next run cuts it again
			end
			start = nil
		else
			start = start or t
			last = t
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

-- Which way a rock's footprint sticks out past the edge of the ground; zero when none of it does.
local function overhang(m: Model, params: RaycastParams): Vector3
	local cf, size = m:GetBoundingBox()
	local out = Vector3.zero
	for k = 0, 7 do
		local a = k * math.pi / 4
		local offset = cf:VectorToWorldSpace(Vector3.new(math.cos(a) * 0.45 * size.X, 0, math.sin(a) * 0.45 * size.Z))
		if
			not Workspace:Raycast(
				cf.Position + offset + Vector3.new(0, size.Y, 0),
				Vector3.new(0, -(size.Y * 1.5 + 3), 0),
				params
			)
		then
			out += offset.Unit
		end
	end
	return out
end

-- Draws a rock that hangs out over an edge back in, half a stud at a time and never more than 6 studs.
local function drawIn(m: Model, params: RaycastParams): boolean
	local home = m:GetPivot()
	for _ = 1, 12 do
		local out = overhang(m, params) * Vector3.new(1, 0, 1)
		if out.Magnitude < 0.1 then
			break
		end
		local pivot = m:GetPivot() - out.Unit * 0.5
		local y = groundUnder(pivot.Position, 6, 14, params)
		if not y then
			break
		end
		m:PivotTo(pivot + Vector3.new(0, y - pivot.Position.Y, 0))
	end
	if overhang(m, params).Magnitude >= 0.1 then
		m:PivotTo(home) -- nowhere near to go: a narrow ledge
		return false
	end
	return (m:GetPivot().Position - home.Position).Magnitude > 0.01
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
		elseif drawIn(m, params) then
			report.drawnIn += 1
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
		drawnIn = 0,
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

		-- Paint first: a new material changes the ground's shape by up to half a stud.
		local painted = {}
		for _, p in paving do
			paintUnder(p, painted)
		end
		local steps: { BasePart } = {}
		local beds: { Bed } = {}
		for _, p in paving do
			local bed = if p.Name ~= "Step" then bedFor(p, onGround, onSoil) else nil
			if bed then
				table.insert(beds, bed)
			elseif settlePaving(p, onGround, onSoil) then
				report.paving += 1
			end
			if p.Name == "Step" then
				table.insert(steps, p)
			end
		end
		joinBeds(beds)
		for _, bed in beds do
			if lay(bed) then
				report.paving += 1
			end
		end
		local evened, tallest = evenSteps(steps)
		report.paving += evened
		report.tallestRiser = math.max(report.tallestRiser, tallest)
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
