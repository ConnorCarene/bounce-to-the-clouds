# Showcase pen

A small fenced yard beside each nest plot where the owner shows off a few favourite critters.
The critters wander, nap and can be petted by anyone (CritterMotion), with a nameplate over each
("Giant Galaxy Puff"). Code: `src/server/Services/PenService.luau`,
`src/server/Services/CritterInventory.luau`, `src/client/Ui/PenPanel.luau`, `Config.Pen`.

## How it fits the plan

- **Ownership.** Before this branch a delivery only bumped a counter; the critter's roll was
  thrown away. Now every delivered critter goes into the player's collection
  (`CritterInventory`), a list of `{ id, species, size, mutation }`. It lives in memory for the
  session. Saving it is week 4's DataStore work (design-plan.md §8, "one table per player"); the
  records are plain tables so they can go in as they are.
- **Not the nest.** The nest is the income store (critters earn Coins there, nest slots are a
  Feathers / Nest +5 sink). The pen is display only: it shows critters you own and doesn't take
  them out of the nest, so it never costs income. Once nest slots exist, the pen can simply pick
  from what's in the nest.
- **Slots.** `Config.Pen.Slots = 4`. A later sink: extra pen slots for Feathers.

## Using it

- A new delivery takes an empty slot by itself (`Config.Pen.AutoFill`), so the first Puff a new
  player brings home appears in the pen.
- The sign at the front of your pen has a **Showcase** prompt (only you see it on your pen). It
  opens a list of everything you own, best first (rarest mutation, then size). **Show** puts one
  in, **In pen ✓** takes it out. The server checks you own it and there's a free slot.
- Pen critters show at **half their true size** (`Config.Pen.DisplayScale` 0.5, Connor
  2026-12-18; `MaxDisplayScale` is now `math.huge`, no cap). One that only just overflows its cell
  (reach up to `FitShrinkUpTo` 1.5x its room) is shrunk a little so it can walk; a bigger one
  (Giant and up in a tier-1 pen) keeps its size, stands still in the middle of its cell, towers
  over the fence and has CanCollide off so it doesn't wall off the plots. A Titanic in the pen is
  32x, about 90 studs tall. Its nameplate's MaxDistance grows with it.
- **Settings → "Hide others' critters" / "Hide my critters"** (SettingsConfig HideOthersCritters,
  HideMyCritters, saved per player, both off by default). `src/client/Critters/CritterVisibility`
  hides, on that device only, pen critters (by their `OwnerUserId` attribute, set by PenService)
  and carried critters (`CarriedCritter` on a character): parts transparent, no collision or
  camera blocking, nameplates/sparkles/Pet prompt off; turning it off puts everything back.
  CritterFace keeps face parts hidden while a model has `HiddenBySettings`. Your own catch reveal
  still plays with "Hide my critters" on.

## Layout

- Graybox pen: 16 x 16 studs inside, 1 stud off the plot's right-hand edge (as you face the
  plaza), fence 3 studs high, sign at the front. It's built by the server at start, as a child
  `CritterPen` of each plot.
- **Art pass:** put a Model named `CritterPen` under the plot in Studio with a part named
  `PenFloor` (the yard; critters stand on its top) and optionally `PenSign` (gets the prompt;
  with a `SignGui` SurfaceGui holding a `Title` TextLabel for the owner's name). The server then
  uses it instead of building one.
- Each slot is a cell of the yard (2 x 2 for 4 slots). A critter wanders only inside its cell,
  so they never walk through each other or the fence.

## Testing in Studio

1. Play (one player is enough).
2. In the server's Workspace, set the attribute `PenGive` to e.g. `Giant Galaxy`, `Tiny none`,
   `Big Rainbow`. Each sets itself back to empty and gives every player that critter.
3. The first four fill the pen. Walk to the sign, press **Showcase**, swap critters in and out.
4. Check: Giant fits inside the fence; nameplates colour by mutation; petting works over the
   fence; a second player doesn't see your Showcase prompt; leaving empties your pen.

## Playtest 2026-12-06 (one player, Studio)

PenGive with five critters: the first four filled the pen by themselves, with nameplates coloured
by mutation, the Giant shrunk to fit its cell, and everyone inside the fence. The Showcase prompt
opened the picker (rarest first); taking Tiny out and putting Small Stormy in worked, and a full
pen showed "Pen full". No errors in the output. Not yet tested: a second player (prompt hidden on
other pens) and a real catch-and-deliver run.

![Pen](screenshots/pen-1-showcase.jpg)
![Picker](screenshots/pen-2-picker.jpg)

> **Update 2026-12-07 (week3-saving):** the "Showcase" prompt on the sign is gone. Pen critters are picked in the Critters menu (button on the left), and the pen and collection are saved. See [saving.md](saving.md).

## Update 2026-12-08: bigger pen and pen tiers (branch week4-pen-tiers)

- **Size doubled each way:** the inside of the fence is now 32 x 32 studs (was 16 x 16), so 4x
  the floor area. Still 1 stud off the plot's right-hand edge. Its centre sits 3 studs behind the
  plot's centre (`Config.Pen.BackShift`), so it reaches 3 studs toward the plaza past the plot's
  front edge and 9 past its back edge. That keeps plot 1's pen 3 studs clear of layer 1's catch
  cloud (z -134) and every pen corner inside the hub SafeZone (169 of 170 studs from the plaza
  centre). The nearest neighbour plot is about 20 studs away. Layer start pads and ledges did not
  move. Plot 2's pen front corner sits on the ground under the edge of layer 1's catch cloud, as
  the old pen's did; walking there is safe (only a fall from above drops a critter).
- **Tiers:** `Config.Pen.Tiers` sets each tier's `Slots`, `Size`, `FenceHeight` and `Look` (floor
  colour and material, fence colour, sign colour, post spacing). Tier 1 is the new base (4 slots,
  32 x 32). Tier 2 is a **placeholder** (6 slots, 36 x 32, grass floor, wood fence) so the switch
  can be tested; real numbers come with the upgrade design. The player's tier is saved as
  `data.penTier` (1 for everyone; no purchase flow yet). An empty plot shows `BaseTier`. The pen
  is rebuilt when its owner's tier differs, and goes back to `BaseTier` when they leave. An
  art-pass `CritterPen` (no `PenTier` attribute) is kept as it is at any tier.
- **Room limits for later tiers:** with the graybox ring, a pen deeper than 34 leaves the hub
  SafeZone at its back corners, and one wider than about 48 comes within 4 studs of the next
  plot. More slots in the same area means smaller cells, so big critters are shown smaller
  (tier 2's Giants show at about 1.2-1.7 instead of 1.9-2.5).
- **Species models:** pen critters now use their own species' model (ReplicatedStorage
  .CritterModels), so the week-4 gaits show in the pen. Before, every pen critter was a Puff.
  Mutation colours still only recolour Puff's parts.
- **Staying inside:** each critter's room is measured for any heading and for lying down, plus
  `Config.Pen.PoseRoom` (1.3) for Fluffkin's leaning crawl. A critter too big to walk 1.5 studs
  in its cell is shrunk until it can (before, it stood still).
- **Studio:** `PenGive` now takes a species word ("Giant Galaxy Ribboneel"; Puff if none).
  `PenTier` (a number) sets every player's tier, saved.

### Studio check 2026-12-08

Giant Ribboneel, Fluffkin, Flitwing and Diamondback in a tier-1 pen, every part's box sampled 10
times a second on the client for 90 seconds: all inside the fence (closest: Ribboneel's slither,
0.02 studs past the fence line, inside the 0.5-stud posts). Tier 2 with 6 critters for 60 seconds:
all at least 1 stud inside. Tier switch rebuilt the pen (36 x 32, grass, wood fence) and back. No
errors in the output. Not tested: a second player, an art-pass pen.

![Tier 1 pen](screenshots/pen-3-tier1.png)

### Studio check 2026-12-18 (half size, hide settings)

Connor's tier-1 pen: Giant Galaxy Puff and Giant Diamondback at scale 4 (stand still, over the
fence), Tiny Flitwing at 0.5 (wanders). "Hide my critters" on: every part of all 3 hidden, Pet
prompts off; off again: all back. "Hide others' critters" checked by marking one critter as
another player's on the client: hidden with its prompt off, then back. A "Big Sunny" reveal
preview with "Hide my critters" on still showed the critter. No errors from these scripts. Not
tested: a real second player, a Massive+ critter in a pen (needs PenGive, which writes the save).

## Update 2026-12-23: Equip best (branch pen-equip-best)

The Critters menu has an **Equip best** button: one press fills the pen with the critters that earn
the most Coins per second (`Income.bestPen`, shared by the server and the menu). Critters already
in the pen win ties and keep their slots. The button is green when a press would change the pen and
grey when the best ones are already in. On desktop it sits left of the pen strip; on a phone the
header has no room, so it's at the right end of the sort bar.
