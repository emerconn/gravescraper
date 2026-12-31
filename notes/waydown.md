---
paths:
  - "game/toll.gd"
  - "game/collapse.gd"
  - "game/havoc.gd"
  - "game/ruins.gd"
  - "game/wayout.gd"
---

# The way down: a dead boss's bell, and the tower coming down after the player

The game's only ending, and a bet: the higher the player rings the bell, the further the way down is, and the less the collapse waits for the player (`SLOWEST`). `arena.collapse` is there from the second stroke until the player lies in the grave. Only being too late kills the player.

In the console: `ring 5` starts the way down from floor 5, and never earns the player a stone.

## Files

| File | What the file does |
|---|---|
| `game/toll.gd` | A dead boss's bell by the stairs: two strokes, the bell falls through the floor, and the tower comes down after the bell. |
| `game/collapse.gd` | The way down after that: the ways through each floor, the floors built ahead of the player, what comes after the player, being buried. |
| `game/havoc.gd` | What goes wrong in front of the player on the way down: crates sliding across, walls slamming down, pipes rolling at the player's shins, windows bursting. |
| `game/ruins.gd` | What falls meanwhile and the wall of dust, as copies a shader moves, and the light that stands in every hole. |
| `game/wayout.gd` | The end of the way down: down the front of the tower, off the front's end, into the player's grave, the whole tower going over the player, and the morning after. |

## The rules here

- **Whatever else would end the player** on the way down has to end in `bury` (`collapse.gd`), and must not take the player to a separate floor.
- **Light means the way out** (`glows` in `collapse.gd`, `shaft` in `ruins.gd`): every way down has a shaft of light, the player's grave too. Never put a shaft of light anywhere else.
- **An enemy taken out of the game** goes through `gone_for_good` (`collapse.gd`), because the edge and an enemy's fist may still have hold of the player.
- **Never write how near the collapse is** as a number anywhere: dust, shaking and what falls say so.
- **The player never brings home anything but stones.**

## The bell

- **Two strokes** (`stroke` in `toll.gd`), on purpose: a player who just keeps firing rings the bell once. Any weapon the player holds rings the bell (`shot_at`, `struck`).
- **From the second stroke on** (`start` in `collapse.gd`) no enemy spawns, `is_cleared` is true and nothing is for sale.
- **Blows cost time instead of life** (`takes` in `collapse.gd`).
- **Over the edge isn't the end** (`falls_past`): let go (C) and the player lands on the next floor down, if there's a floor below that is built.

## Which ways lead down

- **The plan of a floor** (`think_out` into `plans`), worked out once from the seed: the stairs, a slab that leans down like a slide, holes to jump through.
- **`dist`** is how far each cell is from the nearest way down, and nearly everything goes by `dist`: the little lamps, the arrow (`next_place`), `route`, enemies who flee (`errand`), and in which order the floor falls (`goes_at`), so that what falls is always behind the player and nothing is ever cut off.
- **A slab that comes down on the next floor** may not block the next floor either (`under` in `think_out`).
- **The floor with the bell** is the only floor with coffins and machines, and the coffins and machines aren't on the map. So `stands_there` asks physics what's in the way, and nothing breaks off beside or under the coffins, the machines or the player.
- **Two floors ahead** are built by the mason with `holes` and `lid` (`ask` in `collapse.gd`), and the mason leaves out shops, coffins and goals there. `arrive` puts the player on a floor.

## What comes after the player

- **One number, `front`** (`come_on` in `collapse.gd`), in floors. `front` keeps `BEHIND` the player when the player plays alone, faster when the player is good, and goes by the clock with friends.
- **A longer way across a floor gives more time** (`ahead`, `USUAL`, `LONGER`): some ways are 3 cells and some are 17, and with the same time for all a good run ends in the dust only because of the layout.
- **In the dust** (`drown`, `DROWNS`): once the collapse has gone over the player, the player has a moment to get out.
- **Dust and rubble** (`shard`, `cloud`, `grit` in `ruins.gd`) are copies moved by shaders, so a cell that goes costs next to nothing. The engine lights the copies like everything else, with shadows (since 2026-12-30; before that the shaders worked out the six nearest lamps). With 3,858 copies in sight the chip needs 4.2 ms, with the old light 4.0, and without any rubble 4.4, because the dust hides the floor behind. On a whole run from floor 5 (tower 861501, a bot, four runs in turns) both lights cost the same, and the player gets 119 to 120 frames a second all the way with `VSYNC=1`.
- **A slab that falls ahead of the player** (`threaten` in `collapse.gd`) trickles first.

## What goes wrong in front of the player

- **Every trouble** (`havoc.gd`) is aimed at where the player will be in a second or two, gives a warning first (`WARNS`), has an answer (stop, jump, go round, be faster), and never stays in the way.
- **A new trouble** is a `begin_` function that returns whether there's room for the trouble, a place in `kinds` in `begin`, and a function that moves the trouble, with the name the trouble has in `what` (`begin_wall` makes a trouble that `falls` moves).
- **The bot has to get through all troubles**: suites `down1` to `down3` and `real` in `test/test_waydown.gd`. Without god mode the bot got out of all ten towers from floor 5, and most from 10 and 15.

## The front of the tower, and the grave

- **A curve the player is moved along** (`at`, `lies` in `wayout.gd`), with everything on the curve placed the same way. The player steers to the left and right.
- **The player's view** is turned down the curve at first and to the player's grave at the end (less with the view movement slider), and in between the player turns the view.
- **The grave is the real grave from the menu** (`waits_for_you` in `grave.gd`), so whatever changes there shows here. The player is flung off the end, over the player's own headstone, and in (`flies`).
- **After that** (times at the top of `wayout.gd`): the whole tower goes over the player (`buries`), black, `HUSH` stops every sound, the sky gets light (`morning` lays a separate sky over the city's).
- **What belonged to the tower goes with the tower** (`still_now`; the user, 2026-12-31): the blood on the outside (`bleeds`) once hung in the air where the tower had stood. The morning sky has the same soft clouds as the night (before: flat squares as big as houses), and what falls is brown dust (`dusts` in `rain.gd`), because white flakes glowed like lamps in the sun.
- **To film the morning** without the whole run: `Toll.from_here(self, 1)`, then `wayout.go()`, `wayout.home_at_last()`, and set `wayout.since`.
- **Nothing to click** on the grave's walls until the stone has been scratched (`OUT` in `grave.gd`; a click or the mouse brings the words sooner).
- **Stones** (`hud.outs`, `remember` in `grave.gd`): the floors the player got out from, each a stone in the menu's cemetery.

## With friends

- **A stroke is one message** (`stroke`). Every player runs through a separate tower with separate zombies, and `fate` says which player got out.
- **No player starts again before every fate is known** (`settled`), but only the players count who were there when the bell was rung (`crew`). A player who comes later waits for the next tower, and a player whose line breaks for a moment runs on (`catch_up`). The grave says which friends are still in there.

## Sound

- `tower_grind` gets faster as well as louder with `near`. Under the dust the sound drops an octave so the player can hear the player's own choking. `quiet` stops the sound on the way out or when buried.
- `slab_warn` starts 1.30 seconds before the slam. The slab comes loose after 0.65 s.
- The crate and pipe loops ride the moving objects and stop as soon as the objects go over the edge or come to rest.
- Out on the face, `fall_wind` follows the player's speed and cuts out at takeoff. Keep the 1.4 seconds over the stones clear and the first thud soft. The weight arrives 0.35 seconds later. `still_now` stops the lot.
