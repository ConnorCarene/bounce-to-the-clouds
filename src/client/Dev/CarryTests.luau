--[[
	CarryTests: Studio-only checks for the server's carry and drop rules (CarryService).

	The tests drive the local character (MoveTo, and ChangeState jumps: script writes to
	Humanoid.Jump are ignored) and read the results from the player attributes the server sets:
	Carrying, Delivered, DropCount, LastDropReason. Grabs go through the real ProximityPrompt
	(InputHoldBegin/End), so the server's distance check runs. JumpAssist stays on, as in play.

	Each test has a timeout and fails instead of waiting forever. Results are saved after every test
	to the LocalPlayer attribute CarryTestResults (JSON); CarryTestStatus is "running" or "done".
	Start it with the LocalPlayer attribute CarryTestRun (see RunJumpTrials).

	1 deliver:      grab, walk the safe path home, walk onto your own plot -> Delivered + 1, no drop
	2 catchcloud:   grab, jump off the ledge -> dropped, reason "catchcloud", critter back at the ledge
	3 climb:        carry along the whole climb with normal jumps -> no drop
	4 standstill:   stand on the ledge for 3 s while carrying -> no drop
	5 offroute:     teleport to a spot outside every zone -> dropped after ~0.4 s, reason "offroute"
	6 otherplot:    walk onto another player's plot while carrying -> nothing happens
	7 groundWalk:   from the plaza to your nest on the ground through layer 1's catch-cloud area,
	                jumping on the ground there twice -> delivered, no drop
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local CarryTests = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType
local waitUntil = GrayboxWalk.waitUntil
local topOf = GrayboxWalk.topOf
local TEST_TIMEOUT = 30
local OFFROUTE_SPOT = Vector3.new(60, 60, 60) -- high above the hub, outside every zone

local function character()
	local model = player.Character or player.CharacterAdded:Wait()
	return model:WaitForChild("Humanoid", 5), model:WaitForChild("HumanoidRootPart", 5)
end

local function standHeight(humanoid, root)
	return humanoid.HipHeight + root.Size.Y / 2
end

local function layout(layerIndex)
	return if layerIndex == 2 then Layouts.Layer2 else Layouts.Layer1
end

local function layer(layerIndex)
	return Workspace:WaitForChild("Graybox", 10):WaitForChild(layout(layerIndex).folder, 10)
end

local function pads()
	local climb = layer():WaitForChild("Climb", 10)
	local list = {}
	for _, name in GrayboxWalk.CLIMB do
		table.insert(list, climb:WaitForChild(name, 10))
	end
	return list
end

local function marker(index, layerIndex)
	return layer(layerIndex):WaitForChild("CritterSpawns", 10):WaitForChild("CritterSpawn" .. index, 10)
end

local function teleport(position, look)
	local humanoid, root = character()
	humanoid:MoveTo(position)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(position, position + (look or -Vector3.zAxis))
	waitUntil(function()
		return GrayboxWalk.isGrounded(humanoid)
	end, 2)
	task.wait(0.2)
end

local function carrying()
	return player:GetAttribute("Carrying")
end

-- Drop whatever is carried by going off-route, so each test starts clean.
local function ensureEmpty()
	if not carrying() then
		return true
	end
	local _, root = character()
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(OFFROUTE_SPOT)
	local ok = waitUntil(function()
		return carrying() == nil
	end, 3)
	teleport(Vector3.new(0, 4, 0))
	return ok
end

-- Press a spawn marker's prompt until it takes (the character must already be beside it).
local function pressPrompt(spawnMarker)
	local prompt = spawnMarker:WaitForChild("ProximityPrompt", 5)
	-- The critter hides in a cloud near the spawn point, among decoy clouds and the other spawns'
	-- critters (HuntService), and only one "Poke" prompt shows at a time. Turn the others off on
	-- this device while pressing, so this one is the one shown.
	local others = {}
	for _, other in Workspace:GetDescendants() do
		if other:IsA("ProximityPrompt") and other ~= prompt and other.Enabled then
			other.Enabled = false
			table.insert(others, other)
		end
	end
	local function restore()
		for _, other in others do
			if other.Parent then
				other.Enabled = true
			end
		end
	end
	-- The client only triggers a prompt it is currently showing. Right after a teleport, or right
	-- after the prompt is re-enabled, it may not be shown yet, so press it again until it takes.
	for attempt = 1, 6 do
		CarryTests.lastGrabAttempts = attempt
		prompt:InputHoldBegin()
		task.wait(0.1)
		prompt:InputHoldEnd()
		if waitUntil(function()
			return carrying() ~= nil
		end, 0.5) then
			restore()
			return true
		end
	end
	restore()
	return false
end

-- Stand next to a spawn marker on a layer's critter ledge and press its prompt. Returns true once
-- carrying. (Layer 2 needs Bounce at its threshold first, or the height ceiling sends you back.)
local function grab(index, layerIndex)
	local spec = layout(layerIndex)
	local ledge = spec.climb[#spec.climb]
	local humanoid, root = character()
	-- Teleport beside where the marker should be first: on layer 2 it isn't streamed in until then.
	local offset = spec.spawnOffsets[index] or Vector3.zero
	local spot = Vector3.new(ledge.x + offset.X, ledge.top + standHeight(humanoid, root) + 0.05, ledge.z + offset.Z)
	teleport(spot + Vector3.new(0, 0, 1.5))
	local spawnMarker = marker(index, layerIndex)
	waitUntil(function()
		return spawnMarker:GetAttribute("Available") ~= false
	end, 4)
	return pressPrompt(spawnMarker)
end

local function counts()
	return {
		delivered = player:GetAttribute("Delivered") or 0,
		drops = player:GetAttribute("DropCount") or 0,
		reason = player:GetAttribute("LastDropReason"),
	}
end

-- Ground waypoints from the plaza to the plot. Walking on the ground under layer 1 is safe while
-- carrying (the catch clouds only catch falls), so northern plots are reached almost straight:
-- up x = -8, just west of the climb's pillars, then across to the plot north of the course.
local function waypointsToPlot(plot)
	local target = Vector3.new(plot.Position.X, 0, plot.Position.Z)
	local points = {}
	if target.Z < -25 then
		table.insert(points, Vector3.new(-8, 0, -30))
		table.insert(points, Vector3.new(-8, 0, -125))
	end
	table.insert(points, target)
	return points
end

-- Walks flat ground through `points`. walkTo gives each leg 8 s (~128 studs at walk speed), so
-- long legs are split into steps of at most 40 studs.
local function walkGround(points)
	local humanoid, root = character()
	for _, point in points do
		local from = root.Position * Vector3.new(1, 0, 1)
		local steps = math.max(1, math.ceil((point - from).Magnitude / 40))
		for step = 1, steps do
			local ok = GrayboxWalk.walkTo(humanoid, root, from:Lerp(point, step / steps), function()
				return 0
			end, standHeight(humanoid, root))
			if not ok then
				return false
			end
		end
	end
	return true
end

local function plotByIndex(index)
	return Workspace.Graybox.Hub.NestPlots:FindFirstChild(string.format("Nest%02d", index))
end

local tests = {}

tests[1] = {
	name = "deliver",
	-- The switchback safe path (~13 s) plus the walk round the catch cloud to a northern nest.
	timeout = 60,
	run = function(result)
		local before = counts()
		result.grabbed = grab(1)
		if not result.grabbed then
			return false
		end
		local humanoid, root = character()
		local h = standHeight(humanoid, root)
		local home = GrayboxWalk.walkPath(humanoid, root, Layouts.Layer1.safePath.points, h)
			and GrayboxWalk.walkPath(humanoid, root, Layouts.Layer1.safeLane, h, function()
				return 0
			end)
		result.walkedHome = home
		result.stillCarryingAtPlaza = carrying() ~= nil
		local plot = plotByIndex(player:GetAttribute("PlotIndex"))
		result.plotIndex = player:GetAttribute("PlotIndex")
		result.walkedToPlot = walkGround(waypointsToPlot(plot))
		waitUntil(function()
			return carrying() == nil
		end, 2)
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		return home and result.stillCarryingAtPlaza and result.deliveredDelta == 1 and result.dropDelta == 0
	end,
}

tests[2] = {
	name = "catchcloud",
	run = function(result)
		local before = counts()
		result.grabbed = grab(2)
		if not result.grabbed then
			return false
		end
		local humanoid, root = character()
		local ledge = pads()[7]
		-- Run north off the ledge's far edge and jump out over the catch cloud, east of the safe path
		-- (which leaves the ledge's north edge at x 17-23).
		local x = ledge.Position.X + ledge.Size.X / 2 - 1.5
		teleport(Vector3.new(x, topOf(ledge) + standHeight(humanoid, root) + 0.05, root.Position.Z))
		local target = Vector3.new(x, topOf(ledge), ledge.Position.Z - ledge.Size.Z / 2 - 6)
		local jumped = false
		waitUntil(function()
			humanoid:MoveTo(target)
			if not jumped and root.Position.Z < ledge.Position.Z - ledge.Size.Z / 2 + 1 then
				humanoid:ChangeState(State.Jumping)
				jumped = true
			end
			return carrying() == nil
		end, 6)
		local after = counts()
		local spawnMarker = marker(2)
		result.dropDelta = after.drops - before.drops
		result.reason = after.reason
		result.markerAvailable = spawnMarker:GetAttribute("Available")
		-- The critter is back at its ledge, hiding in its cloud (HuntService).
		local hunt = Workspace:FindFirstChild("CritterHunt")
		result.markerVisible = waitUntil(function()
			return hunt ~= nil
				and hunt:FindFirstChild(
						string.format("L%d_%s_Critter", spawnMarker:GetAttribute("Layer") or 1, spawnMarker.Name)
					)
					~= nil
		end, 2)
		teleport(Vector3.new(0, 4, 0))
		return result.dropDelta == 1
			and result.reason == "catchcloud"
			and result.markerAvailable == true
			and result.markerVisible
	end,
}

tests[3] = {
	name = "climb",
	run = function(result)
		local before = counts()
		result.grabbed = grab(3)
		if not result.grabbed then
			return false
		end
		local humanoid, root = character()
		local list = pads()
		local start = list[1]
		teleport(Vector3.new(start.Position.X, topOf(start) + standHeight(humanoid, root) + 0.05, start.Position.Z + 3))
		result.jumps = {}
		local allOk = true
		for index = 1, #list - 1 do
			local jump = GrayboxWalk.jump(humanoid, root, list[index], list[index + 1])
			table.insert(result.jumps, jump.ok)
			if not jump.ok then
				allOk = false
				break
			end
		end
		local after = counts()
		result.climbOk = allOk
		result.dropDelta = after.drops - before.drops
		result.stillCarrying = carrying() ~= nil
		return allOk and result.dropDelta == 0 and result.stillCarrying
	end,
}

tests[4] = {
	name = "standstill",
	run = function(result)
		local before = counts()
		result.grabbed = carrying() ~= nil or grab(1)
		if not result.grabbed then
			return false
		end
		task.wait(3)
		local after = counts()
		result.dropDelta = after.drops - before.drops
		result.stillCarrying = carrying() ~= nil
		return result.dropDelta == 0 and result.stillCarrying
	end,
}

tests[5] = {
	name = "offroute",
	run = function(result)
		local before = counts()
		result.grabbed = carrying() ~= nil or grab(1)
		if not result.grabbed then
			return false
		end
		local _, root = character()
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(OFFROUTE_SPOT)
		local teleportedAt = os.clock()
		local dropped = waitUntil(function()
			return carrying() == nil
		end, 3)
		result.secondsToDrop = os.clock() - teleportedAt
		local after = counts()
		result.dropDelta = after.drops - before.drops
		result.reason = after.reason
		teleport(Vector3.new(0, 4, 0))
		-- 0.4 s grace, plus up to one 1/8 s check interval, plus the attribute replicating back.
		return dropped and result.reason == "offroute" and result.secondsToDrop >= 0.35 and result.secondsToDrop <= 0.8
	end,
}

tests[6] = {
	name = "otherplot",
	run = function(result)
		local before = counts()
		result.grabbed = grab(2)
		if not result.grabbed then
			return false
		end
		local own = player:GetAttribute("PlotIndex") or 1
		local otherIndex = ((own + 5) % 12) + 1 -- the plot opposite yours
		local other = plotByIndex(otherIndex)
		result.otherPlot = otherIndex
		result.otherOwner = other:GetAttribute("OwnerUserId")
		-- Start on the hub ground (inside the SafeZone), then walk onto the other plot.
		teleport(Vector3.new(0, 4, 0))
		walkGround({ Vector3.new(other.Position.X, 0, other.Position.Z) })
		task.wait(1.5)
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		result.stillCarrying = carrying() ~= nil
		return result.deliveredDelta == 0 and result.dropDelta == 0 and result.stillCarrying
	end,
}

tests[7] = {
	name = "groundWalk",
	-- From the plaza to your nest on the ground while carrying, through layer 1's catch-cloud area,
	-- jumping twice on the ground under the course: no drop.
	timeout = 45,
	run = function(result)
		local before = counts()
		result.grabbed = grab(1)
		if not result.grabbed then
			return false
		end
		local humanoid, root = character()
		teleport(Vector3.new(0, 4, 14))
		local plot = plotByIndex(player:GetAttribute("PlotIndex"))
		result.plotIndex = player:GetAttribute("PlotIndex")
		local inCatchSamples, jumps = 0, 0
		local catchClouds = Layouts.Layer1.catchClouds
		local watcher = RunService.PreSimulation:Connect(function()
			local p = root.Position
			for _, cloud in catchClouds do
				if p.X >= cloud.min.X and p.X <= cloud.max.X and p.Z >= cloud.min.Z and p.Z <= cloud.max.Z then
					inCatchSamples += 1
					-- Two jumps on the ground under the course.
					if (jumps == 0 and p.Z < -60) or (jumps == 1 and p.Z < -100) then
						if GrayboxWalk.isGrounded(humanoid) then
							humanoid:ChangeState(State.Jumping)
							jumps += 1
						end
					end
					break
				end
			end
		end)
		local start = os.clock()
		result.walked = walkGround(waypointsToPlot(plot))
		waitUntil(function()
			return carrying() == nil
		end, 2)
		result.seconds = math.floor((os.clock() - start) * 100) / 100
		watcher:Disconnect()
		result.framesOverCatchCloud = inCatchSamples
		result.groundJumps = jumps
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		return result.walked
			and inCatchSamples > 0
			and jumps == 2
			and result.deliveredDelta == 1
			and result.dropDelta == 0
	end,
}

-- Shared with the other Studio tests (SkySpringTests).
CarryTests.helpers = {
	character = character,
	standHeight = standHeight,
	teleport = teleport,
	carrying = carrying,
	ensureEmpty = ensureEmpty,
	grab = grab,
	counts = counts,
	marker = marker,
	pads = pads,
	walkGround = walkGround,
	plotByIndex = plotByIndex,
	waypointsToPlot = waypointsToPlot,
	pressPrompt = pressPrompt,
	layer = layer,
	layout = layout,
}

function CarryTests.runAll()
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("CarryTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("CarryTestStatus", status)
		end
		save("running")
		for index, test in tests do
			player:SetAttribute("CarryTestStep", test.name)
			ensureEmpty()
			local result = { name = test.name }
			CarryTests.lastGrabAttempts = nil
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
			while not finished and os.clock() - start < (test.timeout or TEST_TIMEOUT) do
				RunService.PreSimulation:Wait()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
			end
			frameConnection:Disconnect()
			result.passed = passed and finished
			result.grabAttempts = CarryTests.lastGrabAttempts
			result.fps = math.floor(frames / math.max(elapsed, 1e-3) * 10) / 10
			results.tests[index] = result
			save("running")
		end
		ensureEmpty()
		save("done")
	end)
end

return CarryTests
