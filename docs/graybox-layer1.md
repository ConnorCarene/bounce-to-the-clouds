# Graybox: ground hub and layer 1 (Meadow Hills)

**Date:** 2026-12-05. Built by `src/server/Dev/GrayboxBuilder.luau` into `Workspace.Graybox`. Plain colors only, no art.

![Overview](screenshots/graybox-overview.jpg)
![Climb](screenshots/graybox-climb.jpg)

## Who owns it

The geometry lives in the place (Studio owns the map; Rojo only owns code). The builder exists so the layout can be rebuilt exactly. To rebuild, run this in the Studio command bar in Edit mode, then save the place:

```lua
require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()
```

`Config.Dev.Graybox = true` rebuilds it at the start of every playtest instead (for quick layout changes). It's off by default.

## Scale

- The Baseplate's top is y = 0. The template SpawnLocation at the origin is the shared spawn for now, in the middle of the plaza.
- **Layer 1 starts at ground level, next to the hub** (`Config.World.Layers[1].baseY = 0`), so a new player can walk to it in the first minute (design-plan §3). Its climb tops out at **y = 18**.
- Layers 2 and up sit at `(n − 1) × 1024` in the shared column above the plaza (`Config.World.LayerSpacing`). Layer 2 (Kite Cliffs) is at y = 1024, reached with the Sky Spring.

## Layout

| Piece | Where | Notes |
|---|---|---|
| Plaza | round, 60 across, centered on the origin | Shared spawn in the middle |
| Springboard (placeholder) | (18, 0, 0), orange | No logic |
| Sky Spring to layer 2 (placeholder) | (−18, 0, 0), purple | Attribute `TargetLayer = 2`, no logic |
| Sky column marker | 60 across, 80 tall, over the plaza | See-through, no collision |
| 12 nest plots | ring of radius 150, every 30°; plot 1 due north | 20×20 pads with a nest box facing the plaza; attribute `PlotIndex`. Radius 150 keeps plot 1 clear of where a jump off the critter ledge lands |
| Layer 1 climb | runs north from the plaza (x = 0, z −36 to −94), then east | 6 jumps, pillars from the ground |
| Critter ledge | 16×12 at top 18, centered (23.5, −88) | 3 `CritterSpawn` markers, Species "Puff" |
| Safe path home | ledge → x = 27 → plaza edge at (27, 0, −12) | Two 16.7° ramps with a flat rest landing at height 9 between them; 6 wide; 1-stud lips both sides; no gaps, no hazards |
| Catch-cloud floor | white pad on the ground under the climb and ramps | Visual for the CatchCloud volume |

### The climb (measured from the built parts by `GrayboxBuilder.audit()`)

| Jump | Gap (edge to edge) | Rise | Landing |
|---|---|---|---|
| Start pad → 1 | 2.0 | +2 | 8×8 |
| 1 → 2 | 3.0 | +3 | 8×8 |
| 2 → 3 | 3.0 | +3 | 8×8 |
| 3 → 4 | 4.0 | +2 | 8×8 |
| 4 → 5 (**twist**: the route turns east, biggest rise, smaller yellow pad) | 3.5 | +4 | 6×6 |
| 5 → critter ledge | 2.0 | +3 | 16×12 |

All six are inside the Safe band as the brief tightened it: gaps 2–4, rises 4 or less, landings 5×5 or bigger.

## Helper volumes (for the carry/drop task)

All are invisible, with CanCollide, CanTouch and CanQuery off, attribute `Layer = 1`, in their own folders:

- **RouteZone** (10, tag `RouteZone`, folder `RouteZones`): one per climb jump covering both pads and the gap between them, from 3 studs below the lower top to 14 above the higher one. One for the critter ledge. One per safe-path segment, following its slope, 8 wide (1 more than the lips each side), 2 studs longer, from 3 below to 10 above the walking surface.
- **CatchCloud** (1, tag `CatchCloud`, folder `CatchClouds`): x −26 to 54, z −112 to −30, y −6 to 3.8. That's the ground under the climb, ledge and ramps, plus room for a running jump off the ledge. Its top sits above the root height of a character standing on the ground (~3.4), but below one standing on the start pad (~4.4).
- **CritterSpawn** (3, tag `CritterSpawn`): balls on the critter ledge.
- **SafeZone** (1, tag `SafeZone`, folder `Hub/SafeZones`): the hub ground, 340×340 centered on the plaza, y −6 to 14. It covers the plaza and the nest ring, so walking home on the ground never counts as off-route. The CatchCloud is checked first, so the ground right under layer 1 still drops a critter.

Home is your own nest plot (see [carry-drop.md](carry-drop.md)).

## Verification

`src/client/Dev/GrayboxWalk.luau`, Studio-only: set the LocalPlayer attribute `GrayboxWalkRun` to true in a playtest. It turns JumpAssist off (no coyote time, no buffer). It runs at each next pad and jumps 0.5 studs before the edge with the engine's normal jump. Then it walks the safe path home.

- **Climb: 3 of 3 runs completed every jump.** The scripted climb takes 4.6 s from the start pad.
- **Walk home: 3 of 3 runs** reached the plaza without dropping more than 2 studs below the path, in 6.1 s.
- Takeoffs ended up 0.0–0.2 studs before the edge. Jumps fire a frame after they're requested.

**Two findings for later tasks:**
1. **Script writes to `Humanoid.Jump` are now ignored.** The core control scripts overwrite them every frame. Real key presses still jump: 3 Space presses sent through Studio's keyboard input gave 3 jumps and 9 JumpRequest events. Test code should use `Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)`. This also explains why the "assist off" column of the JumpAssist tests never jumped.
2. **The floor reading lags at takeoff.** `FloorMaterial` still reports the pad for a frame or two after the Jumping state starts. A "has landed" check must also look at the humanoid state and the position, not `FloorMaterial` alone.

## Open points

- The scripted climb (4.6 s, plus ~2.5 s to walk from the spawn) is shorter than the plan's ~10 s. A real first-timer will be slower, but layer 1 may want one or two more jumps after the first playtest.
- Players now spawn on their own nest plot (PlotService). The template SpawnLocation is only a fallback.
