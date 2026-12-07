# Saving and the critter inventory

Week 3 (2026-12-07), branch `week3-saving`. Design: design-plan.md §8 "Saving" (one table per player, one DataStore entry).

## What's saved

`PlayerData` (src/server/Services/PlayerData.luau) keeps one table per player:

| Field | What |
|---|---|
| `critters` | every owned critter: `id, species, size, mutation, zone, stray, caughtAt` |
| `nextCritterId` | ids are never reused |
| `pen` | critter id per showcase-pen slot (0 = empty) |
| `bounce` | Bounce |
| `highestLayerReached` | highest layer landed on with a Sky Spring launch |
| `coins`, `feathers` | 0 until income and first-clear rewards exist (week 4+) |
| `delivered` | critters ever delivered (the "Critters" leaderstat) |
| `firstJoin`, `lastJoin`, `schema` | bookkeeping |

## How it saves

- Load on join, autosave every `Config.Save.AutosaveSeconds` (120), save on leave and on shutdown (`BindToClose`).
- **Session lock.** The entry is `{ data, lock = { server, at } }`. A server loads a player only if the lock is free, its own, or stale (`LockStaleSeconds`, 600). A fast server hop waits for the old server's last save (`LockRetries` × `LockRetrySeconds`), then kicks with "please rejoin" instead of loading old data. A server that finds its lock taken stops saving and kicks.
- All calls are `UpdateAsync` with retries. A failed load kicks in a live game (never play on blank data that would overwrite a save).
- `schema` + `migrate()` for future changes of shape; `reconcile()` fills new fields from the template.
- **Studio** uses its own store (`PlayerData_Studio_v1`), so tests never touch live data. If DataStores are unreachable it plays from memory (attribute `DataMode = "memory"`) and nothing persists.
- Services hook in with `PlayerData.onLoaded(fn)`, called in registration order (inventory before pen). `PlayerData.start()` runs last in main.server.

## Inventory and the Critters menu

- `CritterInventory` reads and writes `data.critters`. Capped at `Config.Save.MaxCritters` (200) until selling and merging exist. `CarryService` checks `canAdd` before a catch, so a carried critter always has room. Catches are also refused until the save has loaded.
- The **🐾 Critters** button (left edge) opens `CritterMenu` (src/client/Ui): every critter, best first, with size, mutation and where it was caught, and Show / In pen buttons for the 4 pen slots. It replaces the "Showcase" prompt on the pen sign (the sign now only shows the owner's name).
- The pen is rebuilt from `data.pen` on join; ids the player no longer owns are cleared.

## Studio test (2026-12-07)

Two playtests against the Studio store:

1. Loaded in 0.2 s (`datastore` mode). Gave Giant Galaxy, Huge Sunny, Tiny (PenGive) → auto-filled pen `[1,2,3,0]`. Set Bounce 1234. Took the Huge out with the menu → `[1,0,3,0]`; pen showed Puff_1 and Puff_3, no prompts. Stopped play (BindToClose save took ~0.5 s).
2. New playtest: Bounce 1234, the same 3 critters and pen `[1,0,3,0]`, the same 2 critters in the pen. Then real catches via PlotTeleportTests `l2Deck,l2Ride`: both delivered, ids 4 and 5, auto-filled the last pen slot, Delivered 2.

Known, not from this work: `CarryTests` fails on this branch (it grabs Loop spawn 3, which the layer 1 zones work removed), and `l2Ride` reports not on plot after the ride though the critter is delivered.

Not tested yet: two servers (the session lock), a real DataStore outage, the 200 cap.
