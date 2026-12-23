# NPC spots

Connor, 2026-12-22: the hub's NPCs and their stalls stand where their job is, instead of in one row
on the plaza. The spots are data in `src/server/Dev/NpcSpots.luau` (`NpcSpots.SPOTS`).

![hub from above](screenshots/npc-spots/overhead.jpg)

"The spawn" is (0, 0, 0), the middle of the plaza. Players join on their own nest plot (`PlotService`) and walk in. Directions are degrees clockwise from north.

| NPC | Job | Stall centre (x, y, z) | Faces | Where |
|---|---|---|---|---|
| Launchmaster Pip | Launch official, Climb Log quests | (-34.5, 0.12, 14.7) | the spawn | Paved ring, across the west spoke from the first launchpad. |
| Wendell | Daily gift and mail | (34.8, 0.12, -14) | the spawn | Paved ring, between the launchpads and the east spoke. |
| Tally | Cloud Market (not built yet) | (-20.4, 0.12, 31.4) | the spawn | Paved ring beside the south spoke, the way to the nest plots. |
| Professor Bramblewick | Naturalist, Critter Index | (-77, 0, -165) | path to the Loop (128) | Grass west of the paved path, about 30 studs from `Climb00_Start`. |
| Coach Boing (no stall) | Springboard training | (18, 0.4, 8) | the spawn (294) | On the plaza. Not moved. |

Up on the floors (`NpcSpots.FLOOR_SPOTS`, 2026-12-22, see [npcs.md](npcs.md)):

| NPC | Spot (x, y, z) | Where |
|---|---|---|
| Hazel Burr | (-14, 300, -943) | Windmill, on the left at the top of the Farm Climb |
| Spindle | (-52, 1024, -42) | Kite Cliffs, on the left of the landing, by the rim |
| Marlow | (-5, 2048, -34) | Rainbow Rafters, by the path from the landing, left of the zone sign |

Straight ahead of the spawn is open, and a paved spoke at 338 degrees with lamps and planters leads
from the plaza ring to the ring road and the path to the Loop (`HubDecor`, `Paths.LoopSpoke`).

Pip, Wendell and Tally moved again later the same day to make room for eight launchpads, and the orange
Springboard block was archived: see [spawn-layout.md](spawn-layout.md). The pictures here show the
spots before that.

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
- Walking from `Climb00_Start` back towards the plaza with a critter used to drop it (`offroute`): no SafeZone
  covered the ground west of x = -52. `SafeZone_LoopApproach` now reaches x = -90 (docs/floors-1-2-polish.md).

![view from the spawn](screenshots/npc-spots/spawn-north.jpg)
