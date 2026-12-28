---
paths:
  - "server/**"
  - "build.sh"
  - "Dockerfile"
  - ".github/workflows/build.yml"
  - ".github/actions/**"
---

# The apps, the workflow that builds the apps, and the server where friends meet

- **The apps:** `./build.sh` exports the Mac app in Docker into `build/` of the same worktree, in some 8 seconds, and `FOR="Mac Windows Linux" ./build.sh` all three. The Mac app is signed by Godot without a certificate (`codesign=1`), which is enough inside `~/neldevsrc`, and not enough for a friend's Mac or Steam. The game starts in full screen, and FULL SCREEN and QUIT are in the player's grave.
- **Command line:** what stands behind `--` is for the game: `Gravescraper -- --seed=1 --room=abcdefghjk "--cmd=god;floor 3"` (`option` in `arena.gd`). Without a window, for example to try the line to a friend: `--headless` in front of `--`.
- **The workflow Build the game** builds the newest `main` on one Linux machine, keeps the three apps as artifacts for a week, and starts the Windows app on a Windows machine: a crash or an `ERROR` in the log makes the run red, and the picture of the screen is an artifact too. The same runs for the release pull request ([releases](releases.md)).
- **Godot in the workflows:** `.github/actions/godot` takes Godot out of the image of the `Dockerfile` and keeps Godot in GitHub's cache until the `Dockerfile` changes. Then Godot runs without Docker (`GODOT=` in `build.sh`, `test.sh` and `upload.sh`), which is faster. All three workflows use the action.
- **The server** (the folder was called `web` until 2026-12-27, but has nothing to do with a browser version) is one Cloudflare Worker (`server/wrangler.jsonc`) at `emerconn.com/gravescraper`: the room where friends meet (`server/worker.js`), the room and the page for the phone of a friend who is the tower (`server/tower.js`, `server/tower.html`), and nothing else. The browser version is gone since 2026-12-27 (the user), and the old address leads to the game's page on GitHub.
  - Nothing publishes the server automatically, so a change in `server/` does nothing until the server is published. Try the server here first: `npx wrangler@4.177.0 dev -c server/wrangler.jsonc`. To publish, put a workflow on a branch that runs `npx -y wrangler@4.177.0 deploy -c server/wrangler.jsonc` with the two `CLOUDFLARE_` secrets of the repo, and delete the branch and the run afterwards, because the user wants no more workflows than there are. A new version waits up to a day for games that are going on.
- The server only lets the game and the phone's page in, so the game says `Origin: https://emerconn.com` (`from_page` in `net.gd`).
- A room is a Durable Object, on the free plan: 100,000 requests a day, where 20 messages count as one, so about 7 hours a day of four people playing. Beyond that the room stops until the next day and costs nothing. The game goes on alone when the room is gone.
- The tower's room (`server/tower.js`) counts towards the same limit: a phone gets four pictures a second and sends only what a finger does, so an hour of the tower's room is some 750 requests. Any person with the code can be the hand, one at a time, and the game proves to be the game with the secret the code is made from. The code is behind the `#` of the address, so no server is ever told the code with the page, and hanging up makes the code worthless.
- **The mixer runs at 48,000 Hz** (`driver/mix_rate`). At 24,000, as with Bluetooth headphones on a call, a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player starts again.

- **For friends who test the game:** `./upload.sh itch` in the main checkout puts all three apps on `emerconn.itch.io/gravescraper` (since 2026-12-27; [stores](stores.md)) with itch.io's own tool, butler, which the script fetches into `build/butler/`. The page is restricted: only a person with a key sees the page, and the user makes the keys (Edit game, Distribute, Download keys). Players only play together with the same `PROTOCOL` (`net.gd`), so after a change to a message friends need a new upload. On a Mac friends start the game through the itch.io app, or the Mac calls the game damaged.
- **The icon** (`game/icon.png`) is drawn by `node test/icon.mjs`: a headstone that is a skyscraper, with two lit windows for eyes, in blocks. Change the picture there, never in the file. `config/icon` in `project.godot` is all the apps need: Godot makes the Mac's and the Windows icon from the picture. On a Mac the picture must keep the empty rim and the round corners, or the icon is bigger than all the others in the Dock.

## Files

| File | What the file does |
|---|---|
| `server/worker.js` | The room where people who play together meet. |
