--[[
	CritterIndex: the "Index" tile in the menu dock and the critter index (collection book).

	Layout (left to right): floor tabs (one art tile per layer, with its found count), a grid of
	species cards for the chosen floor (frame = rarity colour, a 3D picture once found, a dark
	silhouette and ??? until then), and a detail pane for the chosen card above the floor's reward
	box. Under the grid: the floor's progress bar, then the total unlocked across every floor.

	The server decides everything (IndexService): this only shows what Remotes.CritterIndex sends,
	and refreshes when Remotes.CritterIndexChanged fires. The dock tile and the floor's tab show a red
	"!" while a complete floor's reward is waiting. Claiming a complete floor's reward goes
	through the same remote.

	Sizing: the panel keeps a 1.8:1 shape and shrinks to fit, so it fills a landscape phone and
	stays a card on desktop. Everything inside is sized by scale. Same cream look as the Critters
	menu (UiKit). The floor tiles are simple drawn hills until they get real art.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Income = require(ReplicatedStorage.Shared.Income)
local Species = require(ReplicatedStorage.Shared.Species)
local Toast = require(script.Parent.Toast)
local UiIcons = require(script.Parent.UiIcons)
local UiKit = require(script.Parent.UiKit)

local CritterIndex = {}

local FONT = Enum.Font.FredokaOne
local INK, SOFT = UiKit.INK, UiKit.SOFT
local WHITE = UiKit.WHITE
local LINE = UiKit.LINE
local WELL = UiKit.PILL
local THUMB_TOP, THUMB_BOTTOM = Color3.fromHex("E6F4FF"), Color3.fromHex("CFE9FB")
local REWARD_BG = Color3.fromHex("DDF5E6")
local MUTATION_ORDER = { "None", "Sunny", "Stormy", "Rainbow", "Galaxy" }
-- Floor tile art (placeholder): sky colour, ground colour.
local FLOOR_ART = {
	[1] = { sky = Color3.fromRGB(140, 215, 255), ground = Color3.fromRGB(110, 200, 90) },
	[2] = { sky = Color3.fromRGB(255, 196, 140), ground = Color3.fromRGB(196, 140, 95) },
	[3] = { sky = Color3.fromRGB(201, 184, 236), ground = Color3.fromRGB(242, 167, 198) },
	[4] = { sky = Color3.fromRGB(168, 146, 200), ground = Color3.fromRGB(88, 176, 158) },
}

local player = Players.LocalPlayer

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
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

-- Chunky text that scales to its box (up to maxSize px).
local function text(props: { [string]: any }, maxSize: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = INK
	for key, value in props do
		(l :: any)[key] = value
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize or 40
	limit.Parent = l
	return l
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
	UiKit.stroke(pill, 2, WHITE)
	text({
		Name = "Label",
		Position = UDim2.fromScale(0.08, 0.1),
		Size = UDim2.fromScale(0.84, 0.8),
		Text = look.label,
		TextColor3 = look.ink,
		ZIndex = 4,
		Parent = pill,
	}, 18)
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
		view.ImageTransparency = 0.5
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

-- Opens the Index (Professor Bramblewick does). Does nothing until start() has run.
CritterIndex.open = function() end

function CritterIndex.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("CritterIndex") :: RemoteFunction
	local changed = remotes:WaitForChild("CritterIndexChanged") :: RemoteEvent

	-- The menu tile that opens this, under Critters.
	local open = UiKit.dockKey("Index", "book", "blue", 2).button
	local setAlert = UiKit.alert(open)

	-- The panel.
	local gui = Instance.new("ScreenGui")
	gui.Name = "CritterIndex"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- The holder keeps the shape; the lip and the window sit inside it.
	local holder, panel = UiKit.plate({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.9),
		Parent = gui,
	}, 22)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.8
	aspect.Parent = holder
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(940, 522)
	limit.Parent = holder

	local titleBar = frame({
		Name = "TitleBar",
		Size = UDim2.fromScale(1, 0.16),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local chip = frame({
		Name = "Chip",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.02, 0.52),
		Size = UDim2.fromScale(0.66, 0.66),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = UiKit.BLUE,
		Parent = titleBar,
	})
	corner(chip, 12)
	local chipIcon = UiIcons.make("book", WHITE, UiKit.BLUE)
	chipIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	chipIcon.Position = UDim2.fromScale(0.5, 0.5)
	chipIcon.Size = UDim2.fromScale(0.68, 0.68)
	chipIcon.Parent = chip
	text({
		Name = "Title",
		Position = UDim2.fromScale(0.095, 0.18),
		Size = UDim2.fromScale(0.6, 0.68),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Critter Index",
		Parent = titleBar,
	}, 40)

	-- 46 px at every size, so it stays easy to hit on a phone.
	local close = UiKit.closeKey(46, titleBar).button
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.54, 0)

	local body = frame({
		Name = "Body",
		Position = UDim2.fromScale(0.02, 0.175),
		Size = UDim2.fromScale(0.96, 0.79),
		BackgroundTransparency = 1,
		Parent = panel,
	})

	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Floors"
	tabs.Size = UDim2.fromScale(0.2, 0.84)
	tabs.BackgroundColor3 = WELL
	tabs.BorderSizePixel = 0
	tabs.ScrollBarThickness = 4
	tabs.ScrollBarImageColor3 = SOFT
	tabs.CanvasSize = UDim2.new()
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tabs.ScrollingDirection = Enum.ScrollingDirection.Y
	tabs.Parent = body
	corner(tabs, 14)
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
	corner(center, 14)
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
		BackgroundColor3 = UiKit.TRACK,
		Parent = center,
	})
	corner(floorBar, 999)
	local floorFill = frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromHex("8EDDB0"), -- light, so the ink text on it reads
		Parent = floorBar,
	})
	corner(floorFill, 999)
	local floorText = text({
		Name = "Count",
		Position = UDim2.fromScale(0, 0.08),
		Size = UDim2.fromScale(1, 0.84),
		Text = "",
		ZIndex = 2,
		Parent = floorBar,
	}, 34)

	local totalBar = frame({
		Name = "Total",
		Position = UDim2.fromScale(0, 0.87),
		Size = UDim2.fromScale(0.715, 0.13),
		BackgroundColor3 = UiKit.TRACK,
		Parent = body,
	})
	corner(totalBar, 999)
	local totalText = text({
		Name = "Count",
		Position = UDim2.fromScale(0.02, 0.1),
		Size = UDim2.fromScale(0.96, 0.8),
		Text = "",
		Parent = totalBar,
	}, 36)

	local detail = frame({
		Name = "Detail",
		Position = UDim2.fromScale(0.73, 0),
		Size = UDim2.fromScale(0.27, 0.6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = body,
	})
	corner(detail, 14)
	UiKit.stroke(detail, 2, LINE)

	local rewards = frame({
		Name = "Rewards",
		Position = UDim2.fromScale(0.73, 0.63),
		Size = UDim2.fromScale(0.27, 0.37),
		BackgroundColor3 = REWARD_BG,
		Parent = body,
	})
	corner(rewards, 14)
	UiKit.stroke(rewards, 2, UiKit.GREEN)
	text({
		Name = "Heading",
		Position = UDim2.fromScale(0.06, 0.04),
		Size = UDim2.fromScale(0.88, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Floor reward:",
		Parent = rewards,
	}, 22)
	local rewardTile = frame({
		Name = "Tile",
		Position = UDim2.fromScale(0.06, 0.26),
		Size = UDim2.fromScale(0.88, 0.28),
		BackgroundTransparency = 1,
		Parent = rewards,
	})
	local rewardIcon = UiIcons.make("coin")
	rewardIcon.Size = UDim2.fromScale(1, 1)
	rewardIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rewardIcon.Parent = rewardTile
	local rewardText = text({
		Name = "Amount",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0.05),
		Size = UDim2.fromScale(0.74, 0.9),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = rewardTile,
	}, 30)
	-- Sized by scale (its spec size is only for its rounding), so it fits the box on any screen.
	local claimKey = UiKit.key({
		Name = "Claim",
		Width = 172,
		Height = 44,
		Palette = "locked",
		Label = "",
		LabelSize = 17,
		Radius = 14,
		Parent = rewards,
	})
	local claim = claimKey.button
	claim.AnchorPoint = Vector2.new(0.5, 1)
	claim.Position = UDim2.fromScale(0.5, 0.94)
	claim.Size = UDim2.fromScale(0.88, 0.33)
	-- On a phone the key is under 30 px high, so taps just over and under it count too.
	local claimPad = UiKit.make("TextButton", {
		Name = "ClaimPad",
		Text = "",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.05, 1.55),
		ZIndex = 5,
		Parent = claim,
	})

	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	local state: any = nil
	local selectedLayer = 1
	local selectedCard = 1
	local busy: string? = nil -- the action being sent
	local missed = false -- a refresh was asked for while busy
	local render

	local function rewardWaiting(floor): boolean
		return floor.complete and not floor.claimed
	end

	local function refreshAlert()
		local waiting = false
		for _, floor in state.floors or {} do
			waiting = waiting or rewardWaiting(floor)
		end
		setAlert(waiting)
	end

	local function send(action: string, ...)
		-- A press waits for a background refresh instead of getting lost.
		while busy == "get" and action ~= "get" do
			task.wait()
		end
		if busy then
			missed = missed or action == "get"
			return
		end
		busy = action
		local ok, result = pcall(remote.InvokeServer, remote, action, ...)
		busy = nil
		if ok and result then
			state = result
			if result.message then
				Toast.show(result.message)
			end
			refreshAlert()
			if gui.Enabled then
				render()
			end
		end
		if missed then
			missed = false
			send("get")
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
			corner(tab, 12)
			gradient(tab, art.sky, art.sky:Lerp(Color3.new(1, 1, 1), 0.35))
			local selected = floor.layer == selectedLayer
			UiKit.stroke(tab, if selected then 4 else 2, if selected then INK else LINE)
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
			}, 26)
			familyBadge(tab, floor.family, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0.44),
				Size = UDim2.fromScale(0.5, 0.2),
			})
			text({
				Name = "Count",
				Position = UDim2.fromScale(0.05, 0.72),
				Size = UDim2.fromScale(0.9, 0.22),
				Text = string.format(if floor.reached then "%d/%d" else "Locked %d/%d", floor.found, floor.total),
				ZIndex = 2,
				Parent = tab,
			}, 24)
			if not floor.reached then
				local shade = frame({
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = UiKit.CREAM,
					BackgroundTransparency = 0.45,
					ZIndex = 1,
					Parent = tab,
				})
				corner(shade, 12)
			end
			if rewardWaiting(floor) then
				-- The tab's name fills its top, so the "!" goes right of the family badge, or beside the
				-- count on a phone, where there's no room next to the badge.
				local narrow = width < 120
				UiKit.alert(tab, {
					Position = if narrow then UDim2.new(1, -14, 1, -14) else UDim2.new(1, -16, 0.54, 0),
					Size = if narrow then UDim2.fromOffset(20, 20) else UDim2.fromOffset(24, 24),
					Visible = true,
				})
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
			card.BackgroundColor3 = color
			card.BorderSizePixel = 0
			card.Text = ""
			card.Parent = cards
			corner(card, 12)
			if i == selectedCard then
				UiKit.stroke(card, 3, INK)
			end
			-- white card inside the rarity frame (thicker on top), sky behind the picture
			local inner = frame({
				Name = "Inner",
				Position = UDim2.new(0, 3, 0, 6),
				Size = UDim2.new(1, -6, 1, -9),
				BackgroundColor3 = WHITE,
				Parent = card,
			})
			corner(inner, 9)
			local thumb = frame({
				Name = "Thumb",
				Position = UDim2.new(0, 4, 0, 4),
				Size = UDim2.new(1, -8, 0.76, -4),
				BackgroundColor3 = WHITE,
				Parent = inner,
			})
			corner(thumb, 7)
			gradient(thumb, THUMB_TOP, THUMB_BOTTOM)
			critterPicture(thumb, critter.name or critter.shape, not critter.found)
			text({
				Name = "CardName",
				Position = UDim2.fromScale(0.05, 0.79),
				Size = UDim2.fromScale(0.9, 0.17),
				Text = critter.name or "???",
				TextColor3 = if critter.name then INK else SOFT,
				Parent = inner,
			}, 22)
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
			Position = UDim2.fromScale(0.04, 0.03),
			Size = UDim2.fromScale(0.92, 0.5),
			BackgroundColor3 = WHITE,
			Parent = detail,
		})
		corner(pictureBox, 10)
		gradient(pictureBox, THUMB_TOP, THUMB_BOTTOM)
		critterPicture(pictureBox, critter.name or critter.shape, not critter.found)
		text({
			Name = "CritterName",
			Position = UDim2.fromScale(0.05, 0.53),
			Size = UDim2.fromScale(0.9, 0.14),
			Text = critter.name or "???",
			Parent = detail,
		}, 34)
		text({
			Name = "Rarity",
			Position = UDim2.fromScale(0.05, 0.67),
			Size = UDim2.fromScale(0.9, 0.1),
			Text = critter.rarity .. (if critter.family then "  ·  " .. critter.family else ""),
			TextColor3 = Species.rarityColor(critter.rarity):Lerp(INK, 0.35),
			Parent = detail,
		}, 28)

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
			TextColor3 = if critter.found then UiKit.GREEN_DARK else SOFT,
			Parent = detail,
		}, 20)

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
				BackgroundColor3 = if look then Color3.fromHex(look.callout) else WHITE,
				BackgroundTransparency = if have[name] then 0 else 0.8,
				Parent = stamps,
			})
			corner(dot, 999)
			UiKit.stroke(dot, 2, if have[name] then INK else UiKit.SHADOW)
		end
	end

	local function renderReward(floor)
		rewardText.Text = Income.format(floor.reward.coins) .. " Coins"
		if floor.claimed then
			claimKey.setLabel("Claimed!")
			claimKey.setPalette("locked")
		elseif floor.complete then
			claimKey.setLabel("Claim!")
			claimKey.setPalette("yellow")
		else
			claimKey.setLabel(string.format("Find all %d", floor.total))
			claimKey.setPalette("locked")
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
		totalText.Text = string.format("Unlocked: %d/%d", state.found, state.total)
	end

	tabs:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if gui.Enabled and state and not state.loading then
			renderTabs()
		end
	end)

	claimPad.Activated:Connect(function()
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
	CritterIndex.open = function()
		setOpen(true)
	end
	UiKit.menu(gui, function()
		setOpen(false)
	end)
	open.Activated:Connect(function()
		setOpen(not gui.Enabled)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	changed.OnClientEvent:Connect(function()
		send("get")
	end)
	-- For the "!" before the Index is first opened (CritterIndexChanged fires once the save loads).
	task.spawn(send, "get")
end

return CritterIndex
