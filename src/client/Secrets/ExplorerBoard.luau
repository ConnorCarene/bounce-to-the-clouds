--[[
	ExplorerBoard: the notice board on the plaza (tag ExplorerBoard, docs/secrets.md). It shows this
	player's own finds, floor by floor: golden feathers, lighthouse, song, hidden find and best dash, with
	a riddle for the first secret they still miss there.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaygroundConfig = require(ReplicatedStorage.Shared.PlaygroundConfig)
local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local UiKit = require(script.Parent.Parent.Ui.UiKit)
local Found = require(script.Parent.Found)

local ExplorerBoard = {}

local player = Players.LocalPlayer
local PIXELS = 50 -- a stud
local COLUMNS = { { "Feathers", 0.42 }, { "Light", 0.56 }, { "Song", 0.665 }, { "Find", 0.77 }, { "Dash", 0.895 } }
local MEDAL_COLORS = {
	[0] = UiKit.SOFT,
	Color3.fromRGB(176, 106, 52),
	Color3.fromRGB(110, 122, 140),
	Color3.fromRGB(196, 136, 10),
}

local function label(
	parent: Instance,
	text: string,
	x: number,
	y: number,
	size: number,
	props: { [string]: any }?
): TextLabel
	local all: { [string]: any } = {
		Text = text,
		TextSize = size,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(x, 0, 0, y),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = parent,
	}
	for key, value in props or {} do
		all[key] = value
	end
	return UiKit.text(all)
end

-- Best seconds and medal for a dash id, from the attribute SecretService writes.
local function bestDash(id: string): (number?, number)
	for _, entry in string.split(player:GetAttribute("Dashes") or "", ",") do
		local name, seconds, medal = string.match(entry, "^(%w+)=([%d%.]+):(%d)$")
		if name == id then
			return tonumber(seconds), tonumber(medal) or 0
		end
	end
	return nil, 0
end

local function feathersOn(layer: number): (number, number)
	local found = string.split(player:GetAttribute("GoldenFeathers") or "", ",")
	for _, floor in PlaygroundConfig.Floors do
		if floor.layer == layer then
			local count = 0
			for _, feather in floor.feathers do
				if table.find(found, feather.id) then
					count += 1
				end
			end
			return count, #floor.feathers
		end
	end
	return 0, 0
end

local function draw(page: Frame)
	page:ClearAllChildren()
	local total = 0
	for _, floor in SecretsConfig.Floors do
		for _, kind in SecretsConfig.Kinds do
			if Found.has(SecretsConfig.id(floor.layer, kind)) then
				total += 1
			end
		end
	end
	label(page, "Explorer's Board", 0.5, 36, 50, { FontFace = UiKit.TITLE })
	label(
		page,
		string.format("%d of %d secrets", total, SecretsConfig.total()),
		0.5,
		78,
		28,
		{ TextColor3 = UiKit.SOFT }
	)
	for _, column in COLUMNS do
		label(page, column[1] :: string, column[2] :: number, 112, 26, { TextColor3 = UiKit.SOFT })
	end
	for i, floor in SecretsConfig.Floors do
		local y = 158 + (i - 1) * 86
		local row = UiKit.make("Frame", {
			Position = UDim2.new(0, 18, 0, y - 28),
			Size = UDim2.new(1, -36, 0, 80),
			BackgroundColor3 = UiKit.PILL,
			ZIndex = 0,
			Parent = page,
		})
		UiKit.corner(row, 16)
		label(page, floor.name, 0.045, y - 6, 32, {
			AnchorPoint = Vector2.new(0, 0.5),
			FontFace = UiKit.TITLE,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local have, of = feathersOn(floor.layer)
		label(
			page,
			have .. "/" .. of,
			COLUMNS[1][2] :: number,
			y - 6,
			32,
			{ TextColor3 = if have == of then UiKit.GREEN else UiKit.INK }
		)
		local hint: string? = nil
		for k, kind in SecretsConfig.Kinds do
			local x = COLUMNS[k + 1][2] :: number
			if Found.has(SecretsConfig.id(floor.layer, kind)) then
				UiKit.icon("check", 36, UiKit.GREEN, nil, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(x, 0, 0, y - 6),
					Parent = page,
				})
			else
				label(page, "?", x, y - 6, 34, { TextColor3 = UiKit.SOFT })
				hint = hint or (floor :: any)[string.lower(kind)].hint
			end
		end
		local seconds, medal = bestDash("L" .. floor.layer)
		label(page, if seconds then string.format("%.1f s", seconds) else "-", COLUMNS[5][2] :: number, y - 6, 32, {
			TextColor3 = MEDAL_COLORS[medal],
		})
		label(page, hint or "Nothing left to find here. Well done!", 0.045, y + 28, 25, {
			AnchorPoint = Vector2.new(0, 0.5),
			TextColor3 = UiKit.SOFT,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
end

local function add(instance: Instance)
	local board = instance :: BasePart
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ExplorerBoard"
	gui.Adornee = board
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local page = UiKit.make("Frame", {
		Name = "Page",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.CREAM,
		Parent = gui,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
	local connections = {}
	for _, name in { "Secrets", "Dashes", "GoldenFeathers" } do
		table.insert(
			connections,
			player:GetAttributeChangedSignal(name):Connect(function()
				draw(page)
			end)
		)
	end
	draw(page)
	board.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end)
end

function ExplorerBoard.start()
	Found.watch("ExplorerBoard", add)
end

return ExplorerBoard
