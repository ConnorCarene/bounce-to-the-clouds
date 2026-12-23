--[[
	TradeService: selling critters for Coins and combining identical ones into a bigger one
	(rules in src/shared/CritterTrade, numbers in Config.Trade, docs/sell-combine.md).

	PenService calls these from Remotes.CritterPen, then redraws the pen. Neither function yields,
	so the critters and the Coins always change together and no save can catch them halfway.

	A combine changes the kept critter's record in place (same id, one size up), so a pen critter
	keeps its slot, and a combine never counts as a catch for quests or auto-fills the pen.

	Studio: the Workspace attribute CombineForce ("win" or "fail") fixes the result until cleared.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterTrade = require(ReplicatedStorage.Shared.CritterTrade)
local Income = require(ReplicatedStorage.Shared.Income)
local CritterInventory = require(script.Parent.CritterInventory)
local EconomyService = require(script.Parent.EconomyService)
local PlayerData = require(script.Parent.PlayerData)

local TradeService = {}

export type CombineResult = {
	success: boolean,
	id: number, -- the critter the player kept
	species: string,
	size: number, -- its size now
	mutation: string?,
}

local rng = Random.new()

local function rollWins(chance: number): boolean
	local force = if RunService:IsStudio() then workspace:GetAttribute("CombineForce") else nil
	if force == "win" or force == "fail" then
		return force == "win"
	end
	return rng:NextNumber() < chance
end

-- Sells `count` critters of the same kind as critter `id`. Only spares: pen critters are safe.
-- Returns a message for the player and whether anything was sold.
function TradeService.sell(player: Player, id: number, count: number): (string, boolean)
	local data = PlayerData.get(player)
	local record = CritterInventory.get(player, id)
	if not data or not record then
		return "You don't have that critter", false
	end
	if record.bought then
		return "Critters from the Shop can't be sold", false
	end
	if table.find(data.pen, id) then
		return "Take it out of your pen first", false
	end
	local spares = CritterTrade.spares(data.critters, data.pen, record)
	if count < 1 or count > #spares then
		return "You don't have that many to sell", false
	end
	local name = CritterInventory.describe(record)
	local total = CritterTrade.price(record) * count
	if not EconomyService.add(player, total, string.format("sold %d %s", count, name)) then
		return "Still loading your Coins...", false
	end
	-- The asked-for one goes last, so the menu stays on it while copies remain.
	table.remove(spares, table.find(spares, id))
	table.insert(spares, id)
	for i = 1, count do
		CritterInventory.remove(player, spares[i])
	end
	local what = if count == 1 then name else string.format("%d× %s", count, name)
	return string.format("Sold %s for %s Coins", what, Income.format(total)), true
end

-- Combines Config.Trade.CombineCount critters of the same kind as critter `id`. Works or not, the
-- player keeps one. Returns the result, or nil and why it couldn't be tried.
function TradeService.combine(player: Player, id: number): (CombineResult?, string?)
	local data = PlayerData.get(player)
	local record = CritterInventory.get(player, id)
	if not data or not record then
		return nil, "You don't have that critter"
	end
	local chance = CritterTrade.chance(record.size)
	if not chance then
		return nil, "It's already the biggest size"
	end
	if record.bought then
		return nil, "Critters from the Shop can't be combined"
	end
	local ids = CritterTrade.pick(data.critters, data.pen, record)
	if not ids then
		return nil, string.format("You need %d the same to combine", Config.Trade.CombineCount)
	end
	local name = CritterInventory.describe(record)
	local success = rollWins(chance)
	for i = 2, #ids do
		local slot = table.find(data.pen, ids[i])
		if slot then
			data.pen[slot] = 0
		end
		CritterInventory.remove(player, ids[i])
	end
	local kept = CritterInventory.get(player, ids[1]) :: CritterInventory.Record
	if success then
		CritterInventory.grow(player, kept.id)
	end
	print(
		string.format(
			"[Trade] %s combined %d %s at %d%%: %s",
			player.Name,
			#ids,
			name,
			math.round(chance * 100),
			if success then CritterInventory.describe(kept) else "failed, kept 1"
		)
	)
	return {
		success = success,
		id = kept.id,
		species = kept.species,
		size = kept.size,
		mutation = kept.mutation,
	},
		nil
end

return TradeService
