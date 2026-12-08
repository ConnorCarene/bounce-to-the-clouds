--[[
	SkyPreview: a Studio-only panel for tuning the floor skies (Visuals/SkyThemes). On when
	Config.Dev.SkyPreview is true; never in a live game.

	- Drag the slider to see the sky at any point from floor 1 to the top floor (1.5 is halfway
	  between floors 1 and 2). "Live" hands the sky back to your real height.
	- "Freeze" stops the blend from writing Lighting, so you can change the Atmosphere, Lighting and
	  SkyTint (ColorCorrection) by hand in the Properties panel while playing (select them under the
	  Client view of Lighting).
	- "Print" writes the live values to the Output as a floor entry, ready to paste into
	  Config.SkyThemes.Floors.

	The LocalPlayer attribute SkyPreviewPosition (a number) sets the slider too, for scripted checks.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local SkyThemes = require(script.Parent.Parent.Visuals.SkyThemes)

local SkyPreview = {}

local TRACK_WIDTH = 220

local function button(parent: Instance, text: string, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(72, 28)
	b.Position = UDim2.fromOffset(x, 82)
	b.BackgroundColor3 = Color3.fromRGB(60, 65, 80)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = text
	b.Parent = parent
	Instance.new("UICorner").Parent = b
	return b
end

function SkyPreview.start()
	if not Config.Dev.SkyPreview then
		return
	end
	local player = Players.LocalPlayer
	local floors = #Config.SkyThemes.Floors

	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyPreview"
	gui.ResetOnSpawn = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -12, 0.5, 0)
	panel.Size = UDim2.fromOffset(TRACK_WIDTH + 24, 122)
	panel.BackgroundColor3 = Color3.fromRGB(25, 28, 36)
	panel.BackgroundTransparency = 0.2
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.fromOffset(TRACK_WIDTH, 22)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = panel

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(12, 44)
	track.Size = UDim2.fromOffset(TRACK_WIDTH, 24)
	track.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient multiplies this, so keep it white
	track.Active = true
	track.Parent = panel
	Instance.new("UICorner").Parent = track
	local gradient = Instance.new("UIGradient")
	local keys = {}
	for index, floor in Config.SkyThemes.Floors do
		local color = floor.atmosphere and floor.atmosphere.Color or Color3.new(0.8, 0.8, 0.8)
		table.insert(keys, ColorSequenceKeypoint.new((index - 1) / math.max(1, floors - 1), color))
	end
	gradient.Color = ColorSequence.new(keys)
	gradient.Parent = track

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(10, 32)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.Parent = track

	local live = button(panel, "Live", 12)
	local freeze = button(panel, "Freeze", 12 + 76)
	local print_ = button(panel, "Print", 12 + 152)

	local overriding = false
	local function refresh()
		local position = SkyThemes.current()
		knob.Position = UDim2.fromScale((position - 1) / math.max(1, floors - 1), 0.5)
		title.Text = string.format(
			"Sky preview: floor %.2f%s%s",
			position,
			if overriding then "" else " (live)",
			if SkyThemes.isFrozen() then ", frozen" else ""
		)
		freeze.BackgroundColor3 = if SkyThemes.isFrozen()
			then Color3.fromRGB(200, 120, 60)
			else Color3.fromRGB(60, 65, 80)
	end

	local function setFromX(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		overriding = true
		SkyThemes.setOverride(1 + t * (floors - 1))
	end

	local dragging = false
	track.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local kind = input.UserInputType
		if dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	live.Activated:Connect(function()
		overriding = false
		SkyThemes.setOverride(nil)
	end)
	freeze.Activated:Connect(function()
		SkyThemes.setFrozen(not SkyThemes.isFrozen())
	end)
	print_.Activated:Connect(function()
		print(string.format("[SkyPreview] live sky at floor %.2f:\n%s", SkyThemes.current(), SkyThemes.describeLive()))
	end)
	player:GetAttributeChangedSignal("SkyPreviewPosition"):Connect(function()
		local value = player:GetAttribute("SkyPreviewPosition")
		overriding = typeof(value) == "number"
		SkyThemes.setOverride(if overriding then value else nil)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	game:GetService("RunService").RenderStepped:Connect(refresh)
end

return SkyPreview
