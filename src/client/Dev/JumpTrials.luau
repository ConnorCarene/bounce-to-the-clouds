--[[
	JumpTrials: drives the local character through the JumpLab lanes and records what it clears.

	Studio-only measurement tool. Needs Workspace.JumpLab (built by Server.Dev.JumpLab) and a
	playtest. It steers the character with Humanoid:MoveTo, which the default controls don't cancel
	(Roblox's control scripts now run as core scripts, so there's no PlayerModule to disable).
	Don't touch the keyboard while it runs.

	For each trial the character is placed on a lane's run-up pad, runs at full walk speed toward
	the edge, and jumps at one of two moments:
	  "edge": when the root part's center crosses the pad edge (a typical human jump)
	  "late": as late as the engine allows, just before the feet lose the ground
	Results go to LocalPlayer attributes so they can be read from outside:
	  JumpLabStatus ("running" | "done"), JumpLabProgress ("12/540"), JumpLabResults (JSON).
	See docs/jump-measurements.md.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local JumpTrials = {}

local START_BACK = 12 -- run-up distance before the edge, studs
local FAIL_DROP = 6 -- falling this far below the landing top counts as a miss
local TRIAL_TIMEOUT = 3

local player = Players.LocalPlayer

local function step()
	return RunService.PreSimulation:Wait()
end

local function waitSeconds(seconds)
	local elapsed = 0
	while elapsed < seconds do
		elapsed += step()
	end
end

local function getCharacter()
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")
	return character, humanoid, root
end

-- Run toward +X along the lane at full walk speed.
local function runForward(humanoid, root)
	humanoid:MoveTo(root.Position + Vector3.new(60, 0, 0))
end

local function stop(humanoid, root)
	humanoid:MoveTo(root.Position)
end

local function isGrounded(humanoid)
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

-- Puts the character on a lane's run-up pad, START_BACK studs from the edge, facing +X.
local function placeOnLane(lane, humanoid, root)
	local edgeX = lane:GetAttribute("EdgeX")
	local top = lane:GetAttribute("RunUpTop")
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	local position = Vector3.new(edgeX - START_BACK, top + standHeight + 0.05, lane:GetAttribute("Z"))
	stop(humanoid, root)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
	-- Wait for a steady run state. Right after a long fall and a teleport the humanoid can sit in
	-- Landed for a moment and ignore jump requests, which spoiled the first measurement run.
	local waited, steady = 0, 0
	repeat
		local dt = step()
		waited += dt
		local state = humanoid:GetState()
		local running = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
		steady = if running and isGrounded(humanoid) then steady + dt else 0
	until steady >= 0.3 or waited > 3
end

-- Walks off the edge without jumping. Returns how far past the edge the root part was on the first
-- frame the humanoid reported no floor.
function JumpTrials.measureOverhang(lane)
	local _, humanoid, root = getCharacter()
	placeOnLane(lane, humanoid, root)
	local edgeX = lane:GetAttribute("EdgeX")
	runForward(humanoid, root)
	local elapsed = 0
	local result = nil
	while elapsed < TRIAL_TIMEOUT do
		elapsed += step()
		if not isGrounded(humanoid) then
			result = root.Position.X - edgeX
			break
		end
	end
	stop(humanoid, root)
	waitSeconds(0.1)
	return result
end

-- Walks off the edge and asks to jump `framesLate` physics frames after the floor is lost.
-- Returns true if the engine still performed the jump.
function JumpTrials.lateJumpFires(lane, framesLate)
	local _, humanoid, root = getCharacter()
	placeOnLane(lane, humanoid, root)
	runForward(humanoid, root)
	local jumped = false
	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			jumped = true
		end
	end)
	local elapsed = 0
	while elapsed < TRIAL_TIMEOUT and isGrounded(humanoid) do
		elapsed += step()
	end
	for _ = 1, framesLate do
		step()
	end
	humanoid.Jump = true
	waitSeconds(0.2)
	humanoid.Jump = false
	connection:Disconnect()
	stop(humanoid, root)
	return jumped
end

-- One run-and-jump at a lane. Returns a result table.
function JumpTrials.trial(lane, mode)
	local _, humanoid, root = getCharacter()
	placeOnLane(lane, humanoid, root)

	local edgeX = lane:GetAttribute("EdgeX")
	local gap = lane:GetAttribute("Gap")
	local landTop = lane:GetAttribute("RunUpTop") + lane:GetAttribute("Rise")

	local takeoffX, landing, ok = nil, nil, false
	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping and not takeoffX then
			takeoffX = root.Position.X
		end
	end)

	runForward(humanoid, root)
	local elapsed, frames, airborne = 0, 0, false
	local requestAt, framesOffFloor = nil, 0
	while elapsed < TRIAL_TIMEOUT do
		local dt = step()
		elapsed += dt
		frames += 1
		local position = root.Position
		framesOffFloor = if isGrounded(humanoid) then 0 else framesOffFloor + 1
		if not requestAt then
			local due
			if mode == "late" then
				due = framesOffFloor >= 1
			else
				-- The frame the root part's center will cross the edge during this step.
				due = position.X + root.AssemblyLinearVelocity.X * dt >= edgeX or framesOffFloor > 0
			end
			if due then
				requestAt = elapsed
			end
		end
		if requestAt and not takeoffX and elapsed - requestAt < 0.3 and framesOffFloor <= 3 then
			-- Hold the jump like a player holding the key, until the engine performs it. Stop holding a
			-- few frames after the floor is gone, so a held key can't fire a second jump on landing.
			humanoid.Jump = true
		end
		if not requestAt or not takeoffX then
			airborne = false
		elseif not airborne then
			airborne = not isGrounded(humanoid)
		elseif isGrounded(humanoid) then
			landing = position
			break
		end
		if position.Y < landTop - FAIL_DROP then
			break
		end
	end
	humanoid.Jump = false
	stop(humanoid, root)
	connection:Disconnect()

	if landing then
		local standHeight = humanoid.HipHeight + root.Size.Y / 2
		ok = landing.Y >= landTop + standHeight - 1 and landing.X >= edgeX + gap - 1
	end

	return {
		kind = lane:GetAttribute("Kind"),
		rise = lane:GetAttribute("Rise"),
		gap = gap,
		mode = mode,
		ok = ok,
		jumped = takeoffX ~= nil,
		takeoffPastEdge = takeoffX and (takeoffX - edgeX) or nil,
		airDistance = (takeoffX and landing) and (landing.X - takeoffX) or nil,
		fps = frames / math.max(elapsed, 1e-3),
	}
end

local function setStatus(status, progress)
	player:SetAttribute("JumpLabStatus", status)
	player:SetAttribute("JumpLabProgress", progress)
end

-- Runs every lane. options: { reps = 3, modes = { "edge", "late" }, kinds = nil (all) }.
-- Runs in its own thread and returns immediately; poll the JumpLab* attributes.
function JumpTrials.runAll(options)
	options = options or {}
	local reps = options.reps or 3
	local modes = options.modes or { "edge", "late" }
	local lab = Workspace:WaitForChild("JumpLab", 10)
	assert(lab, "Workspace.JumpLab is missing; build it with Server.Dev.JumpLab first")

	task.spawn(function()
		local _, humanoid = getCharacter()

		local lanes, graceLane = {}, nil
		for _, lane in lab:GetChildren() do
			local kind = lane:GetAttribute("Kind")
			if kind == "grace" then
				graceLane = lane
			elseif not options.kinds or table.find(options.kinds, kind) then
				table.insert(lanes, lane)
			end
		end
		table.sort(lanes, function(a, b)
			return a:GetAttribute("Z") < b:GetAttribute("Z")
		end)

		local results = {
			rigType = humanoid.RigType.Name,
			walkSpeed = humanoid.WalkSpeed,
			jumpHeight = humanoid.JumpHeight,
			hipHeight = humanoid.HipHeight,
			gravity = Workspace.Gravity,
			overhang = {},
			lateJump = {},
			trials = {},
		}

		setStatus("running", "grace")
		for _ = 1, 5 do
			table.insert(results.overhang, JumpTrials.measureOverhang(graceLane))
		end

		for _, framesLate in { 0, 1, 2, 3, 5, 8 } do
			local fired = 0
			for _ = 1, 3 do
				if JumpTrials.lateJumpFires(graceLane, framesLate) then
					fired += 1
				end
			end
			table.insert(results.lateJump, { framesLate = framesLate, fired = fired, of = 3 })
		end

		local total = #lanes * #modes * reps
		local done = 0
		for _, lane in lanes do
			for _, mode in modes do
				for _ = 1, reps do
					-- A trial where the engine never performed the jump is an input miss, not a
					-- physics result (it happens now and then on the first run after a teleport).
					-- Retry it, up to 3 attempts, and record how many it took.
					local result, attempts = nil, 0
					repeat
						attempts += 1
						result = JumpTrials.trial(lane, mode)
					until result.jumped or attempts >= 3
					result.attempts = attempts
					table.insert(results.trials, result)
					done += 1
					setStatus("running", string.format("%d/%d", done, total))
				end
			end
		end

		player:SetAttribute("JumpLabResults", HttpService:JSONEncode(results))
		setStatus("done", string.format("%d/%d", done, total))
	end)
end

return JumpTrials
