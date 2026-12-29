---
paths:
  - "game/wounds.gd"
  - "game/blades.gd"
  - "game/gore.gd"
  - "game/gush.gd"
  - "game/innards.gd"
---

# Wounds: losing parts, blades, blood and organs

Shots take blocks out of a body, parts come off, and what is inside shows. The user wants gore and physics to go on after death.

## Files

| File | What the file does |
|---|---|
| `game/wounds.gd` | Losing pieces: what shots and blasts take out of an enemy, which parts come off, and what follows. |
| `game/blades.gd` | Cutting enemies: halves, limbs, deep wounds, and the chain between two arrows. |
| `game/gore.gd` | Body parts as grids of blocks: carving, slicing, dropping what comes loose, redrawing. |
| `game/gush.gd` | Blood in the air in one piece: jets, sheets, arcs and spurts. |
| `game/innards.gd` | What a hole in a body shows: ribs, lungs, heart, brain, guts, and the bone where a limb came off. |

`enemy.gd` calls the static functions of `wounds.gd` and `blades.gd`: call `e.pop(1)`, never `Wounds.pop(e, 1)` ([zombies](zombies.md) says why).

## Shots

- **Which part a shot meets** (`struck` in `enemy.gd`): a shot hits the zombie's capsule first, then `struck` finds the body part and the block.
- **Losing a part** (`LOSE` in `enemy.gd`, `lose`): arms and legs take less damage but come off. One lost leg means crawling, a lost head or chest means dead.
- **Bosses** can lose arms, but nothing else to a shot (`is_tough`, `scars.gd`), or one shot-off leg would end the boss. Nobody can throw or hold a boss: the gravity gun only slows a boss (`grab`), and a boss takes far more cold to freeze (`chill`).
- **Deadly headshots differ on purpose** (`ruin_head`): a hole, a slab off, the whole head off, or bursting (`pop`), more likely with more overkill.
- **Blown apart** (`blow_apart`): `OVERKILL` times the full health within a quarter second blows the body apart.
- **A part that is hit** (`knock`) goes with the shot and hangs in the joint (`loose`), and a leg that is hit gives way (`give`).
- **A boot in the face takes no block out** (`bruise`; the user, 2026-12-29: chunks came off the face with every kick, "thats not realistic from kicking"): the head snaps back, a dent and a bruise are painted, blood runs from nose and mouth, and a tooth or two fly. Every kick calls `bruise` and never `wound`. The paint is copied first, because all zombies with the same face share the paint. A stamp on a loose head may still break the head.
- **How big a hole is** (`hole_of`): a head has less flesh than the head seems to have, with an open mouth and sockets, so a head gets a smaller hole. Count again when heads are hollowed out further.

## The dead aren't done

- **Everything works on bodies** (`maul`; the user wants gore and physics to go on after death): shots, blasts, nails, boots, the gravity gun and the butt of a gun, on bodies and on loose heads and limbs. Any new weapon does something to bodies.
- **The `DEAD` layer** (`boxes.gd`): bodies and loose parts are on a layer that shots hit but go through, so a body never shields the living.

## Blades

- **The scythe** cuts along the way the scythe moves on screen (`sweep` and `reap` in `blows.gd`). Enemies the scythe doesn't kill get a `gash`.
- **Halves** (`slice`): the dead are cut with a real plane, and can be cut again. Each half of a chest or hips is a separate piece at the end of `pieces` (from `own` up), with `on` telling limbs which half the limbs hang from.
- **The chain between two arrows** (`halve`, then `part_ways` through `arena.later`) takes the halves along.

## Blocks

- **Whole rows of blocks** (`carve`, `loose`, `extent_of` in `gore.gd`): a head has 2,366 cells, so go through rows with `find`, never cell by cell.
- **Counting blocks** (`Gore.many`): the blocks of a head are smaller (`fine`, see [bodies](bodies.md)), so never count the cells directly.
- **Bloody rims** (`arrays`): the skin that is left around a hole is bloody without being asked.

## Organs

- **What is inside** (`innards.gd`, issue #39): behind the skin is muscle, then a cage of ribs, two lungs, a heart, and a brain in the head. Every organ is a grid of blocks like any body part, only finer, so `Gore.carve`, `loose` and `cut` work on organs too. Bosses have no organs. `TONES` gives each kind a colour inside.
- **When an organ exists** (`is_open`): only once a hole or a blade reaches the organ, without a shadow and only up to 26 m away, so a crowd nobody has shot costs nothing.
- **From hole to organ**: `Gore.carve` writes down every hole in a chest or head (`holes`), `draw_again` asks for a look (`changed`), and the look (`opens_up`) waits for a turn in `arena.later`.
- **Holes in the ribs** are less than half as wide as the hole in the skin (last number in `ORGANS`), or the first shot would take the whole cage. Shots meet organs (`Innards.meet`, called by `struck`), so a shot into an open chest breaks the next rib.
- **The heart** pumps `BEATS` times when the heart is laid open, and as often again when the enemy dies. The blood of each beat goes up and to the side (`pumps`): straight at the player the blood hid the heart and half the screen.
- **Guts** are a chain of blocks that swings (`spill`), for `HANGS` bodies at once at most. Out of a hole the chain is kept in front of belly and hips (`stay_out`), or the chain falls down inside the body where nobody sees the chain.
- **Bones** stick out on both ends where a limb, a head or the hips came off (`stump`). A cut organ stands out of the cut a little (a number in `ORGANS`), or the organ and the flesh would flicker in the same plane.

## Blood

- **Shapes** (`gush.gd`): blood in the air is ropes, sheets and arcs that stretch and tear into drops, not only loose blocks. `spray` in `arena.gd` picks one shape by the power, unless the weapon's code says so in `arena.gushes` for as long as that blow lasts (`deal` in `shots.gd`, `reap` in `blows.gd`).
- **Which weapon, which shape**: a bullet is a `jet`, a load of buckshot a `sheet`, a blade an `arc` that goes after the blade (`arena.blade`) and lies across the player's view, or the player would see the arc from the edge.
- **One big gush** (`pour`): all hits on one place in the same frame become one gush.
- **Up and to the side**: some blood always flies up and to the side, because blood that flies away from the player is hidden behind the enemy the player shot.
- **Colour**: how thin a block has been drawn decides the block's colour, nearly black to bright red, and round normals make the block look wet.
- **Light on blood** (`WET` in `bits.gd`): all blood, in the air (`gush.gd`, `bits.gd`, `clots.gd`) and on the floor (`MARKS` in `stains.gd`), keeps the same colour whatever the colour of the lamp, never gets so bright that the shape is lost, glows a little so the blood is red in the dark too, and has small, hard, white glints.
- **Stains** (`splat` in `arena.gd`) come down when the drops do, and are blots of blocks as big as the floor's. The floor remembers stains (`pools.gd`); stains anywhere else are one MultiMesh (`stains.gd`). What the ropes leave behind are blocks that land (`clots.gd`, in [surfaces](surfaces.md)).

## Sound

- **Halves** (`halves_fall` in `sfx.gd`): after a blade splits a torso, `halves_fall` listens for the first contact of each half. Arms and legs can slow a half too gently for `tumble` to catch. A chest and hips still joined count as a single landing.
- **Hearts and ribs**: keep `heart_hit` for bosses. A burst through an ordinary chest can hit a rib, lung and heart together. Use a short snap and spray, a hiss as long as `SINKS`, and one weakening pulse per visible beat.
