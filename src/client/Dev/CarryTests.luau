--[[
	CarryTests: Studio-only checks for the server's carry and drop rules (CarryService).

	The tests drive the local character (MoveTo, and ChangeState jumps: script writes to
	Humanoid.Jump are ignored) and read the results from the player attributes the server sets:
	Carrying, Delivered, DropCount, LastDropReason. Grabs go through the real ProximityPrompt
	(InputHoldBegin/End), so the server's distance check runs. JumpAssist stays on, as in play.

	Each test has a timeout and fails instead of waiting forever. Results are saved after every test
	to the LocalPlayer attribute CarryTestResults (JSON); CarryTestStatus is "running" or "done".
	Start it with the LocalPlayer attribute CarryTestRun (see RunJumpTrials).

	1 deposit:      grab on Daisy, walk into the Loop's Cloud Mailbox -> Delivered + 1, no drop
	2 catchcloud:   carry onto the Loop's first rest pad and walk off it -> dropped, reason
	                "catchcloud", critter back at its spawn
	3 standstill:   stand on the meadow for 3 s while carrying -> no drop
	4 offroute:     teleport to a spot outside every zone -> dropped after ~0.4 s, reason "offroute"
	5 otherplot:    walk onto another player's plot while carrying -> nothing happens
	6 nest:         walk onto your own plot while carrying -> Delivered + 1, no drop
	7 groundWalk:   walk and jump on the ground under the Loop's stones, inside their catch cloud's
	                area -> no drop (only a fall into it counts)
	8 loopStart:    walk from the Loop's start pad back down the paved path, and up to it again
	                -> no drop
	9 westFall:     walk off the west end of the Loop's second row, past the catch cloud's edge,
	                5 times -> dropped every time

	Carrying over the whole Loop is CourseTests' L1_LoopCarry.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GrayboxWalk = require(script.Parent.GrayboxWalk)
local Islands = require(ReplicatedStorage.Shared.Islands)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local CarryTests = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType
local waitUntil = GrayboxWalk.waitUntil
local TEST_TIMEOUT = 30
local OFFROUTE_SPOT = Vector3.new(60, 60, 60) -- high above the hub, outside every zone

local function character()
	local model = player.Character or player.CharacterAdded:Wait()
	return model:WaitForChild("Humanoid", 5), model:WaitForChild("HumanoidRootPart", 5)
end

local function standHeight(humanoid, root)
	return humanoid.HipHeight + root.Size.Y / 2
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

-- The marker of a critter that's out within `range` studs of `point`, once it has streamed in.
local function markerNear(layerIndex, point, range)
	local graybox = Workspace:FindFirstChild("Graybox")
	local layer = graybox and graybox:FindFirstChild(Layouts["Layer" .. layerIndex].folder)
	local spawns = layer and layer:FindFirstChild("CritterSpawns")
	for _, spawnMarker in if spawns then spawns:GetChildren() else {} do
		if
			spawnMarker:IsA("BasePart")
			and spawnMarker:GetAttribute("Available")
			and (spawnMarker.Position - point).Magnitude < range
		then
			return spawnMarker
		end
	end
	return nil
end

-- Catch a critter on a layer's Loop island (default layer 1). They hop between the island's hiding
-- spots, so this looks round the spots until one is out. Returns its marker once carrying, or nil.
-- (Layer 2 needs Bounce at its threshold first, or the height ceiling sends you back.)
local function grab(layerIndex)
	layerIndex = layerIndex or 1
	local layout = Layouts["Layer" .. layerIndex]
	local name = layout.zones[1].island
	local island = Islands.placed("Layer" .. layerIndex, name)
	for _, spot in island.hideSpots do
		local ground = Vector3.new(spot[1], spot.y or island.top, spot[2])
		player:RequestStreamAroundAsync(ground, 3)
		local spawnMarker
		waitUntil(function()
			spawnMarker = markerNear(layerIndex, ground, 9)
			return spawnMarker ~= nil
		end, 0.5)
		if spawnMarker then
			local humanoid, root = character()
			local at = Vector3.new(
				spawnMarker.Position.X,
				ground.Y + standHeight(humanoid, root) + 0.1,
				spawnMarker.Position.Z
			)
			teleport(at + Vector3.new(0, 0, 3))
			if pressPrompt(spawnMarker) then
				return spawnMarker
			end
		end
	end
	return nil
end

local function counts()
	return {
		delivered = player:GetAttribute("Delivered") or 0,
		drops = player:GetAttribute("DropCount") or 0,
		reason = player:GetAttribute("LastDropReason"),
	}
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

-- Stand on the ground `back` studs from the middle of a plot, on the plaza's side.
local function standBesidePlot(plot, back)
	local humanoid, root = character()
	local out = (plot.Position * Vector3.new(1, 0, 1)).Unit
	local spot = plot.Position * Vector3.new(1, 0, 1) - out * back
	teleport(spot + Vector3.new(0, standHeight(humanoid, root) + 0.2, 0), out)
end

local tests = {}

tests[1] = {
	name = "deposit",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
		if not result.grabbed then
			return false
		end
		local box = Layouts.Layer1.depositBoxes[1]
		local humanoid, root = character()
		local middle = Vector3.new(box.x, box.top, box.z)
		local toward = ((box.facing - middle) * Vector3.new(1, 0, 1)).Unit
		player:RequestStreamAroundAsync(middle, 5)
		teleport(middle + toward * 14 + Vector3.new(0, standHeight(humanoid, root) + 0.2, 0), -toward)
		result.stillCarryingBeside = carrying() ~= nil
		humanoid:MoveTo(middle)
		waitUntil(function()
			return carrying() == nil
		end, 5)
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		result.via = player:GetAttribute("LastDeliveredVia")
		return result.stillCarryingBeside and result.deliveredDelta == 1 and result.dropDelta == 0
	end,
}

tests[2] = {
	name = "catchcloud",
	run = function(result)
		local before = counts()
		local spawnMarker = grab()
		result.grabbed = spawnMarker ~= nil
		if not spawnMarker then
			return false
		end
		local markerName = spawnMarker.Name
		local rest
		for _, pad in Layouts.Layer1.climb do
			if pad.color == "rest" then
				rest = pad
				break
			end
		end
		local humanoid, root = character()
		player:RequestStreamAroundAsync(Vector3.new(rest.x, rest.top, rest.z), 5)
		teleport(Vector3.new(rest.x, rest.top + standHeight(humanoid, root) + 0.1, rest.z))
		result.stillCarryingOnPad = carrying() ~= nil
		-- Off the side with no stones, toward the cliff.
		waitUntil(function()
			humanoid:MoveTo(Vector3.new(rest.x, rest.top, rest.z - 12))
			return carrying() == nil
		end, 6)
		local after = counts()
		result.dropDelta = after.drops - before.drops
		result.reason = after.reason
		-- The critter is back where it was, hiding again (HuntService).
		result.critterBack = waitUntil(function()
			local hunt = Workspace:FindFirstChild("CritterHunt")
			return hunt ~= nil and hunt:FindFirstChild("L1_" .. markerName .. "_Critter") ~= nil
		end, 2)
		-- Back on the rest pad (CheckpointService) before the next test moves you.
		task.wait(1)
		return result.stillCarryingOnPad
			and result.dropDelta == 1
			and result.reason == "catchcloud"
			and result.critterBack
	end,
}

tests[3] = {
	name = "standstill",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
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

tests[4] = {
	name = "offroute",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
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

tests[5] = {
	name = "otherplot",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
		if not result.grabbed then
			return false
		end
		local own = player:GetAttribute("PlotIndex") or 1
		local otherIndex = ((own + 5) % 12) + 1 -- the plot opposite yours
		local other = plotByIndex(otherIndex)
		result.otherPlot = otherIndex
		result.otherOwner = other:GetAttribute("OwnerUserId")
		standBesidePlot(other, 24)
		result.walked = walkGround({ Vector3.new(other.Position.X, 0, other.Position.Z) })
		task.wait(1.5)
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		result.stillCarrying = carrying() ~= nil
		return result.walked and result.deliveredDelta == 0 and result.dropDelta == 0 and result.stillCarrying
	end,
}

tests[6] = {
	name = "nest",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
		if not result.grabbed then
			return false
		end
		local plot = plotByIndex(player:GetAttribute("PlotIndex"))
		standBesidePlot(plot, 24)
		result.stillCarryingBeside = carrying() ~= nil
		character():MoveTo(plot.Position)
		waitUntil(function()
			return carrying() == nil
		end, 5)
		local after = counts()
		result.deliveredDelta = after.delivered - before.delivered
		result.dropDelta = after.drops - before.drops
		return result.stillCarryingBeside and result.deliveredDelta == 1 and result.dropDelta == 0
	end,
}

tests[7] = {
	name = "groundWalk",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
		if not result.grabbed then
			return false
		end
		-- Under the high end of the first row, where there's headroom.
		local humanoid, root = character()
		-- Start on the ground outside it, long enough for the server to see you there: straight in from
		-- the island counts as a fall.
		teleport(Vector3.new(24, standHeight(humanoid, root) + 0.2, -167))
		task.wait(1)
		result.jumps = 0
		for _, z in { -186, -174 } do
			result.walked = walkGround({ Vector3.new(24, 0, z) })
			if not result.walked then
				return false
			end
			humanoid:ChangeState(State.Jumping)
			result.jumps += 1
			task.wait(1)
		end
		local after = counts()
		result.dropDelta = after.drops - before.drops
		result.stillCarrying = carrying() ~= nil
		return result.dropDelta == 0 and result.stillCarrying
	end,
}

tests[8] = {
	name = "loopStart",
	run = function(result)
		local before = counts()
		result.grabbed = grab() ~= nil
		if not result.grabbed then
			return false
		end
		local start = Layouts.Layer1.climb[1]
		local humanoid, root = character()
		-- Stand on the hub's ground first, long enough for the server to see you there: straight onto the
		-- pad from the island counts as a fall (the zone's MaxFallIn).
		teleport(Vector3.new(-62, standHeight(humanoid, root) + 0.2, -164))
		task.wait(1)
		teleport(Vector3.new(start.x, start.top + standHeight(humanoid, root) + 0.2, start.z), Vector3.zAxis)
		task.wait(1)
		result.stillCarryingOnPad = carrying() ~= nil
		-- Down the path to the hub SafeZone, and back to just short of the pad.
		result.walked = walkGround({ Vector3.new(-63, 0, -164), Vector3.new(-56, 0, -145), Vector3.new(-62, 0, -181) })
		task.wait(1)
		local after = counts()
		result.dropDelta = after.drops - before.drops
		result.reason = after.reason
		return result.stillCarryingOnPad and result.walked and result.dropDelta == 0 and carrying() ~= nil
	end,
}

tests[9] = {
	name = "westFall",
	timeout = 120,
	run = function(result)
		-- The west end of the second row.
		local stone
		for _, pad in Layouts.Layer1.climb do
			if string.find(pad.name, "^Climb16") then
				stone = pad
			end
		end
		result.falls = {}
		-- Several times: the fall is about as long as the off-route grace, so timing must not matter.
		for i = 1, 5 do
			local before = counts()
			if grab() == nil then
				result.grabbed = false
				return false
			end
			local humanoid, root = character()
			player:RequestStreamAroundAsync(Vector3.new(stone.x, stone.top, stone.z), 5)
			teleport(Vector3.new(stone.x, stone.top + standHeight(humanoid, root) + 0.1, stone.z), -Vector3.xAxis)
			local carriedOnStone = carrying() ~= nil
			waitUntil(function()
				humanoid:MoveTo(Vector3.new(stone.x - 40, stone.top, stone.z))
				return carrying() == nil
			end, 4)
			task.wait(1)
			local after = counts()
			local drops = after.drops - before.drops
			result.falls[i] = { carriedOnStone = carriedOnStone, drops = drops, reason = after.reason }
			if not carriedOnStone or drops ~= 1 then
				return false
			end
		end
		return true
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
	plotByIndex = plotByIndex,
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
