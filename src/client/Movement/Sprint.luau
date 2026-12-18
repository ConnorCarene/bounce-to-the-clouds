--[[
	Sprint: run at Config.Abilities.Sprint.Speed (22 studs/s) instead of the 16 studs/s walk
	(design-plan.md §4 "Movement tech", layer 2's ability).

	Only works while the server's CanSprint attribute is true (AbilityService: the saved unlock, or
	the Studio dev unlock). Never during a Sky Spring launch or Home Cloud ride (InFlight attribute).

	Controls (design-plan.md §4 "Controls"):
	- Phones and tablets: a RUN toggle button just above the jump button. Tap to run, tap to walk.
	- PC: hold Shift (either one). Shift lock is turned off for this game (StarterPlayer
	  EnableMouseLockOption in default.project.json) so Shift is free for this.
	- Gamepad: click the left stick (L3) to toggle.
	A toggled sprint switches itself off after standing still for StopAfterIdle seconds, so it never
	stays on by surprise. Holding Shift works whether you're moving or not.

	The walk speed is written through the Humanoid, and only when it's at the plain walk or sprint
	speed. Anything else that changes it (the catch reveal sets it to 0 to pause you) is left alone,
	and the right speed comes back on the next frame after it lets go.

	The LocalPlayer attribute Sprinting (this device only) says whether sprint is on, for tests.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Sprint = {}

local SETTINGS = Config.Abilities.Sprint
local HOLD_KEYS = { [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.RightShift] = true }
local TOGGLE_BUTTON = Enum.KeyCode.ButtonL3
local MIN_BUTTON = 56 -- px, over the 44 px minimum touch target (design-plan.md §7)
local BUTTON_GAP = 10 -- px between the RUN button and the jump button

local ON_COLOR = Color3.fromRGB(90, 220, 255)
local ON_TEXT = Color3.fromRGB(10, 50, 70)
local OFF_COLOR = Color3.fromRGB(40, 45, 60)
local OFF_TEXT = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local humanoid: Humanoid? = nil
local held = false -- a Shift key is down
local toggled = false -- turned on by the RUN button or L3
local idleSince: number? = nil
local active = false

local function walkSpeed(): number
	return StarterPlayer.CharacterWalkSpeed
end

local function allowed(): boolean
	return player:GetAttribute("CanSprint") == true and player:GetAttribute("InFlight") == nil
end

-- Turns the toggled sprint on or off (the RUN button and L3 call this).
function Sprint.toggle()
	if not allowed() then
		toggled = false
		return
	end
	toggled = not toggled
	idleSince = nil
end

-- Holds sprint on or off (Shift). Tests call this too.
function Sprint.setHeld(on: boolean)
	held = on
end

function Sprint.isActive(): boolean
	return active
end

local function update()
	local h = humanoid
	if not allowed() then
		toggled = false
	end
	if toggled and h then
		if h.MoveDirection.Magnitude < 0.05 then
			idleSince = idleSince or os.clock()
			if os.clock() - idleSince >= SETTINGS.StopAfterIdle then
				toggled = false
				idleSince = nil
			end
		else
			idleSince = nil
		end
	end
	local nowActive = allowed() and (held or toggled)
	if nowActive ~= active then
		active = nowActive
		player:SetAttribute("Sprinting", active)
	end
	if h then
		local walk = walkSpeed()
		local want = if active then SETTINGS.Speed else walk
		local current = h.WalkSpeed
		if current ~= want and (current == walk or current == SETTINGS.Speed) then
			h.WalkSpeed = want
		end
	end
end

local function attachCharacter(character: Model)
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	toggled = false
	idleSince = nil
end

-- The RUN button for touch screens, placed above Roblox's own jump button.
local function makeButton()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SprintHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local button = Instance.new("TextButton")
	button.Name = "Run"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBlack
	button.Text = "RUN"
	button.TextScaled = true
	button.Visible = false
	button.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.18, 0)
	padding.PaddingRight = UDim.new(0.18, 0)
	padding.PaddingTop = UDim.new(0.3, 0)
	padding.PaddingBottom = UDim.new(0.3, 0)
	padding.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = button

	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	button.Activated:Connect(Sprint.toggle)

	local function findJumpButton(): GuiObject?
		local touchGui = playerGui:FindFirstChild("TouchGui")
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
		if jump and jump:IsA("GuiObject") and touchGui:IsA("ScreenGui") then
			gui.IgnoreGuiInset = touchGui.IgnoreGuiInset
			gui.ScreenInsets = touchGui.ScreenInsets
			return jump
		end
		return nil
	end

	local function place()
		local jump = findJumpButton()
		local touch = UserInputService.TouchEnabled
		local show = player:GetAttribute("CanSprint") == true and touch
		if jump then
			-- Hidden when Roblox hides its own touch controls (a keyboard or gamepad took over).
			local touchGui = jump:FindFirstAncestorOfClass("ScreenGui")
			show = show and jump.Visible and touchGui ~= nil and touchGui.Enabled
			local size = math.max(MIN_BUTTON, math.floor(jump.AbsoluteSize.X * 0.7))
			button.Size = UDim2.fromOffset(size, size)
			button.AnchorPoint = Vector2.new(0.5, 1)
			button.Position = UDim2.fromOffset(
				jump.AbsolutePosition.X + jump.AbsoluteSize.X / 2,
				jump.AbsolutePosition.Y - BUTTON_GAP
			)
		else
			-- No jump button found: bottom right, above where it normally sits.
			button.Size = UDim2.fromOffset(72, 72)
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.new(1, -40, 1, -210)
		end
		button.Visible = show
	end

	local function paint()
		local on = active
		button:SetAttribute("On", on)
		button.BackgroundColor3 = if on then ON_COLOR else OFF_COLOR
		button.BackgroundTransparency = if on then 0 else 0.3
		button.TextColor3 = if on then ON_TEXT else OFF_TEXT
		local flying = player:GetAttribute("InFlight") ~= nil
		button.Active = not flying
		button.TextTransparency = if flying then 0.5 else 0
	end

	player:GetAttributeChangedSignal("Sprinting"):Connect(paint)
	player:GetAttributeChangedSignal("InFlight"):Connect(paint)
	player:GetAttributeChangedSignal("CanSprint"):Connect(place)
	paint()
	-- Roblox rebuilds its touch controls now and then (rotation, respawn, input changes), so keep
	-- re-reading where the jump button is.
	task.spawn(function()
		while gui.Parent do
			place()
			task.wait(0.5)
		end
	end)
end

local started = false

function Sprint.start()
	if started then
		return
	end
	started = true

	UserInputService.InputBegan:Connect(function(input, processed)
		if HOLD_KEYS[input.KeyCode] and not processed then
			held = true
		elseif input.KeyCode == TOGGLE_BUTTON and not processed then
			Sprint.toggle()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if HOLD_KEYS[input.KeyCode] then
			held = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		end
	end)
	-- A key let go while the window was in the background never sends InputEnded.
	UserInputService.WindowFocusReleased:Connect(function()
		held = false
	end)

	player:SetAttribute("Sprinting", false)
	RunService.PreSimulation:Connect(update)
	player.CharacterAdded:Connect(attachCharacter)
	player.CharacterRemoving:Connect(function()
		humanoid = nil
	end)
	if player.Character then
		task.spawn(attachCharacter, player.Character)
	end
	makeButton()
end

return Sprint
