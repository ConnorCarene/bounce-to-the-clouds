# Playtest readiness (23 December 2026)

A check of the whole game before Connor plays it on a phone and then 3 to 5 friends do. Branch
`playtest-ready`, from `shop` (81816c9). The place was not saved or published.

## How it was tested

- In Studio on a PC, with the device simulator at 844x390, 667x375 and tablet size. **This is not a real phone:**
  the simulator changes the screen and the touch controls, not the speed.
- Scripts walked, jumped and tapped as a player would. Later checks teleported the player to save time.
- Blank test saves in their own DataStore keys, with the sprint and double jump developer unlocks off for the new-player run.
  Connor's Studio save was compared before and after: identical.
- Two players: a local Studio server with two clients, more joining and leaving as others left.

## Fixed

| What a player saw | Commit |
|---|---|
| Guide arrows led across another launchpad and along island edges, where you could fall | d38d60a |
| The quest card covered the middle of a phone screen; launch steps didn't show your Bounce | 3c54206 |
| Your own body or the grass hid the critter in the catch reveal | 20b82f0 |
| Falling short of a launch didn't say how much Bounce you needed | ecd51d8 |
| Chapter 1 sent you up the stones twice; the pen now fills before the 3 Perfects | 3299ea7 |
| Shop pop-ups came during the tutorial; they now wait (the packs are in the Shop as before) | b4549d7 |
| Two players poked one critter: the loser got no explanation | 4e4cb0e |
| Settings switches were 26 px high on a phone, and Critters menu keys 28 px on a tablet | af0b37a |
| The plaza's 32 display critters were half of everything drawn from the plots | e9eca01 |
| The last chapter's banner said "Next chapter unlocked" | 1d0386c |

The Run button overlaps nothing before or after the first touch on the three sizes. The first tap opens each menu.

A save stored on the old Perfects step skips the pen step and its 50 Coins. A save on the old pen step does the
Perfects step after it. Neither gets stuck.

## Two players

Passed: separate plots, pens, boards, Coins and quests; no banking on, training on or editing someone else's; each
sees the other's carried critter, pen, launch, training and trail (a stand-in trail); reveals and the feather scene
leave the other camera alone; leaving while carrying frees the critter; leaving while training frees the plot; new
players get a clean plot.

## Performance (Studio, PC graphics, simulator at 844x390)

The plan's budget for a low-end phone is 1M triangles and 1K draw calls. Highest of four directions, without shadows:

| Where | Triangles | Draw calls |
|---|---|---|
| Plaza, toward the floor 1 islands | 2.0M | 1,290 |
| Plot | 1.0M (1.4M before) | 700 (1,090 before) |
| Loop start | 1.1M | 730 |
| Floor 1 zones (before the display fix) | 0.5M to 0.7M | 400 to 630 |
| Floors 2 to 4, at critter spots | 0.06M to 0.33M | 60 to 310 |

- Numbers move with what has streamed in: one floor 1 Loop reading after the fix was 0.9M and 730.
- **The plaza is over budget.** About half of that view is the floor 1 islands; their cloud sea alone is 280K triangles.
  A phone draws less than this (lower detail, no shadows), so read its real frame rate before thinning the clouds.
- 60 frames a second on the PC everywhere, 0.3 to 0.8 ms of game scripts and physics a frame. No slow script found.

## Time to floor 2 (estimated from measured steps)

About 8 minutes for a good player, 13 to 14 for an average one, over 20 for a weak one.

## Also checked

- Chapter 4 start to finish, by teleport between catches.
- Marlow: seven loads, whole every time. The earlier missing umbrella and muzzle did not come back.
- Reduced Motion, forced on by a temporary edit: no camera takeover for a feather, no storm cloud glow on floor 4.

## Open, small

- Launchpad names overlap into a jumble from the plots.
- The quest card covers the top 13 px of the phone thumbstick area.
- A Sky Shower banner sits mid-screen.
- A talking NPC's card can cover the second line of the feather caption on a phone.
- Critters menu keys are 35 to 39 px high on phones, and the Index's Claim key about 43 with its tap area.

## Not tested

A real phone, a published server, real internet lag, buying with Robux, more than two active players, and how it feels to a person.
