--[[
	AbilityService: which movement abilities each player has (design-plan.md §4 "Movement tech").

	An ability unlocks the first time the player lands on its layer (the same moment
	SkySpringService raises data.highestLayerReached), and is saved in data.abilities (PlayerData).
	Every load also unlocks anything the saved highest layer has earned, so an old save never misses
	one. Unlocks are permanent: an ability works on every layer from then on.

	Abilities so far: Sprint (Config.Abilities.Sprint, layer 2) and DoubleJump
	(Config.Abilities.DoubleJump, layer 3).

	Player attributes, read by the client (src/client/Movement/Sprint, DoubleJump), for each ability:
	  SprintUnlocked   the saved unlock (real progress)
	  CanSprint        whether it works for this player now: the saved unlock, or the Studio-only
	                   dev unlock (Config.Dev.Unlock<name>, or the DevSetAbility remote)

	Studio only, for testing: Remotes.DevSetAbility, fired from the client:
	  FireServer("Sprint", "dev", true/false)    dev unlock on or off (not saved)
	  FireServer("Sprint", "saved", true/false)  set or clear the saved unlock
	  FireServer("Sprint", "layer", n)           set the saved highest layer reached (as if landing)

	Not built yet: the server speed check (design-plan.md §4 "Server checks"). The client sets its
	own walk speed, so until that check exists the speed limit is only honest clients.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local AbilityService = {}

-- Each ability: its name in data.abilities and the layer that unlocks it.
local ABILITIES = {
	{ name = "Sprint", layer = Config.Abilities.Sprint.UnlockLayer, hint = "Sprint unlocked! Hold Shift or tap RUN" },
	{
		name = "DoubleJump",
		layer = Config.Abilities.DoubleJump.UnlockLayer,
		hint = "Double jump unlocked! Press jump again in the air",
	},
}

local devUnlocked: { [Player]: { [string]: boolean } } = {}
local toastRemote: RemoteEvent?

local function devOn(player: Player, name: string): boolean
	if not RunService:IsStudio() then
		return false
	end
	local override = devUnlocked[player] and devUnlocked[player][name]
	if override ~= nil then
		return override
	end
	return Config.Dev["Unlock" .. name] == true
end

local function publish(player: Player)
	local data = PlayerData.get(player)
	for _, ability in ABILITIES do
		local saved = data ~= nil and data.abilities[ability.name] == true
		player:SetAttribute(ability.name .. "Unlocked", saved)
		player:SetAttribute("Can" .. ability.name, saved or devOn(player, ability.name))
	end
end

-- Unlocks every ability the player's highest layer has earned. announce shows a toast for new ones.
function AbilityService.refresh(player: Player, announce: boolean?)
	local data = PlayerData.get(player)
	if data then
		for _, ability in ABILITIES do
			if data.highestLayerReached >= ability.layer and not data.abilities[ability.name] then
				data.abilities[ability.name] = true
				print(string.format("[Ability] %s unlocked %s", player.Name, ability.name))
				if announce and toastRemote then
					toastRemote:FireClient(player, ability.hint)
				end
			end
		end
	end
	publish(player)
end

function AbilityService.has(player: Player, name: string): boolean
	return player:GetAttribute("Can" .. name) == true
end

local function setupPlayer(player: Player)
	publish(player)
	-- SkySpringService raises HighestLayerReached when the player lands on a new layer.
	-- The load also sets it (from the save): that's not a new landing, so no toast until loaded.
	player:GetAttributeChangedSignal("HighestLayerReached"):Connect(function()
		AbilityService.refresh(player, player:GetAttribute("DataLoaded") == true)
	end)
end

function AbilityService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?

	if RunService:IsStudio() then
		local dev = Instance.new("RemoteEvent")
		dev.Name = "DevSetAbility"
		dev.Parent = remotes
		dev.OnServerEvent:Connect(function(player, name, op, value)
			local known = false
			for _, ability in ABILITIES do
				known = known or ability.name == name
			end
			if not known then
				return
			end
			local data = PlayerData.get(player)
			if op == "dev" and typeof(value) == "boolean" then
				devUnlocked[player] = devUnlocked[player] or {}
				devUnlocked[player][name] = value
			elseif op == "saved" and typeof(value) == "boolean" and data then
				data.abilities[name] = if value then true else nil
			elseif op == "layer" and typeof(value) == "number" and data then
				data.highestLayerReached = math.max(1, math.floor(value))
				player:SetAttribute("HighestLayerReached", data.highestLayerReached)
				-- The attribute change runs refresh (with the toast) if it went up.
			end
			publish(player)
			print(
				string.format("[Ability] dev: %s %s %s %s", player.Name, tostring(name), tostring(op), tostring(value))
			)
		end)
	end

	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	PlayerData.onLoaded(function(player)
		AbilityService.refresh(player, false)
	end)
	Players.PlayerRemoving:Connect(function(player)
		devUnlocked[player] = nil
	end)
end

return AbilityService
