---
paths:
  - "web/**"
  - "build.sh"
  - "Dockerfile"
  - ".github/workflows/build.yml"
---

# The apps, the workflow that builds the apps, and the server where friends meet

- **The apps:** `./build.sh` exports the Mac app in Docker into `build/` of the same worktree, in some 8 seconds, and `FOR="Mac Windows Linux" ./build.sh` all three. The Mac app is signed by Godot without a certificate (`codesign=1`), which is enough inside `~/neldevsrc`, and not enough for a friend's Mac or Steam. The game starts in full screen, and FULL SCREEN and QUIT are in the player's grave.
- **Command line:** what stands behind `--` is for the game: `Gravescraper -- --seed=1 --room=abcdefghjk "--cmd=god;floor 3"` (`option` in `arena.gd`). Without a window, for example to try the line to a friend: `--headless` in front of `--`.
- **The workflow Build the game** builds the newest `main` on one Linux machine, keeps the three apps as artifacts for a week, and starts the Windows app on a Windows machine: a crash or an `ERROR` in the log makes the run red, and the picture of the screen is an artifact too.
- **The server** is one Cloudflare Worker (`web/wrangler.jsonc`) at `emerconn.com/gravescraper`. The server is where friends meet (`web/worker.js`) and where the phone of a friend who is the tower gets the page (`web/tower.html`, `web/tower.js`). **Nobody deploys** (the user, 2026-12-27): the server and the last browser version stay online exactly as published on that day, until the user removes the browser version. So a change in `web/` does nothing yet. Before the first new deploy, `assets` in `wrangler.jsonc` needs another folder than `build/`, or the apps would be uploaded.
- The server only lets the game's own page in, so the native game says `Origin: https://emerconn.com` (`from_page` in `net.gd`).
- A room is a Durable Object, on the free plan: 100,000 requests a day, where 20 messages count as one, so about 7 hours a day of four people playing. Beyond that the room stops until the next day and costs nothing. The game goes on alone when the room is gone.
- The tower's room (`web/tower.js`) counts towards the same limit: a phone gets four pictures a second and sends only what a finger does, so an hour of the tower's room is some 750 requests. Any person with the code can be the hand, one at a time, and the game proves to be the game with the secret the code is made from. The code is behind the `#` of the address, so no server is ever told the code with the page, and hanging up makes the code worthless.
- **The mixer runs at 48,000 Hz** (`driver/mix_rate`). At 24,000, as with Bluetooth headphones on a call, a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player starts again.

## Files

| File | What the file does |
|---|---|
| `web/worker.js` | The room where people who play together meet. The part about `index.wasm` is for the old browser version. |
