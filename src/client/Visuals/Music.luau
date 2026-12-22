--[[
	Music: each floor's background music, on each player's own device. Tracks and tuning in
	Shared.MusicConfig.

	Every floor has a deck: one Sound working through that floor's playlist in a shuffled order.
	The deck of the floor you're on fades in and the others fade out and pause, so coming back to
	a floor picks its track up where it left off. The switch happens about halfway between floors
	(in the middle of a Sky Spring launch).

	Music.duck(true) turns it down while something else has the stage (the catch reveal). The
	"Music" setting switches it off.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local MusicConfig = require(ReplicatedStorage.Shared.MusicConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local SkyThemes = require(script.Parent.SkyThemes)

local Music = {}

type Deck = {
	sound: Sound,
	tracks: { MusicConfig.Track },
	index: number,
	-- Fade, 0 (silent and paused) to 1.
	level: number,
	-- Faded out and stopped where it was.
	paused: boolean,
	-- When to start the next track, during the gap after one ends.
	nextAt: number?,
	-- When the current track was asked for, until it has loaded.
	loadingSince: number?,
}

local player = Players.LocalPlayer
local group: SoundGroup
local decks: { [number]: Deck } = {}
local floor: number? = nil
local ducked = false
local duckLevel = 1

local function shuffled(list: { MusicConfig.Track }): { MusicConfig.Track }
	local copy = table.clone(list)
	Random.new():Shuffle(copy)
	return copy
end

local function playCurrent(deck: Deck)
	local track = deck.tracks[deck.index]
	deck.nextAt = nil
	deck.loadingSince = os.clock()
	deck.sound.SoundId = track.id
	deck.sound.TimePosition = 0
	deck.sound:SetAttribute("Track", track.name)
	deck.sound:Play()
end

local function advance(deck: Deck)
	deck.index = deck.index % #deck.tracks + 1
	playCurrent(deck)
end

local function makeDeck(index: number): Deck
	local sound = Instance.new("Sound")
	sound.Name = "Floor" .. index
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = SoundService
	local deck: Deck = {
		sound = sound,
		tracks = shuffled(MusicConfig.playlist(index)),
		index = 1,
		level = 0,
		paused = false,
	}
	sound.Ended:Connect(function()
		deck.nextAt = os.clock() + MusicConfig.Gap
	end)
	playCurrent(deck)
	return deck
end

local function toward(value: number, target: number, step: number): number
	return if value < target then math.min(value + step, target) else math.max(value - step, target)
end

local function updateDeck(deck: Deck, on: boolean, dt: number)
	local sound = deck.sound
	deck.level = toward(deck.level, if on then 1 else 0, dt / MusicConfig.FadeSeconds)
	sound.Volume = deck.tracks[deck.index].volume * deck.level * duckLevel
	if deck.level == 0 then
		if not deck.paused then
			deck.paused = true
			sound:Pause()
		end
		return
	end
	if not on then
		return
	end
	if deck.paused then
		deck.paused = false
		if deck.loadingSince then
			-- Left before it had loaded: give it its full time again.
			deck.loadingSince = os.clock()
		end
		if not deck.nextAt then
			sound:Resume()
		end
	end
	if deck.nextAt then
		if os.clock() >= deck.nextAt then
			advance(deck)
		end
	elseif deck.loadingSince then
		if sound.IsLoaded then
			deck.loadingSince = nil
		elseif os.clock() - deck.loadingSince > MusicConfig.LoadTimeout then
			warn(`[Music] skipped "{deck.tracks[deck.index].name}" ({sound.SoundId}): it didn't load`)
			advance(deck)
		end
	end
end

local function height(): number?
	local camera = Workspace.CurrentCamera
	-- The focus follows the character, so zooming the camera out doesn't change floors.
	return if camera then camera.Focus.Position.Y else nil
end

-- Turns the music down (true) while something else has the stage, and back up (false).
function Music.duck(on: boolean)
	ducked = on
end

function Music.start()
	group = Instance.new("SoundGroup")
	group.Name = "Music"
	group.Volume = MusicConfig.Volume
	group.Parent = SoundService

	RunService.Heartbeat:Connect(function(dt)
		local on = SettingsConfig.isOn(player, "Music")
		local y = height()
		-- The reveal moves the camera; you haven't changed floors.
		if y and not ducked then
			floor = MusicConfig.floorFor(SkyThemes.floorPosition(y), floor)
		end
		if on and floor and not decks[floor] then
			decks[floor] = makeDeck(floor)
		end
		duckLevel = toward(duckLevel, if ducked then MusicConfig.DuckTo else 1, dt / MusicConfig.DuckSeconds)
		for index, deck in decks do
			updateDeck(deck, on and index == floor, dt)
		end
	end)
end

return Music
