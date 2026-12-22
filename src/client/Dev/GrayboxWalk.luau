--[[
	GrayboxWalk: movement helpers for the Studio test bots (CarryTests, SkySpringTests and the rest):
	waiting with a timeout, standing on pads and walking flat ground. CourseTests jumps the courses.
]]

local RunService = game:GetService("RunService")

local GrayboxWalk = {}

local State = Enum.HumanoidStateType

local function step()
	return RunService.PreSimulation:Wait()
end

local function waitUntil(predicate, timeout)
	local start = os.clock()
	while not predicate() do
		if os.clock() - start > timeout then
			return false
		end
		step()
	end
	return true
end

local function isGrounded(humanoid)
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

local function topOf(part)
	return part.Position.Y + part.Size.Y / 2
end

-- True once the character is standing on pad b: a grounded state (not mid-jump; the floor reading
-- lags at takeoff), inside b's footprint, at standing height on b's top.
local function onPad(humanoid, root, b)
	local state = humanoid:GetState()
	if not (state == State.Landed or state == State.Running or state == State.RunningNoPhysics) then
		return false
	end
	local p = root.Position
	local half = b.Size / 2
	local inside = math.abs(p.X - b.Position.X) <= half.X and math.abs(p.Z - b.Position.Z) <= half.Z
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	return inside and math.abs(p.Y - (topOf(b) + standHeight)) < 1
end

-- Walk to a point; returns false on timeout or if the character drops more than 2 studs below
-- `surfaceAt(position)` (fell off the path).
local function walkTo(humanoid, root, point, surfaceAt, standHeight)
	local fell = false
	local reached = waitUntil(function()
		humanoid:MoveTo(point)
		local position = root.Position
		if position.Y < surfaceAt(position) + standHeight - 2 then
			fell = true
			return true
		end
		local flat = (position - point) * Vector3.new(1, 0, 1)
		return flat.Magnitude < 1.5
	end, 8)
	return reached and not fell
end

GrayboxWalk.step = step
GrayboxWalk.waitUntil = waitUntil
GrayboxWalk.isGrounded = isGrounded
GrayboxWalk.topOf = topOf
GrayboxWalk.walkTo = walkTo
GrayboxWalk.onPad = onPad

return GrayboxWalk
