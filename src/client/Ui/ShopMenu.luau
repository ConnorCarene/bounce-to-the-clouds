--[[
	ShopMenu: the "Shop" tile in the menu dock, its window (Deals, Upgrades, Style) and the one-time
	pop-up for a starter pack. The server decides everything (ShopService, Remotes.Shop); this draws
	its state and opens Roblox's purchase window when told to. What's sold: Shared.ShopConfig.

	Prices are asked from Roblox on this device, because they differ by region and for Roblox Plus.
	A pack's "Save N%" is worked out from those same prices, against buying its critters one by one.

	The pop-up shows once per pack, never while the player is carrying, training, flying, in a menu
	or being talked to. It has no countdown: the pack stays in the Shop.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Income = require(ReplicatedStorage.Shared.Income)
local ShopConfig = require(ReplicatedStorage.Shared.ShopConfig)
local CritterView = require(script.Parent.CritterView)
local NpcDialogue = require(script.Parent.NpcDialogue)
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)

local ShopMenu = {}

local make, text = UiKit.make, UiKit.text
local ROBUX = utf8.char(0xE002) -- the Robux sign in Roblox's own fonts
local TABS = { "Deals", "Upgrades", "Style" }
local POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local THUMB_TOP, THUMB_BOTTOM = Color3.fromHex("DDF1FC"), Color3.fromHex("F7FBFF")
local PACK_INK = Color3.fromHex("1D2C4D")

-- The pop-up waits for this many calm seconds, and never comes this soon after joining.
local OFFER_CALM, OFFER_AFTER_JOIN = 4, 20
-- Nor this soon after what brought it: let the player enjoy the landing or the critter first.
local OFFER_AFTER_EVENT = 10

-- Sizes in design pixels; the whole window is scaled to fit the screen.
type Metrics = {
	w: number,
	h: number,
	head: number,
	pad: number,
	gap: number,
	title: number,
	tabW: number,
	tabH: number,
	close: number,
	packH: number,
	cardH: number,
	art: number,
	keyH: number,
	name: number,
	body: number,
	price: number,
}
local METRICS: { [string]: Metrics } = {
	desktop = {
		w = 980,
		h = 640,
		head = 84,
		pad = 24,
		gap = 16,
		title = 34,
		tabW = 150,
		tabH = 50,
		close = 50,
		packH = 268,
		cardH = 246,
		art = 104,
		keyH = 50,
		name = 19,
		body = 15,
		price = 20,
	},
	phone = {
		w = 760,
		h = 336,
		head = 70,
		pad = 16,
		gap = 10,
		title = 28,
		tabW = 128,
		tabH = 54,
		close = 54,
		packH = 236,
		cardH = 218,
		art = 72,
		keyH = 54,
		name = 17,
		body = 15,
		price = 19,
	},
}

local player = Players.LocalPlayer
local remote: RemoteFunction
local state: { [string]: any } = { loading = true }
local tab = TABS[1]
local busy = false
local drawn = "" -- what the content was last built from
local prices: { [string]: number } = {}
local asked = false
local offered: string? = nil -- the pack in the pop-up

local gui: ScreenGui
local offerGui: ScreenGui
local m = METRICS.desktop
local setAlert: (boolean) -> ()
local render: () -> ()
local closeOffer: () -> ()

---------------------------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------------------------

-- A product not made on Roblox yet can only be tried in Studio.
local function onSale(key: string): boolean
	return ShopConfig.Products[key].id ~= 0 or RunService:IsStudio()
end

local function priceOf(key: string): number?
	local product = ShopConfig.Products[key]
	if product.id == 0 then
		return if RunService:IsStudio() then product.robux else nil
	end
	return prices[key]
end

local function askPrices()
	if asked then
		return
	end
	asked = true
	for key, product in ShopConfig.Products do
		if product.id ~= 0 then
			task.spawn(function()
				local kind = if product.kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
				for attempt = 1, 4 do
					local ok, info = pcall(function()
						return (MarketplaceService :: any):GetProductInfoAsync(product.id, kind)
					end)
					if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
						prices[key] = info.PriceInRobux
						render()
						return
					end
					task.wait(2 ^ attempt)
				end
			end)
		end
	end
end

local function savingOf(pack: any): (number?, number)
	local singles = {}
	local sum = 0
	for _, key in pack.singles do
		local price = priceOf(key)
		if price then
			table.insert(singles, price)
			sum += price
		end
	end
	return ShopConfig.saving(priceOf(pack.key), singles, #pack.singles), sum
end

---------------------------------------------------------------------------------------------
-- Talking to the server
---------------------------------------------------------------------------------------------

local function take(new: any)
	if type(new) ~= "table" then
		return
	end
	state = new
	setAlert(state.gift ~= nil and state.gift.alert == true)
	if type(state.message) == "string" then
		Toast.show(state.message)
	end
	-- Bought, or no longer on offer.
	if offerGui.Enabled and offered and state.packs and state.packs[offered] ~= "open" then
		closeOffer()
	end
	render()
end

local function ask(action: string, key: string?)
	if busy then
		return
	end
	busy = true
	local ok, new = pcall(remote.InvokeServer, remote, action, key)
	busy = false
	if not ok then
		Toast.show("The Shop didn't answer. Try again.")
		return
	end
	take(new)
	local prompt = type(new) == "table" and new.prompt
	if prompt then
		if prompt.kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, prompt.id)
		else
			MarketplaceService:PromptProductPurchase(player, prompt.id)
		end
	end
end

---------------------------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------------------------

type KeyLook = { label: string, palette: string, icon: string?, action: (() -> ())? }

local function smallKey(parent: Instance, name: string, look: KeyLook, width: number): UiKit.Key
	local key = UiKit.key({
		Name = name,
		Width = width,
		Height = m.keyH,
		Palette = look.palette,
		Icon = look.icon,
		IconSize = 20,
		Label = look.label,
		LabelSize = m.price,
		Radius = 16,
		Parent = parent,
	})
	local action = look.action
	if action then
		key.button.Activated:Connect(action)
	end
	return key
end

-- What the Robux key of a product says now.
local function buyLook(key: string): KeyLook
	local product = ShopConfig.Products[key]
	local pack = state.packs and state.packs[key]
	if pack == "owned" or (state.passes and state.passes[key]) then
		return { label = "Owned", palette = "locked", icon = "check" }
	elseif product.layer and (state.layer or 1) < product.layer then
		return { label = "Floor " .. product.layer, palette = "locked", icon = "lock" }
	elseif not onSale(key) then
		return { label = "Soon", palette = "locked" }
	end
	local price = priceOf(key)
	return {
		label = if price then ROBUX .. " " .. price else "Buy",
		palette = "yellow",
		action = function()
			ask("buy", key)
		end,
	}
end

local function centred(props: { [string]: any }): TextLabel
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center
	return text(props)
end

-- A row of keys centred along the bottom of a card.
local function keyRow(card: Frame, width: number, looks: { { name: string, look: KeyLook } })
	local inner = width - 24
	local each = math.min(170, math.floor((inner - (#looks - 1) * 12) / #looks))
	local row = make("Frame", {
		Name = "Keys",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(inner, m.keyH),
		Parent = card,
	})
	UiKit.list(row, true, 12)
	for i, item in looks do
		smallKey(row, item.name, item.look, each).button.LayoutOrder = i
	end
end

-- A white card: a picture, a name, a line or two, and its keys.
local function card(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	width: number,
	art: (Frame) -> (),
	title: string,
	body: string,
	looks: { { name: string, look: KeyLook } }
)
	local frame = make("Frame", {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, m.cardH),
		BackgroundColor3 = UiKit.WHITE,
		Parent = parent,
	})
	UiKit.corner(frame, 20)
	UiKit.stroke(frame, 2, UiKit.LINE)
	local thumb = make("Frame", {
		Name = "Art",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, m.art),
		BackgroundColor3 = UiKit.WHITE,
		Parent = frame,
	})
	UiKit.corner(thumb, 14)
	UiKit.gradient(thumb, THUMB_TOP, THUMB_BOTTOM)
	art(thumb)
	local at = m.art + 12
	centred({
		Name = "Title",
		Position = UDim2.fromOffset(6, at),
		Size = UDim2.new(1, -12, 0, m.name + 4),
		FontFace = UiKit.TITLE,
		TextSize = m.name,
		Text = title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	at += m.name + 5
	centred({
		Name = "Body",
		Position = UDim2.fromOffset(8, at),
		Size = UDim2.new(1, -16, 1, -(at + m.keyH + 16)),
		TextSize = m.body,
		TextColor3 = UiKit.SOFT,
		TextWrapped = true,
		Text = body,
		Parent = frame,
	})
	keyRow(frame, width, looks)
end

-- `most` keeps the icon inside a narrow card when the picture is tall.
local function iconArt(name: string, color: Color3?, color2: Color3?, most: number?): (Frame) -> ()
	return function(thumb: Frame)
		UiKit.icon(name, math.min(math.floor(m.art * 0.66), most or math.huge), color, color2, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = thumb,
		})
	end
end

local function critterArt(critter: ShopConfig.Bought): (Frame) -> ()
	return function(thumb: Frame)
		local view = CritterView.picture(critter.species, critter.mutation, { fill = 0.95 })
		-- Square, or a tall picture cuts off the sides of wide critters.
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.Position = UDim2.fromScale(0.5, 0.5)
		make("UIAspectRatioConstraint", { Parent = view })
		view.Parent = thumb
	end
end

-- "Big Sunny": the size and mutation, without the species.
local function kindOf(critter: ShopConfig.Bought): string
	local size = CritterRoll.SIZES[critter.size].name
	return if critter.mutation then size .. " " .. critter.mutation else size
end

local function perMinute(critters: { ShopConfig.Bought }): string
	local total = 0
	for _, critter in critters do
		total += Income.perSecond(critter)
	end
	return "+" .. Income.format(total * 60)
end

-- A starter pack, in the Shop and in its pop-up.
local function packCard(parent: Instance, pack: any, x: number, y: number, width: number)
	local product = ShopConfig.Products[pack.key]
	local critters = product.critters :: { ShopConfig.Bought }
	local frame = make("Frame", {
		Name = pack.key,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, m.packH),
		BackgroundColor3 = UiKit.WHITE,
		Parent = parent,
	})
	UiKit.corner(frame, 22)
	UiKit.stroke(frame, 3, UiKit.WHITE)
	UiKit.gradient(frame, pack.top, pack.bottom)
	text({
		Name = "Title",
		Position = UDim2.fromOffset(16, 10),
		FontFace = UiKit.TITLE,
		TextSize = m.name + 7,
		TextColor3 = PACK_INK,
		Text = product.name,
		Parent = frame,
	})

	local percent, apart = savingOf(pack)
	local status = state.packs and state.packs[pack.key]
	if percent and status == "open" then
		local badge = make("Frame", {
			Name = "Saving",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 12),
			Size = UDim2.fromOffset(112, 32),
			Rotation = 4,
			BackgroundColor3 = UiKit.RED,
			ZIndex = 3,
			Parent = frame,
		})
		UiKit.corner(badge, 12)
		UiKit.stroke(badge, 3, UiKit.WHITE)
		centred({
			Name = "Label",
			Size = UDim2.fromScale(1, 1),
			FontFace = UiKit.TITLE,
			TextSize = 18,
			TextColor3 = UiKit.WHITE,
			Text = "Save " .. percent .. "%",
			Parent = badge,
		})
	end

	local foot = m.keyH + 24
	local top = m.name + 20
	local duo = make("Frame", {
		Name = "Critters",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -(top + foot + 2 * (m.body + 3))),
		Parent = frame,
	})
	for i, critter in critters do
		local view = CritterView.picture(critter.species, critter.mutation, { fill = 1 })
		view.AnchorPoint = Vector2.new(0.5, 0)
		view.Position = UDim2.fromScale((i - 0.5) / #critters, 0)
		view.Size = UDim2.new(1 / #critters, -12, 1, 0)
		view.Parent = duo
		centred({
			Name = "Name" .. i,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new((i - 0.5) / #critters, 0, 1, -(foot + m.body + 2)),
			Size = UDim2.new(1 / #critters, -8, 0, m.body + 3),
			TextSize = m.body,
			TextColor3 = PACK_INK,
			Text = kindOf(critter) .. " " .. critter.species,
			Parent = frame,
		})
	end
	centred({
		Name = "Earns",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -foot),
		Size = UDim2.new(1, -16, 0, m.body + 3),
		TextSize = m.body,
		TextColor3 = PACK_INK,
		Text = perMinute(critters) .. " Coins a minute together",
		Parent = frame,
	})

	local keyW = 150
	local key = smallKey(frame, "Buy", buyLook(pack.key), keyW).button
	key.AnchorPoint = Vector2.new(1, 1)
	key.Position = UDim2.new(1, -16, 1, -14)
	text({
		Name = "Apart",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -14),
		Size = UDim2.new(1, -(keyW + 44), 0, m.keyH),
		TextSize = m.body,
		TextColor3 = PACK_INK,
		TextWrapped = true,
		Text = if status == "owned"
			then "They're in your collection"
			elseif percent then ROBUX .. " " .. apart .. " if bought one by one"
			else "One per player",
		Parent = frame,
	})
end

---------------------------------------------------------------------------------------------
-- Tabs. Each returns the height it used.
---------------------------------------------------------------------------------------------

local function columns(width: number, count: number): (number, number)
	local each = math.floor((width - (count - 1) * m.gap) / count)
	return each, each + m.gap
end

local function giftCard(parent: Instance, x: number, y: number, width: number)
	local gift = state.gift
	card(
		parent,
		"Gift",
		x,
		y,
		width,
		iconArt("gift", nil, nil, 145),
		"Daily gift",
		Income.format(gift.coins) .. " Coins,\nfree every day",
		{
			{
				name = "Claim",
				look = if gift.ready
					then {
						label = "Claim",
						palette = "green",
						action = function()
							ask("gift")
						end,
					}
					else { label = "Tomorrow", palette = "locked" },
			},
		}
	)
end

local function drawDeals(parent: Instance, width: number): number
	local shown = {}
	for _, pack in ShopConfig.Packs do
		if state.packs[pack.key] == "open" then
			table.insert(shown, pack)
		end
	end
	local y = 0
	if #shown > 0 then
		local each, step = columns(width, #shown)
		for i, pack in shown do
			packCard(parent, pack, (i - 1) * step, 0, each)
		end
		y = m.packH + m.gap
	end
	local each, step = columns(width, #ShopConfig.Singles + 1)
	giftCard(parent, 0, y, each)
	for i, key in ShopConfig.Singles do
		local critter = (ShopConfig.Products[key].critters :: { ShopConfig.Bought })[1]
		card(
			parent,
			key,
			i * step,
			y,
			each,
			critterArt(critter),
			critter.species,
			kindOf(critter) .. "\n" .. perMinute({ critter }) .. " a minute",
			{ { name = "Buy", look = buyLook(key) } }
		)
	end
	y += m.cardH + 8
	centred({
		Name = "Note",
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, m.body + 6),
		TextSize = m.body,
		TextColor3 = UiKit.SOFT,
		Text = "Shop critters are yours to keep. They can't be sold or combined.",
		Parent = parent,
	})
	return y + m.body + 6
end

-- The keys of something sold for Robux or Feathers.
local function twoWays(key: string): { { name: string, look: KeyLook } }
	local price = ShopConfig.Products[key].feathers :: number
	return {
		{ name = "Buy", look = buyLook(key) },
		{
			name = "Feathers",
			look = {
				label = tostring(price),
				palette = if state.feathers >= price then "cream" else "locked",
				icon = "feather",
				action = function()
					ask("feathers", key)
				end,
			},
		},
	}
end

local function drawUpgrades(parent: Instance, width: number): number
	local each, step = columns(width, 3)
	local coins, training = ShopConfig.Products.DoubleCoins, ShopConfig.Products.DoubleTraining
	card(
		parent,
		"DoubleCoins",
		0,
		0,
		each,
		iconArt("coin"),
		coins.name,
		"Your pen earns double, for good",
		{ { name = "Buy", look = buyLook("DoubleCoins") } }
	)
	card(
		parent,
		"DoubleTraining",
		step,
		0,
		each,
		iconArt("spring", UiKit.BLUE),
		training.name,
		"Training gives double Bounce, for good",
		{ { name = "Buy", look = buyLook("DoubleTraining") } }
	)
	local left = math.max(0, ShopConfig.MaxPenSlots - state.penExtra)
	card(
		parent,
		"PenSlot",
		2 * step,
		0,
		each,
		iconArt("fence", UiKit.GOLD_DARK),
		ShopConfig.Products.PenSlot.name,
		if left > 0 then "Room for one more critter. " .. left .. " left to get" else "You have every extra slot",
		if left > 0
			then twoWays("PenSlot")
			else { { name = "Buy", look = { label = "Owned", palette = "locked", icon = "check" } } }
	)
	return m.cardH
end

local function drawStyle(parent: Instance, width: number): number
	local each, step = columns(width, #ShopConfig.Trails)
	for i, trail in ShopConfig.Trails do
		local owned = state.trails[trail.key] == true
		local worn = state.trail == trail.key
		card(
			parent,
			trail.product,
			(i - 1) * step,
			0,
			each,
			iconArt(trail.icon),
			trail.name,
			if worn then "You're wearing it" elseif owned then "It's yours" else "Follows you as you jump and fly",
			if owned
				then {
					{
						name = "Wear",
						look = {
							label = if worn then "Take off" else "Wear",
							palette = if worn then "cream" else "green",
							action = function()
								ask("wear", if worn then "" else trail.key)
							end,
						},
					},
				}
				else twoWays(trail.product)
		)
	end
	return m.cardH
end

local DRAW = { Deals = drawDeals, Upgrades = drawUpgrades, Style = drawStyle }

---------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------

local holder: Frame
local body: Frame
local popScale: UIScale
local fitScale = 1

local function build()
	body:ClearAllChildren()
	text({
		Name = "Title",
		Position = UDim2.fromOffset(m.pad + 4, 0),
		Size = UDim2.fromOffset(120, m.head),
		FontFace = UiKit.TITLE,
		TextSize = m.title,
		Text = "Shop",
		Parent = body,
	})
	local tabs = make("Frame", {
		Name = "Tabs",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, m.head / 2),
		Size = UDim2.fromOffset(#TABS * (m.tabW + 12), m.tabH),
		Parent = body,
	})
	UiKit.list(tabs, true, 12)
	for i, name in TABS do
		local key = UiKit.key({
			Name = name,
			Width = m.tabW,
			Height = m.tabH,
			Palette = if name == tab then "green" else "cream",
			Label = name,
			LabelSize = m.price,
			Radius = 16,
			LayoutOrder = i,
			Parent = tabs,
		})
		key.button.Activated:Connect(function()
			tab = name
			render()
		end)
	end
	local close = UiKit.closeKey(m.close, body).button
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -m.pad, 0, m.head / 2)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)

	-- How many Feathers there are to spend.
	local purse = make("Frame", {
		Name = "Feathers",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(m.pad + m.close + 14), 0, m.head / 2),
		Size = UDim2.fromOffset(78, 36),
		BackgroundColor3 = UiKit.PILL,
		Parent = body,
	})
	UiKit.corner(purse)
	UiKit.list(purse, true, 5)
	UiKit.icon("feather", 20, nil, nil, { LayoutOrder = 1, Parent = purse })
	text({
		Name = "Amount",
		TextSize = 17,
		LayoutOrder = 2,
		Text = Income.format(state.feathers or 0),
		Parent = purse,
	})

	-- The keys' white edges reach a few pixels past their cards, so the scroller leaves them room.
	local edge = 5
	local scroller = make("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(m.pad - edge, m.head),
		Size = UDim2.new(1, -2 * (m.pad - edge), 1, -m.head - 10),
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = UiKit.SHADOW,
		Parent = body,
	})
	local inner = make("Frame", {
		Name = "Inner",
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.new(1, -2 * edge - 6, 1, -2 * edge),
		Parent = scroller,
	})
	if state.loading then
		centred({
			Name = "Loading",
			Size = UDim2.new(1, 0, 0, 80),
			TextSize = 18,
			TextColor3 = UiKit.SOFT,
			Text = "Opening the Shop...",
			Parent = inner,
		})
		return
	end
	local width = m.w - 2 * m.pad - 6
	local usual = m
	local packOpen = false
	for _, status in state.packs do
		packOpen = packOpen or status == "open"
	end
	-- One row of cards on a big screen: taller cards, so the window isn't half empty.
	if m == METRICS.desktop and not (tab == "Deals" and packOpen) then
		m = table.clone(m)
		m.art = if tab == "Deals" then 270 else 325
		m.name = if tab == "Deals" then 21 else 26
		m.body = if tab == "Deals" then 17 else 20
		-- Deals has a line of text under its cards.
		m.cardH = if tab == "Deals" then 494 else 520
	end
	local height = DRAW[tab](inner, width)
	m = usual
	inner.Size = UDim2.fromOffset(width, height)
	scroller.CanvasSize = UDim2.fromOffset(0, height + 2 * edge)
end

-- Rebuilds the window if anything it shows has changed. Pictures are slow to make, so not otherwise.
render = function()
	if not gui.Enabled then
		return
	end
	local shows = HttpService:JSONEncode({
		m.w,
		tab,
		state.loading or false,
		state.layer or 0,
		state.gift or {},
		state.packs or {},
		state.passes or {},
		state.trails or {},
		state.trail or "",
		state.penExtra or 0,
		state.feathers or 0,
		prices,
	})
	-- The gift's countdown ticks all the time and isn't shown.
	shows = shows:gsub('"resetsIn":%d+', "")
	if shows == drawn then
		return
	end
	local old = body:FindFirstChild("Content")
	local sameTab = body:GetAttribute("Tab") == tab
	local at = if old and old:IsA("ScrollingFrame") and sameTab then old.CanvasPosition else Vector2.zero
	drawn = shows
	build()
	body:SetAttribute("Tab", tab)
	local new = body:FindFirstChild("Content")
	if new and new:IsA("ScrollingFrame") then
		new.CanvasPosition = at
	end
end

local function pop(scale: UIScale, to: number)
	if UiKit.reducedMotion() then
		scale.Scale = to
		return
	end
	scale.Scale = to * 0.9
	TweenService:Create(scale, POP, { Scale = to }):Play()
end

-- Opens the Shop, on a tab if given.
function ShopMenu.open(name: string?)
	if name and DRAW[name] then
		tab = name
	end
	askPrices()
	gui.Enabled = true
	render()
	pop(popScale, fitScale)
	task.spawn(ask, "list")
end

local function makeWindow()
	gui = UiKit.screen("ShopMenu", { Enabled = false, DisplayOrder = 7 })
	local plate
	holder, plate = UiKit.plate({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = gui,
	}, 26)
	-- Clicks on the window must not reach the game behind it.
	plate.Active = true
	body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), Parent = plate })
	popScale = make("UIScale", { Parent = holder })
	UiKit.menu(gui, function()
		gui.Enabled = false
	end)
end

---------------------------------------------------------------------------------------------
-- The pop-up for a new pack
---------------------------------------------------------------------------------------------

local offerScale: UIScale
local offerHolder: Frame
local offerBody: Frame
local offerFit = 1

local function drawOffer()
	offerBody:ClearAllChildren()
	local pack
	for _, each in ShopConfig.Packs do
		if each.key == offered then
			pack = each
		end
	end
	if not pack then
		return
	end
	local width = 440
	offerHolder.Size = UDim2.fromOffset(width + 28, m.packH + m.keyH + 42)
	packCard(offerBody, pack, 14, 14, width)
	local later = smallKey(offerBody, "Later", { label = "Maybe later", palette = "cream" }, 190).button
	later.AnchorPoint = Vector2.new(0.5, 1)
	later.Position = UDim2.new(0.5, 0, 1, -14)
	later.Activated:Connect(function()
		closeOffer()
	end)
end

closeOffer = function()
	offerGui.Enabled = false
end

local function calm(): boolean
	return player:GetAttribute("PlotReady") == true
		and not player:GetAttribute("Carrying")
		and not player:GetAttribute("Training")
		and not player:GetAttribute("InFlight")
		and not UiKit.menuOpen()
		and not NpcDialogue.busy()
end

local function watchOffers()
	local since = os.clock() + OFFER_AFTER_JOIN
	local last: string? = nil
	while true do
		task.wait(0.5)
		local key = state.offer
		if key ~= last then
			last = key
			since = math.max(since, os.clock() + OFFER_AFTER_EVENT)
		end
		if not key or not onSale(key) or not calm() then
			since = math.max(since, os.clock())
			continue
		end
		askPrices()
		if os.clock() - since < OFFER_CALM or not priceOf(key) then
			continue
		end
		offered = key
		drawOffer()
		offerGui.Enabled = true
		pop(offerScale, offerFit)
		-- Told to the server until it has noted it, so the pop-up never comes twice.
		while state.offer == key do
			ask("seen", key)
			task.wait(0.5)
		end
		since = os.clock()
	end
end

local function makeOffer()
	offerGui = UiKit.screen("ShopOffer", { Enabled = false, DisplayOrder = 7 })
	local plate
	offerHolder, plate = UiKit.plate({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = offerGui,
	}, 28)
	plate.Active = true
	offerBody = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), Parent = plate })
	offerScale = make("UIScale", { Parent = offerHolder })
	UiKit.menu(offerGui, function()
		closeOffer()
	end)
end

---------------------------------------------------------------------------------------------

function ShopMenu.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = remotes:WaitForChild("Shop") :: RemoteFunction
	local changed = remotes:WaitForChild("ShopChanged") :: RemoteEvent
	local tile = UiKit.dockKey("Shop", "shop", "yellow", 3)
	setAlert = UiKit.alert(tile.button)
	makeWindow()
	makeOffer()

	UiKit.onViewport(function(view: Vector2)
		m = if UiKit.isPhone(view) then METRICS.phone else METRICS.desktop
		holder.Size = UDim2.fromOffset(m.w, m.h)
		-- 58 px: Roblox's top bar, which this gui sits under. 8: the panel's lip.
		local room = Vector2.new(view.X * 0.97, (view.Y - 58) * 0.97)
		fitScale = math.clamp(math.min(room.X / m.w, room.Y / (m.h + 8)), 0.5, 1.25)
		popScale.Scale = fitScale
		offerFit = math.clamp(math.min(room.X / 468, room.Y / (m.packH + m.keyH + 50)), 0.5, 1.2)
		offerScale.Scale = offerFit
		if offerGui.Enabled then
			drawOffer()
		end
		render()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	offerGui.Parent = player.PlayerGui

	tile.button.Activated:Connect(function()
		if gui.Enabled then
			gui.Enabled = false
		else
			-- The "!" is for the gift, which is on Deals.
			ShopMenu.open(if state.gift and state.gift.alert then "Deals" else nil)
		end
	end)
	changed.OnClientEvent:Connect(take)
	task.spawn(ask, "list")
	task.spawn(watchOffers)
	-- A new gift at midnight UTC.
	task.spawn(function()
		while true do
			local gift = state.gift
			task.wait(if gift then math.clamp(gift.resetsIn + 2, 10, 3600) else 30)
			ask("list")
		end
	end)
end

return ShopMenu
