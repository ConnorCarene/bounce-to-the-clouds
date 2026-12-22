# UI kit

`src/client/Ui/UiKit.luau` holds the shared look: cream plates, ink text, Fredoka titles and "toy keys" (buttons with a lip that sink when pressed). Use it for any new button or window.

| What | How |
| --- | --- |
| A button | `UiKit.key({ Name, Width, Height, Palette, Icon, Label, ... })`, then `key.button.Activated` |
| Change its state | `key.setPalette("locked")`, `key.setLabel("Drop?")`, `key.setProgress(0.6)` |
| A menu tile on the left | `UiKit.dockKey("Index", "book", "blue", 2)` |
| A counter or window | `UiKit.plate(props, radius)` returns the holder and the plate |
| An icon | `UiKit.icon("gear", 26, color, color2)`; all icons are drawn in `UiIcons.luau`, no uploads |

Colours mean something: yellow = travel or buy, green and blue = menus, red = stop or drop, cream = neutral, locked = not yet.

Rules:

- Make ScreenGuis with `UiKit.screen` (it sets `ZIndexBehavior.Sibling`, which the keys need).
- A phone is a screen under 600 px tall. There the dock is a row under the Coins counter, clear of the thumbstick; elsewhere it's a column on the left.
- Touch targets stay at 44 px or more after scaling.
- Skip shakes and bursts when `UiKit.reducedMotion()` is true.
