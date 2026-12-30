---
paths:
  - "store/**"
  - "scripts/upload.sh"
---

# Stores: where the game is sold or given away, and every picture and text the stores want

The user (2026-12-27): the game goes to every popular PC store in the end, Steam, Epic, Microsoft and so on, to earn money. For now only itch.io, for friends who test.

- **The folder** `store/`: `shared/` is for every store (logo, screenshots, the source pictures of the covers), and each store has a folder with the store's pictures, texts and an `upload.sh`. `store/.gdignore` keeps all of that out of the game.
- **Pictures are drawn, not painted**: `node store/make.mjs` draws every picture of every store, `node store/make.mjs itch` only one store's. The list at the end of `make.mjs` has the size of each picture. For a new store add a block there. Change a picture in `make.mjs` or `draw.mjs`, never the file.
  - The logo is the game's own lettering (`letters.gd`), bone on red on ink, with blood from the top down in blocks as on the app's icon. Two lines (GRAVE, SCRAPER) where there's height, one line where there's width. No other font for the name of the game, anywhere.
  - `city` in `make.mjs` is the skyline of the icon, for backgrounds.
  - Covers are a key picture (`shared/source`), darker behind the name. `blood: false` draws the zombies and the name without blood (`dry`), as Epic wants (`store/epic/settings.md`).
- **Taking the source pictures and the screenshots**: always with the window, on the graphics chip (`WINDOW=1`; the user, 2026-12-27: "always do that for store"). Say so first, because the game pops up on the user's screen for one or two minutes. `store/shots.gd` has the key pictures (no display, no hands, and a separate camera), and the screenshots are moments 2 to 7 of `test/moments.gd`, as the player sees the game:
  `WINDOW=1 RUNS=0 ONLY=2,3,4,5,6,7 SIZE=1920x1080x1 OUT=<folder> node test/film.mjs test/moments.gd` (half a minute, and with `store/shots.gd` the mild screenshots for Epic), then `sips -s format jpeg -s formatOptions 92` for each into `shared/screenshots`. Look at every picture before the picture goes on a page. Take the pictures again after a big change of the look.
- **Uploading:** `scripts/upload.sh itch` builds the three apps into `build/apps`, one folder each, puts the licences of Godot beside each app (passing on Godot means passing on the licences), and hands over to `store/itch/upload.sh`. The version is `config/version` in `project.godot` and the commit. An upload is a release to other people: only when the user asks. `DRY=--dry-run` builds everything and only lists what would go up. `scripts/upload.sh all` goes through every store, and a release does that by the workflow ([releases](releases.md)), on Linux: there `GODOT=` stands for Docker, and the Mac app comes straight out of Godot's zip, still signed whole.
- **How a new store joins the releases:** a folder `store/<name>` with an `upload.sh`, and nothing else has to know the store. The script gets `build/apps/mac`, `windows` and `linux`, the version in `$version` and `--dry-run` in `$DRY`, stops at the first error, and must run on the Mac and on GitHub's Linux on Intel (`uname -sm`), with a tool of a fixed version and a checksum for each. What the store wants as a key becomes a secret of the repository, and gets a line under `env` in `release.yml`, beside `BUTLER_API_KEY`. Without that secret the release goes red for the new store and still reaches the others, so make the secret first.
- **Friends who test the game** get the game from `emerconn.itch.io/gravescraper`. The page is restricted: only a person with a key sees the page, and the user makes the keys (Edit game, Distribute, Download keys). Only the same version plays together, so the user plays the uploaded version with friends, not the newest build. On a Mac friends start the game through the itch.io app, or the Mac calls the game damaged.
- **itch.io's own tool**, butler, is fetched into `build/butler/` by `store/itch/upload.sh`, with a fixed version and checksums.
- **itch.io**: what goes into which field is in `store/itch/settings.md`, the text in `store/itch/page.html`. itch.io has no way in for texts and pictures but the browser, so the user does that. A cover is 630x500 (at least 315x250), 3 to 5 screenshots are recommended, the page is 960 dots wide, and at most ten tags. Custom CSS only on request.
- **Steam** (Valve's pages of 2026-12-27): the capsules in `make.mjs` have Valve's sizes. Only the picture, the name and an official subtitle may be on a capsule, and nothing bloody (PG-13). At least five screenshots, 1920x1080, only of playing, and four of the screenshots fit for all ages, without gore: the four are still missing. A trailer is a must, and so is a hero picture of 3840x1240 without any text. $100 for each game, the store page has to be up for two weeks before the release, and three to five days for the check. The survey asks what AI has made in the game.
- **Microsoft Store**: an MSIX is signed by Microsoft, an EXE needs our own certificate. One screenshot at least, box art 1:1, poster 2:3 (older pages of Microsoft say 1080x1080 and 720x1080; look again before drawing). Microsoft keeps 12%.
- **Epic**: Epic takes nothing from the first $1M a year of each game, then 12%. **No Epic First Run** (the user, 2026-12-30): that program wants half a year without Steam and itch.io.
- **Epic and friends:** Epic wants online play between all PC stores by default, by any method (Epic's page "Cross-Platform Multiplayer Guidelines", 2026-12-30). The code does that already. But every store needs the same way to invite: Steam invites on Steam and only codes on Epic would break the rule. Epic also wants a build four weeks before the launch, and achievements as soon as another store has five or more. Epic's pages need a browser, or the text out of the page's script.
- **Epic's upload:** `store/epic/upload.sh` sends the Windows and the Mac app (Epic's store has no Linux) with Epic's BuildPatchTool, whose Linux version needs an Intel machine. The keys and the clicks after each upload are in `store/epic/settings.md`: an upload alone reaches no player.
- **Before the game costs money**:
  - Names from other games are gone (the user, 2026-12-30): the machine that makes a gun better is the BLACK FORGE, and full ammunition is FRESH LEAD. A pickup that kills with one hit isn't in the game any more; the name would be ONE TOUCH. The code still says `pap` and `press`.
  - The apps have to be signed: Apple's certificate for the Mac, one for Windows. Until then the Mac calls a download damaged, and Windows warns.
  - Every store asks about AI. The honest answer: AI assistants wrote the code, and the code draws every picture and makes every sound.

## Files

| File | What the file does |
|---|---|
| `store/make.mjs` | Every picture of every store, with the sizes. |
| `store/draw.mjs` | Reads, cuts, lays over and writes pictures, and draws the logo. |
| `store/shots.gd` | The scenes of the cover pictures, for `test/film.mjs`. |
| `store/letters.gd`, `store/licences.gd` | Print how the letters are cut, and Godot's licences. |
| `store/itch/` | The page on itch.io: pictures, text, what goes into which field, and the upload. |
| `store/epic/` | The Epic Games Store: the keys, the clicks after an upload, the answers to Epic's questions, and the upload. |
| `scripts/upload.sh` | Builds and hands the apps to one store, or to all. |
