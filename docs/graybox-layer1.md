# Graybox: ground hub and layer 1 (Meadow Hills)

**Date:** 2026-12-05. Built by `src/server/Dev/GrayboxBuilder.luau` into `Workspace.Graybox`. Plain colors only, no art.

![Overview](screenshots/graybox-overview.jpg)
![Climb](screenshots/graybox-climb.jpg)
![Fast drop](screenshots/fast-drop.jpg)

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
| Safe path home | ledge → x = 27 → plaza edge at (27, 0, −12) | Two 16.7° ramps with a flat rest landing at height 9 between them; 6 wide; 1-stud lips both sides; no gaps, no hazards |
| Fast drop | off the ledge's east edge, then south: Fast01 (39.5, −88) top 14 → Fast02 (49.5, −88) top 10 → Fast03 (49.5, −78) top 6 → exit pad (52.5, −66) top 2 | Optional quick way down. Orange pillars. See below |
| Fast-drop lane | exit pad → (52.5, 0, −28) → plaza edge (27.5, 0, −15) | Flat strip on the ground, curb on its west side so you don't walk back into the catch cloud |
| Route arches | green over the safe path's start, orange over the fast drop's first jump | Labels "🛡 SAFE PATH" / "⚡ FAST DROP" (icon + color), walk-through |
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

### The fast drop (measured by `GrayboxBuilder.auditFastDrop()`)

| Jump | Gap | Drop | Landing | Distance from the safe path's lip | Safe path height alongside |
|---|---|---|---|---|---|
| Ledge → Fast01 | 6.0 | 4 | 4×4 | 7 | none (the ledge is the shared start) |
| Fast01 → Fast02 | 6.0 | 4 | 4×4 | 17 | none (north of the path's start) |
| Fast02 → Fast03 | 6.0 | 4 | 4×4 | 17 | 16.8 (10.8 above the pad) |
| Fast03 → exit pad | 6.0 | 4 | 8×8 | 18 | 13.2 (11.2 above the pad) |

- All four are in the **Standard** band (gaps 5–7, 4×4 landings). A −5 jump reaches 10.5, so a 6-stud gap leaves 4.5 studs of margin. That suits an optional route on layer 1. Later layers' fast drops get tighter.
- **Separation:** where the two routes run side by side, the fast pads are 17–18 studs from the safe path and 10+ studs below it. The rule is 14.5 for a 5-stud drop and ~15.5 for 10, so no jump can cross between them. Fast01 sits next to the ledge itself, because both routes start there.
- **Time:** 3 scripted runs took ~8–9 s from the ledge to the plaza edge, including the grab. The safe path takes ~6 s plus the walk from its end. **On layer 1 the fast drop saves little or no time**, because the safe path is short and straight. It's there to teach the choice. The real gap comes on taller layers, or by giving layer 1's safe path a switchback.

## Helper volumes (for the carry/drop task)

All are invisible, with CanCollide, CanTouch and CanQuery off, attribute `Layer = 1`, in their own folders:

- **RouteZone** (10, tag `RouteZone`, folder `RouteZones`): one per climb jump covering both pads and the gap between them, from 3 studs below the lower top to 14 above the higher one. One for the critter ledge. One per safe-path segment, following its slope, 8 wide (1 more than the lips each side), 2 studs longer, from 3 below to 10 above the walking surface.
- **CatchCloud** (2, tag `CatchCloud`, folder `CatchClouds`), both y −6 to 3.8:
  - `CatchCloud_Layer1`: x −26 to 44, z −112 to −30. That's the ground under the climb, ledge and ramps, plus ~13 studs around them.
  - `CatchCloud_FastDrop`: x 44 to 68, z −112 to −70. That's the ground under and east of the fast drop's first three pads. It stops at the exit pad, which (top 2) and the lane south of it are ordinary hub ground.
- **RouteZone** for the fast drop (5 more, 15 in all): one per jump, like the climb, plus `RouteZone_FastExit` over the exit pad and the lane. Its top sits above the root height of a character standing on the ground (~3.4), but below one standing on the start pad (~4.4).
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
- The builder also makes the layer-2 mock-up (`Workspace.Graybox.Layer2_KiteCliffs`), described in [sky-spring.md](sky-spring.md).
