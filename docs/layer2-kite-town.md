# Graybox: layer 2, Terraced Kite Town (Kite Cliffs)

**Date:** 2026-12-15, branch `week6-layer2-kite-town` (off `week6-crescent-hills`). Layout B from the layer 2 mockups: one island, three zones climbing it. Replaces the old 2026-12-05 layer 2 graybox ([layer2-kite-cliffs.md](layer2-kite-cliffs.md)), its safe path and its fast drop. Layer 1 is untouched.

Data: `Layouts.Layer2` (`src/shared/Layouts.luau`) and `Islands.Layer2` (`src/shared/Islands.luau`). Built by `IslandBuilder.buildLayer2All()` (= `GrayboxBuilder.buildLayer(2)` + `IslandBuilder.buildLayer2()`), which rebuilds only the layer 2 folders. Studio place saved as version 161.

![Overview](screenshots/kite-town/layer2-overview.jpg)

## Shape

| Tier | Top (y) | What is there |
|---|---|---|
| Town (lower town, broad south skirt) | 1024 = L | Sky Spring landing ledge on the south edge, Loop course rooftops, Loop hunt (west drying lines), Home Cloud deck off the SE rim |
| TerraceLow | 1084 (L+60) | Loop ledge + Loop deposit box; Spur's first rooftop run |
| TerraceHigh | 1152 (L+128) | Spur rest pad, second rooftop run, Spur hunt (east streets) |
| Shoulders | 1224 (L+200) | Spur ledge + box; west kite field, east sail-loft lookout |
| Peak (bare rock) | 1424 (L+400) | Summit ledge + box, crow's nest, Summit hunt |

Each tier is solid cliff down to the tier below (`down` lobes), so a fall lands on the tier underneath. Cloud banks sit over the tier edges.

## Course (all audited by `GrayboxBuilder.auditZones(2)`)

- **Kite Town Loop** (L → L+60): 17 rooftops, Safe, with 2 SprintSafe flat gaps of 6.5 (run-up ≥6). Ends on Loop_Ledge.
- **Rooftop Strings Spur** (→ L+200): Spur_Low01–20 on TerraceLow, Spur_Rest (rest pad, 12×10), Spur_High01–20 on TerraceHigh, Spur_Ledge. Mix of Safe and Standard; 4 string bridges (2-stud beams, walked, no jump).
- **Crow's Nest Summit** (→ L+400): 46 rock ledges in a two-lane switchback up the peak face, Standard, 2 Tight flats (Rock15, Rock34). Ends on Summit_Ledge by the crow's nest.

Rooftops are plain blocks (storey 9, half-storey steps 4.5, footprints 12/16/20 × 14). Rises ≤5 per jump. Every zone ends at a spawn ledge with a Cloud Mailbox deposit box beside it (`Layer1Pois.build`, now with a `Layer` attribute). Each ledge has a walkway way down to the tier below.

## ObbyKit additions

- Sprint bands `SprintSafe` (5–7), `SprintStandard` (7–9.5), `SprintTight` (9.5–11.5), flat only, need `ObbyKit.RunUp` = 6 studs of run-up on the take-off pad.
- `Beam` band and `cursor.beam()` / `cursor.walk()` for string bridges (gap 0, rise 0).
- Safe now allows +4.5 at gap ≤3.25 (measured edge limit ~7.75 at +4.5 minus Safe's margin).
- `auditZones` checks sprint run-up and walk pieces; new `auditTiers(2)` checks rooftops sit on their own tier and clear of higher rock, no overlaps, and hide spots / nooks / boxes / way-down landings on open meadow.

## Results

- `auditZones(2)`: pass, 107 jumps (Loop Safe 16 + SprintSafe 2; Spur Safe 15, Standard 19, Beam 8; Summit Standard 45, Tight 2). `auditTiers(2)`: pass, 0 problems. `auditZones(1)` still passes.
- Studio tests: [data/kite-town-tests-2026-12-15.txt](data/kite-town-tests-2026-12-15.txt). Jump bot 13 jump types, 39/39. Catch + deposit in all three zones, way down while carrying (no drop), fall off the town (drops to catch cloud, back on the landing ledge).
- Fix found by testing: the Town checkpoint volume pointed at LandingLedge, which was not a Checkpoint part, so a fall from the town sent you up to Loop_Ledge. LandingLedge is now tagged as the Loop checkpoint.

## Open points

- No rest pad on the Summit (46 jumps). A fall lands on the shoulders / TerraceHigh, checkpoint Spur_Rest. Worth adding a rest pad mid-face.
- The Summit lanes are only ~13 studs in from the shoulders' lip.
- The peak still reads a bit like a stacked cylinder despite the buttresses.
- Graybox only: no filler houses between rooftops, no real kite-town buildings yet.
- Older dev tests (LayerTests, SkySpringTests, CarryTests, SpawnTeleportTests) still name the old layer 2 parts.

## Screenshots

[overview](screenshots/kite-town/layer2-overview.jpg) · [overview 2](screenshots/kite-town/layer2-overview-b.jpg) · [Loop](screenshots/kite-town/layer2-loop-lower-town.jpg) · [Loop hunt](screenshots/kite-town/layer2-loop-drying-greens.jpg) · [Spur](screenshots/kite-town/layer2-spur-rooftops.jpg) · [Summit face](screenshots/kite-town/layer2-summit-face.jpg) · [Peak](screenshots/kite-town/layer2-peak-crows-nest.jpg)
