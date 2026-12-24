--[[
	CritterMenu: the "Critters" button and the critter inventory (design: art/ui, Claude Design
	canvas "Bounce To The Clouds – Critters inventory", 2026-12-14).

	A sortable grid of everything you own, a pen strip in the header showing the critters that
	earn, and a detail panel with a still 3D picture, a size view next to a 5-stud player, and
	the Put in pen / Take out of pen button. When the pen is full, Put in pen opens a swap picker
	that shows how each swap changes your income.

	- Equip best: fills the pen with your highest earners in one press. Grey when they're already in.
	  Next to the pen strip on desktop; at the right end of the sort bar on phone.
	- Sort: Income (default, highest first), Rarity, Size, Newest, Name; a toggle flips direction.
	  Ties sort by income, then pen critters first.
	- Filters: All, In pen, each family, each mutation (one at a time).
	- Stacks: identical species + size + mutation show as one card with xN and combine pips. A pen
	  critter always gets its own card.
	- Sell and Combine: in the detail panel; TradeDialog draws their panels over the window.
	- The dock tile shows a red "!" when Equip best would help or there are enough spares to combine,
	  until the menu has been opened (MenuAlerts).
	- Phone and tablet (screen under 600 px tall, or too narrow for the desktop layout): the detail
	  slides over the grid with a back arrow.
	  Desktop: the detail is docked on the right and always shows a critter.

	Everything is laid out in the design's own pixels on a canvas (844x390 phone, 1920x1080
	desktop) that a UIScale fits to the screen, so the spec board's numbers are used as they are.

	The server decides everything: Remotes.CritterPen ("list", "toggle", "swap", "best", "sell",
	"combine") answers with the whole state, and Remotes.CritterPenChanged asks the menu to refresh (a closed
	one too, for its "!").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local CritterTrade = require(ReplicatedStorage.Shared.CritterTrade)
local Income = require(ReplicatedStorage.Shared.Income)
local MenuAlerts = require(ReplicatedStorage.Shared.MenuAlerts)
local Species = require(ReplicatedStorage.Shared.Species)
local CritterView = require(script.Parent.CritterView)
local Toast = require(script.Parent.Toast)
local TradeDialog = require(script.Parent.TradeDialog)
local UiIcons = require(script.Parent.UiIcons)
local UiKit = require(script.Parent.UiKit)

local CritterMenu = {}

-- Colours (spec board, "Colours").
local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local CREAM = hex("FFFAEE")
local INK = hex("462D0A")
local SOFT = hex("8C7350")
local WHITE = hex("FFFFFF")
local WIN_STROKE = hex("EBDDBE")
local LINE = hex("EADCC0")
local WIN_SHADOW = hex("D9C49A")
local BTN_SHADOW = hex("E0CDA6")
local PILL = hex("F3E6CB")
local BRK_TEXT = hex("6B5230")
local EMPTY_RING = hex("C2AA7E")
local THUMB_TOP, THUMB_BOTTOM = hex("E6F4FF"), hex("CFE9FB")
local VIEW_TOP, VIEW_BOTTOM = hex("D7EEFF"), hex("F4FAFF")
local VIEW_LINE = hex("CFE6F7")
local GROUND = hex("C2DDF1")
local HINT_FILL, HINT_LINE, HINT_TEXT = hex("DFF1FF"), hex("A9D6F5"), hex("24577D")
local GREEN = hex("1F9D57")
local GREEN_DARK = hex("157443")
local PLUS_FILL, MINUS_FILL, MINUS_TEXT = hex("DDF5E6"), hex("FCE3DC"), hex("A8361C")
local SKELETON = hex("EFE3C8")
local PLAYER_SHAPE = hex("B9A27A")

-- Mutation badge colours (the name colour comes from CritterRoll.MUTATIONS[..].callout).
local MUTATION_BADGE = {
	Sunny = { bg = hex("FFD23F"), icon = INK },
	Stormy = { bg = hex("8FA3C9"), icon = INK },
	Rainbow = { bg = hex("FF7AC8"), icon = INK },
	Galaxy = { bg = hex("2B2160"), icon = hex("E6D8FF") },
}
local MUTATION_NAME = { Galaxy = hex("B98CFF") }

local FREDOKA = Font.fromEnum(Enum.Font.FredokaOne)
local function builder(weight: Enum.FontWeight): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", weight)
end
local SEMI = builder(Enum.FontWeight.SemiBold)
local BOLD = builder(Enum.FontWeight.Bold)
local EXTRA = builder(Enum.FontWeight.ExtraBold)

-- Studs tall for a "Big" critter; sizes scale from it (CritterRoll.SIZES): 1.8 .. 24.
local BASE_STUDS = 3
local PLAYER_STUDS = 5

-- The desktop layout is used down to this scale (1920x1080 is 1; a 1280x720 window is 0.67).
local SMALLEST_DESKTOP = 0.62

-- Every size in the spec board, phone and desktop.
local METRICS = {
	phone = {
		W = 844,
		H = 390,
		win = { x = 164, y = 44, w = 668, h = 340, r = 18, padV = 8, padH = 10, gap = 6 },
		hd = 48,
		hdGap = 10,
		title = 24,
		cnt = 15,
		cntPadV = 5,
		cntPadH = 10,
		penH = 48,
		penPad = { 2, 12, 2, 10 },
		penGap = 6,
		fence = 20,
		slot = 44,
		slotsW = 262, -- the most room the pen's slots get: bought slots make them all smaller
		ptot = 17,
		ptotCoin = 20,
		close = 48,
		best = { w = 124, h = 44, font = 15, icon = 16 },
		bar = 44,
		barGap = 6,
		sortW = 130,
		sortPad = { 12, 10 },
		sortIcon = 18,
		dirIcon = 20,
		chipPad = 14,
		chipGap = 6,
		chipIcon = 18,
		chipDot = 22,
		font = 15,
		menuW = 170,
		menuY = 0,
		menuRow = 44,
		menuPad = 2,
		leftGap = 8,
		cell = Vector2.new(116, 154),
		gridGap = Vector2.new(7, 10),
		gridPad = 8,
		cardTop = 6,
		cardR = 14,
		thumbH = 82,
		thumbM = 4,
		thumbR = 10,
		badge = 26,
		cntFont = 14,
		pre = 14,
		preH = 16,
		spn = 14,
		spnH = 17,
		txtM = 7,
		inc = 15,
		incH = 19,
		coin = 16,
		det = {
			slide = true,
			cols = { 196, 250, 172 },
			gap = 12,
			viewH = 264,
			model = 168,
			modelUp = 28,
			gndW = 130,
			gndH = 20,
			gndB = 52,
			name = 20,
			nameH = 22,
			infoGap = 5,
			tagH = 26,
			tag = 14,
			tagPad = 9,
			dot = 10,
			tagIcon = 16,
			fact = 14,
			factH = 17,
			factLabel = 70,
			earn = 24,
			earnCoin = 22,
			earnLabel = 14,
			brk = 14,
			brkH = 18,
			brkPad = { 2, 7 },
			brkGap = 4,
			sizeW = 172,
			sizeH = 140,
			sizeLabel = 14,
			sizeGround = 14,
			sizeTop = 30,
			main = 52,
			mainFont = 19,
			lockH = 44,
			lockFont = 14,
			sellW = 62,
			actGap = 8,
			hint = 14,
			hintIcon = 20,
			hintB = 10,
			back = 44,
		},
		swap = {
			insetX = 16,
			insetY = 14,
			r = 18,
			padV = 10,
			padH = 12,
			gap = 8,
			title = 20,
			sub = 14,
			por = 64,
			porR = 12,
			optGap = 10,
			optR = 14,
			pre = 14,
			spn = 15,
			diff = 15,
			best = 14,
			keepH = 44,
			keep = 15,
		},
		hint1 = { x = 140, y = 44, font = 14 },
		empty = { art = 110, p = 18, small = 14, w = 340 },
	},
	desktop = {
		W = 1920,
		H = 1080,
		win = { x = 200, y = 124, w = 1520, h = 900, r = 28, padV = 20, padH = 24, gap = 16 },
		hd = 72,
		hdGap = 18,
		title = 40,
		cnt = 22,
		cntPadV = 8,
		cntPadH = 16,
		penH = 72,
		penPad = { 4, 20, 4, 16 },
		penGap = 10,
		fence = 28,
		slot = 64,
		slotsW = 430,
		ptot = 28,
		ptotCoin = 32,
		close = 64,
		best = { w = 176, h = 60, font = 22, icon = 24 },
		bar = 52,
		barGap = 10,
		sortW = 184,
		sortPad = { 18, 16 },
		sortIcon = 22,
		dirIcon = 24,
		chipPad = 20,
		chipGap = 8,
		chipIcon = 22,
		chipDot = 28,
		font = 18,
		menuW = 220,
		menuY = 58,
		menuRow = 52,
		menuPad = 4,
		leftGap = 14,
		cell = Vector2.new(136, 208),
		gridGap = Vector2.new(12, 16),
		gridPad = 10,
		cardTop = 7,
		cardR = 16,
		thumbH = 118,
		thumbM = 5,
		thumbR = 12,
		badge = 32,
		cntFont = 16,
		pre = 15,
		preH = 18,
		spn = 16,
		spnH = 20,
		txtM = 9,
		inc = 17,
		incH = 22,
		coin = 19,
		det = {
			slide = false,
			width = 520,
			dock = 24,
			pad = 20,
			gap = 14,
			r = 22,
			viewH = 220,
			model = 200,
			modelUp = 0,
			gndW = 180,
			gndH = 24,
			gndB = 22,
			name = 30,
			nameH = 34,
			infoGap = 9,
			tagH = 34,
			tag = 17,
			tagPad = 13,
			dot = 12,
			tagIcon = 20,
			fact = 17,
			factH = 22,
			factLabel = 92,
			earn = 34,
			earnCoin = 30,
			earnLabel = 17,
			brk = 16,
			brkH = 22,
			brkPad = { 3, 10 },
			brkGap = 6,
			sizeW = 250,
			sizeH = 160,
			sizeLabel = 16,
			sizeGround = 16,
			sizeTop = 34,
			main = 60,
			mainFont = 24,
			lockH = 48,
			lockFont = 17,
			sellW = 64,
			actGap = 10,
			hint = 16,
			hintIcon = 24,
			hintB = 14,
			back = 0,
		},
		swap = {
			insetX = 220,
			insetY = 190,
			r = 26,
			padV = 24,
			padH = 28,
			gap = 20,
			title = 34,
			sub = 18,
			por = 140,
			porR = 18,
			optGap = 20,
			optR = 20,
			pre = 17,
			spn = 20,
			diff = 22,
			best = 16,
			keepH = 56,
			keep = 20,
		},
		hint1 = { x = 180, y = 60, font = 18 },
		empty = { art = 220, p = 30, small = 18, w = 620 },
	},
}

local SORTS = {
	{ key = "income", label = "Income" },
	{ key = "rarity", label = "Rarity" },
	{ key = "size", label = "Size" },
	{ key = "newest", label = "Newest" },
	{ key = "name", label = "Name" },
}
local FILTERS = {
	{ key = "all", label = "All" },
	{ key = "pen", label = "In pen" },
	{ key = "fam:Cloud", label = "Cloud", family = "Cloud" },
	{ key = "fam:Kite", label = "Kite", family = "Kite" },
	{ key = "mut:Sunny", label = "Sunny", mutation = "Sunny" },
	{ key = "mut:Stormy", label = "Stormy", mutation = "Stormy" },
	{ key = "mut:Rainbow", label = "Rainbow", mutation = "Rainbow" },
	{ key = "mut:Galaxy", label = "Galaxy", mutation = "Galaxy" },
}

local player = Players.LocalPlayer

---------------------------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------------------------

local function make(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if inst:IsA("Frame") or inst:IsA("ScrollingFrame") or inst:IsA("TextLabel") then
			inst.BackgroundTransparency = 1
		end
	end
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, px: number?)
	return make("UICorner", { CornerRadius = if px then UDim.new(0, px) else UDim.new(0.5, 0), Parent = parent })
end

local function stroke(parent: Instance, thickness: number, color: Color3): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function gradient(parent: Instance, top: Color3, bottom: Color3)
	make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90, Parent = parent })
end

local function padding(parent: Instance, top: number, right: number, bottom: number, left: number)
	make("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
		Parent = parent,
	})
end

local function list(parent: Instance, horizontal: boolean, gap: number, props: { [string]: any }?): UIListLayout
	local l = make("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		Parent = parent,
	})
	for key, value in props or {} do
		(l :: any)[key] = value
	end
	return l
end

local function text(props: { [string]: any }): TextLabel
	local l = make("TextLabel", {
		FontFace = BOLD,
		TextColor3 = INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	for key, value in props do
		if key ~= "Parent" then
			(l :: any)[key] = value
		end
	end
	l.Parent = props.Parent
	return l
end

local function icon(name: string, color: Color3?, size: number, props: { [string]: any }?): Frame
	local f = UiIcons.make(name, color)
	f.Size = UDim2.fromOffset(size, size)
	for key, value in props or {} do
		(f :: any)[key] = value
	end
	return f
end

-- A rounded pill whose width follows its content (icon and/or text).
local function pill(props: { [string]: any }, padH: number, gap: number): Frame
	local f = make("Frame", { AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0 })
	for key, value in props do
		(f :: any)[key] = value
	end
	corner(f)
	padding(f, 0, padH, 0, padH)
	list(f, true, gap)
	return f
end

local function button(props: { [string]: any }): TextButton
	local b = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1 })
	for key, value in props do
		(b :: any)[key] = value
	end
	return b
end

local function tween(
	inst: Instance,
	seconds: number,
	style: Enum.EasingStyle,
	dir: Enum.EasingDirection,
	goal: { [string]: any }
): Tween
	local t = TweenService:Create(inst, TweenInfo.new(seconds, style, dir), goal)
	t:Play()
	return t
end

-- Press feedback: scale to 0.95 while held, spring back on release (spec "Motion").
local function pressable(target: GuiButton, scaled: GuiObject)
	local scale = scaled:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = scaled })
	target.MouseButton1Down:Connect(function()
		tween(scale, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 0.95 })
	end)
	local function release()
		tween(scale, 0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
	end
	target.MouseButton1Up:Connect(release)
	target.MouseLeave:Connect(release)
end

-- The drawn coin next to a number ("+640/s"), in Fredoka.
local function coinAmount(
	parent: Instance,
	amount: string,
	size: number,
	coin: number,
	color: Color3?,
	order: number?
): Frame
	local f = make("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = order or 0,
		Parent = parent,
	})
	list(f, true, math.max(4, math.floor(coin / 4)))
	icon("coin", nil, coin, { LayoutOrder = 1, Parent = f })
	text({
		Name = "Amount",
		Text = amount,
		FontFace = FREDOKA,
		TextSize = size,
		TextColor3 = color or INK,
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = 2,
		Parent = f,
	})
	return f
end

---------------------------------------------------------------------------------------------
-- Data helpers
---------------------------------------------------------------------------------------------

type Critter = {
	id: number,
	species: string?,
	name: string?,
	size: number,
	mutation: string?,
	zone: string?,
	stray: boolean?,
	income: number?,
	bought: boolean?,
}

type Stack = { key: string, ids: { number }, rep: Critter, pen: boolean }

local function sizeName(c: Critter): string
	local s = CritterRoll.SIZES[c.size]
	return if s then s.name else "?"
end

local function sizeStuds(c: Critter): number
	local s = CritterRoll.SIZES[c.size]
	return BASE_STUDS * (if s then s.scale else 1)
end

local function speciesOf(c: Critter): string
	return c.species or "Puff"
end

-- "Giant Rainbow" (card line 1) and "Giant Rainbow Diamondback" (full name).
local function prefix(c: Critter): string
	return sizeName(c) .. (if c.mutation then " " .. c.mutation else "")
end
local function fullName(c: Critter): string
	return prefix(c) .. " " .. speciesOf(c)
end

local function kindKey(c: Critter): string
	return speciesOf(c) .. "|" .. c.size .. "|" .. (c.mutation or "None") .. (if c.bought then "|bought" else "")
end

local function incomeOf(c: Critter): number
	if type(c.income) == "number" then
		return c.income
	end
	return Income.perSecond({ species = speciesOf(c), size = c.size, mutation = c.mutation })
end

local function rarityOf(c: Critter): string
	local info = Species.get(speciesOf(c))
	return if info then info.rarity else "Common"
end

local function rarityRank(c: Critter): number
	local r = rarityOf(c)
	for i, entry in Species.RARITIES do
		if entry.name == r then
			return i
		end
	end
	return 1
end

local function familyOf(c: Critter): string
	local info = Species.get(speciesOf(c))
	return if info then info.family else "Cloud"
end

local function floorOf(c: Critter)
	local _, floor = Species.get(speciesOf(c))
	return floor
end

local function studsText(n: number): string
	return (string.format("%.1f", n):gsub("%.0$", ""))
end

-- Model boxes at scale 1, by species and yaw (measured once).
local extents: { [string]: Vector3 } = {}
local function extentOf(species: string, yaw: number): Vector3
	local key = species .. "|" .. yaw
	if not extents[key] then
		extents[key] = CritterView.extent(species, yaw)
	end
	return extents[key]
end

local function rate(n: number): string
	return "+" .. Income.format(n) .. "/s"
end

local function times(n: number): string
	return "×" .. Income.format(n)
end

local function origin(c: Critter): string
	if c.bought then
		return "The Shop"
	end
	if c.zone then
		return (if c.stray then "Stray from the " else "Caught in the ") .. c.zone
	end
	return if c.stray then "Stray" else "Unknown"
end

---------------------------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------------------------

function CritterMenu.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("CritterPen") :: RemoteFunction
	local changed = remotes:WaitForChild("CritterPenChanged") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	-- The menu tile that opens this, first in the dock.
	local open = UiKit.dockKey("Critters", "paw", "green", 1).button
	local setAlert = UiKit.alert(open)
	local seen: { [string]: boolean } = {} -- the "!" reasons the player has opened the menu to

	local gui = make("ScreenGui", {
		Name = "CritterMenu",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 5,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui.Parent = playerGui

	-- Client state. data is the server's last answer.
	local st = {
		data = { loading = true } :: any,
		sort = "income",
		dir = "desc",
		filter = "all",
		sel = nil :: number?, -- selected critter id
		detailOpen = false, -- phone: detail slid over the grid
		sortOpen = false,
		swapFor = nil :: number?, -- critter id waiting for a pen slot
		lastPen = {} :: { [number]: boolean },
		-- the sell or combine panel: mode "sell", "combine" or "result", for critters like `like`
		trade = nil :: { mode: string, like: Critter, id: number, result: any? }?,
	}

	local ui: any = nil -- the built screen (rebuilt when phone/desktop changes)
	local M: any = nil
	local device: string? = nil
	local busy = false
	local charging = false -- a combine is shaking: its panel stays as it is
	local missed = false -- the server asked for a refresh while busy
	local render: () -> ()

	-- Thumbnails are cached by stack key so a re-render doesn't rebuild every ViewportFrame.
	local thumbCache: { [string]: ViewportFrame } = {}
	local slotCache: { [string]: ViewportFrame } = {}

	local function cachedPicture(cache: { [string]: ViewportFrame }, key: string, c: Critter, opts: any?): ViewportFrame
		local view = cache[key]
		if not view then
			view = CritterView.picture(speciesOf(c), c.mutation, opts)
			cache[key] = view
		end
		return view
	end

	local function releaseCached(cache: { [string]: ViewportFrame })
		for _, view in cache do
			view.Parent = nil
		end
	end

	-- Shows or clears the tile's "!". Whatever there is to do while the menu is open counts as seen.
	local function refreshAlert()
		if st.data.loading then
			return
		end
		local owned = {}
		for _, c in st.data.critters do
			table.insert(
				owned,
				{ id = c.id, species = speciesOf(c), size = c.size, mutation = c.mutation, bought = c.bought }
			)
		end
		local actions = MenuAlerts.critterActions(owned, st.data.pen)
		if gui.Enabled then
			seen = actions
		end
		local new
		new, seen = MenuAlerts.unseen(actions, seen)
		setAlert(new)
	end

	local function send(action: string, ...: any)
		if busy then
			missed = missed or action == "list"
			return
		end
		busy = true
		local ok, state = pcall(remote.InvokeServer, remote, action, ...)
		busy = false
		if ok and state then
			if state.message then
				Toast.show(state.message)
			end
			st.data = state
			refreshAlert()
			if gui.Enabled then
				render()
			end
		end
		if missed then
			missed = false
			send("list")
		end
	end

	-------------------------------------------------------------------------------------
	-- Derived data
	-------------------------------------------------------------------------------------

	local function derive()
		local data = st.data
		local byId: { [number]: Critter } = {}
		local pen: { number } = {}
		local inPen: { [number]: boolean } = {}
		if data.loading then
			return {
				byId = byId,
				pen = pen,
				inPen = inPen,
				stacks = {},
				kinds = {},
				visible = {},
				cap = 4,
				total = 0,
				loading = true,
			}
		end
		for _, c in data.critters do
			byId[c.id] = c
		end
		for _, id in data.pen do
			if id ~= 0 and byId[id] then
				table.insert(pen, id)
				inPen[id] = true
			end
		end
		local stacks: { Stack } = {}
		local byKey: { [string]: Stack } = {}
		for _, c in data.critters do
			if inPen[c.id] then
				table.insert(stacks, { key = "p" .. c.id, ids = { c.id }, rep = c, pen = true })
			else
				local key = kindKey(c)
				local s = byKey[key]
				if not s then
					s = { key = key, ids = {}, rep = c, pen = false }
					byKey[key] = s
					table.insert(stacks, s)
				end
				table.insert(s.ids, c.id)
			end
		end
		-- How many of each kind they own, pen included: what a combine can use.
		local kinds: { [string]: number } = {}
		for _, c in data.critters do
			local kind = kindKey(c)
			kinds[kind] = (kinds[kind] or 0) + 1
		end
		local f = st.filter
		local visible = {}
		for _, s in stacks do
			local c = s.rep
			local keep = true
			if f == "pen" then
				keep = s.pen
			elseif string.sub(f, 1, 4) == "fam:" then
				keep = familyOf(c) == string.sub(f, 5)
			elseif string.sub(f, 1, 4) == "mut:" then
				keep = c.mutation == string.sub(f, 5)
			end
			if keep then
				table.insert(visible, s)
			end
		end
		local function newest(s: Stack): number
			local n = 0
			for _, id in s.ids do
				n = math.max(n, id)
			end
			return n
		end
		local keyOf = {
			income = function(_s: Stack)
				return 0
			end,
			rarity = function(s: Stack)
				return rarityRank(s.rep)
			end,
			size = function(s: Stack)
				return s.rep.size
			end,
			newest = newest,
		}
		local sign = if st.dir == "asc" then 1 else -1
		table.sort(visible, function(a, b)
			local r
			if st.sort == "name" then
				local na, nb = speciesOf(a.rep), speciesOf(b.rep)
				r = if na < nb then -1 elseif na > nb then 1 else a.rep.size - b.rep.size
			else
				r = keyOf[st.sort](a) - keyOf[st.sort](b)
				if r == 0 then
					r = incomeOf(a.rep) - incomeOf(b.rep)
				end
				if r == 0 then
					r = (if a.pen then 1 else 0) - (if b.pen then 1 else 0)
				end
			end
			if r == 0 then
				return newest(a) > newest(b)
			end
			return r * sign < 0
		end)
		local total = 0
		for _, id in pen do
			total += incomeOf(byId[id])
		end
		return {
			byId = byId,
			pen = pen,
			inPen = inPen,
			stacks = stacks,
			kinds = kinds,
			visible = visible,
			cap = data.slots or 4,
			total = total * Config.Economy.GlobalMultiplier * (tonumber(player:GetAttribute("CoinMultiplier")) or 1),
			loading = false,
		}
	end

	local function stackOf(d: any, id: number?): Stack?
		if not id then
			return nil
		end
		for _, s in d.stacks do
			if table.find(s.ids, id) then
				return s
			end
		end
		return nil
	end

	-------------------------------------------------------------------------------------
	-- Building the static frame
	-------------------------------------------------------------------------------------

	local function build(which: string)
		if ui then
			releaseCached(thumbCache)
			releaseCached(slotCache)
			ui.canvas:Destroy()
		end
		device = which
		M = METRICS[which]
		local m = M
		ui = {}

		local canvas = make("Frame", {
			Name = "Canvas",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(m.W, m.H),
			Parent = gui,
		})
		ui.canvas = canvas
		ui.fit = make("UIScale", { Parent = canvas })

		-- The window: a holder (for the open/close scale) with a hard shadow and the panel.
		local holder = make("Frame", {
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(m.win.x + m.win.w / 2, m.win.y + m.win.h / 2),
			Size = UDim2.fromOffset(m.win.w, m.win.h),
			Parent = canvas,
		})
		ui.winScale = make("UIScale", { Parent = holder })
		local shadow = make("Frame", {
			Name = "Shadow",
			Position = UDim2.fromOffset(0, 5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0,
			BackgroundColor3 = WIN_SHADOW,
			Parent = holder,
		})
		corner(shadow, m.win.r)
		local win = make("Frame", {
			Name = "Panel",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0,
			BackgroundColor3 = CREAM,
			ZIndex = 2,
			Parent = holder,
		})
		corner(win, m.win.r)
		stroke(win, 3, WIN_STROKE)
		ui.win = win
		-- Inner area after the 3 px stroke and padding.
		local innerW = m.win.w - 6 - m.win.padH * 2
		local innerH = m.win.h - 6 - m.win.padV * 2
		local inner = make("Frame", {
			Name = "Inner",
			Position = UDim2.fromOffset(3 + m.win.padH, 3 + m.win.padV),
			Size = UDim2.fromOffset(innerW, innerH),
			Parent = win,
		})

		-- Header: title + count on the left; pen strip + close on the right.
		local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, m.hd), Parent = inner })
		local leftHd = make("Frame", { Size = UDim2.fromScale(0.5, 1), Parent = header })
		list(leftHd, true, m.hdGap)
		text({
			Name = "Title",
			Text = "Critters",
			FontFace = FREDOKA,
			TextSize = m.title,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			LayoutOrder = 1,
			Parent = leftHd,
		})
		local cnt = pill({
			Name = "Count",
			BackgroundColor3 = PILL,
			Size = UDim2.fromOffset(0, m.cnt + m.cntPadV * 2),
			LayoutOrder = 2,
			Parent = leftHd,
		}, m.cntPadH, 0)
		ui.count = text({
			Text = "",
			FontFace = FREDOKA,
			TextSize = m.cnt,
			TextColor3 = SOFT,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			Parent = cnt,
		})

		local rightHd = make("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.75, 1),
			Parent = header,
		})
		list(rightHd, true, m.hdGap, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
		local best = UiKit.key({
			Name = "EquipBest",
			Width = m.best.w,
			Height = m.best.h,
			Palette = "locked",
			Icon = "sparkle",
			IconSize = m.best.icon,
			Label = "Equip best",
			LabelSize = m.best.font,
			LayoutOrder = 0,
			Parent = rightHd, -- the phone's header is full: build moves it to the bar below
		})
		best.button.Activated:Connect(function()
			st.swapFor = nil
			st.sortOpen = false
			send("best")
		end)
		ui.best = best
		local penPill = make("Frame", {
			Name = "Pen",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, m.penH),
			BackgroundTransparency = 0,
			BackgroundColor3 = PILL,
			LayoutOrder = 1,
			Parent = rightHd,
		})
		corner(penPill)
		padding(penPill, m.penPad[1], m.penPad[2], m.penPad[3], m.penPad[4])
		list(penPill, true, m.penGap)
		icon("fence", SOFT, m.fence, { LayoutOrder = 0, Parent = penPill })
		ui.slots = make("Frame", {
			Name = "Slots",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, m.slot),
			LayoutOrder = 1,
			Parent = penPill,
		})
		list(ui.slots, true, m.penGap)
		ui.penTotalHolder = make(
			"Frame",
			{ AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, Parent = penPill }
		)
		padding(ui.penTotalHolder, 0, 0, 0, if which == "phone" then 4 else 8)
		list(ui.penTotalHolder, true, 0)
		ui.penTotal = coinAmount(ui.penTotalHolder, "", m.ptot, m.ptotCoin)
		ui.penTotalScale = make("UIScale", { Parent = ui.penTotal })

		local close = button({
			Name = "Close",
			Size = UDim2.fromOffset(m.close, m.close),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			LayoutOrder = 2,
			Parent = rightHd,
		})
		corner(close)
		stroke(close, 3, LINE)
		icon(
			"close",
			INK,
			m.close * 0.5,
			{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = close }
		)
		ui.close = close

		-- Body: everything under the header.
		local bodyY = m.hd + m.win.gap
		local body = make("Frame", {
			Name = "Body",
			Position = UDim2.fromOffset(0, bodyY),
			Size = UDim2.fromOffset(innerW, innerH - bodyY),
			Parent = inner,
		})
		ui.body = body
		local bodyW, bodyH = innerW, innerH - bodyY
		local leftW = if m.det.slide then bodyW else bodyW - m.det.width - m.det.dock
		local left = make("Frame", { Name = "Left", Size = UDim2.fromOffset(leftW, bodyH), Parent = body })
		ui.left = left

		-- Sort and filter bar.
		local bar = make("Frame", { Name = "Bar", Size = UDim2.new(1, 0, 0, m.bar), ZIndex = 5, Parent = left })
		local sortBtn = button({
			Name = "Sort",
			Size = UDim2.fromOffset(m.sortW, m.bar),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			Parent = bar,
		})
		corner(sortBtn)
		stroke(sortBtn, 2, LINE)
		padding(sortBtn, 0, m.sortPad[2], 0, m.sortPad[1])
		list(sortBtn, true, if which == "phone" then 6 else 8)
		icon("sort", INK, m.sortIcon, { LayoutOrder = 1, Parent = sortBtn })
		ui.sortLabel = text({
			Text = "Income",
			FontFace = BOLD,
			TextSize = m.font,
			Size = UDim2.new(1, -(m.sortIcon * 2 + (if which == "phone" then 12 else 16)), 1, 0),
			LayoutOrder = 2,
			Parent = sortBtn,
		})
		icon("chevronDown", INK, m.sortIcon, { LayoutOrder = 3, Parent = sortBtn })
		ui.sortBtn = sortBtn

		local dir = button({
			Name = "Direction",
			Position = UDim2.fromOffset(m.sortW + m.barGap, 0),
			Size = UDim2.fromOffset(m.bar, m.bar),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			Parent = bar,
		})
		corner(dir)
		stroke(dir, 2, LINE)
		ui.dirArrow = icon(
			"arrowDown",
			INK,
			m.dirIcon,
			{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = dir }
		)
		ui.dir = dir

		local chipsX = m.sortW + m.barGap * 2 + m.bar
		local chipsEnd = 0 -- room kept at the bar's right end
		if which == "phone" then
			best.button.AnchorPoint = Vector2.new(1, 0)
			best.button.Position = UDim2.new(1, -3, 0, 0)
			best.button.Parent = bar
			chipsEnd = m.best.w + m.barGap + 6
		end
		local chips = make("ScrollingFrame", {
			Name = "Chips",
			Position = UDim2.fromOffset(chipsX, -2),
			Size = UDim2.new(1, -chipsX - chipsEnd, 0, m.bar + 4),
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			CanvasSize = UDim2.new(),
			ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
			Parent = bar,
		})
		padding(chips, 2, 2, 2, 2)
		list(chips, true, m.chipGap)
		ui.chips = chips
		-- A cream fade over the chips' right edge while more chips are hidden there, so the row
		-- reads as one that scrolls sideways.
		local fade = make("Frame", {
			Name = "ChipFade",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -chipsEnd, 0, 0),
			Size = UDim2.new(0, m.bar, 1, 0),
			BackgroundTransparency = 0,
			BackgroundColor3 = CREAM,
			ZIndex = 6,
			Parent = bar,
		})
		make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.7, 0),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = fade,
		})
		local function updateFade()
			local hidden = chips.AbsoluteCanvasSize.X - chips.AbsoluteWindowSize.X - chips.CanvasPosition.X
			fade.Visible = hidden > 4
		end
		chips:GetPropertyChangedSignal("CanvasPosition"):Connect(updateFade)
		chips:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updateFade)
		chips:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateFade)

		-- Sort menu (opens over its button on phone, under it on desktop).
		local menu = make("Frame", {
			Name = "SortMenu",
			Position = UDim2.fromOffset(0, m.menuY),
			Size = UDim2.fromOffset(m.menuW, m.menuRow * #SORTS + m.menuPad * 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			Visible = false,
			ZIndex = 20,
			Parent = left,
		})
		corner(menu, 16)
		stroke(menu, 2, LINE)
		padding(menu, m.menuPad, m.menuPad, m.menuPad, m.menuPad)
		list(menu, false, 0)
		ui.menu = menu
		ui.menuOpts = {}
		for i, s in SORTS do
			local opt = button({
				Name = s.key,
				Size = UDim2.new(1, 0, 0, m.menuRow),
				BackgroundColor3 = PILL,
				LayoutOrder = i,
				ZIndex = 21,
				Parent = menu,
			})
			corner(opt, 12)
			text({
				Text = s.label,
				FontFace = BOLD,
				TextSize = m.font,
				Position = UDim2.fromOffset(if which == "phone" then 14 else 18, 0),
				Size = UDim2.new(1, -20, 1, 0),
				ZIndex = 22,
				Parent = opt,
			})
			opt.Activated:Connect(function()
				st.sort = s.key
				st.dir = if s.key == "name" then "asc" else "desc"
				st.sortOpen = false
				render()
			end)
			ui.menuOpts[s.key] = opt
		end
		-- A full-size catcher under the menu closes it when you tap elsewhere.
		ui.menuCatcher =
			button({ Name = "MenuCatcher", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 19, Parent = left })
		ui.menuCatcher.Activated:Connect(function()
			st.sortOpen = false
			render()
		end)

		-- Grid.
		local gridY = m.bar + m.leftGap
		local grid = make("ScrollingFrame", {
			Name = "Grid",
			Position = UDim2.fromOffset(0, gridY),
			Size = UDim2.new(1, 0, 1, -gridY),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = if which == "phone" then 6 else 8,
			ScrollBarImageColor3 = WIN_SHADOW,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = left,
		})
		padding(grid, m.gridPad, m.gridPad, m.gridPad, m.gridPad)
		make("UIGridLayout", {
			CellSize = UDim2.fromOffset(m.cell.X, m.cell.Y),
			CellPadding = UDim2.fromOffset(m.gridGap.X, m.gridGap.Y),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = grid,
		})
		ui.grid = grid
		ui.gridNote =
			make("Frame", { Name = "Note", Position = grid.Position, Size = grid.Size, Visible = false, Parent = left })

		-- Detail panel.
		local det
		if m.det.slide then
			det = make("Frame", {
				Name = "Detail",
				Position = UDim2.fromScale(1.04, 0),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 0,
				BackgroundColor3 = CREAM,
				ZIndex = 30,
				Visible = false,
				Parent = body,
			})
		else
			det = make("Frame", {
				Name = "Detail",
				Position = UDim2.fromOffset(leftW + m.det.dock, 0),
				Size = UDim2.fromOffset(m.det.width, bodyH),
				BackgroundTransparency = 0,
				BackgroundColor3 = WHITE,
				Parent = body,
			})
			corner(det, m.det.r)
			stroke(det, 2, LINE)
		end
		ui.det = det
		ui.detW = if m.det.slide then bodyW else m.det.width
		ui.detH = bodyH

		-- Swap picker layer (filled in when used).
		ui.swapLayer =
			make("Frame", { Name = "Swap", Size = UDim2.fromScale(1, 1), ZIndex = 50, Visible = false, Parent = win })
		-- Sell and combine panels, the same way.
		ui.tradeLayer =
			make("Frame", { Name = "Trade", Size = UDim2.fromScale(1, 1), ZIndex = 51, Visible = false, Parent = win })

		-- Wiring.
		close.Activated:Connect(function()
			CritterMenu.setOpen(false)
		end)
		sortBtn.Activated:Connect(function()
			st.sortOpen = not st.sortOpen
			render()
		end)
		dir.Activated:Connect(function()
			st.dir = if st.dir == "desc" then "asc" else "desc"
			st.sortOpen = false
			render()
		end)
		grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if ui and ui.fillThumbs then
				ui.fillThumbs()
			end
		end)
		ui.detailKey = nil
	end

	local function fitCanvas()
		if not ui then
			return
		end
		local camera = workspace.CurrentCamera
		local size = camera and camera.ViewportSize or Vector2.new(M.W, M.H)
		ui.fit.Scale = math.min(size.X / M.W, size.Y / M.H)
	end

	local function deviceFor(): string
		local camera = workspace.CurrentCamera
		local size = camera and camera.ViewportSize or Vector2.new(1920, 1080)
		-- A tablet is tall enough for the desktop layout but too narrow: its keys came out 28 px high.
		local desktop = METRICS.desktop
		local small = math.min(size.X / desktop.W, size.Y / desktop.H) < SMALLEST_DESKTOP
		return if size.Y < 600 or small then "phone" else "desktop"
	end

	-------------------------------------------------------------------------------------
	-- Rendering the parts
	-------------------------------------------------------------------------------------

	local function clearChildren(parent: Instance, keep: { [string]: boolean }?)
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") and not (keep and keep[child.Name]) then
				child:Destroy()
			end
		end
	end

	local function select(id: number)
		st.sel = id
		st.detailOpen = true
		st.sortOpen = false
		render()
	end

	local function renderHeader(d: any)
		local m = M
		ui.count.Text = if d.loading
			then "…/" .. tostring(Config.Save.MaxCritters)
			else string.format("%d/%d", st.data.owned or 0, st.data.max or Config.Save.MaxCritters)
		releaseCached(slotCache)
		clearChildren(ui.slots)
		local selStack = stackOf(d, st.sel)
		-- Four slots at full size; more of them share the strip.
		local gap = if d.cap > 4 then math.min(m.penGap, 5) else m.penGap
		local slotSize = math.min(m.slot, math.floor((m.slotsW - gap * (d.cap - 1)) / d.cap))
		local layout = ui.slots:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout.Padding = UDim.new(0, gap)
		end
		for i = 1, d.cap do
			local id = d.pen[i]
			local c = id and d.byId[id]
			local slot
			if d.loading then
				slot = make("Frame", {
					Size = UDim2.fromOffset(slotSize, slotSize),
					BackgroundTransparency = 0,
					BackgroundColor3 = hex("E9DCC0"),
					LayoutOrder = i,
					Parent = ui.slots,
				})
				corner(slot)
			elseif c then
				slot = button({
					Name = "Slot" .. i,
					Size = UDim2.fromOffset(slotSize, slotSize),
					BackgroundTransparency = 0,
					BackgroundColor3 = WHITE,
					LayoutOrder = i,
					Parent = ui.slots,
				})
				corner(slot)
				gradient(slot, THUMB_TOP, THUMB_BOTTOM)
				local on = selStack ~= nil and selStack.key == "p" .. id
				stroke(slot, 3, if on then INK else GREEN)
				local view = cachedPicture(slotCache, "slot" .. id, c, { fill = 0.8 })
				view.Parent = slot
				slot.Activated:Connect(function()
					select(id)
				end)
				if not st.lastPen[id] then
					local pop = make("UIScale", { Scale = 0.4, Parent = slot })
					tween(pop, 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
				end
			else
				slot = make("Frame", {
					Name = "Empty" .. i,
					Size = UDim2.fromOffset(slotSize, slotSize),
					BackgroundTransparency = 0,
					BackgroundColor3 = CREAM,
					LayoutOrder = i,
					Parent = ui.slots,
				})
				corner(slot)
				stroke(slot, 2.5, EMPTY_RING)
				icon(
					"plus",
					hex("B49C72"),
					slotSize * 0.5,
					{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = slot }
				)
			end
		end
		-- Green while a press would raise the pen's income.
		local canImprove = false
		if not d.loading then
			local owned = {}
			for id, c in d.byId do
				table.insert(owned, { id = id, species = speciesOf(c), size = c.size, mutation = c.mutation })
			end
			local _, changed = Income.bestPen(owned, st.data.pen)
			canImprove = changed
		end
		ui.best.setPalette(if canImprove then "green" else "locked")
		local amount = ui.penTotal:FindFirstChild("Amount") :: TextLabel
		local newText = if d.loading then "…" else rate(d.total)
		if amount.Text ~= newText and amount.Text ~= "" and not d.loading then
			ui.penTotalScale.Scale = 1.1
			tween(ui.penTotalScale, 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = 1 })
		end
		amount.Text = newText
		if not d.loading then
			local now = {}
			for _, id in d.pen do
				now[id] = true
			end
			st.lastPen = now
		end
	end

	local function renderBar()
		local m = M
		for _, s in SORTS do
			if s.key == st.sort then
				ui.sortLabel.Text = s.label
			end
			ui.menuOpts[s.key].BackgroundTransparency = if s.key == st.sort then 0 else 1
		end
		if st.sortOpen and not ui.menu.Visible then
			ui.menu.Position = UDim2.fromOffset(0, m.menuY - 6)
			tween(
				ui.menu,
				0.16,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out,
				{ Position = UDim2.fromOffset(0, m.menuY) }
			)
		end
		ui.menu.Visible = st.sortOpen
		ui.menuCatcher.Visible = st.sortOpen
		local target = if st.dir == "asc" then 180 else 0
		if ui.dirArrow.Rotation ~= target then
			tween(ui.dirArrow, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Rotation = target })
		end

		clearChildren(ui.chips)
		for i, f in FILTERS do
			local on = st.filter == f.key
			local chip = button({
				Name = f.key,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, m.bar),
				BackgroundTransparency = 0,
				BackgroundColor3 = if on then INK else WHITE,
				LayoutOrder = i,
				Parent = ui.chips,
			})
			corner(chip)
			stroke(chip, 2, if on then INK else LINE)
			padding(chip, 0, m.chipPad, 0, m.chipPad)
			list(chip, true, if device == "phone" then 6 else 8)
			if f.family then
				icon(
					UiIcons.forName(f.family) or "cloud",
					if on then CREAM else INK,
					m.chipIcon,
					{ LayoutOrder = 1, Parent = chip }
				)
			elseif f.mutation then
				local look = MUTATION_BADGE[f.mutation]
				local mb = make("Frame", {
					Size = UDim2.fromOffset(m.chipDot, m.chipDot),
					BackgroundTransparency = 0,
					BackgroundColor3 = look.bg,
					LayoutOrder = 1,
					Parent = chip,
				})
				corner(mb)
				stroke(mb, 2, WHITE)
				icon(
					UiIcons.forName(f.mutation) or "sparkle",
					look.icon,
					m.chipDot * 0.7,
					{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = mb }
				)
			end
			text({
				Text = f.label,
				FontFace = BOLD,
				TextSize = m.font,
				TextColor3 = if on then CREAM else INK,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				LayoutOrder = 2,
				Parent = chip,
			})
			chip.Activated:Connect(function()
				st.filter = f.key
				st.sortOpen = false
				render()
			end)
		end
	end

	local function badge(parent: Instance, size: number, bg: Color3, props: { [string]: any }): Frame
		local b = make(
			"Frame",
			{ Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0, BackgroundColor3 = bg, ZIndex = 6 }
		)
		for key, value in props do
			(b :: any)[key] = value
		end
		corner(b)
		stroke(b, 2, WHITE)
		b.Parent = parent
		return b
	end

	local function makeCard(s: Stack, order: number, selected: boolean, same: number): Frame
		local m = M
		local c = s.rep
		local n = #s.ids
		local cell = make("Frame", { Name = "Card_" .. s.key, LayoutOrder = order })
		cell:SetAttribute("Key", s.key)

		-- Rings outside the card: pen = 3 cream gap + 4 green; selected = 3 ink (+ hard shadow).
		local function ringFrame(grow: number, color: Color3, z: number, dy: number?)
			local f = make("Frame", {
				Position = UDim2.fromOffset(-grow, -grow + (dy or 0)),
				Size = UDim2.new(1, grow * 2, 1, grow * 2),
				BackgroundTransparency = 0,
				BackgroundColor3 = color,
				ZIndex = z,
				Parent = cell,
			})
			corner(f, m.cardR + grow)
			return f
		end
		local lift = if selected then -3 else 0
		local holder = make("Frame", {
			Name = "Lift",
			Position = UDim2.fromOffset(0, lift),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Parent = cell,
		})
		if selected then
			local outer = if s.pen then 10 else 3
			ringFrame(outer, INK, 1, lift + 6)
			ringFrame(outer, INK, 1, lift)
		end
		if s.pen then
			local green = ringFrame(7, GREEN, 2, lift)
			green.Name = "PenRing"
			ringFrame(3, CREAM, 3, lift)
		end

		local card = make("Frame", {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0,
			BackgroundColor3 = Species.rarityColor(rarityOf(c)),
			ZIndex = 4,
			Parent = holder,
		})
		corner(card, m.cardR)
		local inner = make("Frame", {
			Name = "Inner",
			Position = UDim2.fromOffset(2, m.cardTop),
			Size = UDim2.new(1, -4, 1, -m.cardTop - 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ZIndex = 5,
			Parent = card,
		})
		corner(inner, 11)

		local thumb = make("Frame", {
			Name = "Thumb",
			Position = UDim2.fromOffset(m.thumbM, m.thumbM),
			Size = UDim2.new(1, -m.thumbM * 2, 0, m.thumbH),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ZIndex = 5,
			Parent = inner,
		})
		corner(thumb, m.thumbR)
		gradient(thumb, THUMB_TOP, THUMB_BOTTOM)
		make("Frame", {
			Name = "Art",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(m.thumbH, m.thumbH),
			ZIndex = 5,
			Parent = thumb,
		})

		if s.pen then
			local b = badge(thumb, m.badge, GREEN, { Position = UDim2.fromOffset(3, 3) })
			icon(
				"fence",
				WHITE,
				m.badge * 0.66,
				{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7, Parent = b }
			)
		end
		local look = c.mutation and MUTATION_BADGE[c.mutation]
		if look then
			local b =
				badge(thumb, m.badge, look.bg, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 3) })
			icon(
				UiIcons.forName(c.mutation) or "sparkle",
				look.icon,
				m.badge * 0.66,
				{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7, Parent = b }
			)
		end
		if n > 1 then
			local cnt = pill({
				Name = "Stack",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -3, 1, -3),
				Size = UDim2.fromOffset(0, m.cntFont + 6),
				BackgroundColor3 = INK,
				ZIndex = 6,
				Parent = thumb,
			}, if device == "phone" then 7 else 9, 0)
			text({
				Text = "×" .. n,
				FontFace = FREDOKA,
				TextSize = m.cntFont,
				TextColor3 = CREAM,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				ZIndex = 7,
				Parent = cnt,
			})
		end
		-- Combine pips: how many of this kind there are towards one combine, green when enough.
		local need = Config.Trade.CombineCount
		if same > 1 and not c.bought and CritterTrade.chance(c.size) then
			local pips = make("Frame", {
				Name = "Pips",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 6, 1, -6),
				Size = UDim2.fromOffset(need * 7 + (need - 1) * 3, 7),
				ZIndex = 6,
				Parent = thumb,
			})
			list(pips, true, 3)
			local pipColor = if same >= need then GREEN else SOFT
			for i = 1, need do
				local pip = make("Frame", {
					Size = UDim2.fromOffset(7, 7),
					BackgroundTransparency = 0,
					BackgroundColor3 = if i <= same then pipColor else WHITE,
					LayoutOrder = i,
					ZIndex = 6,
					Parent = pips,
				})
				corner(pip)
				stroke(pip, 1.5, pipColor)
			end
		end

		local y = m.thumbM + m.thumbH + (if device == "phone" then 4 else 5)
		text({
			Name = "Pre",
			Text = prefix(c),
			FontFace = SEMI,
			TextSize = m.pre,
			TextColor3 = SOFT,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(m.txtM, y),
			Size = UDim2.new(1, -m.txtM * 2, 0, m.preH),
			ZIndex = 5,
			Parent = inner,
		})
		text({
			Name = "Species",
			Text = speciesOf(c),
			FontFace = EXTRA,
			TextSize = m.spn,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(m.txtM, y + m.preH),
			Size = UDim2.new(1, -m.txtM * 2, 0, m.spnH),
			ZIndex = 5,
			Parent = inner,
		})
		local inc = coinAmount(inner, rate(incomeOf(c)), m.inc, m.coin)
		inc.Position = UDim2.fromOffset(m.txtM, y + m.preH + m.spnH + (if device == "phone" then 1 else 2))
		inc.ZIndex = 5
		for _, d in inc:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 5
			end
		end

		local hit = button({ Name = "Hit", Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = cell })
		pressable(hit, holder)
		hit.Activated:Connect(function()
			select(c.id)
		end)
		return cell
	end

	-- Puts 3D pictures in the cards that are on screen (and a row either side).
	local function fillThumbs()
		if not ui then
			return
		end
		local grid = ui.grid
		local top = grid.AbsolutePosition.Y - grid.AbsoluteSize.Y
		local bottom = grid.AbsolutePosition.Y + grid.AbsoluteSize.Y * 2
		for _, cell in grid:GetChildren() do
			if not cell:IsA("Frame") then
				continue
			end
			local art = cell:FindFirstChild("Art", true)
			if not art or art:FindFirstChildOfClass("ViewportFrame") then
				continue
			end
			local y = cell.AbsolutePosition.Y
			if y + cell.AbsoluteSize.Y >= top and y <= bottom then
				local key = cell:GetAttribute("Key")
				local d = ui.derived
				local stack
				for _, s in d.visible do
					if s.key == key then
						stack = s
					end
				end
				if stack then
					local view = cachedPicture(thumbCache, key, stack.rep, { fill = 0.92 })
					view.ZIndex = 5
					view.Parent = art
				end
			end
		end
	end

	local function renderGrid(d: any)
		local m = M
		releaseCached(thumbCache)
		clearChildren(ui.grid)
		clearChildren(ui.gridNote)
		ui.gridNote.Visible = false
		ui.grid.Visible = true
		if d.loading then
			for i = 1, 10 do
				local sk = make(
					"Frame",
					{ LayoutOrder = i, BackgroundTransparency = 0, BackgroundColor3 = SKELETON, Parent = ui.grid }
				)
				corner(sk, m.cardR)
			end
			ui.gridNote.Visible = true
			local ld = pill({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(0, m.font + 18),
				BackgroundColor3 = WHITE,
				ZIndex = 3,
				Parent = ui.gridNote,
			}, 16, 8)
			stroke(ld, 2, LINE)
			text({
				Text = "Loading critters…",
				FontFace = BOLD,
				TextSize = m.font,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				ZIndex = 3,
				Parent = ld,
			})
			return
		end
		if #d.stacks == 0 or #d.visible == 0 then
			ui.grid.Visible = false
			ui.gridNote.Visible = true
			local box = make("Frame", { Size = UDim2.fromScale(1, 1), Parent = ui.gridNote })
			list(box, false, if device == "phone" then 6 else 14, {
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			})
			local empty = #d.stacks == 0
			if empty then
				local art = make("Frame", {
					Size = UDim2.fromOffset(m.empty.art, m.empty.art),
					BackgroundTransparency = 0,
					BackgroundColor3 = WHITE,
					LayoutOrder = 1,
					Parent = box,
				})
				corner(art)
				gradient(art, THUMB_TOP, THUMB_BOTTOM)
				local view = CritterView.picture("Puff", nil, { fill = 0.84 })
				view.Parent = art
			end
			text({
				Text = if empty
					then "Catch a critter and bring it home to your nest"
					else "No critters match this filter",
				FontFace = FREDOKA,
				TextSize = m.empty.p,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromOffset(m.empty.w, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 2,
				Parent = box,
			})
			text({
				Text = if empty
					then "Critters you catch on the sky islands show up here."
					else "Tap All to see everyone.",
				FontFace = SEMI,
				TextSize = m.empty.small,
				TextColor3 = SOFT,
				TextXAlignment = Enum.TextXAlignment.Center,
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 3,
				Parent = box,
			})
			return
		end
		local selStack = stackOf(d, st.sel)
		for i, s in d.visible do
			local cell = makeCard(s, i, selStack ~= nil and selStack.key == s.key, d.kinds[kindKey(s.rep)])
			cell.Parent = ui.grid
		end
		-- First-time hint: one critter, nothing in the pen yet.
		if #st.data.critters == 1 and #d.pen == 0 and not (st.detailOpen and M.det.slide) then
			local h = M.hint1
			local hint = make("Frame", {
				Position = UDim2.fromOffset(h.x, h.y),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 0,
				BackgroundColor3 = HINT_FILL,
				ZIndex = 8,
				Parent = ui.gridNote,
			})
			ui.gridNote.Visible = true
			corner(hint, 14)
			stroke(hint, 2, HINT_LINE)
			padding(hint, 8, 12, 8, 12)
			list(hint, true, 6)
			icon("chevronLeft", HINT_TEXT, 20, { LayoutOrder = 1, ZIndex = 9, Parent = hint })
			text({
				Text = "Tap your " .. speciesOf(st.data.critters[1]) .. ", then Put in pen",
				FontFace = BOLD,
				TextSize = h.font,
				TextColor3 = HINT_TEXT,
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
				ZIndex = 9,
				Parent = hint,
			})
		end
		task.defer(fillThumbs)
	end

	-------------------------------------------------------------------------------------
	-- Detail panel
	-------------------------------------------------------------------------------------

	local function sizeView(parent: Instance, c: Critter, w: number, h: number, order: number)
		local dm = M.det
		local box = make("Frame", {
			Name = "SizeView",
			Size = UDim2.fromOffset(w, h),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ClipsDescendants = true,
			LayoutOrder = order,
			Parent = parent,
		})
		corner(box, if device == "phone" then 14 else 16)
		stroke(box, 2, VIEW_LINE)
		gradient(box, hex("EAF6FF"), WHITE)
		-- The critter's real box at this size (a Ribboneel is long and low), so it stands on the
		-- ground next to the 5-stud player at true scale.
		local scale = sizeStuds(c) / BASE_STUDS
		local yaw = -30
		local ext = extentOf(speciesOf(c), yaw) * scale
		text({
			Text = sizeName(c) .. " · " .. studsText(sizeStuds(c)) .. " studs",
			FontFace = EXTRA,
			TextSize = dm.sizeLabel,
			Position = UDim2.fromOffset(if device == "phone" then 8 else 10, if device == "phone" then 6 else 8),
			AutomaticSize = Enum.AutomaticSize.XY,
			ZIndex = 3,
			Parent = box,
		})
		make("Frame", {
			Name = "Ground",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -dm.sizeGround),
			Size = UDim2.new(1, 0, 0, 3),
			BackgroundTransparency = 0,
			BackgroundColor3 = SOFT,
			Parent = box,
		})
		-- studs to px: the taller of the player and the critter fills the usable height, and the
		-- critter's width fits beside the player.
		local usable = h - dm.sizeGround - dm.sizeTop
		local pps = usable / math.max(PLAYER_STUDS, ext.Y)
		-- 14 left margin + player + 8 gap + critter + 8 right margin must fit the box's width
		pps = math.min(pps, (w - 30) / (PLAYER_STUDS * 24 / 50 + ext.X))
		local ph = PLAYER_STUDS * pps
		local pw = ph * 24 / 50
		local groundY = h - dm.sizeGround - 3
		local p = make("Frame", {
			Name = "Player",
			Position = UDim2.fromOffset(14, groundY - ph),
			Size = UDim2.fromOffset(pw, ph),
			Parent = box,
		})
		-- Blocky avatar in a 24x50 box (design's silhouette).
		for _, r in
			{
				{ 7, 0, 10, 10 },
				{ 5, 11, 14, 17 },
				{ 0, 11, 4.2, 17 },
				{ 19.8, 11, 4.2, 17 },
				{ 5, 29, 6.6, 21 },
				{ 12.4, 29, 6.6, 21 },
			}
		do
			local part = make("Frame", {
				Position = UDim2.fromScale(r[1] / 24, r[2] / 50),
				Size = UDim2.fromScale(r[3] / 24, r[4] / 50),
				BackgroundTransparency = 0,
				BackgroundColor3 = PLAYER_SHAPE,
				Parent = p,
			})
			corner(part, 2)
		end
		local cw, chh = ext.X * pps, ext.Y * pps
		local holder = make("Frame", {
			Name = "Critter",
			Position = UDim2.fromOffset(14 + pw + 8, groundY - chh),
			Size = UDim2.fromOffset(cw, chh),
			Parent = box,
		})
		local view = CritterView.picture(speciesOf(c), c.mutation, { yaw = yaw, exact = true })
		view.Parent = holder
	end

	local function tag(parent: Instance, label: string, order: number, dotColor: Color3?, iconName: string?): Frame
		local dm = M.det
		local t = pill(
			{ Size = UDim2.fromOffset(0, dm.tagH), BackgroundColor3 = WHITE, LayoutOrder = order, Parent = parent },
			dm.tagPad,
			if device == "phone" then 5 else 7
		)
		stroke(t, 2, dotColor or LINE)
		if dotColor then
			local dot = make("Frame", {
				Size = UDim2.fromOffset(dm.dot, dm.dot),
				BackgroundTransparency = 0,
				BackgroundColor3 = dotColor,
				LayoutOrder = 1,
				Parent = t,
			})
			corner(dot)
		elseif iconName then
			icon(iconName, INK, dm.tagIcon, { LayoutOrder = 1, Parent = t })
		end
		text({
			Text = label,
			FontFace = BOLD,
			TextSize = dm.tag,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			LayoutOrder = 2,
			Parent = t,
		})
		return t
	end

	local function mainAction(d: any, s: Stack)
		local c = s.rep
		if s.pen then
			send("toggle", c.id)
		elseif #d.pen < d.cap then
			-- the first copy in the stack that isn't in the pen (stacks hold only un-penned ones)
			st.sel = c.id
			send("toggle", c.id)
		else
			st.swapFor = c.id
			render()
		end
	end

	local function renderDetail(d: any)
		local dm = M.det
		local det = ui.det
		local s = if not d.loading then stackOf(d, st.sel) else nil
		if not s and not dm.slide and not d.loading and #d.visible > 0 then
			s = d.visible[1]
			st.sel = s.rep.id
		end
		local same = if s then d.kinds[kindKey(s.rep)] else 0
		local key = if s
			then s.key .. "|" .. s.rep.id .. "|" .. s.rep.size .. "|" .. same .. "|" .. #s.ids .. "|" .. (if s.pen
				then "p"
				else "") .. "|" .. tostring(#d.pen) .. "/" .. tostring(d.cap)
			else nil

		-- Phone: slide in or out.
		if dm.slide then
			local want = st.detailOpen and s ~= nil
			if want and not det.Visible then
				det.Visible = true
				det.Position = UDim2.fromScale(1.04, 0)
				tween(det, 0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, { Position = UDim2.fromScale(0, 0) })
			elseif not want and det.Visible then
				local t = tween(
					det,
					0.2,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					{ Position = UDim2.fromScale(1.04, 0) }
				)
				t.Completed:Connect(function()
					if not (st.detailOpen and stackOf(derive(), st.sel)) then
						det.Visible = false
					end
				end)
			end
		end
		if key == ui.detailKey then
			return
		end
		ui.detailKey = key
		clearChildren(det)
		if not s then
			return
		end
		local c = s.rep
		local n = #s.ids
		local inc = incomeOf(c)

		-- Model view.
		-- A still picture (Connor, 2026-12-14: spinning the 3D model felt laggy).
		local view = make("Frame", {
			Name = "View",
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ClipsDescendants = true,
		})
		corner(view, if device == "phone" then 16 else 18)
		stroke(view, 2, VIEW_LINE)
		gradient(view, VIEW_TOP, VIEW_BOTTOM)
		make("Frame", {
			Name = "Ground",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -dm.gndB),
			Size = UDim2.fromOffset(dm.gndW, dm.gndH),
			BackgroundTransparency = 0,
			BackgroundColor3 = GROUND,
			Parent = view,
		})
		corner(view:FindFirstChild("Ground") :: Instance)
		local modelBox = make("Frame", {
			Name = "ModelBox",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -dm.modelUp),
			Size = UDim2.fromOffset(dm.model, dm.model),
			Parent = view,
		})
		local big = CritterView.picture(speciesOf(c), c.mutation, { yaw = -30, fill = 0.9 })
		big.Parent = modelBox

		-- Info column.
		local info = make("Frame", { Name = "Info", AutomaticSize = Enum.AutomaticSize.Y })
		list(info, false, dm.infoGap)
		local look = c.mutation and CritterRoll.MUTATIONS[c.mutation]
		local nameColor = if c.mutation
			then (MUTATION_NAME[c.mutation] or (look and Color3.fromHex(look.callout)) or INK)
			else INK
		local name = text({
			Name = "Name",
			Text = fullName(c),
			FontFace = FREDOKA,
			TextSize = dm.name,
			LineHeight = dm.nameH / dm.name,
			TextColor3 = nameColor,
			TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 1,
			Parent = info,
		})
		if c.mutation then
			make("UIStroke", { Thickness = 2, Color = INK, Parent = name })
		end
		local tags = make("Frame", {
			Name = "Tags",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			Parent = info,
		})
		list(tags, true, if device == "phone" then 5 else 8, { Wraps = true })
		tag(tags, rarityOf(c), 1, Species.rarityColor(rarityOf(c)))
		tag(tags, familyOf(c), 2, nil, UiIcons.forName(familyOf(c)))
		if n > 1 then
			tag(tags, "Owned ×" .. n, 3)
		end
		local facts = make("Frame", {
			Name = "Facts",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 3,
			Parent = info,
		})
		list(facts, false, if device == "phone" then 1 else 4)
		local floor = floorOf(c)
		local factRows = {
			{ "Size", sizeName(c) .. " · " .. studsText(sizeStuds(c)) .. " studs" },
			{ "Mutation", c.mutation or "None" },
			{ "Home", if floor then floor.name else "?" },
		}
		-- critters given in Studio have no zone: leave the row out rather than say "Unknown"
		if c.zone or c.stray or c.bought then
			table.insert(factRows, { "From", origin(c) })
		end
		for i, row in factRows do
			local r = make("Frame", { Size = UDim2.new(1, 0, 0, dm.factH), LayoutOrder = i, Parent = facts })
			text({
				Text = row[1],
				FontFace = SEMI,
				TextSize = dm.fact,
				TextColor3 = SOFT,
				Size = UDim2.new(0, dm.factLabel, 1, 0),
				Parent = r,
			})
			text({
				Text = row[2],
				FontFace = BOLD,
				TextSize = dm.fact,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(dm.factLabel, 0),
				Size = UDim2.new(1, -dm.factLabel, 1, 0),
				Parent = r,
			})
		end
		local earn = make("Frame", {
			Name = "Earn",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 4,
			Parent = info,
		})
		list(earn, true, if device == "phone" then 5 else 8, { Wraps = true })
		coinAmount(earn, rate(inc), dm.earn, dm.earnCoin, if s.pen then INK else SOFT, 1)
		text({
			Text = if s.pen then "in your pen" else "in the pen",
			FontFace = BOLD,
			TextSize = dm.earnLabel,
			TextColor3 = SOFT,
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 2,
			Parent = earn,
		})
		if not s.pen then
			text({
				Text = "Earns nothing outside the pen",
				FontFace = SEMI,
				TextSize = dm.earnLabel,
				TextColor3 = SOFT,
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 5,
				Parent = info,
			})
		end
		local brk = make("Frame", {
			Name = "Breakdown",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 6,
			Parent = info,
		})
		list(brk, true, dm.brkGap, { Wraps = true })
		local econ = Config.Economy
		local chipsText = {
			(if floor then floor.name else "Floor 1") .. " " .. times(
				Income.floorBase(if floor then floor.layer else 1)
			),
			rarityOf(c) .. " " .. times(econ.Rarity[rarityOf(c)] or 1),
			sizeName(c) .. " " .. times(econ.Size[c.size] or 1),
		}
		if c.mutation then
			table.insert(chipsText, c.mutation .. " " .. times(econ.Mutation[c.mutation] or 1))
		end
		for i, t in chipsText do
			local chip = make("Frame", {
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 0,
				BackgroundColor3 = PILL,
				LayoutOrder = i,
				Parent = brk,
			})
			corner(chip, 8)
			padding(chip, dm.brkPad[1], dm.brkPad[2], dm.brkPad[1], dm.brkPad[2])
			text({
				Text = t,
				FontFace = BOLD,
				TextSize = dm.brk,
				TextColor3 = BRK_TEXT,
				Size = UDim2.fromOffset(0, dm.brkH),
				AutomaticSize = Enum.AutomaticSize.X,
				Parent = chip,
			})
		end

		-- Actions: size view, main button, Sell and Combine.
		local function buttons(parent: Instance, w: number, order: number)
			local btns = make("Frame", {
				Name = "Buttons",
				Size = UDim2.fromOffset(w, dm.main + dm.actGap + dm.lockH + 4),
				LayoutOrder = order,
				Parent = parent,
			})
			local main = button({
				Name = "Main",
				Size = UDim2.new(1, 0, 0, dm.main),
				BackgroundTransparency = 0,
				BackgroundColor3 = if s.pen then WHITE else GREEN,
				Parent = btns,
			})
			corner(main, 14)
			local shadowColor = if s.pen then BTN_SHADOW else GREEN_DARK
			make("Frame", {
				Name = "Shadow",
				Position = UDim2.fromOffset(0, 4),
				Size = UDim2.new(1, 0, 0, dm.main),
				BackgroundTransparency = 0,
				BackgroundColor3 = shadowColor,
				ZIndex = 0,
				Parent = btns,
			})
			corner(btns:FindFirstChild("Shadow") :: Instance, 14)
			main.ZIndex = 2
			if s.pen then
				stroke(main, 3, LINE)
			end
			text({
				Text = if s.pen then "Take out of pen" else "Put in pen",
				FontFace = FREDOKA,
				TextSize = dm.mainFont,
				TextColor3 = if s.pen then INK else WHITE,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 3,
				Parent = main,
			})
			main.MouseButton1Down:Connect(function()
				main.Position = UDim2.fromOffset(0, 3)
			end)
			main.MouseButton1Up:Connect(function()
				main.Position = UDim2.fromOffset(0, 0)
			end)
			main.MouseLeave:Connect(function()
				main.Position = UDim2.fromOffset(0, 0)
			end)
			main.Activated:Connect(function()
				mainAction(d, s)
			end)
			local row = make("Frame", {
				Position = UDim2.fromOffset(0, dm.main + dm.actGap + 4),
				Size = UDim2.new(1, 0, 0, dm.lockH),
				Parent = btns,
			})
			list(row, true, if device == "phone" then 8 else 10)
			-- Sell and Combine. Grey ones still answer a tap, with the reason.
			local gap = if device == "phone" then 8 else 10
			local function small(name: string, label: string, width: number, order2: number, palette: string)
				local key = UiKit.key({
					Name = name,
					Width = width,
					Height = dm.lockH,
					Palette = palette,
					Label = label,
					LabelSize = dm.lockFont,
					Radius = 14,
					LayoutOrder = order2,
					Parent = row,
				})
				return key.button
			end
			local sell = small("Sell", "Sell", dm.sellW, 1, if s.pen or c.bought then "locked" else "yellow")
			sell.Activated:Connect(function()
				if c.bought then
					Toast.show("Critters from the Shop can't be sold")
				elseif s.pen then
					Toast.show("Take it out of your pen first")
				else
					st.trade = { mode = "sell", like = c, id = c.id }
					render()
				end
			end)
			local need = Config.Trade.CombineCount
			local biggest = CritterTrade.chance(c.size) == nil
			local ready = not biggest and not c.bought and same >= need
			local combine = small(
				"Combine",
				if c.bought
					then "Shop critter"
					elseif biggest then "Max size"
					else string.format("Combine %d/%d", math.min(same, need), need),
				w - dm.sellW - gap,
				2,
				if ready then "blue" else "locked"
			)
			combine.Activated:Connect(function()
				if c.bought then
					Toast.show("Critters from the Shop can't be combined")
				elseif biggest then
					Toast.show("It's already the biggest size")
				elseif not ready then
					Toast.show(string.format("You need %d with the same size and mutation", need))
				else
					st.trade = { mode = "combine", like = c, id = c.id }
					render()
				end
			end)
		end

		if dm.slide then
			-- Three columns: model 196, info 250, size view + actions 172.
			local cols = dm.cols
			view.Size = UDim2.fromOffset(cols[1], dm.viewH)
			view.Parent = det
			local back = button({
				Name = "Back",
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(dm.back, dm.back),
				BackgroundTransparency = 0,
				BackgroundColor3 = WHITE,
				ZIndex = 5,
				Parent = view,
			})
			corner(back)
			stroke(back, 3, LINE)
			icon(
				"chevronLeft",
				INK,
				22,
				{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6, Parent = back }
			)
			back.Activated:Connect(function()
				st.detailOpen = false
				render()
			end)
			info.Position = UDim2.fromOffset(cols[1] + dm.gap, 0)
			info.Size = UDim2.fromOffset(cols[2], 0)
			info.Parent = det
			local act = make("Frame", {
				Name = "Actions",
				Position = UDim2.fromOffset(cols[1] + cols[2] + dm.gap * 2, 0),
				Size = UDim2.fromOffset(cols[3], dm.viewH),
				Parent = det,
			})
			list(act, false, dm.actGap)
			sizeView(act, c, dm.sizeW, dm.sizeH, 1)
			buttons(act, cols[3], 2)
		else
			local inner = make("Frame", {
				Name = "Inner",
				Position = UDim2.fromOffset(dm.pad, dm.pad),
				Size = UDim2.new(1, -dm.pad * 2, 1, -dm.pad * 2),
				Parent = det,
			})
			list(inner, false, dm.gap)
			view.Size = UDim2.new(1, 0, 0, dm.viewH)
			view.LayoutOrder = 1
			view.Parent = inner
			info.Size = UDim2.fromScale(1, 0)
			info.LayoutOrder = 2
			info.Parent = inner
			local act = make(
				"Frame",
				{ Name = "Actions", Size = UDim2.new(1, 0, 0, dm.sizeH), LayoutOrder = 3, Parent = inner }
			)
			list(act, true, 16, { VerticalAlignment = Enum.VerticalAlignment.Bottom })
			sizeView(act, c, dm.sizeW, dm.sizeH, 1)
			local w = ui.detW - dm.pad * 2 - dm.sizeW - 16
			buttons(act, w, 2)
			-- content fade on change (spec: 0.18 s)
			det.BackgroundTransparency = 0
		end
	end

	-------------------------------------------------------------------------------------
	-- Swap picker
	-------------------------------------------------------------------------------------

	local function renderSwap(d: any)
		local layer = ui.swapLayer
		local incoming = st.swapFor and d.byId[st.swapFor]
		if not incoming or #d.pen < d.cap then
			st.swapFor = nil
			if layer.Visible then
				clearChildren(layer)
				layer.Visible = false
			end
			return
		end
		if layer.Visible and layer:GetAttribute("For") == incoming.id then
			return
		end
		clearChildren(layer)
		layer.Visible = true
		layer:SetAttribute("For", incoming.id)
		local sm = M.swap
		local scrim = button({
			Name = "Scrim",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BackgroundColor3 = INK,
			ZIndex = 50,
			Parent = layer,
		})
		corner(scrim, M.win.r)
		tween(scrim, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0.6 })
		scrim.Activated:Connect(function()
			st.swapFor = nil
			render()
		end)
		-- Bought pen slots need room: the panel widens for them, and past that the row scrolls.
		local count = #d.pen
		local minCol = if device == "phone" then 92 else 136
		local wanted = count * minCol + (count - 1) * sm.optGap + 2 * (sm.padH + 3)
		local insetX = math.clamp(math.floor((M.win.w - wanted) / 2), 16, sm.insetX)
		local rowW = M.win.w - 2 * (insetX + sm.padH + 3)
		local colW = math.max(minCol, (rowW - (count - 1) * sm.optGap) / count)
		local panel = make("Frame", {
			Name = "Panel",
			Position = UDim2.fromOffset(insetX, sm.insetY),
			Size = UDim2.new(1, -insetX * 2, 1, -sm.insetY * 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = CREAM,
			Active = true,
			ZIndex = 51,
			Parent = layer,
		})
		corner(panel, sm.r)
		stroke(panel, 3, WIN_STROKE)
		local pop = make("UIScale", { Scale = 0.9, Parent = panel })
		tween(pop, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
		local inner = make("Frame", {
			Position = UDim2.fromOffset(sm.padH + 3, sm.padV + 3),
			Size = UDim2.new(1, -(sm.padH + 3) * 2, 1, -(sm.padV + 3) * 2),
			ZIndex = 51,
			Parent = panel,
		})

		local headH = sm.title + sm.sub * 2 + 12
		local hd = make("Frame", { Size = UDim2.new(1, 0, 0, headH), ZIndex = 51, Parent = inner })
		local incomingIncome = incomeOf(incoming)
		local closeSize = if device == "phone" then 44 else 64
		text({
			Text = "Your pen is full",
			FontFace = FREDOKA,
			TextSize = sm.title,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, -closeSize - 10, 0, 0),
			ZIndex = 52,
			Parent = hd,
		})
		text({
			Text = "Swap one out for your "
				.. fullName(incoming)
				.. " ("
				.. rate(incomingIncome)
				.. "). Chips show how your pen income changes.",
			FontFace = SEMI,
			TextSize = sm.sub,
			TextColor3 = SOFT,
			TextWrapped = true,
			Position = UDim2.fromOffset(0, sm.title + 4),
			Size = UDim2.new(1, -closeSize - 10, 0, sm.sub * 2 + 6),
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 52,
			Parent = hd,
		})
		local x = button({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(closeSize, closeSize),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ZIndex = 52,
			Parent = hd,
		})
		corner(x)
		stroke(x, 3, LINE)
		icon(
			"close",
			INK,
			closeSize * 0.5,
			{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 53, Parent = x }
		)
		x.Activated:Connect(function()
			st.swapFor = nil
			render()
		end)

		local keepY = sm.keepH
		local opts = make("Frame", {
			Position = UDim2.fromOffset(0, headH + sm.gap),
			Size = UDim2.new(1, 0, 1, -(headH + sm.gap * 2 + keepY)),
			ZIndex = 51,
			Parent = inner,
		})
		local best, bestDiff = 0, -math.huge
		for i, id in d.pen do
			local diff = incomingIncome - incomeOf(d.byId[id])
			if diff > bestDiff then
				best, bestDiff = i, diff
			end
		end
		local allW = count * (colW + sm.optGap) - sm.optGap
		if allW > rowW + 1 then
			-- The scroller clips, so it leaves room for the outlines and the "Best swap" tag.
			local edge, top = 6, 14
			local scroller = make("ScrollingFrame", {
				Name = "Row",
				Position = opts.Position - UDim2.fromOffset(edge, top),
				Size = opts.Size + UDim2.fromOffset(2 * edge, top + edge),
				CanvasSize = UDim2.fromOffset(allW + 2 * edge, 0),
				ScrollingDirection = Enum.ScrollingDirection.X,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = SOFT,
				ZIndex = 51,
				Parent = inner,
			})
			opts.Position = UDim2.fromOffset(edge, top)
			opts.Size = UDim2.new(0, allW, 1, -(top + edge))
			opts.Parent = scroller
			scroller.CanvasPosition = Vector2.new((best - 1) * (colW + sm.optGap) - (rowW - colW) / 2, 0)
		end
		for i, id in d.pen do
			local pc = d.byId[id]
			local diff = incomingIncome - incomeOf(pc)
			local isBest = i == best
			local opt = button({
				Name = "Option" .. i,
				Position = UDim2.fromOffset((i - 1) * (colW + sm.optGap), if isBest then 8 else 0),
				Size = UDim2.new(0, colW, 1, if isBest then -8 else 0),
				BackgroundTransparency = 0,
				BackgroundColor3 = WHITE,
				ZIndex = 52,
				Parent = opts,
			})
			corner(opt, sm.optR)
			stroke(opt, if isBest then 4 else 2, if isBest then GREEN else LINE)
			pressable(opt, opt)
			local col = make("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = opt })
			padding(col, if device == "phone" then 8 else 20, 6, 6, 6)
			list(
				col,
				false,
				if device == "phone" then 2 else 6,
				{ HorizontalAlignment = Enum.HorizontalAlignment.Center }
			)
			local porSize = math.floor(math.min(sm.por, colW - 12))
			local por = make("Frame", {
				Size = UDim2.fromOffset(porSize, porSize),
				BackgroundTransparency = 0,
				BackgroundColor3 = WHITE,
				LayoutOrder = 1,
				ZIndex = 52,
				Parent = col,
			})
			corner(por, sm.porR)
			gradient(por, THUMB_TOP, THUMB_BOTTOM)
			local v = CritterView.picture(speciesOf(pc), pc.mutation, { fill = 0.88 })
			v.ZIndex = 53
			v.Parent = por
			text({
				Text = prefix(pc),
				FontFace = SEMI,
				TextSize = sm.pre,
				TextColor3 = SOFT,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.new(1, 0, 0, sm.pre + 2),
				LayoutOrder = 2,
				ZIndex = 53,
				Parent = col,
			})
			text({
				Text = speciesOf(pc),
				FontFace = EXTRA,
				TextSize = sm.spn,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.new(1, 0, 0, sm.spn + 2),
				LayoutOrder = 3,
				ZIndex = 53,
				Parent = col,
			})
			local incRow = coinAmount(
				col,
				rate(incomeOf(pc)),
				if device == "phone" then 15 else 20,
				if device == "phone" then 16 else 22,
				nil,
				4
			)
			for _, dd in incRow:GetDescendants() do
				if dd:IsA("GuiObject") then
					dd.ZIndex = 53
				end
			end
			local up = diff >= 0
			local dp = pill({
				Size = UDim2.fromOffset(0, sm.diff + (if device == "phone" then 8 else 14)),
				BackgroundColor3 = if up then PLUS_FILL else MINUS_FILL,
				LayoutOrder = 5,
				ZIndex = 53,
				Parent = col,
			}, if device == "phone" then 10 else 16, 0)
			text({
				Text = (if up then "+" else "−") .. Income.format(math.abs(diff)) .. "/s",
				FontFace = FREDOKA,
				TextSize = sm.diff,
				TextColor3 = if up then GREEN_DARK else MINUS_TEXT,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				ZIndex = 54,
				Parent = dp,
			})
			if isBest then
				local bt = pill({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0),
					Size = UDim2.fromOffset(0, sm.best + 8),
					BackgroundColor3 = GREEN,
					ZIndex = 55,
					Parent = opt,
				}, if device == "phone" then 8 else 12, 0)
				text({
					Text = "Best swap",
					FontFace = EXTRA,
					TextSize = sm.best,
					TextColor3 = WHITE,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
					ZIndex = 56,
					Parent = bt,
				})
			end
			opt.Activated:Connect(function()
				local inId = incoming.id
				st.swapFor = nil
				st.sel = inId
				send("swap", inId, id)
			end)
		end
		local keep = button({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, sm.keepH),
			BackgroundTransparency = 0,
			BackgroundColor3 = WHITE,
			ZIndex = 52,
			Parent = inner,
		})
		corner(keep)
		stroke(keep, 2, LINE)
		padding(keep, 0, if device == "phone" then 20 else 32, 0, if device == "phone" then 20 else 32)
		text({
			Text = "Keep my pen as it is",
			FontFace = EXTRA,
			TextSize = sm.keep,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			ZIndex = 53,
			Parent = keep,
		})
		keep.Activated:Connect(function()
			st.swapFor = nil
			render()
		end)
	end

	-------------------------------------------------------------------------------------
	-- Sell and combine panels
	-------------------------------------------------------------------------------------

	-- Asks the server to combine while the critters shake, then shows how it went.
	local function runCombine(trade: any, charge: () -> ())
		if busy then
			return
		end
		busy = true
		charging = true
		local ok, state
		local answered = false
		task.spawn(function()
			ok, state = pcall(remote.InvokeServer, remote, "combine", trade.id)
			answered = true
		end)
		charge()
		while not answered do
			task.wait()
		end
		busy = false
		charging = false
		local result = ok and state and state.combined
		if ok and state then
			st.data = state
			refreshAlert()
		end
		-- The player may have closed the menu meanwhile: the combine still counts.
		if st.trade == trade then
			st.trade = if result then { mode = "result", like = trade.like, id = trade.id, result = result } else nil
		end
		if result then
			st.sel = result.id
		else
			Toast.show(if state and state.message then state.message else "That didn't go through. Try again")
		end
		if gui.Enabled then
			render()
		end
		if missed then
			missed = false
			send("list")
		end
	end

	local function renderTrade(d: any)
		local layer = ui.tradeLayer
		local trade = st.trade
		local ids, fromPen = nil, 0
		local spares: { number } = {}
		if trade and not d.loading then
			ids, fromPen = CritterTrade.pick(st.data.critters, st.data.pen, trade.like :: any)
			spares = CritterTrade.spares(st.data.critters, st.data.pen, trade.like :: any)
		end
		-- Nothing left to sell or combine (it changed while the panel was open).
		if trade and ((trade.mode == "sell" and #spares == 0) or (trade.mode == "combine" and not ids)) then
			st.trade = nil
			trade = nil
		end
		if not trade then
			clearChildren(layer)
			layer.Visible = false
			layer:SetAttribute("For", nil)
			return
		end
		local key =
			table.concat({ trade.mode, kindKey(trade.like), trade.id, #spares, fromPen, tostring(ids ~= nil) }, "|")
		if charging or layer:GetAttribute("For") == key then
			return
		end
		clearChildren(layer)
		layer.Visible = true
		layer:SetAttribute("For", key)
		local like = trade.like
		local base = {
			phone = device == "phone",
			radius = M.win.r,
			onClose = function()
				if not charging then
					st.trade = nil
					render()
				end
			end,
		}
		local function spec(extra: { [string]: any }): any
			for name, value in base do
				extra[name] = value
			end
			return extra
		end
		if trade.mode == "sell" then
			TradeDialog.sell(
				layer,
				spec({
					critter = like,
					name = fullName(like),
					count = #spares,
					price = CritterTrade.price(like :: any),
					onSell = function(count: number)
						if not busy then
							st.trade = nil
							send("sell", like.id, count)
						end
					end,
				})
			)
		elseif trade.mode == "combine" then
			local bigger = table.clone(like)
			bigger.size += 1
			bigger.income = nil
			local charge
			charge = TradeDialog.combine(
				layer,
				spec({
					critter = like,
					name = fullName(like),
					bigger = bigger,
					biggerName = fullName(bigger),
					chance = CritterTrade.chance(like.size),
					gain = incomeOf(bigger) - incomeOf(like),
					fromPen = fromPen,
					onCombine = function()
						runCombine(trade, charge)
					end,
				})
			)
		else
			local result = trade.result
			TradeDialog.result(
				layer,
				spec({
					critter = result,
					name = fullName(result),
					success = result.success,
					again = ids ~= nil,
					onAgain = function()
						if ids then
							st.trade = { mode = "combine", like = like, id = ids[1] }
							render()
						end
					end,
				})
			)
		end
	end

	-------------------------------------------------------------------------------------
	-- Render all
	-------------------------------------------------------------------------------------

	function render()
		local want = deviceFor()
		if want ~= device then
			build(want)
		end
		fitCanvas()
		local d = derive()
		ui.derived = d
		ui.fillThumbs = fillThumbs
		-- A selection that no longer exists (sold, merged) falls back to nothing.
		if st.sel and not d.byId[st.sel] then
			st.sel = nil
			st.detailOpen = false
		end
		-- The detail follows the filter: a critter the filter hides isn't shown in it.
		local selStack = stackOf(d, st.sel)
		if selStack and not table.find(d.visible, selStack) then
			st.sel = nil
			st.detailOpen = false
		end
		renderHeader(d)
		renderBar()
		renderGrid(d)
		renderDetail(d)
		renderSwap(d)
		renderTrade(d)
	end

	local closing = false
	local function setOpen(value: boolean)
		if value == (gui.Enabled and not closing) then
			return
		end
		if value then
			closing = false
			gui.Enabled = true
			st.sortOpen = false
			st.swapFor = nil
			st.trade = nil
			st.detailOpen = false
			refreshAlert()
			render()
			ui.winScale.Scale = 0.9
			tween(ui.winScale, 0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
			send("list")
		else
			closing = true
			local t = tween(ui.winScale, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Scale = 0.92 })
			t.Completed:Connect(function()
				if closing then
					closing = false
					gui.Enabled = false
				end
			end)
		end
	end
	CritterMenu.setOpen = setOpen
	UiKit.menu(gui, function()
		setOpen(false)
	end)

	open.Activated:Connect(function()
		setOpen(not (gui.Enabled and not closing))
	end)
	changed.OnClientEvent:Connect(function()
		send("list")
	end)
	-- For the "!" before the menu is first opened. If the save hasn't loaded yet, the server says
	-- when it has through CritterPenChanged.
	task.spawn(send, "list")
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if gui.Enabled then
				render()
			end
		end)
	end
end

CritterMenu.setOpen = function(_: boolean) end

return CritterMenu
