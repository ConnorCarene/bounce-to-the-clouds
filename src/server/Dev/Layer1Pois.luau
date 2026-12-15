--[[
	Layer1Pois: layout B's gameplay pieces on layer 1 (docs/sky-islands-layer1.md), built by
	GrayboxBuilder.build() from Layouts.Layer1 into Workspace.Graybox.Layer1_MeadowHills.Pois:

	  - Deposit boxes (tag DepositBox): a cloud mailbox by each zone's landing terrace. CarryService
	    gives each one its prompt and banks a carried critter put in it, like a nest delivery.
	  - The Giant Cloud Mound in the lake (a trampoline on top, tag Bouncer with only HopUp: straight
	    up, BounceHeight studs; GrayboxBuilder.auditLake checks it can't reach a plateau).
	  - Two lanes of cloud hops between the plaza and the mound (tag Bouncer with HopTo/HopUp: each
	    tosses you onto the next; src/client/Movement/Bouncers works out the arc).
	  - The Lake Leap dock off Daisy's east rim, over the back lane's landing cloud.
	  - The Hill Slide from Hilltop's south tip to the plaza's east edge (tag Slide, SlideSpeed).
	  - The Sky Swing on Windmill's north rim (scenery; tag Swing, swung by src/client/Visuals/Spinners).

	The hop clouds and the mound are tagged LakePlay too: CloudEdgeService doesn't send anyone on them
	back to the plaza. Studio-only developer tool, like GrayboxBuilder.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Layer1Pois = {}

local COLORS = {
	cloud = Color3.fromRGB(250, 252, 255),
	cloudShade = Color3.fromRGB(226, 234, 250),
	mailbox = Color3.fromRGB(120, 170, 240),
	mailboxLid = Color3.fromRGB(255, 255, 255),
	flag = Color3.fromRGB(255, 120, 110),
	wood = Color3.fromRGB(196, 158, 112),
	woodDark = Color3.fromRGB(150, 110, 74),
	slide = Color3.fromRGB(255, 196, 92),
	slideRail = Color3.fromRGB(240, 120, 96),
	sign = Color3.fromRGB(255, 255, 255),
	swing = Color3.fromRGB(150, 110, 74),
	rope = Color3.fromRGB(230, 220, 200),
}

local rng = Random.new(20261214)

local function tag(part: Instance, ...: string)
	for _, name in { ... } do
		CollectionService:AddTag(part, name)
	end
end

local function puff(kit, position: Vector3, diameter: number, parent: Instance)
	local p = kit.makePart({
		Name = "Puff",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * diameter,
		Position = position,
		Color = if rng:NextNumber() < 0.3 then COLORS.cloudShade else COLORS.cloud,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	})
	return p
end

-- An upright cylinder whose top is at `top`.
local function disc(kit, name: string, at: Vector3, top: number, diameter: number, height: number, props)
	local p = kit.makePart({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(at.X, top - height / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = COLORS.cloud,
		Material = Enum.Material.SmoothPlastic,
		Parent = props.Parent,
	})
	for key, value in props do
		if key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	return p
end

-- Deposit boxes ------------------------------------------------------------------------------------

local function depositBox(kit, spec, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "DepositBox_" .. spec.zone
	local base = Vector3.new(spec.x, spec.top, spec.z)
	local facing = spec.facing or (base + Vector3.new(0, 0, 1))
	local look = Vector3.new(facing.X - base.X, 0, facing.Z - base.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, 1)
	end
	local cf = CFrame.lookAt(base, base + look.Unit)
	kit.makePart({
		Name = "Post",
		Size = Vector3.new(0.8, 4, 0.8),
		CFrame = cf * CFrame.new(0, 2, 0),
		Color = COLORS.woodDark,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- The mailbox itself: the part CarryService measures from (tag DepositBox).
	local box = kit.makePart({
		Name = "Mailbox",
		Size = Vector3.new(3.4, 2.6, 4.4),
		CFrame = cf * CFrame.new(0, 5.3, 0),
		Color = COLORS.mailbox,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	box:SetAttribute("Zone", spec.zone)
	box:SetAttribute("Layer", spec.layer or 1)
	box:SetAttribute("BaseY", spec.top)
	tag(box, "DepositBox")
	kit.makePart({
		Name = "Lid",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4.4, 3.4, 3.4),
		CFrame = cf * CFrame.new(0, 6.6, 0) * CFrame.Angles(0, math.rad(90), 0),
		Color = COLORS.mailboxLid,
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	kit.makePart({
		Name = "Slot",
		Size = Vector3.new(2.2, 0.4, 0.2),
		CFrame = cf * CFrame.new(0, 5.6, -2.25),
		Color = Color3.fromRGB(40, 50, 70),
		Parent = m,
	})
	kit.makePart({
		Name = "FlagPole",
		Size = Vector3.new(0.3, 2.6, 0.3),
		CFrame = cf * CFrame.new(1.9, 6.5, 0.6),
		Color = COLORS.woodDark,
		Parent = m,
	})
	kit.makePart({
		Name = "Flag",
		Size = Vector3.new(0.2, 1, 1.4),
		CFrame = cf * CFrame.new(1.9, 7.4, 0),
		Color = COLORS.flag,
		Parent = m,
	})
	-- A little cloud heaped on the lid and a pad of cloud round the foot, so it reads as a cloud
	-- mailbox from far off.
	for i = 1, 5 do
		local a = i * math.pi * 2 / 5
		puff(kit, (cf * CFrame.new(math.cos(a) * 1.4, 8 + (i % 2) * 0.5, math.sin(a) * 1.6)).Position, 2.4, m)
	end
	puff(kit, (cf * CFrame.new(0, 8.8, 0)).Position, 2.8, m)
	for i = 1, 6 do
		local a = i * math.pi * 2 / 6
		puff(kit, (cf * CFrame.new(math.cos(a) * 2.6, 0.2, math.sin(a) * 2.6)).Position, 3, m)
	end
	local beacon = kit.makePart({
		Name = "Beacon",
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(0, 9, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = m,
	})
	local light = Instance.new("PointLight")
	light.Color = COLORS.mailbox
	light.Range = 14
	light.Brightness = 2
	light.Parent = beacon
	local sign = kit.label(beacon, "⬇ DEPOSIT CRITTERS", COLORS.sign, Vector3.new(0, 3, 0))
	sign.MaxDistance = 220
	-- Layer 2 (the hillside kite town): the kit's hillside Cloud Mailbox instead of the parts above.
	-- The tagged Mailbox part stays (CarryService measures from it), invisible, inside the kit box.
	local hillKit = game:GetService("ServerStorage"):FindFirstChild("HillTownKit")
	local hillBox = hillKit and hillKit:FindFirstChild("Hill_CloudMailbox_Hillside")
	if spec.layer == 2 and hillBox then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and d ~= box and d ~= beacon then
				d:Destroy()
			end
		end
		box.Transparency = 1
		box.Size = Vector3.new(3.4, 3, 3.2)
		box.CFrame = cf * CFrame.new(0, 4.4, 0)
		local kitBox = hillBox:Clone()
		kitBox.Name = "HillMailbox"
		kitBox:PivotTo(cf)
		kitBox.Parent = m
		beacon.CFrame = cf * CFrame.new(0, 7.5, 0)
	end
	m.PrimaryPart = box
	m.Parent = parent
	return m
end

-- The lake ------------------------------------------------------------------------------------------

local function mound(kit, spec, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "GiantCloudMound"
	local c = spec.center
	local base = disc(kit, "MoundBase", c, spec.top, spec.radius * 2, spec.top - (c.Y - 8), {
		Color = COLORS.cloudShade,
		Parent = m,
	})
	tag(base, "LakePlay")
	local g = Workspace.Gravity
	local trampoline = disc(kit, "MoundTrampoline", c, spec.top + 1, spec.trampolineRadius * 2, 1, {
		Color = Color3.fromRGB(190, 226, 255),
		Material = Enum.Material.Neon,
		Parent = m,
	})
	trampoline:SetAttribute("HopUp", math.sqrt(2 * g * spec.bounce))
	trampoline:SetAttribute("BounceHeight", spec.bounce)
	trampoline:SetAttribute("TopY", spec.top + 1)
	tag(trampoline, "Bouncer", "LakePlay")
	-- Heaped puffs round the rim and down the sides.
	for ring = 0, 2 do
		local count = 14 + ring * 4
		for i = 1, count do
			local a = (i + rng:NextNumber(-0.3, 0.3)) * math.pi * 2 / count
			local r = spec.radius + 2 + ring * 6
			local d = rng:NextNumber(12, 18) - ring * 2
			puff(kit, Vector3.new(c.X + math.cos(a) * r, spec.top - 3 - ring * 5, c.Z + math.sin(a) * r), d, m)
		end
	end
	local sign = kit.label(trampoline, "GIANT CLOUD MOUND", COLORS.sign, Vector3.new(0, 14, 0))
	sign.MaxDistance = 600
	m.Parent = parent
	return m
end

local function hopLane(kit, name: string, pads, parent: Instance)
	local lane = Instance.new("Folder")
	lane.Name = name
	for _, pad in pads do
		local cloud = disc(kit, pad.name, pad.at, pad.at.Y, pad.size, 2, {
			Color = COLORS.cloud,
			Parent = lane,
		})
		cloud:SetAttribute("HopTo", pad.hopTo)
		cloud:SetAttribute("HopUp", pad.hopUp)
		tag(cloud, "Bouncer", "LakePlay")
		local count = math.max(5, math.floor(pad.size / 2))
		for i = 1, count do
			local a = (i + rng:NextNumber(-0.3, 0.3)) * math.pi * 2 / count
			local r = pad.size / 2 + rng:NextNumber(-0.5, 1)
			puff(
				kit,
				Vector3.new(pad.at.X + math.cos(a) * r, pad.at.Y - 1.2, pad.at.Z + math.sin(a) * r),
				rng:NextNumber(3, 5),
				cloud
			)
		end
	end
	lane.Parent = parent
	return lane
end

-- A route zone along a straight run from a to b (oriented), `width` wide, from `below` under the
-- line to `above` over it.
local function runZone(kit, name: string, a: Vector3, b: Vector3, width: number, below: number, above: number, parent)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b) * CFrame.new(0, (above - below) / 2, 0)
	return kit.helperVolume(name, cf, Vector3.new(width, above + below, length + width), "RouteZone", parent, 1)
end

local function lakeLeap(kit, spec, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "LakeLeap"
	local a, b = spec.from, spec.to
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	kit.makePart({
		Name = "Dock",
		Size = Vector3.new(spec.width, 1, length),
		CFrame = cf * CFrame.new(0, -0.5, 0),
		Color = COLORS.wood,
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	for _, x in { -1, 1 } do
		kit.makePart({
			Name = "Lip",
			Size = Vector3.new(0.6, 1, length - 2),
			CFrame = cf * CFrame.new(x * (spec.width / 2 - 0.3), 0.5, 1),
			Color = COLORS.woodDark,
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	local signPost = kit.makePart({
		Name = "Sign",
		Size = Vector3.new(0.5, 6, 0.5),
		CFrame = cf * CFrame.new(spec.width / 2 + 1, 3, -length / 2 + 2),
		Color = COLORS.woodDark,
		Parent = m,
	})
	kit.label(signPost, "⬇ LAKE LEAP: walk off onto the cloud hops", COLORS.sign, Vector3.new(0, 5, 0)).MaxDistance =
		120
	m.Parent = parent
	return m
end

local function hillSlide(kit, spec, parent: Instance, routeZones: Instance)
	local m = Instance.new("Model")
	m.Name = "HillSlide"
	-- The start platform on Hilltop's south tip, lined up with the ramp.
	local runDir = Vector3.new(spec.rampEnd.X - spec.start.X, 0, spec.rampEnd.Z - spec.start.Z).Unit
	local platformFrom = spec.start - runDir * 22
	local platformTo = spec.start
	local pcf = CFrame.lookAt((platformFrom + platformTo) / 2, platformTo)
	kit.makePart({
		Name = "Platform",
		Size = Vector3.new(spec.width + 6, 1, (platformTo - platformFrom).Magnitude),
		CFrame = pcf * CFrame.new(0, -0.5, 0),
		Color = COLORS.wood,
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	local arch = kit.makePart({
		Name = "SlideSign",
		Size = Vector3.new(spec.width + 6, 0.8, 0.8),
		CFrame = pcf * CFrame.new(0, 10, 0),
		Color = COLORS.slideRail,
		CanCollide = false,
		Parent = m,
	})
	for _, x in { -1, 1 } do
		kit.makePart({
			Name = "Post",
			Size = Vector3.new(0.8, 10, 0.8),
			CFrame = pcf * CFrame.new(x * (spec.width / 2 + 3), 5, 0),
			Color = COLORS.slideRail,
			CanCollide = false,
			Parent = m,
		})
	end
	kit.label(arch, "⬇ HILL SLIDE to the plaza", COLORS.slide, Vector3.new(0, 3, 0))
	-- The ramp, in ~40-stud pieces, each one's LookVector pointing down the slope (the client pushes
	-- you along it), with rails both sides. Then the flat run-out (not a slide: you slow down there).
	local function run(from: Vector3, to: Vector3, isSlide: boolean)
		local total = (to - from).Magnitude
		local pieces = math.max(1, math.ceil(total / 40))
		for k = 0, pieces - 1 do
			local a = from:Lerp(to, k / pieces)
			local b = from:Lerp(to, (k + 1) / pieces)
			local cf = CFrame.lookAt((a + b) / 2, b)
			local len = (b - a).Magnitude + 0.6
			local bed = kit.makePart({
				Name = if isSlide then "Slide" else "RunOut",
				Size = Vector3.new(spec.width, 1, len),
				CFrame = cf * CFrame.new(0, -0.5, 0),
				Color = COLORS.slide,
				Material = Enum.Material.SmoothPlastic,
				Parent = m,
			})
			if isSlide then
				bed:SetAttribute("SlideSpeed", spec.speed)
				tag(bed, "Slide")
			end
			for _, x in { -1, 1 } do
				kit.makePart({
					Name = "Rail",
					Size = Vector3.new(0.8, 2.4, len),
					CFrame = cf * CFrame.new(x * (spec.width / 2 + 0.4), 0.7, 0),
					Color = COLORS.slideRail,
					Material = Enum.Material.SmoothPlastic,
					Parent = m,
				})
			end
			if isSlide and k % 3 == 1 then
				for i = 1, 3 do
					puff(
						kit,
						(cf * CFrame.new(rng:NextNumber(-4, 4), -4 - i * 2, rng:NextNumber(-10, 10))).Position,
						rng:NextNumber(8, 13),
						m
					)
				end
			end
		end
	end
	run(spec.start, spec.rampEnd, true)
	run(spec.rampEnd, spec.finish, false)
	runZone(kit, "RouteZone_HillSlide", spec.start, spec.rampEnd, spec.width + 10, 6, 14, routeZones)
	runZone(kit, "RouteZone_HillSlideRunOut", spec.rampEnd, spec.finish, spec.width + 10, 6, 14, routeZones)
	m.Parent = parent
	return m
end

local function skySwing(kit, spec, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "SkySwing"
	local base = Vector3.new(spec.x, spec.top, spec.z)
	local facing = spec.facing
	local cf = CFrame.lookAt(base, base + facing)
	local height = 22
	local span = 14
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			-- A-frame legs, leaning in to the beam.
			local foot = (cf * CFrame.new(x * span / 2, 0, z * 5)).Position
			local topPoint = (cf * CFrame.new(x * span / 2, height, 0)).Position
			kit.makePart({
				Name = "Leg",
				Size = Vector3.new(1.2, 1.2, (topPoint - foot).Magnitude),
				CFrame = CFrame.lookAt((foot + topPoint) / 2, topPoint),
				Color = COLORS.swing,
				Material = Enum.Material.Wood,
				Parent = m,
			})
		end
	end
	local beamCf = cf * CFrame.new(0, height, 0)
	kit.makePart({
		Name = "Beam",
		Size = Vector3.new(span + 2, 1.4, 1.4),
		CFrame = beamCf,
		Color = COLORS.swing,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- The swinging part: ropes and a seat, pivoting on the beam (tag Swing).
	local seat = Instance.new("Model")
	seat.Name = "Seat"
	local drop = height - 3
	for _, x in { -2.5, 2.5 } do
		kit.makePart({
			Name = "Rope",
			Size = Vector3.new(0.25, drop, 0.25),
			CFrame = beamCf * CFrame.new(x, -drop / 2, 0),
			Color = COLORS.rope,
			CanCollide = false,
			Parent = seat,
		})
	end
	kit.makePart({
		Name = "Plank",
		Size = Vector3.new(6.5, 0.6, 2.4),
		CFrame = beamCf * CFrame.new(0, -drop, 0),
		Color = COLORS.wood,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = seat,
	})
	seat.WorldPivot = beamCf
	seat:SetAttribute("SwingAngle", 38)
	seat:SetAttribute("SwingPeriod", 4.2)
	tag(seat, "Swing")
	seat.Parent = m
	local sign = kit.makePart({
		Name = "SignAnchor",
		Size = Vector3.new(1, 1, 1),
		CFrame = beamCf * CFrame.new(0, 3, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = m,
	})
	kit.label(sign, "SKY SWING", COLORS.sign, Vector3.new(0, 2, 0)).MaxDistance = 200
	m.Parent = parent
	return m
end

function Layer1Pois.build(layout, layer: Instance, routeZones: Instance, kit)
	if not layout.depositBoxes then
		return nil
	end
	local root = kit.folder("Pois", layer)
	local boxes = kit.folder("DepositBoxes", root)
	for _, spec in layout.depositBoxes do
		depositBox(kit, spec, boxes)
	end
	if layout.mound then
		mound(kit, layout.mound, root)
		local c = layout.mound.center
		kit.boxVolume(
			"RouteZone_Mound",
			Vector3.new(c.X - layout.mound.radius - 10, c.Y, c.Z - layout.mound.radius - 10),
			Vector3.new(
				c.X + layout.mound.radius + 10,
				layout.mound.top + layout.mound.bounce + 12,
				c.Z + layout.mound.radius + 10
			),
			"RouteZone",
			routeZones,
			1
		)
	end
	if layout.hops then
		local lanes = kit.folder("CloudHops", root)
		for _, laneName in { "out", "back" } do
			local pads = layout.hops[laneName]
			hopLane(kit, if laneName == "out" then "LaneOut" else "LaneBack", pads, lanes)
			local first, last = pads[1].at, pads[#pads].hopTo
			runZone(kit, "RouteZone_Hops_" .. laneName, first, last, 34, 4, 40, routeZones)
		end
		local first = layout.hops.out[1]
		kit.label(
			lanes.LaneOut[first.name],
			"☁ CLOUD HOPS to the Giant Cloud Mound",
			COLORS.sign,
			Vector3.new(0, 6, 0)
		).MaxDistance =
			160
		local back = layout.hops.back[1]
		kit.label(lanes.LaneBack[back.name], "☁ CLOUD HOPS to the plaza", COLORS.sign, Vector3.new(0, 6, 0)).MaxDistance =
			160
	end
	if layout.lakeLeap then
		lakeLeap(kit, layout.lakeLeap, root)
	end
	if layout.slide then
		hillSlide(kit, layout.slide, root, routeZones)
	end
	if layout.skySwing then
		skySwing(kit, layout.skySwing, root)
	end
	return root
end

return Layer1Pois
