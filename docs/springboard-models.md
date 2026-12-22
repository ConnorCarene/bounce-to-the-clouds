# Springboard models

Connor asked (2026-12-22) for new springboard models from Design, imported into the game with animations. The seven tiers in `TrainingConfig.Boards` now each have a Blender-made model, and the boards move when you train.

## The looks

From toy to playground gear to machine to sky magic. Mutation colours (gold, near-black, rainbow, deep indigo) stay off on purpose.

| Tier | Model | Look | Deck top (studs) | What moves |
|---|---|---|---|---|
| Wooden Board | `WoodenBoard` | Plank deck on two cloud cushions, coral sticker | 1.6 | Cushions squash, deck dips |
| Coil Spring | `CoilSpring` | Mint pad on one fat coil in a cloud base | 2.8 | Coil squashes, pad dips |
| Trampoline | `Trampoline` | Coral rim, sky-blue bed, six legs, scalloped skirt | 2.3 | Bed dips |
| Spring Stack | `SpringStack` | Three stacked coils, coral pad, pressure dial | 3.3 | Coils squash, dial needle swings |
| Jet Spring | `JetSpring` | Two toy rocket boosters, slate platform | 3.4 | Coils squash, puffs from the vents and boosters on a hit |
| Comet Coil | `CometCoil` | Peach comet head, ice-blue tail spiralling down, orbiting pebbles | 3.62 | Tail spins, pebbles orbit, sparkles |
| Star Spring | `StarSpring` | Pearl star floating over glowing lavender rings | 4.0 | Star floats and dips, rings glow, star motes drift up |

Design canvas with every view: see the project thread. Sources (shapes, build and render scripts) live in the project files under `art/props/springboards/`.

## How it fits together

- **Models** live in `ServerStorage.Springboards`, one Model per tier named by `TrainingConfig.Boards[i].Model`. They're built in Studio by `build-springboards.luau` (made by `make_templates_luau.py` from the Blender export's json) from the uploaded FBX. Each MeshPart has a `Group` attribute (Base, Spring, Pad, Spin, Orbit, Glow, Needle); the model carries `DeckHeight`, `Drop`, `SpringBottom`/`SpringTop`, `Float`, `NeedlePivot`/`NeedleAxis`; an invisible `Root` part holds one Attachment per effect point with a `Kind` attribute.
- **Server** (`TrainingService.buildBoard`): clones the tier's model as `Look` into the plot's `Springboard` model, adds an invisible `Deck` (stand on it, holds the Train prompt) and `Body` (collision), and sets `DeckHeight`. If the model is missing it builds the old part stand-in (`Look.Kind`). Training and upgrades stand you on that board's `DeckHeight`.
- **Client** (`TrainingGame`): while you train it sets the board's `Squash` (0..1, from how low you are in the bob) and `HitAt`/`HitPerfect` on each hit, and sinks you with the pad by `Drop × Squash`.
- **Client** (`src/client/Visuals/SpringboardMotion`): moves the groups each frame for boards within 160 studs, and makes the particle emitters from the `Kind` attachments with Roblox's built-in smoke and sparkle textures.

## Re-making a model

1. Edit the shape in `springs.py`, then `python3 build_springs.py <Name> <out> render` (needs `pip install bpy==5.3.0 scikit-image`).
2. Upload the FBX as a Model (Open Cloud) and insert it under `Workspace.SpringboardsImport`, named as the model.
3. Run `build-springboards.luau` in Studio's edit mode; it rebuilds `ServerStorage.Springboards` and reports place and size errors.
