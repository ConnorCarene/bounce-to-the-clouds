# Layer 4: Thunder Shelf

The pantry shelf where the sky keeps its thunder. Storms brew in a colossal copper kettle, lightning is
bottled in jars, thunder is packed in drums. Teal moss on plum cliffs, copper and cream props, mint sparks,
a dusk sky.

Base y 3072, Sky Spring at 22,000 Bounce, home family Thunder.

## What's new on this floor

- **Wind lanes** (`Config.Gusts`, `src/client/Movement/WindLanes`): every 4.5 seconds, on the server's
  clock, streaks warn for 0.9 s and then a gust blows for 1.6 s. A windsock shows the way it goes. Crates are
  shelter. No jump needs the wind, and you can always walk against it.
- **Thunder drums**: land on one and it throws you to the next part of the course.
- **Crackle** (`Config.Hunt.Crackle`): the real critter's hiding spot sparks on a steady beat of 1.5 s; the
  decoys spark at random. The older tells work here too.
- **Lightning Bolt**: the slide home, off the Thunderhead, with sharp zigzag bends. A carried critter
  rides along.
- **Storm glow** (`src/client/Visuals/StormGlow`): clouds tagged `StormCloud` light up softly from inside.
  It never flashes, and it's off with reduced motion.

## The zones

| Zone | Where | Course | Critters hide in |
|---|---|---|---|
| Drumroll Loop | round the kettle, up to the Cellar (+48) | cups, crates, planks, drums; the first wind lane | drums, kettles, thunderclouds |
| Gust Spur | up a giant pantry shelf to the Rack (+88, +128) | jars, crates, shelves; two lanes along the shelves | storm jars, kettles |
| Stormcap Summit | up the kettle's steam to the Thunderhead (+280) | storm clouds, three drums, two wind lanes | storm jars, drums |

## Critters (Thunder family)

Common: Boomlet, Zaprat, Sparkram, Wattbat, Ohmster. Uncommon: Zebolt. Rare: Boomceros. Epic: Dynamoose.

## Where things are

- `src/shared/ThunderLayout.luau`: the course and every position (Layouts.Layer4).
- `src/server/Dev/ThunderPieces.luau`: drums, wind lanes, crates, the slide. Built with the graybox.
- `src/server/Dev/ThunderBuilder.luau`: the look. Rebuild all of the floor, in Edit mode:
  `require(game.ServerScriptService.Server.Dev.ThunderBuilder).buildAll()`, then
  `require(game.ServerScriptService.Server.Dev.Playground).build(4)`.
- `ServerStorage.ThunderKit` (scenery), `ServerStorage.HidingSpots` (Drum, StormJar, Kettle).
- `src/client/Dev/ThunderTests.luau`: set the LocalPlayer attribute `ThunderTestRun` in a playtest.

Terrain colours are global in Roblox. This floor uses Concrete and Slate of its own,
and shares floor 3's Limestone (RafterBuilder sets its colour): don't recolour those for another floor.
The free ones left are Asphalt, Glacier, Ice, CrackedLava, Brick and WoodPlanks.
Run `Playground.build(4)` as a separate command after `buildAll()`: in one go it misses the new ground.
