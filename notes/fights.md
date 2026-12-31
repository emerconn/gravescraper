---
paths:
  - "game/rush.gd"
  - "game/stage.gd"
  - "game/danger.gd"
  - "game/astray.gd"
---

# The shape of a fight: tides, the dark, the last enemy, and how hard a fight is

A floor breathes: a few strays, a quiet with the lamps going out, a tide from the dark side, a lull, and again, each tide bigger than the one before. The user's biggest complaint was one zombie every second or so for ever, so keep the shape and the surprises: once players know a fight by heart, the quiet stops being frightening. The horde is in [horde](horde.md), and the bell and the enemies who wait upstairs are in [bell](bell.md).

## Files

| File | What the file does |
|---|---|
| `game/rush.gd` | The shape of a fight (`arena.rush`): strays, a breath, a tide, a lull, and the last enemy. Decides which enemy comes when and from where. |
| `game/stage.gd` | Which big moment has the turn (`arena.stage`): many big moments share a floor, and only one moment at a time. |
| `game/danger.gd` | What's close enough to matter and what the player can't see coming: sets the quiet and the sound of the tower. Only injury or exertion brings on a heartbeat or gasp. |
| `game/astray.gd` | Fetches the last two enemies when the player can't find the enemies, or lets the floor end without the last two. |

## The moods of a floor

- **`calm`**: 2 to 4 strays (`left_in` in `begin`).
- **`breath`**: all enemies stand still with heads up, the wind drops, the lamps on one side go out towards the player, and the city behind the lamps goes black from the horizon. Whole enemies hang at the edges, and hands come out of the graves, more hands than enemies will come.
- **Hands belong to whole arms** (`hooked`, `earth` in `rush.gd`; the user, 2026-12-29): an arm out of a grave goes on into the ground, with earth pushed up around the arm. A forearm alone stood on the grave, and the player saw where the arm began.
- **An arm in the earth turns where the arm leaves the earth** (`feels` in `rush.gd`; the user, 2026-12-31, issue 102): the arm used to turn around the elbow and slid sideways through the ground. Now the upper arm turns around `at` and slides up and down through `at`, the elbow bends just over the earth, and the hand feels about, grabs the edge, pulls, slips and grabs again. The clods lean with the arm.
- The clods in `feels` mark each slap on the rim and each slip into dirt. `--fight=grip_dirt,grave_fists` checks repeated grabs and the last retreat.
- **While an elbow is still under the earth the arm has to be straight** (`limp`), or the forearm comes out beside the hole.
- **The suite `buried`** measures the place where an arm crosses the ground: the arms before a tide, the grave of limbs, the gift, the bet, the buried friend in the lobby, and both hands of the common enemies who climb out (of a brute the first hand). Under 3 cm is good. Without a line there: the bloated (comes with the head first, and the arms are out after three steps), the hands under the slab, the dead in the lobby and the bosses. A new arm out of the earth needs a line there, and a picture: a gift arm upside down and a fist beside the wrist passed the measurement.
- **At an edge whole enemies hang, never arms alone** (`sends_up` in `rush.gd`; the user, 2026-12-31: "in case the user looks over the edge of the parapet the user should see full zombies"): the first enemies of the tide climb up the outside while the floor is quiet, hang there with the face just over the edge (`peeks`), and come over when the tide begins. The enemies are real and count, so the player can shoot the enemies and push the enemies off. After a feint the enemies slip off one by one (`slips`) and still come with the tide.
- **An arm bends at the wrist and the elbow** (`hooked`, `fist_or_arm` in `rush.gd`; the user, 2026-12-29: the arms "look like right angles"): the model of a hand has the forearm in one piece, so `fist_or_arm` cuts the model at the wrist.
- **`tide`**: all enemies from the dark side, `FAST` seconds apart, the furthest first, so that the whole tide is on the player at once.
- **`lull`**: `LULL` seconds, with one or two more enemies.
- **How many tides** (`begin`): two below floor 4, three below floor 10, four above, and more when very many enemies are to come. Each tide is bigger than the tide before (`GAINS`).
- **Lies from floor 4** (`plan`, `breath_of`): a breath lasts 2 to 5 seconds, and once a floor nothing follows (`feint`): the lamps come back, a zombie breathes out right behind the player, and seconds later all the lamps go at once. `LIES` is longer than the lamps stutter on the way back, or the lamps go out again before the light was steady, and nobody notices the lie.
- **Alike tides from floor 6** (`flavour`, `who`): all runners, all crawlers, or a brute with company.
- **Two sides from floor 10** (`pick_side`): the last tide may come from two sides.
- **`stream`**: on a floor with a goal only a few enemies at a time (`stream()`), and `surge` brings a tide for something the player did, which fills the few up and doesn't come on top.
- **No mood** (`""`): boss floors, floors the player has come back to (`elsewhere`), and most tests. While the enemies the player threw off arrive (`debt.phase`) everything here waits.
- **A floor that hangs from a crane** has tides as well, once the floor hangs out there. The enemies come down over a corner whose chain is the player's (`drops_there` in `crane.gd`): the floor leans at the corner, and then the player shoots the chain. The crane's floor has no bell.

## The rules here

- **The player who leads runs `lead`.** Friends' machines are told `breath`, `hands`, `tide`, `last`, `bell`, `dumb` and show each moment without the leader (`inhale`, `relent`, `slam`, `exhale`, `turn_last`, `rings`). So what the player sees belongs in the showing functions, and what decides anything in `lead`.
- **`state` in `rush.gd`** is what a friend is told who joins in the middle of a fight.
- **The clock** (`arena.timer`): says when the next enemy may come, `lets_in` says whether, and `next_in` how long after. Nothing moves on while the timer is over `STOPPED`, which is how tests and films stop the fight.
- **Never from behind without a warning:** `pick_side` takes a side in front of the player or beside the player where the player can see the enemies come, and `prove` throws out ways that lead around the player. The player walks on meanwhile, so `is_fair` asks again at the moment each enemy comes in, and `keep_up` finds new ways.
- **A new way in** is a line in `gather` (all ways in: graves, parapets, windows, ceiling, walkways, shafts), a line in `way_for` and what stirs there in `stir`.
- **Adding enemies in the middle:** `arena.wake` (the enemies come at once, whatever the mood), or raise `to_spawn` (the enemies come with the next tide).
- **A lamp in `held` belongs to the tide**, and no other code may touch the lamp.

## The dark

- **How dark** (`dusk`): eyes are bright, and the player's shots light up the enemies there. The small lights of a theme go down with the lamps (`candles` in `dressing.gd`), and `cuts` in `rush.gd` puts out the city. The floor never gets so dark that the player doesn't see a near enemy.
- **When a tide is over** (`storming`): when the enemies who came for the player are dead. An enemy in a tide goes straight for the player (`storms` in `enemy.gd`), also a spitter, but not a summoner or necromancer. Enemies who hang about don't keep the lamps out. Once no enemy is left to come, every enemy storms (`all_storm`).

## One big thing at a time

- **`stage.gd`** works out which big moment has the turn (`now`): a KABOOM, the enemies who climb back, the heap, the last enemy, the bell, a corner of the crane's floor going down, a breath, a feint, a tide. No script tells `now` anything, so no script can forget to give a turn back.
- **A new big moment** is a line in `now`, and asks `free_for` before the moment begins, and tries again later. So the new moment gets the lull after the current moment. Only the bell doesn't ask.
- **A lull goes on** for as long as another moment has the turn, never longer than `ALONE` (`rush.gd`).
- **While the floor goes quiet for the enemies who climb back** no enemy at all moves (`quiver` in `debt.gd`), not even an enemy who was just getting up.

## The last enemy

- **The change** (`turn_last`): the last enemy screams while the blood of the other dead runs into the last enemy, grows, burns red from inside while everything else goes dark, and comes at the player faster than the player walks (`final` in `enemy.gd`; `MAD`). So no player has to look for a limping leftover.
- **Which kinds** (`PLAIN`) do the whole change. A brute gets furious while the lamps go out, and with other kinds, a parasite for example, only the lamps go out. One in six floors ends with a brute or a parasite, the crane's floor too.
- **The blood goes around walls, crates and stands** (`ways_to_last`; the user), from corner to corner like the threads of the summoner and the necromancer: both ask `around` in `rites.gd`. Where nobody could walk, the blood goes over the wall.

## No enemy is ever lost

- **Fetching** (`astray.gd`; the user, 2026-12-26: "there is one enemy that i cannot find anywhere"): with `FEW` enemies left and `LONG` seconds in which the player saw no enemy, hurt none and had none near, each enemy comes out of a grave before the player's eyes, from any state at all (`recovers_fully` in `ragdoll.gd`). An enemy the player hasn't met `LONG` seconds later is gone, so the floor ends.
- **`astray.gd` asks for nothing else:** each kind of enemy had a special way out of trouble, and each way had a hole. A limp enemy never got to the way out.
- **Something meant to take time** needs a line in `counts` or `is_busy`: there are a boss, the rest of the dead, a job to do, a dark floor, the enemies who climb back, the crane, the last enemy's scream, an enemy in the player's fist.
- **With friends** only the player who leads runs `astray.gd`, and a friend who sees the enemy counts. The suites are `lost` and `unfound`.

## How hard a fight is

- **The numbers** are in `start_wave` (count), the top of `rush.gd` (when and how many at once), `stage.gd` (what waits for what), `spawn_enemy` and `RARE` (mix), `KINDS` and `toughness` (stats), and `floors.gd` (graves, pickups). No person had tuned the difficulty as of December 2026.
- **One new thing at a time:** a new player met 43 new things on the way to floor 5, half of the new things on floor 3 within three seconds of the one before. So each new thing comes when nothing else does, and anything new needs a place in the list below. `too_soon` in `rush.gd` holds back an enemy who comes too early.
- **Floor 1:** walkers, two tides, the last enemy, the bell, coffins, the gun held out to the player.
- **Floor 2:** runners, the runner's arm, the throat, a zombie who wears something with the floor's last tide. Then the zombies who wait over the stairs.
- **Floor 3:** limbs that crawl, the first spitter alone after the first tide, and the heap as the floor's end.
- **Floor 4:** the power cut, with only a few enemies until lamps burn (`stream`), and then hosts. Crows and brutes come from floor 6.
- **After any change here** the suite `starts` tests the whole list, and thirty bots should play the first floors.

## Sound

- **Power, crane, returning** (`--fight=power_tide,crane_tide,returning`) checks the crowd answering the first generator, the lamps over the crane wind, and the hush before the thrown zombies come back. Keep `arena.timer` running for the generator or `surge` never starts.

`--fight=grave_fists` follows the two hands. Only a fist with clods drags earth. A hand at a window or over the parapet scrapes away.
