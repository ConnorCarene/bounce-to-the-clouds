--[[
	Chime: the bell sounds of the secrets (docs/secrets.md): one recording, played higher or lower.

	  Chime.note(4)     -- four semitones up
	  Chime.fanfare()   -- something was found
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)

local Chime = {}

local FANFARE = { 0, 4, 7, 12 }

function Chime.note(semitones: number, volume: number?)
	local source = TrainingConfig.Sounds.Perfect
	local sound = Instance.new("Sound")
	sound.Name = "SecretChime"
	sound.SoundId = source.Id
	sound.Volume = source.Volume * (volume or 1)
	sound.PlaybackSpeed = 2 ^ (semitones / 12)
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 4)
end

function Chime.fanfare()
	for i, semitones in FANFARE do
		task.delay((i - 1) * 0.13, Chime.note, semitones)
	end
end

return Chime
