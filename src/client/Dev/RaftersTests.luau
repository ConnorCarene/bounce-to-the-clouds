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

local RaftersTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local State = Enum.HumanoidStateType
local layout = Layouts.Layer3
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
local function built(name: string): BasePart?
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

local function standOn(pad, at: Vector3, look: Vector3): (Humanoid, BasePart, number)
	local humanoid, root = H.character()
	player:RequestStreamAroundAsync(at, 5)
	built(pad.name)
	local stand = H.standHeight(humanoid, root)
	H.teleport(Vector3.new(at.X, pad.top + stand + 0.1, at.Z), look)
	return humanoid, root, stand
end

-- One jump (or bridge) from pad `a` to pad `b`. Returns whether it landed, and what happened.
local function hop(a, b): (boolean, string)
	local band = ObbyKit.Bands[b.band]
	local takeoff = within(a, Vector3.new(b.x, 0, b.z), 0.6)
	local goal = within(b, takeoff, 1.5)
	local flat = (goal - takeoff) * Vector3.new(1, 0, 1)
	local dir = flat.Unit
	-- As much run-up as the pad has.
	local from = within(a, takeoff - dir * 20, 1.2)
	local humanoid, root, stand = standOn(a, from, dir)
	if not built(b.name) then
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
			if (Vector3.new(b.x, 0, b.z) - Vector3.new(p.X, 0, p.Z)).Magnitude < 1.5 or not over(a, p, 1) and over(b, p, 0) then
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

local function course(zoneName: string)
	return function(result): boolean
		local byName = { [layout.landing.name] = layout.landing }
		local list = {}
		for _, zone in layout.zones do
			for _, pad in zone.pads do
				byName[pad.name] = pad
				if zone.name == zoneName and pad.from then
					table.insert(list, pad)
				end
			end
		end
		result.jumps, result.firstTry, result.failed = 0, 0, {}
		for _, pad in list do
			-- Off a bridge onto its far pad: covered by walking the bridge.
			if ObbyKit.Bands[pad.band].walk and not pad.prism then
				continue
			end
			result.jumps += 1
			local ok, note = false, ""
			for try = 1, TRIES do
				ok, note = hop(byName[pad.from], pad)
				if ok then
					result.firstTry += if try == 1 then 1 else 0
					break
				end
			end
			if not ok then
				table.insert(result.failed, pad.name .. " (" .. pad.band .. "): " .. note)
			end
		end
		return #result.failed == 0
	end
end

-- Jumps in place: `presses` more presses, each just past the top. Returns the highest the feet got.
local function jumpHeight(presses: number): (number, number)
	local pad = layout.landing
	local humanoid, root, stand = standOn(pad, Vector3.new(pad.x, 0, pad.z), -Vector3.zAxis)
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
	{ name = "Loop", timeout = 150, run = course("Loop") },
	{ name = "Spur", timeout = 200, run = course("Spur") },
	{ name = "Summit", timeout = 200, run = course("Summit") },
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
	task.spawn(function()
		local results = { tests = {}, startedAt = os.time() }
		local function save(status: string)
			player:SetAttribute("RaftersTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("RaftersTestStatus", status)
		end
		save("running")
		dev("Sprint", true)
		dev("DoubleJump", true)
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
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
		H.teleport(Vector3.new(0, 4, 0))
		save("done")
	end)
end

return RaftersTests
