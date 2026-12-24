--[[
	ShopService: the Shop's server side (docs/shop.md; what's sold: src/shared/ShopConfig).

	- Robux products: MarketplaceService.ProcessReceipt gives the goods, writes the receipt's id into
	  the player's save (data.receipts), and tells Roblox the purchase was given only once that save
	  has reached the DataStore. If anything fails, Roblox sends the receipt again later; the id in
	  the save stops it being given twice.
	- Passes: owned for good, so they're asked for on join and after a purchase, never saved. They
	  show as the player attributes CoinMultiplier (EconomyService) and TrainingMultiplier
	  (TrainingService).
	- Feathers: pen slots and trails can be earned instead of bought.
	- The daily gift, the one-time packs, and which trail is worn.

	Whatever was paid for is always given, even if the shop wouldn't offer it (a second pack from an
	old prompt): refusing a paid receipt would keep the player's Robux for nothing.

	Remotes.Shop (RemoteFunction), from the player's own device. Every answer is the state:
	  ("list")            -> state
	  ("buy", key)        -> state; state.prompt = { kind, id } if the device should open Roblox's
	                         purchase window (in Studio a product with no id is given at once)
	  ("feathers", key)   -> state, after paying with Feathers
	  ("gift")            -> state, after claiming the daily gift
	  ("wear", trail)     -> state, after wearing a trail ("" takes it off)
	  ("seen", pack)      -> state; the pack's one pop-up was shown
	  state = { loading = true }, or { layer, gift = { ready, alert, coins, resetsIn }, packs = { [key]: "open"
	          | "owned" | "closed" }, offer = pack key?, passes = { [key]: true }, trails = { [key]: true },
	          trail, penExtra, feathers, message = string? }
	Remotes.ShopChanged (RemoteEvent): (state).

	Studio: the Workspace attribute ShopReset = "packs", "gift" or "all" clears that part of every
	player's shop data ("all" also takes trails, extra slots and Shop critters away). It clears itself.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local ShopConfig = require(ReplicatedStorage.Shared.ShopConfig)
local Species = require(ReplicatedStorage.Shared.Species)
local CritterInventory = require(script.Parent.CritterInventory)
local EconomyService = require(script.Parent.EconomyService)
local PenService = require(script.Parent.PenService)
local PlayerData = require(script.Parent.PlayerData)
local QuestService = require(script.Parent.QuestService)

local ShopService = {}

local COOLDOWN = 0.25
local DAY = 86400
local LOAD_WAIT = 30 -- seconds a receipt waits for the player's save
local TRAIL_TAG = "PlayerTrail"
local PASS_ATTRIBUTE = { DoubleCoins = "CoinMultiplier", DoubleTraining = "TrainingMultiplier" }

local changedRemote: RemoteEvent
local passes: { [Player]: { [string]: boolean } } = {}
local lastAction: { [Player]: number } = {}
local keyOfProduct: { [number]: string } = {}
local packOf: { [string]: any } = {}
for key, product in ShopConfig.Products do
	if product.id ~= 0 and product.kind == "product" then
		keyOfProduct[product.id] = key
	end
end
for _, pack in ShopConfig.Packs do
	packOf[pack.key] = pack
end

local function today(): number
	return os.time() // DAY
end

-- Fills in and tidies data.shop (an older save has an empty table).
local function sanitize(data: PlayerData.Data)
	local shop = data.shop
	for _, name in { "packs", "seen", "trails" } do
		if type(shop[name]) ~= "table" then
			shop[name] = {}
		end
	end
	shop.giftDay = tonumber(shop.giftDay) or 0
	if type(shop.trail) ~= "string" or not shop.trails[shop.trail] then
		shop.trail = ""
	end
	data.penExtra = math.max(0, math.floor(data.penExtra))
end

local function dataOf(player: Player): PlayerData.Data?
	return if CritterInventory.ready(player) then PlayerData.get(player) else nil
end

---------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------

local function packStatus(data: PlayerData.Data, pack: any): string
	if data.shop.packs[pack.key] then
		return "owned"
	end
	local layer = data.highestLayerReached
	local open = data.delivered >= pack.delivered and layer >= pack.fromLayer and layer < pack.untilLayer
	return if open then "open" else "closed"
end

-- Whether an open pack's pop-up may show yet (ShopConfig.Packs).
local function popDue(player: Player, data: PlayerData.Data, pack: any): boolean
	if pack.popChapter and not QuestService.finishedChapter(data, pack.popChapter) then
		return false
	end
	if pack.popBanked then
		for _, record in CritterInventory.list(player) do
			local _, floor = Species.get(record.species)
			if not record.bought and floor and floor.layer == pack.popBanked then
				return true
			end
		end
		return false
	end
	return true
end

local function giftCoins(player: Player): number
	local gift = ShopConfig.Gift
	return math.floor(math.max(gift.MinCoins, EconomyService.incomeOf(player) * 60 * gift.Minutes))
end

function ShopService.state(player: Player, message: string?): { [string]: any }
	local data = dataOf(player)
	if not data then
		return { loading = true }
	end
	local packs = {}
	local offer: string? = nil
	for _, pack in ShopConfig.Packs do
		packs[pack.key] = packStatus(data, pack)
		if packs[pack.key] == "open" and not data.shop.seen[pack.key] and popDue(player, data, pack) then
			offer = offer or pack.key
		end
	end
	return {
		layer = data.highestLayerReached,
		gift = {
			ready = data.shop.giftDay ~= today(),
			-- The dock's "!" waits until a newcomer has brought a critter home.
			alert = data.shop.giftDay ~= today() and data.delivered > 0,
			coins = giftCoins(player),
			resetsIn = DAY - os.time() % DAY,
		},
		packs = packs,
		offer = offer,
		passes = table.clone(passes[player] or {}),
		trails = table.clone(data.shop.trails),
		trail = data.shop.trail,
		penExtra = data.penExtra,
		feathers = data.feathers,
		message = message,
	}
end

local function push(player: Player, message: string?)
	if player.Parent then
		changedRemote:FireClient(player, ShopService.state(player, message))
	end
end

---------------------------------------------------------------------------------------------
-- Trails
---------------------------------------------------------------------------------------------

local function hangTrail(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, child in root:GetChildren() do
		if child:GetAttribute(TRAIL_TAG) then
			child:Destroy()
		end
	end
	local data = dataOf(player)
	local look = ShopConfig.trail(data and data.shop.trail)
	if not look then
		return
	end
	local function attachment(x: number, y: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = "TrailPoint"
		a.Position = Vector3.new(x, y, 0.5)
		a:SetAttribute(TRAIL_TAG, true)
		a.Parent = root
		return a
	end
	for _, strand in look.strands do
		local trail = Instance.new("Trail")
		trail.Name = TRAIL_TAG
		trail.Attachment0 = attachment(strand.x, strand.y + strand.width / 2)
		trail.Attachment1 = attachment(strand.x, strand.y - strand.width / 2)
		trail.Color = ColorSequence.new(look.color, look.fadeTo)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, 0.2)
		trail.Lifetime = look.life
		trail.LightEmission = look.glow
		trail.LightInfluence = 1 - look.glow
		trail.FaceCamera = true
		trail.MinLength = 0.2
		trail:SetAttribute(TRAIL_TAG, true)
		trail:AddTag(TRAIL_TAG) -- PlayerTrails cuts it at a teleport
		trail.Parent = root
	end
end

---------------------------------------------------------------------------------------------
-- Giving what was bought
---------------------------------------------------------------------------------------------

local function describe(critter: ShopConfig.Bought): string
	return CritterRoll.describe({
		species = critter.species,
		size = critter.size,
		mutation = critter.mutation,
		bucket = "",
		surprise = false,
	})
end

-- Gives a product's goods. Doesn't yield, so they and the receipt always land in the same save.
-- Returns a line for the player.
local function give(player: Player, data: PlayerData.Data, key: string): string
	local product = ShopConfig.Products[key]
	local message = product.name .. " is yours!"
	if packOf[key] then
		data.shop.packs[key] = true
	end
	if product.critters then
		local names = {}
		for _, critter in product.critters do
			CritterInventory.addBought(player, critter)
			table.insert(names, describe(critter))
		end
		message = table.concat(names, " and ") .. " joined you!"
	end
	if product.trail then
		data.shop.trails[product.trail] = true
		data.shop.trail = product.trail
		hangTrail(player)
	end
	if product.penSlots then
		data.penExtra += product.penSlots
		PenService.refresh(player)
		message = "Your pen has one more slot!"
	end
	print(string.format("[Shop] %s got %s", player.Name, key))
	return message
end

type Receipt = { PlayerId: number, PurchaseId: string, ProductId: number }

-- Gives product `key` for this receipt, once. Returns true when it is safely saved.
local function fulfil(receipt: Receipt, key: string): boolean
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return false
	end
	local deadline = os.clock() + LOAD_WAIT
	while not dataOf(player) and player.Parent and os.clock() < deadline do
		task.wait(0.2)
	end
	local data = dataOf(player)
	if not data or not PlayerData.canStore(player) then
		return false
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if not table.find(data.receipts, purchaseId) then
		sanitize(data)
		-- The id goes in first: if giving fails halfway, a retry must not give the first half again.
		table.insert(data.receipts, purchaseId)
		while #data.receipts > ShopConfig.ReceiptsKept do
			table.remove(data.receipts, 1)
		end
		push(player, give(player, data, key))
	end
	return PlayerData.storeReceipt(player, purchaseId)
end

local function processReceipt(receipt: Receipt): Enum.ProductPurchaseDecision
	local key = keyOfProduct[receipt.ProductId]
	if not key then
		warn("[Shop] a receipt for a product that isn't in ShopConfig: " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, result = pcall(fulfil, receipt, key)
	if not ok then
		warn("[Shop] couldn't give " .. key .. ": " .. tostring(result))
	end
	return if ok and result
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

---------------------------------------------------------------------------------------------
-- Passes
---------------------------------------------------------------------------------------------

local function setPass(player: Player, key: string)
	local mine = passes[player]
	if not mine or mine[key] then
		return
	end
	mine[key] = true
	player:SetAttribute(PASS_ATTRIBUTE[key], ShopConfig.PassMultiplier)
	print(string.format("[Shop] %s has %s", player.Name, key))
end

-- Asks Roblox whether the player owns a pass; nil if it couldn't say.
local function askPass(player: Player, id: number): boolean?
	local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
	return if ok then owned == true else nil
end

local function loadPasses(player: Player)
	for key, product in ShopConfig.Products do
		if product.kind == "pass" and product.id ~= 0 then
			task.spawn(function()
				for attempt = 1, 5 do
					local owned = askPass(player, product.id)
					if not player.Parent then
						return
					elseif owned ~= nil then
						if owned then
							setPass(player, key)
							push(player)
						end
						return
					end
					task.wait(2 ^ attempt)
				end
				warn("[Shop] couldn't check " .. key .. " for " .. player.Name)
			end)
		end
	end
end

-- The finished event comes from the player's device, so ownership is checked with Roblox too. That
-- answer can lag a moment behind the purchase.
local function onPassPrompt(player: Player, id: number, purchased: boolean)
	if not purchased then
		return
	end
	for key, product in ShopConfig.Products do
		if product.kind == "pass" and product.id == id and id ~= 0 then
			for attempt = 1, 6 do
				local ok, ownership = pcall(function()
					return (MarketplaceService :: any):GetPassOwnershipAsync(player, id)
				end)
				if (ok and type(ownership) == "table" and ownership.Owned) or askPass(player, id) then
					setPass(player, key)
					push(player, product.name .. " is on!")
					return
				end
				task.wait(attempt)
				if not player.Parent then
					return
				end
			end
			push(player, "Your pass will turn on when you rejoin")
		end
	end
end

---------------------------------------------------------------------------------------------
-- What the player asks for
---------------------------------------------------------------------------------------------

-- Why this product can't be bought now, or nil.
local function refusal(player: Player, data: PlayerData.Data, key: string): string?
	local product = ShopConfig.Products[key]
	local pack = packOf[key]
	if pack then
		local status = packStatus(data, pack)
		if status ~= "open" then
			return if status == "owned" then "You already have this pack" else "This pack isn't on offer now"
		end
	end
	if product.layer and data.highestLayerReached < product.layer then
		return "Climb higher to unlock this"
	elseif product.trail and data.shop.trails[product.trail] then
		return "You already have this trail"
	elseif product.penSlots and data.penExtra >= ShopConfig.MaxPenSlots then
		return "Your pen has every extra slot"
	elseif product.kind == "pass" and passes[player] and passes[player][key] then
		return "You already have this"
	end
	return nil
end

local function buy(player: Player, data: PlayerData.Data, key: string): { [string]: any }
	local product = ShopConfig.Products[key]
	local why = refusal(player, data, key)
	if why then
		return ShopService.state(player, why)
	end
	if product.id ~= 0 then
		local state = ShopService.state(player)
		state.prompt = { kind = product.kind, id = product.id }
		return state
	end
	if not RunService:IsStudio() then
		return ShopService.state(player, "Coming soon")
	end
	-- Studio, before the product exists on Roblox: a free test purchase down the same path.
	if product.kind == "pass" then
		setPass(player, key)
		return ShopService.state(player, "TEST: " .. product.name .. " is on until you stop playing")
	end
	fulfil({ PlayerId = player.UserId, PurchaseId = "studio-" .. HttpService:GenerateGUID(false), ProductId = 0 }, key)
	return ShopService.state(player)
end

local function payFeathers(player: Player, data: PlayerData.Data, key: string): string
	local product = ShopConfig.Products[key]
	local price = product.feathers
	if not price then
		return "That can't be bought with Feathers"
	end
	local why = refusal(player, data, key)
	if why then
		return why
	end
	if not QuestService.spendFeathers(player, price, "shop " .. key) then
		return string.format("You need %d more Feathers", price - data.feathers)
	end
	return give(player, data, key)
end

local function claimGift(player: Player, data: PlayerData.Data): string
	if data.shop.giftDay == today() then
		return "Come back tomorrow for the next gift"
	end
	local coins = giftCoins(player)
	data.shop.giftDay = today()
	EconomyService.add(player, coins, "daily gift")
	return "Daily gift claimed!"
end

local function onInvoke(player: Player, action: unknown, key: unknown): any
	local data = dataOf(player)
	if not data or action == "list" then
		return ShopService.state(player)
	end
	local now = os.clock()
	if now - (lastAction[player] or 0) < COOLDOWN then
		return ShopService.state(player)
	end
	lastAction[player] = now
	if action == "gift" then
		return ShopService.state(player, claimGift(player, data))
	end
	if type(key) ~= "string" then
		return ShopService.state(player)
	end
	if action == "seen" and packOf[key] then
		data.shop.seen[key] = true
	elseif action == "wear" and (key == "" or data.shop.trails[key]) then
		data.shop.trail = key
		hangTrail(player)
	elseif action == "buy" and ShopConfig.Products[key] then
		return buy(player, data, key)
	elseif action == "feathers" and ShopConfig.Products[key] then
		return ShopService.state(player, payFeathers(player, data, key))
	end
	return ShopService.state(player)
end

-- Studio only: see the top of this file.
local function watchReset()
	workspace:GetAttributeChangedSignal("ShopReset"):Connect(function()
		local what = workspace:GetAttribute("ShopReset")
		if type(what) ~= "string" or what == "" then
			return
		end
		workspace:SetAttribute("ShopReset", nil)
		for _, player in Players:GetPlayers() do
			local data = dataOf(player)
			if not data then
				continue
			end
			if what == "packs" or what == "all" then
				data.shop.packs, data.shop.seen = {}, {}
			end
			if what == "gift" or what == "all" then
				data.shop.giftDay = 0
			end
			if what == "all" then
				data.shop.trails, data.shop.trail = {}, ""
				data.penExtra = 0
				for _, record in table.clone(data.critters) do
					if record.bought then
						CritterInventory.remove(player, record.id)
					end
				end
				hangTrail(player)
				PenService.refresh(player)
			end
			push(player)
		end
	end)
end

function ShopService.start(remotes: Folder)
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Shop"
	remote.OnServerInvoke = onInvoke
	remote.Parent = remotes
	changedRemote = Instance.new("RemoteEvent")
	changedRemote.Name = "ShopChanged"
	changedRemote.Parent = remotes

	MarketplaceService.ProcessReceipt = processReceipt :: any
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassPrompt)

	PlayerData.onLoaded(function(player, data)
		sanitize(data)
		hangTrail(player)
		push(player)
	end)
	-- A first delivery opens the Welcome Pack, and one from floor 2 lets the Kite Pack pop up. (The delivery is counted just after the critter is added.)
	CritterInventory.Added:Connect(function(player, record)
		if not record.bought then
			task.defer(push, player)
		end
	end)

	QuestService.ChapterDone:Connect(push)

	local function onPlayer(player: Player)
		passes[player] = {}
		player.CharacterAdded:Connect(function(character)
			if character:WaitForChild("HumanoidRootPart", 10) and player.Character == character then
				hangTrail(player)
			end
		end)
		player:GetAttributeChangedSignal("HighestLayerReached"):Connect(function()
			push(player)
		end)
		loadPasses(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		passes[player] = nil
		lastAction[player] = nil
	end)

	if RunService:IsStudio() then
		watchReset()
	end
end

return ShopService
