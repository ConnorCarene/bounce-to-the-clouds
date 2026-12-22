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

- ~~No rest pad on the Summit~~: done, see "Summit rest pad and lift cloud".
- The Summit lanes are only ~13 studs in from the shoulders' lip.
- The peak still reads a bit like a stacked cylinder despite the buttresses.
- Graybox only: no filler houses between rooftops, no real kite-town buildings yet.
- ~~Older dev tests still name the old layer 2 parts~~: fixed 2026-12-22, see [floors-1-2-polish.md](floors-1-2-polish.md).

## Houses pass (2026-12-15, place v165)

Connor found the town too uniform. Changes:

- **Staggered streets:** rooftops along an east-west street now sit up to 3 studs off the street line, always away from the next street up (so they never crowd it). The roof a street turns onto sets the line. Gaps along the street are unchanged. Each roof still overlaps the next by 8+ studs of its 14-stud depth, so every jump stays straight.
- **Lower wings:** 35 one- to three-half-storey annexes on the course's rooftops (`Layouts.Layer2.houses`, kind `wing`), so the skyline steps instead of reading as one staircase. A wing is at least 4.5 below its rooftop (gable ridge 1.5 below). It doesn't touch the roofs it's jumped from or to, and it stays 12+ studs (past Tight sprint reach) from every other pad a player on it could jump onto. The rooftops themselves now come in four terracotta tones with windows.
- **Cosmetic clusters:** 39 houses in 8 clusters (footprints 10-20, some turned 90°, yaw jitter ±6°, 1 to 3 storeys, gable or flat roofs, doors, windows, chimneys): EastSkirt 4 and WestSkirt 6 on the lower town, TerraceWest 2 and TerraceEast 5 on the lower terrace, UpperWest 4 on the upper terrace, KiteField 8 and SailLoft 6 on the shoulders, and PeakHamlet 4 on the peak's north shelf. Each is 14+ studs from every pad it could reach, and clear of the hunt spots (22 studs; 13 on the peak), nooks, boxes, ways down, the landing and the deck. The two terrace clusters are small because the terraces are narrow there.
- **Bunting and drying lines:** 38 bunting lines (between neighbours in the clusters, and high across the course's streets; never solid) and 11 drying lines in the clusters' streets.
- `GrayboxBuilder.auditTiers(2)` now checks every house against these rules. Each tier's route zone now reaches over its houses (`houseHeadroom`), so a critter carried across a roof isn't dropped. Checkpoint volumes are unchanged.
- **Not done:** no yaw on the course rooftops themselves (the jump audits measure axis-aligned boxes). No Summit rest pad either: a fall from the Summit lands you on a lower tier alive, and that tier's checkpoint volume resets your checkpoint, so a rest pad there wouldn't save progress without a design change (for example a catch net or a "back to rest" cloud).

![Overview](screenshots/kite-town/v2-overview.jpg)

## Summit rest pad and lift cloud (2026-12-15, place v167)

Connor chose the lift-cloud option:

- **Summit_Rest:** an 8×8 rest pad (a checkpoint) halfway up the Summit, after the 23rd rock, one flat Standard hop (6) on from the end of row 4. 23 rocks follow it. The lane turn off it is 2 studs longer than the others, so the upper rows sit 2 studs further south.
- **Sticky checkpoint** (`CheckpointService`): checkpoint parts on layer 2 carry `Progress` (landing 0, Loop ledge 1, Spur rest 2, Spur ledge 3, Summit rest 4, Summit ledge 5), and Summit_Rest is `Sticky`. Once it's your checkpoint, landing on a lower tier (its checkpoint volume) doesn't replace it, and neither does landing on Spur_Ledge at the Summit's foot. Standing on an earlier checkpoint pad (the landing ledge, the Loop ledge, the Spur rest pad), the hub, the Home deck, dying or leaving still replaces or clears it, as before. A fall into the catch cloud now puts you back on the rest pad.
- **Lift cloud** (`LiftCloud_Summit`, tag `LiftCloud`) on the shoulders, 32 studs west of the Spur ledge. `SkySpringService` checks on the server that your checkpoint is its `LiftTo` part (Summit_Rest, same layer) and that you aren't carrying a critter (toast "Drop your critter to ride the lift"; the Summit rule stays as it was: a fall that ends in the catch cloud drops the critter). Then it flies you up to the pad on the same path as a return ride (3.5 s). Anyone else gets a toast and stays put, so the lift can't skip the lower half.
- **Tests:** lift refused before the rest pad; checkpoint kept after walking off the rest pad onto the shoulders, after drops onto TerraceHigh, and on Spur_Ledge; the lift carried the player onto the pad in 3.5 s; standing on the landing ledge replaced the checkpoint and the lift refused again; jump bot 9/9 onto, off and before the rest pad. Not tested in play: the carrying refusal.

![Rest pad and lift cloud](screenshots/kite-town/v3-summit-rest-and-lift.jpg)

## Kites and alleys (2026-12-15, place v169)

Connor asked for "more kites and some alleys".

- **Alleys** (`Layouts.Layer2.alleys`): one in each of six clusters (lower town east and west, lower terrace east, upper terrace west, kite field, sail loft). Each is a 5-stud lane between two facing rows of houses, about 50 studs long, with a 6-stud dog-leg halfway and a 4×7 dead-end nook holding two crates and a cloth line (a good spot for a future stray nook). The lanes are cobbles in the terrain itself. Bunting and laundry are strung across them every 7 studs, 11-12.5 studs up. 39 alley houses and 6 crates go through the same checks as the cluster houses (14+ studs from any reachable pad, clear of hunts, boxes, ways down, landing, deck and lift cloud). `auditTiers(2)` also checks every lane is on its tier with nothing standing on it. The peak hamlet and the narrow west terrace have no alley. There are no steps, because the tiers are flat where the alleys are.
- **Kites:** 42 new scenery kites in four shapes (diamond, delta, box, long-tail), 4-6 parts each. They fly from masts on every other cluster house (18-33 up), 8 higher ones over the kite field, and big show kites (10-13 studs, 70-110 up) from the sail loft's lookout, the crow's nest and the clusters. All fly downwind (`WIND`) and stay 25+ studs from the hunt spots and 20+ (show kites 30+) from the course. They're never on short posts, so they don't look like the hunt's kite posts. Bunting lines got two kite tails each, and every fourth cloth on a drying line is a little hung kite.
- **Sway:** each kite is a `Sway` model pivoted on its tether. `Spinners` bobs it on the player's device at 20 Hz within 450 studs of the camera. Cost in Studio: about 0.64 ms per update for 42 kites.
- **Parts:** the layer 2 island scenery went from 3013 to 3915 instances (3377 BaseParts).

![Kites over the terraces](screenshots/kite-town/v4-kites-over-terraces.jpg)
![An alley on the lower town](screenshots/kite-town/v4-alley-east-skirt.jpg)

## Summit spiral (2026-12-15, place v173)

Connor: "Rather than this back and forth uniform parkour path. Can we make it wrap around the mountain?"

- **Route:** the Summit now spirals about 1¼ turns anticlockwise round the peak. It starts at the Spur's ledge (south), runs east, round the back (north), west, then south again, and ends on a new lip ledge on the peak's east side. Layouts generates it: each pad picks the compass jump that best keeps it 1.5 studs off the cliff, and the height follows a steady climb to the lip. Where the second lap runs over the first (the south-east quarter, about 165 studs higher), the first lap runs 14 studs further out, round the second lap's rock.
- **Pieces:** 64 jumps: 52 Standard (gaps 5 to just under the band's limit, rises 0.5 to 4.5 and a few hops down 1.5, rock ledges of 7 shapes), 2 sets of 3 Safe stairs, 2 string bridges between rock spurs, a ledge walk (14 long) with a sprint jump off its end, and 1 kite-anchor post (Tight). The rest pad is at the halfway height, round the back (north-west). The lift cloud sits on the shoulders under it, and the ride now rises on the cloud's side of the pad (`LiftApproach`).
- **Rock:** the peak is one sheer column with a rock shelf spiralling under the route (`peakShelves`, a sandstone path on top). Each shelf step is 12 higher than the one before and 11+ studs below the pads over it, so it can't be climbed, and a fall onto it costs a few pads. There are also outcrops high on the cliff (`peakOutcrops`) and a two-step rock skirt round the back of the foot (`peakSkirt`). The old buttresses and random ribs are gone.
- **No skips:** `auditTiers(2)` now checks the Summit. No pad may be in rock or under an outcrop. No pad may reach a pad 3+ further on. No rock surface (shelf, outcrop, skirt, the shoulders, the peak top) may be reachable from one pad and lead to a pad 3+ further on. Reach is generous: SprintTight's 11.5 plus 2 on the flat, scaled by air time for rises and drops. The jump audit now measures corner-to-corner jumps on the diagonal.
- **Way down:** off the lip's outer (east) side, past the spiral, a long drop to the shoulders.
- **Labels:** the lift cloud (and its label) moved round the back. The Spur's deposit box moved 26 studs off the Summit arch, and deposit boxes stay 8+ from every way down.

![The spiral from above](screenshots/kite-town/v5-spiral-overview.jpg)
![Stairs and shelf on the west side](screenshots/kite-town/v5-route-west-stairs.jpg)

## Autumn ground (2026-12-15)

Connor: "Can we make the grass more orange and yellow on this layer? sort of fall colors".

- A terrain material's colour applies to the whole place, and layer 1 and the hub use Grass. A ray sample of terrain surfaces outside layer 2 found only Grass, Rock, Sandstone and Water. So after building, `IslandBuilder.autumnGround` repaints layer 2's Grass in materials nothing else uses:
  - LeafyGrass, amber-orange `(201, 124, 52)`: the lower town and both terraces.
  - Ground, russet `(186, 98, 50)`: the shoulders and kite field.
- Grass stays `(120, 196, 92)`. Rock, the sandstone cliffs and the cobbled alleys are unchanged.
- Green leaves on layer 2's trees, bushes and tufts (64 parts) turn burnt orange, russet, red or amber, with a little wheat (`autumnLeaves`).

![Autumn overview](screenshots/kite-town/v6-autumn-overview.jpg)
![Lower town ground](screenshots/kite-town/v6-autumn-town-ground.jpg)

## Hillside kit (2026-12-15, place v179)

Connor's hillside kite-maker's town kit (`roblox-research/ideas/bounce-to-the-clouds/art/environment/hillside-town-kit/Hill_Kit_Handoff`, 110 GLBs) now builds layer 2's town.

- **Import.** All 110 GLBs were uploaded through Open Cloud (all Approved; IDs in `docs/data/hill-kit/asset-ids.json`) and inserted into `ServerStorage.HillKitRaw`. As with the canal kit, they arrived grey, with a random yaw, every mesh re-centred and the piece turned 180°. `docs/data/hill-kit/build-templates.luau` rebuilds `ServerStorage.HillTownKit` from them: one Model per piece, pivot at the kit's origin, **front along LookVector (-Z), so pivots.csv snaps are used as they are**, colours from `colors.csv`, attributes `Part`/`ColorName`. Kit meshes are visual only (no collision).
- **Builder.** `src/server/Dev/HillTown.luau`: `house` (ground storey + bodies + attic band + roof, facade windows/boxes/balconies, chimneys, corner turret, stretched to non-kit footprints), `clockTower`, `bellTower`, `stringBridge`, `restPad`, `paint`, `stretch`. `IslandBuilder` uses it whenever `HillTownKit` is in the place (the graybox blocks otherwise).
- **Course.** Every rooftop pad keeps its exact position, size and top; the graybox pad is now invisible and is still the collision. The kit house's walkable top is level with it: an attic band for x.5 storeys, a roof terrace sunk 1 stud for whole storeys, a terrace riser for the 4.5 starts. Fronts face downhill (+Z). The 6 beams are kit string bridges (8/12 stretched to the beam), Summit_Rest and Spur_Rest are kit rest pads with the checkpoint flag, and the three layer 2 deposit boxes are the hillside Cloud Mailbox (the tagged `Mailbox` part is still there, invisible).
- **Houses.** Cluster and alley houses are 3-5 storeys (alley houses near the course step down to 3, then a hipped roof), 12/16/20 wide, with the kit's pitched, slate-dormer, cross-gable, hipped, mansard (open and railed) and parapet roofs. `ridge` is the real roof height, so `auditTiers` still checks what's built. Wings are stretched plain bodies with oculus windows and a hipped roof squashed to their rise.
- **Landmarks** (`Layouts.Layer2.landmarks`, placed after the clusters): a clock tower square in the lower town (tower, fountain, two garden pockets, bench, two lamps), and a bell tower on each terrace.
- **Phone budget.** Layer 2 went from 4,251 parts (520 meshes) to 11,326 parts (9,003 meshes). The kit meshes carry about 387k triangles (118k of them outlines). Cosmetic and course window clip-ons have no outlines, and the far clusters (Sail Loft, Kite Field, Peak Hamlet, Terrace West) have none at all. Houses are `ModelStreamingMode = Atomic`, cosmetic ones with `LevelOfDetail = StreamingMesh`.
- **Not used yet:** StairStreet, RetainingWall, CoveredPassage, StairTower, LeanTo, kit bunting/drying lines (the procedural ones stay), masts, windsocks, kite racks/reels.

![Kit overview](screenshots/kite-town/v7-kit-overview.jpg)
![Town square](screenshots/kite-town/v7-kit-town-square.jpg)
![Rooftop run](screenshots/kite-town/v7-kit-rooftop-run.jpg)
![Alley](screenshots/kite-town/v7-kit-alley.jpg)
![Terraces from below](screenshots/kite-town/v7-kit-terraces-from-below.jpg)

## Hidden cave (2026-12-15, place v182)

At the foot of the town's north-east cliff, the wall up to the lower terrace (entrance about (262, 1024, -471), from Connor's Studio view), a cluster of big rock boulders hugs the wall beside the cloud puffs. A slot between them leads into the cliff, jogs right, and opens into a small domed cave (about 26 across, 16 high) under the terrace: a kite-maker's hideaway with a kite rack, a reel, a crate stack, a bench, a cloud puff and a warm lamp, plus a dimmer glow at the bend. It's walk-in only, with no jumps.

- Data: `Layouts.Layer2.cave` (entrance, forward/right, `path` + `bore`, centre/radius/height, boulders). Built by `IslandBuilder.buildCave` after the islands. The way in is a chain of terrain balls, because rotated FillBlock air leaves smooth rock creeping into narrow cuts.
- A new stray nook, `Loop_CaveNook`, sits inside, so StrayService can put strays there.
- `auditTiers` checks the cave stays sealed: every point of its wall is 4+ inside the lower terrace, its roof is 20+ under the terrace top, and no landing is within 14 of a boulder. The nook is exempt from the open-meadow check.

![Entrance from the street](screenshots/kite-town/v8-cave-entrance-from-street.jpg)
![The gap](screenshots/kite-town/v8-cave-gap.jpg)
![Inside](screenshots/kite-town/v8-cave-inside.jpg)

## Rooftop colour flicker fix (2026-12-15, place v183)

The course pads stay as invisible collision inside the kit houses. `GrayboxBuilder.buildLayer(2)` rebuilt them visible (Transparency 0) whenever the graybox was rebuilt after the islands, which happened for the v182 save. Their faces then sat exactly on the kit houses' walls and decks, so the terracotta pad and the plaster wall flickered through each other (z-fighting) as the camera moved. `buildLayer(2)` now hides the rooftop, beam and rest pads again whenever the islands carry the kit's course dressing, so the build order no longer matters.

![Before](screenshots/kite-town/v9-before-rooftop-close.jpg)
![After](screenshots/kite-town/v9-after-rooftop-close.jpg)

## Screenshots

[overview](screenshots/kite-town/layer2-overview.jpg) · [overview 2](screenshots/kite-town/layer2-overview-b.jpg) · [Loop](screenshots/kite-town/layer2-loop-lower-town.jpg) · [Loop hunt](screenshots/kite-town/layer2-loop-drying-greens.jpg) · [Spur](screenshots/kite-town/layer2-spur-rooftops.jpg) · [Summit face](screenshots/kite-town/layer2-summit-face.jpg) · [Peak](screenshots/kite-town/layer2-peak-crows-nest.jpg)

Houses pass: [overview](screenshots/kite-town/v2-overview.jpg) · [overview west](screenshots/kite-town/v2-overview-west.jpg) · [Loop](screenshots/kite-town/v2-loop-lower-town.jpg) · [Spur](screenshots/kite-town/v2-spur-rooftops.jpg) · [Summit](screenshots/kite-town/v2-summit-face.jpg) · [east skirt](screenshots/kite-town/v2-east-skirt-houses.jpg) · [kite field](screenshots/kite-town/v2-kitefield-houses.jpg) · [sail loft](screenshots/kite-town/v2-sailloft-houses.jpg) · [peak hamlet](screenshots/kite-town/v2-peak-hamlet.jpg)
