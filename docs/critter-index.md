# Critter index (collection book)

Week 3 (2026-12-07), branch `week3-critter-index` (off `week3-saving`). Roster update 2026-12-08 on `week4-index-roster`. Connor asked for an index of the critters on each floor, styled after a screenshot from another game (style only: chunky outlined text, blue title bar, red X, floor art tab, rarity-coloured cards, ??? silhouettes, detail pane, progress bars, claimable floor rewards).

![Kite Cliffs with silhouettes](screenshots/index-1-kite-silhouettes.png)
![Kite Cliffs found](screenshots/index-2-kite-found.png)
![Meadow Hills found](screenshots/index-3-meadow-found.png)

## Pieces

| File | What |
|---|---|
| `src/shared/Species.luau` | Every species by floor, with rarity, plus each floor's reward. Rarity colours. |
| `src/server/Services/IndexService.luau` | Records discoveries, serves `Remotes.CritterIndex`, handles claims, Studio `IndexGive`. |
| `src/server/Services/PlayerData.luau` | Schema 2: `index`, `indexClaimed`, `PlayerData.noteDiscovery`, backfill in `migrate`. |
| `src/client/Ui/CritterIndex.luau` | The 📖 Index button (under 🐾 Critters) and the panel. |

## Species

Eight per floor, each floor its home family. The six launch critters are Common; the ten added 2026-12-22 are two Common, one Uncommon, one Rare and one Epic per floor, in that order below:

| Floor | Family | Species |
|---|---|---|
| Meadow Hills | Cloud | Puff, Drifflet, Fluffkin, Cloudapillar, Moomulus, Nimbee, Alpuffa, Billowhale |
| Kite Cliffs | Kite | Flitwing, Ribboneel, Diamondback, Dachsock, Skirrel, Deltaray, Frillow, Drakite |

Only Puff and Flitwing have spawns. The others are `comingSoon = true` and show "Not in the sky yet" until found; drop the flag when a spawn gets their `Species` attribute. Family shows as a labelled badge on each card and floor tab (never a colour, so it can't clash with rarity).

**Models:** `CritterModels.share()` (server, at start) copies each species' model into `ReplicatedStorage.CritterModels`, from `ServerStorage.CritterModels` or else `Workspace.CritterShowcase`, made inert. The cards and silhouettes draw those, so a ??? shows the real critter's shape (the server sends unfound species' model name as `shape`, never as text). Side effect: the catch reveal now shows a Flitwing as a Flitwing instead of a Puff. The picture camera fits the model's bounding sphere to the narrower side of its frame.

## Saved data

- `data.index[species] = { found, delivered, bestSize, mutations = { None = true, Sunny = true, ... } }`, written when a critter is delivered (`CritterInventory.Added`).
- `data.indexClaimed["L1"] = true` once a floor's reward is claimed.
- Schema 1 saves are backfilled from the critters they own, so `delivered` there is the owned count, not the lifetime count.

## Rewards (stub)

Claiming a complete floor adds Coins to `data.coins`: Meadow Hills 500, Kite Cliffs 1,500. One claim per floor. **Nothing spends Coins yet**, and until the comingSoon species get spawns no floor can be completed in normal play.

## Studio

- Workspace attribute `IndexGive`: a species name, `floor 1`, or `all` marks it found for every player (a Tiny, no mutation). Skips species already found.
- `PenGive` still gives Puffs, which also count for the index.

## Test results (2026-12-07, Studio DataStore)

`docs/data/index-tests-2026-12-07.json`: backfill from a schema-1 save (Puff 4, Flitwing 2), a delivery and `IndexGive floor 1` completing Meadow Hills, claim (+500), a second claim refused, and everything still there after restarting the playtest. All passed.

Not verified: the phone layout. The Device Simulator's screenshots hung in Play mode, so the iPhone 17 Pro (874×402) size wasn't captured. The panel keeps a 1.8:1 shape and is sized by scale, so it should fit. Check it by hand.

2026-12-08 roster check (Studio): all six models shared; the four unfound species showed their own silhouettes; `IndexGive all` completed both floors (6/6) with each critter's own picture; Kite Cliffs offered CLAIM!.
