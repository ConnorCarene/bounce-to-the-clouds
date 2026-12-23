# Secrets and challenges

**Date:** 2026-12-23, branch `secrets-and-lighthouses` (off main 6f82396). Connor asked for another pass at
improving the game: terrain clean-up, easter eggs, structures, challenges, hidden collectibles. The choices
below are Claude's.

## What the player gets, on each of the four floors

- **A lighthouse.** Round steps climb the outside to an open lamp room. Reach the lamp and it lights for
  you, for good, with beams you can see across the floor. Floor 1 is single jumps; floor 2 adds pink clouds
  that give way; floors 3 and 4 need the double jump.
- **Song stones.** Coloured stones round a bell play a tune as you walk up. Step on them in the same order.
  4 notes on floor 1, 5, 6 and then 7.
- **A hidden find.** A rubber duck, a paper plane, one dry sock and a storm in a teacup, each with a line.
- **A hoop dash.** Stand on the gold pad, then run through the hoops against the clock for bronze, silver
  or gold. You can retry as often as you like, and your best time is saved.

The **Explorer's Board** on the plaza shows your own progress on each floor, golden feathers included, and
gives a riddle for the first secret you still miss there.

## Rewards (Feathers, each once)

Lighthouse 5, song 3, find 2, all twelve secrets 20 more. Dash medals 1, 2 and 3: gold straight away pays all 6.
In total 84 over four floors. Numbers: `SecretsConfig.Rewards`.

## Code

| File | Role |
|---|---|
| `src/shared/SecretsConfig.luau` | places, tunes, lines, riddles, rewards |
| `src/shared/DashTrack.luau` | the rules of a dash, used by server and client |
| `src/server/Dev/SecretsBuilder.luau` | builds it all into `Workspace.Secrets` |
| `src/server/Dev/GroundFinder.luau` | finds open ground and walkable routes (Playground uses it too) |
| `src/server/Services/SecretService.luau` | judges and rewards; saved in `data.secrets`, `data.dashes` |
| `src/client/Secrets/` | lamps, stones, finds, hoops and clock, the board |
| `src/client/Dev/SecretsTests.luau` | the test bot |

Rebuild in Edit mode after changing the map or the data, one floor per command. It prints what it couldn't
place and where everything went:

    print(require(game.ServerScriptService.Server.Dev.SecretsBuilder).build(1)) -- to (4)
    print(require(game.ServerScriptService.Server.Dev.SecretsBuilder).buildBoard())

A dash route is found on the built ground, so its hoops always have a way on foot between them, and its
medal times come from its real length. It keeps well clear of bounce clouds, which would throw the runner off.

On floor 1 the grass under the song stones and the start pad is cleared: the blades hid them.

## Terrain tidied in the same pass

- `MapTidy`: neighbouring path slabs now meet end to end, with no gap to see through under a raised one, and
  edge rocks that hung out over the drop are drawn back in (60 on floor 1, 34 on floor 2).
- `SurveyFixes`: four trees moved off two paths and out of two bounce cloud flights. The floor builders call it
  at the end, so a rebuild keeps the fixes.

Studio: `workspace:SetAttribute("SecretsReset", "<player>")` in the server command bar forgets a player's
secrets and dash times.
