# Sky Spring and Home Cloud (week 2 start)

**Date:** 2026-12-05. Follows design-plan.md v0.4 §4 ("How the gate works", "Ways down") and §8. Server: `src/server/Services/SkySpringService.luau`. Client: `src/client/Movement/SkyFlight.luau`. Tunables: `Config.SkySpring`, plus `Config.World.Layers[n].bounce`. Layout: `GrayboxBuilder` (the `Layer2` table).

![Spring pad](screenshots/sky-spring-pad.jpg)
![Layer 2 landing](screenshots/layer2-landing.jpg)
![Layer 2 and the fall-short cloud](screenshots/layer2-sky.jpg)

## Layout

The mock-up plateau is gone. Layer 2 is now a full graybox: see [layer2-kite-cliffs.md](layer2-kite-cliffs.md).

| Piece | Where | Notes |
|---|---|---|
| Layer-2 Sky Spring pad | plaza, (−18, 0, 0), 10×10, purple | Tag `SkySpring`, `TargetLayer = 2`, `BounceThreshold = 1000`, label "Kite Cliffs · 1,000". Moved on 2026-12-22 with the rest of the ring: [spawn-layout.md](spawn-layout.md) |
| Landing ledge | top y = 1024 (`Layers[2].baseY`), center (−18, −22), 16×12 | Tag `LandingLedge`. A full launch ends exactly in its middle. The climb starts from it |
| Home Cloud | on the Home deck, (14, −22), 8×8, white neon | Tag `HomeCloud`. Both ways down end on the deck. Step on it to ride down |
| Fall-short cloud | top y = 704 (1024 − ShortfallMax − 20), center (−18, −26), 40×40 | Tag `HomeCloud` with `Shortfall = true`. Under the ledge, out of the launch's rising column |
| Return clouds | top y = 974, under the rest of layer 2 | Tag `ReturnCloud`, attribute `ReturnTo` = the landing ledge's top. A fall off the course lands here and rides back up |

## How it works

- **Bounce** is a per-player number: attribute `Bounce` and leaderstat `Bounce`. There's no training yet. In Studio, fire `ReplicatedStorage.Remotes.DevSetBounce` with a number to set it. It's only created in Studio. From a LocalScript or the client command bar:
  `game.ReplicatedStorage.Remotes.DevSetBounce:FireServer(1000)`
- **Launch.** Standing on a pad starts one. The server checks this 8 times a second from the root position. The server decides the outcome:
  - **Bounce ≥ threshold → "landed".** The flight peaks 12 studs above the ledge and settles exactly on its middle. It's capped: Bounce 1,000 and Bounce 1,000,000 give the identical flight.
  - **Below → "short".** The flight peaks short of the ledge by `gap = 10 + 290 × (1 − log10(1 + Bounce) / log10(1 + 1000))` studs, measured at the feet: 300 at Bounce 0, ~10 at Bounce 999. It then eases down onto the fall-short cloud, which rides you home at once.
- **Can't launch while carrying.** The pad shows "Drop off your critter first" instead. The plan doesn't say what should happen, so this is the default. **It's a choice for Connor.** The other options are to launch and drop it, or to launch and keep it.
- **The flight is scripted, not a physics jump.** Reaching 1,024 studs ballistically needs ~630 studs/s at take-off, is over in a blur, and can't be shaped or capped. So the client moves the character along a fixed curve:
  - The root's CFrame and velocity are set every physics step, with the humanoid in the Physics state.
  - A launch takes 2.6 s (3.4 s for a short one). It rises fast, slows near the peak, and moves sideways only once it's up near the peak. That way it goes up beside the ledge, comes down onto it from above, and slows to a soft touchdown.
  - Flight time advances with the simulation, so a streaming pause holds the flight in place instead of making it skip.
- **Streaming.** The place has StreamingEnabled with `PauseOutsideLoadedArea`. Before each flight the server calls `RequestStreamAroundAsync` for the destination and the layer's landing area, and for the plaza before a ride. The client shows a "Launching…" overlay while the server prepares, and whenever gameplay is paused.
- **Drop immunity** covers every flight and ride (`CarryService.setDropImmune`).
- **Server checks** (the client is never trusted):
  - During a flight, the character must never go above the flight's peak + 5.
  - When the client says it has arrived, the server waits up to 0.6 s for the replicated position to settle, then requires it within 12 studs of the target. If the client never reports, the server checks 4 s after the flight should have ended.
  - Outside flights and rides, the **height ceiling** applies. A player more than `HeightCeiling` (80) above their highest unlocked layer's base is rejected.
  - A rejection sends the player back to the plaza and is logged (`[SkySpring] … rejected (reason)`, attributes `RejectCount` and `LastRejectReason`). Flights and rides are whitelisted from the ceiling.
- **Debounce:** one flight at a time, plus a 2 s cooldown after each.
- **Home Cloud ride:** a 4 s ride to the plaza at (0, 0, 14), drop-immune. A carried critter stays carried. It now moves out sideways first (in the first ~35%) and only then descends, so it leaves layer 2's footprint before it drops past the catch clouds underneath. The carry check looks at the hub SafeZone before the "fell below the layer" check, so a layer-2 critter that rides down isn't counted as having fallen.
- **Return ride (new):** standing on a `ReturnCloud` (under layer 2) starts a 3.5 s "return" flight (`Config.SkySpring.ReturnRideSeconds`). It glides level under the layer to a point 14 studs south of the landing ledge (`ReturnApproachOffset`), rises to 8 above the ledge (`ReturnPeakAbove`), then moves over onto it and settles. Same server checks as a launch (peak + 5 ceiling, settle, 12-stud arrival tolerance). Attribute `ReturnCount`. It's drop-immune, but by then the critter has already dropped: the catch cloud above the return cloud took it.

## Tests

`src/client/Dev/SkySpringTests.luau`, Studio only: set the LocalPlayer attribute `SkySpringTestRun` to true in a playtest. Results: [data/sky-spring-tests-2026-12-05.json](data/sky-spring-tests-2026-12-05.json). All ran at 59.9–60 FPS, with no streaming pauses during flights.

| # | Test | Result |
|---|---|---|
| 1 | Bounce 0 | **Pass**: short by 300.0 (expected 300), landed 1.1 studs from the cloud's middle, rode home |
| 2 | Bounce 999 | **Pass**: short by 10.05 (expected 10.04), landed 0.5 from the cloud's middle, rode home |
| 3 | Bounce 1,000 | **Pass**: landed 0.11 studs from the ledge's middle; feet 0.1 below the top (standing) |
| 4 | Bounce 1,000,000 | **Pass**: same spot (0.00 studs apart), same peak (0.003 difference), so no overshoot; then the Home Cloud ride home |
| 5 | Bounce 999, the client fakes an arrival on the ledge | **Pass**: rejected (above the flight's peak), back at the plaza |
| 6 | Bounce 999, teleport onto layer 2 without a launch | **Pass**: rejected by the height ceiling 0.13 s later, back at the plaza |
| 7 | Carry a Puff up to layer 2 (dev teleport), step on the Home Cloud | **Pass**: ride took 4.1 s, arrived at the plaza still carrying, no drop |
| 8 | Carrying, step on the pad | **Pass**: no launch, still carrying |
| 9–11 | Fast drop with plain jumps (JumpAssist off) while carrying, 3 runs | **Pass** 3/3: 4/4 jumps each, out to the plaza edge, no drop |
| 12 | Jump off the side of the fast drop (east off Fast02) | **Pass**: dropped, reason `catchcloud`, critter back on the ledge |

The carry tests (CarryTests 1–6) were rerun after these changes. All 6 still pass: [data/carry-tests-2026-12-05-rerun.json](data/carry-tests-2026-12-05-rerun.json).

**Rerun on the layer-2 graybox (branch `week2-layer2`):** all 12 pass again ([data](data/sky-spring-tests-2026-12-05-layer2.json)), with the fast-drop tests pointed at the new straight-south fast drop. CarryTests 6/6 ([data](data/carry-tests-2026-12-05-layer2.json)); its "deliver" test now has a 60 s limit because the walk home is longer.

**It took 3 runs.** Runs 1 and 2 failed tests 1–2. Short flights ended with a ~300-stud drop at ~800 studs/s. When the client reported "arrived", the server still saw the character's position from a moment earlier, over 100 studs up, and rejected the flight. Two fixes:
- The server now waits for the position to settle (up to `SettleSeconds`).
- The descent is now eased to a soft touchdown, with a longer short flight.

Before that, run 2 also added the extra pre-streaming. It didn't fix this failure, but streaming the layer's landing area is right anyway.

## Open points

- **Carrying onto the pad:** blocked for now (above). Decide.
- **The ring of pads:** done, eight spots: [spawn-layout.md](spawn-layout.md).
- The fall-short cloud is one fixed height (704) for every short launch. A launch at Bounce 999 peaks ~300 studs above it and then sinks onto it. It reads fine in a test, but needs a look in a real playtest.
- The ride, return and launch curves are placeholders for feel: no camera work, trail, sound or animation yet.
- The height ceiling (80 above the highest unlocked layer) is generous until the Springboard exists. Tune it then.
