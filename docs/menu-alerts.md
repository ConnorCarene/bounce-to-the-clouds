# Red "!" on menu buttons

Branch `menu-alerts` (2026-12-23), off `critter-sell-combine`. Connor asked for a little red exclamation point on the top right of a menu's button when there's something new to do in it.

| Button | Shows when | Clears when |
| --- | --- | --- |
| Critters | Equip best would raise the pen's income, or 3 spares of a kind can be combined | The menu is opened. It comes back for a different upgrade or combine, and once per visit to the game if there's still something to do |
| Index | A floor is complete and its reward isn't claimed (also on that floor's tab) | The reward is claimed |
| Quest card | Today's daily quests haven't been looked at (also on the Daily tab) | The Daily tab is opened, by hand or through Wendell. Saved, so rejoining doesn't bring it back |

Settings never has one. A combine that would need critters from the pen doesn't count.

## Code

- `UiKit.alert(parent)` draws the badge and returns the function that shows or hides it.
- `src/shared/MenuAlerts.luau`: the Critters rules. `CritterMenu` keeps what's been seen, for this visit only.
- Index: `complete` and `claimed` in what `Remotes.CritterIndex` sends.
- Quests: `daily.new` from `QuestService`, cleared by `Remotes.Quests` `"seenDaily"` and saved as `data.quests.daily.seen`.
- The Critters menu and the Index now ask the server for their state when it changes even while closed, but only draw it when open.

## Testing in Studio

`PenGive` = "Tiny none Puff" three times (with a full pen) lights Critters. `IndexGive` = "floor 1" lights Index. Quests lights up at the first join of a UTC day. These change the real Studio save.
