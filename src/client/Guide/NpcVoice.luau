--[[
	NpcVoice: the blips an NPC makes while its line types out. NpcDialogue calls it for every letter
	that appears; sounds and tuning are in Shared.VoiceConfig.

	Spaces and punctuation are silent. Players can switch it off ("NPC voices" in Settings).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local VoiceConfig = require(ReplicatedStorage.Shared.VoiceConfig)

local NpcVoice = {}

-- Blips can overlap a little, so they take turns.
local PLAYERS = 3

local player = Players.LocalPlayer
local sounds: { Sound } = {}
local turn = 0
local letters = 0 -- spoken in this line so far
local lastClip = -1
local lastAt = 0

-- A new line starts: its first letter always makes a sound.
function NpcVoice.newLine()
	letters = 0
end

function NpcVoice.letter(speaker: string, letter: string)
	local voice = VoiceConfig.Voices[speaker]
	if not voice or #sounds == 0 or string.match(letter, "^[%s%p]$") then
		return
	end
	letters += 1
	if (letters - 1) % voice.every ~= 0 or os.clock() - lastAt < VoiceConfig.MinGap then
		return
	end
	if not SettingsConfig.isOn(player, "NpcVoices") then
		return
	end
	turn = turn % #sounds + 1
	local sound = sounds[turn]
	if not sound.IsLoaded then
		return
	end
	-- Any clip but the last one, so it never sounds stuck.
	local clip = math.random(0, VoiceConfig.Clips - 1)
	if clip == lastClip then
		clip = (clip + 1) % VoiceConfig.Clips
	end
	lastClip = clip
	lastAt = os.clock()
	local from = (voice.slot * VoiceConfig.Clips + clip) * VoiceConfig.Slot
	sound:Stop()
	sound.PlaybackRegion = NumberRange.new(from, from + VoiceConfig.Slot - 0.05)
	sound.PlaybackSpeed = voice.pitch * (1 + (math.random() * 2 - 1) * voice.vary)
	sound.Volume = voice.volume
	sound:Play()
end

function NpcVoice.start()
	if VoiceConfig.SoundId == "" then
		return
	end
	local group = Instance.new("SoundGroup")
	group.Name = "NpcVoices"
	group.Volume = VoiceConfig.Volume
	group.Parent = SoundService
	for i = 1, PLAYERS do
		local sound = Instance.new("Sound")
		sound.Name = "Voice" .. i
		sound.SoundId = VoiceConfig.SoundId
		sound.PlaybackRegionsEnabled = true
		sound.SoundGroup = group
		sound.Parent = group
		sounds[i] = sound
	end
end

return NpcVoice
