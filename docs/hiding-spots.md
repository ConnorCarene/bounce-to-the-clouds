# Hiding spots

**Date:** 2026-12-22, branch `more-spawns`. Connor asked for more spawns and more kinds of hiding spot.

## Kinds

Rainbow Rafters adds Puddle, Barrel, Brolly and Lily; Thunder Shelf adds Drum, StormJar and Kettle.

Clouds stay on both floors. Six other things join them, listed with their poses in `src/shared/HidingSpots.luau`:

| Floor | Kind | Tell (the critter's own one only) |
|---|---|---|
| Meadow Hills | Bloom | two petals open, eyes look out |
| Meadow Hills | Toadstool | the cap tips back, eyes under it |
| Meadow Hills | Bale | a white head pops up on top, blue feet poke out, it rocks |
| Kite Cliffs | KitePost | the tail swings against the wind |
| Kite Cliffs | Basket | the cloth lifts, eyes look out |
| Kite Cliffs | Pinwheel | the wheel spins backwards, ears and eyes pop up |

- A spot's `kinds` (or its island's) in `src/shared/Islands.luau` say what suits it. Each new critter there picks a cloud (`Config.Hunt.CloudChance`: 40% on floor 1, 15% on floor 2) or one of those kinds. Its decoys are the same kind, without the critter's bits.
- Models live in `ServerStorage.HidingSpots.<Kind>`. If one is missing, a cloud goes there instead.
- Strays still hide in a ground cloud with no decoys.

## Spawns

Six critters at once on every hunt island (it was 3), and 4 on the Peak (it was 2). Spots per island: 16 on floor 1 (it was 8), 12 on the Town and Upper Terrace and 10 on the Peak (it was 5). The new spots were picked on open flat ground measured in the built map.

After changing spots or spawns, refresh only the markers, in Edit mode:

    require(game.ServerScriptService.Server.Dev.GrayboxBuilder).buildHunt(1) -- and (2)

## Which critter

Any of the floor's eight species, by rarity (`Config.Hunt.RarityWeights`): the Summit has the best odds. `HuntForce` on Workspace takes a species too, for example "Big Nimbee".
