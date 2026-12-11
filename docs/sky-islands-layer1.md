# Layer 1 sky islands

**Date:** 2026-12-09. **Branch:** `week5-sky-islands` (off `week4-pen-tiers`). Reference art: `docs/reference/skyislands/`.

Layer 1 (Meadow Hills) is three big floating islands, one per zone, joined by the obby stages. They **replace** the old ground-level graybox for layer 1 (the pillar climb, the Spur and Summit pad rows and their walkways). Zones, odds, checkpoints, strays, the drop rule and the hunt all work as before, on the new layout.

**Second pass (same day):** Connor asked for islands at least 500 studs across. Each island's main body is now a 500-stud circle with bumps on its rim that take it to 550-600, and they sit outside the plot ring with longer stages between them. A lap round the ring road of one island takes about a minute and a half at walk speed.

**Third pass (same day):** Connor asked for a lot more height between the islands and said to leave the obby between them to him. Windmill now sits 200 studs above Daisy and Hilltop 200 above Windmill, with deeper rock undersides. The Spur and Summit stages are removed: each upper island keeps its landing terrace (checkpoint) and the lower island keeps the stone gate where its stage will start. **Fourth pass:** Connor asked for more verticality in the obby. Daisy went up to 100 (Windmill 300, Hilltop 500), and the Loop is now a tall switchback: 4 rows of 8 stones up Daisy's south cliff, each stone 3 up, a rest pad and checkpoint at the end of each row. The ways home off Daisy end in long drops onto the hub ground. **Fifth pass (2026-12-10):** Connor asked for more verticality on the islands: bigger hills and small floating sub-islands. The main hills are now 40 (Daisy's giant-tree hill), 34 (Windmill's) and 60 (Hilltop's summit) studs tall, and the smaller hills 10 to 22. Each island has 7 or 8 sub-islands (`subIslands` in Islands.luau), 18 to 40 studs across and up to 70 studs above or 40 below its meadow, kept clear of where the stages will climb. They're scenery for now (a tree or two, cloud shrubs), ready for secrets or rare spawns. All 42 hiding spots were checked to still sit on flat meadow.

![Daisy with its sub-islands, Windmill above](screenshots/islands-v-daisy.png)
![Windmill](screenshots/islands-v-wind.png)
![Hilltop](screenshots/islands-v-hill.png)
![All three, stacked](screenshots/islands-v-over.png)

The older screenshots below are from before the height passes.

![Overview](screenshots/islands-big-over.png)
![Daisy island's village and big tree](screenshots/islands-big-daisy.png)
![Windmill island, Hilltop behind](screenshots/islands-big-wind.png)
![Hilltop island from the Summit's terrace](screenshots/islands-big-hill.png)

## The islands

| Island (zone) | Top | Center | Vibe |
|---|---|---|---|
| **Daisy** (Loop) | y 100 | (0, −451), north of the plot ring | meadow village of six cottages round a green with a well, the giant tree on a big central hill, a cloud-shrub meadow, groves, two ponds with waterfalls, a little gazebo on a hill |
| **Windmill** (Spur) | y 300 | (615, −451), east of Daisy | farmland: a 2.5× windmill on its hill (sails turn), barnyard with a big barn, two cottages and a well, an orchard, four wheat fields, haystacks, a pond and waterfall |
| **Hilltop** (Summit) | y 500 | (615, −1081), north of Windmill | the top of the layer: a 24-stud summit hill with a 2× pavilion and stone steps, a lake, twin waterfalls off the north point, pine woods, two cottages |

Each island has a ring road round its main hill plus roads to its landing terrace, gates and bridges. Each island is its zone's spawn ledge: standing anywhere on it sets its landing terrace as your checkpoint.

The island centers are worked out in `Layouts.Layer1` (`islandCenters`): Daisy's from where the Loop lands, then Windmill and Hilltop from Daisy's (`ISLAND_RISE` = 200 studs up each).

## The course

- **Loop (Daisy Loop):** start pad just north of the plot ring, past plot 1 (−60, −190). A switchback of 4 rows of 8 Safe-band stones (gaps 3.5, every stone 3 up) along Daisy's south cliff, the rows alternating between z −190 and −178.5. The end of each of the first three rows is a rest pad and checkpoint. A twist stone at the top turns north, then a flat step onto Daisy's south terrace at 100 (34 jumps). Playtest: falling off a row returns you to the last rest pad. Arch and zone board by the start pad.
- **Spur (Windmill Spur):** stage not built yet (Connor is designing it). It will climb 200 studs from Daisy's east gate to Windmill's west terrace `SpurLedge`.
- **Summit (Hilltop Summit):** stage not built yet. It will climb 200 studs from Windmill's north gate to Hilltop's south terrace `SummitLedge`.
- **Ways down:** from Hilltop, a long, almost flat wooden bridge south (60 studs east of where the Summit will climb) out over Windmill; walk off its end and drop about 200 studs onto Windmill. From Windmill, the same west onto Daisy. From Daisy, the safe path (a bridge off the south-east rim that ends 92 studs over the hub ground near plot 3: walk off and drop home) or the fast drop (off Daisy's south gate, 4 jumps down, then step off its exit pad and drop home). The home drops are route zones too (`homeDrops`). The drops are route zones, so a carried critter rides down with you. Playtest: walked off Windmill's bridge, landed on Daisy 2 seconds later and the checkpoint switched to Daisy.
- **Stray nooks:** until the stages exist, the Spur's and Summit's strays wait on the meadow near each landing terrace.
- **Audits pass:** `audit(1)` (Loop, all Safe), `auditZones(1)` (no Spur or Summit jumps until the stages are built), `auditFastDrop(1)` (all Standard, 42+ studs from the safe path).
- **Cloud sea:** one catch cloud under all three islands, reaching 200 studs past each island's main body, plus strips under the Loop's stones and the fast drop. Its floor is solid now, because past the hub's Baseplate there is nothing else to land on. Playtest: walked off Hilltop's east point and was carried back to its terrace.
- `Config.SkySpring.HeightCeiling` went from 80 to 650: Hilltop's top is 500 and its hill and pavilion go well above that.

## Critter hiding

- Each island has 14 **hiding spots** (`Islands.luau`, tag `HideSpot`) spread over the whole island, each on flat meadow. Its 3 spawn markers (was 2) hop to a random free spot each time they roll a new critter. A dropped critter keeps its spot.
- **Cloud shrubs:** every hiding spot gets two or three white puff shrubs just past its open floor, and each island has one or more cloud-shrub meadows, so a disguised cloud blends in. They're solid, so hunt clouds never spawn inside one.
- Playtest: all 9 spawns dressed on their islands with their decoys.

## Built to iterate

- **Data:** `src/shared/Islands.luau`, in island-local coordinates (studs from the island's center): outline (lobes), hills, ponds and waterfalls, paths, steps, hand-placed trees, groves, orchards, buildings (with `scale`), crops, haystacks, cloud-shrub meadows, flowers, hiding spots and **feature slots**. `Islands.placed()` turns an island into world coordinates; the builders only use that. The course is in `Layouts.Layer1`.
- **Scatter:** groves, orchards, lone trees (`scatterTrees`), shrubs and flower patches (`scatterFlowers`) are placed at random by `IslandBuilder`, seeded so a rebuild gives the same island, and kept off the paths, ponds, buildings, fields and the hiding spots' open floor.
- **Feature slots** are empty anchors (tag `FeatureSlot`, with a note) where later mini-obbies and secrets go. Five per island, for example the giant tree climb, cloud-meadow puff hopping, the windmill sails ride, the barn loft, a hay-bale hop, an orchard maze, the pavilion roof perch, stepping stones across the lake and a log run through the pines.
- **Rebuild** after editing either file (Edit-mode command bar), then save the place:
  `require(game.ServerScriptService.Server.Dev.IslandBuilder).buildAll()`
  It rebuilds the course (`GrayboxBuilder`) and then the islands (`Workspace.SkyIslands` plus terrain). The Studio require cache applies, as in zones-layer1.md.
- Islands are Roblox **terrain** (grass top, sandstone cliffs, rock spires) plus simple parts. A terrain surface sits 2 studs above a full voxel, so `IslandBuilder` sets the top voxel layer half full, and island tops must be multiples of 4. The grass is two voxels deep: a half-full grass voxel over rock renders as rock.
- About 5,500 parts for the three islands, plus about 1,000 for the cloud sea.

## Known gaps

- The Studio test bots (`ZoneTests`, `LayerTests`, `GrayboxWalk`) still walk the old layout and need updating before they're useful again.
- The Spur and Summit stages aren't built (Connor's), so Windmill and Hilltop can only be reached in Studio for now (teleport). Their timing targets (Spur ~1.5×, Summit ~2× the Loop) wait on the stages.
- The Loop's start pad is about 190 studs from the plaza now (a 12-second walk).
- First-pass art: the landing terraces are plain stone slabs, waterfalls are flat sheets, the stones are colored by role, and the cloud sea ends in a straight edge.
