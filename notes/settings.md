---
paths:
  - "game/settings.gd"
  - "game/pages.gd"
  - "game/keys.gd"
  - "game/mixer.gd"
  - "game/glare.gd"
  - "test/test_settings.gd"
---

# Settings and the pages of the menu: what the player can set, and where

The user (issue 81): "more settings options in the pause menu. keep the same layout". The most important thing to keep: the first page looks like the menu always did, and the best quality is the start value. The place around the pages is in [grave](grave.md).

## Files

| File | What the file does |
|---|---|
| `game/settings.gd` | Every setting with the start value and what the setting may be, the file, and what happens when a setting changes. |
| `game/pages.gd` | The pages of the menu: the tabs, what's written on each page, and how the walls turn over. |
| `game/keys.gd` | Which key does what, and how every text in the game names the player's own key. |
| `game/mixer.gd` | How loud guns, enemies and surroundings are, through buses of the engine. |
| `game/glare.gd` | Soft flashes: a limit on the finished picture, so that no place of the screen gets bright fast. |

## Add something

- **A new setting:** a line in `ALL` (`settings.gd`), a branch in `does` if something has to happen at once, and a line on a page. Any script asks `Settings.now.lines`.
- **A new line on a page:** `slider` on the left wall (4 rows), `button` or `choice` on the right wall (7 rows, the last is START VALUES), `cell` at the player's feet (3 by 3), in the function named after the page (`write_graphics`). The last words of the call say what the line does, and stand under CLIMB OUT while the mouse is on the line.
- **A new page:** a name in `names` and a line in `writers`. Another script calls `grave.pages.add("NAME", function)`, and the function calls the same `slider`, `button` and `cell`, or `grave.put` for anything else. Whatever is written meanwhile belongs to the page (`owns`).
- **Every page is written when the player opens the page for the first time**, so more pages cost nothing at the start.

## How the pages work

- **On every page:** CLIMB OUT, QUIT and the tabs. Opening the grave always begins with the first page (`shuts`), and photographs of a dead player hang on the first page only.
- **A page turns over** (`step`): the lines of the new page turn over one after the other like slabs of earth, with crumbs.
- **`grave.gd` has the parts** (`put`, `slider`, `button`, `cell`, `make_knob`), `pages.gd` says what stands where.

## Keys

- **`keys.gd` is the only place that knows the keys.** Scripts ask the engine for actions (`use`, `melee`), and a changed key only changes the engine's list (`bind_all`).
- **Every text names the keys of the first day**, as before: `[F] Take the axe`, `Keep V down`, `right click`. Code that draws a text asks `Keys.says(text)`, and `hud.key` asks `Keys.cap("F")`. So nobody has to know about changed keys when writing a text, and `TEACHES` in `signs.gd` still finds the text. Translate only where the text is drawn, never twice, or two swapped keys turn back.
- **A key goes by the place and is called by the letter there**: W is Z on a French keyboard (`called`), without the player changing anything. Numbers stay numbers. Ö is OE and É is E' (`ABROAD`), because the game's letters have no others. Tests pretend a keyboard with `stands_in`.
- **The wheel turns both ways for `swap`** (`codes`), and is WHEEL UP or WHEEL DOWN for any other action.
- **Two actions on one key are red**, and both stay: the player decides. Esc and `` ` `` can't be given away (`NEVER`).
- **Press once instead of holding** (aim, sprint): the key goes to an action `aim key`, and `presses` presses and lets go of `aim`.

## Sound

- Godot mixes from right to left. Create all groups on the first `sets`, with `Rooftop guns` and `Blows` after both crowds. A muted gun must leave the crowd alone.
- **Each group has a bus in front of every bus of `sfx.gd`** ("World guns" leads to "World"), so the echo and the muffling stay. A new sound belongs into a list in `GROUPS`, or only VOLUME counts. The lists were sorted by the scripts that play each sound (2026-12-29). The player's own body, hits and the menu are in no group on purpose.

## While the player is in another app

- **`hud.elsewhere`** knows, and is static: a friend can start the next game while the player is still in the other app. Headless the window always says "has the focus", so tests send the notification (`looks` in `test_settings.gd`).
- **A friend has come in** (`calls` in `hud.gd`, from `came` in `coop.gd`): the icon jumps in the Dock, or the button lights up in the taskbar, until the player is back. Never in a test or a picture (`need_mouse`), or the icon would jump on the user's desktop.
- **30 frames a second at most** (`IDLE`, `rests` in `settings.gd`, asked in every frame of a real game) while the game waits. The game doesn't wait while a friend fights on (`alone` in `coop.gd`), or while a new game loads, because every frame does a part of that work. `lines.gd` leaves out the time without focus and the first second afterwards, so few frames never look like a slow computer. A host with 30 frames lets friends in as fast as with 60, also behind strict routers (28 joins each, `routers.sh`, 2026-12-29). With both games at 30 a join takes about half a second longer.
- **The screen may go dark** (`bright` in `settings.gd`) while the game waits and no friend is here. The engine keeps the screen on otherwise (`keep_screen_on`). Only the screen: a Mac stays awake as long as an app plays sound, and the game's mixer never stops.

## The screen

- **Every text is a share of the screen's height** (the display is 648 units high), so an enlarged desktop changes nothing in full screen.
- **The start size of the window grows with the desktop** on Windows and Linux (`grows`): 1440 x 900 dots were half as big at 200%, letters and all. A tenth of the free height stays empty, because `move_to_center` leaves the title bar out, and with less the title bar was over the edge of the screen (150% on 1920 x 1080, where the window can hardly grow). The other sizes are dot for dot what the player has chosen. On a sharp Mac the start window is just as small (720 x 450 points), and stays so until the user decides.
- **The notch of a MacBook needs nothing:** the engine asks macOS for the system's own full screen, and that window begins below the notch (33 of 1,117 points, measured on the game's own window on 2026-12-30). Only a window without a frame over the whole screen would get under the notch, and then `DisplayServer.get_display_safe_area` says how far.

## The settings

- **The four oldest settings** (mouse, view movement, volume, brightness) are still sliders in `hud.gd`, because forty places ask the sliders.
- **The file** is `user://settings.cfg`, together with the best result and what the player has learnt. The user folder is called Gravescraper (`use_custom_user_dir`): `~/Library/Application Support/Gravescraper` on a Mac, `%APPDATA%\Gravescraper` on Windows, `~/.local/share/Gravescraper` on Linux. Settings of older versions don't move along (AGENTS.md). Whatever is broken, missing or of the wrong kind is the start value (`read`, `fits`): a text where a number belongs once stopped the start.
- **Every save goes through `Settings.saves`** (and is read after `mends`): everything goes into a second file (`.new`), which then gets the name. Ended hard in the middle of a save (Windows, 60 times each, 2026-12-30), the game lost everything 35 times with a plain save, 5 times with the engine's switch (`set_use_file_access_save_and_swap`), and never this way. A save takes 0.2, 4.3 (up to 55) and 0.7 ms there, and the game saves in the middle of fights (`learn`). A power cut can still take the newest save.
- **Only numbers and yes or no**, never a text: the report ([report](report.md)) copies the settings, and leaves out every text.
- **A setting never changes what friends see, or the rules.**
- **Tests and `film.mjs` leave the window, VSYNC and the limit alone** (`need_mouse` is off). A test that changes settings first sets `Settings.path` to a file of the test.
- **The lines of the view** (`lines`): the player says how many at most, and the game takes some away when frames come late, unless LESS SHARP WHEN SLOW is off ([speed](speed.md)). UPSCALING (`crisp`) belongs to the lines too: hard or soft dots, in no package.
- **VSYNC on FAST** (`rhythm` 2, Windows and Linux): the game draws on, and the screen takes the newest whole picture. The chip would never rest, so without a limit of the player there is one of twice what the screen shows, 120 to 240 (`limits`). A Mac has no FAST (`has_fast`): the engine does the same as ON there. Where a Linux has none, the engine goes back to ON, and the menu then offers only ON and OFF (`stays_fast`): with FAST on the list no click ever led to OFF. `limits` runs in every frame, so ask the system for the screen only now and then.
- **What each graphics option is worth** is in the table below. Only the lines count much alone, and all options together twice as much as the lines.
- **The packages** LOW to BEST (`PACKAGES`) only set the other options, so a mixture is called MY OWN.
- **Never an option for smooth edges** (`msaa_3d`): no gain here, and a change makes the engine compile every shader again.
- **Never an option for how many bodies stay:** necromancers raise the bodies, so the number belongs to the rules. BLOOD AND DUST only changes how many blocks a burst has (`some`).
- **Soft flashes** (`glare.gd`): no place of the screen gets brighter faster than about three times a second, whatever flashes, so a new light needs nothing. Before that limit only the lamps were weaker (`flashes`), and explosions, generators and the climber still made 6 to 9 flashes a second (counted in rows of frames, 80 by 45 places, a flash is a tenth of white up and down). Now 3 at most. What still changes comes from the view: SHAKING.
- **The limit sees the picture before the exposure and the film**, so nothing may brighten the picture there while `soft` is on (`apply` in `city.gd`, `shine` in `bolt.gd`).
- **Colours** (`tell`): friends, prices and the arrow to a friend. Acid stays green, because acid glows and blood is dark.
- **The field of view** (`fov` in `player.gd`): the gun is made as much bigger or smaller as the view (`zoom`), so gun, hands and sights look the same from 60 to 110 degrees. When `zoom` once counted from the player's own view, the arms covered the sights at 110. While aiming the view is that of the sight, whatever the player has set. In the iron coffin the view is always 80 (`USUAL`), because glass and gauges are made for that.

## Frame rates (2026-12-29, the user's Mac, 1728x1080x2, no VSYNC, each option between two measurements of BEST)

| Option | Fight | Cleared floor | Rig in the rain |
|---|---|---|---|
| LOW | +106% | +113% | +119% |
| MEDIUM | +39% | +38% | +56% |
| HIGH | +11% | +10% | +31% |
| SHARPNESS 720 / 900 | +40 / 23% | +45 / 26% | +42 / 27% |
| SHADOWS none / low | +6 / 2% | +17 / 0% | +7 / 13% |
| FOG none / low | +6 / -2% | +5 / 2% | +3 / -4% |
| REFLECTIONS off | +5% | +7% | +20% |
| GLOW off | +7% | +5% | +6% |
| RAIN low / medium | +6 / 1%, and no rain fell | 0 / 0%, and no rain fell | 0 / 0% |
| BLOOD AND DUST low | -1%, and +2% in a slaughter | 0% | -1% |

- **In a fight up to 6% is noise**, as the RAIN shows where no rain fell. The cleared floor is calm, so the small numbers there count: FOG, REFLECTIONS and GLOW are worth 5 to 7% each. FOG on LOW, RAIN and BLOOD AND DUST gain nothing on this Mac. The three stay because the user asked for the three (issue 81) and weaker chips may gain, which nobody has measured.
- **A fight fills up while the clock runs** (224 to 189 frames in one minute), so an option only counts against BEST right before and right after.

`--fight=paper` checks pages and keys. Menu sounds follow VOLUME. Crowd feet follow ENEMIES.
