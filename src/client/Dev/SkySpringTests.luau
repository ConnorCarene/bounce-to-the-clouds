--[[
	SkySpringTests: Studio-only checks for the Sky Spring launch, the Home Cloud ride, the height
	ceiling and carrying.

	Start it with the LocalPlayer attribute SkySpringTestRun (see RunJumpTrials). Bounce is set
	through the Studio-only DevSetBounce remote. Results come from the attributes the server sets
	(LaunchCount, LaunchOutcome, RideCount, RejectCount, LastRejectReason, Carrying, DropCount) and
	from what the client sees (the flight's highest point, where it ends). Every test has a timeout,
	and results are saved after each one to SkySpringTestResults (JSON); SkySpringTestStatus is
	"running" or "done".

	 1 short0        Bounce 0: falls short (by ShortfallMax), lands on the cloud, rides home
	 2 short999      Bounce 999: falls just short (by ~ShortfallMin), lands on the cloud, rides home
	 3 land1000      Bounce 1,000: lands on the ledge
	 4 land1e6       Bounce 1,000,000: lands on the same spot, no higher peak (capped); rides home
	 5 fakeArrival   Bounce 999, the client fakes an arrival on the ledge -> rejected, back to plaza
	 6 ceiling       Bounce 999, teleport onto layer 2 without a launch -> rejected (height ceiling)
	 7 short3        Bounce one under layer 3's threshold, its pad: falls short, rides home
	 8 land3         layer 3's threshold, its pad: lands on layer 3's ledge
	 9 homeRide      carrying a critter on layer 2, step on the Home Cloud -> plaza, no drop, <= 5 s
	10 carryNoLaunch carrying, step on the pad -> no launch, still carrying
	The carrying ones go last: the bot can't always let go of a critter afterwards.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local SkyFlight = require(script.Parent.Parent.Movement.SkyFlight)

local SkySpringTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local waitUntil = GrayboxWalk.waitUntil
local topOf = GrayboxWalk.topOf
local TEST_TIMEOUT = 40
local LEDGE_TOP = Config.World.Layers[2].baseY
local THRESHOLD = Config.World.Layers[2].bounce

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function setBounce(value)
	remotes:WaitForChild("DevSetBounce"):FireServer(value)
	return waitUntil(function()
		return player:GetAttribute("Bounce") == value
	end, 3)
end

local function pad(layer: number?)
	return Workspace:WaitForChild("Graybox", 10)
		:WaitForChild("Hub", 10)
		:WaitForChild("SkySpring_Layer" .. (layer or 2), 10)
end

local function attr(name)
	return player:GetAttribute(name) or 0
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function atPlaza()
	local _, root = H.character()
	return (flat(root.Position) - flat(Config.SkySpring.HomeArrival)).Magnitude < 6 and root.Position.Y < 12
end

-- Expected shortfall at the feet, same formula as the server.
local function expectedGap(bounce)
	local s = Config.SkySpring
	local ratio = math.clamp(math.log10(1 + bounce) / math.log10(1 + THRESHOLD), 0, 1)
	return s.ShortfallMin + (s.ShortfallMax - s.ShortfallMin) * (1 - ratio)
end

-- Steps onto the pad and waits for the launch to finish. Returns a table with the outcome, the
-- flight the server sent, the highest root height seen and where the character was at the end.
local function launchOnce(timeout, layer: number?)
	local humanoid, root = H.character()
	local before = attr("LaunchCount")
	local flight, rideStart = nil, nil
	local connection = remotes:WaitForChild("SkySpring").OnClientEvent:Connect(function(message, data)
		if message == "fly" and data.kind == "launch" then
			flight = data
		elseif message == "fly" and data.kind == "ride" and flight and not rideStart then
			-- A short launch chains into a ride; the ride starts where the server saw the launch end.
			rideStart = data.start
		end
	end)
	local pausedSeconds, pausedAt = 0, nil
	local pauseWatch = player:GetPropertyChangedSignal("GameplayPaused"):Connect(function()
		if player.GameplayPaused then
			pausedAt = os.clock()
		elseif pausedAt then
			pausedSeconds += os.clock() - pausedAt
			pausedAt = nil
		end
	end)
	local maxY = -math.huge
	local tracker = RunService.PreSimulation:Connect(function()
		maxY = math.max(maxY, root.Position.Y)
	end)
	local p = pad(layer)
	H.teleport(Vector3.new(p.Position.X, topOf(p) + H.standHeight(humanoid, root) + 0.05, p.Position.Z))
	local done = waitUntil(function()
		return attr("LaunchCount") > before
	end, timeout or 15)
	if flight and not rideStart and player:GetAttribute("LaunchOutcome") == "short" then
		waitUntil(function()
			return rideStart ~= nil
		end, 3)
	end
	tracker:Disconnect()
	connection:Disconnect()
	pauseWatch:Disconnect()
	return {
		rideStart = rideStart,
		pausedSeconds = math.floor(pausedSeconds * 100) / 100,
		done = done,
		outcome = player:GetAttribute("LaunchOutcome"),
		flight = flight,
		maxY = maxY,
		final = root.Position,
		stand = H.standHeight(humanoid, root),
	}
end

local function waitRideHome(beforeRides)
	local ok = waitUntil(function()
		return attr("RideCount") > beforeRides
	end, 10)
	task.wait(0.3)
	return ok and atPlaza()
end

local reference = {}

local tests = {}

local function shortTest(name, bounce)
	return {
		name = name,
		run = function(result)
			result.bounceSet = setBounce(bounce)
			local rides = attr("RideCount")
			local launch = launchOnce()
			result.outcome = launch.outcome
			result.peakFeet = launch.maxY - launch.stand
			result.shortBy = LEDGE_TOP - result.peakFeet
			result.expectedShortBy = expectedGap(bounce)
			result.pausedSeconds = launch.pausedSeconds
			result.endOffTarget = launch.flight
				and launch.rideStart
				and (launch.rideStart - launch.flight.target).Magnitude
			result.landedOnCloud = result.endOffTarget ~= nil and result.endOffTarget < 3
			result.rodeHome = waitRideHome(rides)
			return launch.done
				and result.outcome == "short"
				and math.abs(result.shortBy - result.expectedShortBy) < 3
				and result.landedOnCloud
				and result.rodeHome
		end,
	}
end

tests[1] = shortTest("short0", 0)
tests[2] = shortTest("short999", 999)

tests[3] = {
	name = "land1000",
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD)
		local launch = launchOnce()
		result.outcome = launch.outcome
		result.pausedSeconds = launch.pausedSeconds
		result.maxY = launch.maxY
		result.final = tostring(launch.final)
		local target = launch.flight and launch.flight.target
		result.offTarget = target and (launch.final - target).Magnitude
		result.feetAboveLedge = launch.final.Y - launch.stand - LEDGE_TOP
		reference.final = launch.final
		reference.maxY = launch.maxY
		reference.target = target
		return launch.done
			and result.outcome == "landed"
			and result.offTarget ~= nil
			and result.offTarget < 1.5
			and math.abs(result.feetAboveLedge) < 1
	end,
}

tests[4] = {
	name = "land1e6",
	run = function(result)
		result.bounceSet = setBounce(1000000)
		local launch = launchOnce()
		result.outcome = launch.outcome
		result.maxY = launch.maxY
		result.sameSpot = reference.final and (launch.final - reference.final).Magnitude
		result.peakDifference = reference.maxY and (launch.maxY - reference.maxY)
		-- Ride home from layer 2 (no critter).
		local cloud = Workspace.Graybox:WaitForChild("Layer2_KiteCliffs", 10):WaitForChild("HomeCloud", 10)
		local humanoid, root = H.character()
		local rides = attr("RideCount")
		task.wait(Config.SkySpring.Cooldown)
		H.teleport(Vector3.new(cloud.Position.X, topOf(cloud) + H.standHeight(humanoid, root) + 0.05, cloud.Position.Z))
		result.rodeHome = waitRideHome(rides)
		return launch.done
			and result.outcome == "landed"
			and result.sameSpot ~= nil
			and result.sameSpot < 0.5
			and math.abs(result.peakDifference) < 0.5
			and result.rodeHome
	end,
}

tests[5] = {
	name = "fakeArrival",
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD - 1)
		local rejects = attr("RejectCount")
		local fake = reference.target or Vector3.new(-18, LEDGE_TOP + 3.4, -22)
		SkyFlight.testArrivalHook = function(root)
			root.CFrame = CFrame.new(fake)
			task.wait(0.3) -- let the moved position replicate before reporting
		end
		local launch = launchOnce()
		SkyFlight.testArrivalHook = nil
		result.outcome = launch.outcome
		result.rejected = attr("RejectCount") > rejects
		result.reason = player:GetAttribute("LastRejectReason")
		task.wait(0.5)
		local _, root = H.character()
		result.backDown = root.Position.Y < 50
		return result.outcome == "rejected" and result.rejected and result.backDown
	end,
}

tests[6] = {
	name = "ceiling",
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD - 1)
		local rejects = attr("RejectCount")
		local _, root = H.character()
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(reference.target or Vector3.new(-18, LEDGE_TOP + 3.4, -22))
		local teleportedAt = os.clock()
		result.rejected = waitUntil(function()
			return attr("RejectCount") > rejects
		end, 3)
		result.secondsToReject = os.clock() - teleportedAt
		result.reason = player:GetAttribute("LastRejectReason")
		task.wait(0.5)
		result.backDown = root.Position.Y < 50
		return result.rejected and result.reason == "height ceiling" and result.backDown
	end,
}

local LAYER3 = Config.World.Layers[3]

tests[7] = {
	name = "short3",
	run = function(result)
		result.bounceSet = setBounce(LAYER3.bounce - 1)
		local rides = attr("RideCount")
		local launch = launchOnce(nil, 3)
		result.outcome = launch.outcome
		result.shortBy = LAYER3.baseY - (launch.maxY - launch.stand)
		result.rodeHome = waitRideHome(rides)
		return launch.done and result.outcome == "short" and result.shortBy > 0 and result.rodeHome
	end,
}

tests[8] = {
	name = "land3",
	run = function(result)
		result.bounceSet = setBounce(LAYER3.bounce)
		local launch = launchOnce(nil, 3)
		result.outcome = launch.outcome
		local target = launch.flight and launch.flight.target
		result.offTarget = target and (launch.final - target).Magnitude
		result.targetY = target and target.Y
		return launch.done
			and result.outcome == "landed"
			and result.offTarget ~= nil
			and result.offTarget < 1.5
			and target.Y > LAYER3.baseY - 5
	end,
}

tests[9] = {
	name = "homeRide",
	run = function(result)
		result.bounceSet = setBounce(THRESHOLD)
		local before = H.counts()
		result.grabbed = H.grab() ~= nil
		if not result.grabbed then
			return false
		end
		-- Carry it up to layer 2 (a dev teleport; launching while carrying isn't allowed).
		local humanoid = H.character()
		-- To the Home deck's west end, clear of the Home Cloud in its middle.
		local deck = Layouts.Layer2.deck
		H.teleport(Vector3.new(deck.x - deck.sx / 2 + 2, deck.top + 3.4, deck.z))
		local cloud = Workspace.Graybox:WaitForChild("Layer2_KiteCliffs", 10):WaitForChild("HomeCloud", 10)
		local rides = attr("RideCount")
		local rideStarted, rideEnded = nil, nil
		local watcher = player:GetAttributeChangedSignal("InFlight"):Connect(function()
			if player:GetAttribute("InFlight") == "ride" then
				rideStarted = os.clock()
			elseif rideStarted and not rideEnded then
				rideEnded = os.clock()
			end
		end)
		-- Walk across the deck onto the cloud.
		result.walked = waitUntil(function()
			humanoid:MoveTo(Vector3.new(cloud.Position.X, topOf(cloud), cloud.Position.Z))
			return player:GetAttribute("InFlight") == "ride"
		end, 10)
		result.rodeHome = waitRideHome(rides)
		watcher:Disconnect()
		result.rideSeconds = rideStarted and rideEnded and (rideEnded - rideStarted)
		local after = H.counts()
		result.stillCarrying = H.carrying() ~= nil
		result.dropDelta = after.drops - before.drops
		return result.walked
			and result.rodeHome
			and result.stillCarrying
			and result.dropDelta == 0
			and result.rideSeconds ~= nil
			and result.rideSeconds <= 5.5
	end,
}

tests[10] = {
	name = "carryNoLaunch",
	keepCarry = true,
	run = function(result)
		result.carryingAtStart = H.carrying() ~= nil
		if not result.carryingAtStart then
			result.grabbed = H.grab() ~= nil
			H.teleport(Vector3.new(0, 4, 0))
		end
		local launches = attr("LaunchCount")
		local humanoid, root = H.character()
		local p = pad()
		H.teleport(Vector3.new(p.Position.X, topOf(p) + H.standHeight(humanoid, root) + 0.05, p.Position.Z))
		task.wait(2.5)
		result.launched = attr("LaunchCount") > launches or player:GetAttribute("InFlight") ~= nil
		result.stillCarrying = H.carrying() ~= nil
		result.onPad = root.Position.Y < 10
		return not result.launched and result.stillCarrying and result.onPad
	end,
}

function SkySpringTests.runAll(only)
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("SkySpringTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("SkySpringTestStatus", status)
		end
		save("running")
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			player:SetAttribute("SkySpringTestStep", test.name)
			if not test.keepCarry then
				H.ensureEmpty()
			end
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
			while not finished and os.clock() - start < TEST_TIMEOUT do
				RunService.PreSimulation:Wait()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
				SkyFlight.testArrivalHook = nil
			end
			frameConnection:Disconnect()
			result.passed = passed and finished
			result.seconds = math.floor((os.clock() - start) * 10) / 10
			result.fps = math.floor(frames / math.max(elapsed, 1e-3) * 10) / 10
			results.tests[#results.tests + 1] = result
			save("running")
		end
		H.ensureEmpty()
		setBounce(0)
		save("done")
	end)
end

return SkySpringTests
