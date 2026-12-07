# Spawn button (back to the start of your floor) and Drop button

Two more buttons in the row at the top of the screen, beside "🏠 Plot" (`src/client/Ui/TeleportButtons.luau`, which replaced `PlotButton.luau`).

## 🚩 Spawn

Sends you back to the start of the floor you're on:

| Floor | Where you land |
|---|---|
| 1 (Meadow Hills, and the hub ground) | the start pad, `Climb00_Start` |
| 2 (Kite Cliffs) | the landing ledge, `LandingLedge`, where the Sky Spring sets you down |

You arrive in the middle of it, facing into the course. Later layers only need an entry in `SpawnTeleportService`'s `LAYOUTS` list (a sky layer's landing ledge is found from `Layouts.LayerN.landing`).

### "Current floor"

It comes from the character's height: the highest layer whose base, less `Config.SpawnTeleport.FloorMargin` (100 studs), is below you. So the hub ground and all of layer 1 are floor 1, and layer 2's return cloud (50 below its landing ledge) is floor 2. The fall-short cloud (~300 below layer 2) is floor 1. A layer your Bounce hasn't unlocked never counts, so the button can't be used as a shortcut up.

### When it works

- Anywhere on the floor, mid-course and mid-jump included. It's a retreat, so the course doesn't have to be safe ground.
- Not during a Sky Spring launch, a Home Cloud ride or a return-cloud ride ("Wait until you land").
- **Not while you carry a critter** ("Deliver or drop your critter first"), so it can't skip the climb's risk. Connor's call, 2026-12-07.

Using it clears your course checkpoint. It has a 3 s cooldown (`Config.SpawnTeleport.Cooldown`) and 2 s of drop immunity, like Plot.

### How it's checked

Same pattern as Plot. The server (`SpawnTeleportService`) refreshes the player attributes `SpawnReady` and `SpawnBlocked` (`"carrying"`, `"flight"` or nil, for the toast) 5 times a second. A press fires the `SpawnTeleport` remote, and the server checks again before streaming the start in and moving you. The streaming, `PivotTo` and the check loop are shared with Plot in `TeleportHelper`.

## Drop

Only shows while you carry a critter. It lets go of the critter on purpose, so you can use Spawn (or just give up on a catch). The critter goes back to its spawn, the same as any drop, and the drop reason is `"manual"`.

It asks twice so a stray tap can't cost a catch: the first tap turns it into "Drop?" for 2 seconds, and a second tap drops. The server side is the `DropCritter` remote in `CarryService`.

## Studio tests

Set the LocalPlayer attribute `SpawnTestRun = true` during a playtest (`SpawnTestOnly = "hub,drop"` runs only those). Results are in `SpawnTestResults` (JSON), and `SpawnTestStatus` is `done` at the end.

| Test | Checks |
|---|---|
| l1Course | On layer 1's Loop ledge (a checkpoint): a press lands you on the start pad, checkpoint cleared |
| hub | On the plaza: a press lands you on layer 1's start pad |
| l2Course | On a layer-2 climb pad: a press lands you on the landing ledge |
| carrying | Carrying: greyed, `SpawnBlocked = "carrying"`, a press is refused, nothing dropped |
| drop | Carrying, then Drop: dropped with reason `manual`, and Spawn lights up again |
| locked | On layer 2 without the Bounce for it: the height ceiling sends you to the plaza, and Spawn then goes to layer 1's start |
| ride | Mid Home Cloud ride: greyed, `SpawnBlocked = "flight"`, refused |
| cooldown | Two presses in a row: only the first teleports |

## Open questions

- The top row is under 360 px wide with Drop showing, so it fits a 375 px phone. The week-7 HUD pass still has to fit the Bounce bar in.
- No PC keybinds yet.
