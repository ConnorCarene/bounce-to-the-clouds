--[[
	RafterBuilder: the look of layer 3, Rainbow Rafters (docs/layer3-rainbow-rafters.md), into
	Workspace.SkyIslands.Layer3_RainbowRafters. The layout (RaftersLayout) says where everything is;
	the course, the rainbow and the slide are GrayboxBuilder's (RafterPieces). Studio-only developer
	tool. Run it in Edit mode, then save the place:

		require(game.ServerScriptService.Server.Dev.RafterBuilder).buildAll()

	buildAll() rebuilds layer 3's course first (GrayboxBuilder.buildLayer(3)) and adds its Sky Spring
	pad to the plaza if it's missing. build() redoes only the look. Neither touches the other layers.

	The scenery kit (umbrella trees, drop huts, dye vats, spools, buckets, cushions, lamps, crystals)
	is in ServerStorage.RaftersKit; without it the pads stay plain and the scenery is left out.
	Everything here that isn't ground is a ghost, except tree trunks and hut walls.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local IslandBuilder = require(script.Parent.IslandBuilder)
local NatureKit = require(script.Parent.NatureKit)
local SurveyFixes = require(script.Parent.SurveyFixes)
local RafterPieces = require(script.Parent.RafterPieces)

local kit = IslandBuilder.kit
local part, ghost, folder, model, ball, rope = kit.part, kit.ghost, kit.folder, kit.model, kit.ball, kit.rope

local RafterBuilder = {}

local layout = Layouts.Layer3
local T = layout.tiers
local L = layout.base
local RAINBOW = RafterPieces.RAINBOW

local terrain = Workspace.Terrain
local rng = Random.new(20261222)

-- A terrain material's colour is global (Terrain:SetMaterialColor), so this layer's ground is made of
-- materials no other layer uses: soft ones, coloured like the sky after rain.
local GROUND = {
	Shore = Enum.Material.Snow,
	Terrace = Enum.Material.Salt,
	Garden = Enum.Material.Mud,
}
local CLIFF = Enum.Material.Limestone
local SPIRE = Enum.Material.Basalt
local BED = Enum.Material.Sand
local TERRAIN_COLORS = {
	[Enum.Material.Snow] = Color3.fromRGB(186, 178, 232), -- lilac meadow
	[Enum.Material.Salt] = Color3.fromRGB(158, 214, 200), -- mint terrace
	[Enum.Material.Mud] = Color3.fromRGB(200, 208, 250), -- periwinkle garden
	[Enum.Material.Limestone] = Color3.fromRGB(178, 170, 206),
	[Enum.Material.Basalt] = Color3.fromRGB(142, 138, 184),
	[Enum.Material.Sand] = Color3.fromRGB(176, 226, 228),
}

local WOOD = Color3.fromRGB(236, 190, 138)
local WOOD_DARK = Color3.fromRGB(212, 160, 112)
local ROPE = Color3.fromRGB(246, 231, 207)
local CLOUD = Color3.fromRGB(250, 251, 255)
local CLOUD_SHADE = Color3.fromRGB(224, 228, 248)
local RAIN_CLOUD = Color3.fromRGB(176, 182, 222)
local WATER = Color3.fromRGB(150, 214, 236)
local FOAM = Color3.fromRGB(240, 250, 255)

-- Helpers ----------------------------------------------------------------------------------------

-- The top of the ground at x, z: the highest tier there, the lake's bed in the lake, nil off the rim.
local function groundTop(x: number, z: number, margin: number?): number?
	local best: number? = nil
	for name, lobes in layout.islandLobes do
		if name ~= "Loft" and kit.insideLobes({ lobes = lobes }, x, z, margin) then
			best = math.max(best or -math.huge, T[name])
		end
	end
	local lake = layout.lake
	if best == T.Shore and (x - lake.x) ^ 2 + (z - lake.z) ^ 2 < (lake.r + (margin or 0)) ^ 2 then
		return lake.bed
	end
	return best
end

-- Kit parts smaller than this cast no shadow, studs.
local SHADOW_MIN = 4

-- A kit piece, `scale` times its size, standing at `cf`. `solid` gives it an invisible column that
-- wide, so you can't walk through its trunk or walls.
local function place(piece: string, cf: CFrame, scale: number, parent: Instance, solid: { number }?): Model?
	local folderOfKit = ServerStorage:FindFirstChild("RaftersKit")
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

-- A lump of cloud about `size` across.
local function puffs(at: Vector3, size: number, parent: Instance, color: Color3?, count: number?)
	for i = 1, count or 5 do
		local a = i * 2.4
		local r = if i == 1 then 0 else size * rng:NextNumber(0.22, 0.4)
		local d = size * rng:NextNumber(0.42, 0.62)
		local p = ball(
			at + Vector3.new(math.cos(a) * r, rng:NextNumber(-0.06, 0.08) * size, math.sin(a) * r * 0.8),
			d,
			color or (if i % 3 == 0 then CLOUD_SHADE else CLOUD),
			parent
		)
		p.CastShadow = false
	end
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
	local shore = Islands.placed("Layer3", "Shore")
	local minX, maxX, minZ, maxZ = kit.bounds(shore)
	local lo = Vector3.new(minX - 16, L - shore.depth - 24, minZ - 16)
	local hi = Vector3.new(maxX + 16, T.Garden + 24, maxZ + 16)
	kit.clearRegion(lo, hi)
	for _, name in { "Shore", "Terrace", "Garden" } do
		local island = Islands.placed("Layer3", name)
		kit.buildTerrain(island)
		if name == "Shore" then
			-- Patches of mint clover in the lilac meadow.
			for _ = 1, 26 do
				local a, d = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(layout.lake.r + 14, 230)
				local x, z = layout.lake.x + math.cos(a) * d, layout.lake.z + math.sin(a) * d
				local r = rng:NextNumber(10, 26)
				if kit.insideLobes(island, x, z, r + 8) then
					terrain:FillCylinder(CFrame.new(x, island.top - 4, z), 8, r, GROUND.Terrace)
				end
			end
		end
		kit.flattenTop(island)
		local top = Vector3.new(hi.X, island.top + 8, hi.Z)
		repaint(Vector3.new(lo.X, island.top - 12, lo.Z), top, kit.materials.grass, GROUND[name])
		if name == "Shore" then
			-- The lake: one terrain step dug out of the meadow, down to a sandy bed. (Before the terrace
			-- goes up, whose cliff stands at the water's edge.)
			local lake = layout.lake
			terrain:FillCylinder(CFrame.new(lake.x, lake.bed + 6, lake.z), 12, lake.r, Enum.Material.Air)
			terrain:FillCylinder(CFrame.new(lake.x, lake.bed - 2, lake.z), 4, lake.r + 1, BED)
			kit.flattenTop({ top = lake.bed, lobes = { { lake.x, lake.z, lake.r - 6 } } })
		end
		local f = folder(name, layer)
		kit.cloudBanks(island, f)
	end
	repaint(lo, hi, kit.materials.cliff, CLIFF)
	repaint(lo, hi, kit.materials.spire, SPIRE)
end

local function water(layer: Instance)
	local lake = layout.lake
	local f = folder("Lake", layer)
	local function disc(name: string, r: number, y: number, color: Color3, transparency: number)
		return ghost({
			Name = name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 2 * r, 2 * r),
			CFrame = CFrame.new(lake.x, y, lake.z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			Transparency = transparency,
			CastShadow = false,
			Parent = f,
		})
	end
	disc("Water", lake.r + 1.5, lake.surface, Color3.fromRGB(104, 190, 230), 0.3).Reflectance = 0.12
	-- Slow rings where drops land.
	for i = 1, 14 do
		local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber()) * (lake.r - 12)
		local at = Vector3.new(lake.x + math.cos(a) * r, lake.surface + 0.08, lake.z + math.sin(a) * r)
		local anchor = ghost({
			Name = "Ripple",
			Size = Vector3.new(1, 0.05, 1),
			Position = at,
			Transparency = 1,
			Parent = f,
		})
		particles({
			Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
			Color = ColorSequence.new(FOAM),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			Size = NumberSequence.new(0.4, 5),
			Transparency = NumberSequence.new(0.35, 1),
			Lifetime = NumberRange.new(2, 3),
			Rate = 0.35,
			Speed = NumberRange.new(0.01),
			SpreadAngle = Vector2.new(0, 0),
			LightInfluence = 1,
			TimeScale = 0.9 + (i % 3) * 0.1,
		}, anchor)
	end
	if NatureKit.available() then
		for i = 1, 46 do
			local a = i / 46 * 2 * math.pi + rng:NextNumber(-0.05, 0.05)
			local r = lake.r - rng:NextNumber(3, 7)
			local x, z = lake.x + math.cos(a) * r, lake.z + math.sin(a) * r
			if groundTop(x, z, -4) == lake.bed and rng:NextNumber() < 0.75 then
				NatureKit.place(
					NatureKit.pick(NatureKit.REEDS, rng),
					yawed(Vector3.new(x, lake.bed, z)),
					f,
					rng:NextNumber(0.8, 1.3)
				)
			end
		end
	end
end

-- A path of pale stepping stones round the lake, from the landing to both feet of the rainbow.
local function path(layer: Instance)
	local f = folder("Path", layer)
	local lake = layout.lake
	local PAVER = { Color3.fromRGB(246, 238, 226), Color3.fromRGB(236, 228, 240), Color3.fromRGB(252, 246, 236) }
	for i = 0, 170 do
		local a = i / 170 * 2 * math.pi
		local r = lake.r + 13 + 4 * math.sin(a * 5)
		for side = -1, 1, 2 do
			local x = lake.x + math.cos(a) * (r + side * 1.8 + rng:NextNumber(-0.4, 0.4))
			local z = lake.z + math.sin(a) * (r + side * 1.8 + rng:NextNumber(-0.4, 0.4))
			-- Only on the open shore: the terrace's cliff stands in the water on the west side.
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
	end
	return f
end

-- Water off a lip: `dir` is the way it falls, `top` and `bottom` its heights.
local function waterfall(
	x: number,
	z: number,
	dir: Vector3,
	top: number,
	bottom: number,
	width: number,
	parent: Instance
)
	local face = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) + dir)
	local height = top - bottom
	local cf = CFrame.new(x, (top + bottom) / 2, z) * face.Rotation
	ghost({
		Name = "Waterfall",
		Size = Vector3.new(width, height, 0.8),
		CFrame = cf,
		Color = WATER,
		Transparency = 0.25,
		CastShadow = false,
		Parent = parent,
	})
	for i = -1, 1 do
		ghost({
			Name = "Streak",
			Size = Vector3.new(0.5, height, 0.9),
			CFrame = cf * CFrame.new(i * width * 0.3, 0, 0),
			Color = FOAM,
			Transparency = 0.45,
			CastShadow = false,
			Parent = parent,
		})
		ball(Vector3.new(x, top, z) + face.RightVector * i * width * 0.32, width * 0.36, FOAM, parent)
	end
	-- The stream that feeds it.
	ghost({
		Name = "Stream",
		Size = Vector3.new(width * 0.8, 0.15, 22),
		CFrame = CFrame.new(x, top + 0.12, z) * face.Rotation * CFrame.new(0, 0, 11),
		Color = WATER,
		Transparency = 0.3,
		CastShadow = false,
		Parent = parent,
	})
	kit.column(Vector3.new(x, top + 0.02, z) - dir * 26, 0.2, width * 1.5, WATER, parent, false).Transparency = 0.3
end

-- Where a ray from (x, z) along `dir` leaves a tier.
local function rimFrom(name: string, x: number, z: number, dir: Vector3): (number, number)
	local tier = { lobes = layout.islandLobes[name] }
	while kit.insideLobes(tier, x, z) do
		x += dir.X
		z += dir.Z
	end
	return x + dir.X * 0.6, z + dir.Z * 0.6
end

local function waterfalls(layer: Instance)
	local f = folder("Waterfalls", layer)
	local function from(name: string, x: number, z: number, dx: number, dz: number, bottom: number, width: number)
		local dir = Vector3.new(dx, 0, dz).Unit
		local rx, rz = rimFrom(name, x, z, dir)
		waterfall(rx, rz, dir, T[name], bottom, width, f)
	end
	from("Garden", -118, -363, 0.8, 0.6, T.Terrace, 10)
	from("Terrace", -118, -363, 0.8, 0.6, T.Shore, 14)
	from("Terrace", -150, -190, 1, -0.25, layout.lake.surface, 12)
	from("Shore", 178, -190, 1, -0.1, L - 90, 14)
	from("Shore", 60, -430, 0.35, -1, L - 90, 12)
end

-- The Cloud Loft -------------------------------------------------------------------------------------

local function loft(layer: Instance)
	local f = folder("Loft", layer)
	local lobes = layout.islandLobes.Loft
	for i, lobe in lobes do
		part({
			Name = "LoftFloor",
			Shape = Enum.PartType.Cylinder,
			-- (Each a hair lower than the last, so their tops don't flicker.)
			Size = Vector3.new(6, 2 * lobe[3], 2 * lobe[3]),
			CFrame = CFrame.new(lobe[1], T.Loft - 3 - i * 0.02, lobe[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Color = CLOUD,
			Parent = f,
		})
	end
	local tier = { lobes = lobes }
	local ledge = layout.zones[3].ledge
	local start = layout.rainbowSlide.points[1]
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
				or (Vector3.new(x, 0, z) - Vector3.new(start.X, 0, start.Z)).Magnitude < 13
			local d = rng:NextNumber(11, 16)
			ball(
				Vector3.new(x, T.Loft - (if open then d / 2 + 0.6 else d * 0.28), z),
				d,
				if k % 3 == 0 then CLOUD_SHADE else CLOUD,
				f
			).CastShadow =
				false
			local d2 = rng:NextNumber(14, 22)
			ball(Vector3.new(x - dx * 5, T.Loft - 11, z - dz * 5), d2, CLOUD_SHADE, f).CastShadow = false
		end
		-- The belly.
		for _ = 1, math.floor(lobe[3] / 4) do
			local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber()) * lobe[3] * 0.7
			local d = rng:NextNumber(18, 30)
			ball(
				Vector3.new(lobe[1] + math.cos(a) * r, T.Loft - 8 - d * 0.3, lobe[2] + math.sin(a) * r),
				d,
				CLOUD_SHADE,
				f
			).CastShadow =
				false
		end
	end
	return f
end

-- The rain loft: open rafters, the rainbow going up through the gap in the middle -----------------------

local function rainLoft(layer: Instance)
	local spec = layout.rainLoft
	local f = folder("RainLoft", layer)
	local arcZ = layout.arc.z
	local GAP = 20
	local halves = { { spec.from, arcZ + GAP }, { arcZ - GAP, spec.to } }
	local w, e = spec.x - spec.half, spec.x + spec.half
	local function slope(t: number, side: number): Vector3 -- t 0 at the eaves, 1 at the ridge
		return Vector3.new(spec.x + side * spec.half * (1 - t), spec.eaves + (spec.ridge - spec.eaves) * t, 0)
	end
	for h, span in halves do
		local z0, z1 = span[1], span[2]
		local frames = math.max(2, math.floor(math.abs(z1 - z0) / 24 + 0.5) + 1)
		for i = 0, frames - 1 do
			local z = z0 + (z1 - z0) * i / (frames - 1)
			local at = Vector3.new(0, 0, z)
			for _, side in { -1, 1 } do
				-- Each rafter runs a little past the ridge and the eaves.
				beam(slope(-0.12, side) + at, slope(1.05, side) + at, 3, f)
				local foot = slope(0, side) + at
				local top = groundTop(foot.X, z)
				if top then
					beam(Vector3.new(foot.X, top - 2, z), foot, 3.4, f, WOOD_DARK)
					local knee = foot - Vector3.new(0, 14, 0)
					beam(knee, slope(0.22, side) + at, 1.6, f, WOOD_DARK)
				end
			end
			beam(slope(0.55, -1) + at, slope(0.55, 1) + at, 2, f, WOOD_DARK)
		end
		local a, b = Vector3.new(0, 0, z0), Vector3.new(0, 0, z1)
		local over = (b - a).Unit * 4
		beam(slope(1, 1) + a - over, slope(1, 1) + b + over, 3, f, WOOD_DARK)
		for _, side in { -1, 1 } do
			for _, t in { 0, 0.33, 0.66 } do
				beam(slope(t, side) + a - over, slope(t, side) + b + over, 1.8, f)
			end
		end
		-- Ribbons, just dyed, hung along the purlins to dry.
		for s, t in { 0.33, 0.66 } do
			for _, side in { -1, 1 } do
				local line = model("DryingLine", f)
				local p, q = slope(t, side) + a, slope(t, side) + b
				local n = math.floor((q - p).Magnitude / 6)
				for i = 1, n - 1 do
					local length = 9 + ((i * 5 + s * 3 + h) % 4) * 3
					ghost({
						Name = "Cloth",
						Size = Vector3.new(2.6, length, 0.15),
						CFrame = CFrame.new(p:Lerp(q, i / n) - Vector3.new(0, length / 2 + 0.8, 0))
							* CFrame.Angles(0, math.rad(90), 0),
						Color = RAINBOW[(i + s + h) % 7 + 1],
						CastShadow = false,
						Parent = line,
					})
				end
			end
		end
	end
	-- Where the roof is open: clouds gathered round the rainbow.
	for _, side in { w, e } do
		for _, dz in { -GAP, GAP } do
			puffs(Vector3.new(side, spec.eaves + 4, arcZ + dz), 16, f)
		end
	end
	return f
end

-- The great prism in the loft, turning slowly, its light fanned out over the lake.
local function greatPrism(layer: Instance)
	local at = Vector3.new(layout.prism.x, layout.prism.y + 30, layout.prism.z)
	local f = folder("GreatPrism", layer)
	local spec = layout.rainLoft
	rope(Vector3.new(at.X, at.Y + 9, at.Z), Vector3.new(at.X, spec.ridge - 20, at.Z), f, ROPE)
	local m = model("Prism", f)
	-- A cube stood on its corner, and a bright one inside it.
	local corner = CFrame.Angles(math.atan(math.sqrt(2)), 0, 0) * CFrame.Angles(0, 0, math.rad(45))
	local glass = ghost({
		Name = "Glass",
		Size = Vector3.one * 9,
		CFrame = CFrame.new(at) * corner,
		Color = Color3.fromRGB(221, 244, 255),
		Transparency = 0.35,
		Reflectance = 0.15,
		Parent = m,
	})
	ghost({
		Name = "Heart",
		Size = Vector3.one * 5,
		CFrame = glass.CFrame,
		Color = Color3.fromRGB(201, 190, 247),
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		Parent = m,
	})
	m.PrimaryPart = glass
	-- Spinners turns a Spin model about its pivot's look axis: straight up.
	glass.PivotOffset = glass.CFrame:ToObjectSpace(CFrame.new(at) * CFrame.Angles(math.rad(90), 0, 0))
	m:SetAttribute("SpinSpeed", 14)
	CollectionService:AddTag(m, "Spin")
	-- White light in, seven colours out.
	beam(at + Vector3.new(-46, 34, 0), at, 0.8, f, Color3.new(1, 1, 1)).Material = Enum.Material.Neon
	for i, color in RAINBOW do
		local dir = Vector3.new(1, -0.1 - i * 0.045, -0.25 + i * 0.06).Unit
		local ray = beam(at + dir * 5, at + dir * 42, 0.9, f, color)
		ray.Material = Enum.Material.Neon
		ray.Transparency = 0.62
		ray.CastShadow = false
	end
	for _, d in f:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Beam" then
			d.CastShadow = false
			d.Transparency = math.max(d.Transparency, 0.45)
		end
	end
	return f
end

-- The course's pads ------------------------------------------------------------------------------------

-- A kit piece sized to a pad: width and height at scale 1.
local PIECES = {
	vat = { name = "DyeVat", width = 3.2, height = 2.0 },
	spool = { name = "Spool", width = 3.0, height = 2.0 },
	bucket = { name = "Bucket", width = 2.85, height = 1.93 },
	cushion = { name = "Cushion", width = 3.5, height = 1.08 },
	crown = { name = "Cushion", width = 3.5, height = 1.08 },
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
	local loftSpec = layout.rainLoft
	local hasKit = ServerStorage:FindFirstChild("RaftersKit") ~= nil
	local dyes = { 1, 5, 4, 7, 2, 6, 3 }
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
					-- Each vat its own dye (the kit's is pink).
					if pad.look == "vat" then
						for _, p in m:GetDescendants() do
							if p:IsA("BasePart") and string.find(p.Name, "F08FB0") then
								p.Color = RAINBOW[dyes[k % 7 + 1]]
							end
						end
					end
				end
			elseif pad.look == "plank" or pad.look == "rafter" then
				base.Color = if k % 2 == 0 then WOOD else Color3.fromRGB(226, 192, 154)
			elseif pad.color == "deck" then
				deck(pad, f)
				base.Color = WOOD_DARK
			end

			-- What holds it up.
			if pad.prism or pad.look == "cushion" or pad.look == "crown" then
				-- Light and cloud hold themselves up.
				if pad.prism then
					local alongX = pad.sx > pad.sz
					local half = if alongX then Vector3.new(pad.sx / 2, 0, 0) else Vector3.new(0, 0, pad.sz / 2)
					for _, s in { -1, 1 } do
						place("Crystals", CFrame.new(at + half * s - Vector3.new(0, 2.4, 0)), 0.8, f)
					end
				end
			elseif zone.name == "Loop" then
				local floor = groundTop(pad.x, pad.z)
				if floor and pad.top - under - floor > 1 then
					local dx, dz = pad.sx / 2 - 1.2, pad.sz / 2 - 1.2
					local low, high = floor - 1, pad.top - under
					for _, c in { { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
						local foot = Vector3.new(pad.x + c[1] * dx * 1.15, low, pad.z + c[2] * dz * 1.15)
						beam(foot, Vector3.new(pad.x + c[1] * dx, high, pad.z + c[2] * dz), 0.9, f, WOOD_DARK)
					end
					if high - low > 10 then
						local mid = (high + low) / 2
						for _, s in { -1, 1 } do
							local z = pad.z + s * dz * 1.08
							beam(
								Vector3.new(pad.x - dx * 1.08, mid - 4, z),
								Vector3.new(pad.x + dx * 1.08, mid + 4, z),
								0.6,
								f
							)
						end
					end
				end
			elseif pad.top < loftSpec.eaves + 12 then
				-- Hung from the loft's roof.
				local reach = 1 - math.abs(pad.x - loftSpec.x) / loftSpec.half
				local roof = loftSpec.eaves + (loftSpec.ridge - loftSpec.eaves) * math.clamp(reach, 0, 1)
				if pad.look ~= nil or pad.color == "deck" then
					for _, s in { -1, 1 } do
						local x = pad.x + s * (pad.sx / 2 - 0.3)
						-- Out of the way of anyone landing: at the middle of each side edge.
						rope(Vector3.new(x, pad.top, pad.z), Vector3.new(pad.x, roof, pad.z), f, ROPE)
					end
				end
			end
		end
	end
	for _, pad in { layout.landing, layout.deck } do
		deck(pad, f)
		course[pad.name].Color = WOOD_DARK
	end
	return f
end

-- Scenery ----------------------------------------------------------------------------------------------

local function scenery(layer: Instance)
	if not ServerStorage:FindFirstChild("RaftersKit") then
		warn("[RafterBuilder] no ServerStorage.RaftersKit: no scenery")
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

	-- Drop huts: a hamlet on the east shore, two at the dye works, one far north.
	local HUT_ROOFS = {
		Color3.fromRGB(127, 195, 224),
		Color3.fromRGB(240, 156, 176),
		Color3.fromRGB(157, 146, 230),
		Color3.fromRGB(126, 206, 178),
	}
	for i, h in
		{
			{ "Shore", 176, -165, 3.6 },
			{ "Shore", 205, -190, 3 },
			{ "Shore", 160, -140, 3 },
			{ "Shore", 196, -138, 3.4 },
			{ "Shore", -112, -22, 3.4 },
			{ "Shore", -140, -34, 3 },
			{ "Shore", 40, -470, 3.6 },
			{ "Shore", 92, -478, 3 },
			{ "Terrace", -215, -170, 3 },
			{ "Garden", -255, -330, 3 },
		}
	do
		near(h[1], h[2], h[3], 2.2 * h[4], function(p)
			local lakeward = Vector3.new(layout.lake.x, p.Y, layout.lake.z)
			local m = place("DropHut", CFrame.lookAt(p, lakeward), h[4], f, { 2.4, 1.5 })
			if m then
				local roof = HUT_ROOFS[i % 4 + 1]
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and string.find(d.Name, "7FC3E0") then
						d.Color = roof
					elseif d:IsA("BasePart") and string.find(d.Name, "9AD3EA") then
						d.Color = roof:Lerp(Color3.new(1, 1, 1), 0.22)
					end
				end
				m.Name = "DropHut"
			end
		end)
	end

	-- Dye works: vats and spools on the ground below the Loop.
	for i, v in { { -60, -78 }, { -85, -85 }, { -105, -98 }, { -140, -95 }, { -48, -20 }, { -128, -8 } } do
		near("Shore", v[1], v[2], 5, function(p)
			local m = place(if i % 3 == 0 then "Spool" else "DyeVat", yawed(p), 2.2, f, { 3, 2 })
			if m then
				for _, d in m:GetDescendants() do
					if i % 3 ~= 0 and d:IsA("BasePart") and string.find(d.Name, "F08FB0") then
						d.Color = RAINBOW[(i * 3) % 7 + 1]
					end
				end
			end
		end)
	end

	-- Crystals in the prism garden, umbrella trees, lamps.
	scatter("Garden", 16, 4, function(p)
		place("Crystals", yawed(p), rng:NextNumber(1.6, 3.6), f, { 1.6, 2 })
	end)
	local CANOPIES = {
		{ Color3.fromRGB(185, 167, 238), Color3.fromRGB(247, 241, 255) },
		{ Color3.fromRGB(240, 156, 186), Color3.fromRGB(255, 244, 240) },
		{ Color3.fromRGB(134, 208, 224), Color3.fromRGB(240, 252, 255) },
		{ Color3.fromRGB(140, 214, 178), Color3.fromRGB(244, 255, 246) },
	}
	local function umbrella(p: Vector3)
		local m = place("UmbrellaTree", yawed(p), rng:NextNumber(3.4, 5.6), f, { 0.5, 3 })
		if m then
			local c = CANOPIES[rng:NextInteger(1, 4)]
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "B9A7EE") then
					d.Color = c[1]
				end
			end
		end
	end
	scatter("Shore", 46, 8, umbrella)
	scatter("Terrace", 10, 7, umbrella)
	scatter("Garden", 12, 7, umbrella)
	scatter("Shore", 16, 3, function(p)
		place("DripLamp", yawed(p), 2.4, f, { 0.3, 3.4 })
	end)
	scatter("Garden", 5, 3, function(p)
		place("DripLamp", yawed(p), 2.4, f, { 0.3, 3.4 })
	end)

	-- Shallow puddles, still there from the rain.
	scatter("Shore", 26, 5, function(p)
		local d = rng:NextNumber(5, 9)
		local puddle = kit.column(p + Vector3.new(0, 0.03, 0), 0.08, d, WATER, f, false)
		puddle.Name = "RainPool"
		puddle.Transparency = 0.35
		puddle.Reflectance = 0.2
		puddle.CastShadow = false
	end)
	if NatureKit.available() then
		local lavender = { "Nat_TulipClump_Lavender", "Nat_TulipClump_Pink", "Nat_DaisyClump_A", "Nat_DaisyClump_B" }
		for tier, n in { Shore = 90, Terrace = 20, Garden = 34 } do
			scatter(tier, n, 1.6, function(p)
				NatureKit.place(NatureKit.pick(lavender, rng), yawed(p), f, rng:NextNumber(1, 1.5))
			end)
		end
	end

	-- On the Cloud Loft: cushions, lamps and spools round the edge.
	local function loftSpot(x: number, z: number, piece: string, scale: number)
		for _, c in layout.keepClear do
			if (x - c[1]) ^ 2 + (z - c[2]) ^ 2 < (c[3] + 3) ^ 2 then
				return
			end
		end
		place(piece, yawed(Vector3.new(x, T.Loft, z)), scale, f)
	end
	for _, s in
		{
			{ -20, -262, "DripLamp", 2.4 },
			{ 20, -262, "DripLamp", 2.4 },
			{ 66, -318, "Spool", 2.4 },
			{ -66, -312, "Spool", 2 },
			{ 28, -300, "Cushion", 2 },
			{ -14, -312, "Cushion", 2.4 },
			{ 26, -345, "DripLamp", 2.4 },
			{ -26, -345, "UmbrellaTree", 3.6 },
			{ 58, -280, "UmbrellaTree", 3.4 },
			{ -44, -272, "UmbrellaTree", 3 },
		}
	do
		loftSpot(s[1], s[2], s[3], s[4])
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
			Vector3.new(-40 + math.cos(a) * r, y - d * 0.36, -290 + math.sin(a) * r),
			d,
			if i % 3 == 0 then CLOUD_SHADE else CLOUD,
			f
		).CastShadow =
			false
	end
	return f
end

-- Ribbon lines, rain clouds, and the cloud pots at the rainbow's feet.
local function sky(layer: Instance)
	local f = folder("Sky", layer)
	local arc = layout.arc
	for _, side in { -1, 1 } do
		local x = arc.x + side * (arc.a - arc.band * arc.bands / 2)
		local y = groundTop(x, arc.z) or L
		if side == 1 then
			for i = 1, 5 do
				local a = i * 1.26
				puffs(Vector3.new(x + math.cos(a) * 15, y + 2, arc.z + math.sin(a) * 9), 13, f, nil, 4)
			end
		end
	end
	-- Cloud along both edges of the crown, so it reads as a path.
	local span = arc.walkTo - arc.walkFrom
	for i = 0, 16 do
		local x = arc.walkFrom + span * i / 16
		local u = (x - arc.x) / arc.a
		local y = L + arc.h * math.sqrt(1 - u * u)
		for _, side in { -1, 1 } do
			local d = rng:NextNumber(3, 4.6)
			-- (Open where the loft's ledge and the last jump come in.)
			if not (side == -1 and x > -12) and i > 1 then
				ball(Vector3.new(x, y - 0.6, arc.z + side * (arc.depth / 2 + 0.6)), d, CLOUD, f).CastShadow = false
			end
		end
	end
	for i, c in
		{
			{ -70, 150, -330, 40 },
			{ 95, 135, -330, 34 },
			{ 40, 175, -120, 36 },
			{ -250, 215, -300, 40 },
			{ 190, 160, -90, 30 },
		}
	do
		local at = Vector3.new(c[1], L + c[2], c[3])
		local m = folder("RainCloud" .. i, f)
		puffs(at, c[4], m, RAIN_CLOUD, 5)
		puffs(at + Vector3.new(0, c[4] * 0.14, 0), c[4] * 0.8, m, CLOUD_SHADE, 4)
		local source = ghost({
			Name = "Rain",
			Size = Vector3.new(c[4] * 0.7, 1, c[4] * 0.5),
			Position = at - Vector3.new(0, c[4] * 0.2, 0),
			Transparency = 1,
			Parent = m,
		})
		particles({
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(214, 238, 255)),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NumberSequence.new(0.5),
			Squash = NumberSequence.new(2.4),
			Transparency = NumberSequence.new(0.35, 0.6),
			EmissionDirection = Enum.NormalId.Bottom,
			SpreadAngle = Vector2.new(1, 1),
			Speed = NumberRange.new(60, 70),
			Lifetime = NumberRange.new(2),
			Rate = 40,
			LightInfluence = 0.6,
		}, source)
	end
	-- Washing lines of ribbon across the drying meadow on the east shore.
	for i, l in { { 118, -96, 158, -86 }, { 122, -112, 166, -104 } } do
		local a, b = Vector3.new(l[1], L, l[2]), Vector3.new(l[3], L, l[4])
		local m = model("DryingLine", f)
		for _, p in { a, b } do
			beam(p, p + Vector3.new(0, 10, 0), 0.9, m, WOOD_DARK)
		end
		local ta, tb = a + Vector3.new(0, 9.5, 0), b + Vector3.new(0, 9.5, 0)
		rope(ta, tb, m, ROPE)
		local n = math.floor((tb - ta).Magnitude / 3.4)
		for j = 1, n - 1 do
			local long = 4 + (j * 3 + i) % 3
			ghost({
				Name = "Cloth",
				Size = Vector3.new(2.2, long, 0.12),
				CFrame = CFrame.lookAt(Vector3.zero, (tb - ta):Cross(Vector3.yAxis)).Rotation
					+ ta:Lerp(tb, j / n)
					- Vector3.new(0, long / 2 + 0.2, 0),
				Color = RAINBOW[(j + i) % 7 + 1],
				CastShadow = false,
				Parent = m,
			})
		end
	end
	return f
end

-- Everything -------------------------------------------------------------------------------------------

function RafterBuilder.build()
	kit.seed(20261222)
	rng = Random.new(20261222)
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
	water(layer)
	path(layer)
	waterfalls(layer)
	loft(layer)
	rainLoft(layer)
	greatPrism(layer)
	dressCourse(layer)
	scenery(layer)
	sky(layer)
	cloudSea(layer)
	SurveyFixes.run(3)
	return layer
end

function RafterBuilder.buildAll()
	local GrayboxBuilder = require(script.Parent.GrayboxBuilder)
	GrayboxBuilder.buildSkySprings()
	GrayboxBuilder.buildLayer(3)
	return RafterBuilder.build()
end

return RafterBuilder
