# Floors 1 and 2: cleanup (2026-12-22)

Connor asked for a pass over Meadow Hills and Kite Cliffs: clean up, and change whatever helps.
Branch `floors-1-2-polish`, off `floor3-rainbow-rafters`.

## Play

- **Decoys:** a critter that hides near a wall or a wide prop now looks further out (`Config.Hunt.DecoyFarRadius`)
  for its decoys, on dry, open ground, before settling for a small one.
- **Strays, Sky Showers and dailies** only use places players can reach (`Layouts.openZones`). Windmill and
  Hilltop joined once their climbs were built (docs/floor1-climbs.md).
- **Bounce clouds** have blue puffs. White ones on the ground are where critters hide.
- **Flitwing's** string tail trails behind it.
- **Safe ground** reaches under the Loop's first stones and round its start pad (`SafeZone_LoopApproach`), so
  walking up to the start and back keeps a carried critter. Falling off the stones still drops it
  (attribute `MaxFallIn`: landing there from over 10 studs up counts as a fall). To rebuild
  only that box: `require(game.ServerScriptService.Server.Dev.GrayboxBuilder).buildLoopApproach()`.
- Sprint on Shift and the reveal camera that dodges clutter were finished on older branches and missing
  here. Both are in.

## Map

- **Cloud sea:** fewer, wider puffs (`SEA_PUFFS` in IslandBuilder). It was the plaza's heaviest scenery.
- **`Dev/MapTidy`** measures the finished terrain and settles a floor onto it: paths and steps come up out of
  the ground, the grass under them is repainted so no blades grow through, crop rows stop at paths, props sealed
  in rock or hanging in the air go, street lamps stand on the paving. The builders run it last. It also runs on
  the saved map, and a second run changes nothing:

  ```lua
  require(game.ServerScriptService.Server.Dev.MapTidy).run(workspace.SkyIslands.Layer1_MeadowHills)
  ```

- **Floor 2's** soft cloud floor ends in puffs, not a straight edge.
- The windmill's sails no longer flicker against their arms.

## Tests

`CourseTests` runs the routes of both floors (it replaces the course parts of `GrayboxWalk`). `CarryTests`,
`SkySpringTests` and the teleport tests look for today's spawns and pads. `LayerTests` and `ZoneTests` tested
geometry that no longer exists and are gone.

A press on a catch prompt within about 1.5 s of a script teleport can fail: the server still has the player at the
old place. Tests should wait or press again.

