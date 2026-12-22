--[[
	PlotTeleportTests: Studio-only checks for the Plot button (PlotTeleportService).

	Start it with the LocalPlayer attribute PlotTestRun (see RunJumpTrials); PlotTestOnly = "a,b" runs
	only those tests. Results are saved after every test to PlotTestResults (JSON); PlotTestStatus is
	"running" or "done". Presses go through the real button's remote, so the server's checks are the
	ones tested (the button itself only greys out).

	1  plaza      on the plaza ground: ready, and a press lands you on your own plot
	2  l1Pad      on a layer-1 climb pad: greyed out, and a press is refused
	3  l2Course   on a layer-2 climb pad: greyed out, and a press is refused
	4  l2Deck     carrying a layer-2 critter on the Home deck: a press takes you and the critter
	              home, and it's delivered (no drop)
	5  l2Ride     carrying, mid Home Cloud ride: a press ends the ride on your plot, delivered
	6  cooldown   two presses in a row: only the first teleports
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local PlotTeleportTests = {}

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

local function myPlot()
	return H.plotByIndex(player:GetAttribute("PlotIndex"))
end

local function onMyPlot()
	local plot = myPlot()
	local _, root = H.character()
	if not plot or not root then
		return false
	end
	local localPoint = plot.CFrame:PointToObjectSpace(root.Position)
	return math.abs(localPoint.X) <= plot.Size.X / 2
		and math.abs(localPoint.Z) <= plot.Size.Z / 2
		and localPoint.Y <= Config.Carry.PlotHeight
end

-- Waits out the server's cooldown, then presses (fires the button's remote).
local function press()
	task.wait(Config.PlotTeleport.Cooldown + 0.1)
	remotes:WaitForChild("PlotTeleport"):FireServer()
end

local function ready(expected, seconds)
	return waitUntil(function()
		return player:GetAttribute("PlotReady") == expected
	end, seconds or 2)
end

-- Expects a press to be refused: still greyed, no teleport.
local function refused(result)
	result.greyed = ready(false)
	local count = attr("PlotTeleportCount")
	press()
	task.wait(1)
	result.teleported = attr("PlotTeleportCount") > count
	return result.greyed and not result.teleported
end

local function grabLayer2(result)
	result.bounce = setBounce(Config.World.Layers[2].bounce)
	result.grabbed = H.grab(2) ~= nil
	return result.grabbed
end

local tests = {}

tests[1] = {
	name = "plaza",
	run = function(result)
		local home = Config.SkySpring.HomeArrival
		standOnTop(home.X, 0, home.Z)
		result.ready = ready(true)
		local count = attr("PlotTeleportCount")
		press()
		result.teleported = waitUntil(function()
			return attr("PlotTeleportCount") > count
		end, 6)
		task.wait(0.3)
		result.onPlot = onMyPlot()
		return result.ready and result.teleported and result.onPlot
	end,
}

tests[2] = {
	name = "l1Pad",
	run = function(result)
		local pad = L1.climb[math.max(2, #L1.climb - 1)]
		standOnTop(pad.x, pad.top, pad.z)
		return refused(result)
	end,
}

tests[3] = {
	name = "l2Course",
	run = function(result)
		result.bounce = setBounce(Config.World.Layers[2].bounce)
		local pad = L2.zones[1].pads[2]
		standOnTop(pad.x, pad.top, pad.z)
		return refused(result)
	end,
}

tests[4] = {
	name = "l2Deck",
	run = function(result)
		local before = H.counts()
		if not grabLayer2(result) then
			return false
		end
		-- The deck's west end, clear of the Home Cloud in its middle.
		standOnTop(L2.deck.x - L2.deck.sx / 2 + 2, L2.deck.top, L2.deck.z)
		result.ready = ready(true)
		press()
		result.delivered = waitUntil(function()
			return H.counts().delivered > before.delivered
		end, 8)
		result.onPlot = onMyPlot()
		result.dropDelta = H.counts().drops - before.drops
		return result.ready and result.delivered and result.onPlot and result.dropDelta == 0
	end,
}

tests[5] = {
	name = "l2Ride",
	run = function(result)
		local before = H.counts()
		if not grabLayer2(result) then
			return false
		end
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
		task.wait(0.8)
		result.ready = player:GetAttribute("PlotReady") == true
		remotes:WaitForChild("PlotTeleport"):FireServer()
		result.delivered = waitUntil(function()
			return H.counts().delivered > before.delivered
		end, 8)
		result.rideEnded = player:GetAttribute("InFlight") == nil
		-- The server delivers as soon as its copy of the character is on the plot; this device's
		-- copy can lag a moment behind after a cancelled ride.
		result.onPlot = waitUntil(onMyPlot, 2)
		local _, root = H.character()
		result.at = root and tostring(root.Position)
		result.dropDelta = H.counts().drops - before.drops
		return result.ready and result.delivered and result.rideEnded and result.onPlot and result.dropDelta == 0
	end,
}

tests[6] = {
	name = "cooldown",
	run = function(result)
		local home = Config.SkySpring.HomeArrival
		standOnTop(home.X, 0, home.Z)
		ready(true)
		local count = attr("PlotTeleportCount")
		press()
		waitUntil(function()
			return attr("PlotTeleportCount") > count
		end, 6)
		standOnTop(home.X, 0, home.Z)
		ready(true)
		remotes:WaitForChild("PlotTeleport"):FireServer()
		task.wait(1)
		result.teleports = attr("PlotTeleportCount") - count
		return result.teleports == 1
	end,
}

function PlotTeleportTests.runAll(only: { string }?)
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("PlotTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("PlotTestStatus", status)
		end
		save("running")
		for _, test in tests do
			if only and not table.find(only, test.name) then
				continue
			end
			player:SetAttribute("PlotTestStep", test.name)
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

return PlotTeleportTests
