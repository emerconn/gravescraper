---
paths:
  - "game/speakers.gd"
  - "game/shredder.gd"
  - "game/railway.gd"
  - "game/tipper.gd"
---

# Objectives in the city: the nightclub, the offices, the night train, the floor on the crane

The user, 2026-12-31: every type of floor has an objective that only fits there and feels real, and "i want objectives to be required to move on to the next floor, every floor". The user approved each of the four ideas. The measure is real and immersive: big, physical, readable at a glance. The frame (`job.gd`) is in [jobs](jobs.md), and `test_jobs.gd` has one suite for each script, with the name of the script.

## Files

| File | What the file does |
|---|---|
| `game/speakers.gd` | KILL THE MUSIC, the nightclub: six stacks of speakers play, and the enemies dance and hurry until the last stack is dead. |
| `game/shredder.gd` | NO PAPER LEAVES THIS FLOOR, the offices: four boxes of files, a big shredder, and phones that ring. |
| `game/railway.gd` | THE TRAIN IS HUNGRY, the night train: a lever calls the train, a horn calls the enemies onto the rails. |
| `game/tipper.gd` | TOO MANY ON BOARD, the hoist: a winch lets a corner down, and the enemies slide off. |

## For all four

- **What a shot, a blow or a blast meets** comes to `shot` and `shock` in `job.gd`, from `wears_down` and `shakes` in `arena.gd`: only what this player aims or strikes, never what a friend did. The scythe calls `shock` as well (`reap` in `blows.gd`).
- **A noise that enemies run to** is `lures` in `job.gd`, twice a second and on every machine, because every machine moves other enemies. The enemies forget the noise a second later, or the floor would wait for good. While an enemy runs to a noise the enemy attacks nobody, so no noise may be free and endless.
- **The player matters more than a noise** (`minds` in `enemy.gd`; the user, 2026-12-31, walked right beside enemies on the way to a phone and was ignored): an enemy drops every noise with the player closer than `BESIDE`, and for the phones and the shredder also with the player in sight within `WARY`. Wounded enemies don't care about phones at all. The horn and a thrown bell only know `BESIDE`, because the player makes that noise to get rid of enemies.
- **A bell that hung still sent every enemy back** who was on the way to another noise (`mob` in `bell.gd`), also to a bell that the player threw. Since 2026-12-31 `mob` only cares for enemies whose goal is the bell.
- **The show after the end** is in `after`, and `tells("show", ...)` with `hears` is the only way to friends once the objective is done. `longest` says how long the next floor waits for the show.
- **More enemies** come with `more` when nobody is left, and with `brings` for a show. The late enemies pay nothing.

## The nightclub

- **Each stack plays one part** (`plays`): drum, clap, bass, cymbal, melody, second drum. All cones pump to the same clock, so the club still beats when only the melody is left. There is no music in the game yet, and all parts are borrowed sounds.
- **A hit goes to the nearest cone that still plays** (`tears`), so nobody has to aim at a small cone. What friends and the player do in four steps goes out as one message (`owed`).
- **The end**: 1.5 seconds dark and silent, the enemies stand there lost, then the light comes back and the mirror balls fall. In the dark nobody saw the balls: a ball that falls throws the squares of light only with power ([disco](disco.md)).
- **The cones move all the time** and throw no shadow, and the lamps of the stacks are `bare`.

- **What the stacks cost** (2026-12-31, 1728x1080x2, eight walkers, a busy computer): 164 frames a second instead of 169, 0.1 ms of drawing. The shredder with a phone that rings: 213 instead of 218. The eight tubes around a cone are one mesh, because 192 separate tubes made more frames late.

## The offices

- **A box of files is a thing to throw** (`files` in `loose.gd`, [loose](loose.md)): the box lies under the left arm, the gun goes on shooting, V throws the box, and friends can catch the box. At the shredder F belongs to the machine (`wants` in `job.gd`, asked by `lug.gd`), and elsewhere F puts the box down.
- **No box can get lost** (`finds_lost`): the leader's machine counts boxes on the floor and in hands. A box that fell off the tower stands on the shelf again after three seconds.
- **The phone nearest to the next box rings** (`calls`), never close to a player, for `RINGS` seconds, and calls only every other enemy within `NEAR` metres. A phone that rang until the player picked up kept the whole floor away from the player ("this floor is way too easy"). A phone that the player shoots never rings again.
- **The machine stands in the middle of all places** and the boxes the furthest away, so each way is long.
- **The end**: the machine runs wild for six seconds at most and calls every enemy. The first enemy within reach goes into the rollers, and then the machine blows up. Any body that the player throws into the funnel earlier is torn up, too (`tears_up`).

## The night train

- **The count is `taken` of the train** ([train](train.md)), so a friend's enemies count as well. An enemy who walks into the side of the train doesn't count.
- **The lever starts the clock at the red lamps** (`EARLY`), not at the first light half a kilometre away: with 14 seconds the player thought that nothing had happened. Trains that come unasked count, too, but rest for 22 seconds or more on this floor (`UNASKED`): with the 3 to 15 seconds of `train.gd` the next train was often there before the lever moved again.
- **The horn has air for seven seconds**, and the enemies spread over ten metres of rails (`ALONG`). The best moment is some five seconds before the train.
- **The last train burns** and comes alone, with the horn stuck and a crowd out of the graves.

## The hoist

- **The winch does what a broken chain does** (`drops` in `crane.gd`), with the chain whole, so the player can do so again and again. Only two chains can break, and that was not enough for ten enemies. The corner that the player looks at goes down.
- **The player holds on to the winch without another key** (`starts`), because the floor goes a second later. A player who already holds on there pulls the lever with F (`at_winch` in `lean.gd`).
- **Every enemy who goes over the edge alive counts** (`went_over`, from `goes_over` in `deaths.gd`): thrown, kicked, or with a chain that broke under the shots of the player.
- **The crane goes home as always** once the last drop is over: `floor_cleared` calls `home`.

## Sound

Borrowed until Codex makes real sounds ([issue 40](https://github.com/emerconn/gravescraper/issues/40)):

- Club: `muscle_beat`, `hop_clap`, `tape_hum`, `tap_sheet`, `hand_bell` and `valve_beat` are the music, `cord_snap`, `short_out` and `core_burst` a cone and a stack.
- Offices: `ding` is the phone, `friend_voice` the voice, `gears` and `mill_steel` the machine, `saw_flesh` and `gristle_pull` the enemy in the rollers.
- Train: `yard_horn` is the horn, `brake_seats` and `rail_gate` the lever, `turn_page` the board, `inferno` the burning train.
- Hoist: `brake_slip` and `winch_horn` are the winch.
