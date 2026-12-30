---
paths:
  - "scripts/build.sh"
  - "scripts/shaders/**"
  - "Dockerfile"
  - ".github/workflows/check.yml"
  - ".github/actions/**"
  - "test/icon.mjs"
  - "test/windows.ps1"
---

# The apps, and the workflow that checks the game

- **The apps:** `scripts/build.sh` exports the Mac app in Docker into `build/` of the same worktree, in some 8 seconds, and `FOR="Mac Windows Linux" scripts/build.sh` all three. The Mac app is signed by Godot without a certificate (`codesign=1`), which is enough inside `~/neldevsrc`, and not enough for a friend's Mac or Steam. The game starts in full screen, and FULL SCREEN and QUIT are in the player's grave.
- **Command line:** what stands behind `--` is for the game: `Gravescraper -- --seed=1 "--cmd=god;floor 3"` (`option` in `arena.gd`), and `--host` or `--join=grave-…` to play with friends ([host](host.md)). Without a window, for example to try the line to a friend: `--headless` in front of `--`.
- **The workflow Check the game** (`check.yml`) does everything after a push to `main`, side by side, in five to seven minutes: **Suites** (all suites on 16 machines, [tests](tests.md)), **Apps** (builds the three apps, keeps the apps for a week, and starts the Windows app with `test/windows.ps1`: a crash or an `ERROR` in the log makes the run red, and the picture of the screen is an artifact, like the shaders that the app has prepared, for the next release ([speed](speed.md), Loading)), **Friends** (real apps on Windows and Linux host and join each other), and **Result**, the page that sums up the run. The same runs for the release pull request ([releases](releases.md)) and for `scripts/try.sh`.
- **With a Mac**, before a release and by hand: **Friends on all systems** (`friends.yml`, [host](host.md)).
- **Godot in the workflows:** `.github/actions/godot` takes Godot out of the image of the `Dockerfile` and keeps Godot in GitHub's cache until the `Dockerfile` changes. Then Godot runs without Docker (`GODOT=` in `build.sh`, `test.sh` and `upload.sh`), which is faster. All workflows use the action.
- **Without Direct3D 12, Vulkan or Metal the game doesn't start** (`fallback_to_opengl3=false`), and the engine's own message says that the driver is too old. Before, the engine quietly drew with OpenGL, and landed blood, reflections and soft flashes can't work there. Between Direct3D 12 and Vulkan the engine still changes over alone. Seen on Linux and Windows without a driver (2026-12-29): the message comes, and then the end.
- **The mixer runs at 48,000 Hz** (`driver/mix_rate`). At 24,000, as with Bluetooth headphones on a call, a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player starts again.
- **What a push starts:** **Check the game** and **Release the game**. A push that changes only notes and other `.md` files starts only **Release the game** (`paths-ignore`).
- **The icon** (`game/icon.png`) is drawn by `node test/icon.mjs`: a headstone that is a skyscraper, with two lit windows for eyes, in blocks. Change the picture there, never in the file. `config/icon` in `project.godot` is all the apps need: Godot makes the Mac's and the Windows icon from the picture. On a Mac the picture must keep the empty rim and the round corners, or the icon is bigger than all the others in the Dock.
