# Layer 1 zones: Daisy Loop, Windmill Spur, Hilltop Summit (graybox)

**Date:** 2026-12-06. **Branch:** `week2-zones-layer1`. Design: design-plan.md v0.5 §4 "Zones: three per layer", "Stray critters" and "Building zones: the obby piece kit".

Layer 1 is now one linear course in three stages. The old climb is the **Loop**; its critter ledge is the Loop's spawn ledge and the start of the **Spur**; the Spur's spawn ledge is the start of the **Summit**. Everything is built by `GrayboxBuilder.build()` (see [graybox-layer1.md](graybox-layer1.md)) from `Layouts.Layer1.zones`, which places pads with the new `ObbyKit`.

![From the west](screenshots/zones-layer1-west.jpg)
![From the south-east, a stray's light column on the Spur rest pad](screenshots/zones-layer1-southeast.jpg)
![Zone board by the start pad](screenshots/zones-layer1-board.jpg)

## Rebuilding

Same as before: `require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()` in the Edit-mode command bar, then save the place. `GrayboxBuilder.auditZones(1)` measures every Spur and Summit jump against its declared band.

**Studio caches `require` in the Edit-mode command bar.** After Rojo syncs a change to `Layouts` or `GrayboxBuilder`, the command above still builds the old layout. To build the new one without restarting Studio, require fresh copies (Studio asks to confirm because it uses `Destroy`):

```lua
local S = game.ReplicatedStorage.Shared local L = S.Layouts local c = L:Clone() L.Parent = nil c.Parent = S
local g = game.ServerScriptService.Server.Dev.GrayboxBuilder:Clone() g.Parent = game.ServerStorage
pcall(function() require(g).build() end)
g:Destroy() c:Destroy() L.Parent = S
```

## The obby piece kit (`src/shared/ObbyKit.luau`)

A first version, data only: a course cursor places each pad one band-gap from the last, so making a stage harder is a one-word band swap in `Layouts`.

| Band | Gap the kit uses | Landing | Largest gap the audit allows |
|---|---|---|---|
| Safe | 4 | 6×6 | 5 flat, 4.5 at +2, 4 at +4 |
| Standard | 5.5 | 4×4 | 7 flat, 6 at +2, 5.5 at +4, 4.5 at +5 |
| Tight | 7.5 | 3×3 | 8.5 flat, 7 at +2, 6.5 at +4, 6 at +5 |

(The limits are the jump-measurements.md band table.)

**Pieces so far:**
- `jump`: one jump.
- `rest`: a rest pad. It's a checkpoint, 6×6 or bigger, and a stray nook.
- `ledge`: a spawn ledge, which is also a checkpoint.
- `nook`: a stray nook beside the path.
- way down: built by `GrayboxBuilder` (`buildWayDown`).

The rest of the plan's ~10 pieces (truss, beam, moving platform, wind lane) come with the layers that use them. They aren't Studio packages yet. That's an art-pass step.

## Layout

| Stage | Pads (from → to) | Band of each jump | Top |
|---|---|---|---|
| **Loop** (unchanged) | start pad → 6 jumps → Loop ledge (23.5, −88) | Safe | 18 |
| **Spur** | Loop ledge east → Spur01 (39, −88) → **Spur02_Rest** 8×8 (49, −88) → Spur03 (49, −99.5) → **Spur04_SpawnLedge** 12×20 (46, −115.5) | Standard, Safe, Standard, Safe | 20.5 → 28 |
| **Summit** | Spur ledge west → Summit01 (32.5, −123) → Summit02 (23, −123) → **Summit03_Rest** 6×6 (12.5, −123) → **Summit04_SpawnLedge** 14×12 (−3, −123) | Standard ×4 (gap 5.5, rises +2/+2/+2/+3) | 30 → 37 |

- **All 9 new jumps pass the audit** (`auditZones`, measured from the built parts).
- **The Loop's own audits still pass:** all of its jumps are Safe, and the fast drop is Standard.
- **No Tight jumps on layer 1,** as the plan says.

### Rest of the layer

- **Spawns:**
  - Loop 2 (down from 3).
  - Spur 2.
  - Summit 2.
  - Each marker has a `Zone` attribute.
- **Checkpoints** (tag `Checkpoint`): the three spawn ledges and the two rest pads.
- **Stray nooks** (tag `StrayNook`):
  - The Loop's is a 6×6 Safe pad beside Climb02, at the same height, 2 studs off, with no detour.
  - The Spur's and the Summit's are their rest pads.
- **Arches:**
  - **Stage arches** show pips (◆◇◇, ◆◆◇, ◆◆◆), a color and the zone's odds:
    - Daisy Loop, green, over the start pad.
    - Windmill Spur, blue, on the Loop ledge's east edge.
    - Hilltop Summit, purple, on the Spur ledge's west edge.
  - **Way-down arches** are green. Their signs only show within 45 studs, so they don't crowd the view.
- **Zone board:** beside the start pad. It lists the three zones and their odds, plus a "★ Stray out: …" line that StrayService keeps current.
- **Catch cloud:** now runs to x 60 and z −134, which covers the new stages. It stops short of nest plot 1.

### Ways down

Each upper ledge has a one-way walkway that ends in a drop onto the Loop's ledge. The descent spine (the safe path and the fast drop, with their arches) starts there.

- **Spur:**
  - The walkway runs west along z −110, then south at x 28.
  - You walk off its end and drop 10 studs onto the Loop ledge.
- **Summit:**
  - The walkway runs south off the ledge, east along z −104 (high above the safe path's bridge), then south at x 19.
  - The drop is 19 studs.
- **Why a drop:** both walkways are 9+ studs above anything you can stand on below them, which is higher than any jump. Neither is a shortcut up.
- **Drop rule:** route zones cover each walkway and the air down to the ledge, so carrying a critter down is safe.
- **Difference from the plan:** the plan gives every spawn ledge its own entry to the spine, with its own safe and fast arches. Here the Spur and Summit feed into the Loop ledge, and you choose safe or fast there. It's one walkway per ledge instead of two routes. A Summit catch still goes down the most of the spine.

## Odds (`Config.Hunt.Zones`)

| Zone | Sizes Tiny→Giant | Mutation luck | Decoys per spawn | First-clear Feathers (config only, not paid yet) |
|---|---|---|---|---|
| Loop | 50/30/14/5/1 | ×1 | 3 | 1 |
| Spur | 35/32/20/10/3 | ×2 | 3 | 2 |
| Summit | 25/30/25/14/6 | ×3 | 2 | 3 |

- **How a spawn rolls:** `HuntService` reads a spawn's `Zone` attribute (or `RollZone` for a stray), then calls `CritterRoll.rollZone`.
- **Unzoned spawns:** layer 2's spawns still use the old rule (`SkillLedge` luck) until layer 2 gets its zones.
- **Check:** 200,000 rolls per zone in Studio matched the table:
  - Loop: 50.0/30.1/14.0/4.9/0.99, mutation 6.65%.
  - Spur: 35.3/31.9/19.9/10.0/2.93, mutation 13.22%.
  - Summit: 25.1/30.0/24.7/14.1/6.02, mutation 19.94%.

## Checkpoints (`CheckpointService`)

- **Setting one:** standing on a `Checkpoint` part sets it (player attribute `Checkpoint`).
- **Returning:** a fall into the layer's catch cloud puts you back on it after 0.25 s, with 1 s of drop immunity.
  - It uses the same "fell into it" rule as the drop rule, so walking on the ground under the course doesn't trigger it.
  - A carried critter drops first, as the drop rule says.
- **Clearing:** the hub ground (or any safe zone), respawning or leaving clears it. So do the walk home, the fast drop's exit pad and the Plot button.

## Strays (`StrayService`)

- **Timing:** every 180 s, each layer has a 50% chance to put a stray on a free nook. That's at most one per zone. A stray nobody catches leaves after 90 s, but a carried one stays until it's delivered or dropped.
- **What a stray is:** an ordinary hunt spawn with these attributes:
  - `Stray`: no decoys, always a lump on the ground, and gone for good once delivered.
  - `RollZone`: one zone up. A Loop stray rolls Spur odds, a Spur stray rolls Summit odds.
  - `LuckBoost` 1.5: a Summit stray gets this on top of Summit odds.
- **Dropping one:** a dropped stray goes back to its nook.
- **Signals:**
  - A faint light column over the nook.
  - A toast to players on the layer: "A stray critter is hiding on Windmill Spur!"
  - The zone board line.
- **Studio:** to put a stray out now, set the server-side Workspace attribute `StrayForce` = `"Loop"`, `"Spur"` or `"Summit"`.
- **Not built yet:** the "Caught by …" note, the chime, and a stray icon on the arches.

## Verification

**Test bot:** `src/client/Dev/ZoneTests.luau`. Run it with the LocalPlayer attribute `ZoneTestRun` = true. The attribute `ZoneTestOnly` (comma-separated) runs only some tests. Every test has a hard timeout.

- **Data:** [data/zone-tests-2026-12-06.json](data/zone-tests-2026-12-06.json).
- **Result:** every test passed.

| Test | Result |
|---|---|
| `climb` ×3 (JumpAssist off, plain jumps, start pad → Summit ledge) | 3/3 complete, every jump |
| `summitDown` (grab Summit critter, walkway, 19-stud drop, safe path, lane) | carried all the way, 0 drops. Way down 3.5 s, ledge to plaza 16.5 s |
| `spurDown` (grab Spur critter, walkway, 10-stud drop, fast drop, lane) | carried all the way, 0 drops. Way down 2.9 s, ledge to plaza 7.1 s |
| `checkpoint` (walk off the Summit rest pad) | back on the rest pad; the plaza clears it |
| `carryFall` (carrying, walk off the Spur ledge) | dropped (catchcloud), back on the Spur ledge, critter back at its spawn |
| `stray` (StrayForce = Spur) | rolls at Summit odds, 0 decoys, a lump, grabbable, back on its nook after a drop |

### Timing against the plan's ~1× / 1.5× / 2×

Measured by the bot from leaving the start pad, 3 runs each, identical to 0.03 s:

| | Loop ledge | Spur ledge | Summit ledge |
|---|---|---|---|
| Seconds | 4.6 | 7.8 | 11.3 |
| × the Loop | 1.0 | **1.68** | **2.43** |

The first build had a 5-jump Summit at 2.57×. I cut one jump (Summit04), which brought it to 2.43×.

**What's still long:** about 1 s of each stage is the walk across the big ledge before its first jump. The Loop ledge is 16 wide, and the Spur ledge is 20 deep because it keeps the Spur's walkway clear of the Summit's row.

The bigger reason is that the **Loop itself is short.** The bot does it in 4.6 s against the plan's ~10 s for a person. The stages add about 3 s each, which is close to the plan's absolute targets (+5 s each for a person), but the ratio comes out high because its base is small.

**Recommendation:** time a person in a playtest before trimming more. If the Summit still feels long, drop Summit02 (one line in `Layouts`). If the Loop gets 1 or 2 more jumps (graybox-layer1.md's open point), the ratios fall to about 1.5× and 2×.

## Known points

- **Shortcuts measured with `reach` from jump-measurements.md:**
  - From the Spur's walkway corner you can reach Summit02 (+4 at 8 studs). That's at the measured limit, so it's harder than the jump it skips.
  - Summit01 is also reachable from the walkway (+2), which is the same as from the Spur ledge.
  - No walkway can be reached from below.
- **Labels:** the Spur and Summit arch signs can overlap from some angles. That's for the art pass.
- **The place isn't saved with this build yet.** It was rebuilt in Studio on 2026-12-06 and left unsaved. Save it once the branch is merged.
- **Code on `main` that doesn't know zones:** the extra tags and attributes don't affect it.
- **Changes to existing code on this branch:**
  - The Loop's spawns went from 3 to 2.
  - `CarryService` destroys a delivered stray's marker instead of re-dressing it.
