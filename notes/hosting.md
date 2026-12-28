---
paths:
  - "scripts/build.sh"
  - "Dockerfile"
  - ".github/workflows/build.yml"
  - ".github/actions/**"
  - "test/icon.mjs"
---

# The apps, and the workflow that builds the apps

- **The apps:** `scripts/build.sh` exports the Mac app in Docker into `build/` of the same worktree, in some 8 seconds, and `FOR="Mac Windows Linux" scripts/build.sh` all three. The Mac app is signed by Godot without a certificate (`codesign=1`), which is enough inside `~/neldevsrc`, and not enough for a friend's Mac or Steam. The game starts in full screen, and FULL SCREEN and QUIT are in the player's grave.
- **Command line:** what stands behind `--` is for the game: `Gravescraper -- --seed=1 "--cmd=god;floor 3"` (`option` in `arena.gd`), and `--host` or `--join=grave-…` to play with friends ([host](host.md)). Without a window, for example to try the line to a friend: `--headless` in front of `--`.
- **The workflow Build the game** builds the newest `main` on one Linux machine, keeps the three apps as artifacts for a week, and starts the Windows app on a Windows machine: a crash or an `ERROR` in the log makes the run red, and the picture of the screen is an artifact too. The same runs for the release pull request ([releases](releases.md)).
- **The same workflow lets real apps play together:** Windows and Linux host and join each other. With a Mac, before a release and by hand: **Play together on every system** (`friends.yml`, [host](host.md)).
- **Godot in the workflows:** `.github/actions/godot` takes Godot out of the image of the `Dockerfile` and keeps Godot in GitHub's cache until the `Dockerfile` changes. Then Godot runs without Docker (`GODOT=` in `build.sh`, `test.sh` and `upload.sh`), which is faster. All three workflows use the action.
- **The mixer runs at 48,000 Hz** (`driver/mix_rate`). At 24,000, as with Bluetooth headphones on a call, a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player starts again.
- **What a push starts:** **Build the game**, **Run all tests** and **Release the game**. A push that changes only notes and other `.md` files starts only **Release the game** (`paths-ignore`).
- **The icon** (`game/icon.png`) is drawn by `node test/icon.mjs`: a headstone that is a skyscraper, with two lit windows for eyes, in blocks. Change the picture there, never in the file. `config/icon` in `project.godot` is all the apps need: Godot makes the Mac's and the Windows icon from the picture. On a Mac the picture must keep the empty rim and the round corners, or the icon is bigger than all the others in the Dock.
