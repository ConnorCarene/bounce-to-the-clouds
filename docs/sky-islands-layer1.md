# Layer 1 sky islands

**Latest: layout B, "Crescent Hills round a Cloud Lake" (2026-12-14).** Branch `week6-crescent-hills` (off `week6-critter-inventory`). Connor picked option B of the top-down proposals and asked for a drop-off on each big island so the trip home goes away. Everything from "Second pass" down is the history of the earlier three-island layout; where it disagrees with this section, this section wins.

## Layout B: Crescent Hills

![Overview: Daisy (front left), Windmill (back), Hilltop (right), the cloud lake in the middle](screenshots/crescent-hills/overview.jpg)

Floor 1 is one horseshoe of hills round a cloud lake, open to the south where the plaza is. The three plateaus climb in a spiral round it, each joined to the next by a sandstone cliff:

| Plateau (zone) | Top | Where | On it |
|---|---|---|---|
| **Daisy** (Loop) | y 100 | south-west leg, center (0, −451), where the Loop lands | canal village, well, giant tree hill, the Loop ledge, a north arm that runs up to the Windmill cliff, a dock out over the lake, the Waterfall Cave in its west cliff |
| **Windmill** (Spur) | y 300 | north arc, center (470, −1330) | windmill hill, barn, wheat, ponds with falls off the outer rim, Spur ledge on the cliff lip above Daisy, the Sky Swing on the north rim |
| **Hilltop** (Summit) | y 500 | east leg, center (1080, −640) | the summit hill and pavilion, pines, a lake, Summit ledge on the cliff lip above Windmill, the Hill Slide start on the south tip |

- **Cliffs** (`Layouts.Layer1.cliffs`): a solid rock column where each upper plateau overhangs the one below (Windmill over Daisy's north arm, Hilltop over Windmill's east end). The Spur and Summit ledges sit on the lip, with the lower plateau's gate 28 studs out from the cliff foot, where Connor's stages will climb.
- **Inner rims face the lake; sub-islands float off the outer rims.** Each plateau has 8 flat hiding spots (`hideSpots`), and the spawn markers still hop between them (HideGroup).
- **Clouds everywhere:** cloud shrubs and meadows on every plateau, cloud banks that roll along the lip and spill down the outer cliffs and the cliff faces (`IslandBuilder` `cloudBanks`), and a dense puff lake.
- **Ways down:** the old safe path and fast drop are gone on floor 1. Off each upper plateau a short walkway ends over the plateau below ("walk off the end: a long drop to Daisy/Windmill"); it's a route zone, so a carried critter rides down with you. Off Daisy, the Lake Leap dock and the cloud hops, or the Loop stones.

## The Cloud Castle (Summit landmark, 2026-12-15)

![The Cloud Castle on Hilltop's lake rim](screenshots/crescent-hills/castle_close.jpg)

Connor asked for a cloud castle mock-up for the Summit. It sits on **Hilltop's west rim, over the lake**, at Hilltop-local (-215, -40), on a cloud plinth 110 across that hangs over the cliff edge. Its courtyard floor is at y 504. It's built by `IslandBuilder` like the other buildings (`{ kind = "castle", ... }` in `Islands.Hilltop.buildings`), so it rebuilds with `buildAll()`.

- A 72-stud square curtain wall with merlons and lilac trim. Four round corner towers: stepped cone roofs at the front, puff domes at the back. The gate faces east into the island, between two small puff-domed towers, with a ramp up from a new path off the ring road.
- A courtyard with a cloud fountain, and a round keep 70 tall with a lilac cone roof, a gold finial and a flag. The top is about 95 over the floor, around y 600.
- **Lookout:** a spiral stair (36 steps) outside the keep climbs to a balcony 50 up (y 554) with a gold railing. The stair arrives on the lake side, and the balcony looks over the lake, the plaza, Daisy and Windmill. It's the `CastleLookout` feature slot, a candidate rare-spawn perch.
- The castle model is streamed `Persistent` so it shows from across the layer.
- **Why the rim, not the summit hill:** on the summit hill (about 250 studs back from the rim) the plateau's edge hid it completely from Daisy and the lake. On the rim it reads from Daisy as a castle on the cliff top. From down on the lake you only see its cloud base, because the cliff is 500 tall. The pavilion stays on the summit hill.
- The castle took over the "clearing in the west pines" hiding spot, which moved to the west meadow by the little hill (-110, 170). All 8 Hilltop spots were re-checked flat (y 500). The Summit ledge, terrace and Cloud Mailbox are far north and unchanged.
- Checks: rebuilt, all four audits pass. Walked from the path up the ramp into the courtyard (5 s), then up the stair to the lookout (7 s), and stood on it. Place saved (version 156).

![Castle from Daisy](screenshots/crescent-hills/castle_from_daisy.jpg)
![Courtyard and the lookout stair](screenshots/crescent-hills/castle_courtyard.jpg)
![From the lookout](screenshots/crescent-hills/castle_lookout.jpg)
![From the lake (only the cloud base shows over the cliff)](screenshots/crescent-hills/castle_from_lake.jpg)

## Deposit boxes (the trip home is gone)

![Daisy's deposit box by the Loop ledge](screenshots/crescent-hills/deposit_loop.jpg)

Each plateau has a **Cloud Mailbox** next to its checkpoint terrace (tag `DepositBox`, attributes `Zone`, `Layer`, `BaseY`; built by `Layer1Pois`). Walk into it, or use its **Deposit critter** prompt, while carrying a critter and it is banked exactly like a nest delivery: same server path (`CarryService.deliver`, logged as `deposit:<Zone>`), same pen placement, and with a full pen it goes to the inventory just as at the nest. You stay where you are and keep hunting. The server checks you're within `Config.Carry.DepositRange` (7 studs across, 9 up) of the box. The drop rule now only matters on the climb up and on the ways down.

## New places to play

| | What | Notes |
|---|---|---|
| **Giant Cloud Mound** | a big trampoline in the middle of the lake | apex 85 to 89 studs, always below Daisy's 100, so it can never reach a plateau (`auditLake`) |
| **Cloud hops** | two lanes of bounce pads between the plaza edge and the mound, one out, one back | each pad throws you onto the next (client arcs in `Bouncers.luau`, tags `Bouncer` + `HopTo`). The lake is `LakePlay`, so falling in doesn't trigger the edge rescue |
| **Lake Leap** | a dock off Daisy's east rim | step off, land on the back lane, hop home |
| **Hill Slide** | Hilltop's south tip down to the plaza edge | tag `Slide`, `SlideSpeed` 85; about 14 seconds top to bottom |
| **Waterfall Cave** | in Daisy's west outer cliff | stairs down from the west road to a lit room 20 under the meadow, a mouth out over the waterfall; the Loop's stray nook |
| **Sky Swing** | on Windmill's north rim | cosmetic swing (tag `Swing`) |

![Lake and mound](screenshots/crescent-hills/lake_mound.jpg)
![Hill Slide](screenshots/crescent-hills/hill_slide.jpg)
![Daisy](screenshots/crescent-hills/daisy.jpg)
![Windmill](screenshots/crescent-hills/windmill.jpg)
![Hilltop](screenshots/crescent-hills/hilltop.jpg)
![Waterfall Cave side of Daisy](screenshots/crescent-hills/waterfall_cave.jpg)
![Sky Swing](screenshots/crescent-hills/sky_swing.jpg)
![Low overview from the south](screenshots/crescent-hills/overview_low.jpg)

## Checks (2026-12-14, Studio)

- `IslandBuilder.buildAll()` then `audit(1)` true, `auditZones(1)` true (no Spur/Summit jumps yet: the stages are Connor's), `auditFastDrop(1)` true (no fast drop on floor 1), `auditLake(1)` true (apex 85, lowest plateau 100, drift 51, nearest rim 322 away).
- **Deposits, one per plateau:** caught a critter on each, walked into that plateau's box, banked in about 2 seconds. Daisy: pen 3→4, owned 61→62, Coins/sec +1. Windmill: pen 3→4, owned 62→63, +2. Hilltop: pen 3→4, owned 63→64, +1. Full pen: owned 64→65, pen stays 4/4, same as the nest.
- **Drop rule:** carrying on the Loop's row-2 rest pad, stepped off: dropped (catchcloud) in 2.1 s and returned to the rest pad.
- **Mound:** highest point reached 89 (< 100). **Hops:** out lane 11 hops in ~10 s to the mound; back lane 12 hops to the plaza. **Lake Leap:** 3 hops to the plaza in 5.7 s. **Cave:** stairs 2.9 s to the room, mouth reached. **Way down off Windmill:** landed on Daisy after 4 s, checkpoint switched. **Hill Slide:** 14 s to the plaza edge.
- Place saved (version 154).

## Data

- `Layouts.Layer1`: plateau centers, `cliffs`, `gates`, `nooks`, `depositBoxes`, `mound`, `hops`, `lakeLeap`, `slide`, `skySwing`, `wallGaps` (where the hub's invisible wall opens for the hop lanes and the slide), `keepClear` (circles the terrain and scatter stay off), the catch clouds and route zones, `wayDown`.
- `Islands.luau`: each plateau in local coordinates as before, plus Daisy's `cave`. `Islands.placed` adds the cliff lobes from the layout.
- New code: `src/server/Dev/Layer1Pois.luau` (boxes and POIs), `src/client/Movement/Bouncers.luau` (hops, mound, slide), `Swing` in `Spinners.luau`, deposit handling in `CarryService`, `LakePlay` skip in `CloudEdgeService`, `Config.Bouncers`, `Config.Carry.DepositRange/DepositHeight`.

## Known gaps (layout B)

- The Spur and Summit stages still don't exist, so Windmill and Hilltop are only reachable by teleport in Studio (or the slide/way-down going the other way). The gates and ledges are where the stages will go.
- The Hill Slide leaves your checkpoint on the Summit ledge; you land on the plaza edge, so it doesn't matter yet.
- The Studio test bots (`ZoneTests`, `LayerTests`, `GrayboxWalk`) still walk the old layout.
- Graybox art: the mailboxes, mound, hop pads, slide and swing are simple parts; the cloud lake reads as a flat white field from high up, and the cloud floor still ends in straight edges.

---

## Earlier layout (history)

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
