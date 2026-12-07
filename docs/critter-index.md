# Critter index (collection book)

Week 3 (2026-12-07), branch `week3-critter-index` (off `week3-saving`). Connor asked for an index of the critters on each floor, styled after a screenshot from another game (style only: chunky outlined text, blue title bar, red X, floor art tab, rarity-coloured cards, ??? silhouettes, detail pane, progress bars, claimable floor rewards).

![Meadow Hills complete](screenshots/index-1-meadow-complete.png)
![Kite Cliffs with silhouettes](screenshots/index-2-kite-silhouettes.png)

## Pieces

| File | What |
|---|---|
| `src/shared/Species.luau` | Every species by floor, with rarity, plus each floor's reward. Rarity colours. |
| `src/server/Services/IndexService.luau` | Records discoveries, serves `Remotes.CritterIndex`, handles claims, Studio `IndexGive`. |
| `src/server/Services/PlayerData.luau` | Schema 2: `index`, `indexClaimed`, `PlayerData.noteDiscovery`, backfill in `migrate`. |
| `src/client/Ui/CritterIndex.luau` | The 📖 Index button (under 🐾 Critters) and the panel. |

## Species

Only **Puff** (Meadow Hills) and **Flitwing** (Kite Cliffs) spawn. Each floor has 2 placeholders (`placeholder = true`): Dandelune and Bumbleburr, Gustling and Kitetail. They show as ??? with "Not in the sky yet". To make one real, add its model to `ReplicatedStorage.CritterModels`, give a spawn its `Species` attribute, and drop the flag. All are Common for now (design-plan §4: 3 Common per layer at launch), so every card is green until Uncommon and up arrive. Cards without their own model use the Puff model.

## Saved data

- `data.index[species] = { found, delivered, bestSize, mutations = { None = true, Sunny = true, ... } }`, written when a critter is delivered (`CritterInventory.Added`).
- `data.indexClaimed["L1"] = true` once a floor's reward is claimed.
- Schema 1 saves are backfilled from the critters they own, so `delivered` there is the owned count, not the lifetime count.

## Rewards (stub)

Claiming a complete floor adds Coins to `data.coins`: Meadow Hills 500, Kite Cliffs 1,500. One claim per floor. **Nothing spends Coins yet**, and with placeholders in every floor no floor can be completed in normal play yet.

## Studio

- Workspace attribute `IndexGive`: a species name, `floor 1`, or `all` marks it found for every player (a Tiny, no mutation). Skips species already found.
- `PenGive` still gives Puffs, which also count for the index.

## Test results (2026-12-07, Studio DataStore)

`docs/data/index-tests-2026-12-07.json`: backfill from a schema-1 save (Puff 4, Flitwing 2), a delivery and `IndexGive floor 1` completing Meadow Hills, claim (+500), a second claim refused, and everything still there after restarting the playtest. All passed.

Not verified: the phone layout. The Device Simulator's screenshots hung in Play mode, so the iPhone 17 Pro (874×402) size wasn't captured. The panel keeps a 1.8:1 shape and is sized by scale, so it should fit. Check it by hand.
