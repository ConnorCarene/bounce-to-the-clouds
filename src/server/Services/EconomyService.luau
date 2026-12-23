--[[
	EconomyService: Coins, the soft currency (design-plan.md §4 "Currencies"), and nest income.

	Coins live in the save (PlayerData: data.coins), so they persist with everything else. Every
	Config.Economy.TickSeconds the service pays each loaded player the income of their earning
	critters (the pen's, or every one with EarnFrom = "All"), worked out by the shared Income
	module. Whole Coins are added; the leftover fraction carries to the next tick (not saved: at
	most one Coin is lost per session). Income only runs while the player is in the game.

	The player shows it through attributes, which the client HUD (src/client/Ui/CoinHud) reads:
	  Coins            the balance
	  CoinsPerSecond   current income
	and the "Coins" leaderstat.

	Other services change Coins only through this module, so the HUD and leaderstat stay in step:
	  EconomyService.get(player) -> number
	  EconomyService.add(player, amount, reason?) -> boolean       false until the save has loaded
	  EconomyService.trySpend(player, amount, reason?) -> boolean  false if they can't afford it
	  EconomyService.incomeOf(player) -> number                     Coins per second right now

	Studio: set the Workspace attribute CoinsSet (a number, e.g. 4.2e18) to set every player's Coins.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Income = require(ReplicatedStorage.Shared.Income)
local CritterInventory = require(script.Parent.CritterInventory)
local PlayerData = require(script.Parent.PlayerData)

local EconomyService = {}

-- Fraction of a Coin earned but not yet paid, per player.
local carry: { [Player]: number } = {}

-- A StringValue showing "12.4Qi": an IntValue overflows past ~9.2 quintillion, and a
-- NumberValue shows 1.2e+19 on the leaderboard.
local function stat(player: Player): StringValue
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	local value = folder:FindFirstChild("Coins") :: StringValue?
	if not value then
		local created = Instance.new("StringValue")
		created.Name = "Coins"
		created.Parent = folder
		value = created
	end
	return value :: StringValue
end

local function show(player: Player, coins: number)
	player:SetAttribute("Coins", coins)
	stat(player).Value = Income.format(coins)
end

-- The critters that earn for this player right now.
local function earners(player: Player, data: PlayerData.Data): { CritterInventory.Record }
	if Config.Economy.EarnFrom == "All" then
		return data.critters
	end
	local list = {}
	for _, id in data.pen do
		local record = id ~= 0 and CritterInventory.get(player, id)
		if record then
			table.insert(list, record)
		end
	end
	return list
end

-- The 2x Coins pass (ShopService sets the attribute).
local function boost(player: Player): number
	return tonumber(player:GetAttribute("CoinMultiplier")) or 1
end

function EconomyService.get(player: Player): number
	local data = PlayerData.get(player)
	return if data then data.coins else 0
end

function EconomyService.incomeOf(player: Player): number
	local data = PlayerData.get(player)
	if not data or not CritterInventory.ready(player) then
		return 0
	end
	return Income.total(earners(player, data)) * boost(player)
end

function EconomyService.add(player: Player, amount: number, reason: string?): boolean
	local data = PlayerData.get(player)
	if not data or amount ~= amount or amount < 0 or amount == math.huge then
		return false
	end
	data.coins = math.floor(data.coins + amount)
	show(player, data.coins)
	if reason then
		print(
			string.format(
				"[Economy] %s +%s Coins (%s), now %s",
				player.Name,
				Income.format(amount),
				reason,
				Income.format(data.coins)
			)
		)
	end
	return true
end

function EconomyService.trySpend(player: Player, amount: number, reason: string?): boolean
	local data = PlayerData.get(player)
	amount = math.floor(amount)
	if not data or amount < 0 or data.coins < amount then
		return false
	end
	data.coins -= amount
	show(player, data.coins)
	print(
		string.format(
			"[Economy] %s -%s Coins (%s), now %s",
			player.Name,
			Income.format(amount),
			reason or "spent",
			Income.format(data.coins)
		)
	)
	return true
end

local function payAll(seconds: number)
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data and CritterInventory.ready(player) then
			local rate = Income.total(earners(player, data)) * boost(player)
			if player:GetAttribute("CoinsPerSecond") ~= rate then
				player:SetAttribute("CoinsPerSecond", rate)
			end
			local owed = (carry[player] or 0) + rate * seconds
			local whole = math.floor(owed)
			carry[player] = owed - whole
			if whole > 0 then
				data.coins += whole
				show(player, data.coins)
			end
		end
	end
end

-- Studio only: the Workspace attribute CoinsSet (a number) sets every player's Coins, saved, to
-- test big numbers and prices. It clears itself.
local function watchCoinsSet()
	workspace:GetAttributeChangedSignal("CoinsSet"):Connect(function()
		local value = tonumber(workspace:GetAttribute("CoinsSet"))
		if not value then
			return
		end
		workspace:SetAttribute("CoinsSet", nil)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data and value == value and value >= 0 then
				data.coins = math.floor(value)
				show(player, data.coins)
				print(string.format("[Economy] %s Coins set to %s", player.Name, Income.format(data.coins)))
			end
		end
	end)
end

function EconomyService.start()
	if RunService:IsStudio() then
		watchCoinsSet()
	end
	PlayerData.onLoaded(function(player, data)
		if type(data.coins) ~= "number" or data.coins ~= data.coins or data.coins < 0 or data.coins == math.huge then
			data.coins = 0
		end
		data.coins = math.floor(data.coins)
		carry[player] = 0
		show(player, data.coins)
		player:SetAttribute("CoinsPerSecond", EconomyService.incomeOf(player))
	end)
	Players.PlayerRemoving:Connect(function(player)
		carry[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Economy.TickSeconds)
			-- A fixed payout per tick, so each "+N" popup matches the "+N/s" line exactly.
			payAll(Config.Economy.TickSeconds)
		end
	end)
end

return EconomyService
