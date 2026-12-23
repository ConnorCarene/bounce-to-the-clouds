# NPCs

Connor, 2026-12-22: "take another pass at implementing NPCs across the world". Every floor now has one, and they
move. Where they stand: [npc-spots.md](npc-spots.md). Words: `src/shared/GuideConfig.luau`.

| NPC | Where | What they do |
|---|---|---|
| Launchmaster Pip | plaza, by the Kite Cliffs pad | launch quests, opens the Climb Log |
| Coach Boing | plaza | springboard quests and tips |
| Wendell | plaza | opens the daily quests |
| Tally | plaza, by the south path | income tips (no Cloud Market yet) |
| Professor Bramblewick | by the path to the Loop | opens the Critter Index |
| Hazel Burr | floor 1, Windmill, top of the Farm Climb | says hello, how to tell critters from clouds |
| Spindle | floor 2, by the landing | Kite Cliffs quests on the Loop, Spur and Summit |
| Marlow | floor 3, by the path from the landing | Rainbow Rafters quests on the Loop, Spur and Summit |
| Thump | floor 4, by the path from the landing | Thunder Shelf quests; how to read the crackle and the wind |

## What players see

- **Talk** explains your Climb Log step if it's that NPC's, otherwise it's a bit of chat. A gold **!** floats over
  the NPC whose step you're on until you've talked about it.
- Pip, Wendell and Bramblewick have a second prompt (F, or Y on a gamepad) that opens their menu. It sits under Talk;
  on a phone held sideways the two go side by side, between the quest card and the pop-up card.
- The floor NPCs say hello once a visit to anyone who walks by; the hub's only to players still in Chapter 1.
- They breathe, blink, sway their tails, turn their heads to you within 26 studs, and move their mouths and an arm
  while their line types out. Reduced motion keeps only the head turn and the mouth.

## Voices

Connor, 2026-12-22: "add in some undertale like audio to their voice lines". While a line types out, its speaker makes
a short blip every two or three letters, silent on spaces and punctuation, and rests at commas and full stops. The
sounds are our own, made by a script; none come from Undertale. Typing went from 55 to about 32 letters a second, so
the blips have room, and each speaker has a pace of their own. "NPC voices" in Settings switches them off.

| Speaker | Sound | Pace |
|---|---|---|
| Puff | tiny rising squeaks | normal |
| Launchmaster Pip | crisp radio beeps | a bit quick |
| Coach Boing | springs | quickest |
| Wendell | nasal honks | a bit slow |
| Tally | two-note coin clinks | quick |
| Professor Bramblewick | low, warm murmur | slow |
| Hazel Burr | soft, wavery hum | slow |
| Spindle | plucked string | a bit quick |
| Marlow | round, sleepy bubbles | slowest |

Speed, pitch and volume of each: `src/shared/VoiceConfig.luau`. The sounds themselves:
`tools/npc-voices/build_npc_voices.py`, which also writes a preview of everyone reading a line. After a change, upload
the new `npc-voices.ogg` and put its id in `VoiceConfig.SoundId`. The one in use, "NPC voices", is asset
71562169233370 (private, uploaded 2026-12-22).

Checked in Studio on 2026-12-23, by measurement only: all nine speakers play their own clips, never the same one twice
in a row, and rest at commas and full stops. The switch, reduced motion, tapping and changing NPC mid-line work, and the
game held 60 fps. Peak `PlaybackLoudness`, before volume: Puff 196, Pip 211, Boing 259, Wendell 201, Tally 196,
Bramblewick 266, Hazel 293, Spindle 191, Marlow 393. Everyone is at volume 1; the recording is evened out by ear
weighting, so low voices measure higher.

## Code

| File | Role |
|---|---|
| `src/shared/GuideConfig.luau` | `Npcs` (lines, menu, `motion`) and `Steps` (help for each quest step) |
| `src/client/Guide/NpcTalk.luau` | prompts, hellos, the "!" |
| `src/client/Guide/NpcVoice.luau` | the talking blips |
| `src/client/Guide/NpcMotion.luau` | all movement, on each player's device |
| `src/server/Dev/NpcSpots.luau` | `SPOTS` (hub) and `FLOOR_SPOTS`; `.place()` puts everyone there |

## Adding an NPC

1. Put its model in `Workspace.NPCShowcase`: a skinned mesh model with an invisible anchored `RootPart` as its
   PrimaryPart, at ground height, facing the pivot's LookVector, with the bones under it. Bones named like the
   others (`Head`, `UpperTorso`, `LeftUpperArm`, `Tail1`...) move by themselves.
2. Face parts: `Eyes_*` and `Mouth_*` show at rest. `Eyes_Closed`, `Mouth_Talk` and `Tongue_Talk` are saved with
   Transparency 1 and swapped in. If they aren't skinned, put them in a sub-model called `Faces`.
3. A prop that isn't skinned goes in its own sub-model and follows the nearest hand.
4. Add it to `GuideConfig.Npcs` and `NpcSpots`, then run `NpcSpots.place()`.
5. Give it a voice in `VoiceConfig.Voices` (it is silent without one).

Hazel, Spindle and Marlow are built by `build_floor_npcs.py`, and the hub five's blink and talk faces by
`build_npc_faces.py` (both in the project's files). Vera Vane, the forecast hen, waits for the Sky Forecast.

## Checked (Studio, 2026-12-22)

Played on a test save, on desktop and at iPhone 13 size (844 x 390). All eight idle, look at you, blink and move
their mouth; props stay in the hand or bill; Talk, the second prompts and their menus work with a key and by tap.
The "!" goes away after talking, the floor NPCs say hello once a visit, and an NPC that streams out comes back
moving. `NpcMotion` takes about 0.3 ms a frame at the hub and 0.04 ms on floor 3; the game held 60 fps with and
without it.

The "!" floats high, so straight ahead of you the quest card can hide it; it shows as soon as the NPC is off centre.

| Model | Asset id |
|---|---|
| Hazel_Burr | 138447939259391 |
| Spindle | 132307917408746 |
| Marlow | 71138890526416 |
| Thump | 139269973064802 |
| Npc_Faces (hub five's blink and talk faces) | 85265277256174 |

![Hazel Burr](screenshots/npcs/hazel-burr.jpg)
![Spindle](screenshots/npcs/spindle.jpg)
![Marlow](screenshots/npcs/marlow.jpg)
![Talking to Marlow](screenshots/npcs/talk-card.jpg)
