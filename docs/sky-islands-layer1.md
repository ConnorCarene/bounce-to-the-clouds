# Layer 1 sky islands (first pass)

**Date:** 2026-12-09. **Branch:** `week5-sky-islands` (off `week4-pen-tiers`). Reference art: `docs/reference/skyislands/`.

Layer 1 (Meadow Hills) is now three big floating islands, one per zone, joined by the obby stages. This **replaces** the old ground-level graybox for layer 1 (the pillar climb, the Spur and Summit pad rows and their walkways). Zones, odds, checkpoints, strays, the drop rule and the hunt all work as before, just on the new layout.

![Overview](screenshots/islands-over1.png)
![Daisy island from the Loop's stones](screenshots/islands-daisy1.png)
![Windmill island](screenshots/islands-wind1.png)
![Hilltop island](screenshots/islands-hill1.png)

## The islands

| Island (zone) | Top | Size | Where | Vibe |
|---|---|---|---|---|
| **Daisy** (Loop) | y 20 | ~90 × 80 | just north of the plaza, inside the plot ring | meadow village: two cottages, a well, the big tree on a hill, a pond and waterfall |
| **Windmill** (Spur) | y 36 | ~115 × 95 | north-east, past the plot ring | farmland: windmill on a hill (sails turn), barn, cottage, wheat fields, haystacks, waterfall |
| **Hilltop** (Summit) | y 52 | ~115 × 100 | north-west, past the plot ring | the top of the layer: summit hill with a pavilion and stone steps, pines, a lake, twin waterfalls |

Each island is its zone's spawn ledge. Standing anywhere on an island sets its landing terrace as your checkpoint.

## The course

- **Loop (Daisy Loop):** start pad by the plaza (−30, −36), 5 Safe-band stones up the island's west side, then a step onto the west terrace. Arch and zone board by the start pad.
- **Spur (Windmill Spur):** leaves the Daisy island's north gate. 7 jumps north (4 Standard, 3 Safe, rest pad after the first), crossing the plot ring between plot 1 and plot 2's pen, onto the Windmill island's south terrace.
- **Summit (Hilltop Summit):** leaves the Windmill island's west gate. 7 Standard jumps west (rest pad in the middle) onto the Hilltop island's east terrace.
- **Ways down:** Hilltop → a wooden bridge east that ends in a 13-stud drop onto the Windmill island → a bridge south that ends in a 13-stud drop onto the Daisy island → safe path (off the south-east rim, ramps down to the ground east of the plaza) or fast drop (off the east gate, 3 jumps down and an exit pad).
- **Audits pass:** `audit(1)` (Loop, all Safe), `auditZones(1)` (all Spur and Summit jumps in their bands), `auditFastDrop(1)` (all Standard, 34+ studs from the safe path).
- **Cloud sea:** catch clouds under the Daisy island, the stones and the far sea, dressed as white puffs. A fall returns you to your checkpoint (checked in a playtest: fell off the Hilltop island, back on its terrace).

## Critter hiding

- Each island has 6–8 **hiding spots** (`Islands.luau`, tag `HideSpot`). Its 2 spawn markers hop to a random free spot each time they roll a new critter, so critters aren't always in the same place. A dropped critter keeps its spot.
- **Cloud shrubs** (white puff clusters) sit by most spots, so a disguised cloud blends in among them. They're solid, so hunt clouds never spawn inside one.
- Playtest: all 6 spawns dressed on their islands with their decoys (a few decoys can't find room on the bumpier spots).

## Built to iterate

- **Data:** `src/shared/Islands.luau` holds every island: outline (lobes), hills, ponds and waterfalls, paths, trees, buildings, crops, shrubs, flowers, hiding spots and **feature slots**. The course is in `Layouts.Layer1`.
- **Feature slots** are empty anchors (tag `FeatureSlot`, with a note) where later mini-obbies and secrets go, for example the big tree climb, the windmill sails ride, the barn loft, the pavilion roof perch and stepping stones across the lake.
- **Rebuild** after editing either file (Edit-mode command bar), then save the place:
  `require(game.ServerScriptService.Server.Dev.IslandBuilder).buildAll()`
  It rebuilds the course (`GrayboxBuilder`) and then the islands (`Workspace.SkyIslands` plus terrain). The Studio require cache applies, as in zones-layer1.md.
- Islands are Roblox **terrain** (grass top, sandstone cliffs, rock spires) plus simple parts. A terrain surface sits 2 studs above a full voxel, so `IslandBuilder` sets the top voxel layer half full; island tops must be multiples of 4.

## Code changes

- `GrayboxBuilder`: island gates, spawns from hiding spots, a route zone and a `CheckpointVolume` per island lobe, a fast drop that can start at a gate, per-zone way-down text. Layer 1 pads now float.
- `HuntService`: spawns with a `HideGroup` hop between hiding spots.
- `CheckpointService`: a `CheckpointVolume` sets its anchor (the island's terrace) as your checkpoint.
- `client/Visuals/Spinners`: turns models tagged `Spin` (the windmill's sails).

## Known gaps

- The Studio test bots (`ZoneTests`, `LayerTests`, `GrayboxWalk`) still walk the old layout and need updating before they're useful again.
- The timing targets (Spur ~1.5×, Summit ~2× the Loop) aren't measured yet, and the walk across each island now adds to every stage.
- First-pass art: the landing terraces are plain stone slabs, waterfalls are flat sheets, and the stones are colored by role (green jump, teal rest, yellow twist, orange fast drop).
