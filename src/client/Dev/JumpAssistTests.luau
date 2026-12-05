--[[
	JumpAssistTests: Studio-only checks for Movement/JumpAssist, run on the JumpLab course.

	A "press" simulates one tap of the jump input the way the default controls deliver it: the
	engine's Humanoid.Jump is set for one physics frame, and JumpAssist.onJumpRequest() runs, which
	is what UserInputService.JumpRequest calls for keyboard, gamepad and the touch button. No real
	input is used, so Studio doesn't need focus. Real touch input can't be injected from a script,
	so touch is covered only through that shared JumpRequest path.

	Safety: every wait has a timeout that fails the case instead of waiting forever, each trial is
	capped at TRIAL_TIMEOUT, and the whole run stops at RUN_TIMEOUT. Every loop yields once per
	physics frame. Each batch logs its frame rate and is marked invalid below MIN_FPS.

	Results go to the LocalPlayer attribute JumpAssistResults (JSON), saved after every batch.
	JumpAssistStatus is "running", "done" or "timeout"; JumpAssistStep names the current batch.
	See docs/jump-measurements.md for how to run it.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local JumpAssist = require(script.Parent.Parent.Movement.JumpAssist)

local JumpAssistTests = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType

local START_BACK = 12 -- run-up distance before the edge, studs
local TRIAL_TIMEOUT = 5
local RUN_TIMEOUT = 6 * 60
local MIN_FPS = 50

-- Frame accounting for the current batch.
local batchFrames, batchTime = 0, 0
local runDeadline = math.huge

local function step()
	local dt = RunService.PreSimulation:Wait()
	batchFrames += 1
	batchTime += dt
	return dt
end

-- Steps until predicate() is true. Returns false if `timeout` seconds pass first.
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

local function waitSeconds(seconds)
	local start = os.clock()
	while os.clock() - start < seconds do
		step()
	end
end

local function getCharacter()
	local character = player.Character or player.CharacterAdded:Wait()
	return character:WaitForChild("Humanoid", 5), character:WaitForChild("HumanoidRootPart", 5)
end

local function isGrounded(humanoid)
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

local function press(humanoid)
	humanoid.Jump = true
	JumpAssist.onJumpRequest()
	step()
	humanoid.Jump = false
end

-- Counts Jumping states until disconnected.
local function jumpCounter(humanoid)
	local counter = { count = 0, times = {} }
	counter.connection = humanoid.StateChanged:Connect(function(_, new)
		if new == State.Jumping then
			counter.count += 1
			table.insert(counter.times, os.clock())
		end
	end)
	return counter
end

local function lane(name)
	local found = Workspace.JumpLab:FindFirstChild(name)
	assert(found, "missing JumpLab lane " .. name)
	return found
end

-- Stand on a lane's run-up pad, START_BACK studs from the edge, facing the edge, steady.
-- Returns false if the character never settled.
local function place(laneModel, humanoid, root)
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	local position = Vector3.new(
		laneModel:GetAttribute("EdgeX") - START_BACK,
		laneModel:GetAttribute("RunUpTop") + standHeight + 0.05,
		laneModel:GetAttribute("Z")
	)
	humanoid:MoveTo(root.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
	local steadySince = nil
	local settled = waitUntil(function()
		local state = humanoid:GetState()
		local running = state == State.Running or state == State.RunningNoPhysics
		if running and isGrounded(humanoid) then
			steadySince = steadySince or os.clock()
			return os.clock() - steadySince >= 0.3
		end
		steadySince = nil
		return false
	end, 3)
	humanoid:MoveTo(root.Position)
	return settled
end

-- A standing jump for test setup. Holding Humanoid.Jump doesn't start a jump from standing still
-- when driven from a script (measured), so this asks the humanoid directly.
local function standingJump(humanoid, counter)
	humanoid:ChangeState(State.Jumping)
	return waitUntil(function()
		return counter.count > 0
	end, 0.5)
end

-- Walk off the grace lane's edge and press at each of `delays` seconds after the floor is lost.
-- Returns the number of jumps before the character has fallen 6 studs, or nil if setup failed.
local function walkOffAndPress(delays)
	local humanoid, root = getCharacter()
	local graceLane = lane("grace_+0_0.0")
	if not place(graceLane, humanoid, root) then
		return nil
	end
	local top = graceLane:GetAttribute("RunUpTop")
	humanoid:MoveTo(root.Position + Vector3.new(60, 0, 0))
	local leftFloor = waitUntil(function()
		return not isGrounded(humanoid)
	end, 3)
	if not leftFloor then
		humanoid:MoveTo(root.Position)
		return nil
	end
	local floorLostAt = os.clock()
	local counter = jumpCounter(humanoid)
	local firstActual = nil
	for _, delay in delays do
		waitUntil(function()
			return os.clock() - floorLostAt >= delay
		end, 1)
		firstActual = firstActual or (os.clock() - floorLostAt)
		press(humanoid)
	end
	waitUntil(function()
		return root.Position.Y < top - 6
	end, 1.5)
	counter.connection:Disconnect()
	humanoid:MoveTo(root.Position)
	return counter.count, firstActual
end

-- Standing jump on a run-up pad; returns the air time from Jumping to the floor, or nil.
local function standingAirTime()
	local humanoid, root = getCharacter()
	if not place(lane("flat_+0_6.0"), humanoid, root) then
		return nil
	end
	local counter = jumpCounter(humanoid)
	local airTime = nil
	if standingJump(humanoid, counter) then
		local takeoff = counter.times[1]
		local landed = waitUntil(function()
			return not isGrounded(humanoid)
		end, 0.5) and waitUntil(function()
			return isGrounded(humanoid)
		end, 2)
		if landed then
			airTime = os.clock() - takeoff
		end
	end
	counter.connection:Disconnect()
	return airTime
end

-- Standing jump, then press `lead` seconds before the expected landing. Returns true if a second
-- jump happened within 0.2 s of landing, or nil if setup failed.
local function bufferTrial(lead, airTime)
	local humanoid, root = getCharacter()
	if not place(lane("flat_+0_6.0"), humanoid, root) then
		return nil
	end
	local counter = jumpCounter(humanoid)
	local result = nil
	if standingJump(humanoid, counter) then
		local takeoff = counter.times[1]
		waitUntil(function()
			return os.clock() - takeoff >= airTime - lead
		end, 1)
		press(humanoid)
		local landed = waitUntil(function()
			return isGrounded(humanoid)
		end, 2)
		if landed then
			waitSeconds(0.2)
			result = counter.count >= 2
		end
	end
	counter.connection:Disconnect()
	waitSeconds(0.7) -- let any second jump finish before the next trial
	return result
end

-- Normal standing jump, then a press 50 ms later while rising. Returns jumps before landing.
local function midAirTrial()
	local humanoid, root = getCharacter()
	if not place(lane("flat_+0_6.0"), humanoid, root) then
		return nil
	end
	local counter = jumpCounter(humanoid)
	local result = nil
	if standingJump(humanoid, counter) then
		waitSeconds(0.05)
		press(humanoid)
		if waitUntil(function()
			return isGrounded(humanoid)
		end, 2) then
			waitSeconds(0.3)
			result = counter.count
		end
	end
	counter.connection:Disconnect()
	return result
end

-- Run at a flat lane and press `delay` seconds after the floor is lost. Returns passed, jumps;
-- nil if setup failed.
local function coyoteGapTrial(gapLane, delay)
	local humanoid, root = getCharacter()
	if not place(gapLane, humanoid, root) then
		return nil
	end
	local edgeX = gapLane:GetAttribute("EdgeX")
	local gap = gapLane:GetAttribute("Gap")
	local landTop = gapLane:GetAttribute("RunUpTop") + gapLane:GetAttribute("Rise")
	local counter = jumpCounter(humanoid)
	humanoid:MoveTo(root.Position + Vector3.new(60, 0, 0))
	local leftFloor = waitUntil(function()
		return not isGrounded(humanoid)
	end, 3)
	local passed = nil
	if leftFloor then
		local floorLostAt = os.clock()
		waitUntil(function()
			return os.clock() - floorLostAt >= delay
		end, 1)
		press(humanoid)
		local start = os.clock()
		local landing = nil
		waitUntil(function()
			if root.Position.Y < landTop - 6 then
				return true
			end
			if os.clock() - start > 0.1 and isGrounded(humanoid) then
				landing = root.Position
				return true
			end
			return false
		end, 2)
		local standHeight = humanoid.HipHeight + root.Size.Y / 2
		passed = landing ~= nil and landing.Y >= landTop + standHeight - 1 and landing.X >= edgeX + gap - 1
	end
	counter.connection:Disconnect()
	humanoid:MoveTo(root.Position)
	return passed, counter.count
end

-- Runs fn with a TRIAL_TIMEOUT cap. Returns fn's results, or nil if it timed out or errored.
local function runTrial(fn, ...)
	if os.clock() > runDeadline then
		return nil
	end
	local results = nil
	local finished = false
	local thread = task.spawn(function(...)
		local packed = table.pack(pcall(fn, ...))
		if packed[1] then
			results = packed
		else
			warn("[JumpAssistTests] trial error: " .. tostring(packed[2]))
		end
		finished = true
	end, ...)
	local start = os.clock()
	while not finished and os.clock() - start < TRIAL_TIMEOUT do
		-- Not step(): the trial thread already counts frames for the FPS log.
		RunService.PreSimulation:Wait()
	end
	if not finished then
		task.cancel(thread)
		return nil
	end
	return table.unpack(results, 2, results.n)
end

-- Runs the batches. `only` is an optional list of batch names (coyote, buffer, double,
-- coyoteReach) to run; all of them run when it is nil.
function JumpAssistTests.runAll(only)
	task.spawn(function()
		local results = { batches = {} }
		local function save(status)
			player:SetAttribute("JumpAssistResults", HttpService:JSONEncode(results))
			player:SetAttribute("JumpAssistStatus", status)
		end
		local function batch(name, fn)
			if only and not table.find(only, name) then
				return
			end
			player:SetAttribute("JumpAssistStep", name)
			batchFrames, batchTime = 0, 0
			local data = {}
			local ok, err = pcall(fn, data)
			local fps = batchFrames / math.max(batchTime, 1e-3)
			results.batches[name] = {
				data = data,
				fps = math.floor(fps * 10) / 10,
				valid = ok and fps >= MIN_FPS and os.clock() <= runDeadline,
				error = if ok then nil else tostring(err),
			}
			save("running")
		end

		runDeadline = os.clock() + RUN_TIMEOUT
		save("running")

		-- (a) coyote time: press N seconds after floor loss, 3 times each, assist on and off.
		batch("coyote", function(data)
			for _, delay in { 0.03, 0.08, 0.1, 0.12, 0.14, 0.2 } do
				for _, assistOn in { true, false } do
					JumpAssist.setEnabled(assistOn)
					local row = { delay = delay, assist = assistOn, fired = 0, setupFailed = 0, actualMs = {} }
					for _ = 1, 3 do
						local count, actual = runTrial(walkOffAndPress, { delay })
						if count == nil then
							row.setupFailed += 1
						else
							row.fired += if count >= 1 then 1 else 0
							table.insert(row.actualMs, math.floor((actual or 0) * 1000))
						end
					end
					table.insert(data, row)
				end
			end
			JumpAssist.setEnabled(true)
		end)

		-- (b) jump buffer: press N seconds before landing.
		batch("buffer", function(data)
			local airTimes = {}
			for _ = 1, 6 do
				local airTime = runTrial(standingAirTime)
				if airTime then
					table.insert(airTimes, airTime)
				end
				if #airTimes == 3 then
					break
				end
			end
			assert(#airTimes > 0, "standing jumps never fired")
			table.sort(airTimes)
			local airTime = airTimes[math.ceil(#airTimes / 2)]
			data.airTime = airTime
			data.rows = {}
			for _, lead in { 0.05, 0.1, 0.14, 0.2, 0.3 } do
				for _, assistOn in { true, false } do
					JumpAssist.setEnabled(assistOn)
					local row = { lead = lead, assist = assistOn, fired = 0, setupFailed = 0 }
					for _ = 1, 3 do
						local fired = runTrial(bufferTrial, lead, airTime)
						if fired == nil then
							row.setupFailed += 1
						elseif fired then
							row.fired += 1
						end
					end
					table.insert(data.rows, row)
				end
			end
			JumpAssist.setEnabled(true)
		end)

		-- (c) no double jumps: several presses in one airborne period must give one jump.
		batch("double", function(data)
			local held = {}
			for i = 0, 18 do
				table.insert(held, i / 60)
			end
			local cases = {
				{ name = "engine-grace press, then coyote press", delays = { 0.03, 0.08 } },
				{ name = "two coyote presses", delays = { 0.07, 0.1 } },
				{ name = "jump held for 0.3 s after floor loss", delays = held },
			}
			for _, case in cases do
				local counts = {}
				for _ = 1, 3 do
					table.insert(counts, runTrial(walkOffAndPress, case.delays) or "setup failed")
				end
				table.insert(data, { case = case.name, jumpsPerTrial = counts })
			end
			local midAir = {}
			for _ = 1, 3 do
				table.insert(midAir, runTrial(midAirTrial) or "setup failed")
			end
			table.insert(data, { case = "press 50 ms after a normal jump", jumpsPerTrial = midAir })
		end)

		-- (d) reach with coyote time: recorded, not gated. Press as late as coyote time allows
		-- (floor loss + 0.11 s) on flat lanes and on lanes that land 5 studs lower.
		batch("coyoteReach", function(data)
			local lanes = {}
			for _, gap in { 9.5, 10, 10.5, 11, 11.5, 12, 12.5, 13, 13.5, 14 } do
				table.insert(lanes, { kind = "flat", rise = 0, gap = gap })
			end
			for _, gap in { 11, 11.5, 12, 12.5, 13, 13.5, 14, 14.5, 15 } do
				table.insert(lanes, { kind = "down", rise = -5, gap = gap })
			end
			for _, spec in lanes do
				local gapLane = lane(string.format("%s_%+d_%.1f", spec.kind, spec.rise, spec.gap))
				local row =
					{ kind = spec.kind, rise = spec.rise, gap = spec.gap, passed = 0, jumped = 0, setupFailed = 0 }
				for _ = 1, 3 do
					local passed, count = runTrial(coyoteGapTrial, gapLane, 0.11)
					if passed == nil then
						row.setupFailed += 1
					else
						row.passed += if passed then 1 else 0
						row.jumped += if (count or 0) >= 1 then 1 else 0
					end
				end
				table.insert(data, row)
			end
		end)

		save(if os.clock() > runDeadline then "timeout" else "done")
	end)
end

return JumpAssistTests
