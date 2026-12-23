# Floor music

Each floor has its own chill playlist, fading from one to the next as you change floors. It runs on each player's own device (`src/client/Visuals/Music.luau`), from the playlists in `src/shared/MusicConfig.luau`.

## Tracks

| Floor | Feel | Tracks |
|---|---|---|
| Meadow Hills and the plaza | Spring, light acoustic guitar | [Lazy Daisy](https://create.roblox.com/store/asset/9038762201), [Easy Uke](https://create.roblox.com/store/asset/9038762538), [Sunflower Song](https://create.roblox.com/store/asset/9038762594) |
| Kite Cliffs | Autumn, mellow folk guitar | [Hazy Guitar](https://create.roblox.com/store/asset/1841536714), [Silver Heather](https://create.roblox.com/store/asset/1841536799), [Out on the Lake](https://create.roblox.com/store/asset/1841536650) |
| Rainbow Rafters | After the rain, crystal bowls | [The Other Side of the Rainbow](https://create.roblox.com/store/asset/9038244687), [Dreams of Glass](https://create.roblox.com/store/asset/9038245632), [Pagoda in the Rain](https://create.roblox.com/store/asset/9038245085) |
| Thunder Shelf | Dusk, hang drums | [Cloud Cover](https://create.roblox.com/store/asset/9048450725), [Peaceful Flow](https://create.roblox.com/store/asset/9048458072), [Touch Of Warmth](https://create.roblox.com/store/asset/9048456663) |

**License.** All twelve come from the APM Music library that Roblox licenses (Creator Store uploader `APMOfficial`). [Roblox's help page](https://en.help.roblox.com/hc/articles/360000927163) calls its licensed music royalty free for use on the platform, with up to 250 tracks in a game. It is licensed, not copyright free: it may not be downloaded or used off Roblox, so don't put it in a trailer.

## How it works

- Each floor's playlist plays in a shuffled order, with a short silence between tracks.
- The switch happens about halfway between floors, in the middle of a launch. The floor you leave pauses, and picks up where it left off when you come back.
- The music drops to a quarter during a catch reveal.
- Settings has a **Music** switch, on by default and saved with the player.
- A track that hasn't loaded after 15 seconds is skipped, with a warning in the output.

## Changing it

- Swap a track: change its id and name in `MusicConfig.Floors`. Its `volume` evens out quiet and loud recordings.
- Louder or quieter overall: `MusicConfig.Volume`.
- New floor: add a playlist in floor order. Until then it plays the list of the floor under it.
