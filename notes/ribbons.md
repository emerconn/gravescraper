---
paths:
  - "game/trail.gd"
---

# Ribbons: what blades, arrows, rockets and drones leave in the air

The user picked the ribbons from what Godot 4.8 offers (issue 86). The most important thing to keep: broken, stepped blocks, never a smooth glossy band.

## Files

| File | What the file does |
|---|---|
| `game/trail.gd` | The ribbon of blocks behind a blade, an arrow, a rocket or a drone. |

## How the ribbons work

- **Behind blades in a swing, arrows, rockets and diving drones** (`Trail3D`, new in Godot 4.8): `Trail.behind` for what flies, `Trail.of_blade` for a blade, which is there while the player's own swing says so, and the blade is fast. A friend's machine only knows how fast the blade is, so there the blade has to be faster (`FRIENDS`): coming out of the belt an axe reaches 12 metres a second for a moment. One shader for steel, fire and smoke, with the differences in `KINDS`.
- **A ribbon goes after a node, so friends need no message:** `mate.gd` hangs the same ribbons on a friend's axe, scythe, arrow, drone and rocket. Before that the drone and the arrow sent a streak to every friend for each step.
- **The ribbon goes to where the player sees the thing** (`get_global_transform_interpolated`), because the engine shows arrows and drones up to a step behind the true place ([glide](glide.md)). With `global_transform` the ribbon ran up to 0.9 m ahead of an arrow and 3.5 m ahead of a diving drone.
- **The scythe's ribbon begins near the tip** (`SCYTHE`), also of the thrown scythe. For some hours on 2026-12-31 the ribbon began in the middle of the blade, and the user hated that: "too wide".
- **The ribbon never glides** (`_init`): the thrown scythe glides, the ribbon inside inherited the glide, and each throw drew a wedge of light from the middle of the world to the scythe (2026-12-31).
- **What flies gets the ribbon in `arena.game`,** never as a child, or the ribbon is gone with the rocket.
- **A ribbon is freed only when the thing is gone, or stuck,** never because the thing is out of sight: a friend whose line is quiet for 3 seconds is hidden, and the friend's drone too. The freed ribbon stopped `fly` in `mate.gd` with an error in every frame.
- **The ribbon turns with the way the ribbon goes** (`_process`): the engine makes a ribbon thin that goes where the node's top is, and a drone straight above had a thread behind.
- **A ribbon that stands still costs nothing,** a moving one a mesh of 31 kB each frame, however short the ribbon is (0.002 ms of the main thread, 0.06 ms to make a new one, measured in Docker). So nothing that comes by the dozen gets a ribbon: bullets keep the `tracer`.
- **The sample behind the loading screen has to move** (`sways`): a ribbon that stands still has no mesh, so four shaders were made in the middle of the game when the player took the scythe (2026-12-30).
- **Blocks vanish whole.** In the first version each block shrank, and the ribbon looked like a net.
