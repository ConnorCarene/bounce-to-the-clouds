--[[
	ClimbPieces: floor 1's Spur and Summit climbs (Layouts.Layer1.climbs, docs/floor1-climbs.md) as
	parts in Workspace.Graybox: the pads with their route zones, bounce clouds, giving-way clouds, mill
	wheel, lift clouds and checkpoint order. ClimbDresser gives them their look.

	`build` replaces what an earlier run made (attribute Climb) and touches nothing else, so it works on
	the saved map as well as at the end of a build. GrayboxBuilder calls it, with its own part makers as
	`kit`. Studio-only developer tool.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeadowClimbs = require(ReplicatedStorage.Shared.MeadowClimbs)

local ClimbPieces = {}

-- The Spur's mill wheel (Layouts.Layer1.wheel): seats that ride round it level, turned on each player's
-- device by src/client/Movement/MillWheel. Built where they are at time 0.
local function buildWheel(spec, layout, parent: Instance, routeZones: Instance, kit): Model
	local w = MeadowClimbs.Wheel
	local frame = CFrame.new(spec.x, spec.y, spec.z) * CFrame.Angles(0, spec.yaw, 0)
	-- Seats rise on the frame's left: that has to be the side you come from.
	if spec.dir < 0 then
		frame *= CFrame.Angles(0, math.pi, 0)
	end
	local wheel = Instance.new("Model")
	wheel.Name = "MillWheel"
	wheel.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	wheel.WorldPivot = frame
	wheel:SetAttribute("Frame", frame)
	wheel:SetAttribute("Radius", w.radius)
	wheel:SetAttribute("Speed", w.speed)
	for i = 1, w.platforms do
		local a = math.rad((i - 1) * 360 / w.platforms)
		local seat = Instance.new("Model")
		seat.Name = "Seat" .. i
		seat:SetAttribute("Angle", math.deg(a))
		seat.PrimaryPart = kit.makePart({
			Name = "Floor",
			Size = Vector3.new(w.platform, 1, w.platform),
			CFrame = frame * CFrame.new(w.radius * math.cos(a), w.radius * math.sin(a) - 0.5, 0),
			Color = kit.colors.plank,
			Material = Enum.Material.WoodPlanks,
			Parent = seat,
		})
		seat.Parent = wheel
	end
	wheel.Parent = parent
	CollectionService:AddTag(wheel, "MillWheel")
	local reach = 2 * (w.radius + w.platform)
	kit.helperVolume(
		"RouteZone_MillWheel",
		frame * CFrame.new(0, 5, 0),
		Vector3.new(reach + 16, reach + 14, 30),
		"RouteZone",
		routeZones,
		layout.index
	):SetAttribute("Climb", true)
	return wheel
end

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:GetAttribute("Climb") then
			child:Destroy()
		end
	end
end

function ClimbPieces.build(layout, layer: Instance, kit)
	local routeZones = (layer :: any).RouteZones
	clear(routeZones)
	for i, climb in layout.climbs do
		local gate, zone = layout.gates[i], layout.zones[i + 1]
		local folder = (layer :: any)[zone.name]
		clear(folder)
		local byName = { [gate.name] = gate }
		kit.tagCheckpoint((layer :: any).Gates[gate.name], layout.index, zone.name)
		for _, pad in climb.pads do
			byName[pad.name] = pad
			local part = kit.buildPad(pad, layout, folder)
			part:SetAttribute("Climb", true)
			part:SetAttribute("Zone", zone.name)
			part:SetAttribute("Band", pad.band)
			if pad.checkpoint then
				kit.tagCheckpoint(part, layout.index, zone.name)
				part:SetAttribute("LiftApproach", pad.approach)
			end
			if pad.hopTo then
				part:SetAttribute("HopTo", pad.hopTo)
				part:SetAttribute("HopUp", MeadowClimbs.tossSpeed(pad.hopTo.Y - pad.top))
				part:SetAttribute("SoftLand", true)
				CollectionService:AddTag(part, "Bouncer")
			end
			if pad.puff then
				CollectionService:AddTag(part, "PuffStone")
			end
			kit.jumpZone("RouteZone_" .. pad.name, byName[pad.from], pad, routeZones, layout.index)
				:SetAttribute("Climb", true)
		end
		local ledge = zone.ledge
		kit.jumpZone("RouteZone_To" .. ledge.name, byName[ledge.from], ledge, routeZones, layout.index)
			:SetAttribute("Climb", true)
		if climb.wheel then
			buildWheel(climb.wheel, layout, folder, routeZones, kit):SetAttribute("Climb", true)
		end
		local lift = kit.buildLift(layout.liftClouds[i], layout, folder, "☁ LIFT BACK UP")
		lift:SetAttribute("Climb", true)
		-- Over the head of whoever stands on it, and not read from across the island.
		lift.Label.StudsOffset = Vector3.new(0, 8, 0)
		lift.Label.MaxDistance = 120
	end
	kit.orderCheckpoints(layout, layer)
end

return ClimbPieces
