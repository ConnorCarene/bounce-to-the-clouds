--[[
	HillTown: builds layer 2's hillside kite-maker's town from Connor's hillside kit
	(art/environment/hillside-town-kit/Hill_Kit_Handoff, docs/layer2-kite-town.md "Hillside kit").
	IslandBuilder calls it for the course's rooftops, the wings, the cosmetic houses, the
	landmarks (clock tower, bell towers) and the string bridges and rest pads.

	The kit lives in the place as ServerStorage.HillTownKit: one Model per piece (Hill_BodyStone_16,
	Hill_RoofMansard_20, ...), recoloured from colors.csv, every MeshPart tagged with attributes
	`Part` (Walls, Trim, Tiles, Outline, ...) and `ColorName`. A template's pivot is the kit's origin
	(bottom centre of the footprint; for facade clip-ons, the bottom centre of the face against the
	wall) and its front faces the pivot's LookVector (-Z), so the kit's snap points (pivots.csv) are
	used as they are: cf * CFrame.new(x, y, z).

	Kit meshes are visual only (CanCollide off). What you stand on and bump into is an invisible
	box: the course's own graybox pads for the rooftops, beams and rest pads (so the course and its
	audits are unchanged), and boxes and roof wedges this module adds for the other houses.

	Studio-only developer tool, like IslandBuilder: the town is owned by the place.
]]

local ServerStorage = game:GetService("ServerStorage")

local HillTown = {}

local STOREY = 9
local HALF = 4.5
local DEPTH = 14

-- Plaster colours (colors.csv) and their outline tints.
HillTown.PLASTER = {
	Cream = { "FBEBD9", "B5A99C" },
	Pink = { "F2B8B0", "AE847F" },
	Apricot = { "F6C9A0", "B19173" },
	Sand = { "EBCB9E", "A99272" },
	Rose = { "E8A39A", "A7756F" },
	Powder = { "A9CFF0", "7A95AD" },
	Sage = { "A9D49E", "7A9972" },
}
HillTown.PLASTER_ORDER = { "Cream", "Apricot", "Rose", "Pink", "Sand", "Powder", "Sage" }

-- Roof heights over the body top (PIECES.md bounds); Layouts.ROOF_HEIGHT matches.
HillTown.ROOF_HEIGHT = {
	Pitched = 8.4,
	SlateDormers = 8.4,
	CrossGable = 8.4,
	Hipped = 7.4,
	Mansard = 9.1,
	MansardRail = 11.6,
	TerraceParapet = 2.5,
}

local stats = { models = 0, parts = 0, tris = 0 }
HillTown.stats = stats

local function kit(): Folder
	local f = ServerStorage:FindFirstChild("HillTownKit")
	assert(f, "ServerStorage.HillTownKit is missing (see docs/layer2-kite-town.md)")
	return f :: Folder
end

local function widthOf(w: number): number
	if w <= 14 then
		return 12
	elseif w <= 18 then
		return 16
	end
	return 20
end
HillTown.widthOf = widthOf

-- Clones a kit piece to cf. `noOutline` drops the outline meshes (distant cosmetic pieces).
function HillTown.piece(name: string, cf: CFrame, parent: Instance, noOutline: boolean?): Model
	local template = kit():FindFirstChild(name)
	assert(template, "no hillside kit piece " .. name)
	local m = template:Clone() :: Model
	for _, p in m:GetChildren() do
		if p:IsA("MeshPart") then
			if noOutline and p:GetAttribute("Part") == "Outline" then
				p:Destroy()
			else
				stats.parts += 1
			end
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	stats.models += 1
	return m
end

-- Repaints a piece's plaster walls (Part "Walls" or "Gables") and their outline.
function HillTown.paint(m: Instance, colorName: string)
	local c = HillTown.PLASTER[colorName]
	if not c then
		return
	end
	local from = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local part = p:GetAttribute("Part")
			if part == "Walls" or part == "Gables" then
				from[(p:GetAttribute("ColorName") or "") .. "Line"] = true
				p.Color = Color3.fromHex(c[1])
				p:SetAttribute("ColorName", colorName)
			end
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Part") == "Outline" and from[p:GetAttribute("ColorName")] then
			p.Color = Color3.fromHex(c[2])
			p:SetAttribute("ColorName", colorName .. "Line")
		end
	end
end

-- Stretches everything in m about the frame `origin` by (sx, sy, sz) along origin's axes. Kit
-- parts are axis-aligned with the frame (turned by multiples of 90°), so sizes stretch cleanly.
function HillTown.stretch(m: Instance, origin: CFrame, sx: number, sy: number, sz: number)
	if math.abs(sx - 1) < 1e-3 and math.abs(sy - 1) < 1e-3 and math.abs(sz - 1) < 1e-3 then
		return
	end
	local s = Vector3.new(sx, sy, sz)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local rel = origin:ToObjectSpace(p.CFrame)
			local rx, ry, rz = rel.RightVector, rel.UpVector, -rel.LookVector
			local function along(v: Vector3): number
				return math.abs(v.X) * s.X + math.abs(v.Y) * s.Y + math.abs(v.Z) * s.Z
			end
			p.Size = Vector3.new(p.Size.X * along(rx), p.Size.Y * along(ry), p.Size.Z * along(rz))
			p.CFrame = origin * (CFrame.new(rel.Position * s) * rel.Rotation)
		end
	end
end

-- An invisible collision block (or wedge).
local function solid(name: string, size: Vector3, cf: CFrame, parent: Instance, wedge: boolean?)
	local p = Instance.new(if wedge then "WedgePart" else "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
HillTown.solid = solid

-- Collision for a roof over a w x d body whose top is at `base` (cf at the body's top centre).
local function roofSolid(roof: string, cf: CFrame, w: number, d: number, parent: Instance)
	local h = HillTown.ROOF_HEIGHT[roof]
	if not h then
		return
	end
	if roof == "Mansard" or roof == "MansardRail" then
		solid("RoofSolid", Vector3.new(w, 9, d * 0.7), cf * CFrame.new(0, 4.5, 0), parent)
	elseif roof == "TerraceParapet" then
		solid("RoofSolid", Vector3.new(w, 1, d), cf * CFrame.new(0, 0.5, 0), parent)
	else
		-- Two wedges meeting on a ridge along the width.
		local rise = h - 0.4
		for _, side in { -1, 1 } do
			solid(
				"RoofSolid",
				Vector3.new(w, rise, d / 2),
				cf * CFrame.new(0, rise / 2, side * d / 4) * CFrame.Angles(0, if side == 1 then math.pi else 0, 0),
				parent,
				true
			)
		end
	end
end

local function pick(list, k: number)
	return list[(k - 1) % #list + 1]
end

local FACADE_X = { [12] = { -3, 3 }, [16] = { -5, 0, 5 }, [20] = { -6, 0, 6 } }
local GROUNDS = { "Door", "Shop", "KiteShop", "Door", "Arcade" }

--[[
	A house. `cf`: the footprint's centre at ground level, front along cf.LookVector.
	spec:
	  w, d      footprint (the kit is 12/16/20 x 14; other sizes stretch the nearest width)
	  height    body height (top - bottom); whole storeys of 9 plus an attic band for a half
	  roof      a scenery roof (HillTown.ROOF_HEIGHT), "Walk" (a flat walkable top exactly at
	            `height`: an attic band or a sunk roof terrace), "Flat" or "Gable" (a wing's)
	  ground    "Door" | "Shop" | "KiteShop" | "Arcade" | "Plain" (default by k)
	  stone     stone upper storeys
	  color     plaster colour (HillTown.PLASTER)
	  k         seed for the dressing choices
	  dress     0 bare, 1 windows, 2 + shutters/boxes/balcony/chimney (default 2)
	  turret    a corner turret on the front-left corner
	  solid     false: no collision blocks (the course's pads are the collision)
	  noOutline drop outline meshes
	  plainFacade drop the outlines of the facade clip-ons only
	  back      windows on the back face too
]]
function HillTown.house(cf: CFrame, spec, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = spec.name or "House"
	local k = spec.k or 1
	local W = widthOf(spec.w)
	local sx, sz = spec.w / W, spec.d / DEPTH
	local height = spec.height
	local dress = spec.dress or 2
	local noOutline = spec.noOutline
	local color = spec.color or pick(HillTown.PLASTER_ORDER, k)
	local stoneBody = spec.stone
	local structure = Instance.new("Model")
	structure.Name = "Structure"
	structure.Parent = m
	local storeys = math.floor(height / STOREY + 1e-6)
	local half = height - storeys * STOREY > 1
	local floors = {} -- y of every full storey with a facade (for windows)
	local y = 0
	local ground = spec.ground or pick(GROUNDS, k)
	if storeys == 0 then
		-- A half storey only: a terrace riser (a stone step with a plank deck).
		HillTown.piece(string.format("Hill_TerraceRiser_%d", W), cf, structure, noOutline)
		y = HALF
		half = false
	else
		local first = if ground == "Plain"
			then string.format("Hill_Body%s_%d", if stoneBody then "Stone" else "Plain", W)
			else string.format("Hill_Ground%s_%d", ground, W)
		HillTown.piece(first, cf, structure, noOutline)
		y = STOREY
		for i = 2, storeys do
			local name = string.format("Hill_Body%s_%d", if stoneBody and i <= 2 then "Stone" else "Plain", W)
			HillTown.piece(name, cf * CFrame.new(0, y, 0), structure, noOutline)
			table.insert(floors, y)
			y += STOREY
		end
		if ground == "Plain" then
			table.insert(floors, 1, 0)
		end
	end
	if half then
		HillTown.piece(string.format("Hill_AtticBand_%d", W), cf * CFrame.new(0, y, 0), structure, noOutline)
		y += HALF
	end
	local roof = spec.roof
	local roofModel
	if roof == "Walk" then
		if not half and storeys > 0 then
			-- Sunk a stud so its deck is flush with the top.
			roofModel = HillTown.piece(
				string.format("Hill_RoofTerraceOpen_%d", W),
				cf * CFrame.new(0, y - 1 + 0.02, 0),
				structure,
				noOutline
			)
		end
	elseif roof == "Gable" then
		roofModel =
			HillTown.piece(string.format("Hill_RoofHipped_%d", W), cf * CFrame.new(0, y, 0), structure, noOutline)
	elseif HillTown.ROOF_HEIGHT[roof] then
		roofModel =
			HillTown.piece(string.format("Hill_Roof%s_%d", roof, W), cf * CFrame.new(0, y, 0), structure, noOutline)
	end
	HillTown.paint(structure, color)
	-- Wings: the house is stretched to the exact box; a gable wing's hipped roof to its rise.
	local sy = 1
	if spec.exactHeight and math.abs(y - height) > 0.01 then
		sy = height / y
	end
	HillTown.stretch(structure, cf, sx, sy, sz)
	if roof == "Gable" and roofModel and spec.rise then
		local base = cf * CFrame.new(0, height, 0)
		HillTown.stretch(roofModel, base, 1, spec.rise / 7.4, 1)
	end
	local top = height
	local wHalf, dHalf = spec.w / 2, spec.d / 2

	-- Facade dressing on the front (and back) of the upper storeys.
	if dress >= 1 and storeys > 0 then
		local dressing = Instance.new("Model")
		dressing.Name = "Facade"
		dressing.Parent = m
		-- Facade clip-ons are the most numerous meshes: `plainFacade` drops their outlines.
		local noOutline = noOutline or spec.plainFacade
		local xs = FACADE_X[W]
		local shutters = dress >= 2 and k % 3 ~= 0
		local window = if shutters then "Hill_WindowShutters_A" else "Hill_WindowArched_A"
		if spec.small then
			window = "Hill_WindowOculus_A"
		end
		for fi, fy in floors do
			for xi, x0 in if spec.small then { 0 } else xs do
				local x = x0 * sx
				local front = cf * CFrame.new(x, fy * sy + 2.5, -dHalf)
				local balcony = dress >= 2 and not spec.small and fi == 1 and xi == math.ceil(#xs / 2) and k % 2 == 0
				if balcony then
					HillTown.piece("Hill_WindowArched_A", front, dressing, noOutline)
					HillTown.piece("Hill_BalconySmall_A", front * CFrame.new(0, 0.1, 0), dressing, noOutline)
				else
					HillTown.piece(window, front, dressing, noOutline)
					if dress >= 2 and not spec.small and (fi + xi + k) % 3 == 0 then
						HillTown.piece("Hill_WindowBox_A", front * CFrame.new(0, -1.2, 0), dressing, noOutline)
					end
				end
			end
			if spec.back then
				local back = cf * CFrame.new(0, fy * sy + 3, dHalf) * CFrame.Angles(0, math.pi, 0)
				HillTown.piece("Hill_WindowOculus_A", back, dressing, noOutline)
			end
		end
		-- Shop awnings over the shop windows.
		if dress >= 2 and (ground == "Shop" or ground == "KiteShop") and k % 2 == 1 and storeys > 0 then
			HillTown.piece("Hill_Awning_Striped", cf * CFrame.new(-wHalf / 2, 7.2, -dHalf), dressing, noOutline)
		end
	end

	-- A chimney on the back slope of a scenery roof (below the ridge).
	if dress >= 2 and roof and HillTown.ROOF_HEIGHT[roof] and roof ~= "TerraceParapet" and k % 2 == 0 then
		local cx = (if k % 4 == 0 then 1 else -1) * (wHalf - 3)
		local name = if spec.w >= 16 and k % 3 == 0 then "Hill_Chimney_Double" else "Hill_Chimney_Single"
		HillTown.piece(name, cf * CFrame.new(cx, top, dHalf - 2.5), m, noOutline)
	end

	-- A corner turret on the front-left corner, from the first storey up, with its cap.
	if spec.turret and storeys >= 2 then
		local tm = Instance.new("Model")
		tm.Name = "Turret"
		tm.Parent = m
		local corner = cf * CFrame.new(-wHalf, 0, -dHalf)
		HillTown.piece("Hill_Turret_Corbel", corner * CFrame.new(0, STOREY - HALF, 0), tm, noOutline)
		local ty = STOREY
		while ty + STOREY <= top + 0.01 do
			HillTown.piece("Hill_Turret_Shaft", corner * CFrame.new(0, ty, 0), tm, noOutline)
			ty += STOREY
		end
		HillTown.piece("Hill_Turret_Cap", corner * CFrame.new(0, ty, 0), tm, noOutline)
		HillTown.paint(tm, color)
		if spec.solid ~= false then
			solid("TurretSolid", Vector3.new(6, ty + 8, 6), corner * CFrame.new(0, (ty + 8) / 2, 0), m)
		end
	end

	-- Collision: the body and the roof.
	if spec.solid ~= false then
		solid("Body", Vector3.new(spec.w, top, spec.d), cf * CFrame.new(0, top / 2, 0), m)
		if roof == "Gable" and spec.rise then
			for _, side in { -1, 1 } do
				solid(
					"RoofSolid",
					Vector3.new(spec.w, spec.rise, spec.d / 2),
					cf
						* CFrame.new(0, top + spec.rise / 2, side * spec.d / 4)
						* CFrame.Angles(0, if side == 1 then math.pi else 0, 0),
					m,
					true
				)
			end
		elseif roof and HillTown.ROOF_HEIGHT[roof] then
			roofSolid(roof, cf * CFrame.new(0, top, 0), spec.w, spec.d, m)
		end
	end
	m.Parent = parent
	return m
end

-- A clock tower (base, shaft, clock, belfry, spire): 53.3 tall, 8 x 8 (the clock face 9.5).
function HillTown.clockTower(cf: CFrame, parent: Instance, noOutline: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "ClockTower"
	local y = 0
	for _, name in { "Base", "Shaft", "Clock", "Belfry" } do
		HillTown.piece("Hill_ClockTower_" .. name, cf * CFrame.new(0, y, 0), m, noOutline)
		y += STOREY
	end
	HillTown.piece("Hill_ClockTower_Spire", cf * CFrame.new(0, y, 0), m, noOutline)
	solid("Body", Vector3.new(8, y, 8), cf * CFrame.new(0, y / 2, 0), m)
	solid("SpireSolid", Vector3.new(5, 10, 5), cf * CFrame.new(0, y + 5, 0), m)
	m.Parent = parent
	return m
end

-- A bell tower (two shafts, the belfry and a slate spire): 34.8 tall, 6 x 6.
function HillTown.bellTower(cf: CFrame, parent: Instance, noOutline: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "BellTower"
	HillTown.piece("Hill_BellTower_Shaft", cf, m, noOutline)
	HillTown.piece("Hill_BellTower_Shaft", cf * CFrame.new(0, STOREY, 0), m, noOutline)
	HillTown.piece("Hill_BellTower_Belfry", cf * CFrame.new(0, 2 * STOREY, 0), m, noOutline)
	HillTown.piece("Hill_BellTower_Spire", cf * CFrame.new(0, 2 * STOREY + 7, 0), m, noOutline)
	solid("Body", Vector3.new(6, 25, 6), cf * CFrame.new(0, 12.5, 0), m)
	solid("SpireSolid", Vector3.new(4, 8, 4), cf * CFrame.new(0, 29, 0), m)
	m.Parent = parent
	return m
end

-- A string bridge over a beam pad (the pad stays the collision): the kit's 8 or 12, stretched to
-- the beam's length; its plank walk (0.6 over the origin) flush with the pad's top.
function HillTown.stringBridge(pad: BasePart, parent: Instance): Model
	local alongX = pad.Size.X >= pad.Size.Z
	local len = if alongX then pad.Size.X else pad.Size.Z
	local name = if len <= 9
		then "Hill_StringBridge_8"
		elseif len <= 14 then "Hill_StringBridge_12"
		else "Hill_StringBridge_16"
	local nominal = if len <= 9 then 8 elseif len <= 14 then 12 else 16
	local top = pad.Position.Y + pad.Size.Y / 2
	local cf = CFrame.new(pad.Position.X, top - 0.6, pad.Position.Z)
		* (if alongX then CFrame.new() else CFrame.Angles(0, math.pi / 2, 0))
	local m = HillTown.piece(name, cf, parent)
	m.Name = pad.Name .. "_Bridge"
	HillTown.stretch(m, cf, len / nominal, 1, 1)
	return m
end

-- A rest pad over a course pad (the pad stays the collision): the kit's 8 x 8, stretched to the
-- pad, its deck flush with the pad's top and down to the pad's underside, with the checkpoint flag
-- in its socket.
function HillTown.restPad(pad: BasePart, parent: Instance): Model
	local top = pad.Position.Y + pad.Size.Y / 2
	local thick = math.max(pad.Size.Y, 1.4)
	local cf = CFrame.new(pad.Position.X, top - thick, pad.Position.Z)
	local m = HillTown.piece("Hill_RestPad_8", cf, parent)
	m.Name = pad.Name .. "_RestPad"
	HillTown.stretch(m, cf, pad.Size.X / 8, thick / 1.4, pad.Size.Z / 8)
	HillTown.piece(
		"Hill_CheckpointFlag_A",
		CFrame.new(pad.Position.X, top, pad.Position.Z) * CFrame.new(3.2 * pad.Size.X / 8, 0, 3.2 * pad.Size.Z / 8),
		m
	)
	return m
end

-- How many triangles a model's kit meshes carry (from the kit's manifest counts, per part).
function HillTown.count(root: Instance)
	local parts, meshes = 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshes += 1
			end
		end
	end
	return parts, meshes
end

return HillTown
