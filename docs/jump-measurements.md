# Jump measurements (week 1)

**Date:** 2026-12-05. **Place:** BounceToTheClouds (PlaceId 137644251773257). **Raw data:** [data/jump-trials-2026-12-05.json](data/jump-trials-2026-12-05.json) (plain jumps) and [data/jump-assist-tests-2026-12-05.json](data/jump-assist-tests-2026-12-05.json) (coyote time and jump buffer).

**Short version:** with default movement, a perfectly timed run-and-jump clears a **9.5-stud flat gap every time** and sometimes 10–10.5. That matches the 2020 test (9.6). The gap bands in the design plan hold. Roblox gives a small built-in grace period for jumping after you step off an edge, about 3 frames (50 ms).

**With our coyote time** (Config.Movement.CoyoteTime = 0.12 s, `src/client/Movement/JumpAssist.luau`), the latest possible coyote jump clears **11 studs flat** and **12.5 studs onto a ledge 5 lower**, every time. That's about 1.5 studs more than a plain jump. Required routes stay at 8.5 or less, so only the "don't build" limit and the route-separation distances change.

## Settings tested

| Setting | Value |
|---|---|
| Rig | R15 (the Studio test player's own avatar, HipHeight 2.38) |
| CharacterUseJumpPower | false |
| JumpHeight | 7.2 |
| WalkSpeed | 16 |
| Gravity | 196.2 |
| Frame rate | 60 FPS (measured 59.7–60.3 during the run) |

## Method

- **The course.** `src/server/Dev/JumpLab.luau` builds 115 lanes in `Workspace.JumpLab`, placed 100 studs above the baseplate. Each lane is a 24-stud run-up pad, then a gap measured edge to edge, then a 6×6 landing pad. The landing pad sits level, higher (+2, +4, +5, +6, +7) or lower (−5, −10). One extra lane has no landing pad and is used for the edge-grace tests.
- **The harness.** `src/client/Dev/JumpTrials.luau` moves the real character with `Humanoid:MoveTo` at full walk speed. The run starts 12 studs back from the edge. The harness then sets `Humanoid.Jump` at one of two moments:
  - **edge:** on the frame the root part's center crosses the pad edge. This is a good human jump.
  - **late:** one physics frame after the humanoid loses the floor. This is the latest jump the engine reliably accepts.
- **Pass or fail.** A trial passes if the character lands standing on the landing pad. It fails if the character falls 6 studs below the landing pad's top.
- **Repeats.** Each lane was run 3 times per mode: 624 trials in all. (The flat lanes then went up to 11 and the −5 lanes up to 13. Both were later extended, to 14 and 15, for the coyote-reach test.)
- **Missed jumps.** Now and then the first run after a teleport doesn't jump at all, because the humanoid ignores the request while it's still in its Landed state. A trial where the engine never jumped is an input miss, not a physics result, so it was retried up to 3 times. 615 trials jumped on the first try. The other 9 never jumped in 3 attempts. All 9 were +6 lanes with a 0–0.5 gap, where the character runs straight into a 6-stud wall and never reaches the edge. They count as fails.
- **Theory numbers come from the formula, not the engine.** `Workspace:CalculateJumpPower` / `CalculateJumpDistance` refuse to run from both plugins and game scripts ("lacking capability RobloxScript"). Takeoff speed is v = √(2·g·h) = 53.15 studs/s.

### How to run it again

1. Start a Studio playtest (Rojo connected).
2. In the **server** command bar: `workspace:SetAttribute("JumpLabBuild", true)`. Or set `Config.Dev.JumpLab = true` and the lab builds and runs by itself.
3. In the **client** command bar: `game.Players.LocalPlayer:SetAttribute("JumpLabRun", true)`. Don't touch the keyboard. Progress is in the player attributes `JumpLabStatus` / `JumpLabProgress`. The full run takes about 22 minutes.
4. When it finishes, the results are in the player attribute `JumpLabResults` (JSON). Stopping the playtest removes the lab, because it only ever exists in the play session.
5. **Coyote time and jump buffer tests** (`src/client/Dev/JumpAssistTests.luau`): in the client command bar, `game.Players.LocalPlayer:SetAttribute("JumpAssistTestRun", true)`. To run only some batches, first set `JumpAssistBatches`, for example to `"coyoteReach"`. The batches are `coyote`, `buffer`, `double` and `coyoteReach`. Results are in `JumpAssistResults`, saved after every batch. Each trial has a 5 s timeout and the whole run stops after 6 minutes. A batch under 50 FPS is marked invalid. Studio doesn't need focus, because no real input is used.

The dev scripts check `RunService:IsStudio()` and do nothing in a live server.

## Results

### Flat gaps (passes out of 3)

| Gap (studs) | 6–9 | 9.5 | 10 | 10.5 | 11 |
|---|---|---|---|---|---|
| edge jump | 3 | **3** | 1 | 0 | 0 |
| late jump | 3 | **3** | 2 | 2 | 0 |

Takeoff-to-landing travel of the root part was 8.5–9.6 studs. Theory predicts 8.67. The cleared gap comes out about a stud longer than the root part's travel, because the body hangs over both edges.

### Up-steps and drop-downs: largest gap cleared 3/3

| Landing height vs take-off | −10 | −5 | 0 | +2 | +4 | +5 | +6 | +7 |
|---|---|---|---|---|---|---|---|---|
| **Measured, edge jump** | 11.5 | 10.5 | 9.5 | 8.5 | 8.0 | 7.5 | 7.0 | ≥6 * |
| **Measured, late jump** | 12.0 | 11.0 | 9.5 | 9.0 | 8.0 | 8.0 | 7.5 | ≥6 * |
| First gap that fails 3/3, edge jump | 12 | 11 | 10.5 | 9.5 | 8.5 | 8.5 | 8 | not reached |
| Theory, root-part travel (obby-building.md §2.2) | 11.0 | 10.0 | 8.7 | 8.0 | 7.2 | 6.7 | 6.1 | 5.1 |

\* The +7 lanes only went up to a 6-stud gap, and 6 still passed 3/3. The top reach for +7 wasn't found.

**High ledges that are too close can't be climbed.** A ledge 6 studs up fails at gaps 0–2 (gap 1 passed 3/3, an outlier), and a ledge 7 studs up fails at gaps 0–2.5. The character runs into the wall before it's high enough. +6 is reliable from 2.5 studs out, and +7 from 3 studs out (4 for a late jump).

### Edge grace

- **When the floor disappears:** walking off at full speed, the humanoid loses its floor when the root part's center is **0.37 studs** past the edge (5/5 runs, identical).
- **Jumping after the floor is gone:** a jump requested 0–3 frames after that still fires (9 of 12 tries, 3/3 at 3 frames; the 3 misses at 0–2 frames look like the Landed-state input miss above, since this test has no retry). At 5 or 8 frames it never fires (0 of 6). So the engine has its own grace window of about **3 frames ≈ 50 ms ≈ 0.8 studs** at walk speed. Late-mode takeoffs happened 0.57–1.16 studs past the edge.
- **The humanoid stays in Running for about 100 ms with no floor** after walking off an edge, before it switches to Freefall. Any "is the player falling?" check must allow for that. The first JumpAssist build only allowed coyote jumps from Freefall, so they never fired.
- **What this means for our coyote time:** the engine already allows about 50 ms. JumpAssist extends this to 0.12 s in total, measured from the first frame without a floor. It doesn't add 0.12 s on top of the engine's own grace.

### With coyote time and jump buffer (JumpAssist)

Settings: CoyoteTime 0.12 s, JumpBuffer 0.15 s. A press is simulated as one frame of `Humanoid.Jump` plus `JumpAssist.onJumpRequest()`, which is what `UserInputService.JumpRequest` calls for keyboard, gamepad and touch. Every batch ran at 59.9–60 FPS. 3 tries per row.

| Check | Assist on | Assist off |
|---|---|---|
| Press 33 / 83 / 100 ms after floor loss | 3/3 jump, at all three | 0/3 |
| Press ~133 / ~150 / ~200 ms after floor loss | 0/3 | 0/3 |
| Press 50 / 100 / 140 ms before landing | 3/3 jump on landing | 0/3 |
| Press 200 / 300 ms before landing | 0/3 | 0/3 |
| Double-jump attempts: engine-grace press then coyote press, two coyote presses, jump held 0.3 s, press 50 ms after a normal jump | exactly 1 jump, every trial | n/a |

The assist-off column doesn't jump at 33 ms here, even though the edge-grace test above shows the engine's own grace. A single-frame write to `Humanoid.Jump` from a script is unreliable, and holding it doesn't start a jump from standing still either. That's a quirk of driving the humanoid from a script, not of real input.

**Reach with the latest coyote jump** (press at floor loss + 110 ms; recorded, not a pass/fail check):

| Landing height | Gap cleared 3/3 | First gap that fails 3/3 | Without coyote, 3/3 (late jump) |
|---|---|---|---|
| Flat | **11** | 11.5 | 9.5 |
| −5 | **12.5** | 13 | 11 |

By 110 ms the character has run about 1.8 studs past the edge and dropped only about 1 stud. It then gets a full-strength jump from there, so coyote time adds about 1.5 studs of reach. Up-steps and −10 weren't measured with coyote time. Assume the same +1.5.

## Comparison with obby-building.md

| Claim in obby-building.md | Result |
|---|---|
| §2.2 theory: 8.15–8.67 studs of center-of-mass travel | **Confirmed.** Measured root travel on flat was 8.5–9.6, which fits 8.67. |
| §2.2 2020 test: ~9.6-stud gap cleared | **Confirmed.** 9.5 clears every time today, and 10–10.5 sometimes with a perfect late jump. The newer character controller didn't shorten the jump. |
| §2.2 height table (theory) | **Measured reach is ~1–1.5 studs longer** than the center-of-mass numbers at every height, again because of body overhang at both edges. |
| §2.4 "Near-impossible 8.5–9.6, impossible >9.6" | **Slightly too strict.** 9.5 is the reliable limit for a perfect input, and 10.5 is the true ceiling. |
| §2.4 "Never more than ~6.5 rise, since apex is 7.2" | **Too strict on physics, but right for design.** +6 and +7 are physically reachable with a 3-stud or longer run-in gap. They're still bad on a required route: the timing is unforgiving and too-close ledges fail. |

## Recommended gap bands (update for design-plan §4 "Obby tuning")

The measurements are perfect scripted inputs at 60 FPS. Real players, especially on phones, jump early and steer imperfectly. So each band keeps a safety margin under the measured limit. The margin shrinks as the bands get harder.

| Band | Flat gap | Up +2 | Up +4 | Up +5 | Landing size | Margin under the measured limit (flat) | Use |
|---|---|---|---|---|---|---|---|
| **Safe** | 2–5 | ≤4.5 | ≤4 | avoid | ≥5×5 | ≥4.5 studs | Layers 1–2, every safe path home |
| **Standard** | 5–7 | ≤6 | ≤5.5 | ≤4.5 | 4×4 | ≥2.5 studs | Main route, layers 3–5 |
| **Tight** | 7–8.5 | ≤7 | ≤6.5 | ≤6 | 3×3 or 2-wide beams | ≥1 stud | Layers 6–8 and skill ledges |
| **Never on a required route** | 8.5–11 | 7–10 | 6.5–9.5 | 6–9 | ≤2×2 | <1 stud (plain jump) | Skill ledges only, after a playtest. Above 9.5 flat it needs a coyote jump |
| **Don't build** | >11 | >10 † | >9.5 † | >9 † | n/a | n/a | Fails even with a scripted, perfect coyote jump |

† Up-step limits with coyote time are the plain-jump limits + 1.5 studs. They weren't measured.

The bands for required routes (Safe, Standard, Tight) are unchanged. Their margins are measured against the plain jump, so they don't rely on coyote time.

**Other limits:**
- **Ledge rise:** keep it at 5 or less on required routes. +6 and +7 are skill-ledge only, and need a run-in gap of at least 3 studs, because a too-close high ledge can't be climbed.
- **Fast-drop separation:** with coyote time, a jump down 5 studs reaches 12.5 (measured), and a jump down 10 reaches about 13.5 (12 measured without coyote, +1.5). Wherever a fall or jump from the fast drop could cross to the safe path, keep the routes at least **14.5 studs apart for a 5-stud drop**, or **15.5 for a 10-stud drop** (estimated). That's the reach with coyote time plus a 2-stud margin. For level routes, at least **13 studs**.
- **Coyote time and jump buffer:** 0.12 s total coyote window measured from floor loss, and a 0.15 s jump buffer (`Config.Movement`). Auto-jump is off.

## Caveats and follow-ups

- **One avatar, one frame rate.** Collision size changes with avatar body scale, so other avatars may land a few tenths of a stud differently. Frame rates above 60 weren't tested. obby-building.md §2.3 reports truss-jump differences at 240 FPS, so repeat the flat and +4 lanes at the highest FPS cap before tuning tight layers.
- **No phone test yet.** Week 2's phone test should check that the Safe band feels easy with touch controls. Touch is only tested through the shared `JumpRequest` path, because real touch input can't be injected from a script.
- **The +7 ceiling wasn't found.** It doesn't matter for design, since we won't build +7 on a required route.
