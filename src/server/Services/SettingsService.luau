--[[
	SettingsService: saves each player's settings (SettingsConfig) in PlayerData data.settings and
	mirrors them to the player attributes "Setting_<Key>" for the client.

	Remote: ReplicatedStorage.Remotes.Settings (RemoteEvent), client -> server ("set", key, on).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local PlayerData = require(script.Parent.PlayerData)

local SettingsService = {}

local function show(player: Player, settings: { [string]: boolean })
	for _, setting in SettingsConfig.List do
		local value = settings[setting.Key]
		player:SetAttribute("Setting_" .. setting.Key, if value == nil then setting.Default else value)
	end
end

function SettingsService.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Settings"
	remote.Parent = remotes
	remote.OnServerEvent:Connect(function(player, action, key, on)
		local data = PlayerData.get(player)
		if action ~= "set" or type(on) ~= "boolean" or not SettingsConfig.find(key) or not data then
			return
		end
		data.settings[key :: string] = on
		show(player, data.settings)
	end)
	PlayerData.onLoaded(function(player, data)
		show(player, data.settings)
	end)
end

return SettingsService
