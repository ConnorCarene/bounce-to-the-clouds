--[[
	GrayboxWalk: Studio-only check that the layer-1 graybox can be completed with plain jumps.

	It turns JumpAssist off (no coyote time, no buffer), puts the character on the start pad, then for
	each jump runs toward the next pad and jumps 0.5 studs before the edge, the way a player who jumps
	a little early would. The jump is the engine's normal one, requested with
	Humanoid:ChangeState(Jumping): the core control scripts overwrite script writes to Humanoid.Jump. After the critter ledge it walks the safe path home to the plaza. Each step
	has a timeout; nothing waits forever. The gap and rise of each jump are measured from the parts.
	The path and lane come from Shared.Layouts, so the bot follows the layout as built.

	Results go to the LocalPlayer attribute GrayboxWalkResults (JSON); GrayboxWalkStatus is "running"
	or "done". Start it with the LocalPlayer attribute GrayboxWalkRun (see RunJumpTrials).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local JumpAssist = require(script.Parent.Parent.Movement.JumpAssist)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local GrayboxWalk = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType

local CLIMB = {
	"Climb00_Start",
	"Climb01",
	"Climb02",
	"Climb03",
	"Climb04",
	"Climb05_Twist",
	"Climb06_CritterLedge",
}
local JUMP_EARLY = 0.5 -- studs before the edge
local STEP_TIMEOUT = 5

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

-- Direction (unit axis) and gap from pad a to pad b, measured from the parts.
local function jumpGeometry(a, b)
	local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
	local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
	local candidates = {
		{ dir = Vector3.xAxis, gap = bMin.X - aMax.X, edge = aMax.X },
		{ dir = -Vector3.xAxis, gap = aMin.X - bMax.X, edge = aMin.X },
		{ dir = Vector3.zAxis, gap = bMin.Z - aMax.Z, edge = aMax.Z },
		{ dir = -Vector3.zAxis, gap = aMin.Z - bMax.Z, edge = aMin.Z },
	}
	table.sort(candidates, function(x, y)
		return x.gap > y.gap
	end)
	return candidates[1]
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

-- One jump from pad a to pad b. Returns a result table.
local function jump(humanoid, root, a, b)
	local geo = jumpGeometry(a, b)
	local axisValue = function(position)
		return position:Dot(geo.dir)
	end
	local edgeAlong = geo.edge * (if geo.dir.X + geo.dir.Z > 0 then 1 else -1)
	local jumpAt = edgeAlong - JUMP_EARLY
	local result = { from = a.Name, to = b.Name, gap = geo.gap, rise = topOf(b) - topOf(a), ok = false }

	-- Line up with the next pad's center on the cross axis, then run toward it.
	local target = Vector3.new(b.Position.X, topOf(b), b.Position.Z)
	humanoid:MoveTo(target)
	local jumped = false
	local takeoffAlong = nil
	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == State.Jumping and not takeoffAlong then
			takeoffAlong = axisValue(root.Position)
		end
	end)
	local start = os.clock()
	local trace = {}
	local finished = waitUntil(function()
		humanoid:MoveTo(target)
		local p = root.Position
		table.insert(
			trace,
			string.format(
				"%.2f,%.2f,%.2f %s %s",
				p.X,
				p.Y,
				p.Z,
				humanoid:GetState().Name,
				tostring(isGrounded(humanoid))
			)
		)
		if not jumped and axisValue(root.Position) >= jumpAt then
			jumped = true
		end
		if jumped and not takeoffAlong and isGrounded(humanoid) then
			-- The engine's normal jump. Script writes to Humanoid.Jump are overridden by the core
			-- control scripts (measured), so ask for the Jumping state directly.
			humanoid:ChangeState(State.Jumping)
		end
		if takeoffAlong and isGrounded(humanoid) and onPad(humanoid, root, b) then
			result.ok = true
			return true
		end
		return root.Position.Y < math.min(topOf(a), topOf(b)) - 4
	end, STEP_TIMEOUT)
	connection:Disconnect()
	if not result.ok then
		result.trace = trace
	end
	result.timedOut = not finished
	result.takeoffBeforeEdge = takeoffAlong and (edgeAlong - takeoffAlong) or nil
	result.seconds = os.clock() - start
	return result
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

-- Height of a polyline (a safe path's centerline) at the point nearest to `position`, ignoring
-- height when finding the nearest point.
local function pathSurface(points)
	return function(position)
		local flatP = Vector3.new(position.X, 0, position.Z)
		local best, bestY = math.huge, points[1].Y
		for index = 1, #points - 1 do
			local a, b = points[index], points[index + 1]
			local fa, fb = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
			local ab = fb - fa
			local t = math.clamp((flatP - fa):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
			local d = (flatP - (fa + ab * t)).Magnitude
			if d < best then
				best, bestY = d, a.Y + (b.Y - a.Y) * t
			end
		end
		return bestY
	end
end

-- Walks through `points` in order, checking the character stays on `surfaceAt` (default: the
-- polyline itself). walkTo gives each leg 8 s, so long legs are split into steps of at most 40 studs.
local function walkPath(humanoid, root, points, standHeight, surfaceAt)
	surfaceAt = surfaceAt or pathSurface(points)
	for _, point in points do
		local from = root.Position
		local flatDistance = ((point - from) * Vector3.new(1, 0, 1)).Magnitude
		local steps = math.max(1, math.ceil(flatDistance / 40))
		for stepIndex = 1, steps do
			if not walkTo(humanoid, root, from:Lerp(point, stepIndex / steps), surfaceAt, standHeight) then
				return false
			end
		end
	end
	return true
end

-- Layer 1's safe path surface, for older callers (nil in layout B, which has no safe path).
local safePath = Layouts.Layer1.safePath
local surfaceAt = if safePath then pathSurface(safePath.points) else nil

-- Shared with other Studio tests (CarryTests).
GrayboxWalk.CLIMB = CLIMB
GrayboxWalk.step = step
GrayboxWalk.waitUntil = waitUntil
GrayboxWalk.isGrounded = isGrounded
GrayboxWalk.topOf = topOf
GrayboxWalk.jump = jump
GrayboxWalk.walkTo = walkTo
GrayboxWalk.surfaceAt = surfaceAt
GrayboxWalk.pathSurface = pathSurface
GrayboxWalk.walkPath = walkPath
GrayboxWalk.onPad = onPad

function GrayboxWalk.run(runs)
	task.spawn(function()
		player:SetAttribute("GrayboxWalkStatus", "running")
		local layer = Workspace:WaitForChild("Graybox", 10):WaitForChild("Layer1_MeadowHills", 10)
		local climbFolder = layer:WaitForChild("Climb", 10)
		local pads = {}
		for _, name in CLIMB do
			table.insert(pads, climbFolder:WaitForChild(name, 10))
		end
		local character = player.Character or player.CharacterAdded:Wait()
		local humanoid = character:WaitForChild("Humanoid")
		local root = character:WaitForChild("HumanoidRootPart")
		local standHeight = humanoid.HipHeight + root.Size.Y / 2

		JumpAssist.setEnabled(false)
		local results = { runs = {} }
		for _ = 1, runs or 3 do
			local run = { jumps = {}, climbOk = true }
			local start = pads[1]
			local position = Vector3.new(start.Position.X, topOf(start) + standHeight + 0.05, start.Position.Z + 3)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(position, position - Vector3.zAxis)
			humanoid:MoveTo(position)
			waitUntil(function()
				return isGrounded(humanoid) and humanoid:GetState() ~= State.Landed
			end, 3)
			task.wait(0.3)

			local climbStart = os.clock()
			for index = 1, #pads - 1 do
				local jumpResult = jump(humanoid, root, pads[index], pads[index + 1])
				table.insert(run.jumps, jumpResult)
				if not jumpResult.ok then
					run.climbOk = false
					break
				end
			end
			run.climbSeconds = os.clock() - climbStart

			if run.climbOk then
				local homeStart = os.clock()
				local layout = Layouts.Layer1
				run.homeOk = walkPath(humanoid, root, layout.safePath.points, standHeight)
					and walkPath(humanoid, root, layout.safeLane, standHeight, function()
						return layout.base
					end)
				run.homeSeconds = os.clock() - homeStart
			end
			humanoid:MoveTo(root.Position)
			table.insert(results.runs, run)
			task.wait(0.5)
		end
		JumpAssist.setEnabled(true)
		player:SetAttribute("GrayboxWalkResults", HttpService:JSONEncode(results))
		player:SetAttribute("GrayboxWalkStatus", "done")
	end)
end

return GrayboxWalk
