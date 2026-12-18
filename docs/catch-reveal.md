# Catch reveal: beat sheet

What the catcher sees and hears when a cloud bursts. The server rolls the critter at catch time (`HuntService.catch`, `CritterRoll`); the client only performs that result, so the pacing can be scripted without touching fairness.

- Code: `src/client/Critters/CatchReveal.luau` (performance), `src/shared/RevealPlan.luau` (works out the beats, pure data).
- Tuning: every time, chance and pitch is in `Config.Reveal`.
- Sounds: `Config.Reveal.Sounds`. Built-in Roblox sounds stand in until the original effects in project files `art/audio/reveal/` are uploaded (see "Sounds" below).

## The idea

The critter always comes out **Tiny** and climbs one size at a time. Every climb is a **charge**: it shakes harder and harder, then either **pops** into the next size or **fizzles**. A fake-out and the final fizzle look and sound exactly the same, so the player only knows it's over when the name comes up. That uncertainty is the suspense.

Rules (`RevealPlan.make`):

1. One charge per size climbed, in order. Tiny → Small → Big → Huge → Giant → Massive → Colossal → Titanic.
2. Before each real pop there may be a **fake-out** (a charge that fizzles): `FakeOutChance` per size (15/25/35/45%), at most `MaxFakeOuts` (2) per reveal. Fake-outs only happen when a real pop is still coming.
3. At its real size, one last charge fizzles: the end. A Titanic has nowhere to go, so it lands straight after its pop.
4. After a fake-out the next charge starts at once (`Gap`, 0.12 s). After the final fizzle the name comes up. That is the only difference.
5. Shake hold and intensity depend on the size it's shaking at, never on whether it'll pop, so the shake gives nothing away.

## Beats

| # | Beat | Time | Picture | Sound |
|---|---|---|---|---|
| 1 | Burst | 0.3 s | Cloud puffs away (shared `CloudPoof`, seen by everyone) | Burst |
| 2 | Appear | 0.25 s | Tiny springs out with a little hop and overshoot; "TINY..." | Pop, 5 semitones low |
| 3 | Charge | 0.45 / 0.55 / 0.7 / 0.85 s (±0.1) by size | Rocks, nods and hops, faster and harder as it builds; swells up to +10%; white glow builds (Highlight) | Rattle loop rising in pitch and volume |
| 3a | Pop | 0.32 s | Squash to 85%, spring past the new size (Back ease), settle; white flash, puff ring, ground ring; "SMALL!" | Pop, one step up the scale (Notes 0/2/4/7/12: major pentatonic) |
| 3b | Fizzle | 0.32 s | Shaking stops, little grey smoke from the top, deflates a touch and puffs back | Fizzle (a deflating sigh) |
| 4 | Land | 0.28 s bounce + 0.45 s hold | Settle bounce; "HUGE PUFF!" (big for Huge+); sparkle burst for Huge+ | Land |
| 5 | Mutation | 0.3 s quiet + finale + 0.9 s hold | See below; "✨ STORMY ✨" in the mutation colour | Mutation sting |
| 6 | Hop | 0.35 s | Arcs onto the head, shrinking to carry size; the server copy takes over | |

### Reveal camera (`Config.Reveal.Camera`)
The player's camera is taken over for the reveal: it swings 40° round from where they were looking and 12° above, so the avatar isn't between the camera and the critter, and keeps the critter at 42% of the screen height, low enough that the labels at the top never cover it. If scenery blocks the line to the critter it tries the other side, then wider swings, then straight on. The rest of the HUD (Plot/Spawn buttons, coins, menus) hides during the reveal. It follows every pop smoothly (a Giant pulls the camera far back) and glides back to the player's view during the hop onto the head. Screen shake is added on top. (First Studio demo, 2026-12-18: with the default camera the Tiny stage was hidden behind the avatar and "GIANT Puff!" covered the Giant's face.)

### Big moments (pops into Huge and bigger, `DramaFrom = 4`)
- Hold is 0.25 s longer and the camera pushes in (FOV −7) during the charge.
- The rattle cuts to **silence** for 0.25 s before the pop, and the critter freezes, swollen and glowing: the held breath.
- The pop adds a Boom (deeper each size), screen shake and a sparkle burst, both stronger every size past Huge.
- The final fizzle never gets this treatment: drama means "something big is coming".

### Surprise ("Bigger than it looked!")
When the cloud undersold it (`roll.surprise`), the pop that goes past the top of the hinted bucket shows the callout and plays the Surprise sting.

### Mutation finales
Each recolours the critter at its peak (`CritterRoll.applyMutation`; only Puff's parts know their colour slots so far).

| Mutation | Length | What happens |
|---|---|---|
| Sunny | 0.9 s | World warms and brightens; ten gold rays fan out and spin around it; gold flash and recolour at 25%; bell arpeggio |
| Stormy | 1.1 s | Sky darkens and desaturates; a bolt strikes, then a second with a white screen flash, thunder, screen shake and recolour; it buzzes and little sparks arc off it |
| Rainbow | 1.2 s | Five coloured rings sweep up it one after another, each with a note climbing the scale; its glow cycles through the hues; recolour with a harp run and a sparkle burst |
| Galaxy | 1.7 s | World dims to violet; it lifts and turns slowly while a swirl of stars spirals in; it implodes, then bursts in violet with stars flying out and a deep whomp; the light returns slowly |

## Lengths (from `RevealPlan.duration`, 2,000 rolls each)

| Result | Average | Range |
|---|---|---|
| Tiny | 2.2 s | 2.1–2.3 |
| Small | 3.3 s | 2.9–4.3 |
| Big | 4.7 s | 4.0–6.4 |
| Huge | 7.2 s | 6.0–9.0 |
| Giant | 9.7 s | 8.0–11.7 |
| Massive | 12.1 s | 10.0–14.0 |
| Colossal | 14.4 s | 12.1–16.3 |
| Titanic | 15.0 s | 12.6–17.0 |
| + mutation | +1.5 to +2.9 s | |

In Studio each reveal prints its real length to Output (`[Reveal] Huge Stormy: 8.4s (planned 8.2s)`).

80% of Loop catches are Tiny or Small, so most reveals are 2–3.5 s.

## Skip
After `SkipAfter` (3) reveals in a session, "Tap to skip" shows; a click, tap, Space or gamepad A jumps straight to the result (size, mutation colour and name, then the hop).

## Testing in Studio
- During a playtest, in the **client** view, set the attribute `DevRevealPreview` on your own Player (e.g. `Huge Stormy`, `Giant Galaxy`, `Big surprise`, `Small Rainbow Flitwing`) to play a reveal in front of you. Change the text to play again.
- `HuntForce` on Workspace (server) still forces what the next catch rolls.

## Sounds
Files to upload: project files `art/audio/reveal/upload/` (16 WAVs). Most are Connor's ElevenLabs takes (2026-12-18, originals in `elevenlabs-originals/`), trimmed, normalised to −1 dB and made mono by `src/build_from_elevenlabs.py`; Land, Surprise and Stormy are still the synthesised ones (`synth/`). Audio mock-up: `preview-huge-rainbow-reveal-v2.mp3`.

Upload them (Studio: Window → Asset Manager → Bulk Import, or Creator Hub), then paste each `rbxassetid://` into `Config.Reveal.Sounds` (the comment over each slot names its file) and set its `pitch = 1`.

| Slot | File | Source |
|---|---|---|
| Burst (Cloud, Thunder) | reveal_burst.wav | soft airy poof |
| BurstKite / BurstDrizzle | reveal_burst_kite.wav / reveal_burst_drizzle.wav | fabric flutter / water splash (`BurstByFamily`) |
| Charge (looped) | reveal_charge_loop.wav | rapid wobbling, middle 1.6 s made seamless |
| Riser | reveal_riser.wav | DSGN reverse bass, cut at its peak (1.42 s, `RiserPeak`) |
| Pop | reveal_pop.wav | bouncy rubbery pop (lower take; `reveal_pop_alt.wav` is the brighter one) |
| Fizzle | reveal_fizzle.wav | deflating puff |
| Land | reveal_land.wav | synth |
| Boom (Huge, Giant) | reveal_boom.wav | cartoon thump |
| BigBoom (Massive+) | reveal_boom_big.wav | DSGN high impact, first 2.6 s |
| Surprise | reveal_surprise.wav | synth |
| Sunny | reveal_sunny.wav | warm shimmering glow |
| Stormy | reveal_stormy.wav | synth thunder |
| Rainbow | reveal_rainbow.wav | harp glissando |
| Galaxy | reveal_galaxy.wav | reverse bass swelling into the DSGN doom hit at 1.05 s (the implosion) + synth glitter |

Unused: the DSGN FM-radio boom (4.5 s, very loud and sustained).

### The riser
Big charges (pops into Huge and up, and fake-outs at those sizes, so it gives nothing away) end in a held breath: the shaking stops and goes quiet for `Silence`, while the riser swells and cuts dead right on the pop or fizzle.

## Ideas not built yet
- Others nearby only see the name over the catcher's head; they could watch the critter grow too.
- Per-species recolour slots, so mutations recolour every critter, not only Puff.
- A short music duck (lower ambient sound) during reveals.

## Sizes past Giant (2026-12-18)
Massive (x16, 46 studs), Colossal (x32, 92 studs) and Titanic (x64, 184 studs) double from Giant (`CritterRoll.SIZES`). Odds (`Config.Hunt.SizeWeights` and each zone's row) make each about a fifth as likely as the last: Loop 1 in 500 / 2,500 / 12,500, Summit 1 in 85 / 420 / 2,000. Income x25 / x50 / x100. They hide in large clouds (no new hint). The carried copy is uncapped (`Config.Hunt.CarryMaxScale`), so a Titanic rides ~110 studs tall; the pen still shows everything at most x2.5.
