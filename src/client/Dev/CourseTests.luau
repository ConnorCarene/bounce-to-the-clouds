--[[
	CourseTests: Studio-only checks that every jump of a layer's stages can be made, from the course data
	(Shared.Layouts), so they follow the map as it's built.

	Start with the LocalPlayer attribute CourseTestRun (see RunJumpTrials); CourseTestOnly = "a,b" runs
	only those tests. Results are saved after every test to CourseTestResults (JSON); CourseTestStatus
	is "running" or "done". Every test has a hard timeout, and every jump its own few seconds.

	L1_Loop, L2_Loop, L2_Spur, L2_Summit   every jump and bridge of the zone, in order, each from the pad
	             before it (sprint only on Sprint bands, double jumps only on Double bands), two tries each
	L1_LoopCarry   the same with a critter on your head: it must not drop

	Layer 1's Spur and Summit have no stages yet. Layer 3's are in RaftersTests, which uses `course` too.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)
local CarryTests = require(script.Parent.CarryTests)
local DoubleJump = require(script.Parent.Parent.Movement.DoubleJump)
local PrismBridges = require(script.Parent.Parent.Movement.PrismBridges)
local Sprint = require(script.Parent.Parent.Movement.Sprint)

local CourseTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local State = Enum.HumanoidStateType
local TRIES = 2

local function step()
	return RunService.PreSimulation:Wait()
end

local function round(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

local function dev(ability: string, on: boolean)
	ReplicatedStorage.Remotes:WaitForChild("DevSetAbility"):FireServer(ability, "dev", on)
	local start = os.clock()
	while (player:GetAttribute("Can" .. ability) == true) ~= on and os.clock() - start < 3 do
		step()
	end
end

local function grounded(humanoid: Humanoid): boolean
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

-- The built part of a pad, once it has streamed in.
local function built(layout, name: string): BasePart?
	local start = os.clock()
	repeat
		local folder = Workspace:FindFirstChild("Graybox") and Workspace.Graybox:FindFirstChild(layout.folder)
		local found = folder and folder:FindFirstChild(name, true)
		if found and found:IsA("BasePart") then
			return found
		end
		step()
	until os.clock() - start > 6
	return nil
end

local function within(pad, p: Vector3, inset: number): Vector3
	local hx, hz = math.max(pad.sx / 2 - inset, 0), math.max(pad.sz / 2 - inset, 0)
	return Vector3.new(math.clamp(p.X, pad.x - hx, pad.x + hx), pad.top, math.clamp(p.Z, pad.z - hz, pad.z + hz))
end

local function over(pad, p: Vector3, margin: number): boolean
	return math.abs(p.X - pad.x) <= pad.sx / 2 + margin and math.abs(p.Z - pad.z) <= pad.sz / 2 + margin
end

local function standOn(layout, pad, at: Vector3, look: Vector3): (Humanoid, BasePart, number)
	local humanoid, root = H.character()
	player:RequestStreamAroundAsync(at, 5)
	built(layout, pad.name)
	local stand = H.standHeight(humanoid, root)
	H.teleport(Vector3.new(at.X, pad.top + stand + 0.1, at.Z), look)
	return humanoid, root, stand
end

-- One jump (or bridge) from pad `a` to pad `b`. Returns whether it landed, and what happened.
local function hop(layout, a, b): (boolean, string)
	local band = ObbyKit.Bands[b.band]
	local takeoff = within(a, Vector3.new(b.x, 0, b.z), 0.6)
	local goal = within(b, takeoff, 1.5)
	local flat = (goal - takeoff) * Vector3.new(1, 0, 1)
	local dir = flat.Unit
	-- As much run-up as the pad has.
	local from = within(a, takeoff - dir * 20, 1.2)
	local humanoid, root, stand = standOn(layout, a, from, dir)
	if not built(layout, b.name) then
		return false, "not built"
	end
	task.wait(0.25)
	if band.walk then
		-- Step onto a bridge just after it comes back; off one before it goes.
		local phase = b.prism or a.prism
		if b.prism then
			local start = os.clock()
			local was = true
			while os.clock() - start < 2 * Config.PrismBridge.Period do
				local now = PrismBridges.state(phase, Workspace:GetServerTimeNow())
				if now and not was then
					break
				end
				was = now
				step()
			end
			humanoid:MoveTo(Vector3.new(b.x, 0, b.z) + dir * (math.max(b.sx, b.sz) / 2 + 2))
		end
		local start = os.clock()
		-- (The bridge and the pad after it are walked as one: see the course test.)
		while os.clock() - start < 3 do
			step()
			local p = root.Position
			if
				(Vector3.new(b.x, 0, b.z) - Vector3.new(p.X, 0, p.Z)).Magnitude < 1.5
				or not over(a, p, 1) and over(b, p, 0)
			then
				return math.abs(p.Y - stand - b.top) < 1.5, "walked"
			end
			if p.Y < b.top - 6 then
				return false, "fell"
			end
		end
		return false, "timeout"
	end
	local sprint = string.sub(b.band, 1, 6) == "Sprint"
	Sprint.setHeld(sprint)
	humanoid:MoveTo(goal + dir * 6)
	local start = os.clock()
	local jumpedAt: number? = nil
	local doubled = false
	local peak = -math.huge
	local result, note = false, "timeout"
	while os.clock() - start < 5 do
		local dt = step()
		local p, v = root.Position, root.AssemblyLinearVelocity
		local feet = p.Y - stand
		peak = math.max(peak, feet)
		if not jumpedAt then
			if not over(a, p + v * dt * 1.5, -0.2) then
				jumpedAt = os.clock()
				humanoid:ChangeState(State.Jumping)
			end
			continue
		end
		local air = os.clock() - jumpedAt
		if band.double and not doubled and air > 0.14 and v.Y < 4 then
			doubled = DoubleJump.onPress()
		end
		-- Hold off beside the pad until your feet are over it, then go in; steer to its middle.
		if feet < b.top - 0.1 and v.Y > 0 then
			local edge = within(b, takeoff, 0) - dir * 1.8
			humanoid:MoveTo(Vector3.new(edge.X, p.Y, edge.Z))
		else
			humanoid:MoveTo(Vector3.new(goal.X, p.Y, goal.Z))
		end
		if air > 0.2 and grounded(humanoid) then
			-- FloorMaterial reports the floor a stud or so before touchdown: let it settle, then measure.
			task.wait(0.15)
			p = root.Position
			feet = p.Y - stand
			result = over(b, p, 1) and math.abs(feet - b.top) < 1
			note = if result then "landed" else string.format("landed off it, %.1f from its top", feet - b.top)
			break
		end
		if feet < math.min(a.top, b.top) - 8 then
			note = string.format("fell (peak %.1f, needed %.1f)", peak - a.top, b.top - a.top)
			break
		end
	end
	if band.double and not doubled then
		note ..= ", no double"
	end
	Sprint.setHeld(false)
	humanoid:MoveTo(root.Position)
	return result, note
end

-- A zone's jumps in order, as { from, to } pads. Layer 1's Loop is its `climb`, a plain row of Safe
-- stones; everywhere else a pad says which pad it's jumped to from. Pads with no `from` (a stage that
-- isn't built yet) have no jumps.
local function jumpsOf(layout, zoneName: string): { any }
	local list = {}
	if layout.index == 1 and zoneName == "Loop" then
		for i = 2, #layout.climb do
			local pad = table.clone(layout.climb[i])
			pad.band = pad.band or "Safe"
			table.insert(list, { layout.climb[i - 1], pad })
		end
		return list
	end
	local byName = if layout.landing then { [layout.landing.name] = layout.landing } else {}
	for _, zone in layout.zones do
		for _, pad in zone.pads do
			byName[pad.name] = pad
		end
	end
	for _, zone in layout.zones do
		if zone.name == zoneName then
			for _, pad in zone.pads do
				if pad.from then
					table.insert(list, { byName[pad.from], pad })
				end
			end
		end
	end
	return list
end

-- A test's run(): every jump of a zone, TRIES tries each. With `carry`, a critter comes along and must
-- still be there at the end.
local function course(layout, zoneName: string, carry: boolean?)
	return function(result): boolean
		local before = H.counts()
		if carry and not H.grab(layout.index) then
			result.error = "couldn't catch a critter to carry"
			return false
		end
		result.jumps, result.firstTry, result.failed = 0, 0, {}
		for _, pair in jumpsOf(layout, zoneName) do
			local from, pad = pair[1], pair[2]
			-- Off a bridge onto its far pad: covered by walking the bridge.
			if ObbyKit.Bands[pad.band].walk and not pad.prism then
				continue
			end
			result.jumps += 1
			local ok, note = false, ""
			for try = 1, TRIES do
				ok, note = hop(layout, from, pad)
				if ok then
					result.firstTry += if try == 1 then 1 else 0
					break
				end
			end
			if not ok then
				table.insert(result.failed, pad.name .. " (" .. pad.band .. "): " .. note)
			end
		end
		if carry then
			result.stillCarrying = H.carrying() ~= nil
			result.dropDelta = H.counts().drops - before.drops
			return #result.failed == 0 and result.stillCarrying and result.dropDelta == 0
		end
		return #result.failed == 0
	end
end

-- Runs `tests` in the background, saving to the player attributes <prefix>TestResults and <prefix>TestStatus.
local function runAll(prefix: string, tests, only: { string }?)
	task.spawn(function()
		local results = { tests = {}, startedAt = os.time() }
		local function save(status: string)
			player:SetAttribute(prefix .. "TestResults", HttpService:JSONEncode(results))
			player:SetAttribute(prefix .. "TestStatus", status)
		end
		save("running")
		dev("Sprint", true)
		dev("DoubleJump", true)
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			H.ensureEmpty()
			local result: { [string]: any } = { name = test.name }
			local finished, passed = false, false
			local thread = task.spawn(function()
				local ok, value = pcall(test.run, result)
				passed = ok and value == true
				if not ok then
					result.error = tostring(value)
				end
				finished = true
			end)
			local start = os.clock()
			while not finished and os.clock() - start < test.timeout do
				step()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
			end
			result.passed = passed and finished
			result.seconds = result.seconds or round(os.clock() - start)
			table.insert(results.tests, result)
			save("running")
		end
		Sprint.setHeld(false)
		H.ensureEmpty()
		H.teleport(Vector3.new(0, 4, 0))
		save("done")
	end)
end

local L1, L2 = Layouts.Layer1, Layouts.Layer2
local tests = {
	{ name = "L1_Loop", timeout = 200, run = course(L1, "Loop") },
	{ name = "L1_LoopCarry", timeout = 220, run = course(L1, "Loop", true) },
	{ name = "L2_Loop", timeout = 200, run = course(L2, "Loop") },
	{ name = "L2_Spur", timeout = 300, run = course(L2, "Spur") },
	{ name = "L2_Summit", timeout = 400, run = course(L2, "Summit") },
}

-- Shared with RaftersTests.
CourseTests.step = step
CourseTests.round = round
CourseTests.dev = dev
CourseTests.grounded = grounded
CourseTests.standOn = standOn
CourseTests.course = course
CourseTests.run = runAll

function CourseTests.runAll(only: { string }?)
	-- Layer 2 needs its Bounce, or the height ceiling sends you back down.
	local bounce = Config.World.Layers[2].bounce
	ReplicatedStorage.Remotes:WaitForChild("DevSetBounce"):FireServer(bounce)
	local start = os.clock()
	while player:GetAttribute("Bounce") ~= bounce and os.clock() - start < 3 do
		step()
	end
	runAll("Course", tests, only)
end

return CourseTests
