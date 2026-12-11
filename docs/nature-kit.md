# Nature kit (trees, bushes, flowers, rocks)

2026-12-11. The spawn ring and the three layer 1 islands now use Connor's Claude Design nature kit
(`roblox-research/ideas/bounce-to-the-clouds/art/environment/nature-kit/`, 73 GLBs, prompt
`art/environment/nature-kit-design-prompt.md`) in place of the ball-and-cylinder trees, bushes,
flowers, cloud shrubs and boulders.

## What changed

- **Spawn ring (HubDecor):** trees (round, blossom, fruit), bushes (round, berry), flower patches
  (daisy and tulip clumps at 1.5x), the four flower beds (cobble edge + soil kept, kit tree and
  clumps inside), and new rock clusters, small rocks, mushroom rings and stumps. New: a little grove
  in each of the twelve gaps between the plots by the cloud edge (about 80 more pieces).
- **Islands (IslandBuilder):** every tree is a kit tree at about the old height (round 18 x size,
  pines 18 x size, Daisy's hero tree is `Nat_TreeLandmark_A`); orchards use fruit trees; round
  trees are sometimes blossom or fruit. Cloud shrubs are kit ground clouds (kept solid so hunt
  clouds never spawn inside one); daisy patches are kit clumps; rim boulders are kit rocks. New
  (`Nature` folder per island): reeds round the ponds, lily pads on them, a mushroom ring, stump and
  log by each grove, and rock clusters over the open meadow.
- **Water fix:** the ponds, streams and the canal had no water. With Studio's shorelines terrain,
  water is a separate channel: a water fill no longer replaces solid voxels, and WriteVoxels
  (flattenTop) wipes it. IslandBuilder now digs each basin out (air) and fills the water after
  flattening (`refillWater`), and digs the stream beds before filling them.

Placement logic is unchanged (same seeded scatter, same clearances from paths, steps, hiding spots,
buildings and the village). Solid kit pieces (rocks, stumps, logs) are dropped if they would touch
any solid part of the course (`placeClear`).

## How it's built

- `ServerStorage.NatureKit`: one recoloured Model per piece, pivot at the kit origin (ground point
  under the trunk or the middle; LilyPads at the water surface), front = pivot LookVector. Each
  MeshPart has attributes `Part` and `ColorName`. Collision from the kit's `pivots.csv` (trunks,
  logs, stumps, rocks, bed borders); everything else is non-collide with Box fidelity; outline
  shells cast no shadow.
- `src/server/Dev/NatureKit.luau`: `place(piece, cf, parent, scale)`, `tree(family, pos, height)`,
  `landmark`, `flowerPatch`, piece lists. Both builders fall back to the old primitives if the kit
  isn't in the place.
- Rebuild: `HubGround.build()` and `IslandBuilder.build()` as before.

## Import findings

- Same as the canal kit: GLBs land grey (recoloured from the last name segment via `colors.csv`),
  each piece with a random yaw, every MeshPart re-centred on its own bounds and the piece turned
  180 degrees. Templates are rebuilt from `pivots.csv`, which matched the GLB accessor bounds for
  all 404 meshes: offset (x, y, z) -> CFrame.new(-x, y, -z).

## Checked

- 0 solid kit parts touching course parts (stones, gates, ramps, ledges), hiding spots, critter
  spawns, checkpoints, Sky Springs, safe zones, home clouds or stray nooks.
- Playtest walk (Humanoid:MoveTo): hub routes to the south, west and east plots and the Loop start;
  every path and step line on all three islands (57 segments), 0 stuck.
- Screenshots from a playtest camera: hub plaza and cloud edge, Daisy (hero tree, village, pond),
  Windmill, Hilltop.

## Asset IDs (all Approved, creator user 7011641006)

| Piece | Asset ID |
|---|---|
| Nat_Boulder_A | 128900122739713 |
| Nat_Boulder_B | 132102808543396 |
| Nat_Boulder_C | 75389519666433 |
| Nat_BushBerry_A | 94712982969581 |
| Nat_BushBerry_B | 87462620318178 |
| Nat_BushBerry_C | 132141240287484 |
| Nat_BushRound_A | 131466267296687 |
| Nat_BushRound_B | 138309695761988 |
| Nat_BushRound_C | 125325150145182 |
| Nat_CliffChunk_A | 134033077225827 |
| Nat_CliffChunk_B | 88243098277057 |
| Nat_CliffChunk_C | 107873698237342 |
| Nat_CloudFloat_A | 91157573200844 |
| Nat_CloudFloat_B | 89649673689234 |
| Nat_CloudFloat_C | 124866817646593 |
| Nat_CloudGround_A | 77327875531509 |
| Nat_CloudGround_B | 79969301870835 |
| Nat_CloudGround_C | 137176267239872 |
| Nat_DaisyClump_A | 74249328766482 |
| Nat_DaisyClump_B | 110642425430826 |
| Nat_DaisyClump_C | 134504637020958 |
| Nat_FlowerBedRect_A | 81129657271924 |
| Nat_FlowerBedRound_A | 118489408194214 |
| Nat_GrassTuft_A | 110575596967151 |
| Nat_GrassTuft_B | 138289441460903 |
| Nat_GrassTuft_C | 79619098921610 |
| Nat_Hedge_A | 128055189309173 |
| Nat_Hedge_B | 72073059318702 |
| Nat_Hedge_C | 114269326162320 |
| Nat_LilyPads_A | 93260661252580 |
| Nat_LilyPads_B | 99535127068067 |
| Nat_LilyPads_C | 80504707101236 |
| Nat_Log_A | 102285590525020 |
| Nat_Log_B | 121117496196928 |
| Nat_Log_C | 74603716079091 |
| Nat_MushroomRing_A | 81078070296775 |
| Nat_MushroomRing_B | 110671634098531 |
| Nat_MushroomRing_C | 132894127822276 |
| Nat_Pebbles_A | 99062938202520 |
| Nat_Pebbles_B | 137695609258399 |
| Nat_Pebbles_C | 85691222840509 |
| Nat_Reeds_A | 122880535222460 |
| Nat_Reeds_B | 98762026731065 |
| Nat_Reeds_C | 92650388865793 |
| Nat_RockArch_A | 93489815917144 |
| Nat_RockMedium_A | 126109403716523 |
| Nat_RockMedium_B | 77226467047714 |
| Nat_RockMedium_C | 84501017116019 |
| Nat_RockMoss_A | 125750439639532 |
| Nat_RockMoss_B | 79951580425938 |
| Nat_RockMoss_C | 111909392068813 |
| Nat_RockSmall_A | 98319779077600 |
| Nat_RockSmall_B | 131965852686956 |
| Nat_RockSmall_C | 134863999123732 |
| Nat_Stump_A | 136464340185435 |
| Nat_Stump_B | 71958741640997 |
| Nat_Stump_C | 84598115852478 |
| Nat_TreeBlossom_A | 110403784084050 |
| Nat_TreeBlossom_B | 125412426384425 |
| Nat_TreeBlossom_C | 76027022148246 |
| Nat_TreeCone_L | 108246831982122 |
| Nat_TreeCone_M | 73199702093611 |
| Nat_TreeCone_S | 77948190842954 |
| Nat_TreeFruit_A | 77205022758061 |
| Nat_TreeFruit_B | 79817960132363 |
| Nat_TreeFruit_C | 114197001785485 |
| Nat_TreeLandmark_A | 78085976171934 |
| Nat_TreeRound_L | 105038562226905 |
| Nat_TreeRound_M | 110188378797977 |
| Nat_TreeRound_S | 112803842973641 |
| Nat_TulipClump_Coral | 80605922817206 |
| Nat_TulipClump_Lavender | 118659297895413 |
| Nat_TulipClump_Pink | 118080012441310 |
