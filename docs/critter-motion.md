# Critter motion (all species)

`src/client/Critters/CritterMotion.luau` animates every Model tagged `Critter` on the client (wander, idle bobble, naps, blinking, pet reactions). How each species moves lives in `src/client/Critters/CritterRigs.luau`.

| Species | Gait | What moves |
|---|---|---|
| Puff | biped | `*Foot*` parts shuffle |
| Fluffkin | quad + crawl | leans 40° forward onto its front paws like a prowling cat while moving (paws stretch to keep reaching the ground), hind feet shuffle, tail sways; right paw waves on a happy pet |
| Diamondback | quad (slow plod) | 4 legs swing about their hips in diagonal pairs, string tail sways |
| Drifflet | hover | floats, leans into its glide, banks into turns, tail sways and trails |
| Flitwing | hover | wings flap (faster while moving), kite string swings side to side like a pendulum and trails |
| Ribboneel | slither + lie | lies down flat to move and slithers like a snake (big wave down bones Spine02..Spine10, head held up and looking around); stands back up on its tail coil with a gentle sway when it stops |
| Cloudapillar | quad | feet shuffle side by side, flat on the ground |
| Moomulus, Alpuffa, Dachsock | quad | 4 legs in diagonal pairs, tail sways (Dachsock's wags) |
| Nimbee | hover | wings flap |
| Billowhale | hover | flukes beat up and down, fins paddle slowly |
| Deltaray | hover | glides; string tail sways |
| Skirrel, Frillow, Drakite | biped | feet shuffle, tail sways; Frillow's arms swing, Drakite's wings flutter |

Any part named `<limb>_Something` (outline, pads, bows) moves with `<limb>`. Hinge points come from the `Hinge_*` empties in each Blender build script (`roblox-research/ideas/bounce-to-the-clouds/art/critters-src/build_<name>.py`); `B(x, y, z)` in CritterRigs converts Blender coordinates to Roblox model space.

## Model changes (2026-12-08)
- Fluffkin: the raised paw became two front legs resting on the ground (`Fluffkin_PawL/PawR`), hind feet split off the body (`Fluffkin_FootL/FootR` + `_Pads`), and separate outlines for each paw, foot and the tail.
- Diamondback: legs split off the body into `Diamondback_LegFL/FR/BL/BR`, each with its own outline; the bow outline moved to `Diamondback_Tail_Outline`.
- Flitwing: wings and tail have their own outlines; `Flitwing_Bows` renamed `Flitwing_Tail_Bows` so the bows swing with the string.
- Drifflet: tail outline split off (`Drifflet_Tail_Outline`).

New versions were uploaded to the same asset IDs (revision 2) and the showcase copies were replaced in place, keeping colours, labels and spots.

## Testing
Set the model attribute `HoldPose` to `"walk"` or `"sleep"` (on the client, during a playtest) to freeze a critter in that pose on the spot.

## Showcase
`Workspace.CritterShowcase` critters are tagged `Critter` with `WanderRadius = 1.2` (Fluffkin 1.8, Ribboneel 2.2 so their crawl/slither has room to show), so they potter around their spot without bumping neighbours.

Screenshots: `docs/screenshots/critter-motion-*.jpg` (showcase, Fluffkin wave and crawl, Ribboneel slither top/side).

## Not done
- New critters only have their default face parts in Studio, so blink/sleepy/surprised faces don't swap yet (CritterFace needs each species' face part names and the `_Parts.fbx` imports).
- New species aren't in the hunt/pen rolls yet; when they are, the pen and hunt copies pick up this motion automatically (name `Species_id`).
