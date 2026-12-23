--[[
	MusicConfig: the background music of each floor (src/client/Visuals/Music).

	Every track is from the APM Music library that Roblox licenses (Creator Store, uploader
	APMOfficial): free to use in any experience on Roblox, on Roblox only. Look one up at
	https://create.roblox.com/store/asset/<id>.
]]

local MusicConfig = {}

export type Track = { id: string, name: string, volume: number }

local function track(id: number, name: string, volume: number): Track
	return { id = "rbxassetid://" .. id, name = name, volume = volume }
end

-- One playlist per floor, in Config.World.Layers order. volume evens out how loud the recordings
-- are (each matched to the same mean PlaybackLoudness in Studio); Volume below sets how loud the music is as a whole. A floor without a list of its own
-- plays the list of the floor under it.
MusicConfig.Floors = {
	-- Meadow Hills and the plaza (spring): light acoustic guitar.
	{
		track(9038762201, "Lazy Daisy", 0.75),
		track(9038762538, "Easy Uke", 0.62),
		track(9038762594, "Sunflower Song", 0.5),
	},
	-- Kite Cliffs (autumn): mellow folk guitar.
	{
		track(1841536714, "Hazy Guitar", 0.6),
		track(1841536799, "Silver Heather", 0.4),
		track(1841536650, "Out on the Lake", 0.52),
	},
	-- Rainbow Rafters (after the rain): crystal bowls and soft guitar.
	{
		track(9038244687, "The Other Side of the Rainbow", 0.32),
		track(9038245632, "Dreams of Glass", 0.46),
		track(9038245085, "Pagoda in the Rain", 0.6),
	},
	-- Thunder Shelf (dusk): hang drums.
	{
		track(9048450725, "Cloud Cover", 0.73),
		track(9048458072, "Peaceful Flow", 0.6),
		track(9048456663, "Touch Of Warmth", 0.7),
	},
} :: { { Track } }

-- Master volume (the SoundGroup SoundService.Music).
MusicConfig.Volume = 0.5
-- Fading a floor's music all the way in or out, seconds. A launch takes 2.6.
MusicConfig.FadeSeconds = 2.5
-- Silence between two tracks, seconds.
MusicConfig.Gap = 4
-- How far past halfway to another floor you must be before its music takes over (floor position,
-- see SkyThemes), so hovering near the middle doesn't flip it back and forth.
MusicConfig.SwitchMargin = 0.1
-- How loud the music stays while something else has the stage (Music.duck), and how fast it gets
-- there, seconds.
MusicConfig.DuckTo = 0.25
MusicConfig.DuckSeconds = 0.6
-- A track that hasn't loaded after this long is skipped, seconds.
MusicConfig.LoadTimeout = 15

-- The floor whose music plays at `position` (SkyThemes.floorPosition), given the floor playing now.
function MusicConfig.floorFor(position: number, current: number?): number
	if current and math.abs(position - current) <= 0.5 + MusicConfig.SwitchMargin then
		return current
	end
	return math.max(1, math.floor(position + 0.5))
end

-- The playlist of `floor`.
function MusicConfig.playlist(floor: number): { Track }
	return MusicConfig.Floors[math.clamp(floor, 1, #MusicConfig.Floors)]
end

return MusicConfig
