# Graybox: ground hub and layer 1 (Meadow Hills)

**Date:** 2026-12-05 (switchback safe path and straight fast drop: later the same day, branch `week2-layer2`). Built by `src/server/Dev/GrayboxBuilder.luau` into `Workspace.Graybox` from the data in `src/shared/Layouts.luau` (`Layouts.Layer1`). Plain colors only, no art. Layer 2 is in [layer2-kite-cliffs.md](layer2-kite-cliffs.md). **Layer 1's Spur and Summit zones (2026-12-06) are in [zones-layer1.md](zones-layer1.md);** the Loop's ledge now has 2 spawns, not 3.

![Overview](screenshots/graybox-overview.jpg)
![Climb](screenshots/graybox-climb.jpg)
![Switchback safe path and fast drop](screenshots/layer1-switchback.jpg)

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
| Sky Spring pad to layer 2 | (−18, 0, 0), purple, label "Kite Cliffs · 1,000" | Tag `SkySpring`, attributes `TargetLayer = 2`, `BounceThreshold = 1000`. See [sky-spring.md](sky-spring.md) |
| Sky column marker | 60 across, 80 tall, over the plaza | See-through, no collision |
| 12 nest plots | ring of radius 150, every 30°; plot 1 due north | 20×20 pads with a nest box facing the plaza; attribute `PlotIndex`. Radius 150 keeps plot 1 clear of where a jump off the critter ledge lands |
| Layer 1 climb | runs north from the plaza (x = 0, z −36 to −94), then east | 6 jumps, pillars from the ground |
| Critter ledge | 16×12 at top 18, centered (23.5, −88) | 3 `CritterSpawn` markers, Species "Puff" |
| Safe path home (switchbacks) | ledge's north edge (20, −94) → north to z −106 → a bridge west behind the climb to x −20 → down to (−20, 7, −66) → west to x −32 → back north to (−32, 3, −83) → west to x −44 → south down to the ground at (−44, 0, −30) | About 186 studs. 6 wide, 1-stud lips on both sides, no gaps, no hazards. Ramps 13.2° at most. The bridge is 11+ studs from the climb's last pads, so it's no shortcut up. Wooden posts hold it up |
| Safe lane | (−44, 0, −30) → plaza edge (−24.8, 0, −16.9) | Flat strip on the ground |
| Fast drop | straight south off the ledge's south edge: Fast01 (27, −74) top 14 → Fast02 (27, −64) top 10 → Fast03 (27, −54) top 6 → exit pad (27, −42) 8×8 top 2 | Optional quick way down. Orange pillars. See below |
| Fast lane | (27, 0, −38) → plaza edge (17.4, 0, −24.5) | Flat strip on the ground |
| Route arches | green over the safe path's start (ledge's north edge), orange over the fast drop's first jump (south edge) | Labels "🛡 SAFE PATH" / "⚡ FAST DROP" (icon + color), walk-through |
| Catch-cloud floors | white pads on the ground under layer 1 | Visual for the CatchCloud volumes |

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

### The fast drop (measured by `GrayboxBuilder.auditFastDrop(1)`)

| Jump | Gap | Drop | Landing | Distance from the safe path's lip |
|---|---|---|---|---|
| Ledge → Fast01 | 6.0 | 4 | 4×4 | 15.2 (to the path's start on the ledge's north edge; 26.9 to the path proper) |
| Fast01 → Fast02 | 6.0 | 4 | 4×4 | 24.9 |
| Fast02 → Fast03 | 6.0 | 4 | 4×4 | 34.8 |
| Fast03 → exit pad | 6.0 | 4 | 8×8 | 43.9 |

- All four are in the **Standard** band (gaps 5–7, 4×4 landings). A −5 jump reaches 10.5, so a 6-stud gap leaves 4.5 studs of margin.
- **Separation:** the fast drop now runs south, and the safe path leaves north and goes round the west side, so the two never run side by side: 25+ studs apart past the ledge. The 15.2 is the ledge itself, where both start (the rule is 14.5 for a 4–5-stud drop).
- **Time (bot, carrying, from the ledge's middle to the plaza edge; [data](data/layer-tests-2026-12-05.json)):** safe path **13.2 s**, fast drop **4.5 s**, so the safe trip takes **~3.0×** as long (2 runs each, identical to 0.1 s). A person loses more time than the bot on jumps than on walking, so for players the ratio should come out a little lower, inside the 2.5–3× target.
- **Known shortcut:** the switchback legs are 12 studs apart (6 between their lips) and up to ~10 studs apart in height, so a player can hop over a lip and drop onto the next leg down. It's risky (a miss lands in the catch cloud while carrying) but it skips part of a leg. Taller rails or wider spacing would close it if playtests show people doing it.

## Helper volumes (for the carry/drop task)

All are invisible, with CanCollide, CanTouch and CanQuery off, attribute `Layer = 1`, in their own folders:

- **RouteZone** (10, tag `RouteZone`, folder `RouteZones`): one per climb jump covering both pads and the gap between them, from 3 studs below the lower top to 14 above the higher one. One for the critter ledge. One per safe-path segment, following its slope, 8 wide (1 more than the lips each side), 2 studs longer, from 3 below to 10 above the walking surface.
- **CatchCloud** (2, tag `CatchCloud`, folder `CatchClouds`), both y −6 to 3.8:
  - `CatchCloud_Layer1`: x −40 to 44, z −122 to −46. The ground under the climb, ledge, bridge, the first switchbacks and the fast drop, plus ~12 studs around them. It stops at z −46, so the fast drop's exit pad steps out onto plain hub ground.
  - `CatchCloud_West`: x −58 to −48, z −122 to −46, west of the last leg.
  - They leave out a strip (x −48 to −40) under the safe path's last leg, which ramps from 3 studs high down to the ground.
  - They only catch falls (see Open points): walking on the ground through them is safe.
- **RouteZone** for the routes: one per safe-path segment, one per fast-drop jump, plus the lanes.
- **CritterSpawn** (3, tag `CritterSpawn`): balls on the critter ledge.
- **SafeZone** (1, tag `SafeZone`, folder `Hub/SafeZones`): the hub ground, 340×340 centered on the plaza, y −6 to 14, attribute `MaxFloorY = 4.5`. It counts only for players whose last floor was the ground (not layer 1's raised pads), so walking home on the ground, under layer 1 included, never counts as off-route.

Home is your own nest plot (see [carry-drop.md](carry-drop.md)).

## Verification

`src/client/Dev/GrayboxWalk.luau`, Studio-only: set the LocalPlayer attribute `GrayboxWalkRun` to true in a playtest. It turns JumpAssist off (no coyote time, no buffer). It runs at each next pad and jumps 0.5 studs before the edge with the engine's normal jump. Then it walks the safe path home.

- **Climb: 3 of 3 runs completed every jump.** The scripted climb takes 4.6 s from the start pad.
- **Walk home: 3 of 3 runs** reached the plaza without dropping more than 2 studs below the path. With the switchback it takes 13.2 s (it was 6.1 s on the old straight path). Rerun on the new layout: [data](data/graybox-walk-2026-12-05-switchback.json).
- Takeoffs ended up 0.0–0.2 studs before the edge. Jumps fire a frame after they're requested.

**Two findings for later tasks:**
1. **Script writes to `Humanoid.Jump` are now ignored.** The core control scripts overwrite them every frame. Real key presses still jump: 3 Space presses sent through Studio's keyboard input gave 3 jumps and 9 JumpRequest events. Test code should use `Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)`. This also explains why the "assist off" column of the JumpAssist tests never jumped.
2. **The floor reading lags at takeoff.** `FloorMaterial` still reports the pad for a frame or two after the Jumping state starts. A "has landed" check must also look at the humanoid state and the position, not `FloorMaterial` alone.

## Open points

- The scripted climb (4.6 s, plus ~2.5 s to walk from the spawn) is shorter than the plan's ~10 s. A real first-timer will be slower, but layer 1 may want one or two more jumps after the first playtest.
- Players now spawn on their own nest plot (PlotService). The template SpawnLocation is only a fallback.
- **Fixed: walking on the ground under layer 1 no longer drops a carried critter.** A CatchCloud now only catches a player who fell into it: the last floor they stood on (a server raycast under the root, tracked at every check, during rides too) must be higher than the volume's top minus `Config.Carry.CatchGroundClearance` (2.3). The ground under layer 1 is lower, so walking or jumping there is safe. Falls off the pads, the safe path and the fast drop still drop the critter. The hub SafeZone also only counts while your last floor was the ground (attribute `MaxFloorY` = 4.5), so layer 1's raised pads rely on their own route zones. The walk from the plaza to nest 1 (due north, behind the course) is now almost straight: 10.3 s, down from 16.3 s for the detour (CarryTests 7 `groundWalk`, which also jumps twice on the ground under the course).
- The builder also makes layer 2 (`Workspace.Graybox.Layer2_KiteCliffs`), described in [layer2-kite-cliffs.md](layer2-kite-cliffs.md).
