---
paths:
  - "game/trials.gd"
  - "game/trial_page.gd"
  - "test/test_trials.gd"
  - "test/tries.gd"
---

# Things to try: every open change as a situation that one click loads

The user (issue 44): "Make the tests loadable scenarios. Give me or put me whatever I am testing. So I don't have to type console commands myself." The most important thing to keep: a new thing to try is one line in one table.

## Files

| File | What the file does |
|---|---|
| `game/trials.gd` | The table `ALL` with everything that waits for the user's verdict, and the verdicts. |
| `game/trial_page.gd` | The list in the player's grave, and the card for GOOD, BAD or SKIP. |
| `test/tries.gd` | A scene for `film.mjs`: pictures of the things to try. |

## Read the verdicts

- **The file** is `trials.cfg` in the user folder of the game, on the Mac `~/Library/Application Support/Gravescraper/trials.cfg`: a part for each title with `mark` (good, bad or skip), `words`, the issue, when, which version, and the commands.
- **After reading:** a line marked good goes out of the table. A line marked bad stays until the fault is mended. Then change the title a little, because the verdict belongs to the title, and the thing is open again.

## Write a line

- **At the end of a day with new things, write the lines** (the user, 2026-12-30: "you updated the test list?", and one line of nineteen was there). The new lines go to the top as TODAY, and the old group TODAY becomes YESTERDAY, then EARLIER.
- **Look at every new line in a picture** (`TRY=19,24 OUT=folder node test/film.mjs test/tries.gd`, counted from 0): the suite can't see that the player stares at a wall. A power cut turns every tide into an ordinary crowd, so a line about a tide needs a floor without a job (tower 1: 2, 5, 10, 11, 13, 16).
- **Two guns:** `give` twice in a row gives both guns, because the plain pistol goes first. Before that the second gun took the place of the first, and seven lines missed a gun.
- **A line** says: issue, group, title (34 letters at most), commands, tower (0 is tower 1), and what to do and look for (200 letters at most). Numbers to judge go into the last part as a question.
- **Order of the commands:** first what the player gets (`god`, `give`), then `floor`, then `calm`, `go` and `spawn`. `floor` starts the fight anew, so `calm` in front of `floor` does nothing. `sky` without `floor` in front does nothing either, because the floor's own weather comes back. After `clear` the stands need `wait 4` before `go gunsmith` finds the gunsmith.
- **`go`** (`do_go` in `console.gd`) puts the player in front of the nearest door, window, wall, stand and so on. `go middle` stands where the player sees furthest, for floors on which the player otherwise begins in front of a wall. `go 9 14 90` is a place on the map, and a new kind of place is a branch in `places`. Only stands of this floor count: the next floor hangs up there as soon as a floor is cleared, and has stands too, and `go press` put the player beside the tower in one of four tries (2026-12-30).
- **`fps on`**, not `fps`: the player may have the counter on already.
- **`""`** starts in the menu, and **`"friend"`** starts nothing: the page only takes the verdict.
- **The suites `trials`, `trials2` and `trials3`** start a third of the lines each, a second and more for each line, and fail when the console says no (`REFUSES`), or what the line is about isn't there. `-- trials coffin` starts only lines with that word in the title.

## How a try begins

- **Always a new game** (`starts` calls `start_over`), so no try spoils the next. `Trials.now` outlives the new start. Commands run as soon as the game is loaded, still behind the last picture.
- **Dying** starts the same thing again. X on the card ends the trying and leads back to the menu.
- **No records:** when commands have helped the player (`helps`), `best` and the stones of the player's escapes stay as before. A run from a line with `""` counts.
- **With friends** nothing starts, because everybody would have to start again. When friends come during a try, X only ends the try, and the game goes on.
- **Lessons** ([lessons](lessons.md)) begin the same way.
- **`film.mjs`** films a try: call `hud.trials.starts(5)` and `return`, and the scene runs a second time in the new game with `Trials.now` at 5. Never click there with `mouse(x, y, true)`: `mouse` goes on in the game that the click has just taken away, and the app crashes. Send the click with `Input.parse_input_event` and `return`.

## Who sees the page

- **Every app but the store's** (`tries` in `version.gd`): `scripts/build.sh` writes `config/trials=true` into the app, also with `RELEASE=1`. Only `scripts/upload.sh`, which builds for the stores, says `FOR_STORES=1`, and then the page is gone, with the key T.
