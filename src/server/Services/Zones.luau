--[[
	Zones: point-in-volume tests against the tagged helper volumes in the map.

	Tags (set by the map; see docs/graybox-layer1.md):
	  RouteZone  - the climb, the safe path and the air gaps between them
	  CatchCloud - where falls off a layer end up
	  SafeZone   - the hub ground, where the drop rule doesn't apply. A zone with the attribute
	               MaxFloorY only counts for players whose last floor was at or below that height
	               (the hub ground, not the layer-1 pads above it)

	Why math instead of Workspace:GetPartBoundsInBox: the helper volumes have CanQuery off so they
	never block raycasts (camera, clicks, ProximityPrompt line of sight), and spatial queries skip
	CanQuery-off parts. A point-in-box test against a few dozen tagged parts is cheap and exact for
	the box-shaped volumes we use. It handles rotated boxes (the sloped safe-path zones).
]]

local CollectionService = game:GetService("CollectionService")

local Zones = {}

-- True if `point` is inside the box `part` (any rotation). `margin` grows the box on every side.
function Zones.containsPoint(part: BasePart, point: Vector3, margin: number?): boolean
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2 + Vector3.one * (margin or 0)
	return math.abs(localPoint.X) <= half.X and math.abs(localPoint.Y) <= half.Y and math.abs(localPoint.Z) <= half.Z
end

-- True if `point` is inside any part with `tag`.
function Zones.inTagged(tag: string, point: Vector3): boolean
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and Zones.containsPoint(instance, point) then
			return true
		end
	end
	return false
end

-- The first part with `tag` that contains `point`, or nil.
function Zones.taggedAt(tag: string, point: Vector3): BasePart?
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and Zones.containsPoint(instance, point) then
			return instance
		end
	end
	return nil
end

-- True if `point` is directly above any part with `tag`: inside its footprint (local X/Z) and
-- higher than its top. Used to tell "falling into a catch cloud" from "off the route".
function Zones.aboveTagged(tag: string, point: Vector3): boolean
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") then
			local localPoint = instance.CFrame:PointToObjectSpace(point)
			local half = instance.Size / 2
			if math.abs(localPoint.X) <= half.X and math.abs(localPoint.Z) <= half.Z and localPoint.Y > half.Y then
				return true
			end
		end
	end
	return false
end

return Zones
