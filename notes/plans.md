---
paths:
  - "game/floors.gd"
  - "game/dressing.gd"
---

# Plans and themes: the map of each floor, how a floor looks, and the choice between two floors

`floors.gd` draws a map from the tower's seed and the floor's number, always the same map for the same two. `dressing.gd` makes the map look like somewhere. No floor may be like the floor before (the user: "just the same shit over and over").

## Files

| File | What the file does |
|---|---|
| `game/floors.gd` | Generates each floor's map from tower seed + floor number. Themes, plans, sizes and twists live here. |
| `game/dressing.gd` | Makes each theme look like somewhere: walls, ceilings, crates, clutter, landmarks, and what glows there. |

## The rules here

- **Dice**: use only the `rng` that is passed in, never `randf()`, `pick_random()` or `shuffle()`, or friends get another floor.
- **`draw` runs on another thread**, so `draw` and every plan function may use nothing that changes. Only one map is drawn at a time (`ahead`): two threads that run the same new line crash the game.
- **Both stairs and the cells around stay clear** (`kept_clear`: also the landing for the coffins and the lane before the stands), because one floor's stairs are the next floor's hole. In the lane the player can step back and see what is for sale (the user stood with a wall in the back).
- **Never use `COLS` or `ROWS` for a floor's size**: `Floors.area` says which cells a floor covers, and cells go below zero.

## Maps

- **A map** is a dictionary from cell to character, 2 m a cell. The top of `floors.gd` lists the characters. A space is no floor at all: `cut_away` and the plan `islands` make gaps that the player can look down and throw zombies into.
- **What comes in turns** (`take_turns`): each floor has a shell (`COURSE`: in the open, inside a building, on a rig), a theme that goes with the shell, and a plan (`PLANS`). No plan or theme comes back until the others of the same shell have been used. Every fifth floor is a boss's, always in the open (plan `arena`). Floor 7 always hangs from a [crane](crane.md) (`HOIST`), the [night train](train.md) (`railway`) waits behind the other gravestone on floor 3 or 4, floor 8 or 9 is open too, for the [bridge](bridge.md), and floor 14 has the broken stairs and the [lift](lift.md) (`LIFT`).
- **Size** (`START`, `GROW`, `MOST`): the user wants the floors small at first and growing slowly. Twice as big was too big, and a quarter more on each floor too fast (2026-12-24). The area reaches out from the stairs in another direction each time, but no more than `REACH` cells from the middle, or the floor runs into the city.
- **What `draw` does after the plan function**: clears the stairs, cuts gaps, builds walls around the lobby by the stairs (`wall_in`, only inside), opens closed-off places (`join`), hangs doors (`hang_doors`) and digs graves (`bury`, which also puts the one medkit down).

## Something new

- **A new plan** is a line in `PLANS`, a name in `NAMES`, a branch in `draw`, and a function that puts walls and crates in the map. The function doesn't need to care about the stairs or closed-off places. Parapets, lamps, shops and graves find places alone. To look at a plan, print the map or film the floor from above.
- **A new theme** is a line in `THEMES` with the theme's shell, a line in `OF` (`laid.gd`: floor and parapet), and in `dressing.gd` clutter, a landmark and, for inside, a ceiling. `paint` and `built` choose the materials.
- **A new kind of wall** (`wall` in `THEMES`) needs `wall_<name>` in `dressing.gd` and a line in `HANGS` (`flutter.gd`, or the game stops with an error). Inside also a door in `leaf_parts` (`shell.gd`) and the air in `AIRS` (`mist.gd`). A new kind of crate needs `crate_<name>`. What should burn needs a line in `FUEL` (`blaze.gd`).
- **Scenery is only for show** and stays inside the cells of the wall or crate. The mason makes the collision. `dress` (`builder.gd`) works a few cells each frame, because clearing a floor must not stutter.
- **Every box touches a box that something holds**, from the floor, the wall or the ceiling on, and a pane holds nothing: random places left leaves in the air under the greenhouse's panes (the user). `dangles` hangs a cable, chain or root from the ceiling, `grows` lets leaves grow out of leaves, and `hangs_together` (suite `clings`) looks at every kind of wall, ceiling, crate, landmark and clutter.
- **Something that glows** gets a small light with `shines` ([light](light.md)). `faces` notes on which sides something glows, and no cloth hangs there.

## Two ways up

- **Two gravestones by the stairs**, each with a map of a floor carved in (`build_way` in `shop.gd`). One is the usual next floor, which already hangs over the player. The other floor (`other_way`) has another plan and a twist (`TWISTS`): worse in one way, and worth the trouble in another. Never before a boss or the first crane floor (`one_way`), and never when the player has been on the next floor already (`open_market` in `yard.gd`).
- **Taking the other floor** (`choose_way` in `arena.gd`) sends the usual floor away and lowers the other. Not while a friend is up there. `Floors.picked` remembers the choice, and everything that asks for a floor's plan or map gets the floor the player chose. `as_if` and `preview` ask about the other one.
- **A new twist** is a line in `TWISTS`, what the twist does wherever the effect happens (search for `twist() ==` and for the names in quotes), and a test in `two_ways` (`test_wares.gd`). With `grown = true` the twist only comes once the leader has nailed the twist to the [dead tree](tree.md).
