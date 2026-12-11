--[[
	CanalHouses: builds Amsterdam-style canal houses and their street pieces from the modular kit
	(docs/canal-village.md). IslandBuilder calls it for an island's `village` (Islands.luau).

	The kit lives in ServerStorage.CanalHouseKit: one Model per piece (Ams_Body_16, Ams_GableStep_20,
	Ams_WindowSash_Std, ...), already recoloured, each MeshPart tagged with attributes `Part` (Wall,
	Trim, Door, ...) and `ColorName` (Rose, RoseOutline, ...). A template's pivot is the piece's
	origin from the kit (bottom centre of the footprint, or of the back face for facade pieces) and
	its front faces the pivot's LookVector (-Z).

	The kit's snap points (art/environment/canal-house-kit/pieces_and_snaps.csv) are in the GLB's
	frame, where the front is +Z; Roblox's importer turned every piece 180°, so a snap at (x, y, z)
	is at CFrame.new(-x, y, -z) from the pivot. `at()` does that.

	Studio-only developer tool, like IslandBuilder: the houses are owned by the place.
]]

local ServerStorage = game:GetService("ServerStorage")

local CanalHouses = {}

-- Facade colours (the design prompt's list) plus the door colours. Outline tints are worked out.
CanalHouses.COLORS = {
	Rose = Color3.fromHex("E8A39A"),
	Terracotta = Color3.fromHex("D98C7E"),
	Sage = Color3.fromHex("A9D49E"),
	Mint = Color3.fromHex("BFE8D4"),
	Powder = Color3.fromHex("A9CFF0"),
	Lavender = Color3.fromHex("C9B8EC"),
	Peach = Color3.fromHex("F6D3A8"),
	Cream = Color3.fromHex("FBEBD9"),
	Teal = Color3.fromHex("4CC3B5"),
	Coral = Color3.fromHex("F27B6B"),
	Leaf = Color3.fromHex("6FAF8A"),
}

-- The kit's outlines are a darker, greyer tint of their colour (Rose E8A39A -> B68A85).
local function outlineOf(c: Color3): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s * 0.8, v * 0.78)
end

-- Snap points, in the kit's GLB frame (x across the front, z out of the front).
local PLINTH_DOOR = { [12] = -3, [16] = -4, [20] = 0 }
local PLINTH_WINDOWS = { [12] = { 3 }, [16] = { 4 }, [20] = { -6, 6 } }
local BODY_WINDOWS = { [12] = { -3, 3 }, [16] = { -4, 4 }, [20] = { -6, 0, 6 } }
local HOIST_Y = {
	Step = { [12] = 6.4, [16] = 7.4, [20] = 9.4 },
	Bell = { [12] = 6.4, [16] = 7.4, [20] = 8.4 },
	Neck = { [12] = 7.4, [16] = 8.4, [20] = 9.4 },
	Spout = { [12] = 4.4, [16] = 5.4, [20] = 6.4 },
}
local STOREY = 9
local WALL_FRONT = 7 -- the wall's front face, studs out from the footprint's centre
local STOOP_FRONT = 9.2 -- the plinth's base stone sticks out this far
CanalHouses.DEPTH_BACK = 7.2
CanalHouses.DEPTH_FRONT = 11.4 -- to the front of the stoop steps

-- Pieces you walk through or that only dress a wall: no collision, so they never snag a jump.
local NO_COLLIDE = {
	WindowSash = true,
	WindowArch = true,
	WindowFlowerBox = true,
	Shutters = true,
	HoistBeam = true,
	Awning = true,
	DoorPlain = true,
	DoorFanlight = true,
	BikeRack = true,
	Planter = true,
}

local function at(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(-x, y, -z)
end

local function kit(): Folder
	local f = ServerStorage:FindFirstChild("CanalHouseKit")
	assert(f, "ServerStorage.CanalHouseKit is missing (see docs/canal-village.md)")
	return f :: Folder
end

local function piece(name: string, cf: CFrame, parent: Instance): Model
	local template = kit():FindFirstChild(name)
	assert(template, "no kit piece " .. name)
	local m = template:Clone() :: Model
	local kind = string.match(name, "^Ams_(%a+)_")
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			local outline = string.find(p:GetAttribute("ColorName") or "", "Outline") ~= nil
			-- The footbridge's rails stay solid (they keep you on the deck); its outline doesn't.
			if outline or NO_COLLIDE[kind] then
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
			end
			if outline then
				p.CastShadow = false
			end
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- Recolours every mesh of a piece whose `Part` is partName (its outline gets the darker tint).
local function recolor(m: Model, partName: string, colorName: string)
	local c = CanalHouses.COLORS[colorName]
	assert(c, "no colour " .. tostring(colorName))
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Part") == partName then
			local outline = string.find(p:GetAttribute("ColorName") or "", "Outline") ~= nil
			p.Color = if outline then outlineOf(c) else c
			p:SetAttribute("ColorName", colorName .. (if outline then "Outline" else ""))
		end
	end
end

--[[
	One house. `cf` is the footprint's centre at ground level, front along cf.LookVector.
	spec:
	  w        12 | 16 | 20 (facade width)
	  storeys  2..4, counting the ground floor (the plinth, with the door)
	  gable    "Step" | "Bell" | "Neck" | "Spout"
	  color    facade colour name (CanalHouses.COLORS)
	  door     "Teal" | "Coral" | "Leaf"
	  shutters door colour for shutters on the plain sash floors, or nil
	  flowers  true: flower-box windows on the first floor up
	  shop     true: a striped awning over each ground-floor window
	  hoist    false: no hoisting beam (default: one)
]]
function CanalHouses.house(cf: CFrame, spec, parent: Instance): Model
	local w = spec.w
	local storeys = math.clamp(spec.storeys or 3, 2, 4)
	local gable = spec.gable or "Step"
	local house = Instance.new("Model")
	house.Name = string.format("CanalHouse_%s_%s", spec.color, gable)

	local plinth = piece("Ams_Plinth_" .. w, cf, house)
	recolor(plinth, "Wall", spec.color)
	recolor(plinth, "Door", spec.door or "Teal")
	piece("Ams_StoopSteps_Std", at(cf, PLINTH_DOOR[w], 0, STOOP_FRONT), house)
	for _, x in PLINTH_WINDOWS[w] do
		piece(if spec.shop then "Ams_WindowSash_Std" else "Ams_WindowFlowerBox_Std", at(cf, x, 2.4, WALL_FRONT), house)
		if spec.shop then
			-- Just above the window (it is 5.7 tall from y 2.4).
			piece("Ams_Awning_Std", at(cf, x, 8.1, WALL_FRONT), house)
		end
	end

	for k = 1, storeys - 1 do
		local floorCf = cf * CFrame.new(0, STOREY * k, 0)
		local body = piece("Ams_Body_" .. w, floorCf, house)
		recolor(body, "Wall", spec.color)
		local top = k == storeys - 1
		for _, x in BODY_WINDOWS[w] do
			local windowCf = at(floorCf, x, 2.2, WALL_FRONT)
			if top and storeys > 2 then
				piece("Ams_WindowArch_Std", windowCf, house)
			elseif k == 1 and spec.flowers then
				piece("Ams_WindowFlowerBox_Std", windowCf, house)
			else
				piece("Ams_WindowSash_Std", windowCf, house)
				if spec.shutters then
					piece("Ams_Shutters_" .. spec.shutters, windowCf, house)
				end
			end
		end
	end

	local gableCf = cf * CFrame.new(0, STOREY * storeys, 0)
	local top = piece(string.format("Ams_Gable%s_%d", gable, w), gableCf, house)
	recolor(top, "Wall", spec.color)
	if spec.hoist ~= false then
		piece("Ams_HoistBeam_Std", at(gableCf, 0, HOIST_Y[gable][w], 7.5), house)
	end

	house.WorldPivot = cf
	house.Parent = parent
	return house
end

-- A row of houses side by side, centred on (row.x, row.z) along the row's width, all facing
-- row.rot (degrees: 0 faces north, 90 west, 180 south, 270 east). `y` is the ground height.
function CanalHouses.row(row, y: number, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "CanalRow"
	local cf = CFrame.new(row.x, y, row.z) * CFrame.Angles(0, math.rad(row.rot or 0), 0)
	local total = 0
	for _, spec in row.houses do
		total += spec.w
	end
	local x = -total / 2
	for _, spec in row.houses do
		-- setback: studs back from the row's frontage (+) or forward (-), for a crooked street.
		local houseCf = cf * CFrame.new(x + spec.w / 2, 0, spec.setback or 0)
		CanalHouses.house(houseCf, spec, m)
		x += spec.w
	end
	m.WorldPivot = cf
	m.Parent = parent
	return m
end

-- The ground a row covers, as a rectangle { cf, hw, hd }: cf is its centre (flat, y 0) turned
-- with the row, hw and hd its half width and half depth. Setbacks are within a stud or two, so
-- they're left out.
function CanalHouses.rowFootprint(row)
	local total = 0
	for _, spec in row.houses do
		total += spec.w
	end
	local hd = (CanalHouses.DEPTH_FRONT + CanalHouses.DEPTH_BACK) / 2
	-- Footprint runs from DEPTH_FRONT in front of the centre line (-Z) to DEPTH_BACK behind it.
	local middle = (CanalHouses.DEPTH_BACK - CanalHouses.DEPTH_FRONT) / 2
	return {
		cf = CFrame.new(row.x, 0, row.z) * CFrame.Angles(0, math.rad(row.rot or 0), 0) * CFrame.new(0, 0, middle),
		hw = total / 2,
		hd = hd,
	}
end

-- Whether (x, z) is within `margin` of a rectangle from rowFootprint (or any { cf, hw, hd }).
function CanalHouses.inRect(rect, x: number, z: number, margin: number): boolean
	local p = rect.cf:PointToObjectSpace(Vector3.new(x, 0, z))
	return math.abs(p.X) < rect.hw + margin and math.abs(p.Z) < rect.hd + margin
end

-- Street pieces: kind "lamp" | "planter" | "bike" | "railing" | "footbridge" | "awning".
local PROPS = {
	lamp = "Ams_StreetLamp_Std",
	planter = "Ams_Planter_Std",
	bike = "Ams_BikeRack_Std",
	railing = "Ams_Railing_Std",
	footbridge = "Ams_Footbridge_Std",
}

function CanalHouses.prop(kind: string, cf: CFrame, parent: Instance): Model
	local name = PROPS[kind]
	assert(name, "no street piece " .. tostring(kind))
	return piece(name, cf, parent)
end

return CanalHouses
