--[[
	DoubleJump: press jump again in the air for one more jump (Config.Abilities.DoubleJump; unlocks on
	layer 3, AbilityService). The CanDoubleJump attribute on the player says whether it works.

	- One per airtime. Touching a floor gives it back.
	- It's as high as a normal jump, whatever speed you were falling at (up to MaxFallSpeed).
	- JumpAssist goes first: a press inside the coyote window is a normal jump off the edge, and a
	  press just above ground is a buffered jump. Neither spends the double jump.
	- Not during a Sky Spring flight, a bounce cloud's hop, swimming, climbing or sitting.

	Presses: keyboard and gamepad come from InputBegan, which fires once per press. Touch comes from
	JumpRequest, which may repeat while the button is held, so only the first of a run counts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Bouncers = require(script.Parent.Bouncers)
local JumpAssist = require(script.Parent.JumpAssist)

local Cfg = Config.Abilities.DoubleJump
local State = Enum.HumanoidStateType
local TOUCH_GAP = 0.1 -- JumpRequests closer together than this are one held press, seconds

local DoubleJump = {}

local player = Players.LocalPlayer
local airborneSince: number? = nil
local used = false
local lastTouchRequest = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

-- True if you'll touch ground within the jump buffer: the press is meant for the landing.
local function aboutToLand(humanoid: Humanoid, root: BasePart): boolean
	local fall = -root.AssemblyLinearVelocity.Y
	if fall <= 0 then
		return false
	end
	params.FilterDescendantsInstances = { player.Character :: Instance }
	params.RespectCanCollide = true
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local reach = fall * Config.Movement.JumpBuffer
	return Workspace:Raycast(root.Position, Vector3.new(0, -(stand + reach), 0), params) ~= nil
end

local sound: Sound
local function puff(root: BasePart, stand: number)
	local at = root.Position - Vector3.new(0, stand, 0)
	local ring = Instance.new("Part")
	ring.Name = "DoubleJumpPuff"
	ring.Size = Vector3.new(1, 0.2, 1)
	ring.CFrame = CFrame.new(at)
	ring.Transparency = 1
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 220, 255))
	emitter.LightEmission = 0.5
	emitter.Size = NumberSequence.new(1.4, 0.2)
	emitter.Transparency = NumberSequence.new(0.15, 1)
	emitter.Lifetime = NumberRange.new(0.3, 0.5)
	emitter.Speed = NumberRange.new(7, 10)
	emitter.SpreadAngle = Vector2.new(180, 12)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Drag = 5
	emitter.Enabled = false
	emitter.Parent = ring
	ring.Parent = Workspace
	emitter:Emit(16)
	task.delay(0.8, ring.Destroy, ring)
	sound:Play()
end

-- One jump press. Returns whether it became a double jump. Tests call it directly.
function DoubleJump.onPress(): boolean
	local humanoid, root = body()
	if not (humanoid and root) or used or player:GetAttribute("CanDoubleJump") ~= true then
		return false
	end
	local state = humanoid:GetState()
	if (state ~= State.Freefall and state ~= State.Jumping) or Bouncers.hopping() then
		return false
	end
	-- Up to CoyoteTime after leaving a floor the press is JumpAssist's.
	local wait = math.max(Cfg.MinAirTime, Config.Movement.CoyoteTime)
	if not airborneSince or os.clock() - airborneSince <= wait then
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	if velocity.Y < -Cfg.MaxFallSpeed or aboutToLand(humanoid, root) then
		return false
	end
	used = true
	humanoid:ChangeState(State.Jumping)
	local up = math.sqrt(2 * Workspace.Gravity * humanoid.JumpHeight)
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, up, velocity.Z)
	puff(root, humanoid.HipHeight + root.Size.Y / 2)
	player:SetAttribute("DoubleJumps", (player:GetAttribute("DoubleJumps") or 0) + 1)
	return true
end

local started = false

function DoubleJump.start()
	if started then
		return
	end
	started = true
	sound = Instance.new("Sound")
	sound.Name = "DoubleJump"
	sound.SoundId = Config.Bouncers.HopSound.Id
	sound.Volume = Config.Bouncers.HopSound.Volume * 0.6
	sound.PlaybackSpeed = Config.Bouncers.HopSound.Pitch * 1.5
	sound.Parent = SoundService

	RunService.PreSimulation:Connect(function()
		local humanoid = body()
		if not humanoid or JumpAssist.isOnFloor(humanoid) then
			airborneSince = nil
			used = false
		elseif not airborneSince then
			airborneSince = os.clock()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Space and input.KeyCode ~= Enum.KeyCode.ButtonA then
			return
		end
		if not UserInputService:GetFocusedTextBox() then
			DoubleJump.onPress()
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
			return
		end
		local now = os.clock()
		local fresh = now - lastTouchRequest > TOUCH_GAP
		lastTouchRequest = now
		if fresh then
			DoubleJump.onPress()
		end
	end)
end

return DoubleJump
