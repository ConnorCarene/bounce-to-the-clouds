--[[
	SettingsMenu: the "Settings" button (left side, under Index) and its panel of on/off switches,
	one per row of ReplicatedStorage.Shared.SettingsConfig. A switch asks the server to save the
	change (SettingsService); the panel follows the player's "Setting_<Key>" attributes.

	Mobile first: 52 px button, 56 px rows, the panel fits a 375 px phone. Placeholder look until
	the HUD pass.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)

local SettingsMenu = {}

local HUD_GREY = Color3.fromRGB(95, 105, 130)
local ON_COLOR = Color3.fromRGB(110, 210, 120)
local OFF_COLOR = Color3.fromRGB(150, 155, 165)
local ROW_HEIGHT = 56

local player = Players.LocalPlayer

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = 3
	s.Color = Color3.new(1, 1, 1)
	s.Parent = parent
end

local function text(parent: Instance, kind: string, props: { [string]: any }): any
	local inst = Instance.new(kind) :: any
	inst.BorderSizePixel = 0
	inst.Font = Enum.Font.GothamBlack
	inst.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

function SettingsMenu.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Settings") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local hud = Instance.new("ScreenGui")
	hud.Name = "SettingsHud"
	hud.ResetOnSpawn = false
	local open = text(hud, "TextButton", {
		Name = "Settings",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.42, 124),
		Size = UDim2.fromOffset(120, 52),
		BackgroundColor3 = HUD_GREY,
		Text = "Settings",
		TextSize = 22,
	})
	corner(open, 26)
	stroke(open)
	hud.Parent = playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsMenu"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 7
	local rows = #SettingsConfig.List
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(320, 70 + rows * (ROW_HEIGHT + 8) + 12)
	panel.BackgroundColor3 = Color3.fromRGB(35, 45, 70)
	panel.BackgroundTransparency = 0.05
	panel.Parent = gui
	corner(panel, 18)
	stroke(panel)
	text(panel, "TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -90, 0, 48),
		Text = "Settings",
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local close = text(panel, "TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = Color3.fromRGB(235, 95, 85),
		Text = "X",
		TextSize = 24,
	})
	corner(close, 24)

	local refreshers = {}
	for i, setting in SettingsConfig.List do
		local y = 70 + (i - 1) * (ROW_HEIGHT + 8)
		text(panel, "TextLabel", {
			Name = setting.Key .. "Label",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(18, y),
			Size = UDim2.new(1, -130, 0, ROW_HEIGHT),
			Text = setting.Label,
			TextSize = 20,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local switch = text(panel, "TextButton", {
			Name = setting.Key,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, y + 4),
			Size = UDim2.fromOffset(96, ROW_HEIGHT - 8),
			TextSize = 20,
		})
		corner(switch, (ROW_HEIGHT - 8) // 2)
		local function refresh()
			local on = SettingsConfig.isOn(player, setting.Key)
			switch.Text = if on then "ON" else "OFF"
			switch.BackgroundColor3 = if on then ON_COLOR else OFF_COLOR
		end
		switch.Activated:Connect(function()
			local on = not SettingsConfig.isOn(player, setting.Key)
			-- Show it at once; the server's attribute confirms it.
			player:SetAttribute("Setting_" .. setting.Key, on)
			remote:FireServer("set", setting.Key, on)
		end)
		player:GetAttributeChangedSignal("Setting_" .. setting.Key):Connect(refresh)
		table.insert(refreshers, refresh)
	end
	gui.Parent = playerGui

	open.Activated:Connect(function()
		for _, refresh in refreshers do
			refresh()
		end
		gui.Enabled = not gui.Enabled
	end)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)
end

return SettingsMenu
