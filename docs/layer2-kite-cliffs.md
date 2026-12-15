# Graybox: layer 2 (Kite Cliffs)

> **Superseded 2026-12-15:** layer 2 is now the Terraced Kite Town layout, see [layer2-kite-town.md](layer2-kite-town.md).

**Date:** 2026-12-05, branch `week2-layer2`. Follows design-plan.md v0.4 (§4 "Ways down", §8), obby-building.md §8.1–8.2 and [jump-measurements.md](jump-measurements.md). Data: `Layouts.Layer2` in `src/shared/Layouts.luau`. Built by `GrayboxBuilder.build()` (same pattern as layer 1, [graybox-layer1.md](graybox-layer1.md)). Plain colors only, no art.

![Overview](screenshots/layer2-overview.jpg)
![The truss](screenshots/layer2-truss.jpg)
![Critter ledge, arches and the skill ledge](screenshots/layer2-critter-ledge.jpg)

## How you get there and back

- **Up:** the Sky Spring on the plaza (Bounce ≥ 1,000) lands you on the **landing ledge** (top y = 1024). See [sky-spring.md](sky-spring.md).
- **Down:** both routes end on the **Home deck**, east of the landing ledge (joined to it by a bridge). Step on the **Home Cloud** to ride to the plaza, drop-immune, still carrying.
- **Falling off:** layer 2 floats, so a fall lands on a **return cloud** 50 studs below. On the way down you pass through the catch-cloud volume, which drops a carried critter (reason `catchcloud`, critter back on the ledge), exactly as on layer 1. The return cloud then carries you back up to the landing ledge in 3.5 s, so a fall costs you the critter and the climb, never a long walk.

## Layout

All heights are relative to the layer's base (y = 1024).

| Piece | Where | Notes |
|---|---|---|
| Landing ledge | (−18, −22), 16×12, top +0 | Tag `LandingLedge`. SafeZone (no drop rule) |
| Bridge + Home deck | bridge (−4, −22) 12×6; deck (14, −22) 24×14, top +0 | SafeZone. The deck is where both ways down end |
| Home Cloud | on the deck, (14, −22), 8×8 | Tag `HomeCloud`. Ride to the plaza |
| Climb | landing → C1 → C2 → C3 → truss pad → **truss** → truss top → K1 → K2 → K3 → K4 → critter ledge | Floating slabs; the truss top is a 16-stud cliff block |
| Truss | (−18, −67), 2×16×2, on the truss pad against the cliff's south face | Climbed by walking into it. Nothing to jump to from it; you step off at the top onto a 14×14 landing |
| Critter ledge | (28.5, −85), 16×12, top +36 | 3 `CritterSpawn` markers, species **Flitwing** |
| Arches | green "🛡 SAFE PATH" on the ledge's east edge, orange "⚡ FAST DROP" on its south edge | Same look as layer 1 |
| Skill ledge | (28.5, −101), 5×5, top +36, a flat 7.5-stud gap north of the critter ledge | Optional, Tight band. One marker, `CritterSpawnSkill`, attribute `SkillLedge = true` (for better rare odds later), label "★ skill" |
| Safe path | ledge east edge (36.5, −85) → (46, −85) → down to (46, +26, −50) → (57, −50) → down to (57, +16, −85) → (68, −85) → down to (68, +6, −50) → (68, +3, −22) → west along z −22 to the deck (26, +0, −22) | About 208 studs. 6 wide, 1-stud lips, no gaps, no hazards. Ramps 16° or less |
| Fast drop | south off the ledge: 5 pads at x 24, z −71 → −31, tops +31, +26, +21, +16, +11, each 4×4 | Standard band, all jumps down. From the last pad you step off south onto the deck (an 11-stud drop) |
| Catch clouds | `CatchCloud_North` x −32..88, z −118..−32; `CatchCloud_South` x −6..88, z −32..−8; both y −60 to −8 | Drop rule. They leave out the Sky Spring's flight column and the fall-short descent (x < −6, z > −32) |
| Return clouds | one under each catch cloud, top −50 | Tag `ReturnCloud`, attribute `ReturnTo` |
| Route zones | each climb jump, the truss, the ledge, each safe-path segment, each fast-drop jump, fast pad → deck, the skill jump | Drop rule, as on layer 1 |

## Measurements (from the built parts)

### The climb: `GrayboxBuilder.audit(2)`

| Jump | Gap | Rise | Landing | Beat |
|---|---|---|---|---|
| Landing → C1 | 3.0 | +2 | 6×6 | easy opener |
| C1 → C2 | 3.0 | +2 | 6×6 | |
| C2 → C3 | 3.0 | +2 | 6×6 | |
| C3 → truss pad | 3.0 | +1 | 10×10 | a big, safe pad before the new thing |
| **Truss** (16 up) | | +16 | 14×14 | the truss, on its own |
| Truss top → K1 | 4.0 | +3 | 6×6 | combo: jump east… |
| K1 → K2 | 4.0 | +3 | 6×6 | …turn north… |
| K2 → K3 | 4.5 | +2 | 5×5 | …turn east |
| **K3 → K4** | 4.0 | **+4** | 5×5 | the hardest jump, at ~80% of the way |
| K4 → critter ledge | 3.0 | +1 | 16×12 | easy finish |

All inside the Safe band as tightened for layers 1–2 (gaps 2–5, rises ≤ 4, landings ≥ 5×5).

### The fast drop: `GrayboxBuilder.auditFastDrop(2)`

| Jump | Gap | Drop | Landing | Distance from the safe path's lip |
|---|---|---|---|---|
| Ledge → Fast01 | 6.0 | 5 | 4×4 | 12.5 to the path's start (the ledge's east edge); 16.5 to the path proper |
| Fast01 → Fast02 | 6.0 | 5 | 4×4 | 16.5 |
| Fast02 → Fast03 | 6.0 | 5 | 4×4 | 16.5 |
| Fast03 → Fast04 | 6.0 | 5 | 4×4 | 13.5 to the walkway on the deck's level; 17.7 to the switchbacks |
| Fast04 → Fast05 | 6.0 | 5 | 4×4 | 3.5 to the walkway's end on the deck; 22.8 to the switchbacks |

- All in the **Standard** band (gaps 5–7, 4×4 landings). A −5 jump reaches 10.5, so 6-stud gaps leave 4.5 of margin.
- **Separation:** where the routes run alongside each other (the switchbacks), the fast pads are 16.5+ studs from the safe path's lip. The rule is 14.5 for a 5-stud drop. The smaller numbers are where both routes share ground: the ledge they start on, and the deck they both end on (the walkway runs into the deck right beside the last fast pad). Dropping from a fast pad onto the walkway gains nothing, since both end on the deck.

## Tests

`src/client/Dev/LayerTests.luau`, Studio only: set the LocalPlayer attribute `LayerTestRun` to true in a playtest (`LayerTestOnly = "a,b"` runs only some). Every test has a timeout, and results are saved after each one. Plain jumps throughout (JumpAssist off, the engine's normal jump via `ChangeState(Jumping)`), except the full loop, which plays with JumpAssist on as a player would. Results: [data/layer-tests-2026-12-05.json](data/layer-tests-2026-12-05.json). Everything ran at 59.9–60 FPS.

| # | Test | Result |
|---|---|---|
| 1, 3 | Layer 1, carrying: ledge → **safe path** → plaza edge | **Pass** 2/2, **13.2 s** each, no drop |
| 2, 4 | Layer 1, carrying: ledge → **fast drop** → plaza edge | **Pass** 2/2, **4.5 s** each, 4/4 jumps, no drop |
| 5–7 | Layer 2 **climb**, landing ledge → critter ledge, plain jumps + truss | **Pass** 3/3: all 10 steps each time, 8.3–8.4 s. The bot's truss climb worked every time (it walks into the truss, the humanoid goes into the Climbing state, 1.8 s up and onto the top), so no keyboard input was needed |
| 8 | Layer 2, carrying: **safe path** → deck → Home Cloud → plaza | **Pass**: 13.3 s to the cloud, 4.1 s ride, still carrying, no drop |
| 9 | Layer 2, carrying: **fast drop** → deck → Home Cloud → plaza | **Pass**: 5/5 jumps, 4.4 s to the cloud, 4.1 s ride, still carrying, no drop |
| 10 | Layer 2, carrying: jump off the ledge | **Pass**: dropped (`catchcloud`), critter back on its marker; the return cloud picked you up 1.5 s after the jump and set you down on the landing ledge 3.6 s later, 0.01 studs from its middle |
| 11 | Skill ledge (7.5 flat), 3 tries; grab its critter | **Pass**: 3/3 made, Flitwing grabbed. The bot takes off within 0.1 stud of the edge every time, so this says the jump is possible, not how hard it is for people |
| 12 | **Full loop** | **Pass**, 32.4 s in all (below) |

**Safe vs fast, carrying (bot):** layer 1 **13.2 s vs 4.5 s (2.96×)**, layer 2 **13.3 s vs 4.4 s (3.0×)**. The first build was 14.8 vs 4.5 and 14.4 vs 4.4 (3.3×); I trimmed both safe paths. A person loses more time than the bot on jumps, so for players the ratio should come out a bit lower, inside the 2.5–3× target.

**The full loop, leg by leg** (plaza → Sky Spring → climb → grab → fast drop → Home Cloud → nest):

| Leg | Seconds |
|---|---|
| Walk from the plaza onto the Sky Spring | 1.3 |
| Launch to the landing ledge | 2.6 |
| Climb to the critter ledge (JumpAssist on) | 8.7 |
| Walk to a Flitwing and grab it | 0.4 |
| Fast drop to the Home deck | 4.0 |
| Onto the Home Cloud, ride to the plaza | 5.1 |
| Walk to nest 1 and deliver | 10.3 |
| **Total** | **32.4** |

Delivered +1, no drops.

**Regression, rerun on this layout:** GrayboxWalk 3/3 (layer 1 climb 4.6 s, safe walk home 13.2 s, [data](data/graybox-walk-2026-12-05-switchback.json)). CarryTests 7/7, including the new ground walk ([data](data/carry-tests-2026-12-05-layer2.json)). SkySpringTests 12/12 ([data](data/sky-spring-tests-2026-12-05-layer2.json)).

## Open points

- **The climb is short for a bot: 8.3 s.** The target is ~15 s for a player. On layer 1 the bot takes 4.6 s for a climb planned at ~10 s, so by the same ratio this lands near 15–18 s for a person. Check it in the first real playtest.
- **Fixed after the first run:** the walk to nest 1 used to be 16.3 s, because a carrying player had to go round layer 1's catch cloud on the ground. Catch clouds now only catch falls, so it's an almost straight 10.3 s walk. See [graybox-layer1.md](graybox-layer1.md). The first full-loop run after that fix failed: the floor tracker wasn't updated during the Home Cloud ride's drop immunity, so it still remembered the deck and counted the walk as a fall. It now tracks the floor during immunity too, and all suites pass.
- **Known shortcuts:**
  - From the truss top, a diagonal jump straight to K2 (+6) may be possible for a strong jumper. It skips K1 only.
  - The switchback legs are 11 studs apart (5 between their lips), so a player can hop a lip and drop onto the next leg down. It's risky, since a miss falls into the catch cloud.
  - Taller rails would close the switchback hop if playtests show people doing it.
- **The skill ledge** has no reward logic yet. It's only the `SkillLedge` attribute on its marker, for the rare-odds work later. The way back from it is the same 7.5 jump, carrying.
- Return-cloud rides and Home Cloud rides are placeholders for feel: no camera work, trail or sound yet.
