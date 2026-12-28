---
paths:
  - "store/**"
  - "upload.sh"
---

# Stores: where the game is sold or given away, and every picture and text the stores want

The user (2026-12-27): the game goes to every popular PC store in the end, Steam, Epic, Microsoft and so on, to earn money. For now only itch.io, for friends who test.

- **The folder** `store/`: `shared/` is for every store (logo, screenshots, the source pictures of the covers), and each store has a folder with the store's pictures, texts and an `upload.sh`. `store/.gdignore` keeps all of that out of the game.
- **Pictures are drawn, not painted**: `node store/make.mjs` draws every picture of every store, `node store/make.mjs itch` only one store's. The list at the end of `make.mjs` has the size of each picture. For a new store add a block there. Change a picture in `make.mjs` or `draw.mjs`, never the file.
  - The logo is the game's own lettering (`letters.gd`), bone on red on ink, with blood from the top down in blocks as on the app's icon. Two lines (GRAVE, SCRAPER) where there's height, one line where there's width. No other font for the name of the game, anywhere.
  - `city` in `make.mjs` is the skyline of the icon, for backgrounds.
  - Covers are a key picture (`shared/source`), darker behind the name.
- **Taking the source pictures and the screenshots**: always with the window, on the graphics chip (`WINDOW=1`; the user, 2026-12-27: "always do that for store"). Say so first, because the game pops up on the user's screen for one or two minutes. `store/shots.gd` has the key pictures (no display, no hands, and a separate camera), and the screenshots are moments 2 to 7 of `test/moments.gd`, as the player sees the game:
  `WINDOW=1 RUNS=0 ONLY=2,3,4,5,6,7 SIZE=1920x1080x1 OUT=<folder> node test/film.mjs test/moments.gd`, then `sips -s format jpeg -s formatOptions 92` for each into `shared/screenshots`. Look at every picture before the picture goes on a page. Take the pictures again after a big change of the look.
- **Uploading:** `./upload.sh itch` builds the three apps into `build/apps`, one folder each, puts the licences of Godot beside each app (passing on Godot means passing on the licences), and hands over to `store/itch/upload.sh`. The version is `config/version` in `project.godot` and the commit. An upload is a release to other people: only when the user asks. How versions and releases should work later: [#46](https://github.com/emerconn/gravescraper/issues/46).
- **itch.io**: what goes into which field is in `store/itch/settings.md`, the text in `store/itch/page.html`. itch.io has no way in for texts and pictures but the browser, so the user does that. A cover is 630x500 (at least 315x250), 3 to 5 screenshots are recommended, the page is 960 dots wide, and at most ten tags. Custom CSS only on request.
- **Steam** (Valve's pages of 2026-12-27): the capsules in `make.mjs` have Valve's sizes. Only the picture, the name and an official subtitle may be on a capsule, and nothing bloody (PG-13). At least five screenshots, 1920x1080, only of playing, and four of the screenshots fit for all ages, without gore: the four are still missing. A trailer is a must, and so is a hero picture of 3840x1240 without any text. $100 for each game, the store page has to be up for two weeks before the release, and three to five days for the check. The survey asks what AI has made in the game.
- **Microsoft Store**: an MSIX is signed by Microsoft, an EXE needs our own certificate. One screenshot at least, box art 1:1, poster 2:3 (older pages of Microsoft say 1080x1080 and 720x1080; look again before drawing). Microsoft keeps 12%.
- **Epic**: the pages can't be read without a browser. Sizes, fee and rules are not looked up yet.
- **Before the game costs money**:
  - Names from other games have to go: Pack-a-Punch, Insta-Kill, Max Ammo and others are known from Call of Duty's zombies. No store text and no store picture uses the names already.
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
| `upload.sh` | Builds and hands the apps to one store. |
