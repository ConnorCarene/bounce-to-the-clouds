--[[
	PenPanel: the picker for your showcase pen (PenService).

	Every pen's sign has a "Showcase" prompt (tag PenPrompt) that the server leaves disabled; this
	module turns it on only for the pen on your own plot, on your device. Triggering it opens a
	panel listing every critter you own, best first, with a button to put each in the pen or take
	it out. The server decides: the panel just shows what Remotes.CritterPen sends back.

	Mobile first: rows are 52 px tall (over the 44 px minimum), the close button is 48 px, and the
	panel takes most of a phone screen but stays a card on desktop. Placeholder look until the HUD
	pass (week 7).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Toast = require(script.Parent.Toast)

local PenPanel = {}

local TAG = "PenPrompt"
local PANEL_COLOR = Color3.fromRGB(255, 250, 238)
local INK = Color3.fromRGB(70, 45, 10)
local ADD_COLOR = Color3.fromRGB(255, 200, 70)
local IN_PEN_COLOR = Color3.fromRGB(150, 205, 120)
local FULL_COLOR = Color3.fromRGB(200, 200, 205)

local player = Players.LocalPlayer

-- The plot a pen prompt belongs to: prompt -> sign -> pen -> plot.
local function plotOf(prompt: Instance): Instance?
	local sign = prompt.Parent
	local pen = sign and sign.Parent
	return pen and pen.Parent
end

local function watchPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local plot = plotOf(prompt)
	if not plot then
		return
	end
	local function refresh()
		prompt.Enabled = plot:GetAttribute("OwnerUserId") == player.UserId
	end
	local connection = plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
	prompt.AncestryChanged:Connect(function()
		if not prompt:IsDescendantOf(game) then
			connection:Disconnect()
		end
	end)
	refresh()
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function PenPanel.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("CritterPen") :: RemoteFunction
	local changed = remotes:WaitForChild("CritterPenChanged") :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "CritterPen"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.75)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	panel.Parent = gui
	corner(panel, 18)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(400, 480)
	limit.Parent = panel
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0, 12)
	end
	pad.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -56, 0, 48)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = INK
	title.Parent = panel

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
	list.Position = UDim2.fromOffset(0, 56)
	list.Size = UDim2.new(1, 0, 1, -56)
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

	gui.Parent = player:WaitForChild("PlayerGui")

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

	function render(state)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local used = 0
		for _, id in state.pen do
			if id ~= 0 then
				used += 1
			end
		end
		local full = used >= state.slots
		title.Text = string.format("Showcase pen  %d/%d", used, state.slots)

		if #state.critters == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 80)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamMedium
			empty.TextSize = 18
			empty.TextWrapped = true
			empty.TextColor3 = INK
			empty.Text = "Bring critters home to your nest, then show off your favourites here."
			empty.Parent = list
			return
		end

		for i, critter in state.critters do
			local inPen = table.find(state.pen, critter.id) ~= nil
			local row = Instance.new("Frame")
			row.Name = "Critter" .. critter.id
			row.LayoutOrder = i
			row.Size = UDim2.new(1, -8, 0, 52)
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.BorderSizePixel = 0
			row.Parent = list
			corner(row, 12)

			local name = Instance.new("TextLabel")
			name.Position = UDim2.fromOffset(12, 0)
			name.Size = UDim2.new(1, -132, 1, 0)
			name.BackgroundTransparency = 1
			name.Font = Enum.Font.GothamBold
			name.TextSize = 18
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextTruncate = Enum.TextTruncate.AtEnd
			name.Text = critter.name
			local look = critter.mutation and CritterRoll.MUTATIONS[critter.mutation]
			name.TextColor3 = if look then Color3.fromHex(look.callout) else INK
			name.TextStrokeTransparency = if look then 0.6 else 1
			name.Parent = row

			local button = Instance.new("TextButton")
			button.AnchorPoint = Vector2.new(1, 0.5)
			button.Position = UDim2.new(1, -6, 0.5, 0)
			button.Size = UDim2.fromOffset(110, 42)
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
			corner(button, 21)
			button.Activated:Connect(function()
				if full and not inPen then
					Toast.show("Take one out first")
					return
				end
				send("toggle", critter.id)
			end)
		end
	end

	close.Activated:Connect(function()
		gui.Enabled = false
	end)

	-- Walking away from the sign closes the panel.
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt:HasTag(TAG) then
			gui.Enabled = false
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:HasTag(TAG) then
			gui.Enabled = true
			send("list")
		end
	end)
	changed.OnClientEvent:Connect(function()
		if gui.Enabled then
			send("list")
		end
	end)

	-- Pens stream in and out, so prompts can appear more than once.
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watchPrompt)
	for _, prompt in CollectionService:GetTagged(TAG) do
		watchPrompt(prompt)
	end
end

return PenPanel
