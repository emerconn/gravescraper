---
paths:
  - "server/**"
  - "build.sh"
  - "Dockerfile"
  - ".github/workflows/build.yml"
  - ".github/actions/**"
---

# The apps, and the workflow that builds the apps

- **The apps:** `./build.sh` exports the Mac app in Docker into `build/` of the same worktree, in some 8 seconds, and `FOR="Mac Windows Linux" ./build.sh` all three. The Mac app is signed by Godot without a certificate (`codesign=1`), which is enough inside `~/neldevsrc`, and not enough for a friend's Mac or Steam. The game starts in full screen, and FULL SCREEN and QUIT are in the player's grave.
- **Command line:** what stands behind `--` is for the game: `Gravescraper -- --seed=1 "--cmd=god;floor 3"` (`option` in `arena.gd`), and `--host` or `--join=grave-…` to play with friends ([together](together.md)). Without a window, for example to try the line to a friend: `--headless` in front of `--`.
- **The workflow Build the game** builds the newest `main` on one Linux machine, keeps the three apps as artifacts for a week, and starts the Windows app on a Windows machine: a crash or an `ERROR` in the log makes the run red, and the picture of the screen is an artifact too. The same runs for the release pull request ([releases](releases.md)).
- **Godot in the workflows:** `.github/actions/godot` takes Godot out of the image of the `Dockerfile` and keeps Godot in GitHub's cache until the `Dockerfile` changes. Then Godot runs without Docker (`GODOT=` in `build.sh`, `test.sh` and `upload.sh`), which is faster. All three workflows use the action.
- The tower's room (`server/tower.js`) counts towards the same limit: a phone gets four pictures a second and sends only what a finger does, so an hour of the tower's room is some 750 requests. Any person with the code can be the hand, one at a time, and the game proves to be the game with the secret the code is made from. The code is behind the `#` of the address, so no server is ever told the code with the page, and hanging up makes the code worthless.
- **The mixer runs at 48,000 Hz** (`driver/mix_rate`). At 24,000, as with Bluetooth headphones on a call, a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player starts again.

- **For friends who test the game:** `./upload.sh itch` in the main checkout puts all three apps on `emerconn.itch.io/gravescraper` (since 2026-12-27; [stores](stores.md)) with itch.io's own tool, butler, which the script fetches into `build/butler/`. The page is restricted: only a person with a key sees the page, and the user makes the keys (Edit game, Distribute, Download keys). Only the same version plays together, so friends need every new upload, and the user plays the uploaded app with friends, not the newest build. On a Mac friends start the game through the itch.io app, or the Mac calls the game damaged.
- **The icon** (`game/icon.png`) is drawn by `node test/icon.mjs`: a headstone that is a skyscraper, with two lit windows for eyes, in blocks. Change the picture there, never in the file. `config/icon` in `project.godot` is all the apps need: Godot makes the Mac's and the Windows icon from the picture. On a Mac the picture must keep the empty rim and the round corners, or the icon is bigger than all the others in the Dock.
