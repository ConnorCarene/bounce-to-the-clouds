# Critter motion (all species)

`src/client/Critters/CritterMotion.luau` animates every Model tagged `Critter` on the client (wander, idle bobble, naps, blinking, pet reactions). How each species moves lives in `src/client/Critters/CritterRigs.luau`.

| Species | Gait | What moves |
|---|---|---|
| Puff | biped | `*Foot*` parts shuffle |
| Fluffkin | quad | front paws swing from the shoulders, hind feet shuffle, tail sways; right paw waves on a happy pet |
| Diamondback | quad (slow plod) | 4 legs swing about their hips in diagonal pairs, string tail sways |
| Drifflet | hover | floats, leans into its glide, banks into turns, tail sways and trails |
| Flitwing | hover | wings flap (faster while moving), kite string swings like a pendulum and trails |
| Ribboneel | slither | bounces on its tail coil; a wave runs down bones Spine02..Spine10 |

Any part named `<limb>_Something` (outline, pads, bows) moves with `<limb>`. Hinge points come from the `Hinge_*` empties in each Blender build script (`roblox-research/ideas/bounce-to-the-clouds/art/critters-src/build_<name>.py`); `B(x, y, z)` in CritterRigs converts Blender coordinates to Roblox model space.

## Model changes (2026-12-08)
- Fluffkin: the raised paw became two front legs resting on the ground (`Fluffkin_PawL/PawR`), hind feet split off the body (`Fluffkin_FootL/FootR` + `_Pads`), and separate outlines for each paw, foot and the tail.
- Diamondback: legs split off the body into `Diamondback_LegFL/FR/BL/BR`, each with its own outline; the bow outline moved to `Diamondback_Tail_Outline`.
- Flitwing: wings and tail have their own outlines; `Flitwing_Bows` renamed `Flitwing_Tail_Bows` so the bows swing with the string.
- Drifflet: tail outline split off (`Drifflet_Tail_Outline`).

New versions were uploaded to the same asset IDs (revision 2) and the showcase copies were replaced in place, keeping colours, labels and spots.

## Showcase
`Workspace.CritterShowcase` critters are tagged `Critter` with `WanderRadius = 1.2`, so they potter around their spot without bumping neighbours.

Screenshots: `docs/screenshots/critter-motion-showcase.jpg`, `docs/screenshots/critter-motion-fluffkin-wave.jpg`.

## Not done
- New critters only have their default face parts in Studio, so blink/sleepy/surprised faces don't swap yet (CritterFace needs each species' face part names and the `_Parts.fbx` imports).
- New species aren't in the hunt/pen rolls yet; when they are, the pen and hunt copies pick up this motion automatically (name `Species_id`).
