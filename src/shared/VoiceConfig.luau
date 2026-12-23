--[[
	VoiceConfig: the NPCs' voices (docs/npcs.md). Short blips play while a line types itself out, in the
	style of old role-playing games, and every speaker has a sound of its own.

	All blips are in one recording: SLOT seconds each, CLIPS per speaker, in the order of `slot`. It is
	made from scratch by tools/npc-voices/build_npc_voices.py, so nothing in it is anybody else's.
	To change how a voice sounds, change the script, upload the new file and put its id here.
	To change how someone talks (faster, higher, sparser), change the numbers below.
]]

local VoiceConfig = {}

export type Voice = {
	slot: number, -- its place in the recording, from 0
	pitch: number, -- playback speed: 1 is as recorded
	vary: number, -- how far each blip's pitch strays from that, up or down (0.06 is about a semitone)
	every: number, -- one blip per this many letters
	pace: number, -- typing speed against GuideConfig.LettersPerSecond
	volume: number,
}

VoiceConfig.SoundId = "rbxassetid://71562169233370"
VoiceConfig.Slot = 0.25 -- seconds
VoiceConfig.Clips = 3 -- per speaker
VoiceConfig.Volume = 0.5 -- all of them together
VoiceConfig.MinGap = 0.045 -- never two blips closer than this, seconds

-- By the name on the dialogue card (GuideConfig.Npcs name, or Puff).
VoiceConfig.Voices = {
	-- Tiny rising squeaks.
	Puff = { slot = 0, pitch = 1, vary = 0.1, every = 2, pace = 1.05, volume = 1 },
	-- Crisp, like a radio call.
	["Launchmaster Pip"] = { slot = 1, pitch = 1, vary = 0.05, every = 2, pace = 1.1, volume = 1 },
	-- Springy, and can't stand still.
	["Coach Boing"] = { slot = 2, pitch = 1, vary = 0.12, every = 2, pace = 1.2, volume = 1 },
	-- A friendly honk through a full bill.
	Wendell = { slot = 3, pitch = 1, vary = 0.06, every = 2, pace = 0.95, volume = 1 },
	-- Bright coin-counter clinks.
	Tally = { slot = 4, pitch = 1, vary = 0.07, every = 2, pace = 1.15, volume = 1 },
	-- Low, warm and in no hurry.
	["Professor Bramblewick"] = { slot = 5, pitch = 1, vary = 0.04, every = 3, pace = 0.85, volume = 1 },
	-- Soft and a little wavery.
	["Hazel Burr"] = { slot = 6, pitch = 1, vary = 0.05, every = 2, pace = 0.85, volume = 1 },
	-- A plucked kite string.
	Spindle = { slot = 7, pitch = 1, vary = 0.08, every = 2, pace = 1.1, volume = 1 },
	-- Round, sleepy bubbles.
	Marlow = { slot = 8, pitch = 1, vary = 0.06, every = 3, pace = 0.75, volume = 1 },
	-- Big and boomy: the Professor's blips, much lower and quicker.
	Thump = { slot = 5, pitch = 0.72, vary = 0.1, every = 2, pace = 1.15, volume = 1.1 },
} :: { [string]: Voice }

return VoiceConfig
