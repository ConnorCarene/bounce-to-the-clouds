# NPC spots

Connor, 2026-12-22: the hub's NPCs and their stalls stand where their job is, instead of in one row
on the plaza. The spots are data in `src/server/Dev/NpcSpots.luau` (`NpcSpots.SPOTS`).

![hub from above](screenshots/npc-spots/overhead.jpg)

The player spawns at (0, 0, 0) facing -Z (north). Directions are degrees clockwise from north.

| NPC | Job | Stall centre (x, y, z) | Faces | Where |
|---|---|---|---|---|
| Launchmaster Pip | Launch official, Climb Log quests | (-31, 0.12, -20) | south (180) | Paved ring north of the Sky Spring pads, 11 studs clear of them. The row west along z = 0 is free for the next floors' pads. |
| Wendell | Daily gift and mail | (17.6, 0.12, -33.1) | the spawn (208) | Paved ring, ahead and to the right of a joining player (bearing 28, 37.5 out). |
| Tally | Cloud Market (not built yet) | (16, 0, 60) | the plaza (345) | Grass beside the south spoke, on the way to the nest plots, past the critter showcase. |
| Professor Bramblewick | Naturalist, Critter Index | (-77, 0, -165) | path to the Loop (128) | Grass west of the paved path, about 30 studs from `Climb00_Start`. |
| Coach Boing (no stall) | Springboard training | (18, 0.4, 8) | the spawn (294) | On the plaza beside the orange Springboard. Not moved. |

Straight ahead of the spawn is open, and a paved spoke at 338 degrees with lamps and planters leads
from the plaza ring to the ring road and the path to the Loop (`HubDecor`, `Paths.LoopSpoke`).

The plaza's orange `Workspace.Graybox.Hub.Springboard` does nothing: it is a plain part with no tag,
attribute or script. Training happens on the Springboard that `TrainingService` puts on each plot.

## Moving someone

Change the spot in `NpcSpots.SPOTS`, then in the command bar (Edit mode):

`require(game.ServerScriptService.Server.Dev.NpcSpots).place()`

It moves the NPC and stall together, sets them on the ground and does nothing the second time.

## Rebuild order

1. `GrayboxBuilder.build()` (plaza, pads, plots), if that is being rebuilt too.
2. `HubGround.build()` (ground, paths, props). HubDecor reads `SPOTS` and keeps props off them, so it
   doesn't matter whether the NPCs have moved yet.
3. `NpcSpots.place()`, last, because it needs the ground.

A full `HubGround.build()` re-rolls the hub's scattered props. The saved map wasn't rebuilt: only the
spoke was added (`HubDecor.addLoopSpoke()`), and one flower patch that stood on it moved from
(-29, -80) to (-18, -80).

## Checked (Studio, 2026-12-22)

- No NPC or stall touches another part; all bases are at ground height.
- Walked: spawn to every NPC, spawn along the new spoke to `Climb00_Start`, plaza to Nest07, and onto
  both Sky Spring pads (both launched).
- Carrying a critter from the spawn to Bramblewick's counter, jumping there and walking round the
  stall keeps it.
- Known gap, not from this change: walking from `Climb00_Start` back towards the plaza with a critter
  drops it (`offroute`), on the paved path as well. West of x = -52 there is no SafeZone between the
  pad and z = -170.

![view from the spawn](screenshots/npc-spots/spawn-north.jpg)
