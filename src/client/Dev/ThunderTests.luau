--[[
	ThunderTests: Studio-only checks for layer 4 (docs/layer4-thunder-shelf.md).

	Start with the LocalPlayer attribute ThunderTestRun (see RunJumpTrials); ThunderTestOnly = "a,b"
	runs only those tests. Results are saved after every test to ThunderTestResults (JSON);
	ThunderTestStatus is "running" or "done". Every test has its own hard timeout.

	Loop, Spur, Summit   every jump and drum of the zone, in order, each from the pad before it, two
	             tries each, with the wind blowing as it does
	wind         stood still in the first wind lane for two beats: how far it pushes you in the open
	             and behind the crate
	slide        down the Lightning Bolt: how long, and where you end up
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local CarryTests = require(script.Parent.CarryTests)
local CourseTests = require(script.Parent.CourseTests)

local ThunderTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local layout = Layouts.Layer4

local step, round = CourseTests.step, CourseTests.round

-- How far the wind moves you in one whole beat, standing on `pad` at x, z.
local function drift(pad, x: number, z: number): number
	local _, root = CourseTests.standOn(layout, pad, Vector3.new(x, 0, z), -Vector3.zAxis)
	task.wait(0.4)
	local from = root.Position
	local far = 0
	local start = os.clock()
	while os.clock() - start < Config.Gusts.Period do
		step()
		far = math.max(far, ((root.Position - from) * Vector3.new(1, 0, 1)).Magnitude)
	end
	return round(far)
end

local tests = {
	{ name = "Loop", timeout = 150, run = CourseTests.course(layout, "Loop") },
	{ name = "Spur", timeout = 200, run = CourseTests.course(layout, "Spur") },
	{ name = "Summit", timeout = 200, run = CourseTests.course(layout, "Summit") },
	{
		name = "wind",
		timeout = 30,
		run = function(result)
			local w = layout.windbreaks[1]
			local pad
			for _, p in layout.zones[1].pads do
				if "Windbreak_" .. p.name == w.name then
					pad = p
				end
			end
			-- (That lane blows south; the crate is on the pad's north edge.)
			result.open = drift(pad, pad.x - 4.5, pad.z - 3)
			result.sheltered = drift(pad, w.x, w.z + 3.2)
			return result.open > 4 and result.sheltered < 1
		end,
	},
	{
		name = "slide",
		timeout = 40,
		run = function(result)
			local spec = layout.lightningSlide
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

function ThunderTests.runAll(only: { string }?)
	CourseTests.run("Thunder", tests, only)
end

return ThunderTests
