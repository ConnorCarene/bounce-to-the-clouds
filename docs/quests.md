# Quests: Climb Log and dailies

**Date:** 2026-12-18. **Branch:** `quests-ui`. **Design:** "Quests that drive progression" (Claude Doc, 2026-12-18). This first version has Chapters 1-2 and the dailies. Side quests and milestones are not built yet.

## What the player sees

- **Tracker** (top centre, under Plot / Spawn): the current Climb Log step, who gives it, its reward and a progress bar. It flashes green with the reward when a step or daily is done, then shows the next step. Tap it to open the panel.
- **Quests panel**, with two tabs:
  - **Climb Log** shows the chapter, its progress, and every step. Each step is marked done, current (with its progress) or still to come.
  - **Daily** shows 3 quests with progress bars, a **Swap** button (1 free swap a day), the bonus for finishing all 3, and the time left until reset (00:00 UTC).
- **Feathers** now show in the Coins box, top right (the `Feathers` attribute).

## Code

| File | Role |
| --- | --- |
| `src/shared/QuestConfig.luau` | Every chapter, step, daily and reward, as data. Step kinds are listed at the top. |
| `src/server/Services/QuestService.luau` | Tracks progress, pays rewards, rolls dailies, and saves `data.quests`. Owns `data.feathers` for now. |
| `src/server/Services/QuestEvents.luau` | Catch, Perfect tap and Sky Spring launch events, fired from CarryService, TrainingService and SkySpringService. |
| `src/client/Ui/QuestHud.luau` | Tracker and panel. |

- **State steps** (pen, springboard tier, Bounce, layer reached) are checked every second.
- **Event steps** (catch, bank, Perfect, launch attempt) count events. Catch and bank steps also count matching critters the player already owns, so nobody redoes a step.
- **Rewards:** `coins` are fixed, `incomeMinutes` pays that many minutes of pen income (at least 100 Coins), and `feathers` are Feathers.
- **Adding Chapter 3** with layer 3 is a new table in `QuestConfig.Chapters`. Players who finished Chapter 2 move into it on their next check.

## Testing in Studio

- In Studio, set the Workspace attribute `QuestSkip` to your player name in the server command bar: `workspace:SetAttribute("QuestSkip", "YourName")`. It finishes your current step and pays its reward, so you can walk through the tracker flash and the panel.
- Dailies count from the moment they roll. Swap once to check that the button disappears afterwards.

## Changed from the design doc

Each change uses what the game has today:
- "Sell a critter" is replaced by "Fill every slot in your pen", because there is no Cloud Market yet.
- "3 Kite Cliffs species in the Index" is replaced by catches on the Spur and the Summit, because only Flitwing spawns.
- "Ride the Home Cloud" is replaced by "Bank a critter from Kite Cliffs", which also counts the deposit boxes.
- The Trampoline price comes from TrainingConfig (50K).
- Chapter 2 ends at 5,000 Bounce with "Rainbow Rafters opens soon", because layer 3 isn't built.
- Chapter 4 (Thunder Shelf, 22,000 Bounce) has five steps: reach, catch, bank, Spur, Summit. Thump gives them.
- Zone first-clear Feathers (Config.Zones) still aren't paid. That is separate work.
