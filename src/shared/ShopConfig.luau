--[[
	ShopConfig: everything the Shop sells, as data (docs/shop.md, plan "Shop, Sky Pass and starter
	deals", 2026-12-23).

	Each product:
	  id       the Roblox developer product or pass id. 0 = not made yet: "Soon" in a live game; in
	           Studio buying it is a free test purchase.
	  kind     "product" (bought through ProcessReceipt) or "pass" (owned for good).
	  robux    the price to set on Roblox. The shop shows the live price instead (it differs by
	           region and for Roblox Plus); this one only shows in Studio while id is 0.
	  critters / trail / penSlots   what buying it gives.
	  feathers the price in Feathers, for things that can also be earned.
	  layer    can't be bought before this layer is reached.

	Rules that keep this fair, and inside Roblox's rules on paid random items:
	- Nothing sold is random. Bought critters are bound (record.bought): they can't be sold or
	  combined, because combining is a dice roll and they were paid for.
	- Never sell Coins or Feathers for Robux, and never let either buy a random result.
	- A pack's saving is worked out from the live prices of the single critters in it, which must
	  stay on sale. If the pack isn't cheaper, no saving shows. No made-up "was" prices.
	- Nothing sold gives Bounce, skips a Bounce gate or softens the drop rule.
]]

local ShopConfig = {}

export type Bought = { species: string, size: number, mutation: string? }

export type Product = {
	id: number,
	kind: "product" | "pass",
	name: string,
	robux: number,
	critters: { Bought }?,
	trail: string?,
	penSlots: number?,
	feathers: number?,
	layer: number?,
}

local ALPUFFA: Bought = { species = "Alpuffa", size = 3, mutation = "Sunny" }
local NIMBEE: Bought = { species = "Nimbee", size = 3, mutation = "Stormy" }
local FRILLOW: Bought = { species = "Frillow", size = 3, mutation = "Sunny" }
local DELTARAY: Bought = { species = "Deltaray", size = 3, mutation = "Stormy" }

ShopConfig.Products = {
	WelcomePack = { id = 0, kind = "product", name = "Welcome Pack", robux = 149, critters = { ALPUFFA, NIMBEE } },
	KitePack = {
		id = 0,
		kind = "product",
		name = "Kite Pack",
		robux = 249,
		critters = { FRILLOW, DELTARAY },
		layer = 2,
	},
	Alpuffa = { id = 0, kind = "product", name = "Big Sunny Alpuffa", robux = 149, critters = { ALPUFFA } },
	Nimbee = { id = 0, kind = "product", name = "Big Stormy Nimbee", robux = 99, critters = { NIMBEE } },
	Frillow = { id = 0, kind = "product", name = "Big Sunny Frillow", robux = 249, critters = { FRILLOW }, layer = 2 },
	Deltaray = {
		id = 0,
		kind = "product",
		name = "Big Stormy Deltaray",
		robux = 149,
		critters = { DELTARAY },
		layer = 2,
	},
	DoubleCoins = { id = 0, kind = "pass", name = "2× Coins", robux = 399 },
	DoubleTraining = { id = 0, kind = "pass", name = "2× Training", robux = 467 },
	PenSlot = { id = 0, kind = "product", name = "+1 pen slot", robux = 99, penSlots = 1, feathers = 30 },
	RibbonTrail = { id = 0, kind = "product", name = "Ribbon Trail", robux = 99, trail = "Ribbon", feathers = 40 },
	RaindropTrail = { id = 0, kind = "product", name = "Raindrop Trail", robux = 99, trail = "Raindrop", feathers = 40 },
	SparkTrail = { id = 0, kind = "product", name = "Spark Trail", robux = 99, trail = "Spark", feathers = 40 },
} :: { [string]: Product }

-- The one-time packs, cheapest floor first. A pack shows from the moment `from` is true until the
-- player reaches layer `untilLayer`, and can be bought once. Its pop-up waits longer, so it doesn't
-- interrupt the tutorial: until Climb Log chapter `popChapter` is finished, or until a critter caught
-- on layer `popBanked` has been brought home. `singles` are the products it bundles.
ShopConfig.Packs = {
	{
		key = "WelcomePack",
		singles = { "Alpuffa", "Nimbee" },
		-- After the first critter is brought home.
		delivered = 1,
		fromLayer = 1,
		untilLayer = 3,
		popChapter = 1,
		top = Color3.fromHex("8FD3F7"),
		bottom = Color3.fromHex("E6F6FF"),
	},
	{
		key = "KitePack",
		singles = { "Frillow", "Deltaray" },
		delivered = 1,
		fromLayer = 2,
		untilLayer = 4,
		popBanked = 2,
		top = Color3.fromHex("FFC58F"),
		bottom = Color3.fromHex("FFF0DA"),
	},
}
ShopConfig.Singles = { "Alpuffa", "Nimbee", "Frillow", "Deltaray" }

-- Most extra pen slots the shop offers, on top of the pen tier's own.
ShopConfig.MaxPenSlots = 4

-- What the passes multiply by.
ShopConfig.PassMultiplier = 2

-- The free daily gift: this many minutes of pen income, at least MinCoins. One per UTC day.
ShopConfig.Gift = { Minutes = 10, MinCoins = 100 }

-- How many receipts a save remembers, so one purchase is never given twice.
ShopConfig.ReceiptsKept = 100

-- Trails (server: ShopService hangs them on the character). Each strand is a Trail between two
-- points at x, half a `width` above and below y (studs from the middle of the body).
export type TrailLook = {
	key: string,
	product: string,
	name: string,
	icon: string,
	color: Color3,
	life: number,
	glow: number,
	fadeTo: Color3,
	strands: { { x: number, y: number, width: number } },
}
ShopConfig.Trails = {
	{
		key = "Ribbon",
		product = "RibbonTrail",
		name = "Ribbon Trail",
		icon = "ribbon",
		color = Color3.fromHex("F06BA8"),
		fadeTo = Color3.fromHex("FFD6EC"),
		life = 0.7,
		glow = 0.15,
		strands = { { x = 0, y = -0.2, width = 1.5 } },
	},
	{
		key = "Raindrop",
		product = "RaindropTrail",
		name = "Raindrop Trail",
		icon = "raindrops",
		color = Color3.fromHex("3C93DC"),
		fadeTo = Color3.fromHex("BFE3FF"),
		life = 0.5,
		glow = 0.2,
		strands = {
			{ x = -0.9, y = 0.6, width = 0.28 },
			{ x = 0, y = -0.9, width = 0.28 },
			{ x = 0.9, y = 0.1, width = 0.28 },
		},
	},
	{
		key = "Spark",
		product = "SparkTrail",
		name = "Spark Trail",
		icon = "bolt",
		color = Color3.fromHex("FFB000"),
		fadeTo = Color3.fromHex("FFD34D"),
		life = 0.4,
		glow = 0.4,
		strands = { { x = -0.7, y = -0.6, width = 0.55 }, { x = 0.7, y = -0.6, width = 0.55 } },
	},
} :: { TrailLook }

function ShopConfig.trail(key: string?): TrailLook?
	for _, trail in ShopConfig.Trails do
		if trail.key == key then
			return trail
		end
	end
	return nil
end

-- How much cheaper a pack is than its singles, in whole percent (rounded down, so it never claims
-- too much), or nil if it isn't cheaper or a price is missing.
function ShopConfig.saving(packPrice: number?, singlePrices: { number }, count: number): number?
	if not packPrice or #singlePrices < count then
		return nil
	end
	local sum = 0
	for _, price in singlePrices do
		sum += price
	end
	if sum <= 0 or packPrice >= sum then
		return nil
	end
	local percent = math.floor((1 - packPrice / sum) * 100)
	return if percent >= 1 then percent else nil
end

return ShopConfig
