--[[
	ClimbDresser: the look of floor 1's Spur and Summit climbs (docs/floor1-climbs.md). GrayboxBuilder's
	ClimbPieces makes the pads; this dresses each by its `look`, props it on the cliff, and makes room
	for the climb: rock ribs, cloud banks and trees that stand in a player's way go.

	  hay     a bale on a pallet          plank   a wooden deck
	  log     a round log to walk along   rest    a deck with a pennant and a lantern
	  cloud   a blue bounce cloud         puff    a pink cloud that gives way
	  rock    a rock ledge                castle  a white step with a lilac band

	Run it after GrayboxBuilder.buildClimbs(); it replaces what it made before. IslandBuilder.build runs
	it last. Studio-only developer tool (Edit mode):
		require(game.ServerScriptService.Server.Dev.ClimbDresser).run()
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local MeadowClimbs = require(ReplicatedStorage.Shared.MeadowClimbs)

local ClimbDresser = {}

local terrain = Workspace.Terrain

local COLORS = {
	wood = Color3.fromRGB(206, 172, 128),
	timber = Color3.fromRGB(140, 98, 66),
	hay = Color3.fromRGB(236, 204, 122),
	twine = Color3.fromRGB(196, 120, 84),
	bark = Color3.fromRGB(128, 90, 62),
	stone = Color3.fromRGB(176, 160, 146),
	white = Color3.fromRGB(246, 243, 252),
	lilac = Color3.fromRGB(190, 164, 232),
	sky = Color3.fromRGB(150, 210, 255),
	skyPale = Color3.fromRGB(214, 238, 255),
	pink = Color3.fromRGB(255, 176, 212),
	pinkPale = Color3.fromRGB(255, 214, 232),
	lantern = Color3.fromRGB(255, 222, 140),
	sail = {
		Color3.fromRGB(255, 120, 110),
		Color3.fromRGB(255, 206, 90),
		Color3.fromRGB(110, 184, 250),
		Color3.fromRGB(140, 210, 120),
	},
}
local PENNANT = { Spur = Color3.fromRGB(70, 150, 245), Summit = Color3.fromRGB(170, 100, 235) }

-- Scenery: never blocks or catches anything.
local function ghost(props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	for key, value in props do
		if key ~= "ClassName" and key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent
	return p
end

-- A squashed ball.
local function puff(cf: CFrame, size: Vector3, color: Color3, parent: Instance)
	local p = ghost({ Name = "Puff", Size = size, CFrame = cf, Color = color, CastShadow = false, Parent = parent })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
end

local function sign(parent: Instance, text: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ClimbSign"
	gui.Size = UDim2.fromOffset(210, 40)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 70
	local line = Instance.new("TextLabel")
	line.Size = UDim2.fromScale(1, 1)
	line.BackgroundTransparency = 1
	line.TextScaled = true
	line.Font = Enum.Font.GothamBlack
	line.Text = text
	line.TextColor3 = Color3.new(1, 1, 1)
	line.TextStrokeTransparency = 0.2
	line.Parent = gui
	gui.Parent = parent
end

-- A soft cloud round a pad, its top level with the pad's.
local function cloudOn(top: CFrame, pad, main: Color3, pale: Color3, parent: Instance)
	puff(top * CFrame.new(0, -1.7, 0), Vector3.new(pad.sx * 1.25, 3.8, pad.sz * 1.25), main, parent)
	for i = 1, 6 do
		local a = i / 6 * 2 * math.pi
		local d = 2.6 + (i % 3) * 0.5
		puff(
			top * CFrame.new(math.cos(a) * pad.sx * 0.5, -1.5, math.sin(a) * pad.sz * 0.5),
			Vector3.new(d * 1.3, d, d * 1.3),
			if i % 2 == 0 then pale else main,
			parent
		)
	end
end

-- Dressing, by look. `top` is the middle of the pad's top; its X runs round the cliff, its Z into it.
local LOOKS = {}

function LOOKS.hay(part, pad, top, parent)
	part.Material = Enum.Material.Fabric
	for _, side in { -0.25, 0.25 } do
		ghost({
			Name = "Twine",
			Size = Vector3.new(0.3, 2.5, pad.sz + 0.1),
			CFrame = top * CFrame.new(side * pad.sx, -1.22, 0),
			Color = COLORS.twine,
			Parent = parent,
		})
	end
	ghost({
		Name = "Pallet",
		Size = Vector3.new(pad.sx + 0.6, 0.5, pad.sz + 0.6),
		CFrame = top * CFrame.new(0, -2.75, 0),
		Color = COLORS.timber,
		Material = Enum.Material.WoodPlanks,
		Parent = parent,
	})
end

function LOOKS.plank(part, pad, top, parent)
	part.Material = Enum.Material.WoodPlanks
	for _, side in { -1, 1 } do
		ghost({
			Name = "Joist",
			Size = Vector3.new(pad.sx + 0.4, 0.6, 0.5),
			CFrame = top * CFrame.new(0, -1.4, side * (pad.sz / 2 - 0.5)),
			Color = COLORS.timber,
			Material = Enum.Material.Wood,
			Parent = parent,
		})
	end
end

function LOOKS.log(part, pad, top, parent)
	part.Transparency = 1
	ghost({
		Name = "Log",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(pad.sx + 1, 2.3, 2.3),
		CFrame = top * CFrame.new(0, -1.1, 0),
		Color = COLORS.bark,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
end

function LOOKS.rest(part, pad, top, parent)
	part.Material = Enum.Material.WoodPlanks
	part.Color = COLORS.wood
	ghost({
		Name = "Band",
		Size = Vector3.new(pad.sx + 0.4, 0.5, pad.sz + 0.4),
		CFrame = top * CFrame.new(0, -0.9, 0),
		Color = PENNANT[pad.zone],
		Parent = parent,
	})
	-- A pennant and a lantern on the cliff side, out of the way of every jump.
	local x, z = pad.sx / 2 - 0.6, pad.sz / 2 - 0.4
	ghost({
		Name = "Pole",
		Size = Vector3.new(0.4, 9, 0.4),
		CFrame = top * CFrame.new(-x, 4.5, z),
		Color = COLORS.timber,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	ghost({
		ClassName = "WedgePart",
		Name = "Pennant",
		Size = Vector3.new(0.2, 1.6, 3.2),
		CFrame = top * CFrame.new(-x + 1.8, 8, z) * CFrame.Angles(0, math.rad(90), 0),
		Color = PENNANT[pad.zone],
		Material = Enum.Material.Fabric,
		Parent = parent,
	})
	ghost({
		Name = "Post",
		Size = Vector3.new(0.4, 3.4, 0.4),
		CFrame = top * CFrame.new(x, 1.7, z),
		Color = COLORS.timber,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	ghost({
		Name = "Lantern",
		Size = Vector3.new(1, 1.1, 1),
		CFrame = top * CFrame.new(x, 3.9, z),
		Color = COLORS.lantern,
		Material = Enum.Material.Neon,
		Parent = parent,
	})
end

function LOOKS.cloud(part, pad, top, parent)
	part.Transparency = 1
	cloudOn(top, pad, COLORS.sky, COLORS.skyPale, parent)
end

function LOOKS.puff(part, pad, top)
	part.Transparency = 1
	-- On the pad itself: PuffStones fades it with them.
	cloudOn(top, pad, COLORS.pink, COLORS.pinkPale, part)
end

function LOOKS.rock(part, pad, top, parent)
	part.Material = Enum.Material.Slate
	part.Color = COLORS.stone
	local d = math.min(pad.sx, pad.sz)
	for i, k in { 0.96, 0.6 } do
		ghost({
			Name = "Boulder",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * d * k,
			CFrame = top * CFrame.new(0, -3 - d * (0.2 + 0.28 * (i - 1)), 0.4 * i),
			Color = COLORS.stone,
			Material = Enum.Material.Rock,
			Parent = parent,
		})
	end
end

function LOOKS.castle(part, pad, top, parent)
	part.Material = Enum.Material.Marble
	part.Color = COLORS.white
	ghost({
		Name = "Band",
		Size = Vector3.new(pad.sx + 0.5, 0.7, pad.sz + 0.5),
		CFrame = top * CFrame.new(0, -1.2, 0),
		Color = COLORS.lilac,
		Parent = parent,
	})
end

-- What holds a pad up: a brace into the cliff, or legs down to a meadow close below.
local function propUp(pad, top: CFrame, cliff, ground: number, parent: Instance)
	local stone = pad.look == "rock" or pad.look == "castle"
	local toCliff = math.sqrt((pad.x - cliff.x) ^ 2 + (pad.z - cliff.z) ^ 2) - cliff.r - pad.sz / 2
	local color = if stone then COLORS.stone else COLORS.timber
	local material = if stone then Enum.Material.Rock else Enum.Material.Wood
	if toCliff > 9 then
		local height = pad.top - ground - 2
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				ghost({
					Name = "Leg",
					Size = Vector3.new(0.7, height, 0.7),
					CFrame = top * CFrame.new(x * (pad.sx / 2 - 0.7), -2 - height / 2, z * (pad.sz / 2 - 0.7)),
					Color = color,
					Material = material,
					Parent = parent,
				})
			end
		end
		return
	end
	for _, x in if pad.sx >= 6 then { -1, 1 } else { 0 } do
		local from = (top * CFrame.new(x * (pad.sx / 2 - 1), -2, 0)).Position
		local to = (top * CFrame.new(x * (pad.sx / 2 - 1), -6.5, pad.sz / 2 + toCliff + 2)).Position
		ghost({
			Name = "Brace",
			Size = Vector3.new(0.9, 0.9, (to - from).Magnitude),
			CFrame = CFrame.lookAt((from + to) / 2, to),
			Color = color,
			Material = material,
			Parent = parent,
		})
	end
end

-- The wheel behind the seats: rim, spokes, four sails and the axle into the cliff.
local function dressWheel(wheel: Model, spec, parent: Instance)
	local frame = wheel:GetAttribute("Frame") :: CFrame
	local radius = MeadowClimbs.Wheel.radius
	-- The cliff is on the frame's +Z when the wheel isn't turned about, else on its -Z.
	local back = if spec.dir < 0 then -1 else 1
	local old = wheel:FindFirstChild("Rim")
	if old then
		old:Destroy()
	end
	local rim = Instance.new("Model")
	rim.Name = "Rim"
	local plane = frame * CFrame.new(0, 0, back * 4.6)
	ghost({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.4, 6, 6),
		CFrame = plane * CFrame.Angles(0, math.rad(90), 0),
		Color = COLORS.timber,
		Material = Enum.Material.Wood,
		Parent = rim,
	})
	for i = 0, 7 do
		local arm = plane * CFrame.Angles(0, 0, math.rad(i * 45))
		ghost({
			Name = "Spoke",
			Size = Vector3.new(radius, 0.8, 0.8),
			CFrame = arm * CFrame.new(radius / 2, 0, 0),
			Color = COLORS.timber,
			Material = Enum.Material.Wood,
			Parent = rim,
		})
		if i % 2 == 0 then
			ghost({
				Name = "Sail",
				Size = Vector3.new(14, 5, 0.2),
				CFrame = arm * CFrame.new(radius * 0.6, 3, 0),
				Color = COLORS.sail[i / 2 + 1],
				Material = Enum.Material.Fabric,
				CastShadow = false,
				Parent = rim,
			})
		end
	end
	for i = 0, 15 do
		ghost({
			Name = "Rim",
			Size = Vector3.new(0.9, 2 * radius * math.tan(math.pi / 16) + 0.4, 0.9),
			CFrame = plane * CFrame.Angles(0, 0, math.rad((i + 0.5) * 22.5)) * CFrame.new(radius, 0, 0),
			Color = COLORS.wood,
			Material = Enum.Material.Wood,
			Parent = rim,
		})
	end
	rim.WorldPivot = frame
	rim.Parent = wheel
	for i, seat in wheel:GetChildren() do
		local floor = seat:IsA("Model") and seat.PrimaryPart
		if not floor then
			continue
		end
		for _, child in seat:GetChildren() do
			if child ~= floor then
				child:Destroy()
			end
		end
		ghost({
			Name = "Trim",
			Size = Vector3.new(floor.Size.X + 0.4, 0.5, floor.Size.Z + 0.4),
			CFrame = floor.CFrame * CFrame.new(0, -0.4, 0),
			Color = COLORS.sail[i % 4 + 1],
			Parent = seat,
		})
		ghost({
			Name = "Peg",
			Size = Vector3.new(0.6, 0.6, 2.4),
			CFrame = floor.CFrame * CFrame.new(0, -0.2, back * 4),
			Color = COLORS.timber,
			Parent = seat,
		})
	end
	ghost({
		Name = "Axle",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(26, 3, 3),
		CFrame = frame * CFrame.new(0, 0, back * 17) * CFrame.Angles(0, math.rad(90), 0),
		Color = COLORS.timber,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
end

-- Making room --------------------------------------------------------------------------------------

type Ball = { at: Vector3, r: number }

-- The space players use: over every pad, along every toss, round the wheel.
local function spaces(layout): { Ball }
	local list: { Ball } = {}
	for i, climb in layout.climbs do
		for _, pad in climb.pads do
			table.insert(list, { at = Vector3.new(pad.x, pad.top + 5, pad.z), r = math.max(pad.sx, pad.sz) / 2 + 5 })
			if pad.hopTo then
				for k = 1, 9 do
					local at = Vector3.new(pad.x, pad.top, pad.z):Lerp(pad.hopTo, k / 10)
					table.insert(list, { at = at + Vector3.new(0, 14, 0), r = 9 })
				end
			end
		end
		local lift = layout.liftClouds[i]
		table.insert(list, { at = Vector3.new(lift.x, lift.top + 5, lift.z), r = 8 })
		local wheel = climb.wheel
		if wheel then
			local frame = CFrame.new(wheel.x, wheel.y, wheel.z) * CFrame.Angles(0, wheel.yaw, 0)
			for k = 0, 11 do
				local a = k / 12 * 2 * math.pi
				local r = MeadowClimbs.Wheel.radius
				table.insert(
					list,
					{ at = (frame * CFrame.new(math.cos(a) * r, math.sin(a) * r + 3, 0)).Position, r = 10 }
				)
			end
			table.insert(list, { at = frame.Position, r = 16 })
		end
	end
	return list
end

local function touches(thing: Instance, list: { Ball }): boolean
	local cf, size
	if thing:IsA("Model") then
		cf, size = thing:GetBoundingBox()
	else
		local p = thing :: BasePart
		cf, size = p.CFrame, p.Size
	end
	local round = thing:IsA("Part") and thing.Shape == Enum.PartType.Ball
	for _, ball in list do
		local d = cf:PointToObjectSpace(ball.at)
		local away = if round
			then d.Magnitude - size.X / 2
			else (Vector3.new(math.abs(d.X), math.abs(d.Y), math.abs(d.Z)) - size / 2):Max(Vector3.zero).Magnitude
		if away < ball.r then
			return true
		end
	end
	return false
end

-- Takes out scenery that stands in the climbs, prop by prop. Returns the names of what went.
local function clearProps(islands: Instance, list: { Ball }): { string }
	local gone = {}
	local function visit(container: Instance)
		for _, thing in container:GetChildren() do
			if thing:IsA("Folder") or thing.Name == "Daisies" or thing.Name == "Rocks" then
				visit(thing)
			elseif (thing:IsA("Model") or thing:IsA("BasePart")) and touches(thing, list) then
				table.insert(gone, container.Name .. "/" .. thing.Name)
				thing:Destroy()
			end
		end
	end
	for _, name in Islands.Order.Layer1 do
		local island = islands:FindFirstChild(name)
		for _, kind in { "Trees", "Nature", "Flowers", "Boulders", "CloudShrubs", "CloudBanks" } do
			local container = island and island:FindFirstChild(kind)
			if container then
				visit(container)
			end
		end
	end
	return gone
end

-- Cuts the cliff's rock ribs back where they reach into the climbs. The cliff's own face, a cylinder of
-- radius `r`, stays: nothing is cut within `KEEP` of it, nor near the meadow.
local KEEP = 1.2
local function clearRock(layout)
	local function cut(cf: CFrame, size: Vector3)
		terrain:FillBlock(cf, size, Enum.Material.Air)
	end
	for i, climb in layout.climbs do
		local cliff, ground = layout.cliffs[i], layout.gates[i].top
		for _, pad in climb.pads do
			local bottom, top = math.max(pad.top - 5, ground + 5), pad.top + 14
			local toFace = math.sqrt((pad.x - cliff.x) ^ 2 + (pad.z - cliff.z) ^ 2) - cliff.r
			local near, far = math.min(toFace - KEEP, pad.sz / 2 + 2), pad.sz / 2 + 4
			cut(
				CFrame.new(pad.x, (bottom + top) / 2, pad.z)
					* CFrame.Angles(0, pad.yaw, 0)
					* CFrame.new(0, 0, (near - far) / 2),
				Vector3.new(pad.sx + 5, top - bottom, near + far)
			)
			if pad.hopTo then
				local from = Vector3.new(pad.x, pad.top, pad.z)
				local flat = (pad.hopTo - from) * Vector3.new(1, 0, 1)
				local mid = (from + pad.hopTo) / 2 + Vector3.new(0, 5, 0)
				cut(CFrame.lookAt(mid, mid + flat), Vector3.new(5, pad.hopTo.Y - from.Y + 14, flat.Magnitude))
			end
		end
		local wheel = climb.wheel
		if wheel then
			local w = MeadowClimbs.Wheel
			local reach = w.radius + w.platform / 2 + 2
			cut(
				CFrame.new(wheel.x, wheel.y + 3, wheel.z) * CFrame.Angles(0, wheel.yaw, 0),
				Vector3.new(reach * 2, reach * 2 + 6, 11)
			)
		end
	end
end

-- Dresses the built climbs. Returns the names of the scenery it took out.
function ClimbDresser.run(): { string }
	local layout = Layouts.Layer1
	local course = Workspace.Graybox:FindFirstChild(layout.folder)
	local islands = Workspace.SkyIslands:FindFirstChild(layout.folder)
	assert(course and islands, "build floor 1 first")
	local old = islands:FindFirstChild("Climbs")
	if old then
		old:Destroy()
	end
	clearRock(layout)
	local gone = clearProps(islands, spaces(layout))

	local root = Instance.new("Folder")
	root.Name = "Climbs"
	for i, climb in layout.climbs do
		local zone = layout.zones[i + 1]
		local parent = Instance.new("Folder")
		parent.Name = zone.name
		parent.Parent = root
		local signed = {}
		for k, pad in climb.pads do
			local part = course[zone.name]:FindFirstChild(pad.name)
			assert(part, "no " .. pad.name .. ": run GrayboxBuilder.buildClimbs() first")
			for _, child in part:GetChildren() do
				if child.Name == "Puff" or child.Name == "ClimbSign" then
					child:Destroy()
				end
			end
			local top = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
			LOOKS[pad.look](part, pad, top, parent)
			if pad.look ~= "cloud" and pad.look ~= "puff" and pad.look ~= "log" then
				propUp(pad, top, layout.cliffs[i], layout.gates[i].top, parent)
			end
			-- The first of each new thing says what it does.
			local following = climb.pads[k + 1]
			local text = if pad.look == "cloud"
				then "☁ BOUNCE!"
				elseif pad.look == "puff" then "Pink clouds don't hold for long!"
				elseif following and following.band == "Wheel" then "Hop on the mill wheel!"
				else nil
			if text and not signed[text] then
				signed[text] = true
				sign(part, text, 8)
			end
		end
		-- The lift by the gate: a white cloud in the grass, not a flat square.
		local lift = course[zone.name]:FindFirstChild(layout.liftClouds[i].name)
		assert(lift, "no lift cloud: run GrayboxBuilder.buildClimbs() first")
		lift.Transparency = 1
		cloudOn(
			lift.CFrame * CFrame.new(0, lift.Size.Y / 2, 0),
			layout.liftClouds[i],
			COLORS.white,
			COLORS.skyPale,
			parent
		)
		if climb.wheel then
			local wheel = course[zone.name]:FindFirstChild("MillWheel")
			assert(wheel and CollectionService:HasTag(wheel, "MillWheel"), "no mill wheel built")
			dressWheel(wheel, climb.wheel, parent)
		end
	end
	root.Parent = islands
	return gone
end

return ClimbDresser
