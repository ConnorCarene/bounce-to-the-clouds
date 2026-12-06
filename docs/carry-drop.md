# Carry and drop (week 1, task 4)

**Date:** 2026-12-05. Server code: `src/server/Services/CarryService.luau`, `PlotService.luau`, `Zones.luau`. Tunables: `Config.Carry`, `Config.Players`.

## How it works

- **Plots.** Each player gets the first free nest plot (`OwnerUserId` on the plot, `PlotIndex` on the player). Players spawn on it. The plot is freed when they leave. 12 plots.
- **Grab.** A ProximityPrompt ("Grab") sits on each `CritterSpawn`. The server checks: within `GrabRange` (10), not already carrying, the spawn is available. One critter at a time. A placeholder ball with the species name floats above the head. The ledge marker hides until the critter is back.
- **Deliver.** Being on your **own** plot (footprint, up to `PlotHeight` 12 above it) while carrying adds 1 to an in-memory count (`Delivered` attribute, leaderstats `Critters`) and shows "+1 Puff". The critter reappears on the ledge after `RespawnAfterDeliverSeconds` (2). Another player's plot does nothing. No saving or economy yet.
- **Drop rule** (ON at launch). Checked on the server `CheckRate` (8) times a second from the HumanoidRootPart position. Point-in-box math against the tagged volumes, no Touched events. In order:
  1. on your own plot → deliver
  2. inside a `DropImmune` window → skip (`CarryService.setDropImmune(player, seconds?)`, default 1.5 s, for launches and teleports)
  3. inside a `CatchCloud`, having **fallen** into it → drop, reason `catchcloud`. "Fallen" means the last floor the player stood on was higher than the volume's top minus `CatchGroundClearance` (2.3). The server finds the floor with a raycast under the root at every check, during drop immunity too. So walking or jumping on the ground under layer 1 is safe (2026-12-05 fix)
  4. inside a `SafeZone` (the hub ground, layer 2's landing ledge and Home deck) → fine. The hub zone has `MaxFloorY = 4.5`: it only counts while the last floor was the ground, so layer 1's raised pads rely on their route zones, the off-route timer resets. This comes before step 5 so a critter from a higher layer that rides the Home Cloud down isn't counted as fallen
  5. more than `FallBelowFloor` (10) below the layer's base → `fell`
  6. inside a `RouteZone` → fine, the off-route timer resets
  7. otherwise the off-route timer runs; at `OffRouteGrace` (0.4 s) → `offroute`. Exception: while falling straight down into a catch cloud, it waits up to twice the grace, so the drop is named `catchcloud`.
  
  Dying (`died`) and leaving (`left`) drop it too. Every drop goes through `CarryService.dropCritter(player, reason)`. It logs `[Carry] <name> dropped <species> (<reason>)`, sets `DropCount` / `LastDropReason`, shows "Dropped!", and puts the critter straight back on its ledge.
- **Respawn.** `Players.RespawnTime = 0.5`. Falling into the catch cloud doesn't kill: it's ground-level floor.

## Tests

`src/client/Dev/CarryTests.luau`, Studio only: set the LocalPlayer attribute `CarryTestRun` to true in a playtest. Each test has a 30 s timeout, and results are saved after each one to `CarryTestResults`. Raw results: [data/carry-tests-2026-12-05.json](data/carry-tests-2026-12-05.json).

| # | Test | Result |
|---|---|---|
| 1 | Grab, walk the safe path home, walk to your plot | **Pass**: still carrying at the plaza, delivered +1, no drop |
| 2 | Grab, run and jump off the ledge | **Pass**: one drop, reason `catchcloud`, marker back and visible |
| 3 | Grab, do the 6 climb jumps while carrying | **Pass**: 6/6 jumps, no drop |
| 4 | Stand on the ledge 3 s while carrying | **Pass**: no drop |
| 5 | Teleport to a spot outside every zone | **Pass**: `offroute` after 0.72 s as the client sees it. That's the 0.4 s grace plus up to one 1/8 s check, plus replication both ways |
| 6 | Walk onto another player's plot (7) while carrying | **Pass**: nothing happens, still carrying |

All at ~60 FPS. It took 3 runs. Run 1 failed tests 1 and 5 at the grab: the client only triggers a prompt it's showing, and right after a teleport or a re-enable it isn't shown yet. Run 2 failed test 1 because a 138-stud ground leg was longer than the walk helper's 8 s timeout. Both were fixes to the test (retry the press, split long legs). No game code changed between runs.

## Caveats and open points

- **The ground under layer 1 is safe to walk on while carrying** (fixed 2026-12-05). Only a fall into the catch cloud drops the critter. CarryTests 7 `groundWalk` checks it: from the plaza straight to nest 1, jumping twice under the course, 10.3 s, delivered, no drop.
- Respawn time (0.5 s) is set but not tested. The `died` drop is wired but not tested.
- `setDropImmune` exists but nothing calls it yet (the springboards come later).
- The Studio tests press prompts with `InputHoldBegin/End` and drive the character with `MoveTo` / `ChangeState`. Real players use the E key and the controls.
