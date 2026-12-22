--[[
	TeleportButtons: the row of buttons at the top of the screen.

	- "Plot" takes you home to your nest plot (PlotTeleportService). Bright when the server's
	  PlotReady attribute says you're on safe ground or riding a Home Cloud.
	- "Spawn" takes you back to the start of the floor you're on (SpawnTeleportService). Bright
	  when SpawnReady says so: anywhere on a floor, but not mid-flight or while carrying a critter.
	- "Drop" only shows while you carry a critter, and lets go of it (CarryService's DropCritter
	  remote). It asks twice, so a stray tap can't cost a catch: the first tap turns it into
	  "Drop?" for a moment, the second drops.

	Pressing a teleport button only asks: the server checks again.

	Mobile first: 50 px tall keys (UiKit.key) in one row under Roblox's top bar, away from the jump
	button and the camera thumb area. The row is centred, but never slides under the Coins counter on
	a narrow phone. It hides while you train, where it would sit over the minigame.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)

local TeleportButtons = {}

local PRESS_DEBOUNCE = 0.6
local DROP_CONFIRM_SECONDS = 2
local HEIGHT = 50
local GAP = 12
-- Where the Coins and Feathers counters end (CoinHud), plus a gap, before HUD scaling.
local COUNTERS_RIGHT = 13 + 238 + 14

-- A teleport button that follows the server's `readyAttribute` and fires `remoteName` when pressed.
-- `refusal()` gives the toast for a press while greyed out.
local function teleportButton(
	parent: Instance,
	player: Player,
	spec: {
		name: string,
		icon: string,
		iconColor2: Color3?,
		width: number,
		order: number,
		readyAttribute: string,
		remoteName: string,
		refusal: () -> string,
	}
)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(spec.remoteName) :: RemoteEvent
	local key = UiKit.key({
		Name = spec.name,
		Width = spec.width,
		Height = HEIGHT,
		Palette = "locked",
		Icon = spec.icon,
		IconColor2 = spec.iconColor2,
		Label = spec.name,
		LayoutOrder = spec.order,
		Parent = parent,
	})
	local button = key.button

	local function refresh()
		local ready = player:GetAttribute(spec.readyAttribute) == true
		button:SetAttribute("Ready", ready)
		key.setPalette(if ready then "yellow" else "locked")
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
	local key = UiKit.key({
		Name = "Drop",
		Width = 114,
		Height = HEIGHT,
		Palette = "red",
		Icon = "drop",
		Label = "Drop",
		LayoutOrder = 3,
		Parent = parent,
	})
	local button = key.button

	local armedAt: number? = nil
	local function disarm()
		armedAt = nil
		key.setLabel("Drop")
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
		key.setLabel("Drop?")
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

	-- IgnoreGuiInset stays off: the row sits below Roblox's top bar, not under it.
	local gui = UiKit.screen("TeleportHud")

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
	layout.Padding = UDim.new(0, GAP)
	layout.Parent = row
	local scale = Instance.new("UIScale")
	scale.Parent = row

	teleportButton(row, player, {
		name = "Plot",
		icon = "house",
		width = 108,
		order = 1,
		readyAttribute = "PlotReady",
		remoteName = "PlotTeleport",
		refusal = function()
			return "Get to safe ground first"
		end,
	})
	teleportButton(row, player, {
		name = "Spawn",
		icon = "flag",
		iconColor2 = UiKit.RED,
		width = 122,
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

	-- Centred, unless that would put it over the counters.
	local view = Vector2.new(1280, 720)
	local function place()
		scale.Scale = UiKit.hudScale(view)
		local left = COUNTERS_RIGHT * scale.Scale + row.AbsoluteSize.X / 2
		row.Position = UDim2.fromOffset(math.max(view.X / 2, left), 8)
	end
	UiKit.onViewport(function(size: Vector2)
		view = size
		place()
	end)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

	local function refreshVisible()
		row.Visible = player:GetAttribute("Training") ~= true
	end
	player:GetAttributeChangedSignal("Training"):Connect(refreshVisible)
	refreshVisible()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return TeleportButtons
