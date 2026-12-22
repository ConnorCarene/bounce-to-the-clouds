--[[
	RaftersTests: Studio-only checks for layer 3 (docs/layer3-rainbow-rafters.md) and the double jump.

	Start with the LocalPlayer attribute RaftersTestRun (see RunJumpTrials); RaftersTestOnly = "a,b"
	runs only those tests. Results are saved after every test to RaftersTestResults (JSON);
	RaftersTestStatus is "running" or "done". Every test has its own hard timeout, and every jump its
	own few seconds. The first jumps are the engine's (ChangeState), the second DoubleJump's own press.

	doubleJump   how high one and two jumps go; a third press does nothing; locked, neither does a second
	Loop, Spur, Summit   every jump and bridge of the zone, in order, each from the pad before it
	             (double jumps only on Double bands, sprint only on Sprint bands), two tries each
	slide        down the Rainbow Slide: how long, and where you end up
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layouts = require(ReplicatedStorage.Shared.Layouts)
local CarryTests = require(script.Parent.CarryTests)
local CourseTests = require(script.Parent.CourseTests)
local DoubleJump = require(script.Parent.Parent.Movement.DoubleJump)

local RaftersTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local State = Enum.HumanoidStateType
local layout = Layouts.Layer3

local step, round, grounded, dev = CourseTests.step, CourseTests.round, CourseTests.grounded, CourseTests.dev

-- Jumps in place: `presses` more presses, each just past the top. Returns the highest the feet got.
local function jumpHeight(presses: number): (number, number)
	local pad = layout.landing
	local humanoid, root, stand = CourseTests.standOn(layout, pad, Vector3.new(pad.x, 0, pad.z), -Vector3.zAxis)
	task.wait(0.4)
	humanoid:ChangeState(State.Jumping)
	local start, peak, done = os.clock(), 0, 0
	local pressedAt = 0
	while os.clock() - start < 3 do
		step()
		local air = os.clock() - start
		peak = math.max(peak, root.Position.Y - stand - pad.top)
		if presses > 0 and air > 0.15 and root.AssemblyLinearVelocity.Y < 2 and os.clock() - pressedAt > 0.2 then
			pressedAt = os.clock()
			presses -= 1
			if DoubleJump.onPress() then
				done += 1
			end
		end
		if air > 0.3 and grounded(humanoid) then
			break
		end
	end
	return round(peak), done
end

local tests = {
	{
		name = "doubleJump",
		timeout = 30,
		run = function(result)
			dev("DoubleJump", false)
			result.lockedPeak, result.lockedPresses = jumpHeight(1)
			dev("DoubleJump", true)
			result.single = jumpHeight(0)
			result.double, result.used = jumpHeight(1)
			result.triple, result.usedOfTwo = jumpHeight(2)
			return result.lockedPresses == 0 and result.used == 1 and result.usedOfTwo == 1 and result.double > 13.5
		end,
	},
	{ name = "Loop", timeout = 150, run = CourseTests.course(layout, "Loop") },
	{ name = "Spur", timeout = 200, run = CourseTests.course(layout, "Spur") },
	{ name = "Summit", timeout = 200, run = CourseTests.course(layout, "Summit") },
	{
		name = "slide",
		timeout = 40,
		run = function(result)
			local spec = layout.rainbowSlide
			local a, b = spec.points[1], spec.points[2]
			local dir = ((b - a) * Vector3.new(1, 0, 1)).Unit
			local humanoid, root = H.character()
			player:RequestStreamAroundAsync(a, 5)
			H.teleport(a - dir * 5 + Vector3.new(0, H.standHeight(humanoid, root) + 0.5, 0), dir)
			task.wait(1)
			humanoid:MoveTo(b)
			local start, widest = os.clock(), 0
			while os.clock() - start < 25 do
				step()
				local p = root.Position
				local best = math.huge
				for _, q in spec.points do
					best = math.min(best, (p - q).Magnitude)
				end
				widest = math.max(widest, best)
				if (p - spec.runOut).Magnitude < 16 or p.Y < layout.base - 10 then
					break
				end
			end
			result.seconds = round(os.clock() - start)
			result.farthestOff = round(widest)
			task.wait(1.5)
			local p = root.Position
			result.endsAt = { round(p.X), round(p.Y - layout.base), round(p.Z) }
			result.fromRunOut = round((p - spec.runOut).Magnitude)
			return p.Y > layout.base - 2 and result.fromRunOut < 45
		end,
	},
}

function RaftersTests.runAll(only: { string }?)
	CourseTests.run("Rafters", tests, only)
end

return RaftersTests
