---
paths:
  - "game/settings.gd"
  - "game/pages.gd"
  - "test/test_settings.gd"
---

# Settings and the pages of the menu: what the player can set, and where

The user (issue 81): "more settings options in the pause menu. keep the same layout". The most important thing to keep: the first page looks like the menu always did, and the best quality is the start value. The place around the pages is in [grave](grave.md).

## Files

| File | What the file does |
|---|---|
| `game/settings.gd` | Every setting with the start value and what the setting may be, the file, and what happens when a setting changes. |
| `game/pages.gd` | The pages of the menu: the tabs, what's written on each page, and how the walls turn over. |

## Add something

- **A new setting:** a line in `ALL` (`settings.gd`), a branch in `does` if something has to happen at once, and a line on a page. Any script asks `Settings.now.lines`.
- **A new line on a page:** `slider` on the left wall (4 rows), `button` or `choice` on the right wall (7 rows, the last is START VALUES), `cell` at the player's feet (3 by 3), in the function named after the page (`write_graphics`). The last words of the call say what the line does, and stand at the player's feet while the mouse is on the line.
- **A new page:** a name in `names` and a line in `writers`. Another script calls `grave.pages.add("NAME", function)`, and the function calls the same `slider`, `button` and `cell`, or `grave.put` for anything else. Whatever is written meanwhile belongs to the page (`owns`).
- **Every page is written when the player opens the page for the first time**, so more pages cost nothing at the start.

## How the pages work

- **On every page:** CLIMB OUT, QUIT and the tabs. Opening the grave always begins with the first page (`shuts`), and photographs of a dead player hang on the first page only.
- **A page turns over** (`step`): the lines of the new page turn over one after the other like slabs of earth, with crumbs.
- **`grave.gd` has the parts** (`put`, `slider`, `button`, `cell`, `make_knob`), `pages.gd` says what stands where.

## The settings

- **The four oldest settings** (mouse, view movement, volume, brightness) are still sliders in `hud.gd`, because forty places ask the sliders.
- **The file** is `user://settings.cfg`, together with the best result and what the player has learnt. Whatever is broken, missing or of the wrong kind is the start value (`read`, `fits`): a text where a number belongs once stopped the start.
- **Only numbers and yes or no**, never a text: the report ([report](report.md)) copies the settings, and leaves out every text.
- **A setting never changes what friends see, or the rules.**
- **Tests and `film.mjs` leave the window, VSYNC and the limit alone** (`need_mouse` is off). A test that changes settings first sets `Settings.path` to a file of the test.
- **The lines of the view** (`lines`): the player says how many at most, and the game takes some away when frames come late, unless LESS SHARP WHEN SLOW is off ([speed](speed.md)).
