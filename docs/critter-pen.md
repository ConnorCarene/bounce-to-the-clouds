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
- Big critters are shrunk to fit: the pen shows at most `MaxDisplayScale` (2.5, about Huge), and
  never wider than the critter's cell. Their nameplate still says Giant. A critter too big to walk
  in its cell just bobbles in place.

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
