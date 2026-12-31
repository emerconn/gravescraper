---
paths:
  - "game/arena.gd"
  - "game/mason.gd"
  - "game/builder.gd"
  - "game/ways.gd"
---

# Floors: the loop from floor to floor, and how a floor gets built

`arena.gd` is the root of the game and runs the waves. `mason.gd` builds the next floor a little in each frame while the player fights, so no frame is late.

Elsewhere: maps, themes and the choice between two floors in [plans](plans.md), buildings in [inside](inside.md), oil rigs in [rig](rig.md), jobs in [goals](goals.md), floors the player comes back to in [memory](memory.md), walls that break in [holes](holes.md), fire in [blaze](blaze.md), who comes when in [fights](fights.md).

## Files

| File | What the file does |
|---|---|
| `game/arena.gd` | Main script, root of `arena.tscn`: runs waves, going from floor to floor, pausing, money, effects. |
| `game/mason.gd` | Builds floors a little each frame, over or under the player, and takes floors apart the same way. |
| `game/builder.gd` | What stands on a floor: slabs, parapets, lamps, stairs, graves, ammo and mystery box, and laying out the scenery. `mason.gd` calls each part. |
| `game/ways.gd` | Where things and enemies can go: off the roof for whatever is thrown, through the air, on foot in so many metres, out of the way of a KABOOM, and by which grave or parapet an enemy comes. |

## The rules here

- **Something new that begins with a floor** belongs in `given` (`arena.gd`), because a friend who comes in the middle of a floor gets `given` too. If the new thing changes during play, the new thing also belongs in `state` and `hear_state` (`coop.gd`).
- **Something new that keeps data of one floor** needs a line in `settle_in` (`arena.gd`), as `pools`, `bounce`, `holes`, `blaze` and `clots` have (`moves_in`). Every way to another floor goes through `settle_in`: `enter_next`, `come_to`, `go_to_floor`. `wave` may still be the floor below at that moment.
- The tower drone stops in the pause menu and on death from `_process`. `sounds.listen` no longer runs there.
- **Is the fight over?** Ask `is_cleared()`. Ask `still_to_come()` for the enemies still to come, never `to_spawn` alone: on a dark floor the dead still get up. And ask `goal` first, because `to_spawn` never runs out while a goal isn't done.
- **Anything solid that isn't in the map** needs `in_the_way(where)` (`arena.gd`), or enemies walk into the obstacle.
- **Never `queue_free` a floor**: `mason.clear_away(root)` hides the floor and takes the floor apart a little each frame.
- **Never `build_floor` during play**: the whole job in one go makes a frame late. `build_floor` is for the start, the console and the tests.

## The loop in arena.gd

- **To the next floor** (`enter_next`): `memory.leave` notes the old floor first, then `seal_hole` begins, `next` becomes `level`, then `use_map`, `settle_in` and `start_wave`. The old floor stays as `leaving` until the stairs have closed (`sealed`).
- **To any other floor** (`come_to(site)`): returns the floor the player was on, and the caller clears that floor away. Who lives on the new floor and how the fight goes on is up to the caller, too.
- **A cleared floor** (`floor_cleared`) is called from two places: from `enemy_died` through `later`, and from `_physics_process` when nobody is left. Both ask the same things (`is_awed`, `goal.lets_go`, `rest.unfinished`, enemies in the group `bowing`), so a new reason to wait belongs in both. Neither place clears floor 0: before the first wave the console can make an enemy, and that enemy's death crashed the release app (2026-12-28).
- **After a KABOOM the next floor waits** (`is_awed`, `AWE`) until the player stands again and some seconds more, so that the player can feel all of the KABOOM (the user). Also while a warhead is on the way.
- **Heavy work that can wait** goes into `later` as `[instance id, function, arguments]`. `catch_up` does at least one job in each step, and more while there is time. A job whose object is gone, or is being taken apart by the mason, is dropped.
- **An effect that every friend's game works out alone** runs through `only_here`, or friends get the bursts twice.
- **After death** what being badly hurt did to eyes and ears fades within seconds (`_process`), or the player would see the grave like that (the user).

## Building a floor (mason.gd)

- **Ask for a floor**: `arena.mason.ask(n, how)` gives a site. `site.root` is the floor and fills up, `site.solid` says that the player can stand on the floor, `site.done` that the floor looks finished. The top of `mason.gd` lists everything `how` can say.
- **Time**: 1.5 ms of a frame (`MOST`), more when a player is about to land (`soon`, `HURRIED`), and on fast screens only in the frames without a physics step, which are half empty. A floor takes a tenth of a second or two.
- **Code that builds a part of a floor** gets the site as `b`, says `if b.tired(): await b.go` in loops, and is called with `await` all the way up. The code may only use what belongs to the floor being built, never `arena.level`, `map` or `wave`, because the player is playing on another floor meanwhile.
- **Made ready early** (`due`, `AHEAD`): the next floor two seconds into the current floor, while nobody has come out of the ground yet, and the floor the player could take instead while the player shops (`open_market` in `yard.gd`).
- **Which of the two floors** (`Floors.as_if`): while a site works, everything that asks `Floors` about that floor gets the floor of the site, whichever floor the player has chosen since.
- **The dark plate between a ceiling and the floor above** (`neck` in `enter`) has openings wherever the floor above has a hole (`lid`, the stairs). Without the openings the player fell through a black floor that was not there (the user, 2026-12-31). A run without pictures can't see that plate: copies (`MultiMesh`) have no places there.
- **Order of the parts** (`build`): slabs, ceiling and windows, rig, parapets, walls, crates, lamps, shops, crane, bell, goal, then what a remembered floor had broken (`break_again`). After that the floor is solid, and scenery (`dress`), blood and bodies (`haunt`) follow. A part that takes cells puts the cells in `taken`, so that later parts stay away.
- **Maps come from another thread** (`Floors.ahead`), one at a time. Ask `Floors.is_drawn` and come back later, or the main thread draws the map and the frame is late.

## The map during a fight

- **Position**: floor `n` sits at `(n - 1) * FLOOR_H` (`floor_y`). A cell is 2 m (`CELL`).
- **Pathfinding** (`use_map`, `path`) uses one grid, for the current floor only. `map` is a copy of the plan, because crates and walls break: the cell gets a `.`, and the way is open.
- **A stand takes half of a cell** (`half_full`, `dear`): the Black Forge reaches into the middle of the cell, where every way leads, and in a strip two cells wide a crowd jammed for 40 seconds in front of the machine. So the cell is dear for the way, never shut, because a shut cell might cut the floor in two. Anything new that is solid and takes only part of a cell calls `half_full`.
- **A crate breaks** (`smash`, then `break_crate` in `breaks.gd`): the cell opens, the crate's shape goes, and the boxes fly. `dress` notes which boxes each crate and each wall is made of (`crates` and `walls` in the floor's metadata), so whatever a `crate_` function adds breaks with the crate.
- **Nothing may stand or hang in the way on the stairs**, from the first step to the head room over the last step. The beams under the crane's floor (`frame` in `crane_look.gd`) went right through the stairs (2026-12-29), so what is laid under a whole floor has to leave out `stairwell(number - 1)`. `way_up` in `test_rooms.gd` looks at every box of 26 floors of all plans.
- **Stairs** alternate between the two `STAIRS` areas, because the stairs of one floor are the hole in the next floor. Both areas and the cells around stay clear on every floor (`kept_clear` in `floors.gd`). A smooth, thin ramp is what the player walks on, the steps are only for show (`open_stairs`).
- **Whatever rain or snow does to the player** must ask `dry` (`arena.gd`). `cover` is how much ceiling is over the player: darker, with rain and wind further away. The next floor hanging over the player keeps the rain off as well ([rain](rain.md)), except through that floor's gaps and the hole over the stairs. `sounds.gd` works out `cover`, `dry` and `gloom`.
- **Lamp posts at the edge** (`post_by` in `builder.gd`): nobody goes over the edge, stands on the edge or is pushed off with a lamp post through the chest.
- **Shops on the floor** (`add_shops`) stand against walls and parapets, never in a passage. `taken` says for each shop's cell which way the shop's back is, and nothing hangs on the wall behind.

## Sound

- **The climb**: each step clacks when the stone appears (`build_stairs`) and again when the step reaches the floor above (`seal_hole`). The bottom step seals the opening last. Stalls rising by the stairs use `paving` while `next` is there (`dig`). Check with `--fight=stair_seal,stairs`.
- **After the last slabs pass over the grave**, `wayout.quiet` keeps new sounds on the old floor from breaking the silence (`sounds.gd`). The menu has a separate wind.
- **A friend's shot** (`outside_shot` in `sounds.gd`) keeps `gun_pillow` on World, because the rooftop and street echoes would fill the gaps between shots. For 100 ms any `gun_pillow` softens fresh wounds, the kill bell and a walker's turn (`UNDER_PILLOW` in `sfx.gd`). Warnings from outside the view keep full volume. Each friend's gun has a separate key in `heard`.
- `sounds.landing` uses the speed into the surface at first contact. Only flesh gets a splash from `gib_body`. The delayed stain no longer makes a second sound.
- **The empty case** thrown to warm the shader is silent (`warmup.gd`).
