--[[
	LayerTests: Studio-only checks for the layer-1 switchback and the layer-2 graybox (Kite Cliffs).

	Start it with the LocalPlayer attribute LayerTestRun (see RunJumpTrials); LayerTestOnly = "a,b"
	runs only those tests. Results are saved after every test to LayerTestResults (JSON);
	LayerTestStatus is "running" or "done". Every test has a timeout. Jumps are plain jumps
	(JumpAssist off) requested with ChangeState(Jumping), as in GrayboxWalk. Geometry comes from
	Shared.Layouts and the built parts.

	 1-2  l1Safe1/2   layer 1, carrying: critter ledge -> safe path -> plaza edge. Timed.
	 3-4  l1Fast1/2   layer 1, carrying: critter ledge -> fast drop -> plaza edge. Timed.
	 5-7  l2Climb1-3  layer 2: landing ledge -> critter ledge with plain jumps and the truss
	 8    l2Safe      layer 2, carrying: safe path -> Home deck -> Home Cloud ride -> plaza, no drop
	 9    l2Fast      layer 2, carrying: fast drop -> Home deck -> Home Cloud ride -> plaza, no drop
	10    l2Fall      layer 2, carrying: jump off the ledge -> dropped (catchcloud), then the return
	                  cloud carries you back up to the landing ledge
	11    l2Skill     layer 2: the skill ledge jump (Tight band, 7.5 flat), 3 tries; grab its critter
	12    fullLoop    plaza -> Sky Spring -> climb -> grab -> fast drop -> Home Cloud -> nest. Each leg
	                  timed.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local JumpAssist = require(script.Parent.Parent.Movement.JumpAssist)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local LayerTests = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType
local H = CarryTests.helpers
local waitUntil = GrayboxWalk.waitUntil
local topOf = GrayboxWalk.topOf
local L1, L2 = Layouts.Layer1, Layouts.Layer2
local THRESHOLD = Config.World.Layers[2].bounce
local DEFAULT_TIMEOUT = 60

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function round(x)
	return x and math.floor(x * 100 + 0.5) / 100
end

local function attr(name)
	return player:GetAttribute(name) or 0
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function setBounce(value)
	remotes:WaitForChild("DevSetBounce"):FireServer(value)
	return waitUntil(function()
		return player:GetAttribute("Bounce") == value
	end, 3)
end

local function part(layout, path)
	local node = H.layer(layout.index)
	for _, name in path do
		node = node and node:WaitForChild(name, 10)
	end
	return node
end

local function ledgePart(layout)
	return part(layout, { "Climb", layout.climb[#layout.climb].name })
end

-- The climb's parts in order: layer 2 starts on the landing ledge.
local function climbParts(layout)
	local list = {}
	if layout.landing then
		table.insert(list, part(layout, { layout.landing.name }))
	end
	for _, spec in layout.climb do
		table.insert(list, part(layout, { "Climb", spec.name }))
	end
	return list
end

local function fastParts(layout)
	local list = { ledgePart(layout) }
	for _, spec in layout.fastDrop do
		table.insert(list, part(layout, { "FastDrop", spec.name }))
	end
	return list
end

-- Stand on a pad's top (center plus an offset).
local function standOn(top: Vector3, look: Vector3?)
	local humanoid, root = H.character()
	H.teleport(top + Vector3.new(0, H.standHeight(humanoid, root) + 0.05, 0), look)
end

-- The truss: walk into it from its pad (the humanoid climbs it), and keep walking onto the top.
local function climbTruss(humanoid, root, top)
	local target = Vector3.new(top.Position.X, topOf(top), top.Position.Z)
	local sawClimbing = false
	local start = os.clock()
	local reached = waitUntil(function()
		humanoid:MoveTo(target)
		if humanoid:GetState() == State.Climbing then
			sawClimbing = true
		end
		return GrayboxWalk.onPad(humanoid, root, top)
	end, 10)
	return {
		from = "TrussPad",
		to = top.Name,
		truss = true,
		climbing = sawClimbing,
		ok = reached and sawClimbing,
		seconds = round(os.clock() - start),
	}
end

-- Runs the climb from wherever the character stands on the first part. Returns the jumps and ok.
local function climb(layout)
	local humanoid, root = H.character()
	local parts = climbParts(layout)
	local jumps, ok = {}, true
	for index = 1, #parts - 1 do
		local a, b = parts[index], parts[index + 1]
		-- parts[index + 1] is climb[index] when the list starts with the landing ledge.
		local spec = layout.climb[index + (if layout.landing then 0 else 1)]
		local jump
		if spec and spec.truss then
			jump = climbTruss(humanoid, root, b)
		else
			jump = GrayboxWalk.jump(humanoid, root, a, b)
			jump.trace = nil
			jump.seconds = round(jump.seconds)
			jump.takeoffBeforeEdge = round(jump.takeoffBeforeEdge)
		end
		table.insert(jumps, jump)
		if not jump.ok then
			ok = false
			break
		end
	end
	return jumps, ok
end

-- From the ledge's middle: walk the safe path. Layer 1 ends at the plaza edge (end of the lane),
-- layer 2 on the Home deck.
local function safeRoute(layout)
	local humanoid, root = H.character()
	local h = H.standHeight(humanoid, root)
	local ok = GrayboxWalk.walkPath(humanoid, root, layout.safePath.points, h)
	if ok and layout.safeLane then
		ok = GrayboxWalk.walkPath(humanoid, root, layout.safeLane, h, function()
			return layout.base
		end)
	end
	return ok
end

-- From the ledge's middle: the fast drop's jumps. Layer 1 then walks out to the plaza edge; layer 2
-- steps off the last pad onto the Home deck.
local function fastRoute(layout, result)
	local humanoid, root = H.character()
	local h = H.standHeight(humanoid, root)
	local list = fastParts(layout)
	local ledge, first = list[1], layout.fastDrop[1]
	local ready = Vector3.new(first.x, topOf(ledge), ledge.Position.Z + ledge.Size.Z / 2 - 2)
	local ok = GrayboxWalk.walkTo(humanoid, root, ready, function()
		return topOf(ledge)
	end, h)
	result.jumps = {}
	for index = 1, #list - 1 do
		if not ok then
			break
		end
		local jump = GrayboxWalk.jump(humanoid, root, list[index], list[index + 1])
		table.insert(result.jumps, jump.ok)
		ok = jump.ok
	end
	if ok and layout.fastLane then
		ok = H.walkGround(layout.fastLane)
	elseif ok and layout.deck then
		local last = layout.fastDrop[#layout.fastDrop]
		ok = GrayboxWalk.walkTo(humanoid, root, Vector3.new(last.x, layout.deck.top, layout.deck.z - 3), function()
			return layout.deck.top
		end, h)
	end
	return ok
end

-- Walk onto layer 2's Home Cloud; returns once the ride has taken you to the plaza.
local function rideHome(result)
	local humanoid, root = H.character()
	local rides = attr("RideCount")
	local cloud = L2.homeCloud
	local started = waitUntil(function()
		humanoid:MoveTo(Vector3.new(cloud.x, cloud.top, cloud.z))
		return player:GetAttribute("InFlight") == "ride"
	end, 8)
	local rideStart = os.clock()
	local arrived = started and waitUntil(function()
		return attr("RideCount") > rides
	end, 10)
	result.rideSeconds = round(os.clock() - rideStart)
	task.wait(0.3)
	local home = Config.SkySpring.HomeArrival
	result.atPlaza = (flat(root.Position) - flat(home)).Magnitude < 6 and root.Position.Y < 12
	return started and arrived and result.atPlaza
end

local function ledgeMiddle(layout)
	local ledge = layout.climb[#layout.climb]
	return Vector3.new(ledge.x, ledge.top, ledge.z)
end

local tests = {}

-- Layer 1: the two ways home, timed from the ledge's middle to the plaza edge while carrying.
local function l1Route(name, kind, markerIndex)
	return {
		name = name,
		run = function(result)
			local before = H.counts()
			result.grabbed = H.grab(markerIndex, 1)
			if not result.grabbed then
				return false
			end
			standOn(ledgeMiddle(L1))
			JumpAssist.setEnabled(false)
			local start = os.clock()
			local ok = if kind == "safe" then safeRoute(L1) else fastRoute(L1, result)
			result.seconds = round(os.clock() - start)
			JumpAssist.setEnabled(true)
			task.wait(0.5)
			local after = H.counts()
			result.routeOk = ok
			result.stillCarrying = H.carrying() ~= nil
			result.dropDelta = after.drops - before.drops
			return ok and result.stillCarrying and result.dropDelta == 0
		end,
	}
end

tests[1] = l1Route("l1Safe1", "safe", 1)
tests[2] = l1Route("l1Fast1", "fast", 2)
tests[3] = l1Route("l1Safe2", "safe", 3)
tests[4] = l1Route("l1Fast2", "fast", 1)

local function l2Climb(name)
	return {
		name = name,
		run = function(result)
			result.bounceSet = setBounce(THRESHOLD)
			local landing = L2.landing
			standOn(Vector3.new(landing.x, landing.top, landing.z), -Vector3.zAxis)
			JumpAssist.setEnabled(false)
			local start = os.clock()
			local jumps, ok = climb(L2)
			result.seconds = round(os.clock() - start)
			JumpAssist.setEnabled(true)
			result.jumps = jumps
			return ok
		end,
	}
end

tests[5] = l2Climb("l2Climb1")
tests[6] = l2Climb("l2Climb2")
tests[7] = l2Climb("l2Climb3")

local function l2Route(name, kind, markerIndex)
	return {
		name = name,
		run = function(result)
			result.bounceSet = setBounce(THRESHOLD)
			local before = H.counts()
			result.grabbed = H.grab(markerIndex, 2)
			if not result.grabbed then
				return false
			end
			standOn(ledgeMiddle(L2))
			JumpAssist.setEnabled(false)
			local start = os.clock()
			local ok = if kind == "safe" then safeRoute(L2) else fastRoute(L2, result)
			result.toDeckSeconds = round(os.clock() - start)
			JumpAssist.setEnabled(true)
			result.routeOk = ok
			result.rodeHome = ok and rideHome(result)
			result.totalSeconds = round(os.clock() - start)
			local after = H.counts()
			result.stillCarrying = H.carrying() ~= nil
			result.dropDelta = after.drops - before.drops
			return ok and result.rodeHome and result.stillCarrying and result.dropDelta == 0
		end,
	}
end

tests[8] = l2Route("l2Safe", "safe", 1)
tests[9] = l2Route("l2Fast", "fast", 2)

tests[10] = {
	name = "l2Fall",
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD)
		local before = H.counts()
		local returns = attr("ReturnCount")
		result.grabbed = H.grab(3, 2)
		if not result.grabbed then
			return false
		end
		local humanoid, root = H.character()
		local ledge = ledgePart(L2)
		-- Run north off the ledge west of the skill ledge, and jump out over the catch cloud.
		local x = ledge.Position.X - ledge.Size.X / 2 + 2
		standOn(Vector3.new(x, topOf(ledge), ledge.Position.Z), -Vector3.zAxis)
		local edge = ledge.Position.Z - ledge.Size.Z / 2
		local jumped = false
		local fellAt = os.clock()
		result.dropped = waitUntil(function()
			humanoid:MoveTo(Vector3.new(x, topOf(ledge), edge - 10))
			if not jumped and root.Position.Z < edge + 1 then
				humanoid:ChangeState(State.Jumping)
				jumped = true
				fellAt = os.clock()
			end
			return H.carrying() == nil
		end, 8)
		result.reason = player:GetAttribute("LastDropReason")
		local returnStarted = nil
		result.returned = waitUntil(function()
			if not returnStarted and player:GetAttribute("InFlight") == "return" then
				returnStarted = os.clock()
			end
			return attr("ReturnCount") > returns
		end, 15)
		result.fallSeconds = returnStarted and round(returnStarted - fellAt)
		result.returnSeconds = returnStarted and round(os.clock() - returnStarted)
		task.wait(0.5)
		local landing = L2.landing
		local target = Vector3.new(landing.x, landing.top + H.standHeight(humanoid, root), landing.z)
		result.endOffset = round((root.Position - target).Magnitude)
		result.onLanding = (flat(root.Position) - flat(target)).Magnitude < 3
			and math.abs(root.Position.Y - target.Y) < 1.5
		local after = H.counts()
		result.dropDelta = after.drops - before.drops
		result.markerBack = H.marker(3, 2):GetAttribute("Available") == true
		return result.dropped
			and result.reason == "catchcloud"
			and result.dropDelta == 1
			and result.returned
			and result.onLanding
			and result.markerBack
	end,
}

tests[11] = {
	name = "l2Skill",
	timeout = 90,
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD)
		local humanoid, root = H.character()
		local ledge = ledgePart(L2)
		local skill = part(L2, { "Climb", L2.skillLedge.name })
		result.tries = {}
		local made = 0
		JumpAssist.setEnabled(false)
		for _ = 1, 3 do
			local returns = attr("ReturnCount")
			standOn(Vector3.new(skill.Position.X, topOf(ledge), ledge.Position.Z), -Vector3.zAxis)
			local jump = GrayboxWalk.jump(humanoid, root, ledge, skill)
			table.insert(result.tries, { ok = jump.ok, takeoffBeforeEdge = round(jump.takeoffBeforeEdge) })
			if jump.ok then
				made += 1
			else
				-- A miss lands on the return cloud; wait for the ride back before the next try.
				waitUntil(function()
					return attr("ReturnCount") > returns
				end, 15)
			end
		end
		JumpAssist.setEnabled(true)
		result.made = made
		-- From the skill ledge, grab its critter.
		standOn(Vector3.new(skill.Position.X, topOf(skill), skill.Position.Z + 1.5), -Vector3.zAxis)
		local spawnMarker = part(L2, { "CritterSpawns", "CritterSpawnSkill" })
		result.skillMarker = spawnMarker:GetAttribute("SkillLedge") == true
		result.grabbed = H.pressPrompt(spawnMarker)
		result.species = H.carrying()
		return made >= 1 and result.skillMarker and result.grabbed
	end,
}

tests[12] = {
	name = "fullLoop",
	timeout = 150,
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD)
		local before = H.counts()
		local humanoid, root = H.character()
		local h = H.standHeight(humanoid, root)
		local legs = {}
		result.legs = legs
		local legStart = os.clock()
		local function leg(name, ok)
			legs[#legs + 1] = { name = name, seconds = round(os.clock() - legStart), ok = ok }
			legStart = os.clock()
			return ok
		end
		H.teleport(Vector3.new(0, 4, 14))
		legStart = os.clock()
		-- 1. Walk from the plaza to the Sky Spring pad (the launch starts when you stand on it).
		local spring = Workspace.Graybox.Hub:WaitForChild("SkySpring_Layer2", 10)
		local launches = attr("LaunchCount")
		local ok = leg(
			"walkToSpring",
			waitUntil(function()
				humanoid:MoveTo(Vector3.new(spring.Position.X, topOf(spring), spring.Position.Z))
				return player:GetAttribute("InFlight") ~= nil or attr("LaunchCount") > launches
			end, 10)
		)
		-- 2. The launch, until standing on the landing ledge.
		ok = ok
			and leg("launch", waitUntil(function()
				return attr("LaunchCount") > launches and player:GetAttribute("InFlight") == nil
			end, 15) and player:GetAttribute("LaunchOutcome") == "landed")
		-- 3. The climb (normal play: JumpAssist on).
		if ok then
			humanoid:MoveTo(root.Position)
			task.wait(0.3)
			local jumps, climbed = climb(L2)
			result.climbJumps = #jumps
			ok = leg("climb", climbed)
		end
		-- 4. Walk to a critter and grab it.
		if ok then
			local spawnMarker = H.marker(1, 2)
			local spot = Vector3.new(spawnMarker.Position.X, topOf(ledgePart(L2)), spawnMarker.Position.Z + 1.5)
			ok = GrayboxWalk.walkTo(humanoid, root, spot, function()
				return topOf(ledgePart(L2))
			end, h) and H.pressPrompt(spawnMarker)
			ok = leg("grab", ok)
		end
		-- 5. Down the fast drop to the Home deck.
		if ok then
			ok = leg("fastDrop", fastRoute(L2, result))
		end
		-- 6. Onto the Home Cloud and the ride to the plaza.
		if ok then
			ok = leg("homeCloudRide", rideHome(result))
		end
		-- 7. Walk to your own nest plot; delivering is automatic on arrival.
		if ok then
			local plot = H.plotByIndex(player:GetAttribute("PlotIndex"))
			result.plotIndex = player:GetAttribute("PlotIndex")
			local walked = H.walkGround(H.waypointsToPlot(plot))
			local delivered = walked
				and waitUntil(function()
					return H.counts().delivered > before.delivered
				end, 3)
			ok = leg("walkToNestAndDeliver", delivered)
		end
		local total = 0
		for _, l in legs do
			total += l.seconds
		end
		result.totalSeconds = round(total)
		local after = H.counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		return ok and result.deliveredDelta == 1 and result.dropDelta == 0
	end,
}

function LayerTests.runAll(only)
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("LayerTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("LayerTestStatus", status)
		end
		save("running")
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			player:SetAttribute("LayerTestStep", test.name)
			H.ensureEmpty()
			local result = { name = test.name }
			local frames, elapsed = 0, 0
			local frameConnection = RunService.PreSimulation:Connect(function(dt)
				frames += 1
				elapsed += dt
			end)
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
			local timeout = test.timeout or DEFAULT_TIMEOUT
			while not finished and os.clock() - start < timeout do
				RunService.PreSimulation:Wait()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
				JumpAssist.setEnabled(true)
			end
			frameConnection:Disconnect()
			result.passed = passed and finished
			result.testSeconds = round(os.clock() - start)
			result.fps = math.floor(frames / math.max(elapsed, 1e-3) * 10) / 10
			results.tests[#results.tests + 1] = result
			save("running")
		end
		H.ensureEmpty()
		setBounce(0)
		save("done")
	end)
end

return LayerTests
