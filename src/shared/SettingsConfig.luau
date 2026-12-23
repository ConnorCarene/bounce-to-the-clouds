--[[
	SettingsConfig: the player's own settings (the Settings menu, src/client/Ui/SettingsMenu).

	Each setting is an on/off switch, saved per player (PlayerData data.settings) by
	src/server/Services/SettingsService, and shown to the client as the player attribute
	"Setting_<Key>" (true or false). Add a setting by adding a row here, then read the attribute
	where it matters (SettingsConfig.isOn).
]]

local SettingsConfig = {}

SettingsConfig.List = {
	-- Read by src/client/Guide/GuideArrows: the arrows and pop-ups for new players.
	{ Key = "GuideArrows", Label = "Guide arrows", Default = true },
	-- Read by src/client/Visuals/Music: the background music of each floor.
	{ Key = "Music", Label = "Music", Default = true },
	-- Read by src/client/Guide/NpcVoice: the blips NPCs make while they talk.
	{ Key = "NpcVoices", Label = "NPC voices", Default = true },
	{ Key = "TrainingSounds", Label = "Training sounds", Default = true },
	-- Read by src/client/Critters/CritterVisibility: pen critters and carried critters.
	{ Key = "HideOthersCritters", Label = "Hide others' critters", Default = false },
	{ Key = "HideMyCritters", Label = "Hide my critters", Default = false },
}

-- The setting's row, or nil for an unknown key.
function SettingsConfig.find(key: unknown)
	for _, setting in SettingsConfig.List do
		if setting.Key == key then
			return setting
		end
	end
	return nil
end

-- True if `player` has `key` switched on (its default until their save has loaded).
function SettingsConfig.isOn(player: Player, key: string): boolean
	local value = player:GetAttribute("Setting_" .. key)
	if value == nil then
		local setting = SettingsConfig.find(key)
		return setting == nil or setting.Default
	end
	return value == true
end

return SettingsConfig
