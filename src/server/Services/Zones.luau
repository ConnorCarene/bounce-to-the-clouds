--[[
	Zones: point-in-volume tests against the tagged helper volumes in the map.

	Tags (set by the map; see docs/graybox-layer1.md):
	  RouteZone  - the climb, the safe path and the air gaps between them
	  CatchCloud - where falls off a layer end up
	  SafeZone   - the hub ground and the sky layers' landing ledges and Home decks, where the drop
	               rule doesn't apply and the Plot button works. A zone with the attribute
	               MaxFloorY only counts for players whose last floor was at or below that height
	               (the hub ground, not the layer-1 pads above it)

	Why math instead of Workspace:GetPartBoundsInBox: the helper volumes have CanQuery off so they
	never block raycasts (camera, clicks, ProximityPrompt line of sight), and spatial queries skip
	CanQuery-off parts. A point-in-box test against a few dozen tagged parts is cheap and exact for
	the box-shaped volumes we use. It handles rotated boxes (the sloped safe-path zones).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Zones = {}

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true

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

-- Inside a SafeZone that counts for a player whose last floor was at `lastFloorY`. A zone with
-- MaxFloorY (the hub ground) only counts if that floor was no higher than it, so standing on (or
-- jumping off) layer 1's raised pads above the hub ground doesn't count.
function Zones.inSafeZone(position: Vector3, lastFloorY: number?): boolean
	for _, zone in CollectionService:GetTagged("SafeZone") do
		if zone:IsA("BasePart") and Zones.containsPoint(zone, position) then
			local maxFloor = zone:GetAttribute("MaxFloorY")
			if maxFloor == nil or (lastFloorY ~= nil and lastFloorY <= maxFloor) then
				return true
			end
		end
	end
	return false
end

-- Whether `position` is in a SafeZone with a MaxFallIn attribute (the ground round the Loop's start) and
-- the player just came down onto `floorY` from a floor more than that many studs higher. Such a
-- landing is a fall off the course, however short, so the zone doesn't save the critter.
function Zones.fellIntoSafeZone(position: Vector3, previousFloorY: number?, floorY: number?): boolean
	if previousFloorY == nil or floorY == nil then
		return false
	end
	for _, zone in CollectionService:GetTagged("SafeZone") do
		if zone:IsA("BasePart") and Zones.containsPoint(zone, position) then
			local maxFall = zone:GetAttribute("MaxFallIn")
			if maxFall ~= nil and previousFloorY - floorY > maxFall then
				return true
			end
		end
	end
	return false
end

-- The raycast hit on the floor right under a character, or nil if it's in the air.
function Zones.floorHit(character: Model, root: BasePart): RaycastResult?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	floorParams.FilterDescendantsInstances = { character }
	local reach = humanoid.HipHeight + root.Size.Y / 2 + Config.Carry.FloorProbe
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), floorParams)
end

-- The top of the floor right under a character, or nil if it's in the air.
function Zones.floorBelow(character: Model, root: BasePart): number?
	local hit = Zones.floorHit(character, root)
	return hit and hit.Position.Y
end

return Zones
