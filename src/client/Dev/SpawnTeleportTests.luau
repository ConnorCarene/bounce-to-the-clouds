--[[
	SpawnTeleportTests: Studio-only checks for the Spawn button (SpawnTeleportService) and the Drop
	button (CarryService's DropCritter remote).

	Start it with the LocalPlayer attribute SpawnTestRun (see RunJumpTrials); SpawnTestOnly = "a,b"
	runs only those tests. Results are saved after every test to SpawnTestResults (JSON);
	SpawnTestStatus is "running" or "done". Presses go through the real buttons' remotes, so the
	server's checks are the ones tested (the buttons themselves only grey out).

	1  l1Course   on layer 1's Loop ledge (a checkpoint): ready, a press lands you on the start pad
	              and clears the checkpoint
	2  hub        on the plaza ground: ready, a press lands you on layer 1's start pad
	3  l2Course   on a layer-2 climb pad: a press lands you on the landing ledge
	4  carrying   carrying a layer-2 critter: greyed with SpawnBlocked = "carrying", a press is
	              refused, and nothing is dropped
	5  drop       carrying, then the Drop button's remote: the critter is dropped ("manual") and the
	              Spawn button lights up again
	6  locked     on layer 2 with too little Bounce for it: the height ceiling sends you to the
	              plaza, and a press then goes to layer 1's start, not layer 2's
	7  ride       mid Home Cloud ride: greyed with SpawnBlocked = "flight", a press is refused
	8  cooldown   two presses in a row: only the first teleports
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local SpawnTeleportTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local waitUntil = GrayboxWalk.waitUntil
local L1, L2 = Layouts.Layer1, Layouts.Layer2
local TIMEOUT = 40

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function attr(name)
	return player:GetAttribute(name) or 0
end

local function setBounce(value)
	remotes:WaitForChild("DevSetBounce"):FireServer(value)
	return waitUntil(function()
		return player:GetAttribute("Bounce") == value
	end, 3)
end

local function standOnTop(x, top, z)
	local humanoid, root = H.character()
	H.teleport(Vector3.new(x, top + H.standHeight(humanoid, root) + 0.05, z))
end

-- True if the character is standing over `pad` (a Layouts entry), within a few studs of its top.
local function onPad(pad)
	local _, root = H.character()
	if not root then
		return false
	end
	local p = root.Position
	return math.abs(p.X - pad.x) <= pad.sx / 2
		and math.abs(p.Z - pad.z) <= pad.sz / 2
		and p.Y > pad.top
		and p.Y < pad.top + 8
end

local function press()
	task.wait(Config.SpawnTeleport.Cooldown + 0.1)
	remotes:WaitForChild("SpawnTeleport"):FireServer()
end

local function ready(expected, seconds)
	return waitUntil(function()
		return player:GetAttribute("SpawnReady") == expected
	end, seconds or 2)
end

-- Presses and waits for the teleport; true if it happened and you're on `pad`.
local function pressAndLand(result, pad)
	local count = attr("SpawnTeleportCount")
	press()
	result.teleported = waitUntil(function()
		return attr("SpawnTeleportCount") > count
	end, 8)
	task.wait(0.3)
	result.onStart = onPad(pad)
	return result.teleported and result.onStart
end

-- Expects a press to be refused: still greyed, no teleport.
local function refused(result)
	result.greyed = ready(false)
	local count = attr("SpawnTeleportCount")
	press()
	task.wait(1)
	result.teleported = attr("SpawnTeleportCount") > count
	return result.greyed and not result.teleported
end

local tests = {}

tests[1] = {
	name = "l1Course",
	run = function(result)
		setBounce(0)
		local ledge = L1.climb[#L1.climb]
		standOnTop(ledge.x, ledge.top, ledge.z)
		result.checkpointSet = waitUntil(function()
			return player:GetAttribute("Checkpoint") ~= nil
		end, 3)
		result.ready = ready(true)
		local landed = pressAndLand(result, L1.climb[1])
		result.checkpointCleared = player:GetAttribute("Checkpoint") == nil
		result.layer = player:GetAttribute("SpawnLayer")
		return result.checkpointSet and result.ready and landed and result.checkpointCleared and result.layer == 1
	end,
}

tests[2] = {
	name = "hub",
	run = function(result)
		local home = Config.SkySpring.HomeArrival
		standOnTop(home.X, 0, home.Z)
		result.ready = ready(true)
		return result.ready and pressAndLand(result, L1.climb[1])
	end,
}

tests[3] = {
	name = "l2Course",
	run = function(result)
		result.bounce = setBounce(Config.World.Layers[2].bounce)
		local pad = L2.zones[1].pads[3]
		standOnTop(pad.x, pad.top, pad.z)
		result.ready = ready(true)
		local landed = pressAndLand(result, L2.landing)
		result.layer = player:GetAttribute("SpawnLayer")
		return result.ready and landed and result.layer == 2
	end,
}

tests[4] = {
	name = "carrying",
	run = function(result)
		result.bounce = setBounce(Config.World.Layers[2].bounce)
		local before = H.counts()
		result.grabbed = H.grab(2) ~= nil
		if not result.grabbed then
			return false
		end
		local ok = refused(result)
		result.blocked = player:GetAttribute("SpawnBlocked")
		result.stillCarrying = H.carrying() ~= nil
		result.dropDelta = H.counts().drops - before.drops
		return ok and result.blocked == "carrying" and result.stillCarrying and result.dropDelta == 0
	end,
}

tests[5] = {
	name = "drop",
	run = function(result)
		result.bounce = setBounce(Config.World.Layers[2].bounce)
		local before = H.counts()
		result.grabbed = H.grab(2) ~= nil
		if not result.grabbed then
			return false
		end
		result.greyedWhileCarrying = ready(false)
		remotes:WaitForChild("DropCritter"):FireServer()
		result.dropped = waitUntil(function()
			return H.carrying() == nil
		end, 3)
		local after = H.counts()
		result.dropDelta = after.drops - before.drops
		result.reason = after.reason
		result.readyAfter = ready(true)
		return result.greyedWhileCarrying
			and result.dropped
			and result.dropDelta == 1
			and result.reason == "manual"
			and result.readyAfter
	end,
}

tests[6] = {
	name = "locked",
	run = function(result)
		-- On layer 2 without the Bounce for it, SkySpringService's height ceiling sends you to the
		-- plaza. A press from there must take you to layer 1's start, never layer 2's.
		result.bounce = setBounce(0)
		local pad = L2.zones[1].pads[2]
		standOnTop(pad.x, pad.top, pad.z)
		local _, root = H.character()
		result.sentDown = waitUntil(function()
			return root.Position.Y < Config.World.Layers[2].baseY - Config.SpawnTeleport.FloorMargin
		end, 4)
		result.ready = ready(true, 3)
		local landed = pressAndLand(result, L1.climb[1])
		result.layer = player:GetAttribute("SpawnLayer")
		setBounce(Config.World.Layers[2].bounce)
		return result.sentDown and result.ready and landed and result.layer == 1
	end,
}

tests[7] = {
	name = "ride",
	run = function(result)
		result.bounce = setBounce(Config.World.Layers[2].bounce)
		standOnTop(L2.deck.x - L2.deck.sx / 2 + 2, L2.deck.top, L2.deck.z)
		local humanoid = H.character()
		local cloud = L2.homeCloud
		result.rideStarted = waitUntil(function()
			humanoid:MoveTo(Vector3.new(cloud.x, cloud.top, cloud.z))
			return player:GetAttribute("InFlight") == "ride"
		end, 8)
		if not result.rideStarted then
			return false
		end
		result.greyed = ready(false, 1)
		result.blocked = player:GetAttribute("SpawnBlocked")
		local count = attr("SpawnTeleportCount")
		remotes:WaitForChild("SpawnTeleport"):FireServer()
		task.wait(0.8)
		result.teleported = attr("SpawnTeleportCount") > count
		-- Let the ride finish before the next test.
		waitUntil(function()
			return player:GetAttribute("InFlight") == nil
		end, Config.SkySpring.HomeRideSeconds + 4)
		return result.greyed and result.blocked == "flight" and not result.teleported
	end,
}

tests[8] = {
	name = "cooldown",
	run = function(result)
		local home = Config.SkySpring.HomeArrival
		standOnTop(home.X, 0, home.Z)
		ready(true)
		local count = attr("SpawnTeleportCount")
		press()
		waitUntil(function()
			return attr("SpawnTeleportCount") > count
		end, 6)
		standOnTop(home.X, 0, home.Z)
		ready(true)
		remotes:WaitForChild("SpawnTeleport"):FireServer()
		task.wait(1)
		result.teleports = attr("SpawnTeleportCount") - count
		return result.teleports == 1
	end,
}

function SpawnTeleportTests.runAll(only: { string }?)
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("SpawnTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("SpawnTestStatus", status)
		end
		save("running")
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			player:SetAttribute("SpawnTestStep", test.name)
			H.ensureEmpty()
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
			while not finished and os.clock() - start < TIMEOUT do
				RunService.PreSimulation:Wait()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
			end
			result.passed = passed and finished
			table.insert(results.tests, result)
			save("running")
		end
		H.ensureEmpty()
		H.teleport(Vector3.new(0, 4, 0))
		save("done")
	end)
end

return SpawnTeleportTests
