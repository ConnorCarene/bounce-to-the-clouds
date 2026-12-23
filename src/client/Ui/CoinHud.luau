--[[
	CoinHud: the Coins counter and the Feathers counter, top left under Roblox's menu buttons
	(design-plan.md §7: Coins with abbreviated numbers, 12.4K). Coins shows the balance and the
	current income ("+6/s"), both from the player's attributes Coins and CoinsPerSecond (set by
	EconomyService). Every payout (once a second) pops "+N" under the balance. Feathers follows the
	Feathers attribute (QuestService), except while a golden feather is still on its way to it
	(holdFeathers, landFeathers: Visuals/FeatherCutscene).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Income = require(ReplicatedStorage.Shared.Income)
local UiKit = require(script.Parent.UiKit)

local CoinHud = {}

-- How a "+N" popup drifts under the balance and fades (shorter than a payout, so they never pile up).
local POP_TWEEN = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LAND_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local COINS_WIDTH, FEATHERS_WIDTH, HEIGHT, GAP = 150, 76, 48, 12

local featherBox: Frame? = nil
local featherPop: UIScale? = nil
local refreshFeathers: (() -> ())? = nil
local onTheWay = 0

-- The Feathers counter on screen, for something to fly to.
function CoinHud.featherBox(): Frame?
	return featherBox
end

-- Leaves `amount` Feathers off the count until landFeathers(amount). (The server has paid them by now.)
function CoinHud.holdFeathers(amount: number)
	onTheWay += amount
	if refreshFeathers then
		refreshFeathers()
	end
end

function CoinHud.landFeathers(amount: number)
	onTheWay = math.max(onTheWay - amount, 0)
	if refreshFeathers then
		refreshFeathers()
	end
	if featherPop then
		featherPop.Scale = 1.25
		TweenService:Create(featherPop, LAND_TWEEN, { Scale = 1 }):Play()
	end
end

function CoinHud.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("CoinHud")
	local row = UiKit.make("Frame", {
		Name = "Counters",
		Position = UDim2.fromOffset(13, 8),
		Size = UDim2.fromOffset(COINS_WIDTH + GAP + FEATHERS_WIDTH, HEIGHT),
		Parent = gui,
	})
	local scale = UiKit.make("UIScale", { Parent = row })
	UiKit.onViewport(function(view: Vector2)
		scale.Scale = UiKit.hudScale(view)
	end)

	local box, coinPlate = UiKit.plate({
		Name = "Coins",
		Size = UDim2.fromOffset(COINS_WIDTH, HEIGHT),
		Parent = row,
	})
	UiKit.icon("coin", 46, nil, nil, { Position = UDim2.fromOffset(0, 1), Parent = coinPlate })
	local amount = UiKit.text({
		Name = "Amount",
		Position = UDim2.fromOffset(52, 3),
		Size = UDim2.new(1, -60, 0, 25),
		FontFace = UiKit.TITLE,
		TextSize = 22,
		Text = "0",
		Parent = coinPlate,
	})
	local rate = UiKit.text({
		Name = "Rate",
		Position = UDim2.fromOffset(52, 27),
		Size = UDim2.new(1, -56, 0, 15),
		TextSize = 14,
		TextColor3 = UiKit.GREEN_DARK,
		Text = "Fill your pen!",
		Parent = coinPlate,
	})

	local featherHolder, featherPlate = UiKit.plate({
		Name = "Feathers",
		Position = UDim2.fromOffset(COINS_WIDTH + GAP, 0),
		Size = UDim2.fromOffset(FEATHERS_WIDTH, HEIGHT),
		Parent = row,
	})
	UiKit.icon("feather", 30, nil, nil, { Position = UDim2.fromOffset(5, 9), Parent = featherPlate })
	local feathers = UiKit.text({
		Name = "Count",
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -40, 1, 0),
		FontFace = UiKit.TITLE,
		TextSize = 18,
		TextColor3 = Color3.fromHex("1A5593"),
		Text = "0",
		Parent = featherPlate,
	})
	featherBox = featherHolder
	featherPop = UiKit.make("UIScale", { Parent = featherHolder })
	local function showFeathers()
		local n = player:GetAttribute("Feathers")
		feathers.Text = if type(n) == "number" then Income.format(math.max(n - onTheWay, 0)) else "0"
	end
	refreshFeathers = showFeathers
	player:GetAttributeChangedSignal("Feathers"):Connect(showFeathers)
	showFeathers()

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Each payout (once a second) updates the balance and pops "+N" just under the box, which
	-- drifts down and fades. Any other gain (an index reward) pops the same way.
	local function popup(gain: number)
		local pop = UiKit.text({
			Name = "Gain",
			Position = UDim2.new(0, 52, 1, 7),
			FontFace = UiKit.TITLE,
			TextSize = 18,
			TextColor3 = Color3.fromHex("FFD75A"),
			TextStrokeColor3 = Color3.fromHex("5A3A08"),
			TextStrokeTransparency = 0.1,
			Text = "+" .. Income.format(gain),
			Parent = box,
		})
		local tween = TweenService:Create(pop, POP_TWEEN, {
			Position = UDim2.new(0, 52, 1, 18),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		tween.Completed:Connect(function()
			pop:Destroy()
		end)
		tween:Play()
	end

	local last: number? = nil
	local function refresh()
		local coins = player:GetAttribute("Coins")
		local perSecond = player:GetAttribute("CoinsPerSecond") or 0
		if type(coins) == "number" then
			amount.Text = Income.format(coins)
			if last and coins > last then
				local gain = coins - last
				-- Past ~9 quadrillion a number can't hold every whole Coin, so the balance moves in
				-- rounded steps (4.2Qi + 8,441 lands 8,192 higher). A payout within that rounding
				-- of the income shows as the income, so the popup still matches the +N/s line.
				if math.abs(gain - perSecond) <= coins * 2 ^ -51 then
					gain = perSecond
				end
				popup(gain)
			end
			last = coins
		end
		rate.Text = if perSecond > 0 then "+" .. Income.format(perSecond) .. "/s" else "Fill your pen!"
	end
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("CoinsPerSecond"):Connect(refresh)
	refresh()
end

return CoinHud
