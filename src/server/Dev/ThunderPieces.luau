--[[
	ThunderPieces: layer 4's own gameplay parts (Layouts.Layer4, docs/layer4-thunder-shelf.md), built
	into its graybox folder by GrayboxBuilder like RafterPieces is for layer 3:

	  drums        the pads with a `hopTo` become Bouncers that throw you onto the next pad
	  WindLanes    invisible boxes the wind blows through (tag WindLane, src/client/Movement/WindLanes)
	  Windbreaks   solid crates to stand behind
	  LightningSlide  the Summit's way down: RafterPieces.slide in the floor's colours

	Studio-only developer tool.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeadowClimbs = require(ReplicatedStorage.Shared.MeadowClimbs)
local RafterPieces = require(script.Parent.RafterPieces)

local ThunderPieces = {}

local MINT = Color3.fromRGB(124, 245, 210)
local PALE = Color3.fromRGB(214, 255, 242)
local STORM = Color3.fromRGB(122, 102, 153)

local function drums(layout, layer: Instance)
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			if pad.hopTo then
				local part = (layer :: any)[zone.name][pad.name]
				part:SetAttribute("HopTo", pad.hopTo)
				part:SetAttribute("HopUp", MeadowClimbs.tossSpeed(pad.hopTo.Y - pad.top))
				part:SetAttribute("SoftLand", true)
				CollectionService:AddTag(part, "Bouncer")
			end
		end
	end
end

local function windLanes(kit, layout, layer: Instance)
	local f = kit.folder("WindLanes", layer)
	for _, lane in layout.windLanes do
		local size = lane.max - lane.min
		-- The box's own Z runs along the wind.
		local along = if lane.dir.X ~= 0 then size.X else size.Z
		local across = if lane.dir.X ~= 0 then size.Z else size.X
		local middle = (lane.min + lane.max) / 2
		local part = kit.makePart({
			Name = lane.name,
			Size = Vector3.new(across, size.Y, along),
			CFrame = CFrame.lookAt(middle, middle + lane.dir),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = f,
		})
		part:SetAttribute("Push", lane.push)
		part:SetAttribute("Offset", lane.offset)
		CollectionService:AddTag(part, "WindLane")
	end
	local breaks = kit.folder("Windbreaks", layer)
	for _, w in layout.windbreaks do
		kit.makePart({
			Name = w.name,
			Size = Vector3.new(w.size, w.tall, w.size),
			Position = Vector3.new(w.x, w.top + w.tall / 2, w.z),
			Color = Color3.fromRGB(201, 155, 115),
			Parent = breaks,
		})
	end
end

-- `kit` is GrayboxBuilder's helpers: makePart, helperVolume, folder, zoneArch.
function ThunderPieces.build(layout, layer: Instance, routeZones: Instance, kit)
	drums(layout, layer)
	windLanes(kit, layout, layer)
	RafterPieces.slide(kit, layout.lightningSlide, {
		bed = MINT,
		bolster = STORM,
		stripes = { MINT, MINT, PALE, MINT, MINT },
		sign = MINT,
		title = "⬇ LIGHTNING BOLT",
	}, layout, layer, routeZones)
end

return ThunderPieces
