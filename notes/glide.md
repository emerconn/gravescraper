---
paths:
  - "game/glide.gd"
---

# Glide: what moves in steps is shown on the way from one step to the next

The game moves 60 times a second and the user's screen shows 120 frames. Without the glide enemies, bodies and arrows stood still in every second frame while the player's own view went on, and runners looked doubled (issue 86, point 50). The engine does the work (`physics/common/physics_interpolation` in `project.godot`).

## Files

| File | What the file does |
|---|---|
| `game/glide.gd` | Looks after each step which enemy has been put somewhere else, and ends the glide for that step. |

## The rules here

- **Off for the whole game, on for single things**: the scene `arena.tscn` says OFF, because dozens of scripts move something in every frame. Whatever moves only in steps says `physics_interpolation_mode = Arena.GLIDES`: enemies, loose pieces, arrows, acid, drones, darts, the warhead, crates on ropes.
- **What `_process` moves must be off**, or the thing trembles: `glides(false)` in `enemy.gd` for the enemy in the player's fist and the ridden brute. An enemy that a friend's machine moves is off as long as the enemy's own step is off (`lives_here`). Also off: the zombies in the menu and on the rope, and the shadow twins (`shade.gd`).
- **A jump to another place** needs `reset_physics_interpolation()`, or the thing flies through the whole room for one step. For enemies `glide.gd` does that after more than a metre in one step. A shorter jump (getting up in `ragdoll.gd`) and whatever isn't in the group `enemies` (the zombies on the outside wall in `debt.gd`) call the function by hand.
- **What comes into the tree or gets another parent** is reset by the engine, but a thing with `top_level` that gets a place only in the next step flies in from the middle of the world: the guts did, 40 metres (`laid` in `innards.gd`).
- **Copies** (`MultiMesh`) glide when the node says so. When a copy shows another crow in the next step (`flock.gd`), call `reset_instance_physics_interpolation`.
- **What follows a gliding thing in every frame,** like the ribbon behind an arrow (`trail.gd`), asks `get_global_transform_interpolated()`, or runs ahead of the thing.
- **Set one copy before copies that glide come into the tree** (a colour will do). Without that the engine asks the graphics chip for the empty copies and waits until every frame in the queue is drawn: each shot that let guts fall out held up the game (`innards.gd`; drawn by the processor 220 ms, and 0.01 ms with one copy set). And copies that nobody sees count for the box, so the worm's box reached to the middle of the world and woke lamps on the way ([light](light.md)).
- **Every `SubViewport` glides unless told otherwise**, whatever the viewport hangs in. So the small camera for the puddles looked on the way from one side to the next, and every puddle reflected another wall (`reflections.gd`, 2026-12-29).
- **`global_transform` is where the thing really is**, and the screen shows the thing up to one step behind. A shot looks for the body where the last picture showed the body (`late` in `shots.gd`). Never `get_position_delta()` for that: the function counts from the last `move_and_slide`, which the Climber and the Choir never call, and every shot missed.

## To check

- **The suite `chaos`** fails when an enemy is shown more than 1.2 m from the true place (`streaks`).
- In a frame, compare `get_global_transform_interpolated()` with `global_transform` for every body part: more than a metre apart is a jump, unless the thing is really that fast. With `--fixed-fps 60` the engine always shows the step before.
