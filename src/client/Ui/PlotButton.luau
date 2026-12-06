--[[
	PlotButton: the "Plot" button at the top of the screen, which takes you home to your nest plot
	(PlotTeleportService). Bright when the server's PlotReady attribute says you're on safe ground
	or riding a Home Cloud; greyed out on the courses. Pressing it only asks: the server checks again.

	Mobile first: a 132x52 px target (over the 44 px minimum), centered just under Roblox's top bar,
	away from the jump button and the camera thumb area. Placeholder look until the HUD pass
	(week 7), when the Bounce progress bar shares the top-center.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Toast = require(script.Parent.Toast)

local PlotButton = {}

local READY_COLOR = Color3.fromRGB(255, 200, 70)
local READY_TEXT = Color3.fromRGB(70, 45, 10)
local LOCKED_COLOR = Color3.fromRGB(120, 125, 135)
local LOCKED_TEXT = Color3.fromRGB(215, 218, 225)
local PRESS_DEBOUNCE = 0.6

function PlotButton.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlotTeleport") :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "PlotHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- sit below Roblox's top bar, not under it

	local button = Instance.new("TextButton")
	button.Name = "Plot"
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.new(0.5, 0, 0, 8)
	button.Size = UDim2.fromOffset(132, 52)
	button.AutoButtonColor = false
	button.Font = Enum.Font.GothamBlack
	button.Text = "🏠 Plot"
	button.TextSize = 26
	button.BorderSizePixel = 0
	button.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = button

	gui.Parent = player:WaitForChild("PlayerGui")

	local function refresh()
		local ready = player:GetAttribute("PlotReady") == true
		button:SetAttribute("Ready", ready)
		button.BackgroundColor3 = if ready then READY_COLOR else LOCKED_COLOR
		button.BackgroundTransparency = if ready then 0 else 0.35
		button.TextColor3 = if ready then READY_TEXT else LOCKED_TEXT
		stroke.Transparency = if ready then 0 else 0.6
	end
	player:GetAttributeChangedSignal("PlotReady"):Connect(refresh)
	refresh()

	local lastPress = 0
	button.Activated:Connect(function()
		if os.clock() - lastPress < PRESS_DEBOUNCE then
			return
		end
		lastPress = os.clock()
		if player:GetAttribute("PlotReady") ~= true then
			Toast.show("Get to safe ground first")
			return
		end
		remote:FireServer()
	end)
end

return PlotButton
