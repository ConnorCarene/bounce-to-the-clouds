# Floor 1's two climbs: the Spur and the Summit

Connor asked (2026-12-22) for compelling parkour on floor 1 where it was missing: Daisy (y 100) up to Windmill
(300), and Windmill up to Hilltop (500). Branch `floor1-climbs`, off `floors-1-2-polish`.

Both climb the cliff face in three sweeps: out one way, back across the face over the gate, then home to the
terrace on the lip. All jumps are Safe or Standard; nothing needs sprint or double jump.

| | Spur: Farm Climb | Summit: Cloud Castle Climb |
|---|---|---|
| Look | hay bales, planks, beams | rock ledges, logs, castle steps |
| New idea | blue bounce clouds, then a ride up the mill wheel | two bounce clouds in a row, pink clouds that give way |
| Pads / rest pads | 43 / 4 | 47 / 6 |

- **Bounce cloud:** throws you to the next pad by itself (`HopTo`, as in the Playground).
- **Mill wheel:** step on low as a seat comes level, ride about 4 seconds, jump off high.
- **Pink cloud:** holds for 1.2 s, then is gone for 2.5 s (`Config.PuffStones`). Per player, on their device.
- **Falling:** rest pads are checkpoints that stay yours down on the meadow, and the lift cloud by the gate takes
  you back to the last one. Falls into the lake or the sky bring you back by themselves. A carried critter still
  drops on a fall, as everywhere.
- **Opened by the climbs:** strays, Sky Showers and the Spur/Summit daily quests now use Windmill and Hilltop.

## Files

- `shared/MeadowClimbs`: the climbs as steps, the solver that places them round the cliff, and `check`.
- `Dev/ClimbPieces` (parts), `Dev/ClimbDresser` (look, room in the cliff and scenery).
- `client/Movement/MillWheel`, `client/Movement/PuffStones`.

Rebuild on the saved map, in Edit mode, without touching the rest of the floor:

```lua
local Dev = game.ServerScriptService.Server.Dev
require(Dev.GrayboxBuilder).buildClimbs()
require(Dev.ClimbDresser).run()
require(Dev.GrayboxBuilder).auditZones(1)
require(Dev.GrayboxBuilder).auditClimbs()
```

`IslandBuilder` runs the dresser too. Tests: `L1_Spur`, `L1_Summit` and their `Carry` versions in `CourseTests`.
