--[[
	CourseTests: Studio-only checks that every jump of a layer's stages can be made, from the course data
	(Shared.Layouts), so they follow the map as it's built.

	Start with the LocalPlayer attribute CourseTestRun (see RunJumpTrials); CourseTestOnly = "a,b" runs
	only those tests. Results are saved after every test to CourseTestResults (JSON); CourseTestStatus
	is "running" or "done". Every test has a hard timeout, and every jump its own few seconds.

	L1_Loop, L1_Spur, L1_Summit, L2_Loop, L2_Spur, L2_Summit   every jump and bridge of the zone, in order, each from the pad
	             before it (sprint only on Sprint bands, double jumps only on Double bands), two tries each
	L1_LoopCarry, L1_SpurCarry, L1_SummitCarry   the same with a critter on your head: it must not drop

	Bounce clouds and the mill wheel are ridden, not jumped (`toss`, `rideWheel`). Layer 3's are in RaftersTests, which uses `course` too.
]]

local CollectionService = game:GetService("CollectionService")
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
local MillWheel = require(script.Parent.Parent.Movement.MillWheel)
local PrismBridges = require(script.Parent.Parent.Movement.PrismBridges)
local PuffStones = require(script.Parent.Parent.Movement.PuffStones)
local Sprint = require(script.Parent.Parent.Movement.Sprint)
local WindLanes = require(script.Parent.Parent.Movement.WindLanes)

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
	local x, z = ObbyKit.toLocal(pad, p.X, p.Z)
	return ObbyKit.toWorld(pad, math.clamp(x, -hx, hx), math.clamp(z, -hz, hz)) + Vector3.new(0, pad.top, 0)
end

local function over(pad, p: Vector3, margin: number): boolean
	local x, z = ObbyKit.toLocal(pad, p.X, p.Z)
	return math.abs(x) <= pad.sx / 2 + margin and math.abs(z) <= pad.sz / 2 + margin
end

local function standOn(layout, pad, at: Vector3, look: Vector3): (Humanoid, BasePart, number)
	local humanoid, root = H.character()
	player:RequestStreamAroundAsync(at, 5)
	built(layout, pad.name)
	local stand = H.standHeight(humanoid, root)
	H.teleport(Vector3.new(at.X, pad.top + stand + 0.1, at.Z), look)
	return humanoid, root, stand
end

-- Put down on bounce cloud `a`: it must throw you onto `b` (which may throw you on at once).
local function toss(layout, a, b): (boolean, string)
	local humanoid, root = H.character()
	player:RequestStreamAroundAsync(Vector3.new(b.x, b.top, b.z), 5)
	if not built(layout, a.name) or not built(layout, b.name) then
		return false, "not built"
	end
	local stand = H.standHeight(humanoid, root)
	humanoid:MoveTo(root.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(a.x, a.top + stand + 1, a.z)
	local hops = player:GetAttribute("Hops") or 0
	local start = os.clock()
	while os.clock() - start < 4 do
		step()
		local p = root.Position
		local feet = p.Y - stand
		-- `b` is a bounce cloud too: it throws you on at once, so that second throw is the landing.
		if b.hopTo and (player:GetAttribute("Hops") or 0) >= hops + 2 then
			local ok = over(b, p, 2)
			return ok, if ok then "landed" else "thrown by something else"
		end
		if over(b, p, 0) and math.abs(feet - b.top) < 0.6 and root.AssemblyLinearVelocity.Y < 5 then
			return true, "landed"
		end
		if feet < a.top - 8 then
			return false, "fell"
		end
	end
	return false, "timeout"
end

-- From the boarding pad `a` up the mill wheel to pad `b`: onto a seat as it comes level, and off near
-- the top of its quarter turn.
local function rideWheel(layout, a, b): (boolean, string)
	local wheel = CollectionService:GetTagged("MillWheel")[1] :: Model
	if not wheel then
		return false, "no wheel"
	end
	local frame = wheel:GetAttribute("Frame") :: CFrame
	local edge = within(a, frame.Position, 1)
	local humanoid, root, stand = standOn(layout, a, edge, (frame.Position - edge) * Vector3.new(1, 0, 1))
	local function degrees(seat): number
		return math.deg(MillWheel.angle(wheel, seat, Workspace:GetServerTimeNow())) % 360
	end
	local seat: Model? = nil
	local start = os.clock()
	while not seat and os.clock() - start < 6 do
		step()
		for _, m in wheel:GetChildren() do
			if m:IsA("Model") and m.PrimaryPart and math.abs(degrees(m) - 232) < 2 then
				seat = m
			end
		end
	end
	if not seat then
		return false, "no seat came round"
	end
	local floor = (seat :: Model).PrimaryPart :: BasePart
	humanoid:ChangeState(State.Jumping)
	start = os.clock()
	local boarded = false
	local slip = 0
	while os.clock() - start < 8 do
		step()
		local p = root.Position
		if p.Y - stand < a.top - 10 then
			return false, if boarded then "fell off the wheel" else "missed the seat"
		end
		if not boarded then
			humanoid:MoveTo(floor.Position)
			boarded = os.clock() - start > 0.3
				and grounded(humanoid)
				and ((p - floor.Position) * Vector3.new(1, 0, 1)).Magnitude < 5
			if boarded then
				humanoid:Move(Vector3.zero)
				humanoid:MoveTo(p)
				start = os.clock()
			end
			continue
		end
		-- Standing still from here on: the seat has to carry you by itself.
		if os.clock() - start > 0.3 and slip == 0 then
			slip = ((p - floor.Position) * Vector3.new(1, 0, 1)).Magnitude + 0.001
		end
		if degrees(seat) <= 152 then
			break
		end
	end
	if not boarded then
		return false, "never boarded"
	end
	local drift = ((root.Position - floor.Position) * Vector3.new(1, 0, 1)).Magnitude - slip
	humanoid:ChangeState(State.Jumping)
	start = os.clock()
	while os.clock() - start < 3 do
		step()
		local p = root.Position
		humanoid:MoveTo(Vector3.new(b.x, p.Y, b.z))
		if os.clock() - start > 0.3 and grounded(humanoid) and over(b, p, 1) then
			return math.abs(p.Y - stand - b.top) < 1, string.format("landed, drifted %.1f on the seat", drift)
		end
		if p.Y - stand < b.top - 10 then
			return false, string.format("missed the exit, drifted %.1f on the seat", drift)
		end
	end
	return false, "timeout"
end

-- One jump (or bridge) from pad `a` to pad `b`. Returns whether it landed, and what happened.
local function hop(layout, a, b): (boolean, string)
	local band = ObbyKit.Bands[b.band]
	if b.band == "Toss" then
		return toss(layout, a, b)
	elseif b.band == "Wheel" then
		return rideWheel(layout, a, b)
	end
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
	-- A cloud that gives way is timed from when you step on it, not from the test's teleport.
	for _, pad in { a, b } do
		local stone = pad.puff and built(layout, pad.name)
		if stone then
			PuffStones.reset(stone)
		end
	end
	local hops = player:GetAttribute("Hops") or 0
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
		-- Onto a bounce cloud: it throws you off at once.
		if b.hopTo and (player:GetAttribute("Hops") or 0) > hops then
			result = over(b, p, 2)
			note = if result then "landed" else "thrown by something else"
			break
		end
		if air > 0.2 and grounded(humanoid) then
			-- FloorMaterial reports the floor a stud or so before touchdown: let it settle, then measure.
			task.wait(0.15)
			p = root.Position
			feet = p.Y - stand
			-- (A bounce cloud may have thrown you on during that moment.)
			local thrown = b.hopTo and (player:GetAttribute("Hops") or 0) > hops
			result = if thrown then over(b, p, 2) else over(b, p, 1) and math.abs(feet - b.top) < 1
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
	for _, gate in layout.gates or {} do
		byName[gate.name] = gate
	end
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

-- Waits for the gusts of any wind lane (layer 4) that pads `a` or `b` stand in to have just died down.
-- Returns whether there's a lane.
local function waitForCalm(layout, a, b): boolean
	for _, lane in layout.windLanes or {} do
		for _, pad in { a, b } do
			if
				pad.x > lane.min.X
				and pad.x < lane.max.X
				and pad.z > lane.min.Z
				and pad.z < lane.max.Z
				and pad.top > lane.min.Y
				and pad.top < lane.max.Y
			then
				local function calm(): boolean
					local _, showing = WindLanes.state(lane.offset, Workspace:GetServerTimeNow())
					return not showing
				end
				local start = os.clock()
				while calm() and os.clock() - start < 6 do
					step()
				end
				while not calm() and os.clock() - start < 12 do
					step()
				end
				return true
			end
		end
	end
	return false
end

-- A test's run(): every jump of a zone, TRIES tries each. With `carry`, a critter comes along and must
-- still be there at the end. A jump the wind spoils gets one more try between gusts (`needsCalm`).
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
			if not ok and waitForCalm(layout, from, pad) then
				local gusty = note
				ok, note = hop(layout, from, pad)
				if ok then
					result.needsCalm = result.needsCalm or {}
					table.insert(result.needsCalm, pad.name .. ": " .. gusty)
				end
			end
			if pad.band == "Wheel" then
				result.wheel = note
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
	{ name = "L1_Spur", timeout = 300, run = course(L1, "Spur") },
	{ name = "L1_SpurCarry", timeout = 320, run = course(L1, "Spur", true) },
	{ name = "L1_Summit", timeout = 300, run = course(L1, "Summit") },
	{ name = "L1_SummitCarry", timeout = 320, run = course(L1, "Summit", true) },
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
