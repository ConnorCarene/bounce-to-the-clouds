# Plot button (teleport home)

A "🏠 Plot" button at the top-center of the screen (`src/client/Ui/TeleportButtons.luau`, beside Spawn, see [spawn-teleport.md](spawn-teleport.md)), just under Roblox's top bar, sends you to your own nest plot. It cuts the walk home from the plaza after a Home Cloud ride (and the rest of the ride itself).

## When it works

"Safe zone" here means the same `SafeZone` volumes the drop rule already uses, so there's one definition of safe ground:

- **Hub ground** (`SafeZone_Hub`). It only counts while your last floor was the ground (`MaxFloorY = 4.5`), so layer 1's raised pads and its critter ledge don't count.
- **A sky layer's landing ledge, bridge and Home deck** (layer 2: `SafeZone_Landing`, `SafeZone_HomeDeck`).
- **During a Home Cloud ride.** The ride stops where it is and you're moved to your plot.

It's greyed out everywhere else: on the courses, during a Sky Spring launch, and on a return-cloud ride after a fall.

The landing ledge counts because it's joined to the Home deck by the bridge, so it's the same safe area. A player who hasn't climbed yet can use it to give up on the layer.

## Carrying

It works while you carry a critter. The critter is welded to your character, so it arrives with you, and standing on your own plot delivers it straight away. The teleport is drop-immune (`Config.PlotTeleport.DropImmuneSeconds`).

## How it's checked

- The server (`PlotTeleportService`) works out whether each player may use it, 5 times a second, and sets the player attribute `PlotReady`. The button only reads that attribute to grey itself out.
- A press fires the `PlotTeleport` remote. The server checks again from the character's position at that moment, then streams the plot in and moves the character with `PivotTo`. A refused press shows "Get to safe ground first".
- There's a 3 s cooldown between uses (`Config.PlotTeleport.Cooldown`).

## Studio tests

Set the LocalPlayer attribute `PlotTestRun = true` during a playtest (`PlotTestOnly = "plaza,l2Deck"` runs only those). Results are in `PlotTestResults` (JSON), and `PlotTestStatus` is `done` at the end.

| Test | Checks |
|---|---|
| plaza | Ready on the plaza ground, and a press lands you on your plot |
| l1Pad | Greyed on a layer-1 climb pad, and a press is refused |
| l2Course | Greyed on a layer-2 climb pad, and a press is refused |
| l2Deck | Carrying on the Home deck: you and the critter go home, delivered, no drop |
| l2Ride | Carrying mid Home Cloud ride: the ride ends on your plot, delivered, no drop |
| cooldown | Two presses in a row: only the first teleports |

## Open questions

- In week 7 the Bounce progress bar also wants the top-center. The two will need to sit side by side.
- No PC keybind yet. A key such as H would be easy to add.
