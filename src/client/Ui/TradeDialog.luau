--[[
	TradeDialog: the panels over the Critters menu for selling and combining (docs/sell-combine.md).
	CritterMenu decides what to show and talks to the server; this only draws.

	  TradeDialog.sell(layer, spec)      how many to sell, and for how much
	  TradeDialog.combine(layer, spec)   what goes in, what could come out and the chance; returns
	                                     charge(), the shake while the server rolls
	  TradeDialog.result(layer, spec)    what came out, with "Combine again" when there are enough

	Sizes are in the Critters menu's canvas pixels, like everything else in that window.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Income = require(ReplicatedStorage.Shared.Income)
local CritterView = require(script.Parent.CritterView)
local UiKit = require(script.Parent.UiKit)

local TradeDialog = {}

type Kind = Income.CritterLike
type Base = { phone: boolean, radius: number, onClose: () -> () }

local make, text = UiKit.make, UiKit.text

local THUMB_TOP, THUMB_BOTTOM = Color3.fromHex("E6F4FF"), Color3.fromHex("CFE9FB")

local METRICS = {
	phone = {
		w = 452,
		h = 316,
		r = 18,
		pad = 14,
		close = 44,
		title = 22,
		rowY = 48,
		small = 64,
		big = 100,
		gap = 8,
		arrow = 28,
		headY = 154,
		head = 24,
		sub = 15,
		subH = 52,
		keyH = 48,
		keyFont = 17,
		coin = 20,
	},
	desktop = {
		w = 780,
		h = 580,
		r = 26,
		pad = 28,
		close = 64,
		title = 36,
		rowY = 80,
		small = 120,
		big = 190,
		gap = 14,
		arrow = 44,
		headY = 288,
		head = 40,
		sub = 21,
		subH = 78,
		keyH = 68,
		keyFont = 25,
		coin = 30,
	},
}

-- One of the reveal's sounds (Config.Reveal.Sounds); an empty slot stays silent.
local function playSound(name: string, pitch: number?)
	local spec = Config.Reveal.Sounds[name]
	if not spec or spec.id == "" then
		return
	end
	local sound = make("Sound", {
		Name = "Combine" .. name,
		SoundId = spec.id,
		Volume = spec.volume,
		PlaybackSpeed = spec.pitch * (pitch or 1),
		Parent = SoundService,
	})
	sound:Play()
	Debris:AddItem(sound, 5)
end

-- The scrim and the empty panel with its title and X. Returns the padded area and the metrics.
local function panel(layer: Frame, spec: Base, title: string): (Frame, typeof(METRICS.phone))
	local m = if spec.phone then METRICS.phone else METRICS.desktop
	local scrim = make("TextButton", {
		Name = "Scrim",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.INK,
		BackgroundTransparency = 0.45,
		Parent = layer,
	})
	UiKit.corner(scrim, spec.radius)
	scrim.Activated:Connect(spec.onClose)
	local box = make("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(m.w, m.h),
		BackgroundColor3 = UiKit.CREAM,
		Active = true, -- taps on the panel don't reach the scrim
		ZIndex = 2,
		Parent = layer,
	})
	UiKit.corner(box, m.r)
	UiKit.stroke(box, 3, UiKit.LINE)
	local pop = make("UIScale", { Scale = 0.92, Parent = box })
	TweenService:Create(pop, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local inner = make("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(m.pad, m.pad),
		Size = UDim2.new(1, -m.pad * 2, 1, -m.pad * 2),
		Parent = box,
	})
	text({
		Name = "Title",
		Text = title,
		FontFace = UiKit.TITLE,
		TextSize = m.title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -m.close - 8, 0, m.title + 6),
		Parent = inner,
	})
	local close = UiKit.closeKey(m.close, inner)
	close.button.AnchorPoint = Vector2.new(1, 0)
	close.button.Position = UDim2.fromScale(1, 0)
	close.button.Activated:Connect(spec.onClose)
	return inner, m
end

-- The picture sits in a slot of its own: a UIListLayout ignores the Rotation of what it lays out,
-- so the shake has to turn something inside the slot.
local function portrait(parent: Instance, critter: Kind, size: number, order: number): Frame
	local slot = make("Frame", {
		Name = "Slot" .. order,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = order,
		Parent = parent,
	})
	local box = make("Frame", {
		Name = "Portrait" .. order,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.WHITE,
		Parent = slot,
	})
	UiKit.corner(box, math.floor(size * 0.16))
	UiKit.gradient(box, THUMB_TOP, THUMB_BOTTOM)
	local view = CritterView.picture(critter.species, critter.mutation, { fill = 0.88 })
	view.ZIndex = 2
	view.Parent = box
	return box
end

local function pictureRow(inner: Frame, m: typeof(METRICS.phone)): Frame
	local row = make("Frame", {
		Name = "Pictures",
		Position = UDim2.fromOffset(0, m.rowY),
		Size = UDim2.new(1, 0, 0, m.big),
		Parent = inner,
	})
	UiKit.list(row, true, m.gap)
	return row
end

-- The big line under the pictures and the smaller one under that.
local function lines(inner: Frame, m: typeof(METRICS.phone), head: string, color: Color3, sub: string)
	text({
		Name = "Head",
		Text = head,
		FontFace = UiKit.TITLE,
		TextSize = m.head,
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, m.headY),
		Size = UDim2.new(1, 0, 0, m.head + 4),
		Parent = inner,
	})
	text({
		Name = "Sub",
		Text = sub,
		TextSize = m.sub,
		TextColor3 = UiKit.SOFT,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, m.headY + m.head + 6),
		Size = UDim2.new(1, 0, 0, m.subH),
		Parent = inner,
	})
end

type KeyRow = { { name: string, label: string, palette: string, icon: string?, press: () -> () } }

-- The buttons along the bottom, sharing the width.
local function keys(inner: Frame, m: typeof(METRICS.phone), list: KeyRow): Frame
	local row = make("Frame", {
		Name = "Keys",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, m.keyH),
		Parent = inner,
	})
	UiKit.list(row, true, 12)
	local width = (m.w - m.pad * 2 - 6 - 12 * (#list - 1)) / #list
	for i, item in list do
		local key = UiKit.key({
			Name = item.name,
			Width = math.min(width, m.w * 0.6),
			Height = m.keyH,
			Palette = item.palette,
			Icon = item.icon,
			IconSize = m.coin,
			Label = item.label,
			LabelSize = m.keyFont,
			LayoutOrder = i,
			Parent = row,
		})
		key.button.Activated:Connect(item.press)
	end
	return row
end

export type SellSpec = Base & {
	critter: Kind,
	name: string,
	count: number, -- spares they can sell
	price: number, -- Coins each
	onSell: (count: number) -> (),
}

function TradeDialog.sell(layer: Frame, spec: SellSpec)
	local inner, m = panel(layer, spec, "Sell " .. spec.name .. "?")
	portrait(pictureRow(inner, m), spec.critter, m.big, 1)
	lines(
		inner,
		m,
		Income.format(spec.price) .. (if spec.count > 1 then " Coins each" else " Coins"),
		UiKit.INK,
		if spec.count > 1
			then string.format("You have %d outside your pen. Sold critters are gone for good.", spec.count)
			else "This is your only one outside your pen. Sold critters are gone for good."
	)
	local list: KeyRow = {
		{
			name = "SellOne",
			label = if spec.count > 1 then "Sell 1" else "Sell for " .. Income.format(spec.price),
			palette = "yellow",
			icon = "coin",
			press = function()
				spec.onSell(1)
			end,
		},
	}
	if spec.count > 1 then
		table.insert(list, {
			name = "SellAll",
			label = string.format("Sell all %d: %s", spec.count, Income.format(spec.price * spec.count)),
			palette = "yellow",
			icon = "coin",
			press = function()
				spec.onSell(spec.count)
			end,
		})
	end
	keys(inner, m, list)
end

export type CombineSpec = Base & {
	critter: Kind, -- what goes in
	name: string,
	bigger: Kind, -- what comes out if it works
	biggerName: string,
	chance: number,
	gain: number, -- Coins per second the bigger one earns over one of these
	fromPen: number, -- how many the pen has to lend
	onCombine: () -> (),
}

function TradeDialog.combine(layer: Frame, spec: CombineSpec): () -> ()
	local count = Config.Trade.CombineCount
	local inner, m = panel(layer, spec, string.format("Combine %d into 1 bigger", count))
	local row = pictureRow(inner, m)
	local going: { Frame } = {}
	for i = 1, count do
		table.insert(going, portrait(row, spec.critter, m.small, i))
	end
	UiKit.icon("chevronRight", m.arrow, UiKit.SOFT, nil, { LayoutOrder = count + 1, Parent = row })
	portrait(row, spec.bigger, m.big, count + 2)
	local percent = math.round(spec.chance * 100)
	local sub = string.format(
		"Works: 1 %s (+%s/s in the pen). Fails: you keep 1 %s.",
		spec.biggerName,
		Income.format(spec.gain),
		spec.name
	)
	if spec.fromPen > 0 then
		sub ..= string.format(" Uses %d from your pen.", spec.fromPen)
	end
	lines(
		inner,
		m,
		percent .. "% chance",
		if percent >= 70 then UiKit.GREEN elseif percent >= 40 then UiKit.GOLD_DARK else UiKit.RED,
		sub
	)
	local keyRow = keys(inner, m, {
		{ name = "Cancel", label = "Not now", palette = "cream", press = spec.onClose },
		{ name = "Combine", label = "Combine", palette = "blue", icon = "sparkle", press = spec.onCombine },
	})

	-- Plays the shake; yields until it's over.
	return function()
		keyRow.Visible = false
		local seconds = Config.Trade.ChargeSeconds
		local calm = UiKit.reducedMotion()
		local start = os.clock()
		local nextTick = 0
		while layer.Parent and os.clock() - start < seconds do
			local t = (os.clock() - start) / seconds
			if t >= nextTick then
				playSound("Pop", 0.8 + t * 0.6)
				nextTick += 0.2
			end
			if not calm then
				for i, box in going do
					box.Rotation = math.sin(os.clock() * 38 + i * 2) * (2 + 9 * t)
				end
			end
			task.wait()
		end
	end
end

export type ResultSpec = Base & {
	critter: Kind, -- what the player ended up with
	name: string,
	success: boolean,
	again: boolean, -- enough left for another go
	onAgain: () -> (),
}

function TradeDialog.result(layer: Frame, spec: ResultSpec)
	local inner, m = panel(layer, spec, if spec.success then "It worked!" else "It fizzled")
	local box = portrait(pictureRow(inner, m), spec.critter, m.big, 1)
	UiKit.stroke(box, 4, if spec.success then UiKit.GOLD else UiKit.LINE)
	if not UiKit.reducedMotion() then
		local scale = make("UIScale", { Scale = if spec.success then 0.4 else 1.15, Parent = box })
		TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	playSound(if spec.success then "Boom" else "Fizzle")
	lines(
		inner,
		m,
		spec.name,
		if spec.success then UiKit.GREEN else UiKit.INK,
		if spec.success then "One size bigger, and it earns more in your pen." else "You keep this one."
	)
	local list: KeyRow = { { name = "Done", label = "Done", palette = "cream", press = spec.onClose } }
	if spec.again then
		table.insert(
			list,
			{ name = "Again", label = "Combine again", palette = "blue", icon = "sparkle", press = spec.onAgain }
		)
	end
	keys(inner, m, list)
end

return TradeDialog
