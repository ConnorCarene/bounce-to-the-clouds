--[[
	ThunderBuilder: the look of layer 4, Thunder Shelf (docs/layer4-thunder-shelf.md), into
	Workspace.SkyIslands.Layer4_ThunderShelf. The layout (ThunderLayout) says where everything is; the
	course, the drums, the wind lanes and the slide are GrayboxBuilder's (ThunderPieces). Studio-only
	developer tool. Run it in Edit mode, then save the place:

		require(game.ServerScriptService.Server.Dev.ThunderBuilder).buildAll()

	buildAll() rebuilds layer 4's course first (GrayboxBuilder.buildLayer(4)) and the launch pads.
	build() redoes only the look. Neither touches the other layers.

	The scenery kit (kettle, jars, drums, crates, cups, trees, lamps, windsocks) is in
	ServerStorage.ThunderKit; without it the pads stay plain and the scenery is left out. Everything
	here that isn't ground is a ghost, except the Great Kettle, tree trunks, jars, crates and the
	Pantry's shelves.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local IslandBuilder = require(script.Parent.IslandBuilder)
local NatureKit = require(script.Parent.NatureKit)

local kit = IslandBuilder.kit
local part, ghost, folder, model, ball = kit.part, kit.ghost, kit.folder, kit.model, kit.ball

local ThunderBuilder = {}

local layout = Layouts.Layer4
local T = layout.tiers
local L = layout.base
local KETTLE = layout.kettle

local terrain = Workspace.Terrain
local SEED = 20261223
local rng = Random.new(SEED)

-- A terrain material's colour is global (Terrain:SetMaterialColor), so this layer's ground is made of
-- materials no other terrain uses. Taken: Grass, Rock, Sandstone, Cobblestone (floors 1 and 2),
-- LeafyGrass and Ground (floor 2's autumn), Pavement (MapTidy's verges), RafterBuilder's six. The heather
-- terraces share one of those, Limestone, in RafterBuilder's own lilac: its sides are soft, where the free
-- ones' (Asphalt, Glacier) are mossy rock or ripples. So its colour isn't set here.
local GROUND = {
	Moss = Enum.Material.Concrete,
	Cellar = Enum.Material.Limestone,
	Rack = Enum.Material.Limestone,
}
local CLIFF = Enum.Material.Slate
local SPIRE = Enum.Material.Slate
local TERRAIN_COLORS = {
	[Enum.Material.Concrete] = Color3.fromRGB(84, 168, 150), -- teal moss
	[Enum.Material.Slate] = Color3.fromRGB(120, 100, 146),
}

local WOOD = Color3.fromRGB(201, 155, 115)
local WOOD_LIGHT = Color3.fromRGB(222, 180, 138)
local WOOD_DARK = Color3.fromRGB(150, 108, 84)
local CREAM = Color3.fromRGB(246, 231, 207)
local STORM = Color3.fromRGB(156, 137, 188)
local STORM_LIGHT = Color3.fromRGB(196, 182, 220)
local STORM_DARK = Color3.fromRGB(116, 98, 148)
local STEAM = Color3.fromRGB(236, 230, 246)
local EMBER = Color3.fromRGB(255, 158, 104)

-- Helpers ----------------------------------------------------------------------------------------

-- The top of the ground at x, z: the highest tier there, nil off the rim. (The thunderhead isn't ground.)
local function groundTop(x: number, z: number, margin: number?): number?
	local best: number? = nil
	for name, lobes in layout.islandLobes do
		if name ~= "Anvil" and kit.insideLobes({ lobes = lobes }, x, z, margin) then
			best = math.max(best or -math.huge, T[name])
		end
	end
	return best
end

-- Kit parts smaller than this cast no shadow, studs.
local SHADOW_MIN = 4

-- Pieces that stand about in dozens: only their two biggest parts cast a shadow.
local COMMON = { BigDrum = true, BigJar = true, Boltwood = true, Teacup = true, JarLamp = true, Crate = true }

-- The drum's barrel and its zigzag are 13,000 triangles as meshes, and there are over twenty drums.
-- From parts they are a few hundred, and look the same.
local DRUM = { r = 1.8, height = 1.92, middle = 1, zigzags = 10, low = 0.66, high = 1.34, stripe = 0.36 }

local function plainDrum(m: Model, cf: CFrame, scale: number)
	for _, name in { "BigDrum_Still_7A6699", "BigDrum_Still_7CF5D2" } do
		local mesh = m:FindFirstChild(name, true)
		if mesh then
			mesh:Destroy()
		end
	end
	ghost({
		Name = "Barrel",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(DRUM.height, 2 * DRUM.r, 2 * DRUM.r) * scale,
		CFrame = cf * CFrame.new(0, DRUM.middle * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(122, 102, 153),
		Parent = m,
	})
	local count = 2 * DRUM.zigzags
	local function corner(i: number): Vector3
		local a = i / count * 2 * math.pi
		local y = if i % 2 == 0 then DRUM.low else DRUM.high
		return Vector3.new(math.cos(a) * DRUM.r, y, math.sin(a) * DRUM.r)
	end
	for i = 0, count - 1 do
		local a, b = corner(i), corner(i + 1)
		local middle = (a + b) / 2
		local out = Vector3.new(middle.X, 0, middle.Z).Unit
		ghost({
			Name = "Zigzag",
			Size = Vector3.new(0.1, DRUM.stripe, (b - a).Magnitude + 0.12) * scale,
			CFrame = cf * CFrame.lookAt(middle * scale, b * scale, (b - a):Cross(out)),
			Color = Color3.fromRGB(124, 245, 210),
			CastShadow = false,
			Parent = m,
		})
	end
end

-- The same for a jar's paper label, which is 1,200 triangles for a flat rectangle.
local function plainLabel(m: Model, cf: CFrame, scale: number)
	local label = m:FindFirstChild("BigJar_Still_F6E7CF", true)
	if not label then
		return
	end
	label:Destroy()
	for i = -1, 1 do
		ghost({
			Name = "Label",
			Size = Vector3.new(0.58, 2.04, 0.05) * scale,
			CFrame = cf * CFrame.Angles(0, math.rad(23 * i), 0) * CFrame.new(0, 1.43 * scale, -1.4 * scale),
			Color = CREAM,
			CastShadow = false,
			Parent = m,
		})
	end
	local bolt = m:FindFirstChild("BigJar_Still_7A6699", true) :: BasePart?
	if bolt then
		bolt.CFrame = cf * CFrame.new(0, 0, -0.05 * scale) * cf:ToObjectSpace(bolt.CFrame)
	end
end

-- A kit piece, `scale` times its size, standing at `cf`. `solid` gives it an invisible column that
-- wide, so you can't walk through its trunk or walls.
local function place(
	piece: string,
	cf: CFrame,
	scale: number,
	parent: Instance,
	solid: { number }?,
	kitName: string?
): Model?
	local folderOfKit = ServerStorage:FindFirstChild(kitName or "ThunderKit")
	local template = folderOfKit and folderOfKit:FindFirstChild(piece)
	if not template then
		return nil
	end
	local m = template:Clone() :: Model
	m:ScaleTo(scale)
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			-- Small trim's shadow can't be seen, but it costs a phone as much as a big one's.
			if math.max(p.Size.X, p.Size.Y, p.Size.Z) < SHADOW_MIN then
				p.CastShadow = false
			end
		end
	end
	if COMMON[piece] then
		local shapes = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.CastShadow then
				p.CastShadow = false
				if not string.find(p.Name, "Outline") then
					table.insert(shapes, p)
				end
			end
		end
		table.sort(shapes, function(a, b)
			return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
		end)
		for i = 1, math.min(2, #shapes) do
			shapes[i].CastShadow = true
		end
	end
	if piece == "BigDrum" and not kitName then
		plainDrum(m, cf, scale)
	elseif piece == "BigJar" and not kitName then
		plainLabel(m, cf, scale)
	end
	if piece == "Crate" then
		-- The mesh has a hole in one side: a plain box just inside its panels closes it.
		ghost({
			Name = "Inside",
			Size = Vector3.new(2.5, 2.58, 2.5) * scale,
			CFrame = cf * CFrame.new(0, 1.4 * scale, 0),
			Color = WOOD,
			CastShadow = false,
			Parent = m,
		})
	end
	if solid then
		local core = kit.column(cf.Position, solid[2] * scale, solid[1] * scale, WOOD, m, true)
		core.Name = "Core"
		core.Transparency = 1
		core.CastShadow = false
	end
	m.Parent = parent
	return m
end

local function yawed(p: Vector3): CFrame
	return CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
end

-- A timber from a to b.
local function beam(a: Vector3, b: Vector3, thick: number, parent: Instance, color: Color3?, wide: number?): BasePart
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	return ghost({
		Name = "Beam",
		Size = Vector3.new(wide or thick, thick, (b - a).Magnitude),
		CFrame = CFrame.lookAt((a + b) / 2, b, up),
		Color = color or WOOD,
		Parent = parent,
	})
end

-- A lump of storm cloud about `size` across. One that `glows` is a StormCloud model (client StormGlow).
local function puffs(at: Vector3, size: number, parent: Instance, glows: boolean?, colors: { Color3 }?, count: number?)
	local list = colors or { STORM, STORM_LIGHT, STORM_DARK }
	local m = model("StormCloud", parent)
	for i = 1, count or 5 do
		local a = i * 2.4
		local r = if i == 1 then 0 else size * rng:NextNumber(0.22, 0.4)
		local d = size * rng:NextNumber(0.42, 0.62)
		local p = ball(
			at + Vector3.new(math.cos(a) * r, rng:NextNumber(-0.06, 0.08) * size, math.sin(a) * r * 0.8),
			d,
			list[(i - 1) % #list + 1],
			m
		)
		p.CastShadow = false
	end
	if glows then
		CollectionService:AddTag(m, "StormCloud")
	end
	return m
end

local function particles(props: { [string]: any }, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- Terrain ------------------------------------------------------------------------------------------

local function repaint(lo: Vector3, hi: Vector3, from: Enum.Material, to: Enum.Material)
	local CHUNK = 256
	for x = lo.X, hi.X - 1, CHUNK do
		for z = lo.Z, hi.Z - 1, CHUNK do
			local region = Region3.new(
				Vector3.new(x, lo.Y, z),
				Vector3.new(math.min(x + CHUNK, hi.X), hi.Y, math.min(z + CHUNK, hi.Z))
			):ExpandToGrid(4)
			terrain:ReplaceMaterial(region, 4, from, to)
		end
	end
end

local function ground(layer: Instance)
	for material, color in TERRAIN_COLORS do
		terrain:SetMaterialColor(material, color)
	end
	local moss = Islands.placed("Layer4", "Moss")
	local minX, maxX, minZ, maxZ = kit.bounds(moss)
	local lo = Vector3.new(minX - 16, L - moss.depth - 24, minZ - 16)
	local hi = Vector3.new(maxX + 16, T.Rack + 24, maxZ + 16)
	kit.clearRegion(lo, hi)
	for _, name in { "Moss", "Cellar", "Rack" } do
		local island = Islands.placed("Layer4", name)
		kit.buildTerrain(island)
		if name == "Moss" then
			-- Patches of heather in the moss.
			for _ = 1, 28 do
				local a, d = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(KETTLE.r + 24, 230)
				local x, z = KETTLE.x + math.cos(a) * d, KETTLE.z + math.sin(a) * d
				local r = rng:NextNumber(8, 22)
				if kit.insideLobes(island, x, z, r + 8) then
					terrain:FillCylinder(CFrame.new(x, island.top - 4, z), 8, r, GROUND.Cellar)
				end
			end
		end
		kit.flattenTop(island)
		local top = Vector3.new(hi.X, island.top + 8, hi.Z)
		repaint(Vector3.new(lo.X, island.top - 12, lo.Z), top, kit.materials.grass, GROUND[name])
		kit.cloudBanks(island, folder(name, layer))
	end
	-- (Grass that runs on down the sides is cliff here.)
	repaint(lo, hi, kit.materials.grass, CLIFF)
	repaint(lo, hi, kit.materials.cliff, CLIFF)
	repaint(lo, hi, kit.materials.spire, SPIRE)
end

-- The Great Kettle ----------------------------------------------------------------------------------

local function disc(name: string, y: number, r: number, thick: number, color: Color3, parent: Instance): BasePart
	return ghost({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thick, 2 * r, 2 * r),
		CFrame = CFrame.new(KETTLE.x, y - thick / 2, KETTLE.z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		CastShadow = false,
		Parent = parent,
	})
end

local function greatKettle(layer: Instance)
	local f = folder("GreatKettle", layer)
	-- It sits on a round hob: stone, a ring of embers, stone.
	disc("Hob", L + 0.5, KETTLE.r + 7, 1, Color3.fromRGB(132, 116, 150), f)
	local embers = disc("Embers", L + 0.65, KETTLE.r + 2, 1, EMBER, f)
	embers.Material = Enum.Material.Neon
	disc("HobTop", L + 0.8, KETTLE.r - 3, 1, Color3.fromRGB(108, 92, 126), f)
	local glow = Instance.new("PointLight")
	glow.Color = EMBER
	glow.Range = 60
	glow.Brightness = 0.8
	glow.Parent = embers
	local kettle = place("GreatKettle", CFrame.new(KETTLE.x, L + 0.8, KETTLE.z), KETTLE.scale, f)
	-- (The bolts on its band are sunk into it, and only their corners showed: out they come.)
	local bolts = kettle and kettle:FindFirstChild("GreatKettle_Still_F6E7CF", true)
	if bolts then
		local out = Vector3.new(1.025, 1, 1.025)
		bolts.Size *= out
		bolts.Position = Vector3.new(
			KETTLE.x + (bolts.Position.X - KETTLE.x) * out.X,
			bolts.Position.Y,
			KETTLE.z + (bolts.Position.Z - KETTLE.z) * out.Z
		)
	end
	-- Its sides are solid, up to the lid.
	local core = kit.column(Vector3.new(KETTLE.x, L, KETTLE.z), 72, 2 * KETTLE.r - 6, WOOD, f, true)
	core.Name = "Core"
	core.Transparency = 1
	core.CastShadow = false

	-- Steam: soft clouds up from the lid, thinning to where the Summit's own clouds go round.
	local steam = folder("Steam", f)
	local y = L + 96
	local i = 0
	while y < L + 200 do
		i += 1
		local u = (y - L - 96) / 104
		local d = 26 - 8 * math.sin(math.pi * u) + rng:NextNumber(-3, 3)
		local a = i * 2.1
		local b = ball(
			Vector3.new(KETTLE.x + math.cos(a) * 5, y, KETTLE.z + math.sin(a) * 5),
			d,
			if i % 2 == 0 then STEAM else STORM_LIGHT,
			steam
		)
		b.CastShadow = false
		b.Transparency = 0.15 + 0.2 * u
		y += d * 0.42
	end
	local spout = ghost({
		Name = "SpoutSteam",
		Size = Vector3.one,
		Position = Vector3.new(KETTLE.x - 3.2 * KETTLE.scale, L + 2.95 * KETTLE.scale, KETTLE.z),
		Transparency = 1,
		Parent = f,
	})
	particles({
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(STEAM),
		Size = NumberSequence.new(5, 18),
		Transparency = NumberSequence.new(0.55, 1),
		Lifetime = NumberRange.new(4, 6),
		Rate = 3,
		Speed = NumberRange.new(8, 12),
		SpreadAngle = Vector2.new(12, 12),
		RotSpeed = NumberRange.new(-20, 20),
		LightInfluence = 0.8,
	}, spout)
	return f
end

-- Stepping stones from the landing to the kettle, and round it.
local function path(layer: Instance)
	local f = folder("Path", layer)
	local PAVER = { CREAM, Color3.fromRGB(232, 214, 226), Color3.fromRGB(238, 222, 200) }
	local function paver(x: number, z: number)
		if groundTop(x, z, 3) == L and groundTop(x, z, -3) == L then
			local stone = kit.column(
				Vector3.new(x, L - 0.1, z),
				0.22,
				rng:NextNumber(3, 4.2),
				PAVER[rng:NextInteger(1, 3)],
				f,
				false
			)
			stone.Name = "Paver"
			stone.CastShadow = false
		end
	end
	local ring = KETTLE.r + 14
	local from = layout.landing.z - 8
	local to = KETTLE.z + ring
	local steps = math.floor((from - to) / 4)
	for i = 0, steps do
		local z = from + (to - from) * i / steps
		local x = layout.landing.x - 9 + 5 * math.sin(i * 0.42)
		for side = -1, 1, 2 do
			paver(x + side * 2 + rng:NextNumber(-0.4, 0.4), z + rng:NextNumber(-0.4, 0.4))
		end
	end
	for i = 0, 118 do
		local a = i / 118 * 2 * math.pi
		for side = -1, 1, 2 do
			local r = ring + side * 1.9 + rng:NextNumber(-0.4, 0.4)
			paver(KETTLE.x + math.cos(a) * r, KETTLE.z + math.sin(a) * r)
		end
	end
	return f
end

-- The Thunderhead ------------------------------------------------------------------------------------

local function thunderhead(layer: Instance)
	local f = folder("Thunderhead", layer)
	local lobes = layout.islandLobes.Anvil
	for i, lobe in lobes do
		part({
			Name = "CloudFloor",
			Shape = Enum.PartType.Cylinder,
			-- (Each a hair lower than the last, so their tops don't flicker.)
			Size = Vector3.new(6, 2 * lobe[3], 2 * lobe[3]),
			CFrame = CFrame.new(lobe[1], T.Anvil - 3 - i * 0.02, lobe[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Color = STORM_LIGHT,
			Parent = f,
		})
	end
	local tier = { lobes = lobes }
	local ledge = layout.zones[3].ledge
	local start = layout.lightningSlide.points[1]
	local function puff(at: Vector3, d: number, color: Color3)
		ball(at, d, color, f).CastShadow = false
	end
	for _, lobe in lobes do
		local n = math.floor(2 * math.pi * lobe[3] / 9)
		for k = 1, n do
			local a = k / n * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local x, z = lobe[1] + dx * (lobe[3] - 1), lobe[2] + dz * (lobe[3] - 1)
			if kit.insideLobes(tier, x + dx * 4, z + dz * 4) then
				continue
			end
			-- Low along the lip in front of the ledge and the slide, higher elsewhere.
			local open = (math.abs(x - ledge.x) < 14 and z > ledge.z - 12)
				or (Vector3.new(x, 0, z) - Vector3.new(start.X, 0, start.Z)).Magnitude < 14
			local d = rng:NextNumber(11, 16)
			puff(
				Vector3.new(x, T.Anvil - (if open then d / 2 + 0.6 else d * 0.28), z),
				d,
				if k % 3 == 0 then STORM else STORM_LIGHT
			)
			-- (The last drum's throw comes up under the front lip: nothing hangs there.)
			if not open then
				puff(Vector3.new(x - dx * 5, T.Anvil - 11, z - dz * 5), rng:NextNumber(14, 22), STORM)
			end
		end
		-- The belly, darker, glowing now and then.
		for _ = 1, math.floor(lobe[3] / 9) do
			local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber()) * lobe[3] * 0.62
			local at = Vector3.new(lobe[1] + math.cos(a) * r, T.Anvil - 18, lobe[2] + math.sin(a) * r)
			if at.Z < ledge.z - 26 then
				puffs(at, 34, f, true, { STORM_DARK, STORM }, 4)
			end
		end
	end
	return f
end

-- The Pantry: a giant set of shelves on the Cellar and the Rack, that the Spur climbs ------------------

local function padNamed(name: string)
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			if pad.name == name then
				return pad
			end
		end
	end
	error("no pad " .. name)
end

local function pantry(layer: Instance)
	local f = folder("Pantry", layer)
	local a = padNamed("Spur_Shelf03")
	local c, d = padNamed("Spur_Shelf12"), padNamed("Spur_Shelf13")
	local east = a.x + a.sx / 2 -- the side shelf's front edge
	local north = c.z - c.sz / 2 -- the back shelf's front edge
	local DEEP = 9
	local x0, x1 = d.x - 24, east + DEEP
	local z0, z1 = a.z + 14, north - DEEP
	local top = L + 152
	local function board(minX: number, maxX: number, minZ: number, maxZ: number, y: number)
		local p = part({
			Name = "Shelf",
			Size = Vector3.new(maxX - minX, 1.6, maxZ - minZ),
			Position = Vector3.new((minX + maxX) / 2, y - 0.8, (minZ + maxZ) / 2),
			Color = WOOD_LIGHT,
			Parent = f,
		})
		p.CanQuery = true
	end
	-- Posts at the corners and along both sides.
	local posts = {
		{ x1, z0 },
		{ x1, (z0 + z1) / 2 },
		{ x1, z1 },
		{ (x0 + x1) / 2, z1 },
		{ x0, z1 },
	}
	for _, p in posts do
		local floor = groundTop(p[1], p[2]) or L - 6
		beam(Vector3.new(p[1], floor - 3, p[2]), Vector3.new(p[1], top, p[2]), 4, f, WOOD_DARK)
		ball(Vector3.new(p[1], top + 2, p[2]), 7, Color3.fromRGB(217, 143, 99), f)
	end
	-- Shelves: the side one level with the first wind lane's boards, the back one with the second's.
	board(east + 0.05, x1 + 1, z1, z0, a.top)
	board(east + 0.05, x1 + 1, z1, z0, top - 4)
	board(x0, x1 + 1, z1 - 1, north - 0.05, c.top)
	board(x0, x1 + 1, z1 - 1, north - 0.05, top - 4)
	-- What's kept on them, too far back to be in the way. (Few jars: one is as much to draw as five crates.)
	local pieces = { { "BigJar", 2.3 }, { "BigDrum", 1.7 }, { "Crate", 1.8 }, { "BigDrum", 2 }, { "Crate", 2.2 } }
	local n = 0
	local function put(x: number, y: number, z: number, facing: Vector3)
		n += 1
		local piece = pieces[n % #pieces + 1]
		place(piece[1], CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + facing), piece[2], f)
	end
	for z = z0 - 7, z1 + 12, -11 do
		put(x1 - 3.4, a.top, z, -Vector3.xAxis)
		put(x1 - 3.4, top - 4, z, -Vector3.xAxis)
	end
	for x = x0 + 8, x1 - 12, 11 do
		put(x, c.top, z1 + 3.4, Vector3.zAxis)
		put(x, top - 4, z1 + 3.4, Vector3.zAxis)
	end
	return f
end

-- The course's pads ------------------------------------------------------------------------------------

-- A kit piece sized to a pad: how wide and how high up you stand on it, at scale 1. `without`: parts
-- left out so there's a flat top to stand on.
local PIECES = {
	crate = { name = "Crate", width = 2.8, height = 2.8 },
	jar = { name = "BigJar", width = 2.3, height = 3.7, without = "A97C5C" },
	cup = { name = "Teacup", width = 2.7, height = 2.3 },
	drum = { name = "BigDrum", width = 3.6, height = 2.05 },
}

local function deck(pad, parent: Instance)
	local m = model(pad.name .. "Deck", parent)
	local n = math.max(3, math.floor(pad.sx / 2.4 + 0.5))
	for i = 1, n do
		ghost({
			Name = "Board",
			Size = Vector3.new(pad.sx / n - 0.14, 0.24, pad.sz + 0.8),
			Position = Vector3.new(pad.x - pad.sx / 2 + (i - 0.5) * pad.sx / n, pad.top - 0.09, pad.z),
			Color = if i % 2 == 0 then WOOD else Color3.fromRGB(226, 192, 154),
			Parent = m,
		})
	end
	for _, s in { -1, 1 } do
		local z = pad.z + s * (pad.sz / 2 + 0.1)
		local half = Vector3.new(pad.sx / 2 + 0.4, 0, 0)
		local at = Vector3.new(pad.x, pad.top - 0.8, z)
		beam(at - half, at + half, 1, m, WOOD_DARK)
	end
	return m
end

local function dressCourse(layer: Instance)
	local graybox = Workspace:FindFirstChild("Graybox")
	local course = graybox and graybox:FindFirstChild(layout.folder)
	if not course then
		return
	end
	local f = folder("Course", layer)
	local hasKit = ServerStorage:FindFirstChild("ThunderKit") ~= nil
	local k = 0
	for _, zone in layout.zones do
		local zoneFolder = course:FindFirstChild(zone.name)
		for _, pad in zone.pads do
			k += 1
			local base = zoneFolder:FindFirstChild(pad.name)
			local at = Vector3.new(pad.x, pad.top, pad.z)
			local under = base.Size.Y
			local spec = PIECES[pad.look or ""]
			if spec and hasKit then
				local scale = math.max(pad.sx, pad.sz) / spec.width
				under = spec.height * scale
				local m = place(
					spec.name,
					CFrame.new(at - Vector3.new(0, under, 0)) * CFrame.Angles(0, (k % 4) * math.pi / 2, 0),
					scale,
					f
				)
				if m then
					base.Transparency = 1
					base.CastShadow = false
					if spec.without then
						for _, p in m:GetDescendants() do
							if p:IsA("BasePart") and string.find(p.Name, spec.without) then
								p:Destroy()
							end
						end
					end
				end
			elseif pad.look == "storm" then
				-- A storm cloud with a flat top: layer 3's cloud cushion in plum, on a clump of puffs.
				local scale = math.max(pad.sx, pad.sz) / 3.5
				local cushion = place(
					"Cushion",
					CFrame.new(at - Vector3.new(0, 1.1 * scale, 0)) * CFrame.Angles(0, (k % 4) * math.pi / 2, 0),
					scale,
					f,
					nil,
					"RaftersKit"
				)
				if cushion then
					base.Transparency = 1
					base.CastShadow = false
					for _, p in cushion:GetDescendants() do
						if p:IsA("BasePart") then
							p.Color = if string.find(p.Name, "Outline")
								then STORM_DARK
								elseif string.find(p.Name, "FBFCFF") then STORM_LIGHT
								else STORM
						end
					end
				else
					base.Color = STORM_LIGHT
				end
				local m = model(pad.name .. "Cloud", f)
				for i = 1, 5 do
					local a = i / 5 * 2 * math.pi
					local d = pad.sx * rng:NextNumber(0.5, 0.62)
					local drop = 0.75 * scale + d * 0.4
					ball(
						at + Vector3.new(math.cos(a) * pad.sx * 0.3, -drop, math.sin(a) * pad.sz * 0.3),
						d,
						if i % 2 == 0 then STORM else STORM_DARK,
						m
					).CastShadow =
						false
				end
			elseif pad.look == "plank" or pad.look == "shelf" then
				base.Color = if k % 2 == 0 then WOOD else WOOD_LIGHT
				-- Two boards on top with a groove between, and battens across the ends.
				local lengthwise = pad.sx >= pad.sz
				local long, wide = math.max(pad.sx, pad.sz), math.min(pad.sx, pad.sz)
				local turn = CFrame.new(at) * CFrame.Angles(0, if lengthwise then 0 else math.pi / 2, 0)
				for _, side in { -1, 1 } do
					ghost({
						Name = "Board",
						Size = Vector3.new(long + 0.3, 0.2, wide / 2 - 0.1),
						CFrame = turn * CFrame.new(0, -0.08, side * wide / 4),
						Color = if k % 2 == 0 then WOOD_LIGHT else Color3.fromRGB(226, 192, 154),
						Parent = f,
					})
					ghost({
						Name = "Batten",
						Size = Vector3.new(0.9, base.Size.Y * 0.7, wide + 0.4),
						CFrame = turn * CFrame.new(side * (long / 2 - 1), -base.Size.Y * 0.5, 0),
						Color = WOOD_DARK,
						Parent = f,
					})
				end
			elseif pad.color == "deck" then
				deck(pad, f)
				base.Color = WOOD_DARK
			end

			-- What holds it up: legs on the Loop, one post each on the Spur; the Summit's clouds need none,
			-- and its drums ride on a cloud.
			local floor = groundTop(pad.x, pad.z)
			local low, high = (floor or L) - 1, pad.top - under
			if zone.name == "Summit" then
				if pad.look == "drum" or pad.name == "Summit_Rest" then
					puffs(Vector3.new(pad.x, high - 1.5, pad.z), pad.sx * 1.3, f)
				end
			elseif floor and (high - low > 2 or zone.name == "Loop") then
				if zone.name == "Loop" then
					local dx, dz = pad.sx / 2 - 1.2, pad.sz / 2 - 1.2
					for _, c in { { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
						-- (Each to the ground under it: a pad on a tier's edge has long legs and short ones.)
						local x, z = pad.x + c[1] * dx * 1.15, pad.z + c[2] * dz * 1.15
						local foot = Vector3.new(x, (groundTop(x, z) or L) - 1, z)
						if high - foot.Y > 1.5 then
							beam(foot, Vector3.new(pad.x + c[1] * dx, high, pad.z + c[2] * dz), 0.9, f, WOOD_DARK)
						end
					end
				else
					beam(Vector3.new(pad.x, low, pad.z), Vector3.new(pad.x, high, pad.z), 1.8, f, WOOD_DARK)
					for _, s in { -1, 1 } do
						local knee = math.min(5, (high - low) / 2)
						beam(
							Vector3.new(pad.x, high - knee, pad.z),
							Vector3.new(pad.x + s * (pad.sx / 2 - 0.8), high, pad.z),
							0.8,
							f
						)
					end
				end
			end
		end
	end
	for _, w in layout.windbreaks do
		local solid = course.Windbreaks:FindFirstChild(w.name)
		if place("Crate", CFrame.new(w.x, w.top, w.z), w.size / 2.8, f) then
			place("Crate", CFrame.new(w.x, w.top + w.size, w.z) * CFrame.Angles(0, 0.5, 0), 0.42, f)
			solid.Transparency = 1
			solid.CastShadow = false
		end
	end
	for _, lane in layout.windLanes do
		-- (The kit's sock flies along its own -X.)
		local cf = CFrame.fromMatrix(lane.sock, -lane.dir, Vector3.yAxis)
		place("Windsock", cf, 1.7, f)
	end
	for _, pad in { layout.landing, layout.deck } do
		deck(pad, f)
		course[pad.name].Color = WOOD_DARK
	end
	return f
end

-- Scenery ----------------------------------------------------------------------------------------------

local function scenery(layer: Instance)
	if not ServerStorage:FindFirstChild("ThunderKit") then
		warn("[ThunderBuilder] no ServerStorage.ThunderKit: no scenery")
		return
	end
	local f = folder("Scenery", layer)
	local taken = {}
	-- Clear of the course, the hiding spots, the rims and everything placed so far.
	local function free(x: number, z: number, r: number, tier: string): boolean
		for _, c in layout.keepClear do
			if (x - c[1]) ^ 2 + (z - c[2]) ^ 2 < (c[3] + r) ^ 2 then
				return false
			end
		end
		for _, c in taken do
			if (x - c[1]) ^ 2 + (z - c[2]) ^ 2 < (c[3] + r) ^ 2 then
				return false
			end
		end
		return groundTop(x, z, r + 2) == T[tier] and groundTop(x, z, -(r + 2)) == T[tier]
	end
	local function claim(x: number, z: number, r: number)
		table.insert(taken, { x, z, r })
	end
	local function scatter(tier: string, count: number, r: number, put: (Vector3) -> ())
		local minX, maxX, minZ, maxZ = kit.bounds({ lobes = layout.islandLobes[tier] })
		local placed = 0
		for _ = 1, count * 30 do
			local x, z = rng:NextNumber(minX, maxX), rng:NextNumber(minZ, maxZ)
			if free(x, z, r, tier) then
				claim(x, z, r)
				put(Vector3.new(x, T[tier], z))
				placed += 1
				if placed >= count then
					break
				end
			end
		end
	end
	-- As near (x, z) as there's room.
	local function near(tier: string, x: number, z: number, r: number, put: (Vector3) -> ())
		for step = 0, 160 do
			local a, d = step * 2.4, 2.2 * math.sqrt(step)
			local px, pz = x + math.cos(a) * d, z + math.sin(a) * d
			if free(px, pz, r, tier) then
				claim(px, pz, r)
				put(Vector3.new(px, T[tier], pz))
				return
			end
		end
	end

	-- The crate yard, below the Cellar: what's waiting to go up on the shelves.
	for i, c in
		{
			{ 152, -62, "Crate", 3.4 },
			{ 164, -70, "Crate", 2.6 },
			{ 172, -96, "BigJar", 3.6 },
			{ 186, -84, "BigJar", 2.8 },
			{ 140, -48, "BigDrum", 3.2 },
			{ 188, -112, "Crate", 3.8 },
			{ 92, -30, "BigDrum", 2.6 },
		}
	do
		near("Moss", c[1], c[2], 1.6 * c[4], function(p)
			local m = place(c[3], yawed(p), c[4], f, { 2.5, 2.4 })
			if m and c[3] == "Crate" and i % 2 == 0 then
				place("Crate", yawed(p + Vector3.new(0, 2.8 * c[4], 0)), c[4] * 0.6, f)
			end
		end)
	end

	-- The jar garden: storm jars in rows, set out to brew, with lamps between.
	scatter("Rack", 14, 5.5, function(p)
		place("BigJar", yawed(p), rng:NextNumber(1.8, 3.6), f, { 2.6, 3.4 })
	end)
	scatter("Rack", 7, 3, function(p)
		place("JarLamp", yawed(p), 2.4, f, { 0.3, 3.4 })
	end)

	-- Bolt trees, lamps, a few forgotten cups and drums.
	local LEAVES = {
		{ Color3.fromRGB(156, 137, 188), Color3.fromRGB(122, 102, 153) },
		{ Color3.fromRGB(110, 188, 176), Color3.fromRGB(80, 152, 146) },
		{ Color3.fromRGB(232, 164, 158), Color3.fromRGB(196, 122, 130) },
	}
	local function tree(p: Vector3)
		local m = place("Boltwood", yawed(p), rng:NextNumber(3.2, 5.4), f, { 0.5, 3 })
		if m then
			local c = LEAVES[rng:NextInteger(1, 3)]
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "9C89BC") then
					d.Color = c[1]
				elseif d:IsA("BasePart") and string.find(d.Name, "7A6699") then
					d.Color = c[2]
				end
			end
		end
	end
	scatter("Moss", 38, 8, tree)
	scatter("Cellar", 9, 7, tree)
	scatter("Rack", 8, 7, tree)
	scatter("Moss", 16, 3, function(p)
		place("JarLamp", yawed(p), 2.4, f, { 0.3, 3.4 })
	end)
	scatter("Moss", 5, 7, function(p)
		place("Teacup", yawed(p), rng:NextNumber(2, 3), f, { 3, 1.6 })
	end)
	scatter("Moss", 6, 7, function(p)
		place("BigDrum", yawed(p), rng:NextNumber(1.8, 2.6), f, { 3.4, 2 })
	end)
	if NatureKit.available() then
		local flowers = { "Nat_TulipClump_Lavender", "Nat_TulipClump_Pink", "Nat_DaisyClump_A", "Nat_DaisyClump_B" }
		for _, tier in { { "Moss", 90 }, { "Cellar", 18 }, { "Rack", 30 } } do
			scatter(tier[1], tier[2], 1.6, function(p)
				NatureKit.place(NatureKit.pick(flowers, rng), yawed(p), f, rng:NextNumber(1, 1.5))
			end)
		end
	end

	-- On the thunderhead: lamps, jars and trees round the edge.
	local anvil = layout.islandLobes.Anvil
	local cx, cz = anvil[1][1], anvil[1][2]
	for _, s in
		{
			{ -20, 36, "JarLamp", 2.4 },
			{ 20, 36, "JarLamp", 2.4 },
			{ 68, 6, "BigJar", 2.4 },
			{ -44, -24, "BigJar", 2 },
			{ 28, -4, "BigDrum", 2 },
			{ -14, -16, "Teacup", 1.8 },
			{ 26, -56, "JarLamp", 2.4 },
			{ -24, -52, "Boltwood", 3.4 },
			{ 56, 16, "Boltwood", 3.2 },
			{ -44, 14, "Boltwood", 3 },
		}
	do
		local x, z = cx + s[1], cz + s[2]
		local clear = kit.insideLobes({ lobes = anvil }, x, z, 5)
		for _, c in layout.keepClear do
			-- (Things on the ground 280 studs below are in the list too: only the ones up here count.)
			clear = clear and (x - c[1]) ^ 2 + (z - c[2]) ^ 2 >= (math.min(c[3], 12) + 3) ^ 2
		end
		if clear then
			place(s[3], yawed(Vector3.new(x, T.Anvil, z)), s[4], f)
		end
	end
	return f
end

-- The cloud sea under the island: the soft floor that carries you back up (GrayboxBuilder's catch
-- clouds) is hidden in it.
local function cloudSea(layer: Instance)
	local f = folder("CloudSea", layer)
	local y = layout.returnCloudTop
	for i = 1, 150 do
		local a = i * 2.39996
		local r = 60 + 400 * math.sqrt(i / 150)
		local d = rng:NextNumber(60, 110)
		ball(
			Vector3.new(-20 + math.cos(a) * r, y - d * 0.36, -270 + math.sin(a) * r),
			d,
			if i % 3 == 0 then STORM else STORM_LIGHT,
			f
		).CastShadow =
			false
	end
	return f
end

-- Storm clouds standing round the floor, clear of the course and the slide.
local function sky(layer: Instance)
	local f = folder("Sky", layer)
	for _, c in
		{
			{ 150, 215, -150, 46 },
			{ 210, 190, -300, 54 },
			{ 90, 240, -430, 50 },
			{ -170, 230, -430, 56 },
			{ -300, 185, -260, 48 },
			{ -260, 150, -60, 40 },
			{ 120, 160, -20, 36 },
			{ -120, 120, -520, 44 },
		}
	do
		puffs(Vector3.new(c[1], L + c[2], c[3]), c[4], f, true, nil, 7)
	end
	return f
end

-- Everything -------------------------------------------------------------------------------------------

function ThunderBuilder.build()
	kit.seed(SEED)
	rng = Random.new(SEED)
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
	ground(layer)
	greatKettle(layer)
	path(layer)
	thunderhead(layer)
	pantry(layer)
	dressCourse(layer)
	scenery(layer)
	sky(layer)
	cloudSea(layer)
	return layer
end

function ThunderBuilder.buildAll()
	local GrayboxBuilder = require(script.Parent.GrayboxBuilder)
	GrayboxBuilder.buildSkySprings()
	GrayboxBuilder.buildLayer(4)
	return ThunderBuilder.build()
end

return ThunderBuilder
