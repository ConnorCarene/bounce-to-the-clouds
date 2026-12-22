# Catch burst

**Date:** 2026-12-22, branch `catch-burst`. Connor asked to try the roblox-vfx skill on the catch burst, to judge built-in particles against buying a VFX plugin.

What a hiding spot does when it's poked, or when the critter beside it is caught. Code: `src/client/Critters/CatchBurst.luau`. Tuning: `Config.Burst`.

| Layer | What | Real catch | Empty spot |
|---|---|---|---|
| Puffs | Cartoon cloud lumps shoot out evenly all round, stop short, then shrink away, leaving the middle clear by about 0.35 s | 12 | 7 |
| Bits | What it was made of: petals, spores, straw, cloth, leaves, drops, or small cloud wisps | 10 to 18 | 40% of that |
| Ring | A flat shock wave | yes | no |
| Glow | A short warm flash | yes | no |
| Sparks | 12 streaks of light | yes | no |

- Before, every spot threw the same seven fading balls, and a catch burst the decoys exactly like the real one.
- The light is always the same colour, so it never gives away a mutation.
- About 45 particles for a catch, all gone in 1.3 s. Past 90 studs only the puffs (and a catch's light) show, past 260 nothing.
- Which bits a kind throws is `bits` in `src/shared/HidingSpots.luau`.
- Textures are drawn by `make_textures.py` in project files `art/vfx/catch-burst/`. All seven are uploaded (2026-12-22). An empty id in `Config.Burst.Textures`, or one that won't load, uses its `Fallback`.

## Trying it in Studio

During a playtest, in the **client** view, set the attribute `DevBurstPreview` on your own Player: `Cloud`, `Bloom`, `Barrel empty`, `Cloud large slow` (a tenth of the speed). `DevRevealPreview` plays the burst and then the reveal.

Shots: `docs/screenshots/catch-burst/` (before and after, one frame of each kind, a real catch).
