--[[
	ZoneTests: Studio-only checks of layer 1's zones (Loop -> Spur -> Summit), their ways down,
	checkpoints and strays. Start with the LocalPlayer attribute ZoneTestRun = true
	(ZoneTestOnly = "climb,summitDown" runs only those). Results: LocalPlayer attributes
	ZoneTestStatus ("running"/"done"), ZoneTestStep and ZoneTestResults (JSON).

	Every test has a hard timeout (TEST_TIMEOUT, or its own), and each step inside has its own
	(GrayboxWalk's 5 s per jump, 8 s per walk leg), so nothing waits forever.

	  climb       x3: from the start pad, every jump of the Loop, Spur and Summit with the engine's
	              plain jump (JumpAssist off), as GrayboxWalk does. Records the time to land on each
	              spawn ledge, from leaving the start pad.
	  summitDown  grab a Summit critter, walk the Summit's way down (walkway, 21-stud drop onto the
	              Loop ledge), then the safe path and lane to the plaza. Passes if still carrying.
	  spurDown    grab a Spur critter, the Spur's way down (10-stud drop), then the fast drop and its
	              lane. Passes if still carrying.
	  checkpoint  stand on the Summit's rest pad, walk off it: back on the rest pad within 3 s.
	              Then the plaza ground clears the checkpoint.
	  carryFall   grab a Spur critter, walk off the Spur ledge: the critter drops (back to its spawn)
	              and you're back on the Spur ledge.
	  stray       needs a stray out on the Spur first (server command bar:
	              workspace:SetAttribute("StrayForce", "Spur")). Checks it has no decoys and sits on
	              the ground, grabs it, and checks a drop sends it back to its nook.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryTests = require(script.Parent.CarryTests)
local GrayboxWalk = require(script.Parent.GrayboxWalk)
local JumpAssist = require(script.Parent.Parent.Movement.JumpAssist)
local Layouts = require(ReplicatedStorage.Shared.Layouts)

local ZoneTests = {}

local player = Players.LocalPlayer
local h = CarryTests.helpers
local waitUntil = GrayboxWalk.waitUntil
local topOf = GrayboxWalk.topOf
local TEST_TIMEOUT = 40

local layout = Layouts.Layer1

local function layerFolder()
	return Workspace:WaitForChild("Graybox", 10):WaitForChild(layout.folder, 10)
end

local function zone(name)
	for _, z in layout.zones do
		if z.name == name then
			return z
		end
	end
	error("no zone " .. name)
end

local function part(name)
	local found = layerFolder():FindFirstChild(name, true)
	assert(found, "missing part " .. name)
	return found
end

-- The whole course in order: the Loop's climb, then each zone's pads (its ledge is its last pad).
local function coursePads()
	local list = {}
	for _, pad in layout.climb do
		table.insert(list, part(pad.name))
	end
	for _, z in layout.zones do
		for _, pad in z.pads do
			table.insert(list, part(pad.name))
		end
	end
	return list
end

-- Stand still on `pad` at its middle (offset optional).
local function standOn(pad, offset)
	local humanoid, root = h.character()
	local position = Vector3.new(pad.Position.X, topOf(pad) + h.standHeight(humanoid, root) + 0.05, pad.Position.Z)
		+ (offset or Vector3.zero)
	h.teleport(position)
	return humanoid, root
end

-- One jump from a to b. On a wide pad the character first walks to a spot lined up with b (so it
-- doesn't jump diagonally), 3 studs back from the edge.
local function jump(humanoid, root, a, b)
	local aMin, aMax = a.Position - a.Size / 2, a.Position + a.Size / 2
	local bMin, bMax = b.Position - b.Size / 2, b.Position + b.Size / 2
	local gapX = math.max(bMin.X - aMax.X, aMin.X - bMax.X)
	local gapZ = math.max(bMin.Z - aMax.Z, aMin.Z - bMax.Z)
	local alongX = gapX > gapZ
	local p = root.Position
	local lateral = if alongX then math.abs(p.Z - b.Position.Z) else math.abs(p.X - b.Position.X)
	if lateral > 1 then
		local approach
		if alongX then
			local edge = if b.Position.X > a.Position.X then aMax.X else aMin.X
			local back = math.min(3, a.Size.X / 2 - 0.5) * (if b.Position.X > a.Position.X then -1 else 1)
			approach = Vector3.new(edge + back, topOf(a), math.clamp(b.Position.Z, aMin.Z + 1, aMax.Z - 1))
		else
			local edge = if b.Position.Z > a.Position.Z then aMax.Z else aMin.Z
			local back = math.min(3, a.Size.Z / 2 - 0.5) * (if b.Position.Z > a.Position.Z then -1 else 1)
			approach = Vector3.new(math.clamp(b.Position.X, aMin.X + 1, aMax.X - 1), topOf(a), edge + back)
		end
		GrayboxWalk.walkTo(humanoid, root, approach, function()
			return topOf(a)
		end, h.standHeight(humanoid, root))
	end
	return GrayboxWalk.jump(humanoid, root, a, b)
end

-- Walks a zone's way down: its walkway, then off the end onto the Loop ledge. True if it lands
-- standing on the Loop ledge.
local function wayDown(humanoid, root, spec)
	local stand = h.standHeight(humanoid, root)
	local ok = GrayboxWalk.walkPath(humanoid, root, spec.points, stand, function()
		return spec.top
	end)
	if not ok then
		return false, "walkway"
	end
	local loopLedge = part(layout.climb[#layout.climb].name)
	humanoid:MoveTo(spec.dropTo)
	local landed = waitUntil(function()
		humanoid:MoveTo(spec.dropTo)
		return GrayboxWalk.onPad(humanoid, root, loopLedge)
	end, 6)
	return landed, if landed then nil else "drop"
end

-- From anywhere on the Loop ledge: the safe path and lane to the plaza edge.
local function safePathHome(humanoid, root)
	local stand = h.standHeight(humanoid, root)
	local start = layout.safePath.points[1]
	if not GrayboxWalk.walkTo(humanoid, root, start, function()
		return start.Y
	end, stand) then
		return false
	end
	return GrayboxWalk.walkPath(humanoid, root, layout.safePath.points, stand)
		and GrayboxWalk.walkPath(humanoid, root, layout.safeLane, stand, function()
			return layout.base
		end)
end

-- From anywhere on the Loop ledge: the fast drop's jumps and its lane.
local function fastDropHome(humanoid, root)
	local stand = h.standHeight(humanoid, root)
	local chain = { part(layout.climb[#layout.climb].name) }
	for _, pad in layout.fastDrop do
		table.insert(chain, part(pad.name))
	end
	for i = 1, #chain - 1 do
		local result = jump(humanoid, root, chain[i], chain[i + 1])
		if not result.ok then
			return false
		end
	end
	return GrayboxWalk.walkPath(humanoid, root, layout.fastLane, stand, function()
		return layout.base
	end)
end

local function spawnMarker(zoneName, index)
	return layerFolder()
		:WaitForChild("CritterSpawns", 10)
		:WaitForChild(string.format("CritterSpawn_%s%d", zoneName, index), 10)
end

-- Teleport onto a zone's ledge beside its spawn `index` and grab that critter.
local function grabZone(zoneName, index)
	local z = zone(zoneName)
	local ledge = part(z.ledge.name)
	local offset = z.spawnOffsets[index]
	local humanoid, root = standOn(ledge, Vector3.new(offset.X, 0, offset.Z + 1.5))
	local marker = spawnMarker(zoneName, index)
	waitUntil(function()
		return marker:GetAttribute("Available") ~= false
	end, 4)
	return h.pressPrompt(marker), humanoid, root
end

local tests = {}

local function climbTest(runIndex)
	return {
		name = "climb" .. runIndex,
		group = "climb",
		timeout = 60,
		run = function(result)
			local pads = coursePads()
			local humanoid, root = standOn(pads[1], Vector3.new(0, 0, 3))
			JumpAssist.setEnabled(false)
			local ledges = {
				[layout.climb[#layout.climb].name] = "loop",
				[zone("Spur").ledge.name] = "spur",
				[zone("Summit").ledge.name] = "summit",
			}
			result.jumps = {}
			result.splits = {}
			local start = os.clock()
			local ok = true
			for i = 1, #pads - 1 do
				local r = jump(humanoid, root, pads[i], pads[i + 1])
				r.trace = if r.ok then nil else r.trace
				table.insert(result.jumps, {
					to = r.to,
					ok = r.ok,
					gap = r.gap,
					rise = r.rise,
					takeoffBeforeEdge = r.takeoffBeforeEdge,
					seconds = r.seconds,
				})
				if not r.ok then
					result.failedAt = r.to
					result.trace = r.trace
					ok = false
					break
				end
				local split = ledges[pads[i + 1].Name]
				if split then
					result.splits[split] = os.clock() - start
				end
			end
			JumpAssist.setEnabled(true)
			humanoid:MoveTo(root.Position)
			if ok then
				result.spurRatio = result.splits.spur / result.splits.loop
				result.summitRatio = result.splits.summit / result.splits.loop
			end
			return ok
		end,
	}
end
for i = 1, 3 do
	table.insert(tests, climbTest(i))
end

table.insert(tests, {
	name = "summitDown",
	timeout = 60,
	run = function(result)
		local grabbed, humanoid, root = grabZone("Summit", 1)
		result.grabbed = grabbed
		if not grabbed then
			return false
		end
		local before = h.counts()
		local start = os.clock()
		local ok, where = wayDown(humanoid, root, zone("Summit").wayDown)
		result.wayDownSeconds = os.clock() - start
		result.failedAt = where
		if not ok then
			return false
		end
		result.carryingAfterDrop = h.carrying() ~= nil
		ok = safePathHome(humanoid, root)
		result.totalSeconds = os.clock() - start
		result.walkedHome = ok
		result.stillCarrying = h.carrying() ~= nil
		result.drops = h.counts().drops - before.drops
		result.reason = h.counts().reason
		return ok and result.stillCarrying and result.drops == 0
	end,
})

table.insert(tests, {
	name = "spurDown",
	timeout = 60,
	run = function(result)
		local grabbed, humanoid, root = grabZone("Spur", 1)
		result.grabbed = grabbed
		if not grabbed then
			return false
		end
		local before = h.counts()
		local start = os.clock()
		local ok, where = wayDown(humanoid, root, zone("Spur").wayDown)
		result.wayDownSeconds = os.clock() - start
		result.failedAt = where
		if not ok then
			return false
		end
		ok = fastDropHome(humanoid, root)
		result.totalSeconds = os.clock() - start
		result.reachedPlaza = ok
		result.stillCarrying = h.carrying() ~= nil
		result.drops = h.counts().drops - before.drops
		result.reason = h.counts().reason
		return ok and result.stillCarrying and result.drops == 0
	end,
})

table.insert(tests, {
	name = "checkpoint",
	run = function(result)
		local rest = part("Summit03_Rest")
		local humanoid, root = standOn(rest)
		result.set = waitUntil(function()
			return player:GetAttribute("Checkpoint") == rest.Name
		end, 2)
		local returns = player:GetAttribute("CheckpointReturns") or 0
		-- Walk 3 studs past its north edge (away from every other pad and the bridge to the south),
		-- then fall straight down into the catch cloud.
		local off = Vector3.new(rest.Position.X, topOf(rest), rest.Position.Z - rest.Size.Z / 2 - 3)
		local returned = waitUntil(function()
			humanoid:MoveTo(off)
			return (player:GetAttribute("CheckpointReturns") or 0) > returns
		end, 5)
		humanoid:MoveTo(root.Position)
		result.returned = returned
		task.wait(0.4)
		result.onRest = returned and GrayboxWalk.onPad(humanoid, root, rest)
			or (math.abs(root.Position.X - rest.Position.X) < 3 and math.abs(root.Position.Z - rest.Position.Z) < 3)
		-- The plaza ground clears it.
		h.teleport(Vector3.new(0, 4, 8))
		result.cleared = waitUntil(function()
			return player:GetAttribute("Checkpoint") == nil
		end, 2)
		return result.set and returned and result.onRest and result.cleared
	end,
})

table.insert(tests, {
	name = "carryFall",
	run = function(result)
		local grabbed, humanoid, root = grabZone("Spur", 2)
		result.grabbed = grabbed
		if not grabbed then
			return false
		end
		local ledge = part(zone("Spur").ledge.name)
		result.checkpointSet = waitUntil(function()
			return player:GetAttribute("Checkpoint") == ledge.Name
		end, 2)
		local before = h.counts()
		local returns = player:GetAttribute("CheckpointReturns") or 0
		-- Off the ledge's east edge: open air down to the catch cloud.
		local off = Vector3.new(ledge.Position.X + ledge.Size.X / 2 + 4, topOf(ledge), root.Position.Z)
		local returned = waitUntil(function()
			humanoid:MoveTo(off)
			return (player:GetAttribute("CheckpointReturns") or 0) > returns
		end, 5)
		humanoid:MoveTo(root.Position)
		task.wait(0.4)
		result.returned = returned
		result.dropped = h.counts().drops - before.drops
		result.reason = h.counts().reason
		result.carrying = h.carrying()
		result.backOnLedge = math.abs(root.Position.X - ledge.Position.X) < ledge.Size.X / 2
			and math.abs(root.Position.Z - ledge.Position.Z) < ledge.Size.Z / 2
		local marker = spawnMarker("Spur", 2)
		result.spawnBack = waitUntil(function()
			return marker:GetAttribute("Available") == true
		end, 2)
		return returned and result.dropped == 1 and result.carrying == nil and result.backOnLedge and result.spawnBack
	end,
})

table.insert(tests, {
	name = "stray",
	run = function(result)
		local nooks = layerFolder():WaitForChild("StrayNooks", 5)
		local marker = nooks:WaitForChild("Stray_Spur", 3)
		if not marker then
			result.error = 'no stray out on the Spur: set StrayForce = "Spur" in the server command bar'
			return false
		end
		result.rollZone = marker:GetAttribute("RollZone")
		local hunt = Workspace:WaitForChild("CritterHunt", 5)
		local decoys, kind = 0, nil
		for _, cloud in hunt:GetChildren() do
			if cloud.Name == string.format("L1_%s_Decoy", marker.Name) then
				decoys += 1
			elseif cloud.Name == string.format("L1_%s_Critter", marker.Name) then
				kind = cloud:GetAttribute("Kind")
			end
		end
		result.decoys = decoys
		result.kind = kind
		local rest = part("Spur02_Rest")
		standOn(rest, Vector3.new(0, 0, 2))
		result.grabbed = h.pressPrompt(marker)
		result.size = player:GetAttribute("CarryingSize")
		h.ensureEmpty()
		result.backAtNook = waitUntil(function()
			return marker.Parent ~= nil and marker:GetAttribute("Available") == true
		end, 3)
		return result.rollZone == "Summit" and decoys == 0 and kind == "Lump" and result.grabbed and result.backAtNook
	end,
})

function ZoneTests.runAll(only)
	task.spawn(function()
		local results = { tests = {} }
		local function save(status)
			player:SetAttribute("ZoneTestResults", HttpService:JSONEncode(results))
			player:SetAttribute("ZoneTestStatus", status)
		end
		save("running")
		for _, test in tests do
			if only and not (table.find(only, test.name) or table.find(only, test.group or "")) then
				continue
			end
			player:SetAttribute("ZoneTestStep", test.name)
			h.ensureEmpty()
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
			while not finished and os.clock() - start < (test.timeout or TEST_TIMEOUT) do
				RunService.PreSimulation:Wait()
			end
			if not finished then
				task.cancel(thread)
				result.error = "timeout"
				JumpAssist.setEnabled(true)
			end
			result.passed = passed and finished
			result.seconds = os.clock() - start
			table.insert(results.tests, result)
			save("running")
		end
		h.ensureEmpty()
		save("done")
	end)
end

return ZoneTests
