# Cloud floor round the hub

Connor, 2026-12-11: everything at ground level except a large ring round the spawn is now a puffy
cloud floor, with an invisible wall where the clouds start so players can't walk out onto them yet.

![overview](screenshots/cloud-floor-overview.jpg)

## What's in the place

- **Ground** (`Workspace.HubGround.Ground`): a solid disc, radius 260, top at y = 0, with the old
  Baseplate's grey stud look. It holds the plaza, stalls, the plot ring and pens (out to ~195), the
  Loop's start pad (~200) and the safe path's landing (~232).
- **Cloud floor**: the old `Baseplate` (same 2048 x 2048 size and name), now white and smooth with
  its top at y = -0.5, just under the ground disc.
- **CloudEdge**: three rows of puffs along the rim, the inner row spilling a few studs onto the ground.
- **CloudField**: medium puffs out to ~420 from the spawn, then big rolling ones to the Baseplate's
  edge. The layer-1 cloud sea (IslandBuilder) already covers its own rectangle under the islands, so
  the field skips that.
- **CloudWall**: 96 invisible segments in a ring at radius 257, 40 tall. CanCollide on; CanQuery
  and CanTouch off, so the camera, clicks and prompts go straight through.

Puffs don't collide (the floor under them does), and have no shadow, queries or touches. About
1,500 puffs in all, similar to the cloud sea; with streaming on, distant ones stream out on phones.

## Safety net (`CloudEdgeService`)

A fall off an island can still land out on the clouds past the wall. Anyone standing there (outside
the wall, below y = 20) for 1.5 s is sent back to the plaza, and a carried critter is dropped
(reason `cloudedge`). A fall into a catch cloud with a course checkpoint is still CheckpointService's
job and happens first. Tuning is in `Config.HubGround`.

## Rebuild

From the command bar: `require(game.ServerScriptService.Server.Dev.HubGround).build()`. It's
separate from `IslandBuilder.buildAll()`.

## Checked (Studio, 2026-12-11)

- Raycasts: ground under the plaza, plots, pens, Loop start, both home drops; cloud floor outside.
- Walking into the wall from three directions stops at radius 255.4, jumping too.
- Placed on the clouds at (0, 5, 320): back at the plaza in 2.1 s. Dropped from (450, 150, 100):
  back in 3.2 s. Standing inside the ring: left alone.
- Sky Spring tests `short0` (falls short, rides the Home Cloud home) and `land1000` pass. `homeRide`
  errors in the test bot itself (it can't find a layer-2 spawn marker), not in the game.
- No console errors on server start.
