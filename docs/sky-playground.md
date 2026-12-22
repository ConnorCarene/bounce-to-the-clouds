# Sky playground: Sky Showers, bounce clouds, golden feathers

**Date:** 2026-12-22, branch `sky-playground` (off `more-spawns`). Connor asked for things in the existing world that make playing more fun or exciting.

## What the player gets

- **Sky Shower** (design-plan.md's server-wide event): every 5 minutes a banner warns everyone, then 3 shooting stars land on hiding spots. Each one is a mutated critter in a golden cloud, under a beam with its distance. First to poke it gets it. An uncaught star fades after 150 s, and a dropped one goes back to its spot.
- **Bounce clouds:** glowing blue clouds that throw you to the next landmark along a fixed arc, through a golden hoop. You land beside the next cloud, so you can stop or carry on. A carried critter comes along (each arc has a route zone).
  - Daisy: Giant Tree, North Meadow, and Floating Islands (a tour of the six small islands, which couldn't be reached before).
  - Kite Town: Round the Town, a ring past the hiding spots.
- **Golden feathers:** 12 hidden on each floor, found once per player and saved. Each pays 1 Feather, and all 12 pay 10 more.

## Where, and why not everywhere

Bounce clouds and feathers are only on Daisy and Kite Cliffs. Windmill and Hilltop can't be climbed to until their stages are built. Stars also skip those two, and start landing there by themselves once their pads have a `from` in `Layouts` (`SkyShowerService.openZones`). Hops stay on their own tier, so none skips part of a climb.

## Code

| File | Role |
|---|---|
| `Config.SkyShower`, `Config.GoldenFeathers` | timings, odds, rewards |
| `src/server/Services/SkyShowerService.luau` | runs showers; a star is a stray-like hunt spawn with `Shower` set |
| `src/client/Visuals/SkyShower.luau` | banner, falling stars, beams |
| `src/server/Services/FeatherService.luau` | finds and rewards, saved in `data.goldenFeathers` |
| `src/client/Visuals/GoldenFeathers.luau` | spins them, hides found ones |
| `src/shared/PlaygroundConfig.luau` | where the clouds and feathers go |
| `src/server/Dev/Playground.luau` | builds them into `Workspace.Playground` |
| `src/client/Movement/Bouncers.luau` | the hop itself (`SoftLand` stops you where you land) |

Rebuild one floor in Edit mode, after changing the map or the data. It returns a list of anything it couldn't place:

    print(require(game.ServerScriptService.Server.Dev.Playground).build(1)) -- and (2)

Studio: `workspace:SetAttribute("ShowerNow", true)` in the server command bar starts a shower.

The sounds are stand-ins: Roblox built-ins and the training chimes.
