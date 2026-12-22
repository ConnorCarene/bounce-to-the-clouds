--[[
	CritterIndex: the "Index" button and the critter index (collection book).

	Layout (left to right): floor tabs (one art tile per layer, with its found count), a grid of
	species cards for the chosen floor (background = rarity colour, a 3D picture once found, a dark
	silhouette and ??? until then), and a detail pane for the chosen card above the floor's reward
	box. Under the grid: the floor's progress bar, then the total unlocked across every floor.

	The server decides everything (IndexService): this only shows what Remotes.CritterIndex sends,
	and refreshes when Remotes.CritterIndexChanged fires. Claiming a complete floor's reward goes
	through the same remote.

	Sizing: the panel keeps a 1.8:1 shape and shrinks to fit, so it fills a landscape phone and
	stays a card on desktop. Everything inside is sized by scale. Text is chunky (Fredoka One with a
	dark outline). Placeholder art until the HUD pass (week 7): the floor tiles are gradients.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Income = require(ReplicatedStorage.Shared.Income)
local Species = require(ReplicatedStorage.Shared.Species)
local Toast = require(script.Parent.Toast)

local CritterIndex = {}

local FONT = Enum.Font.FredokaOne
local OUTLINE = Color3.fromRGB(18, 20, 32)
local PANEL = Color3.fromRGB(44, 48, 66)
local WELL = Color3.fromRGB(28, 30, 44)
local TITLE_TOP = Color3.fromRGB(120, 225, 255)
local TITLE_BOTTOM = Color3.fromRGB(30, 150, 240)
local CLOSE_RED = Color3.fromRGB(225, 40, 40)
local BAR_FILL = Color3.fromRGB(80, 220, 90)
local REWARD_BG = Color3.fromRGB(20, 62, 40)
local CLAIM_READY = Color3.fromRGB(255, 205, 50)
local CLAIM_DONE = Color3.fromRGB(190, 192, 200)
local CLAIM_LOCKED = Color3.fromRGB(70, 74, 92)
local HUD_BLUE = Color3.fromRGB(60, 190, 255)
local MUTATION_ORDER = { "None", "Sunny", "Stormy", "Rainbow", "Galaxy" }
-- Floor tile art (placeholder): sky colour, ground colour.
local FLOOR_ART = {
	[1] = { sky = Color3.fromRGB(140, 215, 255), ground = Color3.fromRGB(110, 200, 90) },
	[2] = { sky = Color3.fromRGB(255, 196, 140), ground = Color3.fromRGB(196, 140, 95) },
}

local player = Players.LocalPlayer

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3?, border: boolean?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or OUTLINE
	s.ApplyStrokeMode = if border then Enum.ApplyStrokeMode.Border else Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

-- Chunky outlined text that scales to its box (up to maxSize px).
local function text(props: { [string]: any }, maxSize: number?, outline: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	for key, value in props do
		(l :: any)[key] = value
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize or 40
	limit.Parent = l
	if (outline or 2) > 0 then
		stroke(l, outline or 2)
	end
	return l
end

-- A button with an outlined border and chunky outlined text (a GuiObject takes one UIStroke, so
-- the text is a child label). Returns the button and its label.
local function button(props: { [string]: any }, label: string, maxSize: number): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.BorderSizePixel = 0
	b.Text = ""
	b.AutoButtonColor = true
	for key, value in props do
		(b :: any)[key] = value
	end
	stroke(b, 3, OUTLINE, true)
	local l = text({
		Name = "Label",
		Position = UDim2.fromScale(0.06, 0.12),
		Size = UDim2.fromScale(0.88, 0.76),
		Text = label,
		Parent = b,
	}, maxSize, 2)
	return b, l
end

-- A small pill naming a critter family ("Cloud", "Kite"). Family is shown by label, never by
-- colour, so it never clashes with the rarity colours (design-plan.md §4 "Critter roster").
local function familyBadge(parent: Instance, family: string?, props: { [string]: any })
	local look = family and Species.FAMILIES[family]
	if not look then
		return
	end
	local pill = frame({
		Name = "Family",
		BackgroundColor3 = look.badge,
		ZIndex = 3,
		Parent = parent,
	})
	for key, value in props do
		(pill :: any)[key] = value
	end
	corner(pill, 999)
	stroke(pill, 2, OUTLINE, true)
	text({
		Name = "Label",
		Position = UDim2.fromScale(0.08, 0.1),
		Size = UDim2.fromScale(0.84, 0.8),
		Text = look.label,
		TextColor3 = look.ink,
		ZIndex = 4,
		Parent = pill,
	}, 18, 0)
end

-- A 3D picture of a species in a ViewportFrame. silhouette: drawn as a dark shape.
local function critterPicture(parent: Instance, species: string?, silhouette: boolean): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(190, 190, 200)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.4, -1, 0.6)
	if silhouette then
		view.ImageColor3 = Color3.new(0, 0, 0)
		view.ImageTransparency = 0.3
	end
	view.Parent = parent

	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	local template = models and ((species and models:FindFirstChild(species)) or models:FindFirstChild("Puff"))
	if not (template and template:IsA("Model")) then
		return view
	end
	local model = template:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ParticleEmitter") or d:IsA("Sparkles") then
			d:Destroy()
		end
	end
	-- Face the camera (-Z), turned a little for a three-quarter view (as CatchReveal places it).
	model:PivotTo(CFrame.Angles(0, math.rad(-20), 0) * template:GetPivot().Rotation)
	model.Parent = view

	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local radius = size.Magnitude / 2
	-- fit the critter's bounding sphere in the narrower of the two directions (cards are tall and
	-- narrow, the detail picture is wide); 0.7 if the frame hasn't been laid out yet
	local box2 = parent:IsA("GuiObject") and parent.AbsoluteSize or Vector2.zero
	local aspect = if box2.X > 0 and box2.Y > 0 then box2.X / box2.Y else 0.7
	local halfV = math.rad(camera.FieldOfView / 2)
	local halfH = math.atan(math.tan(halfV) * aspect)
	local distance = radius / math.tan(math.min(halfV, halfH)) * 0.8
	local center = box.Position
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0, radius * 0.25, -distance), center)
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

function CritterIndex.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("CritterIndex") :: RemoteFunction
	local changed = remotes:WaitForChild("CritterIndexChanged") :: RemoteEvent

	-- The HUD button, under the Critters button.
	local hud = Instance.new("ScreenGui")
	hud.Name = "IndexHud"
	hud.ResetOnSpawn = false
	hud.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local open = button({
		Name = "Index",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.42, 62),
		Size = UDim2.fromOffset(120, 52),
		BackgroundColor3 = HUD_BLUE,
		Parent = hud,
	}, "📖 Index", 22)
	corner(open, 26)
	open:FindFirstChildOfClass("UIStroke").Color = Color3.new(1, 1, 1)

	-- The panel.
	local gui = Instance.new("ScreenGui")
	gui.Name = "CritterIndex"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = frame({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.9),
		BackgroundColor3 = PANEL,
		Parent = gui,
	})
	corner(panel, 12)
	stroke(panel, 4, OUTLINE, true)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.8
	aspect.Parent = panel
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(940, 522)
	limit.Parent = panel

	local titleBar = frame({
		Name = "TitleBar",
		Size = UDim2.fromScale(1, 0.14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = panel,
	})
	corner(titleBar, 12)
	gradient(titleBar, TITLE_TOP, TITLE_BOTTOM)
	-- square off the title bar's bottom corners
	local titleFill = frame({
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = titleBar,
	})
	gradient(titleFill, TITLE_TOP:Lerp(TITLE_BOTTOM, 0.5), TITLE_BOTTOM)
	text({
		Name = "Title",
		Position = UDim2.fromScale(0.025, 0.12),
		Size = UDim2.fromScale(0.6, 0.76),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Critter Index",
		ZIndex = 2,
		Parent = titleBar,
	}, 48, 3)

	local close = button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromScale(0.9, 0.9),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = CLOSE_RED,
		ZIndex = 2,
		Parent = titleBar,
	}, "X", 48)
	corner(close, 6)

	local body = frame({
		Name = "Body",
		Position = UDim2.fromScale(0.015, 0.17),
		Size = UDim2.fromScale(0.97, 0.8),
		BackgroundTransparency = 1,
		Parent = panel,
	})

	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Floors"
	tabs.Size = UDim2.fromScale(0.2, 0.84)
	tabs.BackgroundColor3 = WELL
	tabs.BorderSizePixel = 0
	tabs.ScrollBarThickness = 4
	tabs.CanvasSize = UDim2.new()
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tabs.ScrollingDirection = Enum.ScrollingDirection.Y
	tabs.Parent = body
	corner(tabs, 8)
	local tabList = Instance.new("UIListLayout")
	tabList.Padding = UDim.new(0, 6)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabList.Parent = tabs
	local tabPad = Instance.new("UIPadding")
	tabPad.PaddingTop = UDim.new(0, 6)
	tabPad.PaddingBottom = UDim.new(0, 6)
	tabPad.Parent = tabs

	local center = frame({
		Name = "Grid",
		Position = UDim2.fromScale(0.215, 0),
		Size = UDim2.fromScale(0.5, 0.84),
		BackgroundColor3 = WELL,
		Parent = body,
	})
	corner(center, 8)
	local cards = frame({
		Name = "Cards",
		Position = UDim2.fromScale(0.03, 0.04),
		Size = UDim2.fromScale(0.94, 0.72),
		BackgroundTransparency = 1,
		Parent = center,
	})
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromScale(0.31, 0.47)
	grid.CellPadding = UDim2.fromScale(0.035, 0.06)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.VerticalAlignment = Enum.VerticalAlignment.Center
	grid.Parent = cards

	local floorBar = frame({
		Name = "FloorProgress",
		Position = UDim2.fromScale(0.03, 0.8),
		Size = UDim2.fromScale(0.94, 0.16),
		BackgroundColor3 = Color3.fromRGB(12, 13, 20),
		Parent = center,
	})
	corner(floorBar, 6)
	local floorFill = frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BAR_FILL,
		Parent = floorBar,
	})
	corner(floorFill, 6)
	gradient(floorFill, BAR_FILL:Lerp(Color3.new(1, 1, 1), 0.3), BAR_FILL)
	local floorText = text({
		Name = "Count",
		Position = UDim2.fromScale(0, 0.08),
		Size = UDim2.fromScale(1, 0.84),
		Text = "",
		ZIndex = 2,
		Parent = floorBar,
	}, 34, 2)

	local totalBar = frame({
		Name = "Total",
		Position = UDim2.fromScale(0, 0.87),
		Size = UDim2.fromScale(0.715, 0.13),
		BackgroundColor3 = Color3.fromRGB(12, 13, 20),
		Parent = body,
	})
	corner(totalBar, 6)
	local totalText = text({
		Name = "Count",
		Position = UDim2.fromScale(0.02, 0.1),
		Size = UDim2.fromScale(0.96, 0.8),
		Text = "",
		Parent = totalBar,
	}, 36, 2)

	local detail = frame({
		Name = "Detail",
		Position = UDim2.fromScale(0.73, 0),
		Size = UDim2.fromScale(0.27, 0.6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = body,
	})
	corner(detail, 8)
	gradient(detail, Color3.fromRGB(120, 124, 140), Color3.fromRGB(58, 60, 74))
	stroke(detail, 2, OUTLINE, true)

	local rewards = frame({
		Name = "Rewards",
		Position = UDim2.fromScale(0.73, 0.63),
		Size = UDim2.fromScale(0.27, 0.37),
		BackgroundColor3 = REWARD_BG,
		Parent = body,
	})
	corner(rewards, 8)
	stroke(rewards, 3, Color3.fromRGB(60, 190, 90), true)
	text({
		Name = "Heading",
		Position = UDim2.fromScale(0.06, 0.04),
		Size = UDim2.fromScale(0.88, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Floor reward:",
		Parent = rewards,
	}, 22, 2)
	local rewardTile = frame({
		Name = "Tile",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.27),
		Size = UDim2.fromScale(0.6, 0.32),
		BackgroundColor3 = Color3.fromRGB(14, 40, 26),
		Parent = rewards,
	})
	corner(rewardTile, 6)
	stroke(rewardTile, 2, OUTLINE, true)
	local rewardText = text({
		Name = "Amount",
		Position = UDim2.fromScale(0.05, 0.1),
		Size = UDim2.fromScale(0.9, 0.8),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 225, 90),
		Parent = rewardTile,
	}, 30, 2)
	local claim, claimLabel = button({
		Name = "Claim",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.95),
		Size = UDim2.fromScale(0.86, 0.3),
		Parent = rewards,
	}, "", 30)
	corner(claim, 6)

	local playerGui = player:WaitForChild("PlayerGui")
	hud.Parent = playerGui
	gui.Parent = playerGui

	local state: any = nil
	local selectedLayer = 1
	local selectedCard = 1
	local busy = false
	local render

	local function send(...)
		if busy then
			return
		end
		busy = true
		local ok, result = pcall(remote.InvokeServer, remote, ...)
		busy = false
		if ok and result then
			state = result
			if result.message then
				Toast.show(result.message)
			end
			render()
		end
	end

	local function clear(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function currentFloor()
		if not state or not state.floors then
			return nil
		end
		for _, floor in state.floors do
			if floor.layer == selectedLayer then
				return floor
			end
		end
		return state.floors[1]
	end

	local function renderTabs()
		clear(tabs)
		for i, floor in state.floors do
			local art = FLOOR_ART[floor.layer] or FLOOR_ART[1]
			local tab = Instance.new("TextButton")
			tab.Name = "Floor" .. floor.layer
			tab.LayoutOrder = i
			-- a tile a little wider than tall (sized in pixels: a ScrollingFrame's canvas has no height
			-- for scale to work from)
			local width = math.max(tabs.AbsoluteSize.X - 12, 40)
			tab.Size = UDim2.new(1, -12, 0, width * 0.72)
			tab.AutoButtonColor = false
			tab.BackgroundColor3 = Color3.new(1, 1, 1)
			tab.BorderSizePixel = 0
			tab.Text = ""
			tab.ClipsDescendants = true
			tab.Parent = tabs
			corner(tab, 6)
			gradient(tab, art.sky, art.sky:Lerp(Color3.new(1, 1, 1), 0.35))
			local selected = floor.layer == selectedLayer
			stroke(tab, if selected then 3 else 2, if selected then Color3.new(1, 1, 1) else OUTLINE, true)
			-- placeholder art: two rounded hills
			for _, hill in { { 0.25, 0.62, 0.9 }, { 0.8, 0.7, 0.8 } } do
				local h = frame({
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(hill[1], hill[2]),
					Size = UDim2.fromScale(hill[3], 0.7),
					BackgroundColor3 = art.ground,
					Parent = tab,
				})
				corner(h, 999)
			end
			text({
				Name = "FloorName",
				Position = UDim2.fromScale(0.05, 0.05),
				Size = UDim2.fromScale(0.9, 0.36),
				TextWrapped = true,
				Text = floor.name,
				ZIndex = 2,
				Parent = tab,
			}, 26, 2)
			familyBadge(tab, floor.family, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0.44),
				Size = UDim2.fromScale(0.5, 0.2),
			})
			text({
				Name = "Count",
				Position = UDim2.fromScale(0.05, 0.72),
				Size = UDim2.fromScale(0.9, 0.22),
				Text = if floor.reached
					then string.format("%d/%d", floor.found, floor.total)
					else string.format("🔒 %d/%d", floor.found, floor.total),
				ZIndex = 2,
				Parent = tab,
			}, 24, 2)
			if not floor.reached then
				local shade = frame({
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(0, 0, 0),
					BackgroundTransparency = 0.55,
					ZIndex = 1,
					Parent = tab,
				})
				corner(shade, 6)
			end
			tab.Activated:Connect(function()
				if selectedLayer ~= floor.layer then
					selectedLayer = floor.layer
					selectedCard = 1
					render()
				end
			end)
		end
	end

	local function renderCards(floor)
		clear(cards)
		-- one row of tall cards for a floor of up to 3, two rows when it has more (4 across past 6)
		local count = #floor.species
		grid.CellSize = if count <= 3
			then UDim2.fromScale(0.31, 0.9)
			elseif count <= 6 then UDim2.fromScale(0.31, 0.47)
			else UDim2.fromScale(0.235, 0.47)
		grid.CellPadding = UDim2.fromScale(if count <= 6 then 0.035 else 0.02, 0.06)
		for i, critter in floor.species do
			local color = Species.rarityColor(critter.rarity)
			local card = Instance.new("TextButton")
			card.Name = "Card" .. i
			card.LayoutOrder = i
			card.AutoButtonColor = false
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.BorderSizePixel = 0
			card.Text = ""
			card.Parent = cards
			corner(card, 6)
			gradient(card, color:Lerp(Color3.new(1, 1, 1), 0.25), color:Lerp(Color3.new(0, 0, 0), 0.2), 60)
			local selected = i == selectedCard
			stroke(card, 3, if selected then Color3.new(1, 1, 1) else OUTLINE, true)
			critterPicture(card, critter.name or critter.shape, not critter.found)
			text({
				Name = "CardName",
				Position = UDim2.fromScale(0.04, 0.03),
				Size = UDim2.fromScale(0.92, 0.22),
				Text = critter.name or "???",
				ZIndex = 2,
				Parent = card,
			}, 26, 2)
			familyBadge(card, critter.family, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.96),
				Size = UDim2.fromScale(0.62, 0.13),
			})
			card.Activated:Connect(function()
				selectedCard = i
				render()
			end)
		end
	end

	local function renderDetail(floor)
		clear(detail)
		local critter = floor.species[selectedCard] or floor.species[1]
		if not critter then
			return
		end
		local pictureBox = frame({
			Name = "PictureBox",
			Position = UDim2.fromScale(0.1, 0.03),
			Size = UDim2.fromScale(0.8, 0.5),
			BackgroundTransparency = 1,
			Parent = detail,
		})
		critterPicture(pictureBox, critter.name or critter.shape, not critter.found)
		text({
			Name = "CritterName",
			Position = UDim2.fromScale(0.05, 0.53),
			Size = UDim2.fromScale(0.9, 0.14),
			Text = critter.name or "???",
			Parent = detail,
		}, 34, 2)
		text({
			Name = "Rarity",
			Position = UDim2.fromScale(0.05, 0.67),
			Size = UDim2.fromScale(0.9, 0.1),
			Text = critter.rarity .. (if critter.family then "  ·  " .. critter.family else ""),
			TextColor3 = Species.rarityColor(critter.rarity):Lerp(Color3.new(1, 1, 1), 0.2),
			Parent = detail,
		}, 28, 2)

		local stat
		if critter.found then
			local size = CritterRoll.SIZES[critter.bestSize]
			stat = string.format("Delivered %d · Biggest %s", critter.delivered or 0, if size then size.name else "?")
		elseif critter.comingSoon then
			stat = "Not in the sky yet"
		else
			stat = "Not found yet"
		end
		text({
			Name = "Stat",
			Position = UDim2.fromScale(0.05, 0.775),
			Size = UDim2.fromScale(0.9, 0.08),
			Text = stat,
			TextColor3 = if critter.found then Color3.fromRGB(150, 255, 140) else Color3.fromRGB(215, 215, 225),
			Parent = detail,
		}, 20, 1.5)

		-- Mutation stamps: one dot per mutation, lit once one of this species with it is delivered.
		local stamps = frame({
			Name = "Mutations",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.87),
			Size = UDim2.fromScale(0.86, 0.1),
			BackgroundTransparency = 1,
			Parent = detail,
		})
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.HorizontalAlignment = Enum.HorizontalAlignment.Center
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.Padding = UDim.new(0.04, 0)
		row.SortOrder = Enum.SortOrder.LayoutOrder
		row.Parent = stamps
		local have = {}
		for _, name in critter.mutations or {} do
			have[name] = true
		end
		for i, name in MUTATION_ORDER do
			local look = CritterRoll.MUTATIONS[name]
			local dot = frame({
				Name = name,
				LayoutOrder = i,
				Size = UDim2.fromScale(1, 1),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				BackgroundColor3 = if look then Color3.fromHex(look.callout) else Color3.fromRGB(245, 245, 250),
				BackgroundTransparency = if have[name] then 0 else 0.8,
				Parent = stamps,
			})
			corner(dot, 999)
			stroke(dot, 2, if have[name] then OUTLINE else Color3.fromRGB(90, 92, 110), true)
		end
	end

	local function renderReward(floor)
		rewardText.Text = Income.format(floor.reward.coins) .. " Coins"
		if floor.claimed then
			claimLabel.Text = "CLAIMED!"
			claim.BackgroundColor3 = CLAIM_DONE
		elseif floor.complete then
			claimLabel.Text = "CLAIM!"
			claim.BackgroundColor3 = CLAIM_READY
		else
			claimLabel.Text = string.format("Find all %d", floor.total)
			claim.BackgroundColor3 = CLAIM_LOCKED
		end
	end

	function render()
		if not state then
			return
		end
		if state.loading then
			clear(tabs)
			clear(cards)
			clear(detail)
			floorText.Text = "Loading..."
			totalText.Text = ""
			return
		end
		local floor = currentFloor()
		if not floor then
			return
		end
		selectedLayer = floor.layer
		if not floor.species[selectedCard] then
			selectedCard = 1
		end
		renderTabs()
		renderCards(floor)
		renderDetail(floor)
		renderReward(floor)
		floorFill.Size = UDim2.fromScale(if floor.total > 0 then floor.found / floor.total else 0, 1)
		floorText.Text = string.format("%s  %d/%d", floor.name, floor.found, floor.total)
		totalText.Text = string.format("📖 Unlocked: %d/%d", state.found, state.total)
	end

	tabs:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if gui.Enabled and state and not state.loading then
			renderTabs()
		end
	end)

	claim.Activated:Connect(function()
		local floor = currentFloor()
		if not floor then
			return
		end
		if floor.claimed then
			Toast.show("Already claimed")
		elseif not floor.complete then
			Toast.show(string.format("Find every %s critter first (%d/%d)", floor.name, floor.found, floor.total))
		else
			send("claim", floor.layer)
		end
	end)

	local function setOpen(value: boolean)
		gui.Enabled = value
		if value then
			send("get")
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
			send("get")
		end
	end)
end

return CritterIndex
