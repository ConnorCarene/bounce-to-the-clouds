# Selling and combining critters

Branch `critter-sell-combine` (2026-12-23). Both live in the Critters menu's detail panel. Tally's
second prompt ("Sell critters") opens the same menu.

## Rules

Connor's: a combine can fail, it gets harder as critters get bigger, and a fail always leaves one.
Everything else here is a first guess in `Config.Trade`.

- **Sell:** 60 seconds of what the critter would earn in the pen (`SellSeconds`). A Tiny Puff sells
  for 60 Coins. Critters in the pen can't be sold.
- **Combine:** 3 of the same species, size and mutation (`CombineCount`) become 1 of the next size.

| Put in | Tiny | Small | Big | Huge | Giant | Massive | Colossal |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Works | 90% | 75% | 60% | 45% | 35% | 25% | 15% |

- Titanic is the biggest size and can't be combined.
- Spares are used first. The pen lends critters only when there aren't enough spares; then the one
  you keep is a pen critter and stays in its slot, and the others' slots empty. The panel says so.
- Combining never pays as a way to sell: on average it returns less than selling the three.
- The design plan had 5 per merge, always working, plus a Feather fee from Huge to Giant. With a
  chance to fail, 5 was too harsh and the fee would punish twice.

## Code

- `src/shared/CritterTrade.luau`: price, chance, and which critters get used. The menu and the
  server share it.
- `src/server/Services/TradeService.luau`: does it, in one step without yielding. PenService calls
  it for `Remotes.CritterPen` actions `"sell", id, count` and `"combine", id`.
- A combine that works grows the kept record in place (`CritterInventory.grow`). It isn't a catch:
  quests and the Index's delivered count don't move, but the Index's biggest size does.
- `src/client/Ui/TradeDialog.luau`: the panels. `CritterMenu` decides which to show.

## Testing in Studio

`PenGive` ("Tiny none Puff") adds critters. The Workspace attribute `CombineForce` ("win" or
"fail") fixes the result; clear it afterwards. These change the real Studio save.
