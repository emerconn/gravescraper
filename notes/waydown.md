---
paths:
  - "game/toll.gd"
  - "game/collapse.gd"
  - "game/havoc.gd"
  - "game/ruins.gd"
  - "game/wayout.gd"
---

# The way down: a dead boss's bell, and the tower coming down after you

- **The way down** (`toll.gd`, `collapse.gd`, `havoc.gd`, `ruins.gd`, `wayout.gd`; `ring 5` in the console, which never earns you a stone): the game's only ending, and a bet: the higher you ring, the further it is, and the less it waits for you (`SLOWEST`). After a boss its bell hangs by the stairs. Whatever you hold rings it (`shot_at`, `struck`), and it takes two strokes on purpose: whoever just keeps firing rings it once. `arena.collapse` is there from the second one until you lie in your grave. From then on nobody spawns, `is_cleared` is true, nothing is for sale, and blows cost you time instead of your life (`takes`): only being too late kills you. Whatever else would end you meanwhile has to end in its `bury`, and must not take you to a floor of its own. Over the edge isn't the end either: let go (C) and you land on the next floor down (`falls_past`). Whoever is taken out of the game there goes through `gone_for_good`, because the edge and somebody's fist may still have hold of him.
- **Which ways lead down** is worked out once for each floor from the seed (`think_out` into `plans`): the stairs, a slab that leans down like a slide, holes to jump through. `dist` is how far each cell is from the nearest, and nearly everything goes by it: the little lamps, the arrow, `route`, those who flee (`errand`), and in which order the floor falls (`goes_at`), so that what falls is always behind you and nothing is ever cut off: a slab that comes down on the next floor may not block that one either (`under`). The floor you rang it on is the only one with coffins and machines, and they aren't on the map, so there `stands_there` asks physics what's in the way, and nothing breaks off beside them or under you. Two floors ahead are built by the mason with `holes` and `lid`, and it leaves out shops, coffins and goals there. `arrive` puts you on one. **Light means the way out**: every way down has a shaft of it (`glows`), your grave too, so never put one anywhere else.
- **What comes after you** is one number, `front`, in floors. It keeps `BEHIND` you when you play alone, faster when you're good, and goes by the clock with friends. Never write it anywhere: dust, shaking and what falls say it. All of that is copies moved by shaders (`shard`, `cloud`, `grit` in `ruins.gd`), so a cell that goes costs next to nothing, and they work out their own light (`lit_by`), because one set of copies can only have eight lamps. A slab that falls ahead of you trickles for 0.85 s first. **What goes wrong in front of you** (`havoc.gd`) is aimed at where you'll be in a second or two, shows itself first (`WARNS`), has an answer (stop, jump, go round, be faster), and never stays in the way. A new one is a `begin_` function that returns whether there's room for it, and one with its name that moves it. The bot in `down1` to `down3` and `real` has to get through all of it; without god mode it got out of all ten towers from floor 5, and most from 10 and 15.
- **The front of the tower** (`wayout.gd`) is a curve you're moved along (`at`, `lies`), with everything on it placed the same way. Your view is turned down it at first and to your grave at the end (less with the view movement slider), and in between it's yours. The grave is the real one from the menu (`waits_for_you` in `grave.gd`), so whatever changes there shows here. You're flung off the end, over your own headstone, and in (`flies`). Then the times at the top of the file: all of it goes over you, black, `HUSH` stops every sound, it gets light, and only when the stone has been scratched is there anything on the walls you could click (`OUT` in `grave.gd`). `morning` lays a sky of its own over the city's. `hud.outs` keeps the floors you got out from, and each is a stone in the menu's cemetery (`remember` in `grave.gd`). That's all you ever bring home.
- **With friends** a stroke is one message (`stroke`), everybody runs through a tower of their own with their own zombies, and `fate` says who got out. Nobody starts again before all of that is known (`settled`), but only those count who were there when it was rung (`crew`): whoever comes later waits for the next tower, and whoever's line breaks for a moment runs on (`catch_up`). The grave says who's still in there.

- `tower_grind` gets faster as well as louder with `near`. Under the dust it drops an octave so you can hear yourself choking. `quiet` stops it on the way out or when buried.

- `slab_warn` starts 1.30 seconds before the slam. The slab comes loose after 0.65 s. The crate and pipe loops ride the moving objects and stop as soon as they go over the edge or come to rest.

- Out on the face, `fall_wind` follows your speed and cuts out at takeoff. Keep the 1.4 seconds over the stones clear and the first thud soft. The weight arrives 0.35 seconds later. `still_now` stops the lot.

## Files

| File | What it does |
|---|---|
| `game/toll.gd` | A dead boss's bell by the stairs: two strokes, it falls through the floor, and the tower comes down after it. |
| `game/collapse.gd` | The way down after that: the ways through each floor, the floors built ahead of you, what comes after you, being buried. |
| `game/havoc.gd` | What goes wrong in front of you on the way down: crates sliding across, walls slamming down, pipes rolling at your shins, windows bursting. |
| `game/ruins.gd` | What falls meanwhile and the wall of dust, as copies a shader moves, and the light that stands in every hole. |
| `game/wayout.gd` | The end of it: down the front of the tower, off its end, into your grave, all of it going over you, and the morning after. |
