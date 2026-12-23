--[[
	FeatherService: golden feathers hidden round the islands (docs/sky-playground.md). Each part tagged
	GoldenFeather (built by src/server/Dev/Playground, attribute FeatherId) can be found once by each
	player. Finding one pays Config.GoldenFeathers.Reward Feathers, and finding all of a floor's pays
	SetReward more.

	Found ids are saved in data.goldenFeathers and shown to the player's own device as the player
	attribute GoldenFeathers ("id,id,..."), which hides the ones already found
	(src/client/Visuals/GoldenFeathers). The server decides by position, so touching one can't be faked
	from across the map.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlaygroundConfig = require(ReplicatedStorage.Shared.PlaygroundConfig)
local PlayerData = require(script.Parent.PlayerData)
local QuestService = require(script.Parent.QuestService)

local FeatherService = {}

local foundRemote: RemoteEvent

local function share(player: Player, data: PlayerData.Data)
	local ids = {}
	for id in data.goldenFeathers do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("GoldenFeathers", table.concat(ids, ","))
end

local function collect(player: Player, data: PlayerData.Data, id: string)
	local floor = PlaygroundConfig.floorOf(id)
	if not floor or data.goldenFeathers[id] then
		return
	end
	data.goldenFeathers[id] = true
	local found = 0
	for _, feather in floor.feathers do
		if data.goldenFeathers[feather.id] then
			found += 1
		end
	end
	local complete = found == #floor.feathers
	local cfg = Config.GoldenFeathers
	QuestService.addFeathers(player, cfg.Reward + (if complete then cfg.SetReward else 0), "golden " .. id)
	share(player, data)
	foundRemote:FireClient(player, id, floor.name, found, #floor.feathers, if complete then cfg.SetReward else 0)
end

function FeatherService.start()
	foundRemote = Instance.new("RemoteEvent")
	foundRemote.Name = "GoldenFeatherFound"
	foundRemote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	PlayerData.onLoaded(share)

	local interval = 1 / Config.GoldenFeathers.CheckRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		local feathers = CollectionService:GetTagged("GoldenFeather")
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local data = PlayerData.get(player)
			if not data or not root or not root:IsA("BasePart") then
				continue
			end
			for _, feather in feathers do
				local id = feather:GetAttribute("FeatherId")
				if
					feather:IsA("BasePart")
					and type(id) == "string"
					and not data.goldenFeathers[id]
					and (feather.Position - root.Position).Magnitude <= Config.GoldenFeathers.Range
				then
					collect(player, data, id)
				end
			end
		end
	end)
end

return FeatherService
