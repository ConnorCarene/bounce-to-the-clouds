--[[
	SprintTests: Studio-only checks for sprint (src/client/Movement/Sprint, AbilityService).

	Start with the LocalPlayer attribute SprintTestRun (see RunJumpTrials); SprintTestOnly = "a,b" runs
	only those tests. Results are saved after every test to SprintTestResults (JSON); SprintTestStatus
	is "running" or "done". Every test has its own hard timeout. No real input is used: the tests
	call the same functions the Shift key and the RUN button call, and steer with Humanoid:MoveTo.

	The runs happen on a test strip this script builds on this device only (Workspace.SprintLab,
	out at Z = -800, 50 studs up, away from the map), so they never depend on the graybox.

	1  locked       no unlock: holding sprint keeps the 16 walk
	2  devHold      dev unlock: holding sprint runs at 22, letting go walks at 16
	3  accel        from standing: how long and how far until full sprint speed
	4  toggleIdle   toggled sprint stays on while moving, switches off after standing still
	5  inFlight     no sprint during a launch or ride (InFlight set)
	6  savedUnlock  the saved unlock alone gives sprint; clearing it takes it away
	7  layerUnlock  reaching layer 2 unlocks it (the real unlock path), and it sticks
	8  reach        sprint jumps over flat gaps 9-14 studs (edge jump), plus walk jumps for comparison
	9  shortRunUp   sprint jumps from only 6 studs of run-up
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Sprint = require(script.Parent.Parent.Movement.Sprint)

local SprintTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local waitUntil = GrayboxWalk.waitUntil
local SPEED = Config.Abilities.Sprint.Speed
local DEFAULT_TIMEOUT = 30

local LAB_ORIGIN = Vector3.new(0, 50, -800)
local LANE_SPACING = 16
local RUNWAY = 40 -- run-up pad length, studs
local FAIL_DROP = 6

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function step()
	return RunService.PreSimulation:Wait()
end

local function setAbility(op, value)
	remotes:WaitForChild("DevSetAbility"):FireServer("Sprint", op, value)
end

local function waitAttr(name, value, seconds)
	return waitUntil(function()
		return player:GetAttribute(name) == value
	end, seconds or 3)
end

local function horizontalSpeed(root)
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function round(x)
	return math.floor(x * 100 + 0.5) / 100
end

-- The lab: lane 0 is a long flat strip for speed runs; each other lane is a runway, a gap and a
-- landing pad, along +X.
local lab: Folder? = nil
local function part(name, size, cframe, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = Color3.fromRGB(200, 205, 215)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local lanes: { [number]: { edgeX: number, gap: number, z: number } } = {}

local function buildLab()
	if lab and lab.Parent then
		return lab
	end
	local folder = Instance.new("Folder")
	folder.Name = "SprintLab"
	-- Speed strip: 200 studs long.
	part("Strip", Vector3.new(200, 2, 12), CFrame.new(LAB_ORIGIN + Vector3.new(100, -1, 0)), folder)
	local gaps = {}
	for g = 9, 14, 0.5 do
		table.insert(gaps, g)
	end
	for i, gap in gaps do
		local z = LAB_ORIGIN.Z + i * LANE_SPACING
		local runwayCenter = Vector3.new(LAB_ORIGIN.X + RUNWAY / 2, LAB_ORIGIN.Y - 1, z)
		part("Runway" .. gap, Vector3.new(RUNWAY, 2, 6), CFrame.new(runwayCenter), folder)
		local edgeX = LAB_ORIGIN.X + RUNWAY
		part("Land" .. gap, Vector3.new(8, 2, 6), CFrame.new(edgeX + gap + 4, LAB_ORIGIN.Y - 1, z), folder)
		lanes[gap] = { edgeX = edgeX, gap = gap, z = z }
	end
	folder.Parent = Workspace
	lab = folder
	return folder
end

local function placeAt(x, z)
	local humanoid, root = H.character()
	H.teleport(Vector3.new(x, LAB_ORIGIN.Y + H.standHeight(humanoid, root) + 0.05, z), Vector3.xAxis)
	return humanoid, root
end

-- Runs along the strip for `seconds`, returns the top and settled (last 0.4 s average) speeds.
local function runStrip(seconds)
	local humanoid, root = placeAt(LAB_ORIGIN.X + 4, LAB_ORIGIN.Z)
	humanoid:MoveTo(root.Position + Vector3.new(190, 0, 0))
	local elapsed, top, tail, tailN = 0, 0, 0, 0
	while elapsed < seconds do
		elapsed += step()
		local speed = horizontalSpeed(root)
		top = math.max(top, speed)
		if elapsed >= seconds - 0.4 then
			tail += speed
			tailN += 1
		end
	end
	humanoid:MoveTo(root.Position)
	return round(top), round(tail / math.max(tailN, 1)), humanoid
end

-- One run-and-jump over a lane. startBack: run-up length before the edge. Jumps on the frame the
-- root part's center crosses the edge (a good human jump, as in JumpTrials "edge").
local function jumpTrial(gap, startBack)
	local lane = lanes[gap]
	local humanoid, root = placeAt(lane.edgeX - startBack, lane.z)
	local landTop = LAB_ORIGIN.Y
	local takeoffX, landing = nil, nil
	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping and not takeoffX then
			takeoffX = root.Position.X
		end
	end)
	humanoid:MoveTo(root.Position + Vector3.new(80, 0, 0))
	local elapsed, requestAt, airborne, takeoffSpeed = 0, nil, false, nil
	local framesOffFloor = 0
	while elapsed < 4 do
		local dt = step()
		elapsed += dt
		local position = root.Position
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		framesOffFloor = if grounded then 0 else framesOffFloor + 1
		if not requestAt then
			if position.X + root.AssemblyLinearVelocity.X * dt >= lane.edgeX or framesOffFloor > 0 then
				requestAt = elapsed
				takeoffSpeed = horizontalSpeed(root)
			end
		end
		if requestAt and not takeoffX and elapsed - requestAt < 0.3 and framesOffFloor <= 3 then
			humanoid.Jump = true
		end
		if requestAt and takeoffX then
			if not airborne then
				airborne = not grounded
			elseif grounded then
				landing = position
				break
			end
		end
		if position.Y < landTop - FAIL_DROP then
			break
		end
	end
	humanoid.Jump = false
	humanoid:MoveTo(root.Position)
	connection:Disconnect()
	local ok = false
	if landing then
		ok = landing.Y >= landTop + H.standHeight(humanoid, root) - 1 and landing.X >= lane.edgeX + gap - 1
	end
	return {
		gap = gap,
		ok = ok,
		jumped = takeoffX ~= nil,
		takeoffSpeed = takeoffSpeed and round(takeoffSpeed),
		airDistance = (takeoffX and landing) and round(landing.X - takeoffX) or nil,
	}
end

local function resetSprint()
	Sprint.setHeld(false)
	if Sprint.isActive() then
		Sprint.toggle()
	end
end

local tests = {}

tests[1] = {
	name = "locked",
	run = function(result)
		setAbility("saved", false)
		setAbility("dev", false)
		result.canSprintOff = waitAttr("CanSprint", false)
		Sprint.setHeld(true)
		local top, settled, humanoid = runStrip(2)
		result.top, result.settled = top, settled
		result.walkSpeed = humanoid.WalkSpeed
		result.sprinting = player:GetAttribute("Sprinting")
		Sprint.setHeld(false)
		return result.canSprintOff and math.abs(settled - 16) < 1 and result.sprinting == false
	end,
}

tests[2] = {
	name = "devHold",
	run = function(result)
		setAbility("dev", true)
		result.canSprint = waitAttr("CanSprint", true)
		result.savedStaysOff = player:GetAttribute("SprintUnlocked") == false
		Sprint.setHeld(true)
		local top, settled = runStrip(2.5)
		result.sprintTop, result.sprintSettled = top, settled
		Sprint.setHeld(false)
		local _, walkSettled, humanoid = runStrip(1.5)
		result.walkSettled = walkSettled
		result.walkSpeedAfter = humanoid.WalkSpeed
		return result.canSprint
			and result.savedStaysOff
			and math.abs(settled - SPEED) < 1
			and math.abs(walkSettled - 16) < 1
	end,
}

tests[3] = {
	name = "accel",
	run = function(result)
		setAbility("dev", true)
		waitAttr("CanSprint", true)
		Sprint.setHeld(true)
		local humanoid, root = placeAt(LAB_ORIGIN.X + 4, LAB_ORIGIN.Z)
		task.wait(0.3)
		local startX = root.Position.X
		humanoid:MoveTo(root.Position + Vector3.new(190, 0, 0))
		local elapsed = 0
		local marks = {}
		for _, fraction in { 0.9, 0.97 } do
			marks[fraction] = false
		end
		while elapsed < 3 do
			elapsed += step()
			local speed = horizontalSpeed(root)
			for fraction, done in marks do
				if not done and speed >= SPEED * fraction then
					marks[fraction] = true
					result["t" .. math.floor(fraction * 100)] = round(elapsed)
					result["d" .. math.floor(fraction * 100)] = round(root.Position.X - startX)
				end
			end
		end
		humanoid:MoveTo(root.Position)
		Sprint.setHeld(false)
		return result.t97 ~= nil
	end,
}

tests[4] = {
	name = "toggleIdle",
	run = function(result)
		setAbility("dev", true)
		waitAttr("CanSprint", true)
		local humanoid, root = placeAt(LAB_ORIGIN.X + 4, LAB_ORIGIN.Z)
		humanoid:MoveTo(root.Position + Vector3.new(190, 0, 0))
		task.wait(0.2)
		Sprint.toggle()
		task.wait(1.2)
		result.onWhileMoving = Sprint.isActive()
		result.speedWhileMoving = round(horizontalSpeed(root))
		humanoid:MoveTo(root.Position)
		local stoppedAt = os.clock()
		result.offAfterStop = waitUntil(function()
			return not Sprint.isActive()
		end, 2)
		result.offAfterSeconds = round(os.clock() - stoppedAt)
		return result.onWhileMoving and math.abs(result.speedWhileMoving - SPEED) < 1 and result.offAfterStop
	end,
}

tests[5] = {
	name = "inFlight",
	run = function(result)
		setAbility("dev", true)
		waitAttr("CanSprint", true)
		-- Set on this device only, like the server's flight flag would be.
		player:SetAttribute("InFlight", "test")
		Sprint.setHeld(true)
		local _, settled, humanoid = runStrip(1.5)
		result.settled = settled
		result.activeInFlight = Sprint.isActive()
		player:SetAttribute("InFlight", nil)
		task.wait(0.1)
		result.activeAfter = Sprint.isActive()
		Sprint.setHeld(false)
		result.walkSpeedAfter = humanoid.WalkSpeed
		return not result.activeInFlight and math.abs(settled - 16) < 1 and result.activeAfter
	end,
}

tests[6] = {
	name = "savedUnlock",
	run = function(result)
		setAbility("dev", false)
		setAbility("saved", true)
		result.unlocked = waitAttr("SprintUnlocked", true)
		result.canSprint = waitAttr("CanSprint", true)
		setAbility("saved", false)
		result.relocked = waitAttr("CanSprint", false)
		return result.unlocked and result.canSprint and result.relocked
	end,
}

tests[7] = {
	name = "layerUnlock",
	timeout = 20,
	run = function(result)
		local originalLayer = player:GetAttribute("HighestLayerReached") or 1
		result.originalLayer = originalLayer
		setAbility("dev", false)
		setAbility("layer", 1)
		setAbility("saved", false)
		result.lockedAtLayer1 = waitAttr("CanSprint", false)
		setAbility("layer", 2)
		result.unlockedAtLayer2 = waitAttr("SprintUnlocked", true) and waitAttr("CanSprint", true)
		-- Going back to a lower layer number never takes it away.
		setAbility("layer", 1)
		task.wait(0.5)
		result.sticks = player:GetAttribute("SprintUnlocked") == true
		-- Put the save back how it was.
		setAbility("layer", originalLayer)
		setAbility("saved", originalLayer >= Config.Abilities.Sprint.UnlockLayer)
		return result.lockedAtLayer1 and result.unlockedAtLayer2 and result.sticks
	end,
}

tests[8] = {
	name = "reach",
	timeout = 300,
	run = function(result)
		setAbility("dev", true)
		waitAttr("CanSprint", true)
		result.sprint = {}
		result.walk = {}
		Sprint.setHeld(true)
		for gap = 9, 14, 0.5 do
			for _ = 1, 2 do
				table.insert(result.sprint, jumpTrial(gap, 30))
			end
		end
		Sprint.setHeld(false)
		task.wait(0.2)
		for _, gap in { 9, 9.5, 10, 10.5, 11 } do
			for _ = 1, 2 do
				table.insert(result.walk, jumpTrial(gap, 30))
			end
		end
		local function best(list)
			local cleared = {}
			for _, t in list do
				cleared[t.gap] = (cleared[t.gap] or 0) + (if t.ok then 1 else 0)
			end
			local bestAll = 0
			for gap, n in cleared do
				if n == 2 and gap > bestAll then
					bestAll = gap
				end
			end
			return bestAll
		end
		result.sprintBest = best(result.sprint)
		result.walkBest = best(result.walk)
		return result.sprintBest > result.walkBest
	end,
}

tests[9] = {
	name = "shortRunUp",
	timeout = 120,
	run = function(result)
		setAbility("dev", true)
		waitAttr("CanSprint", true)
		result.trials = {}
		Sprint.setHeld(true)
		for _, gap in { 10, 10.5, 11, 11.5, 12 } do
			for _ = 1, 2 do
				table.insert(result.trials, jumpTrial(gap, 6))
			end
		end
		Sprint.setHeld(false)
		return true
	end,
}

function SprintTests.runAll(only: { string }?)
	task.spawn(function()
		local results = { tests = {}, startedAt = os.time() }
		local function save(status)
			player:SetAttribute("SprintTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("SprintTestStatus", status)
		end
		save("running")
		local savedBefore = player:GetAttribute("SprintUnlocked") == true
		buildLab()
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			player:SetAttribute("SprintTestStep", test.name)
			resetSprint()
			local result = { name = test.name }
			local finished, passed = false, false
			local thread = task.spawn(function()
				local ok, value = pcall(test.run, result)
				if ok then
					passed = value == true
				else
					result.error = tostring(value)
				end
				finished = true
			end)
			local start = os.clock()
			local limit = test.timeout or DEFAULT_TIMEOUT
			while not finished and os.clock() - start < limit do
				step()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
			end
			result.passed = passed and finished
			result.seconds = round(os.clock() - start)
			table.insert(results.tests, result)
			save("running")
		end
		resetSprint()
		-- Back to the saved unlock the player had and the default dev unlock, and home.
		setAbility("saved", savedBefore)
		setAbility("dev", Config.Dev.UnlockSprint == true)
		if lab then
			lab:Destroy()
			lab = nil
		end
		H.teleport(Vector3.new(0, 4, 0))
		save("done")
	end)
end

return SprintTests
