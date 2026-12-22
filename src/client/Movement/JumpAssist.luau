--[[
	JumpAssist: coyote time and jump buffering for the local character.

	Coyote time: a jump pressed shortly after walking off an edge still fires. The engine already
	accepts a jump for ~50 ms after the floor is lost (docs/jump-measurements.md), so
	Config.Movement.CoyoteTime is the *total* window measured from floor loss.

	Jump buffer: a jump pressed shortly before landing fires the moment the character lands.

	Input comes from UserInputService.JumpRequest, which fires for keyboard, gamepad and the touch
	jump button alike. Roblox's control scripts now run as core scripts, so this does not depend on
	PlayerModule.

	Rules that keep it fair:
	- At most one assisted jump per grounded period. A coyote jump only fires if the character has
	  not jumped since it last stood on a floor, so it can never become a double jump.
	- Coyote jumps only fire while running off an edge or falling: never while climbing a truss,
	  swimming or seated. (After walking off an edge the humanoid stays in Running for ~100 ms with
	  no floor before it switches to Freefall, so both states count.)
	- A buffered press is dropped as soon as the character jumps for any other reason.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local JumpAssist = {}

local State = Enum.HumanoidStateType
local GROUNDED_STATES = {
	[State.Running] = true,
	[State.RunningNoPhysics] = true,
	[State.Landed] = true,
}

local enabled = true
local humanoid: Humanoid? = nil
local wasGrounded = false
local floorLostAt: number? = nil -- first frame without a floor after standing on one
local jumpedSinceGrounded = false
local bufferedAt: number? = nil -- when a jump was pressed in the air, waiting for a landing
local characterConnections: { RBXScriptConnection } = {}

-- Standing on something, as the assists (and DoubleJump) see it.
function JumpAssist.isOnFloor(h: Humanoid): boolean
	return h.FloorMaterial ~= Enum.Material.Air and GROUNDED_STATES[h:GetState()] == true
end

local isOnFloor = JumpAssist.isOnFloor

local function forceJump(h: Humanoid)
	jumpedSinceGrounded = true
	bufferedAt = nil
	h:ChangeState(State.Jumping)
end

local function onPreSimulation()
	local h = humanoid
	if not h then
		return
	end
	local now = os.clock()
	if isOnFloor(h) then
		floorLostAt = nil
		jumpedSinceGrounded = false
		if not wasGrounded then
			wasGrounded = true
			if enabled and bufferedAt and now - bufferedAt <= Config.Movement.JumpBuffer then
				forceJump(h)
			end
			bufferedAt = nil
		end
	else
		if wasGrounded then
			floorLostAt = now
		end
		wasGrounded = false
	end
end

-- Handles one jump press. Connected to UserInputService.JumpRequest; tests call it directly.
function JumpAssist.onJumpRequest()
	local h = humanoid
	if not (enabled and h) or isOnFloor(h) then
		-- On the floor the engine's own jump handles it.
		return
	end
	local now = os.clock()
	local state = h:GetState()
	local offEdge = state == State.Freefall or state == State.Running or state == State.RunningNoPhysics
	if offEdge and not jumpedSinceGrounded and floorLostAt and now - floorLostAt <= Config.Movement.CoyoteTime then
		forceJump(h)
	elseif state == State.Freefall or state == State.Jumping then
		bufferedAt = now
	end
	-- Anything else (climbing, swimming, seated) is left to the engine.
end

local function detachCharacter()
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	humanoid = nil
	wasGrounded = false
	floorLostAt = nil
	jumpedSinceGrounded = false
	bufferedAt = nil
end

local function attachCharacter(character: Model)
	detachCharacter()
	local h = character:WaitForChild("Humanoid") :: Humanoid
	humanoid = h
	h.AutoJumpEnabled = Config.Movement.AutoJump
	table.insert(
		characterConnections,
		h.StateChanged:Connect(function(_, new)
			if new == State.Jumping then
				jumpedSinceGrounded = true
				bufferedAt = nil
			end
		end)
	)
	table.insert(characterConnections, h.Died:Connect(detachCharacter))
end

-- Turns the assists on or off (the engine's normal jumping is unaffected). Used by tests.
function JumpAssist.setEnabled(on: boolean)
	enabled = on
	bufferedAt = nil
end

local started = false

-- Call once from a LocalScript in StarterPlayerScripts.
function JumpAssist.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	player.AutoJumpEnabled = Config.Movement.AutoJump
	UserInputService.JumpRequest:Connect(JumpAssist.onJumpRequest)
	RunService.PreSimulation:Connect(onPreSimulation)
	player.CharacterAdded:Connect(attachCharacter)
	if player.Character then
		task.spawn(attachCharacter, player.Character)
	end
end

return JumpAssist
