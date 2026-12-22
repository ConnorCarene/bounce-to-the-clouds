# Springboard training

Connor's design (2026-12-15): train Bounce on a springboard with a timing mini game, and pay Coins to upgrade the board into new tiers with new looks. First pass: the Wooden Board with the full training loop and a working Coins upgrade path.

## Where things are

| What | File |
|---|---|
| Every number (speed-up, max multiplier, zone sizes, miss penalty, board tiers, placement) | `src/shared/TrainingConfig.luau` |
| Boards on the plots, sessions, Bounce gains, Coins upgrades, server checks | `src/server/Services/TrainingService.luau` |
| The ring mini game UI, input, character bob | `src/client/Ui/TrainingGame.luau` |
| Saved tier | `data.boardTier` in `PlayerData` (default 1, no schema bump) |

## How it plays

- Every nest plot has a springboard at its back-left corner (`Placement.Offset`). An empty plot shows the Wooden Board; your plot shows your tier.
- Walk onto it and press **Train** (only shows on your own board). You're held on the deck and bob up and down. The phone's thumbstick and jump button hide, and Space stops jumping.
- A ring with a green zone and a gold **Perfect** zone in its middle. A white hand spins from 12 o'clock, clockwise first.
- **Tap anywhere** (phone), **Space** (PC), a click, or gamepad A while the hand is in the zone:
  - Good or Perfect: +Bounce, streak +1, the hand speeds up ×1.07 (max 360°/s, from 140°/s), turns round, and the zone jumps 100–230° ahead (the first zone starts straight opposite the hand, `StartZoneOffset`). The zone narrows 0.5° a hit (26° to 16° half-width). From a streak of 5 it also creeps towards the hand at 25°/s.
  - Miss (tapped outside the zone, or the hand swept right past it): streak, speed and zone width reset, and taps are ignored for 0.5 s. The zone moves straight across from the hand (as at the start), so the hand can't sweep through it during that 0.5 s and score a second miss (fixed 2026-12-22).
- Bounce per hit = 1 × board multiplier × streak multiplier (1 + 0.1 per hit in a row, max ×3) × (Perfect ? 2 : 1), rounded.
- **Upgrade** button (in the training panel) buys the next tier with Coins; the board is rebuilt in the new look under you. **Stop** ends training. Walking/teleporting away, dying, carrying a critter or a Sky Spring flight also stop it.

## Board tiers

Multipliers from design-plan.md §4; costs rescaled to the ×50-a-floor economy (first guesses). Only the Wooden Board has its intended look; the rest are placeholder looks built from three shapes (Plank, Coil, Trampoline) until the art pass.

| Tier | Name | Cost | Multiplier |
|---|---|---|---|
| 1 | Wooden Board | free | ×1 |
| 2 | Coil Spring | 250 | ×3 |
| 3 | Trampoline | 50K | ×10 |
| 4 | Spring Stack | 3M | ×35 |
| 5 | Jet Spring | 150M | ×120 |
| 6 | Comet Coil | 7.5B | ×400 |
| 7 | Star Spring | 400B | ×1,500 |

## Anti-cheat

The game state runs on both sides from the server's seed, so the zone jumps to the same place without a round trip. The client sends each tap with the hand's angle. The server keeps its own copy moving on its own clock and only believes a tap within 0.3 s of travel of where its hand is; it owns the streak and Bounce, ignores taps in the miss lockout, refuses hits under 0.12 s apart, and counts a sweep-past it detects itself as a miss. A cheat can at best claim Perfect on every honest pass (bounded by the real hand speed).

## Studio testing

- Workspace attribute `TrainStart` (any value): starts every player training.
- Workspace attribute `TrainAutoplay` = `perfect` / `good` / `miss` / `none`: the client taps for you.
- Workspace attribute `BoardTier` (number): sets every player's tier (saved).

Tested 2026-12-15 in Studio: perfect autoplay held a 29-hit streak to ×3.0 and max speed; good hits gave the expected rounded gains; misses reset the streak; upgrade to Coil Spring spent 250 Coins, rebuilt the board, and the tier survived a stop/replay. Not yet tried on a real phone.

![Training](screenshots/training/w_train.jpg)

## Sounds and the Settings menu (2026-12-15)

- Good plays a quick two-note rising chime, Perfect a fast arpeggio with sparkle, Miss a soft falling "wah-wah". They were made for this game by `roblox-research/ideas/bounce-to-the-clouds/art/audio/training/make_sounds.py`, so there's no licensing risk. Uploaded as Audio 79021510145658 (good), 80830379532090 (perfect), 126322312420959 (miss). Ids and volumes are in `TrainingConfig.Sounds`; they play in the `SoundService.Training` SoundGroup.
- New **Settings** button (left, under Index) opens a panel of on/off switches from `src/shared/SettingsConfig.luau`. The first one is **Training sounds**. `SettingsService` saves them in `data.settings` and mirrors them as `Setting_<Key>` player attributes; `SettingsConfig.isOn(player, key)` reads them.
- Studio-tested: all three sounds load and play on their results; switching Training sounds off stops them and the switch shows OFF.

## Signs and the upgrade animation (2026-12-22)

- Each board's sign is painted in that board's colours (`TrainingConfig.Boards[i].Sign`: plate, trim/text outline, post), with the name and "xN Bounce" on both faces (SurfaceGuis).
- Buying a tier: the server marks the new board `UpgradedAt`; `src/client/Visuals/SpringboardMotion` grows it out of a cloud poof with confetti and a springy overshoot, then pops the sign up. You hop with the Perfect chime. The Studio `BoardTier` attribute plays it too.

## Timing at speed and Auto bounce (2026-12-22)

- Taps are judged `InputLag` (35 ms) back along the hand's path for Perfect, and count as a hit if either that angle or the hand as drawn is in the zone. The sweep-past miss waits the same 35 ms. Reason: Connor's playtest taps were a median 34 ms late, so near full speed on-time taps fell past the far edge.
- The next zone never lands closer than `MinReactTime` (0.4 s, counting the drift) of travel.
- Studio prints a `[Train]` line for every real tap, every tap ignored during the miss lockout, and every click swallowed by a UI element.
- Auto button: the server bounces for you every `AutoInterval` (1 s), each worth `AutoGainScale` (0.5) of a plain hit (no streak, no Perfect). Taps are ignored while it's on; turning it off starts a fresh game.

## Look (2026-12-22)

- Design canvas: "Bounce To The Clouds: buttons and bounce minigame" (https://claude.ai/artifact/TpssLNDz7k9HKU9L6zwBBY). Parts come from `src/client/Ui/UiKit.luau` (see `docs/ui-kit.md`).
- The dial, header and keys are laid out in 360x482 design pixels; one UIScale fits them to the screen.
- **Timing is untouched.** `Hand.Rotation` is the game's angle and `Zone.Rotation` is the game's zone, set every frame with no easing. The zone's bars are sized from `zoneHalf` and `PerfectHalf` exactly (the old ring rounded its edges to 3-degree steps).
- A miss shakes the whole dial (hand and zone together) during the 0.5 s when taps are ignored. Shakes and sparks are off when the device asks for reduced motion.
- The Plot / Spawn / Drop row and the quest card hide while you train (the `Training` attribute).
