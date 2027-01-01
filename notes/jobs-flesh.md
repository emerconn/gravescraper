---
paths:
  - "game/roots.gd"
  - "game/flytrap.gd"
  - "game/drawers.gd"
  - "game/strand.gd"
---

# Objectives made of flesh: roots, the plant, and cold drawers

The user (2026-12-31): "ever level type should have an objective unique and immersive to it", and "i want objectives to be required to move on to the next floor, every floor". The measure is real and immersive: big, physical, and clear at a glance. The frame is `job.gd`, and `jobs.gd` says which floor has which objective. To try: `go job` in the console stands the player before the objective of the floor.

## Files

| File | What the file does |
|---|---|
| `game/roots.gd` | THE GARDENS: three knots of roots that grow back, and the drums with torches. |
| `game/flytrap.gd` | THE GREENHOUSE: the plant with four heads that eats the dead, and the heaters with gas bottles. |
| `game/drawers.gd` | THE MORGUE: three cabinets with nine drawers that open, and the bodies in the drawers. |
| `game/strand.gd` | Arms that bend, as rows of blocks along a curve: the arms of the roots and the stems of the plant. |

## How the world reaches an objective

- **Shots** meet a body with the meta `job` (`soft` in `job.gd`) and arrive in `shot`, through `shot` in `worm.gd`. So arrows, the axe and drones work, too.
- **Explosions** arrive in `blasted` (`blast` in `arena.gd`), **fire** in `heated` (`heat` in `blaze.gd`), and **V and the scythe** in `struck` (`blows.gd`).
- **No free fall** breaks a floor whose objective isn't done (`fits` in `freefall.gd`): the objective went with the floor.

## The roots

- **Cut first, then burn.** A shot shortens an arm (`left`), and after `CALM` seconds without a wound all arms grow. Fire only takes hold with less than `DRY` of the arms left. On a wet knot the fire hisses, and the line says what is wrong.
- **Fire for everybody**: F at a drum gives a torch (`brand` in `loose.gd`), and V throws the torch. No drum runs out.
- **The flames** are the shader of `blaze.gd` in a separate MultiMesh. Every such material needs `now` in each step.

## The plant

- **A shut head hardly feels a shot** (`SHUT`), an open head feels everything. Heads are open when yawning, reaching, snapping, and longest after a meal.
- **A meal heals every head** (`MEAL`). The plant takes the dead within `FAR` metres, and enemies within `NEAR` metres.
- **A gas bottle thrown into an open mouth kills the head** and hurts the other heads. What the plant picks up alone (a warhead, a floater) hurts less, or the plant died while the player looked on.

## The drawers

- **The body in a drawer is a doll** (`make_puppet`) with the poses of `getup.gd`. Only when the body has climbed out does the leader's machine make a real enemy, who counts like all others and pays nothing.
- **Slam, then turn the handle.** Without the handle the drawer opens again after `LASTS[LOOSE]` seconds.
- **At most two drawers** are busy at once, and no drawer opens with `CROWD` enemies alive.

## Friends

- The leader's machine decides. `about` carries what each arm, head and drawer does, and every machine moves arms, heads and dolls alone.

## Sound

All sounds are borrowed until Codex makes new sounds.
