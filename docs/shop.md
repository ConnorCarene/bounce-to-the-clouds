# Shop and starter deals

The **Shop** tile sits in the menu dock (desktop bottom left, phone top right). Three tabs:

| Tab | What's in it |
| --- | --- |
| Deals | The starter pack on offer, a free daily gift, four critters sold one by one |
| Upgrades | 2× Coins, 2× Training, +1 pen slot (Robux or 30 Feathers, up to 4) |
| Style | Ribbon, Raindrop and Spark trails (Robux or 40 Feathers each) |

The Sky Pass comes later (Connor, 2026-12-23: shop and deals first).

## Rules

- **Nothing sold is random.** Roblox counts combining bought critters as a paid random item, because a
  combine can fail. So Shop critters are bound (`record.bought`): they can't be sold or combined, and
  they don't count for the Index or for catch quests. They earn and sit in the pen like any other.
- **Coins and Feathers are never sold.** Feathers are earned, and can pay for pen slots and trails.
- **Discounts are real.** "Save N%" compares the pack with its critters bought one by one, at the live
  prices on that player's device, rounded down. Keep the single critters on sale; if a pack isn't
  cheaper, no saving shows. No "was" prices and no countdowns.
- Nothing sold gives Bounce directly, skips a Bounce gate or softens the drop rule. (2× Training doubles
  what training earns; the gates stay the same.)
- What was paid for is always given: a full collection or a second copy of a pack doesn't stop it.

## Starter packs

| Pack | On offer | Holds |
| --- | --- | --- |
| Welcome Pack | from the first critter brought home until floor 3 | Big Sunny Alpuffa, Big Stormy Nimbee |
| Kite Pack | from floor 2 until floor 4 | Big Sunny Frillow, Big Stormy Deltaray |

Each can be bought once and pops up once. The pop-up waits longer than the Shop does, so it doesn't
interrupt the tutorial: the Welcome Pack's until Climb Log Chapter 1 is finished, the Kite Pack's until a
floor 2 critter has been brought home (`popChapter` and `popBanked` in `ShopConfig.Packs`). It comes at
least 10 seconds after that, once things are calm: never while carrying, training,
flying, in a menu or during NPC talk. After "Maybe later" it stays in the Shop.

The daily gift is 10 minutes of pen income (at least 100 Coins), once per UTC day. It puts the red "!"
on the Shop tile, but only once the player has brought a first critter home.

## Going live: products to make

In the Creator Dashboard, under Monetization, make these and paste each id into
`src/shared/ShopConfig.luau`. Until its id is there, an item says "Soon" in a live game.

Developer products:

| Key in ShopConfig | Name | Robux | Description |
| --- | --- | --- | --- |
| WelcomePack | Welcome Pack | 149 | A Big Sunny Alpuffa and a Big Stormy Nimbee for your pen. One per player. |
| KitePack | Kite Pack | 249 | A Big Sunny Frillow and a Big Stormy Deltaray for your pen. One per player. |
| Alpuffa | Big Sunny Alpuffa | 149 | A Big Sunny Alpuffa for your pen. |
| Nimbee | Big Stormy Nimbee | 99 | A Big Stormy Nimbee for your pen. |
| Frillow | Big Sunny Frillow | 249 | A Big Sunny Frillow for your pen. |
| Deltaray | Big Stormy Deltaray | 149 | A Big Stormy Deltaray for your pen. |
| PenSlot | +1 pen slot | 99 | Room for one more critter in your pen. |
| RibbonTrail | Ribbon Trail | 99 | A pink ribbon that follows you. |
| RaindropTrail | Raindrop Trail | 99 | Three blue streaks that follow you. |
| SparkTrail | Spark Trail | 99 | Two golden sparks that follow you. |

Passes:

| Key in ShopConfig | Name | Robux | Description |
| --- | --- | --- | --- |
| DoubleCoins | 2× Coins | 399 | Your pen earns double Coins, for good. |
| DoubleTraining | 2× Training | 467 | Training gives double Bounce, for good. |

## Code

- `Shared/ShopConfig`: everything sold, as data.
- `Services/ShopService`: receipts, passes, Feather purchases, the gift, trails. Its header has the remotes.
- `Ui/ShopMenu`: the window and the pop-up. `Visuals/PlayerTrails`: cuts trails at a teleport.
- Save (`PlayerData`): `critters[].bought`, `penExtra`, `receipts`, `shop`.

A receipt is answered "granted" only after the save that holds its id has reached the DataStore
(`PlayerData.storeReceipt`). If saving fails, Roblox sends it again, and the id stops it being given twice.

Passes are never saved. They're asked for on join and set the player attributes `CoinMultiplier` and
`TrainingMultiplier`. 2× Coins doubles pen income and everything worked out from it.

## Testing in Studio

- While an id is 0, buying in Studio is a free test purchase down the same path as a real receipt.
  **It writes to your real Studio save.** A test pass lasts until you stop playing.
- `workspace:SetAttribute("ShopReset", "packs" | "gift" | "all")` on the server puts packs or the gift
  back. "all" also takes away trails, extra slots and Shop critters.
- With real ids, Studio purchases are Roblox's own free test purchases.
