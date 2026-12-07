--[[
	TeleportButtons: the row of buttons at the top of the screen.

	- "🏠 Plot" takes you home to your nest plot (PlotTeleportService). Bright when the server's
	  PlotReady attribute says you're on safe ground or riding a Home Cloud.
	- "🚩 Spawn" takes you back to the start of the floor you're on (SpawnTeleportService). Bright
	  when SpawnReady says so: anywhere on a floor, but not mid-flight or while carrying a critter.
	- "Drop" only shows while you carry a critter, and lets go of it (CarryService's DropCritter
	  remote). It asks twice, so a stray tap can't cost a catch: the first tap turns it into
	  "Drop?" for a moment, the second drops.

	Pressing a teleport button only asks: the server checks again.

	Mobile first: 52 px tall targets (over the 44 px minimum) in one row centered just under
	Roblox's top bar, away from the jump button and the camera thumb area. The row is under 360 px
	wide with Drop showing, so it fits a 375 px phone. Placeholder look until the HUD pass (week 7),
	when the Bounce progress bar shares the top-center.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Toast = require(script.Parent.Toast)

local TeleportButtons = {}

local READY_COLOR = Color3.fromRGB(255, 200, 70)
local READY_TEXT = Color3.fromRGB(70, 45, 10)
local LOCKED_COLOR = Color3.fromRGB(120, 125, 135)
local LOCKED_TEXT = Color3.fromRGB(215, 218, 225)
local DROP_COLOR = Color3.fromRGB(235, 95, 85)
local DROP_TEXT = Color3.new(1, 1, 1)
local PRESS_DEBOUNCE = 0.6
local DROP_CONFIRM_SECONDS = 2
local HEIGHT = 52

local function makeButton(parent: Instance, name: string, text: string, width: number, order: number)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(width, HEIGHT)
	button.LayoutOrder = order
	button.AutoButtonColor = false
	button.Font = Enum.Font.GothamBlack
	button.Text = text
	button.TextSize = 22
	button.BorderSizePixel = 0
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = button
	return button, stroke
end

-- A teleport button that follows the server's `readyAttribute` and fires `remoteName` when pressed.
-- `refusal()` gives the toast for a press while greyed out.
local function teleportButton(
	parent: Instance,
	player: Player,
	spec: {
		name: string,
		text: string,
		width: number,
		order: number,
		readyAttribute: string,
		remoteName: string,
		refusal: () -> string,
	}
)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(spec.remoteName) :: RemoteEvent
	local button, stroke = makeButton(parent, spec.name, spec.text, spec.width, spec.order)

	local function refresh()
		local ready = player:GetAttribute(spec.readyAttribute) == true
		button:SetAttribute("Ready", ready)
		button.BackgroundColor3 = if ready then READY_COLOR else LOCKED_COLOR
		button.BackgroundTransparency = if ready then 0 else 0.35
		button.TextColor3 = if ready then READY_TEXT else LOCKED_TEXT
		stroke.Transparency = if ready then 0 else 0.6
	end
	player:GetAttributeChangedSignal(spec.readyAttribute):Connect(refresh)
	refresh()

	local lastPress = 0
	button.Activated:Connect(function()
		if os.clock() - lastPress < PRESS_DEBOUNCE then
			return
		end
		lastPress = os.clock()
		if player:GetAttribute(spec.readyAttribute) ~= true then
			Toast.show(spec.refusal())
			return
		end
		remote:FireServer()
	end)
	return button
end

local function dropButton(parent: Instance, player: Player)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DropCritter") :: RemoteEvent
	local button, stroke = makeButton(parent, "Drop", "Drop", 96, 3)
	button.BackgroundColor3 = DROP_COLOR
	button.TextColor3 = DROP_TEXT
	stroke.Transparency = 0

	local armedAt: number? = nil
	local function disarm()
		armedAt = nil
		button.Text = "Drop"
		button:SetAttribute("Armed", false)
	end
	local function refresh()
		button.Visible = player:GetAttribute("Carrying") ~= nil
		disarm()
	end
	player:GetAttributeChangedSignal("Carrying"):Connect(refresh)
	refresh()

	button.Activated:Connect(function()
		if player:GetAttribute("Carrying") == nil then
			return
		end
		if armedAt and os.clock() - armedAt <= DROP_CONFIRM_SECONDS then
			disarm()
			remote:FireServer()
			return
		end
		local myArm = os.clock()
		armedAt = myArm
		button.Text = "Drop?"
		button:SetAttribute("Armed", true)
		task.delay(DROP_CONFIRM_SECONDS, function()
			if armedAt == myArm then
				disarm()
			end
		end)
	end)
	return button
end

function TeleportButtons.start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "TeleportHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- sit below Roblox's top bar, not under it

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 8)
	row.Size = UDim2.fromOffset(0, HEIGHT)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.BackgroundTransparency = 1
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row

	teleportButton(row, player, {
		name = "Plot",
		text = "🏠 Plot",
		width = 116,
		order = 1,
		readyAttribute = "PlotReady",
		remoteName = "PlotTeleport",
		refusal = function()
			return "Get to safe ground first"
		end,
	})
	teleportButton(row, player, {
		name = "Spawn",
		text = "🚩 Spawn",
		width = 128,
		order = 2,
		readyAttribute = "SpawnReady",
		remoteName = "SpawnTeleport",
		refusal = function()
			local blocked = player:GetAttribute("SpawnBlocked")
			if blocked == "carrying" then
				return "Deliver or drop your critter first"
			elseif blocked == "flight" then
				return "Wait until you land"
			end
			return "Can't go back from here"
		end,
	})
	dropButton(row, player)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return TeleportButtons
