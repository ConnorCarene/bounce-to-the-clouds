# Layer 3: Rainbow Rafters

The attic of the sky, where rainbows are made, dyed and hung up to dry. A ring of lilac meadow round a
shallow mirror lake, a timber rain loft on its west side, and one colossal rainbow from shore to shore.
The rainbow is the Summit: you climb its west haunch, walk its crown to the Cloud Loft, and slide home.

Base y 2048, Sky Spring at 5,000 Bounce, home family Drizzle, sky: just after the rain.

## What's new on this floor

- **Double jump** unlocks on landing (`Config.Abilities.DoubleJump`, `src/client/Movement/DoubleJump`):
  one more press in the air, as high as the first, once per airtime. It works on every floor from then on.
  ObbyKit has three bands for it: DoubleSafe, DoubleStandard, DoubleTight.
- **Prism bridges** (`Config.PrismBridge`, `src/client/Movement/PrismBridges`): beams of light that are solid
  3.4 of every 5 seconds and blink before they go. A and B bridges take turns, on the server's clock.
- **Rainbow Slide**: off the Cloud Loft, once round the lake and down to the landing side in about 8 seconds.
  It's a route zone all the way, so a carried critter rides along.

## The zones

| Zone | Where | Course | Critters hide in |
|---|---|---|---|
| Ribbon Loop | the shore and the lake, up to the dye terrace (+48) | vats, planks and spools; first doubles low over grass; 2 bridges | puddles, rain barrels, lily pads (in the lake) |
| Prism Spur | the rain loft's rafters, past the prism garden (+88) to the Eaves (+128) | hanging rafters, buckets, spools; 3 bridges; through the rainbow | umbrellas, rain barrels |
| Arc Summit | up the rainbow to the Cloud Loft (+280) | cloud cushions, weaving through the rainbow; a bridge; the crown | umbrellas |

The rainbow has no collision except the crown's top. The Summit's rest pad (+199.5) is sticky, and a lift
cloud in the garden goes back up to it.

## Critters (Drizzle family)

Common: Puddlehop, Dripsnail, Prismole, Wellyduck, Drizzolotl. Uncommon: Brollyfish. Rare: Raincoon.
Epic: Drizzlesaur.

## Where things are

- `src/shared/RaftersLayout.luau`: the course and every position (Layouts.Layer3).
- `src/server/Dev/RafterPieces.luau`: the rainbow, the slide, bridge tags. Built with the graybox.
- `src/server/Dev/RafterBuilder.luau`: the look. Rebuild all of the floor, in Edit mode:
  `require(game.ServerScriptService.Server.Dev.RafterBuilder).buildAll()`, then
  `require(game.ServerScriptService.Server.Dev.Playground).build(3)`.
- `ServerStorage.RaftersKit` (scenery), `ServerStorage.HidingSpots` (Puddle, Barrel, Brolly, Lily).
- `src/client/Dev/RaftersTests.luau`: set the LocalPlayer attribute `RaftersTestRun` in a playtest.

Terrain colours are global in Roblox, so this floor uses materials the others don't: Snow, Salt, Mud,
Limestone, Basalt and Sand. Don't use those on another floor without checking the colour.
