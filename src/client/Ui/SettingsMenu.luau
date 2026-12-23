--[[
	SettingsMenu: the "Settings" tile in the menu dock and its window of on/off switches, one per row
	of ReplicatedStorage.Shared.SettingsConfig. A switch asks the server to save the change
	(SettingsService); the window follows the player's "Setting_<Key>" attributes.

	Mobile first: 44 px switches in 62 px rows. The window is laid out in design pixels and shrinks
	to fit a small screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local UiKit = require(script.Parent.UiKit)

local SettingsMenu = {}

local WIDTH = 380
local TOP = 70
local ROW_HEIGHT, ROW_GAP = 62, 10
local SWITCH_W, SWITCH_H, KNOB = 84, 44, 36
local OFF_COLOR = Color3.fromHex("C9BA98")
local SLIDE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- The icon beside each setting (a paw for any new one).
local ICONS = { Music = "note", NpcVoices = "sound", TrainingSounds = "sound", GuideArrows = "arrowDown" }

local player = Players.LocalPlayer

-- An on/off switch with a sliding knob. Returns the button and a function that shows its state.
local function makeSwitch(name: string, parent: Instance): (TextButton, (on: boolean, animate: boolean) -> ())
	local button = UiKit.make("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(SWITCH_W, SWITCH_H),
		BackgroundColor3 = OFF_COLOR,
		Parent = parent,
	})
	UiKit.corner(button)
	local word = UiKit.text({
		Name = "Word",
		Size = UDim2.new(1, -KNOB - 4, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = button,
	})
	local knob = UiKit.make("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(KNOB, KNOB),
		BackgroundColor3 = UiKit.WHITE,
		ZIndex = 2,
		Parent = button,
	})
	UiKit.corner(knob)
	UiKit.stroke(knob, 1, UiKit.SHADOW)
	return button,
		function(on: boolean, animate: boolean)
			local edge = (SWITCH_H - KNOB) / 2
			local info = if animate then SLIDE else TweenInfo.new(0)
			TweenService:Create(knob, info, {
				Position = UDim2.fromOffset(if on then SWITCH_W - KNOB - edge else edge, edge),
			}):Play()
			TweenService:Create(button, info, { BackgroundColor3 = if on then UiKit.GREEN else OFF_COLOR }):Play()
			word.Text = if on then "ON" else "OFF"
			word.TextColor3 = if on then UiKit.WHITE else UiKit.INK
			word.Position = UDim2.fromOffset(if on then 2 else KNOB + 2, 0)
		end
end

function SettingsMenu.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Settings") :: RemoteEvent
	local open = UiKit.dockKey("Settings", "gear", "cream", 3).button

	local gui = UiKit.screen("SettingsMenu", { Enabled = false, DisplayOrder = 7 })
	local height = TOP + #SettingsConfig.List * (ROW_HEIGHT + ROW_GAP) + 8
	local holder, window = UiKit.plate({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, height),
		Parent = gui,
	}, 22)
	local fit = UiKit.make("UIScale", { Parent = holder })
	UiKit.onViewport(function(view: Vector2)
		-- 58 px: Roblox's top bar, which this gui sits under.
		fit.Scale = math.clamp(math.min(view.X * 0.92 / WIDTH, (view.Y - 58) * 0.92 / height), 0.6, 1.25)
	end)

	local chip = UiKit.make("Frame", {
		Name = "Chip",
		Position = UDim2.fromOffset(18, 14),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = UiKit.GOLD,
		Parent = window,
	})
	UiKit.corner(chip, 13)
	UiKit.icon("gear", 26, UiKit.INK, UiKit.GOLD, { Position = UDim2.fromOffset(7, 7), Parent = chip })
	UiKit.text({
		Name = "Title",
		Position = UDim2.fromOffset(68, 14),
		Size = UDim2.fromOffset(200, 40),
		FontFace = UiKit.TITLE,
		TextSize = 28,
		Text = "Settings",
		Parent = window,
	})
	local close = UiKit.closeKey(46, window).button
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -14, 0, 12)

	local refreshers: { (boolean) -> () } = {}
	for i, setting in SettingsConfig.List do
		local row = UiKit.make("Frame", {
			Name = setting.Key .. "Row",
			Position = UDim2.fromOffset(16, TOP + (i - 1) * (ROW_HEIGHT + ROW_GAP)),
			Size = UDim2.new(1, -32, 0, ROW_HEIGHT),
			BackgroundColor3 = UiKit.WHITE,
			Parent = window,
		})
		UiKit.corner(row, 16)
		UiKit.stroke(row, 2, UiKit.LINE)
		UiKit.icon(ICONS[setting.Key] or "paw", 26, UiKit.SOFT, UiKit.WHITE, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Parent = row,
		})
		UiKit.text({
			Name = "Label",
			Position = UDim2.fromOffset(52, 0),
			Size = UDim2.new(1, -SWITCH_W - 72, 1, 0),
			TextSize = 18,
			TextWrapped = true,
			Text = setting.Label,
			Parent = row,
		})
		local switch, show = makeSwitch(setting.Key, row)
		local function refresh(animate: boolean)
			show(SettingsConfig.isOn(player, setting.Key), animate)
		end
		switch.Activated:Connect(function()
			local on = not SettingsConfig.isOn(player, setting.Key)
			-- Show it at once; the server's attribute confirms it.
			player:SetAttribute("Setting_" .. setting.Key, on)
			remote:FireServer("set", setting.Key, on)
		end)
		player:GetAttributeChangedSignal("Setting_" .. setting.Key):Connect(function()
			refresh(gui.Enabled)
		end)
		table.insert(refreshers, refresh)
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	UiKit.menu(gui, function()
		gui.Enabled = false
	end)
	open.Activated:Connect(function()
		for _, refresh in refreshers do
			refresh(false)
		end
		gui.Enabled = not gui.Enabled
	end)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)
end

return SettingsMenu
