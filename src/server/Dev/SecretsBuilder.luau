--[[
	SecretsBuilder: builds SecretsConfig's lighthouses, song stones, finds and hoop dashes into
	Workspace.Secrets.Layer<n>, and the explorer's board on the plaza (docs/secrets.md). Studio-only
	developer tool. Its folder is its own, so rebuilding a floor leaves it alone; run it again after:

	    print(require(game.ServerScriptService.Server.Dev.SecretsBuilder).build(1)) -- to (4)
	    require(game.ServerScriptService.Server.Dev.SecretsBuilder).buildBoard()

	build() returns what it couldn't place, then where everything went. Tags, for the services and the
	client: Lighthouse (the lamp), SongStones, HiddenFind and HoopDash (models), ExplorerBoard (a part).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local GroundFinder = require(script.Parent.GroundFinder)

local SecretsBuilder = {}

local CREAM = Color3.fromRGB(255, 246, 226)
local GOLD = Color3.fromRGB(255, 205, 70)
local WOOD = Color3.fromRGB(150, 108, 74)
local DARK = Color3.fromRGB(74, 62, 72)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder on its end

-- Each lighthouse: `stripe` its colour, and the climb round it. Pads are round, `r` across the radius,
-- their middles `ring` studs from the tower's. `gap` (edge to edge) and `rise` are inside ObbyKit's
-- Safe (floor 1), Standard (2) and Double (3 and 4) bands. Every `puff`th pad is a cloud that gives way.
-- `deck` is the last hop up when `rise` would put the deck's rim in the way of someone jumping under it.
local TOWERS = {
	{ stripe = Color3.fromRGB(240, 120, 104), pads = 12, r = 2.8, ring = 9.5, gap = 4, rise = 3.4 },
	{
		stripe = Color3.fromRGB(86, 150, 214),
		pads = 16,
		r = 2.6,
		ring = 9.5,
		gap = 5.2,
		rise = 2.5,
		puff = 4,
		deck = 1.5,
	},
	{ stripe = Color3.fromRGB(150, 112, 206), pads = 8, r = 2.8, ring = 10, gap = 7.5, rise = 6.5, puff = 3 },
	{ stripe = Color3.fromRGB(64, 158, 150), pads = 9, r = 2.6, ring = 10, gap = 8.5, rise = 7, puff = 3 },
}
local TOWER_CLEAR = 14 -- radius of open ground a lighthouse needs
local TOWER_TALL = 95 -- and of open sky over it
local CLOUD_CLEAR = 9 -- how far a dash stays from a bounce cloud's edge
local STONE_COLORS = {
	Color3.fromRGB(244, 112, 95),
	Color3.fromRGB(255, 196, 60),
	Color3.fromRGB(92, 196, 120),
	Color3.fromRGB(86, 160, 240),
	Color3.fromRGB(176, 120, 228),
}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

-- An upright cylinder standing on `base`.
local function drum(name: string, base: Vector3, radius: number, height: number, color: Color3, parent: Instance): Part
	return part({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * UPRIGHT,
		Color = color,
		Parent = parent,
	})
end

local function ball(name: string, at: Vector3, size: number, color: Color3, parent: Instance): Part
	return part({
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size,
		Position = at,
		Color = color,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- An ellipsoid.
local function blob(name: string, cframe: CFrame, size: Vector3, color: Color3, parent: Instance): Part
	local p = part({
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = color,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- `nearer` brings it that far toward whoever looks, out of what it stands in.
local function sign(parent: BasePart, text: string, up: number, nearer: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(190, 36)
	gui.StudsOffset = Vector3.new(0, up, nearer or 0)
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = parent
end

-- Floor 1's grass blades are taller than a stone or a pad: repaints the grass voxels round `at` the way
-- MapTidy does under a path. (No other floor's ground has blades.)
local function bareGround(at: Vector3, radius: number)
	local terrain = Workspace.Terrain
	local x0, z0 = math.floor((at.X - radius) / 4), math.floor((at.Z - radius) / 4)
	for x = x0, math.floor((at.X + radius) / 4) do
		for z = z0, math.floor((at.Z + radius) / 4) do
			local middle = Vector3.new((x + 0.5) * 4 - at.X, 0, (z + 0.5) * 4 - at.Z)
			if middle.Magnitude <= radius then
				local y = math.floor(at.Y / 4) * 4
				local low, high = Vector3.new(x * 4, y - 8, z * 4), Vector3.new(x * 4 + 4, y + 8, z * 4 + 4)
				terrain:ReplaceMaterial(Region3.new(low, high), 4, Enum.Material.Grass, Enum.Material.Pavement)
			end
		end
	end
end

local function model(name: string, layer: number, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Layer", layer)
	m.Parent = parent
	return m
end

-- A lighthouse on `ground`: round steps up the outside to an open lamp room. `turn` is where the door
-- faces, radians.
local function lighthouse(floor: SecretsConfig.Floor, ground: Vector3, turn: number, parent: Instance)
	local spec = TOWERS[floor.layer]
	local m = model("Lighthouse", floor.layer, parent)
	-- Seen from across the floor, lit or not.
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local foot = drum("Foot", ground - Vector3.new(0, 4, 0), 5.6, 5, DARK, m)
	foot.Material = Enum.Material.Slate
	local base = ground + Vector3.new(0, 1, 0)

	-- The climb.
	local turnEach = 2 * math.asin((spec.gap + spec.r * 2) / (2 * spec.ring))
	local firstTurn = turn + 0.9 -- clear of the door
	local top = base.Y
	for i = 1, spec.pads do
		local a = firstTurn + (i - 1) * turnEach
		top = base.Y + i * spec.rise
		local middle = Vector3.new(base.X + math.cos(a) * spec.ring, top - 0.9, base.Z + math.sin(a) * spec.ring)
		if spec.puff and i % spec.puff == 0 then
			local pad = drum("PuffStep" .. i, middle, spec.r, 0.9, Color3.fromRGB(255, 196, 220), m)
			for k = 1, 6 do
				local e = k / 6 * 2 * math.pi
				local rim = middle + Vector3.new(math.cos(e) * spec.r * 0.85, 0.1, math.sin(e) * spec.r * 0.85)
				ball("Puff", rim, 1.9, Color3.fromRGB(255, 226, 238), pad)
			end
			CollectionService:AddTag(pad, "PuffStone")
		else
			local pad = drum("Step" .. i, middle, spec.r, 0.9, CREAM, m)
			drum("StepBand" .. i, middle - Vector3.new(0, 0.5, 0), spec.r * 0.8, 0.5, spec.stripe, m).CanCollide = false
			pad.CastShadow = true
		end
	end

	-- The tower, in six bands that taper up to the lamp room.
	local deck = top + (spec.deck or spec.rise)
	local bands = 6
	local bandHeight = (deck - 0.8 - base.Y) / bands
	for i = 1, bands do
		local radius = 4.4 - (i - 1) * 0.28
		drum(
			"Band" .. i,
			base + Vector3.new(0, (i - 1) * bandHeight, 0),
			radius,
			bandHeight,
			if i % 2 == 1 then CREAM else spec.stripe,
			m
		).CastShadow =
			true
	end
	local door = CFrame.new(base) * CFrame.Angles(0, -turn + math.pi / 2, 0)
	part({
		Name = "Door",
		Size = Vector3.new(2.6, 4.4, 1),
		CFrame = door * CFrame.new(0, 2.2, 4.1),
		Color = WOOD,
		CanCollide = false,
		Parent = m,
	})

	-- The lamp room.
	local floorAt = Vector3.new(base.X, deck - 0.8, base.Z)
	drum("Deck", floorAt, 6, 0.8, spec.stripe, m).CastShadow = true
	local lampBase = Vector3.new(base.X, deck, base.Z)
	drum("LampStand", lampBase, 1.3, 1.6, DARK, m)
	local lamp = ball("Lamp", lampBase + Vector3.new(0, 3.2, 0), 3, Color3.fromRGB(150, 150, 160), m)
	local lastTurn = firstTurn + (spec.pads - 1) * turnEach
	for i = 0, 3 do
		-- Posts either side of where you jump on, never in the way.
		local a = lastTurn + math.pi / 4 + i * math.pi / 2
		drum("Post", lampBase + Vector3.new(math.cos(a) * 5.3, 0, math.sin(a) * 5.3), 0.3, 9, CREAM, m)
	end
	for i = 0, 4 do
		drum(
			"Roof",
			lampBase + Vector3.new(0, 9 + i * 1.1, 0),
			6.4 - i * 1.4,
			1.1,
			if i % 2 == 0 then spec.stripe else CREAM,
			m
		)
	end
	ball("Finial", lampBase + Vector3.new(0, 15, 0), 1.2, GOLD, m)

	lamp:SetAttribute("SecretId", SecretsConfig.id(floor.layer, "Light"))
	lamp:SetAttribute("Layer", floor.layer)
	sign(foot, floor.light.title, 8, 13.5) -- out past the steps
	m.PrimaryPart = foot
	CollectionService:AddTag(lamp, "Lighthouse")

	-- A carried critter may come up.
	local zone = part({
		Name = "RouteZone",
		Size = Vector3.new(34, deck + 20 - ground.Y, 34),
		Position = Vector3.new(ground.X, (ground.Y - 4 + deck + 16) / 2, ground.Z),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = m,
	})
	zone:SetAttribute("Layer", floor.layer)
	CollectionService:AddTag(zone, "RouteZone")
end

-- Song stones: a ring of coloured stones round a bell. Children "Stone1"... in tune order numbers.
local function songStones(floor: SecretsConfig.Floor, ground: Vector3, parent: Instance)
	local m = model("SongStones", floor.layer, parent)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("SecretId", SecretsConfig.id(floor.layer, "Song"))
	bareGround(ground, 14)
	local post = drum("Post", ground - Vector3.new(0, 1, 0), 0.45, 5.4, WOOD, m)
	blob("Bell", CFrame.new(ground + Vector3.new(0, 4.6, 0)), Vector3.new(2.2, 2.4, 2.2), GOLD, m)
	drum("BellLip", ground + Vector3.new(0, 3.5, 0), 1.4, 0.4, GOLD, m).CanCollide = false
	for i = 1, floor.song.stones do
		local a = (i - 1) / floor.song.stones * 2 * math.pi
		local x, z = ground.X + math.cos(a) * 8, ground.Z + math.sin(a) * 8
		local under = GroundFinder.groundAt(x, z, ground.Y, 4) or Vector3.new(x, ground.Y, z)
		drum("Rim" .. i, under - Vector3.new(0, 1, 0), 3, 1.15, CREAM, m)
		local stone = drum("Stone" .. i, under - Vector3.new(0, 1, 0), 2.5, 1.35, STONE_COLORS[i], m)
		stone:SetAttribute("Stone", i)
	end
	m.PrimaryPart = post
	CollectionService:AddTag(m, "SongStones")
end

local FINDS: { [string]: (CFrame, Model) -> () } = {}

function FINDS.Duck(at: CFrame, m: Model)
	local yellow, orange = Color3.fromRGB(255, 214, 64), Color3.fromRGB(246, 140, 50)
	blob("Body", at * CFrame.new(0, 1.1, 0), Vector3.new(2.6, 2.1, 3.4), yellow, m)
	blob(
		"Tail",
		at * CFrame.new(0, 1.8, 1.6) * CFrame.Angles(math.rad(-35), 0, 0),
		Vector3.new(1.1, 0.7, 1.4),
		yellow,
		m
	)
	blob("Head", at * CFrame.new(0, 2.8, -0.9), Vector3.new(1.8, 1.7, 1.8), yellow, m)
	blob("Bill", at * CFrame.new(0, 2.6, -1.9), Vector3.new(1, 0.4, 0.9), orange, m)
	for _, side in { -1, 1 } do
		blob(
			"Wing",
			at * CFrame.new(1.25 * side, 1.3, 0.2),
			Vector3.new(0.5, 1.1, 1.8),
			Color3.fromRGB(246, 196, 44),
			m
		)
		blob("Eye", at * CFrame.new(0.55 * side, 3.1, -1.6), Vector3.new(0.26, 0.34, 0.2), DARK, m)
	end
end

function FINDS.Plane(at: CFrame, m: Model)
	local paper, fold = Color3.fromRGB(252, 252, 255), Color3.fromRGB(214, 224, 238)
	-- Nose down in the grass.
	local body = at * CFrame.new(0, 1.7, 0) * CFrame.Angles(math.rad(-28), 0, 0)
	for _, side in { -1, 1 } do
		local wing = Instance.new("WedgePart")
		wing.Name = "Wing"
		wing.Anchored, wing.CanCollide, wing.CanQuery, wing.CanTouch = true, false, false, false
		wing.CastShadow = false
		wing.Material = Enum.Material.SmoothPlastic
		wing.Color = paper
		-- A wedge on its side: its slope is the wing's leading edge.
		wing.Size = Vector3.new(0.12, 2, 4.4)
		wing.CFrame = body * CFrame.new(1 * side, 0.25, 0) * CFrame.Angles(0, 0, math.rad(-90 * side + 8 * side))
		wing.Parent = m
	end
	part({
		Name = "Keel",
		Size = Vector3.new(0.14, 0.9, 3.6),
		CFrame = body * CFrame.new(0, -0.2, 0.4),
		Color = fold,
		CanCollide = false,
		CanQuery = false,
		Parent = m,
	})
end

function FINDS.Sock(at: CFrame, m: Model)
	local colors = { Color3.fromRGB(244, 112, 95), CREAM, Color3.fromRGB(86, 160, 240) }
	blob("Foot", at * CFrame.new(0, 0.6, -0.7), Vector3.new(1.3, 1.2, 2.8), colors[1], m)
	for i = 0, 4 do
		local band = drum("Leg", (at * CFrame.new(0, 0.7 + i * 0.6, 0.3)).Position, 0.62, 0.6, colors[i % 3 + 1], m)
		band.CanCollide = false
	end
	drum("Cuff", (at * CFrame.new(0, 3.6, 0.3)).Position, 0.75, 0.5, CREAM, m).CanCollide = false
end

function FINDS.Teacup(at: CFrame, m: Model)
	local china = Color3.fromRGB(250, 250, 252)
	local base = at.Position
	drum("Saucer", base, 1.9, 0.25, china, m).CanCollide = false
	drum("CupLow", base + Vector3.new(0, 0.25, 0), 0.9, 0.6, china, m).CanCollide = false
	drum("Cup", base + Vector3.new(0, 0.8, 0), 1.3, 1.2, china, m).CanCollide = false
	drum("Band", base + Vector3.new(0, 1.3, 0), 1.34, 0.25, Color3.fromRGB(64, 158, 150), m).CanCollide = false
	blob("Handle", at * CFrame.new(1.5, 1.4, 0), Vector3.new(0.9, 1, 0.3), china, m)
	for i = 1, 5 do
		local a = i / 5 * 2 * math.pi
		ball(
			"Storm",
			base + Vector3.new(math.cos(a) * 0.6, 2.5 + (i % 2) * 0.3, math.sin(a) * 0.6),
			1.2,
			Color3.fromRGB(104, 104, 134),
			m
		)
	end
	for i, step in { { 0, 2.2, 14 }, { 0.12, 1.7, -22 } } do
		part({
			Name = "Bolt" .. i,
			Size = Vector3.new(0.16, 0.7, 0.16),
			CFrame = at * CFrame.new(step[1], step[2] + 1.5, -1) * CFrame.Angles(0, 0, math.rad(step[3])),
			Color = GOLD,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
	end
end

local function hiddenFind(floor: SecretsConfig.Floor, ground: Vector3, parent: Instance)
	local m = model("Find", floor.layer, parent)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("SecretId", SecretsConfig.id(floor.layer, "Find"))
	local turn = floor.layer * 1.3
	FINDS[floor.find.kind](CFrame.new(ground) * CFrame.Angles(0, turn, 0), m)
	local core = part({
		Name = "Core",
		Size = Vector3.one,
		Position = ground + Vector3.new(0, 1.5, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = m,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = floor.find.prompt
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = core
	m.PrimaryPart = core
	CollectionService:AddTag(m, "HiddenFind")
end

-- A hoop dash: a start pad and, along `route`, an invisible marker per hoop, facing the way you run (the
-- client draws the hoops while you race). Returns how many hoops and how long the route is.
local function hoopDash(floor: SecretsConfig.Floor, route: { Vector3 }, parent: Instance): (number, number)
	local cfg = SecretsConfig.Dash
	local m = model("HoopDash", floor.layer, parent)
	-- Small, and the whole route must be there when a run starts.
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local start = route[1]
	bareGround(start, 8)
	local pad = drum("StartPad", start - Vector3.new(0, 1, 0), cfg.PadRadius, 1.2, GOLD, m)
	drum("StartMiddle", start - Vector3.new(0, 1, 0), cfg.PadRadius - 1, 1.3, CREAM, m)
	for _, side in { -1, 1 } do
		local ahead = ((route[math.min(4, #route)] - start) * Vector3.new(1, 0, 1)).Unit
		local at = start + ahead:Cross(Vector3.yAxis) * side * (cfg.PadRadius + 0.8)
		drum("Post", at - Vector3.new(0, 1, 0), 0.3, 7, WOOD, m)
		part({
			Name = "Flag",
			Size = Vector3.new(0.12, 1.6, 2.4),
			CFrame = CFrame.lookAlong(at + Vector3.new(0, 5, 0) + ahead * 1.3, ahead),
			Color = if side == 1 then Color3.fromRGB(240, 120, 104) else Color3.fromRGB(86, 150, 214),
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
	end
	sign(pad, floor.dash.title, 8)

	local length = 0
	for i = 2, #route do
		length += (route[i] - route[i - 1]).Magnitude
	end
	local count = math.max(3, math.floor(length / cfg.Spacing + 0.5))
	local every = length / count
	local walked, n = 0, 0
	for i = 2, #route do
		local a, b = route[i - 1], route[i]
		local leg = (b - a).Magnitude
		while leg > 0 and n < count and (n + 1) * every <= walked + leg + 0.01 do
			n += 1
			local at = a:Lerp(b, math.clamp((n * every - walked) / leg, 0, 1)) + Vector3.new(0, 3.4, 0)
			-- Square to the route round it, not to one 4-stud step of it.
			local ahead = (route[math.min(i + 2, #route)] - route[math.max(i - 3, 1)]) * Vector3.new(1, 0, 1)
			part({
				Name = string.format("Hoop%02d", n),
				Size = Vector3.one,
				CFrame = CFrame.lookAlong(at, ahead.Unit),
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				Parent = m,
			})
		end
		walked += leg
	end
	-- Sprinting from the floor it unlocks on.
	local sprint = Config.Abilities.Sprint
	local speed = if floor.layer >= sprint.UnlockLayer then sprint.Speed else 16
	for name, pace in cfg.Pace do
		m:SetAttribute(name, math.ceil(length / speed * pace * 2) / 2)
	end
	m:SetAttribute("DashId", "L" .. floor.layer)
	m:SetAttribute("Title", floor.dash.title)
	m:SetAttribute("Hoops", n)
	m.PrimaryPart = pad
	CollectionService:AddTag(m, "HoopDash")
	return n, length
end

local function freshFolder(name: string): Folder
	local root = Workspace:FindFirstChild("Secrets")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Secrets"
		root.Parent = Workspace
	end
	local old = (root :: Instance):FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = root
	return folder
end

-- Builds one floor. Returns the problems, and a line on where each thing went.
function SecretsBuilder.build(layer: number): ({ string }, { string })
	local floor = SecretsConfig.floor(layer)
	assert(floor, "no secrets for layer " .. layer)
	local origin = if floor.island then (Layouts :: any)["Layer" .. layer].islandCenters[floor.island] else Vector3.zero
	local top = origin.Y + floor.top
	local out = freshFolder("Layer" .. layer)
	GroundFinder.ignore({ Workspace:FindFirstChild("Secrets") :: Instance })

	local problems: { string }, report: { string } = {}, {}
	local avoid: { { at: Vector3, gap: number } } = {}
	-- `gap` is on top of the thing's own radius.
	local function keepOff(tag: string, gap: number)
		for _, thing in CollectionService:GetTagged(tag) do
			local at = if thing:IsA("BasePart") then thing.Position else nil
			if at and thing:IsDescendantOf(Workspace) and math.abs(at.Y - top) < 420 then
				table.insert(avoid, { at = at, gap = gap })
			end
		end
	end
	keepOff("HideSpot", 14)
	keepOff("DepositBox", 10)
	keepOff("StrayNook", 10)
	keepOff("Checkpoint", 10)
	keepOff("Bouncer", 10)
	keepOff("GoldenFeather", 7)
	-- Nothing under a bounce cloud's flight.
	for _, cloud in CollectionService:GetTagged("Bouncer") do
		local to = cloud:GetAttribute("HopTo")
		if cloud:IsA("BasePart") and typeof(to) == "Vector3" and math.abs(cloud.Position.Y - top) < 420 then
			for i = 1, 12 do
				table.insert(avoid, { at = cloud.Position:Lerp(to, i / 12), gap = 5 })
			end
		end
	end

	local function spot(
		what: string,
		point: SecretsConfig.Point,
		radius: number,
		reach: number,
		height: number?
	): Vector3?
		local clear = {}
		for _, other in avoid do
			table.insert(clear, { at = other.at, gap = other.gap + radius })
		end
		local found = GroundFinder.findSpot(
			origin.X + point[1],
			origin.Z + point[2],
			top + (point.y or 0),
			point.slack or 6,
			radius,
			reach,
			clear,
			height
		)
		if found then
			table.insert(avoid, { at = found, gap = radius + 2 })
			table.insert(report, string.format("%s: %.0f, %.1f, %.0f", what, found.X, found.Y, found.Z))
		else
			table.insert(problems, "no ground for " .. what)
		end
		return found
	end

	local light = spot(floor.light.title, floor.light.at, TOWER_CLEAR, 60, TOWER_TALL)
	if light then
		-- The door faces the middle of the floor.
		local toward = Vector3.new(origin.X, 0, origin.Z) - light
		lighthouse(floor, light, math.atan2(toward.Z, toward.X), out)
	end
	local song = spot("song stones", floor.song.at, 11.5, 40)
	if song then
		songStones(floor, song, out)
	end
	local find = spot("find", floor.find.at, 2, 24)
	if find then
		hiddenFind(floor, find, out)
	end

	-- The dash last, so its route goes round everything else.
	GroundFinder.ignore({})
	-- A bounce cloud on the way would throw you off the route. (Wide of it: you cut corners between hoops.)
	local bouncers = {}
	for _, cloud in CollectionService:GetTagged("Bouncer") do
		if cloud:IsA("BasePart") and math.abs(cloud.Position.Y - top) < 100 then
			table.insert(bouncers, { at = cloud.Position, gap = cloud.Size.Magnitude / 2 + CLOUD_CLEAR })
			table.insert(avoid, { at = cloud.Position, gap = cloud.Size.Magnitude / 2 + CLOUD_CLEAR })
		end
	end
	local points: { Vector3 } = {}
	for i, point in floor.dash.points do
		local at = spot("dash point " .. i, point, if i == 1 then SecretsConfig.Dash.PadRadius + 1.5 else 2, 24)
		if at then
			table.insert(points, at)
		end
	end
	local route: { Vector3 } = { points[1] }
	for i = 2, #points do
		local leg = GroundFinder.route(points[i - 1], points[i], top, 40, bouncers)
		if not leg then
			-- A narrow place: closer past the clouds, then.
			local closer = {}
			for _, cloud in bouncers do
				table.insert(closer, { at = cloud.at, gap = cloud.gap - CLOUD_CLEAR / 2 })
			end
			leg = GroundFinder.route(points[i - 1], points[i], top, 40, closer)
		end
		if not leg then
			table.insert(problems, string.format("no way on foot from dash point %d to %d", i - 1, i))
			route = {}
			break
		end
		table.move(leg, 2, #leg, #route + 1, route)
	end
	if #route > 1 then
		local hoops, length = hoopDash(floor, route, out)
		table.insert(report, string.format("%s: %d hoops, %.0f studs", floor.dash.title, hoops, length))
	end
	return problems, report
end

-- The explorer's board on the plaza's edge: the client writes each player's own progress on it. It stands
-- between two lamps, `lift` off the ground: seen from the middle, over the launchpad's label.
SecretsBuilder.BOARD = { at = Vector3.new(-51, 0, -20), size = Vector3.new(16, 10, 0.6), lift = 6.6 }

function SecretsBuilder.buildBoard(): string
	local out = freshFolder("Plaza")
	GroundFinder.ignore({ out })
	local spec = SecretsBuilder.BOARD
	local ground = GroundFinder.groundAt(spec.at.X, spec.at.Z, 0, 6)
	assert(ground, "no ground for the explorer's board")
	local m = Instance.new("Model")
	m.Name = "ExplorerBoard"
	m.Parent = out
	local facing = CFrame.lookAt(ground, Vector3.new(0, ground.Y, 0))
	local board = part({
		Name = "Board",
		Size = spec.size,
		CFrame = facing * CFrame.new(0, spec.lift + spec.size.Y / 2, 0),
		Color = CREAM,
		Parent = m,
	})
	part({
		Name = "Frame",
		Size = spec.size + Vector3.new(1.2, 1.2, -0.2),
		CFrame = board.CFrame * CFrame.new(0, 0, 0.35),
		Color = WOOD,
		Parent = m,
	})
	for _, side in { -1, 1 } do
		drum(
			"Leg",
			(facing * CFrame.new(side * (spec.size.X / 2 - 1), 0, 0.5)).Position - Vector3.new(0, 1, 0),
			0.4,
			spec.lift + 2.4,
			WOOD,
			m
		)
	end
	m.PrimaryPart = board
	CollectionService:AddTag(board, "ExplorerBoard")
	return string.format("explorer's board: %.0f, %.1f, %.0f", ground.X, ground.Y, ground.Z)
end

return SecretsBuilder
