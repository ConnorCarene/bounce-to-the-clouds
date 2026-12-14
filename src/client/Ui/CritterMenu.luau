--[[
	CritterMenu: the "Critters" button and menu. It lists every critter you own (your save, via
	PenService), best first, with its size, mutation and the zone it came from, and lets you pick
	which ones live in your showcase pen. It works from anywhere: no need to walk to the pen.

	The server decides everything: the menu only shows what Remotes.CritterPen sends back, and
	refreshes when Remotes.CritterPenChanged says something changed (a delivery, the save loading).

	Mobile first: the button is 120x52 px on the left edge, above the thumbstick area and away from
	the jump button; rows are 60 px tall (over the 44 px minimum) and the close button is 48 px.
	The menu takes most of a phone screen but stays a card on desktop. Placeholder look until the
	HUD pass (week 7).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Income = require(ReplicatedStorage.Shared.Income)
local Toast = require(script.Parent.Toast)

local CritterMenu = {}

local PANEL_COLOR = Color3.fromRGB(255, 250, 238)
local INK = Color3.fromRGB(70, 45, 10)
local SOFT_INK = Color3.fromRGB(140, 115, 80)
local ADD_COLOR = Color3.fromRGB(255, 200, 70)
local IN_PEN_COLOR = Color3.fromRGB(150, 205, 120)
local FULL_COLOR = Color3.fromRGB(200, 200, 205)
local ZONE_NAMES = { Loop = "Loop", Spur = "Spur", Summit = "Summit" }

local player = Players.LocalPlayer

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = INK
	for key, value in props do
		(l :: any)[key] = value
	end
	return l
end

-- "Caught in the Summit", "Stray from the Spur", or "" when the zone isn't known.
local function whereFrom(critter): string
	local zone = critter.zone and ZONE_NAMES[critter.zone]
	if not zone then
		return if critter.stray then "Stray" else ""
	end
	return if critter.stray then "Stray from the " .. zone else "Caught in the " .. zone
end

-- "+12/s · Caught in the Summit": the Coins it earns per second while in the pen, then where it
-- came from. Either part is left out when unknown (dev-given critters have no zone).
local function detailText(critter): string
	local income = if type(critter.income) == "number" then "+" .. Income.format(critter.income) .. "/s" else ""
	local from = whereFrom(critter)
	if income ~= "" and from ~= "" then
		return income .. " · " .. from
	end
	return income .. from
end

function CritterMenu.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("CritterPen") :: RemoteFunction
	local changed = remotes:WaitForChild("CritterPenChanged") :: RemoteEvent

	-- The button that opens the menu.
	local hud = Instance.new("ScreenGui")
	hud.Name = "CritterHud"
	hud.ResetOnSpawn = false
	local open = Instance.new("TextButton")
	open.Name = "Critters"
	open.AnchorPoint = Vector2.new(0, 0.5)
	open.Position = UDim2.new(0, 10, 0.42, 0)
	open.Size = UDim2.fromOffset(120, 52)
	open.BackgroundColor3 = ADD_COLOR
	open.BorderSizePixel = 0
	open.Font = Enum.Font.GothamBlack
	open.Text = "🐾 Critters"
	open.TextSize = 20
	open.TextColor3 = INK
	open.Parent = hud
	corner(open, 26)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = open

	-- The menu.
	local gui = Instance.new("ScreenGui")
	gui.Name = "CritterMenu"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 5

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.8)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	panel.Parent = gui
	corner(panel, 18)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 520)
	limit.Parent = panel
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0, 12)
	end
	pad.Parent = panel

	local title = label({
		Name = "Title",
		Size = UDim2.new(1, -56, 0, 30),
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		Text = "Critters",
		Parent = panel,
	})
	local subtitle = label({
		Name = "Subtitle",
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, -56, 0, 20),
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = SOFT_INK,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = panel,
	})

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(48, 48)
	close.BackgroundColor3 = FULL_COLOR
	close.Font = Enum.Font.GothamBlack
	close.Text = "X"
	close.TextSize = 22
	close.TextColor3 = INK
	close.Parent = panel
	corner(close, 24)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(0, 58)
	list.Size = UDim2.new(1, 0, 1, -58)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local playerGui = player:WaitForChild("PlayerGui")
	hud.Parent = playerGui
	gui.Parent = playerGui

	local busy = false
	local render

	local function send(...)
		if busy then
			return
		end
		busy = true
		local ok, state = pcall(remote.InvokeServer, remote, ...)
		busy = false
		if ok and state then
			if state.message then
				Toast.show(state.message)
			end
			render(state)
		end
	end

	local function note(text: string)
		label({
			Size = UDim2.new(1, 0, 0, 80),
			Font = Enum.Font.GothamMedium,
			TextSize = 18,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = text,
			Parent = list,
		})
	end

	function render(state)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if state.loading then
			title.Text = "Critters"
			subtitle.Text = ""
			note("Loading your critters...")
			return
		end
		local used = 0
		for _, id in state.pen do
			if id ~= 0 then
				used += 1
			end
		end
		local full = used >= state.slots
		title.Text = string.format("Critters  %d/%d", state.owned, state.max)
		subtitle.Text = string.format("Pen %d/%d. Only pen critters earn Coins.", used, state.slots)

		if #state.critters == 0 then
			note("Catch a critter and bring it home to your nest. It'll show up here.")
			return
		end

		for i, critter in state.critters do
			local inPen = table.find(state.pen, critter.id) ~= nil
			local row = Instance.new("Frame")
			row.Name = "Critter" .. critter.id
			row.LayoutOrder = i
			row.Size = UDim2.new(1, -8, 0, 60)
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.BorderSizePixel = 0
			row.Parent = list
			corner(row, 12)

			local look = critter.mutation and CritterRoll.MUTATIONS[critter.mutation]
			label({
				Name = "CritterName",
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(1, -132, 0, 26),
				Font = Enum.Font.GothamBold,
				TextSize = 18,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = critter.name,
				TextColor3 = if look then Color3.fromHex(look.callout) else INK,
				TextStrokeTransparency = if look then 0.6 else 1,
				Parent = row,
			})
			label({
				Name = "From",
				Position = UDim2.fromOffset(12, 32),
				Size = UDim2.new(1, -132, 0, 20),
				Font = Enum.Font.GothamMedium,
				TextSize = 14,
				TextColor3 = SOFT_INK,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = detailText(critter),
				Parent = row,
			})

			local button = Instance.new("TextButton")
			button.Name = "PenButton"
			button.AnchorPoint = Vector2.new(1, 0.5)
			button.Position = UDim2.new(1, -6, 0.5, 0)
			button.Size = UDim2.fromOffset(110, 44)
			button.Font = Enum.Font.GothamBlack
			button.TextSize = 17
			button.TextColor3 = INK
			button.AutoButtonColor = true
			if inPen then
				button.Text = "In pen ✓"
				button.BackgroundColor3 = IN_PEN_COLOR
			elseif full then
				button.Text = "Pen full"
				button.BackgroundColor3 = FULL_COLOR
			else
				button.Text = "Show"
				button.BackgroundColor3 = ADD_COLOR
			end
			button.Parent = row
			corner(button, 22)
			button.Activated:Connect(function()
				if full and not inPen then
					Toast.show("Take one out of the pen first")
					return
				end
				send("toggle", critter.id)
			end)
		end
	end

	local function setOpen(value: boolean)
		gui.Enabled = value
		if value then
			send("list")
		end
	end
	open.Activated:Connect(function()
		setOpen(not gui.Enabled)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	changed.OnClientEvent:Connect(function()
		if gui.Enabled then
			send("list")
		end
	end)
end

return CritterMenu
