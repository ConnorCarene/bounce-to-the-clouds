# New-player guide: arrows and NPC pop-ups

Connor, 2026-12-22: "arrow guides that point players in the right direction for getting started and some quick NPC dialogue pop ups". Words, colours and timings are data in `src/shared/GuideConfig.luau`.

It follows Chapter 1 of the Climb Log ([quests.md](quests.md)) and stops when the player reaches Kite Cliffs. Turn it off with **Guide arrows** in Settings.

## The route

| # | Climb Log step | Arrows lead to | Who talks |
|---|---|---|---|
| 1 | Catch a critter on Daisy Loop | own plot → Loop start pad → each next stone → ground near a critter | Puff |
| 2 | Bring a critter home | Daisy's Cloud Mailbox | Puff |
| 3 | Have 3 critters in your pen | the next critters, then the mailbox again, all up on Daisy Loop | Puff |
| 4 | Land 3 Perfect bounces | glowing **Spawn** button → glowing **Plot** button → own springboard | Coach Boing |
| 5 | Buy the Coil Spring | own springboard, once they have 250 Coins (before that: a line, no arrows) | Coach Boing |
| 6 | Try the Kite Cliffs launchpad | the Kite Cliffs pad | Launchmaster Pip |
| 7 | Reach 1,000 Bounce and launch | own springboard until 1,000 Bounce, then the pad | Launchmaster Pip |

The pen comes before the Perfects so nobody climbs the stones twice.

Whatever the step, a carried critter goes home first. On the hunt the arrows stop at the ground a critter shares with its decoys (within 16 studs), aim a few studs to one side of it, and never mark the real one.

## The arrows

- **Trail:** yellow arrows run along the ground, round walls, fences and every launchpad but the one they lead to. Up on an island they keep 5 studs from the edge. None on the stones.
- **Pointer:** a yellow disc over the next stop with its name and distance; at the screen's edge when the stop is off screen. On phones the quest card sits at the top left and hides during the climb, so it can't cover the next stone.
- **Glow:** a gold ring round Plot or Spawn when that is the quick way.

## The pop-ups

- A card at the bottom of the screen with the NPC's face, name and one short line. It never stops the player, moves on by itself, and a tap skips ahead.
- It waits while a catch reveal plays, while you train and while you fly.
- Every hub NPC has a **Talk** prompt: help with the current step if it's theirs, otherwise a bit of chat.
- The floors have NPCs too, and all of them move: [npcs.md](npcs.md).
- During Chapter 1 each hub NPC says hello once when you first walk by.
- Keep a line under 100 letters (three lines on the card).

## Code

| File | Role |
|---|---|
| `src/shared/GuideConfig.luau` | Every line, label, colour and timing |
| `src/client/Guide/GuideArrows.luau` | Picks the next stop; draws trail, pointer and glow |
| `src/client/Guide/NpcTalk.luau` | Talk prompts and hellos |
| `src/client/Ui/NpcDialogue.luau` | The pop-up card: `NpcDialogue.say(speaker, lines)` |

All of it is client-side. The server only adds the step's `id` to the quest state.

## Testing in Studio

Set the attribute `GuidePreview` on your Player (client side) to a step id, such as `c1_catch`, `c1_perfect` or `c1_reach`, to see that step's guide whatever your save says. Clear it to go back. `GuideStop` shows the current stop.
