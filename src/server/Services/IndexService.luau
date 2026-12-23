--[[
	IndexService: the critter index (collection book). Every species (shared/Species) has a slot,
	grouped by floor. A species is found the first time one is delivered home; the index remembers
	how many were delivered, the biggest size and which mutations (PlayerData: data.index, saved).
	Saves from before the index fill it in from the critters already owned (PlayerData.migrate).

	A floor whose species are all found has a reward to claim once (Species.FLOORS[i].reward, saved
	in data.indexClaimed). For now the reward is Coins only (EconomyService).

	Remotes.CritterIndex (RemoteFunction), from the player's device (the Index menu):
	  ("get")           -> state
	  ("claim", layer)  -> state, after claiming that floor's reward if it's complete
	  state = { loading = true } until the save has loaded, then
	    { found = n, total = n, coins = n, message = string?,
	      floors = { { layer, name, reached, found, total, claimed, complete, reward = { coins },
	                   species = { { name = string?, shape = string?, rarity, family, found, comingSoon,
	                                 delivered?, bestSize?, mutations? }, ... } }, ... } }
	  An unfound species has no name (the client shows ???), only `shape`, the model its
	  silhouette is drawn from.
	Remotes.CritterIndexChanged (RemoteEvent) tells the device to refresh an open index.

	Studio: set the Workspace attribute IndexGive to a species name ("Dandelune"), a floor
	("floor 1") or "all" to mark it found for every player, as if delivered (a Tiny, no mutation).
	Species with no spawn yet (comingSoon) can be found this way, so a floor can be completed and
	its reward tested.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Species = require(ReplicatedStorage.Shared.Species)
local CritterInventory = require(script.Parent.CritterInventory)
local EconomyService = require(script.Parent.EconomyService)
local Income = require(ReplicatedStorage.Shared.Income)
local PlayerData = require(script.Parent.PlayerData)

local IndexService = {}

local CLAIM_COOLDOWN = 0.5

local changedRemote: RemoteEvent
local toastRemote: RemoteEvent?
local lastClaim: { [Player]: number } = {}

local function floorKey(layer: number): string
	return "L" .. layer
end

local function floorState(data: PlayerData.Data, floor: Species.Floor)
	local list = {}
	local found = 0
	for _, info in floor.species do
		local entry = data.index[info.name]
		if entry then
			found += 1
			local mutations = {}
			for name, yes in entry.mutations do
				if yes then
					table.insert(mutations, name)
				end
			end
			table.insert(list, {
				name = info.name,
				rarity = info.rarity,
				found = true,
				comingSoon = info.comingSoon == true,
				family = info.family,
				delivered = entry.delivered,
				bestSize = entry.bestSize,
				mutations = mutations,
			})
		else
			table.insert(list, {
				rarity = info.rarity,
				family = info.family,
				found = false,
				shape = info.name, -- which model to draw the silhouette from (not shown as text)
				comingSoon = info.comingSoon == true,
			})
		end
	end
	return {
		layer = floor.layer,
		name = floor.name,
		family = floor.family,
		reached = floor.layer <= data.highestLayerReached or found > 0,
		found = found,
		total = #floor.species,
		complete = found == #floor.species,
		claimed = data.indexClaimed[floorKey(floor.layer)] == true,
		reward = floor.reward,
		species = list,
	}
end

function IndexService.state(player: Player, message: string?)
	local data = PlayerData.get(player)
	if not data or not CritterInventory.ready(player) then
		return { loading = true }
	end
	local floors = {}
	local found = 0
	for _, floor in Species.FLOORS do
		local f = floorState(data, floor)
		found += f.found
		table.insert(floors, f)
	end
	return { floors = floors, found = found, total = Species.total(), coins = data.coins, message = message }
end

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

-- Claims a complete floor's reward. Returns a message for the player.
local function claim(player: Player, layer: any): string
	local data = PlayerData.get(player)
	if not data then
		return "Still loading..."
	end
	local floor = type(layer) == "number" and Species.floor(layer)
	if not floor then
		return "That floor doesn't exist"
	end
	local key = floorKey(floor.layer)
	if data.indexClaimed[key] then
		return "Already claimed"
	end
	local state = floorState(data, floor)
	if not state.complete then
		return string.format("Find every %s critter first (%d/%d)", floor.name, state.found, state.total)
	end
	data.indexClaimed[key] = true
	EconomyService.add(player, floor.reward.coins)
	print(
		string.format(
			"[Index] %s claimed %s: +%d Coins (now %.0f)",
			player.Name,
			floor.name,
			floor.reward.coins,
			data.coins
		)
	)
	changedRemote:FireClient(player)
	return string.format("%s complete! +%s Coins", floor.name, Income.format(floor.reward.coins))
end

local function onInvoke(player: Player, action: any, arg: any)
	if action == "claim" then
		local now = os.clock()
		if now - (lastClaim[player] or 0) < CLAIM_COOLDOWN then
			return IndexService.state(player)
		end
		lastClaim[player] = now
		return IndexService.state(player, claim(player, arg))
	end
	return IndexService.state(player)
end

-- Marks a species found (a delivery, or IndexGive in Studio) and tells the player.
local function note(player: Player, species: string, size: number?, mutation: string?)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local info, floor = Species.get(species)
	local new = PlayerData.noteDiscovery(data, species, size, mutation)
	if new and info and floor then
		toast(player, string.format("New in your Index: %s! (%s)", species, floor.name))
		local state = floorState(data, floor)
		if state.complete and not state.claimed then
			task.delay(2, toast, player, floor.name .. " complete! Claim your reward in the Index")
		end
	end
	changedRemote:FireClient(player)
end

-- Studio only: Workspace attribute IndexGive.
local function watchIndexGive()
	workspace:GetAttributeChangedSignal("IndexGive"):Connect(function()
		local text = workspace:GetAttribute("IndexGive")
		if type(text) ~= "string" or text == "" then
			return
		end
		workspace:SetAttribute("IndexGive", nil)
		local names = {}
		local lower = string.lower(text)
		local layer = tonumber(string.match(lower, "floor%s*(%d+)"))
		for _, floor in Species.FLOORS do
			for _, info in floor.species do
				if lower == "all" or floor.layer == layer or string.lower(info.name) == lower then
					table.insert(names, info.name)
				end
			end
		end
		if #names == 0 then
			warn("[Index] IndexGive: no species matches " .. text)
		end
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			for _, name in names do
				if data and not data.index[name] then
					note(player, name, 1, nil)
				end
			end
		end
	end)
end

function IndexService.start(remotes: Folder)
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	local remote = Instance.new("RemoteFunction")
	remote.Name = "CritterIndex"
	remote.OnServerInvoke = onInvoke
	remote.Parent = remotes
	changedRemote = Instance.new("RemoteEvent")
	changedRemote.Name = "CritterIndexChanged"
	changedRemote.Parent = remotes

	CritterInventory.Added:Connect(function(player, record)
		if record.bought then
			return -- the index is for what you caught
		end
		note(player, record.species, record.size, record.mutation)
	end)
	-- A combine can beat the biggest size you've delivered; it isn't another delivery.
	CritterInventory.Grown:Connect(function(player, record)
		local data = PlayerData.get(player)
		local entry = data and data.index[record.species]
		if entry and record.size > entry.bestSize then
			entry.bestSize = record.size
			changedRemote:FireClient(player)
		end
	end)
	PlayerData.onLoaded(function(player)
		changedRemote:FireClient(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)

	if RunService:IsStudio() then
		watchIndexGive()
	end
end

return IndexService
