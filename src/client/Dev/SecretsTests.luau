--[[
	SecretsTests: Studio-only checks for docs/secrets.md, from the built map (Workspace.Secrets).

	Start with the LocalPlayer attribute SecretsTestRun (see RunJumpTrials); SecretsTestOnly = "a,b" runs
	only those tests. Results are saved after every test to SecretsTestResults (JSON); SecretsTestStatus
	is "running" or "done". Every test has its own hard timeout.

	L1_Light ... L4_Light   from the ground up every step to the lamp, one go: two tries a step, each
	                        from standing on the one before it. The lamp must light.
	L1_Song ... L4_Song     a wrong note first, then the tune. It must count.
	L1_Find ... L4_Find     use the prompt. It must count.
	L1_Dash ... L4_Dash     run the whole dash on foot (sprinting where the floor has it). It must finish
	                        with a medal.

	They write to the Studio save. Wipe it before and after with the server command
	workspace:SetAttribute("SecretsReset", "<your name>").
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layouts = require(ReplicatedStorage.Shared.Layouts)
local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local DoubleJump = require(script.Parent.Parent.Movement.DoubleJump)
local PuffStones = require(script.Parent.Parent.Movement.PuffStones)
local Sprint = require(script.Parent.Parent.Movement.Sprint)
local CarryTests = require(script.Parent.CarryTests)
local CourseTests = require(script.Parent.CourseTests)

local SecretsTests = {}

local player = Players.LocalPlayer
local H = CarryTests.helpers
local step, round, grounded = CourseTests.step, CourseTests.round, CourseTests.grounded
local TRIES = 2

local function piece(layer: number, name: string): Model
	local folder = workspace:WaitForChild("Secrets"):WaitForChild("Layer" .. layer)
	local floor = SecretsConfig.floor(layer)
	assert(floor, "no secrets on layer " .. layer)
	-- The lighthouse and the dash are always streamed in; the others only near them.
	local found = folder:FindFirstChild(name)
	if not found then
		local layout = (Layouts :: any)["Layer" .. layer]
		local point = if name == "Find" then floor.find.at else floor.song.at
		local origin = if floor.island then layout.islandCenters[floor.island] else Vector3.new(0, floor.top, 0)
		player:RequestStreamAroundAsync(origin + Vector3.new(point[1], 0, point[2]), 8)
		found = folder:WaitForChild(name, 8)
	end
	return assert(found, name .. " didn't stream in") :: Model
end

-- Puts the player on the ground at `at`, once it has streamed in.
local function goTo(at: Vector3, look: Vector3?)
	player:RequestStreamAroundAsync(at, 5)
	local humanoid, root = H.character()
	H.teleport(at + Vector3.new(0, H.standHeight(humanoid, root) + 0.3, 0), look)
end

local function has(id: string): boolean
	return table.find(string.split(player:GetAttribute("Secrets") or "", ","), id) ~= nil
end

local function waitFor(id: string): boolean
	local start = os.clock()
	while not has(id) and os.clock() - start < 3 do
		step()
	end
	return has(id)
end

local function topOf(part: BasePart): Vector3
	-- Steps are cylinders on end: their height is Size.X.
	return part.Position + Vector3.new(0, part.Size.X / 2, 0)
end

-- One jump from standing on `from` to the round step `to`, or the near side of the deck (the lamp stands
-- in its middle).
local function jumpTo(from: Vector3, to: BasePart, double: boolean): (boolean, string)
	local middle = topOf(to)
	local goal = middle
	if to.Name == "Deck" then
		goal += ((from - middle) * Vector3.new(1, 0, 1)).Unit * 3.6
	end
	local flat = (goal - from) * Vector3.new(1, 0, 1)
	local humanoid, root = H.character()
	local stand = H.standHeight(humanoid, root)
	H.teleport(from + Vector3.new(0, stand + 0.1, 0), flat.Unit)
	if CollectionService:HasTag(to, "PuffStone") then
		PuffStones.reset(to)
	end
	humanoid:MoveTo(goal)
	local start = os.clock()
	local jumpedAt: number? = nil
	local doubled = false
	while os.clock() - start < 4 do
		step()
		local p, v = root.Position, root.AssemblyLinearVelocity
		local feet = p.Y - stand
		if not jumpedAt then
			if ((p - from) * Vector3.new(1, 0, 1)).Magnitude > 2 or os.clock() - start > 0.6 then
				jumpedAt = os.clock()
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end
			continue
		end
		local air = os.clock() - jumpedAt
		local away = ((middle - p) * Vector3.new(1, 0, 1)).Magnitude
		-- (Not when the first jump is just setting you down on it.)
		local there = feet > goal.Y - 0.5 and away < to.Size.Y / 2 + 0.8
		if double and not doubled and not there and air > 0.14 and v.Y < 4 then
			doubled = DoubleJump.onPress()
		end
		-- Go in once your feet are over its edge.
		if feet < goal.Y - 0.1 and v.Y > 0 and away < to.Size.Y / 2 + 1.8 then
			humanoid:MoveTo(root.Position)
		else
			humanoid:MoveTo(Vector3.new(goal.X, p.Y, goal.Z))
		end
		if air > 0.25 and grounded(humanoid) then
			task.wait(0.12)
			feet = root.Position.Y - stand
			local ok = math.abs(feet - goal.Y) < 1
			return ok,
				if ok
					then "landed"
					else string.format("landed %.1f from its top, %.1f from its middle", feet - goal.Y, away)
		end
	end
	return false, "timeout"
end

local function light(layer: number)
	return function(result): boolean
		local model = piece(layer, "Lighthouse")
		local foot = model:WaitForChild("Foot") :: BasePart
		goTo(topOf(foot) + Vector3.new(8, 0, 0))
		local steps = {}
		while true do
			local i = #steps + 1
			local at = model:FindFirstChild("Step" .. i) or model:FindFirstChild("PuffStep" .. i)
			if not at then
				break
			end
			table.insert(steps, at :: BasePart)
		end
		table.insert(steps, model:WaitForChild("Deck") :: BasePart)
		result.steps, result.failed = #steps, {}
		-- From the foot, on the side the first step is; for a double jump from further round, or you'd
		-- jump up against the step's underside.
		local first = topOf(steps[1])
		local out = ((first - foot.Position) * Vector3.new(1, 0, 1)).Unit
		if layer >= 3 then
			out = CFrame.Angles(0, 1.2, 0) * out
		end
		local from = topOf(foot) + out * (foot.Size.Y / 2 - 0.6)
		for i, to in steps do
			local ok, note = false, ""
			for _ = 1, TRIES do
				ok, note = jumpTo(from, to, layer >= 3)
				if ok then
					break
				end
			end
			if not ok then
				table.insert(result.failed, i .. ": " .. note)
			end
			from = topOf(to)
		end
		local lamp = model:WaitForChild("Lamp") :: BasePart
		local humanoid = H.character()
		humanoid:MoveTo(lamp.Position + Vector3.new(3, 0, 0))
		result.lit = waitFor(SecretsConfig.id(layer, "Light"))
		return #result.failed == 0 and result.lit
	end
end

local function song(layer: number)
	return function(result): boolean
		local floor = SecretsConfig.floor(layer) :: SecretsConfig.Floor
		local model = piece(layer, "SongStones")
		local post = model:WaitForChild("Post") :: BasePart
		goTo(post.Position + Vector3.new(4, 0, 0))
		local humanoid, root = H.character()
		local function visit(i: number)
			local stone = model:FindFirstChild("Stone" .. i) :: BasePart
			-- By way of a small ring round the bell post, so no other stone is stepped on.
			local function onRing(angle: number): Vector3
				return post.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 3.4
			end
			local from, to = root.Position - post.Position, stone.Position - post.Position
			local a, b = math.atan2(from.Z, from.X), math.atan2(to.Z, to.X)
			local turn = (b - a + math.pi) % (2 * math.pi) - math.pi
			local legs = {}
			for k = 1, math.ceil(math.abs(turn) / 0.8) do
				table.insert(legs, onRing(a + turn * k / math.ceil(math.abs(turn) / 0.8)))
			end
			table.insert(legs, stone.Position)
			for _, at in legs do
				humanoid:MoveTo(at)
				local start = os.clock()
				while ((root.Position - at) * Vector3.new(1, 0, 1)).Magnitude > 1.3 and os.clock() - start < 3 do
					step()
				end
			end
			task.wait(0.15)
			humanoid:MoveTo(onRing(b))
			task.wait(0.45)
		end
		visit(floor.song.tune[1])
		visit(floor.song.tune[1])
		for _, i in floor.song.tune do
			visit(i)
		end
		result.counted = waitFor(SecretsConfig.id(layer, "Song"))
		return result.counted
	end
end

local function find(layer: number)
	return function(result): boolean
		local model = piece(layer, "Find")
		local core = model:WaitForChild("Core") :: BasePart
		-- Beside it, where the ground is level with it.
		local spot = core.Position - Vector3.new(0, 1.5, 0)
		for k = 0, 7 do
			local out = Vector3.new(math.cos(k * math.pi / 4), 0, math.sin(k * math.pi / 4)) * 4
			local hit = workspace:Raycast(core.Position + out + Vector3.new(0, 6, 0), Vector3.new(0, -9, 0))
			if hit and math.abs(hit.Position.Y - spot.Y) < 1 then
				goTo(hit.Position, -out.Unit)
				break
			end
		end
		task.wait(1.6) -- the server has to see you there first
		-- A prompt only works while it's on screen.
		local _, root = H.character()
		local toward = (core.Position - root.Position) * Vector3.new(1, 0, 1)
		workspace.CurrentCamera.CFrame =
			CFrame.lookAt(root.Position - toward.Unit * 8 + Vector3.new(0, 5, 0), core.Position)
		task.wait(0.3)
		local prompt = core:WaitForChild("ProximityPrompt") :: ProximityPrompt
		for _ = 1, 4 do
			prompt:InputHoldBegin()
			task.wait(0.1)
			prompt:InputHoldEnd()
			if waitFor(SecretsConfig.id(layer, "Find")) then
				break
			end
		end
		result.counted = has(SecretsConfig.id(layer, "Find"))
		return result.counted
	end
end

local function dash(layer: number)
	return function(result): boolean
		local model = piece(layer, "HoopDash")
		local pad = model:WaitForChild("StartPad") :: BasePart
		goTo(topOf(pad))
		task.wait(1.5)
		local humanoid, root = H.character()
		Sprint.setHeld(layer >= 2)
		local start = os.clock()
		result.slow = {}
		for i = 1, model:GetAttribute("Hoops") do
			local at = (model:WaitForChild(string.format("Hoop%02d", i)) :: BasePart).Position
			local legStart = os.clock()
			local function there(): boolean
				return ((root.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 4
			end
			local path = PathfindingService:CreatePath({ AgentCanJump = false, WaypointSpacing = 8 })
			path:ComputeAsync(root.Position, at - Vector3.new(0, 3, 0))
			local points = path:GetWaypoints()
			-- The pathfinder doesn't know that a bounce cloud throws you.
			for _, point in points do
				for _, cloud in CollectionService:GetTagged("Bouncer") do
					if (cloud.Position - point.Position).Magnitude < 9 then
						points = {}
					end
				end
			end
			table.insert(points, { Position = at } :: any)
			for _, point in points do
				humanoid:MoveTo(point.Position)
				local began = os.clock()
				while
					not there()
					and ((root.Position - point.Position) * Vector3.new(1, 0, 1)).Magnitude > 2.5
					and os.clock() - began < 3
				do
					step()
				end
			end
			if os.clock() - legStart > 4 then
				table.insert(result.slow, { hoop = i, seconds = round(os.clock() - legStart) })
			end
		end
		Sprint.setHeld(false)
		result.ran = round(os.clock() - start)
		result.gold, result.silver, result.bronze =
			model:GetAttribute("Gold"), model:GetAttribute("Silver"), model:GetAttribute("Bronze")
		task.wait(1)
		result.saved = player:GetAttribute("Dashes")
		local medal = string.match(result.saved or "", "L" .. layer .. "=[%d%.]+:(%d)")
		return medal ~= nil and medal ~= "0"
	end
end

local tests = {}
for layer = 1, #SecretsConfig.Floors do
	table.insert(tests, { name = "L" .. layer .. "_Light", timeout = 150, run = light(layer) })
	table.insert(tests, { name = "L" .. layer .. "_Song", timeout = 60, run = song(layer) })
	table.insert(tests, { name = "L" .. layer .. "_Find", timeout = 30, run = find(layer) })
	table.insert(tests, { name = "L" .. layer .. "_Dash", timeout = 120, run = dash(layer) })
end

function SecretsTests.runAll(only: { string }?)
	CourseTests.run("Secrets", tests, only)
end

return SecretsTests
