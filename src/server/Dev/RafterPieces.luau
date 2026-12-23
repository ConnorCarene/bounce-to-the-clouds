--[[
	RafterPieces: layer 3's own gameplay parts (Layouts.Layer3, docs/layer3-rainbow-rafters.md), built
	into its graybox folder by GrayboxBuilder like Layer1Pois is for layer 1:

	  Rainbow       the arch over the lake: seven bands of light with no collision (the Summit jumps
	                through it), and an invisible walkway along the crown. The bands are one
	                Persistent model, so the rainbow is there from anywhere on the floor.
	  RainbowSlide  the Summit's way down: Slide pieces (Bouncers pushes you along them), rails, a
	                flat run-out, and route zones, so a carried critter rides along.
	  Prism bridges get their tag (PrismBridge, attribute Phase) here too.

	Studio-only developer tool.
]]

local CollectionService = game:GetService("CollectionService")

local RafterPieces = {}

-- Outside in. Soft, but clearly a rainbow.
RafterPieces.RAINBOW = {
	Color3.fromRGB(244, 104, 124),
	Color3.fromRGB(250, 156, 92),
	Color3.fromRGB(252, 214, 104),
	Color3.fromRGB(116, 208, 138),
	Color3.fromRGB(96, 186, 240),
	Color3.fromRGB(120, 136, 238),
	Color3.fromRGB(182, 130, 232),
}
local CLOUD = Color3.fromRGB(250, 251, 255)
local SEGMENTS = 60

local function ghost(kit, props)
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	return kit.makePart(props)
end

-- The point on the ellipse `inset` studs inside the rainbow's outer edge, at angle `t` (0 east foot,
-- pi west foot).
local function onArc(arc, base: number, t: number, inset: number): Vector3
	return Vector3.new(arc.x + (arc.a - inset) * math.cos(t), base + (arc.h - inset) * math.sin(t), arc.z)
end

local function rainbow(kit, layout, parent: Instance)
	local arc, base = layout.arc, layout.base
	local m = Instance.new("Model")
	m.Name = "Rainbow"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- Feet a little into the ground.
	local t0 = -0.06
	for b = 1, arc.bands do
		local inset = (b - 0.5) * arc.band
		for i = 1, SEGMENTS do
			local a = onArc(arc, base, t0 + (math.pi - 2 * t0) * (i - 1) / SEGMENTS, inset)
			local c = onArc(arc, base, t0 + (math.pi - 2 * t0) * i / SEGMENTS, inset)
			ghost(kit, {
				Name = "Band" .. b,
				-- Long enough that the outer edges of neighbours meet.
				Size = Vector3.new(arc.depth, arc.band + 0.05, (c - a).Magnitude * 1.012 + 0.1),
				CFrame = CFrame.lookAt((a + c) / 2, c, Vector3.zAxis:Cross((c - a).Unit)),
				Color = RafterPieces.RAINBOW[b],
				Parent = m,
			})
		end
	end
	m.Parent = parent

	-- The crown: solid along its top.
	local walk = kit.folder("Crown", parent)
	local STEP = 6
	local x = arc.walkFrom
	local function top(at: number): Vector3
		local u = math.clamp((at - arc.x) / arc.a, -1, 1)
		return Vector3.new(at, base + arc.h * math.sqrt(1 - u * u), arc.z)
	end
	while x < arc.walkTo - 0.01 do
		local x1 = math.min(x + STEP, arc.walkTo)
		local a, c = top(x), top(x1)
		kit.makePart({
			Name = "CrownWalk",
			Size = Vector3.new(arc.depth, 1, (c - a).Magnitude + 0.3),
			CFrame = CFrame.lookAt((a + c) / 2, c) * CFrame.new(0, -0.45, 0),
			Transparency = 1,
			CastShadow = false,
			Parent = walk,
		})
		x = x1
	end
end

-- A slide home: `spec` is the layout's (points, width, speed, runOut), `style` its colours and sign.
-- Layer 4's Lightning Bolt (ThunderPieces) is one too.
function RafterPieces.slide(kit, spec, style, layout, parent: Instance, routeZones: Instance)
	local m = kit.folder(spec.name, parent)
	local half = spec.width / 2
	local function piece(a: Vector3, b: Vector3, isSlide: boolean, index: number)
		local length = (b - a).Magnitude + 0.7
		local cf = CFrame.lookAt((a + b) / 2, b)
		local bed = kit.makePart({
			Name = if isSlide then "Slide" else "RunOut",
			Size = Vector3.new(spec.width, 1, length),
			CFrame = cf * CFrame.new(0, -0.5, 0),
			Color = style.bed,
			Parent = m,
		})
		-- The run-out still carries you, gently, onto the meadow.
		bed:SetAttribute("SlideSpeed", if isSlide then spec.speed else spec.speed * 0.55)
		CollectionService:AddTag(bed, "Slide")
		local w = spec.width / #style.stripes
		for i, color in style.stripes do
			ghost(kit, {
				Name = "Stripe" .. i,
				Size = Vector3.new(w, 0.12, length),
				CFrame = cf * CFrame.new(-half + (i - 0.5) * w, 0.01, 0),
				Color = color,
				Parent = m,
			})
		end
		for _, side in { -1, 1 } do
			-- A cloud bolster each side, and an invisible fence over it: nobody bounces out.
			ghost(kit, {
				Name = "Bolster",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(length + 0.4, 2, 2),
				CFrame = cf * CFrame.new(side * (half + 0.6), 0.1, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = style.bolster,
				Parent = m,
			})
			kit.makePart({
				Name = "Fence",
				Size = Vector3.new(0.6, 7, length),
				CFrame = cf * CFrame.new(side * (half + 0.3), 3, 0),
				Transparency = 1,
				CanQuery = false,
				CastShadow = false,
				Parent = m,
			})
		end
		if index % 2 == 1 then
			local zone = kit.helperVolume(
				string.format("RouteZone_Slide%02d", index),
				cf * CFrame.new(0, 5, 0),
				Vector3.new(spec.width + 8, 22, 2 * length + 8),
				"RouteZone",
				routeZones,
				layout.index
			)
			zone:SetAttribute("Slide", true)
		end
	end
	local points = spec.points
	for i = 1, #points - 1 do
		piece(points[i], points[i + 1], true, i)
	end
	piece(points[#points], spec.runOut, false, #points)
	-- The sign over the start.
	local a, b = points[1], points[2]
	local d = ((b - a) * Vector3.new(1, 0, 1)).Unit
	local across = Vector3.new(-d.Z, 0, d.X) * (half + 1.6)
	kit.zoneArch(
		spec.name .. "Arch",
		{ a - across - Vector3.new(0, 0.5, 0), a + across - Vector3.new(0, 0.5, 0) },
		style.sign,
		style.title,
		"the fast way home, critter and all",
		parent,
		180
	)
end

-- `kit` is GrayboxBuilder's helpers: makePart, helperVolume, folder, zoneArch.
function RafterPieces.build(layout, layer: Instance, routeZones: Instance, kit)
	rainbow(kit, layout, layer)
	RafterPieces.slide(kit, layout.rainbowSlide, {
		bed = CLOUD,
		bolster = CLOUD,
		stripes = RafterPieces.RAINBOW,
		sign = Color3.fromRGB(246, 128, 142),
		title = "⬇ RAINBOW SLIDE",
	}, layout, layer, routeZones)
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			if pad.prism then
				local part = layer:FindFirstChild(zone.name):FindFirstChild(pad.name)
				part.Material = Enum.Material.Neon
				part.CastShadow = false
				part:SetAttribute("Phase", pad.prism)
				CollectionService:AddTag(part, "PrismBridge")
			end
		end
	end
end

return RafterPieces
