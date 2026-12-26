---
paths:
  - "test/**"
  - "test.sh"
  - ".github/workflows/test.yml"
---

# The tests: what each suite does, and how to run many

How to run them is in [AGENTS.md](../AGENTS.md). This is what each of them does.

- **Suites are deaf** (`_init` in `test_fps.gd`): making the sounds was two thirds of what each cost, so in a suite every sound is a second of silence, which the game plays, stops and counts as ever. `HEARS` lists those that make real ones, and whatever isn't called `test_…gd` (Codex's `check_sounds.gd`) always does.
- `test.sh` runs these at once: `test/test_coop.gd` as `climb`, `fight`, `join`, `down`, `kinds`, `wings`, `faces`, `bang`, `hoisted` (the crane), `tides`, `called` (the bell, and who waits over the stairs), `shows` (everything one does, the other sees), `grip` (one of them in somebody's fist), `hangs` (a friend's hand at the edge), `bells` (one rings, everybody runs), `late` (a friend comes in the middle of that), `brings` (one warhead, one axe and one wonder weapon for both), `haunted` (somebody is the tower), `owed` (those you threw off come back for both), `reach` (an arm in the mystery box, and a friend who pulls it out), `over` (pushed off the roof by a friend, and the same cars blink for both), `leftovers` (what crawls, and what climbs out), `heirs` (whoever comes late and is left alone with it), `fallen` (somebody joins you on the floor you fell to), `amid`, `amid2` (somebody joins in the middle of a tide, a bell, a goal, a dropped corner and so on, and has all of it), `lifts` (a friend in your gravity gun) and `alone` (two or three games of their own that play together through a slow room, and compare what they see), `test/test_fps.gd` as `rules`, `inside` (ceilings, windows, doors), `rig` (also that nothing flies through a walkway), `goals`, `hoist` (the floor that leans), `edge` (dodging at the last moment, pushing them over the edge, and what they fall on), `debt` (those you threw off, and leaning out), `high` (everybody can still be killed on floor 102), `guns` (every gun at every level, shops, zombies, the boss), `fits` (attachments), `test/test_flight.gd` as `flight` (being the thing that's thrown), `test/test_edge.gd` as `ledge` (going over it, hanging there and all that can come between), `test/test_last.gd` as `dying` (dragged, falling, one floor down and up again), `fliers`, `bow`, `kaboom`, `mech` (the iron coffin), `test/test_bulk.gd` as `bulk` (nobody walks through anybody, and nobody is ever shut in), `test/test_fps.gd` as `bot` (clears and climbs three floors) and `floors` (2,400 generated floors), `test/test_hand.gd` as `hand` (every pair of things that can have hold of you, every gun in one hand, holding one by its throat), `test/test_arm.gd` as `arm` (shooting one off, nailing it on, what it does until it breaks), `test/test_carriers.gd` as `carry` (those who wear what you want), `test/test_box.gd` as `box` (the mystery box: what's in there, what bites, and whatever interrupts it), `test/test_mason.gd` as `pieces` (floors built bit by bit), `past` (floors that come back) and `dark` (the fight on one of those), `test/test_heap.gd` as `rest` (what you shoot off crawls), `heap` and `fights` (what climbs out of the grave, against every gun and on real floors), `test/test_rush.gd` as `rush` (tides and the last one), `turns` (one big thing at a time, what it pays, and the crane's tides) and `bell` (the bell, and who waits over the stairs), `test/test_start.gd` as `starts` (the first floors for somebody new: what comes when, the gun, the first heap, getting loose), `test/test_tower.gd` as `tower` (a phone plays against you), `test/test_quality.gd` as `quality` (computers that are made up, weak and strong, and what each gets to draw), `test/test_threads.gd` as `threads` (what other threads do meanwhile), `test/test_chaos.gd` as `chaos` (a bot and the console do everything at once for three minutes, and after each you still have to be able to walk, look, shoot, finish the floor and climb on) and `seams` (what that has found so far), `test/test_signs.gd` as `signs` (nothing that's written lies on anything else), `test/test_waydown.gd` as `ring` (the bell), `down1` to `down3` (somebody runs down from floors 5, 10 and 25), `real` (rung for real in ten towers, with coffins and machines all around), `trouble` (all that can come between) and `again` (through floors you've been on), plus `test/test_web.mjs` (menu and hard refresh in headless Chrome).
- **A test that crashes with "The caller thread can't call `propagate_notification`" and signal 11** (`godot+0x3d49...` in its lines) isn't yours: Godot's mixer reads where a sound goes to while that's freed two frames later, and in a test two frames can be over in a millisecond. Twice in 2,000 minutes, and never seen in a browser.
- **On a busy machine the game is slower than the clock**, because a frame counts for 133 ms at most. What rots or burns out in the game does it later than a `wait` thinks, so don't count what lies about before and after something: look for the one you mean.
- **Pictures that can be compared** (`still` in `film.mjs`): every frame is a sixtieth of a second, every step has dice of its own, clock, shaders and count of steps begin at the same place (`again`), nothing runs on other threads and no sounds are made, because those throw the same dice. Each moment has a browser of its own, so it never depends on the one before it. Two runs of the same version give the same pixels, on a busy computer too: tried with all eleven. So everything that's different comes from the change, but one more die thrown in a fight already moves a zombie a little. Before that, a quarter of the picture was different in every run. What broke it, until it was found: a browser asks for frames more often than the screen shows them, so the clock may only go on with the game's steps, and taking a picture takes longer one time than another, so nothing may count while it does.
- `put` in `film.mjs` used to send one in four over the edge or in by a window, so numbers from `spikes.gd` from before 2026-12-26 can't be compared with later ones.

- `node test/check_sounds.mjs --fight=dragged` records the player being dragged to the edge. `--fight=boot` kicks the first one in the face. `--fight=window` brakes into the room below and checks both loops stop and hearing comes back. `--fight=plummet` misses every window.
- **Shooting at somebody on the wall while you lean out:** `aim` turns you round to the wall, and that takes you back in. Stand right over him and look a little past straight down, as `debts` does. And a body that goes over the edge takes along whoever hangs there, so kill somebody far from them.

- `--fight=pursuit` waits for the tower to bury you and checks the speed and end of its rumble. `--fight=escape` records the bot running from floor 5 to the grave.

- `--fight=blood` follows three sprays to the ground and checks walls and small drops stay quiet.

- `--fight=shock` records a generator catching seven of them, through the release.

- `--fight=pillow` compares the SMG with and without Dead Man's Pillow. It checks the shot ends before the next, even at level II, and a friend's shot stays dry.

- `--fight=brass` listens for the four sizes at first contact and checks the one thrown off the roof stays quiet.

- `--fight=storm --headphones` plays thunder close to the left, far to the right, across the sky and finally on the roof.

## Files

| File | What it does |
|---|---|
| `test/test_chaos.gd` | Everything at once, by seed: `-- chaos 7 5` plays seed 7 for five minutes, `-- pairs 0 4` puts everything in `holds.gd` in the middle of everything else. After a big change run some dozens of seeds: that's where what several people built the same night breaks. |
| `test/film.mjs` | Always at quality 3, or `QUALITY=1`. Stages a moment and photographs it on the real graphics chip. |
| `test/moments.gd` | Nine moments, the same in every run to the last pixel, and what four of them cost. `AT=<commit>` films the game as it was then. |
| `test/compare.mjs` | Two folders of those side by side in one picture, with how much each has changed and the numbers of both. |
| `test/tower.mjs` | The game in one browser and the tower's page in another, at the size of a phone, which reads the code off a picture of your headstone. Both photographed: `reference/tower.png`. |
| `test/duo.mjs` | Two browsers play the build together in a real room, photographed from both sides (`reference/duo.png`). |
| `test/match_sounds.mjs`, `test/check_sounds.mjs`, `test/hear.mjs` | Match sounds to real recordings, check what the game makes, and check you can hear it in play. |
