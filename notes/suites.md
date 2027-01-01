---
paths:
  - "test/suites.txt"
  - "test/groups.mjs"
---

# Which suite checks what

How to run suites, and how to write a new one, is in [tests](tests.md). A new suite gets a line here and a place in `test/suites.txt`.

`coop` means one of `test/test_coop_*.gd`: `test/coop.sh` looks for the function with the name of the suite.

| Suite | Script | What the suite checks |
|---|---|---|
| `notes`, `unused` | `check_notes.mjs`, `check_words.mjs`, `unused.sh` | Notes, pronouns, commit words. No name or line in the game that nobody needs |
| `rules` | `test_rules.gd` | The basic rules, and the edge |
| `inside`, `high`, `floors`, `vaults` | `test_rooms.gd`, `high` in `test_rules.gd` | Ceilings, windows, doors, getting up. Floor 102. 2,400 generated floors |
| `rig`, `rig2`, `railings`, `hoist` | `test_rig.gd`, `test_hoist.gd` | Rigs: nothing flies through walkways. Over railings. The floor that hangs from the crane and leans |
| `graves`, `skulls`, `nooses` | `test_jobs.gd` | Objectives of the graveyard, the catacombs and the gallows, done as a player does |
| `goals`, `wages` | `test_goals.gd` | The jobs on a floor, and the current. A job stops paying |
| `which`, `altars` | `test_jobs.gd` | Every floor has an objective, and each objective from the first step to the next floor |
| `roots`, `flytrap`, `drawers` | `test_jobs.gd` | The objectives of gardens, greenhouse and morgue, done as a player does each objective |
| `scaffold`, `boilers`, `flarestack` | `test_jobs.gd` | The objectives of building site, boiler house and refinery, played to the end on two floors each |
| `speakers`, `shredder`, `railway`, `tipper` | `test_jobs.gd` | The objectives of the nightclub, the offices, the night train and the hoist, each done as a player would, on two towers |
| `edge`, `debt` | `test_over.gd`, `test_debt.gd` | Late dodges, enemies over the edge. Enemies who climb back, leaning out |
| `guns`, `aims`, `fits`, `bow`, `rope`, `glutton`, `bones` | `test_guns.gd`, `test_fits.gd`, `test_rope.gd`, `test_glutton.gd`, `test_bones.gd` | Every gun at every level. Blades, sights, shots. Attachments. The bow. The hungry gun, the bone gun |
| `gore`, `wares`, `noises` | `test_gore.gd`, `test_wares.gd` | Wounds, pickups, stairs, fire, spitters. Reloads, blows, upgrades, console, boss. Every sound, really made |
| `fliers`, `drones`, `mech` | `test_fliers.gd`, `test_mech.gd` | Crows, floaters. Gargoyles, drones, Apache. The iron coffin |
| `kaboom`, `topple` | `test_kaboom.gd` | KABOOM, topple |
| `giant`, `palm` | `test_colossus.gd` | The giant's visits, and the hand |
| `tailor` | `test_tailor.gd` | THE TAILOR, and a tiny player |
| `freefall` to `freefall5` | `test_freefall.gd` | Free fall |
| `worm`, `throat`, `burst`, `meal`, `mistakes`, `robot` | `test_worm*.gd` | Worm |
| `bowels`, `mouths` | `test_bowels.gd`, `coop` | The floor made of flesh: mouths, wounds that close, the heart, alone and with a friend |
| `rift`, `apart` | `test_rift.gd`, `coop` | The floor that splits in two: the strip, the jump, shots and enemies across, the end, alone and with a friend |
| `bot` | `test_rules.gd` | A bot clears and climbs three floors |
| `ledge`, `ledge2`, `hook`, `overboard` | `test_edge.gd`, `test_hook.gd`, `test_overboard.gd` | Edge. Hook. The coffin falls |
| `dying`, `dying2`, `flight` | `test_last.gd`, `test_flight.gd` | Dragged, falling, one floor down and up again. The player is thrown |
| `hand` to `hand3`, `arm`, `staff`, `ride`, `doll`, `sled`, `throws`, `hose`, `rot`, `glides` | `test_hand.gd`, `test_<suite>.gd`, `test_wings.gd`, `test_loose.gd` | Every pair of holds, one-handed guns, throats. Brute: arm, back. Sled. Things to throw. The fire hose |
| `bets`, `show` | `test_bets.gd`, `test_show.gd` | Bets. The studio with the dead audience |
| `box`, `carry`, `rodeo` | `test_box.gd`, `test_carriers.gd`, `test_rodeo.gd` | The mystery box. Zombies that wear what the player wants. The ride on the warhead |
| `graveyard` | `test_graveyard.gd` | The dead tree |
| `crowds` | `test_crowds.gd` | A crowd walks to a far player, and all arrive. `-- crowds narrow 1:2-9` measures narrow passages |
| `bulk`, `struggles` | `test_bulk.gd`, `test_muscles.gd` | No body walks through another. Muscles |
| `ram`, `hurler`, `climber`, `wheel` | `test_bosses.gd` | One boss each |
| `collector` | `test_afterlife.gd` | THE COLLECTOR |
| `soul` | `test_soul.gd` | The dead play on |
| `rest`, `heap`, `fights`, `hunts`, `hunts2` | `test_heap.gd` | What crawls. What climbs out of the grave, against every gun |
| `starts`, `arrives`, `title` | `test_start.gd`, `test_arrival.gd` | The first floors for a new player. The helicopter. The ropes of the title never end in the picture |
| `rush`, `lies`, `ends`, `turns`, `bell`, `buried` | `test_rush.gd` | Arms out of the earth turn where the arms leave the earth (`buried`). Tides and feints. The last zombie. One big event at a time. The bell, and who waits over the stairs |
| `pieces`, `past`, `dark` | `test_mason.gd` | Floors built bit by bit. Floors that come back. The fight on such a floor |
| `shaft`, `valves`, `job`, `skipped`, `headroom` | `test_derrick.gd` | BLOW THE RIG. No floor reaches the next floor |
| `bridge`, `bridge2`, `bridge3`, `crossing` | `test_bridge.gd` | The fallen skyscraper |
| `slab` to `slab7`, `train`, `lift`, `lift2` | `test_slab.gd`, `test_train.gd`, `test_lift.gd` | The next floor crushes the crowd. The night train. The lift, falling off, and every other way out |
| `clings`, `stands`, `balls` | `test_clings.gd` | No scenery floats (`-- together`). Walls break, and nothing hangs in the air. Mirror balls |
| `holes`, `doorways`, `upstairs`, `dashes`, `blaze`, `horde` | `test_holes.gd`, `test_blaze.gd`, `test_horde.gd` | Walls, doors and windows break. Fire spreads. Thousands on the wall |
| `flush` | `test_flush.gd` | No two faces lie in the same place, in any theme |
| `ring`, `down1` to `down3`, `real`, `trouble`, `again` | `test_waydown.gd` | The boss's bell. A bot runs down. Ten real towers. What can come between. Known floors |
| `tower` | `test_tower.gd` | A phone plays against the player |
| `signs`, `threads`, `lost` | `test_signs.gd`, `test_threads.gd`, `test_lost.gd` | No text lies on anything, and blood on the eyes is no bar. Work on other threads. No enemy gets lost |
| `trials` to `trials3`, `lessons` to `lessons3`, `school` | `test_trials.gd`, `test_lessons.gd` | Every thing to try and every lesson starts |
| `report`, `settings` | `test_report.gd`, `test_settings.gd` | The report a friend saves. Settings and menu pages |
| `chaos`, `seams`, `snarl` | `test_chaos.gd` | A bot and the console do everything. `snarl`: ropes |
| `climb`, `fight`, `join`, `down`, `stalls` | `coop` | Two climb together. Three fight. A friend joins. A friend goes down |
| `kinds`, `wings`, `faces`, `chiefs`, `tinies` | `coop` | Special enemies, fliers, parasites and bosses, the same for both |
| `shows`, `walls`, `bang` | `coop` | What one player does or breaks, the friend sees |
| `storm`, `amid3`, `amid4` | `coop` | Three break everything. A friend joins amid lightning or worm |
| `hoisted`, `plunge`, `plunge2`, `crushed` to `crushed5`, `tides`, `called`, `bridges`, `giants`, `studio` | `coop` | Crane, falling floor, slab, tides, bell, bridge and giant, the same for all |
| `grip`, `reach`, `raised`, `lifts`, `rides`, `bombed`, `eaten`, `roped`, `loose`, `dolls`, `hands`, `winged` | `coop` | Fist, box, staff, doll, a hand gone bad, a friend in the air, on a brute, on the warhead, in the worm, on the sled. Things |
| `hangs`, `over`, `owed`, `fallen` | `coop` | A friend's hand at the edge. Pushed off by a friend. Enemies who come back for the right player. A friend one floor down |
| `brings`, `leftovers`, `heirs`, `haunted` | `coop` | One warhead, axe and wonder weapon for both. What crawls. A late friend alone with the heap. A player is the tower |
| `collects` | `coop` | THE COLLECTOR with a friend |
| `souls` | `coop` | The dead play on beside a friend |
| `bells`, `late`, `amid`, `amid2`, `unfound` | `coop` | The way down together. A friend who comes in the middle of an event. The last enemy on a friend's machine |
| `flown`, `gathers`, `parts`, `deserted`, `picks`, `restless`, `latecomer` | `coop` | Helicopter. The lobby |
| `alone`, `hosts` | `coop` | Games through a slow line see the same. Strangers, too many players, a host who leaves |
| `talks`, `hollers`, `overheard` | `coop` | [Voices](voices.md) |
| `routers`, `relay` | `routers.sh`, `test_relay.gd` | Routers, a [relay](relay.md) |
