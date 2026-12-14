# Coins and nest income

Week 6 (2026-12-14), branch `week6-economy`. Design: design-plan.md §4 "Nest income".

## The formula

Each critter **in the owner's pen** earns, every second the owner is in the game:

`Coins/sec = FloorBase[home floor] × Rarity × Size × Mutation`

| | Values (Config.Economy) |
|---|---|
| FloorBase | 1, 4, 16, 64, 256, 1024, 4096, 16384 (×4 per floor, `FloorGrowth` past the list) |
| Rarity | Common 1, Uncommon 2, Rare 4, Epic 8, Legendary 20, Secret 50 |
| Size | Tiny 1, Small 1.5, Big 2, Huge 3, Giant 8 |
| Mutation | none 1, Sunny 2, Stormy 3, Rainbow 20, Galaxy 50 |

Examples: Tiny Puff 1/s, Giant Galaxy Puff 400/s, Small Sunny Flitwing 12/s.

`EarnFrom = "All"` makes every owned critter earn instead (not the design; for testing).
`GlobalMultiplier` is the hook for a 2× Coins pass or event.

## Code

- `src/shared/Income.luau`: `perSecond`, `total`, `format` (12.4K). Shared so the menu and payouts agree.
- `src/server/Services/EconomyService.luau`: pays every `TickSeconds` (1), keeps the fraction
  of a Coin in memory, and is the only place that should change `data.coins`:
  `get`, `add`, `trySpend`, `incomeOf`. Sets player attributes `Coins` and `CoinsPerSecond`
  and the `Coins` leaderstat. IndexService's floor reward now goes through `add`.
- `src/client/Ui/CoinHud.luau`: top-left counter with income, counts up between payouts.
- Critters menu: each row shows what that critter earns in the pen ("+12/s").

Coins persist as `data.coins` in the existing save (PlayerData), so autosave, leave and
shutdown saves cover them. No schema change.
