---
paths:
  - "web/**"
  - ".github/workflows/publish.yml"
  - "test/test_web.mjs"
  - "test/film.mjs"
---

# Hosting, and the game in a browser

One Cloudflare Worker (`web/wrangler.jsonc`) serves `build/` at `emerconn.com/gravescraper`, and `.github/workflows/publish.yml` deploys the Worker. The rest of emerconn.com is a separate site. The API token and account ID are GitHub secrets.

- `web/_headers` sends the COOP/COEP headers threads need.
- The room is a Durable Object, on the free plan: 100,000 requests a day, where 20 messages count as one, so about 7 hours a day of four people playing. Beyond that the room stops until the next day and costs nothing. The game goes on alone when the room is gone.
- The tower's room (`web/tower.js`) counts towards the same limit: a phone gets four pictures a second and sends only what a finger does, so an hour of the tower's room is some 750 requests. Any person with the code can be the hand, one at a time, and the game proves to be the game with the secret the code is made from. The code is behind the `#` of the address, so no server is ever told the code with the page, and hanging up makes the code worthless.
- Cloudflare takes at most 25 MiB per file and `index.wasm` is 30, so only `index.wasm.br` is uploaded, and `web/worker.js` serves the file as `index.wasm`. The file is compressed in the `Dockerfile`, because compressing is slow and the file only changes with Godot's version.
- Browsers check every file for changes on each visit, so a new version shows up right away.
- Local play and the web test run the same Worker with `wrangler dev`. Wrangler's version is in `publish.yml`, `build.sh`, `wrangler.jsonc`, `test_web.mjs`, `film.mjs`, `.codex/rules/` and the docs; change all places together.
- There is no Playwright here, on purpose: the whole game is one `<canvas>`, so Playwright sees nothing, and playing by remote control is slow and unreliable. The scripts in `test/` start Chrome without Playwright.
- To look at a certain moment, or measure the frame rate, write a few lines of GDScript that stage the moment and run `node test/film.mjs scene.gd`. The file explains how. Look at `reference/film.png` after every visual change; tests don't see ugly.
- `test_web.mjs` shows how to click and press keys from outside. The game has loaded when `document.getElementById('status')` is gone, the game is paused until the first click, and Godot needs about 80 ms between mouse events to see each event.
- Chrome without `--use-angle=metal` (as in `test_web.mjs`) draws in software. Never judge the frame rate from that.
- **Bluetooth headphones on a call run at 24,000 Hz**, and without `driver/mix_rate.web` the whole game would mix at that rate. There a low-pass filter set to 20,000 Hz squeals and then everything is silent until the player reloads. Keep the rate fixed; the browser converts the sound.
- **Browsers don't give the mouse back on Esc**, only on a click or another key. See `_unhandled_input` in `arena.gd`.

## Files

| File | What the file does |
|---|---|
| `web/worker.js` | Serves the compressed `index.wasm`, see below, and is the room where people who play together meet. |
