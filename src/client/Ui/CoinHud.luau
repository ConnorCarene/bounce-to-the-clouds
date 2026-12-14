--[[
	CoinHud: the Coins counter, top left under Roblox's menu buttons (design-plan.md §7: Coins
	with abbreviated numbers, 12.4K). Shows the balance and the current income ("+6/s"), both
	from the player's attributes Coins and CoinsPerSecond (set by EconomyService). Counts up
	smoothly between payouts. Placeholder look until the real HUD.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Income = require(ReplicatedStorage.Shared.Income)

local CoinHud = {}

local INK = Color3.fromRGB(70, 60, 30)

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
	amount.Size = UDim2.new(1, -54, 0, 30)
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

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The real balance only changes once a second; count up between payouts so it feels alive.
	local shown = 0
	local lastReal = -1
	local sinceReal = 0
	RunService.Heartbeat:Connect(function(dt)
		local real = player:GetAttribute("Coins")
		local perSecond = player:GetAttribute("CoinsPerSecond") or 0
		if type(real) ~= "number" then
			return
		end
		if real ~= lastReal then
			lastReal = real
			sinceReal = 0
		else
			sinceReal += dt
		end
		-- Never run ahead of the next payout, and never go below the real balance.
		shown = real + math.floor(perSecond * math.min(sinceReal, 1))
		amount.Text = Income.format(shown)
		rate.Text = if perSecond > 0
			then "+" .. Income.format(perSecond) .. "/s"
			else "Put critters in your pen to earn"
	end)
end

return CoinHud
