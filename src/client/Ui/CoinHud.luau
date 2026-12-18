--[[
	CoinHud: the Coins counter, top left under Roblox's menu buttons (design-plan.md §7: Coins
	with abbreviated numbers, 12.4K). Shows the balance and the current income ("+6/s"), both
	from the player's attributes Coins and CoinsPerSecond (set by EconomyService). Every payout
	(once a second) pops "+N" under the balance. Feathers (the Feathers attribute, set by
	QuestService) show at the top right of the box. Placeholder look until the real HUD.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Income = require(ReplicatedStorage.Shared.Income)
local UiIcons = require(script.Parent.UiIcons)

local CoinHud = {}

local INK = Color3.fromRGB(70, 60, 30)
-- How a "+N" popup drifts under the balance and fades (shorter than a payout, so they never pile up).
local POP_TWEEN = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function CoinHud.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CoinHud"
	gui.ResetOnSpawn = false

	local box = Instance.new("Frame")
	box.Name = "Coins"
	box.Position = UDim2.fromOffset(10, 8)
	box.Size = UDim2.fromOffset(230, 56)
	box.BackgroundColor3 = Color3.fromRGB(255, 236, 150)
	box.BorderSizePixel = 0
	box.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(214, 160, 40)
	stroke.Thickness = 2
	stroke.Parent = box

	-- A drawn coin: Roblox has no glyph for the coin emoji, so it showed as an empty box.
	local coin = Instance.new("Frame")
	coin.Name = "Icon"
	coin.Position = UDim2.fromOffset(12, 7)
	coin.Size = UDim2.fromOffset(26, 26)
	coin.BackgroundColor3 = Color3.fromRGB(255, 200, 40)
	coin.BorderSizePixel = 0
	coin.Parent = box
	local coinCorner = Instance.new("UICorner")
	coinCorner.CornerRadius = UDim.new(0.5, 0)
	coinCorner.Parent = coin
	local coinStroke = Instance.new("UIStroke")
	coinStroke.Color = Color3.fromRGB(190, 130, 20)
	coinStroke.Thickness = 2
	coinStroke.Parent = coin
	local coinMark = Instance.new("TextLabel")
	coinMark.BackgroundTransparency = 1
	coinMark.Size = UDim2.fromScale(1, 1)
	coinMark.Font = Enum.Font.GothamBlack
	coinMark.TextSize = 16
	coinMark.TextColor3 = Color3.fromRGB(190, 130, 20)
	coinMark.Text = "C"
	coinMark.Parent = coin

	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.BackgroundTransparency = 1
	amount.Position = UDim2.fromOffset(46, 4)
	amount.Size = UDim2.new(1, -124, 0, 30)
	amount.Font = Enum.Font.GothamBlack
	amount.TextSize = 26
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.TextColor3 = INK
	amount.Text = "0"
	amount.Parent = box

	local rate = Instance.new("TextLabel")
	rate.Name = "Rate"
	rate.BackgroundTransparency = 1
	rate.Position = UDim2.fromOffset(46, 32)
	rate.Size = UDim2.new(1, -54, 0, 18)
	rate.Font = Enum.Font.GothamBold
	rate.TextSize = 15
	rate.TextXAlignment = Enum.TextXAlignment.Left
	rate.TextColor3 = Color3.fromRGB(120, 100, 40)
	rate.Text = "Put critters in your pen to earn"
	rate.Parent = box

	-- Feathers: icon + count, top right of the box.
	local feathers = Instance.new("TextLabel")
	feathers.Name = "Feathers"
	feathers.BackgroundTransparency = 1
	feathers.AnchorPoint = Vector2.new(1, 0)
	feathers.Position = UDim2.new(1, -10, 0, 6)
	feathers.Size = UDim2.fromOffset(52, 26)
	feathers.Font = Enum.Font.GothamBlack
	feathers.TextSize = 18
	feathers.TextXAlignment = Enum.TextXAlignment.Left
	feathers.TextColor3 = Color3.fromRGB(40, 95, 150)
	feathers.Text = "0"
	feathers.Parent = box
	local featherIcon = UiIcons.make("feather")
	featherIcon.AnchorPoint = Vector2.new(1, 0.5)
	featherIcon.Position = UDim2.new(0, -2, 0.5, 0)
	featherIcon.Size = UDim2.fromOffset(22, 22)
	featherIcon.Parent = feathers
	local function refreshFeathers()
		local n = player:GetAttribute("Feathers")
		feathers.Text = if type(n) == "number" then Income.format(n) else "0"
	end
	player:GetAttributeChangedSignal("Feathers"):Connect(refreshFeathers)
	refreshFeathers()

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Each payout (once a second) updates the balance and pops "+N" just under the box, which
	-- drifts down and fades. Any other gain (an index reward) pops the same way.
	local function popup(gain: number)
		local pop = Instance.new("TextLabel")
		pop.Name = "Gain"
		pop.BackgroundTransparency = 1
		pop.AnchorPoint = Vector2.new(0, 0)
		pop.Position = UDim2.new(0, 46, 1, 2)
		pop.Size = UDim2.fromOffset(180, 26)
		pop.Font = Enum.Font.GothamBlack
		pop.TextSize = 22
		pop.TextXAlignment = Enum.TextXAlignment.Left
		pop.TextColor3 = Color3.fromRGB(255, 214, 60)
		pop.TextStrokeColor3 = Color3.fromRGB(120, 80, 10)
		pop.TextStrokeTransparency = 0.2
		pop.Text = "+" .. Income.format(gain)
		pop.Parent = box
		local tween = TweenService:Create(pop, POP_TWEEN, {
			Position = UDim2.new(0, 46, 1, 24),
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
		rate.Text = if perSecond > 0
			then "+" .. Income.format(perSecond) .. "/s"
			else "Put critters in your pen to earn"
	end
	player:GetAttributeChangedSignal("Coins"):Connect(refresh)
	player:GetAttributeChangedSignal("CoinsPerSecond"):Connect(refresh)
	refresh()
end

return CoinHud
