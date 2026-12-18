# Coins and nest income

Week 6 (2026-12-14), branch `week6-economy`. Design: design-plan.md §4 "Nest income".

## The formula

Each critter **in the owner's pen** earns, every second the owner is in the game:

`Coins/sec = FloorBase[home floor] × Rarity × Size × Mutation`

| | Values (Config.Economy) |
|---|---|
| FloorBase | 1, 50, 2.5K, 125K, 6.25M, 312.5M, 15.6B, 781.2B (×50 per floor, `FloorGrowth` past the list) |
| Rarity | Common 1, Uncommon 2.5, Rare 6, Epic 15, Legendary 40, Secret 100 |
| Size | Tiny 1, Small 2, Big 3.5, Huge 6, Giant 12, Massive 25, Colossal 50, Titanic 100 |
| Mutation | none 1, Sunny 3, Stormy 5, Rainbow 25, Galaxy 100 |

Examples (widened multipliers, 2026-12-14): Tiny Puff 1/s, Giant Galaxy Puff 1.2K/s, Small Sunny Flitwing 300/s, Giant Galaxy Secret on layer 8 93.7Qa/s.

Scale (2026-12-14): Connor wants endgame balances in the quintillions, so income grows ×50 a floor and
the plan's springboard prices were rescaled to match (design-plan.md §4). Coins are doubles: exact
to ~9e15, ~16 significant digits after that, overflow only past ~1e308. The Coins leaderstat is a
StringValue ("12.4Qi") because an IntValue overflows at ~9.2e18.

Display (`Income.format`): under 1000 as is; above, one decimal cut down (never rounded up) and a
suffix: K, M, B, T, Qa, Qi, Sx, Sp, Oc, No, Dc, then scientific (5.0e40).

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

## Studio test (2026-12-14)

- Pen with a Tiny Puff (1/s) and a Giant Galaxy Puff (400/s): `CoinsPerSecond` 401, Coins rose
  about 4,040 over 10 s. Taking the Giant out dropped it to 1/s; putting it back gave 401/s.
- Stop and replay: Coins came back from the save (89,586 at stop, still above that after
  reload) and income resumed at 401/s.
- Fixed in the test: the coin emoji (🪙) has no glyph in Roblox and showed as an empty box, so
  the HUD now draws a coin; menu rows with no known zone showed a dangling "·".
- Screenshots: `screenshots/economy-hud.png`, `economy-hud-closeup.png`,
  `economy-critters-menu.png` (`economy-hud-before-fix.png` shows the empty box).
