---
paths:
  - "game/sled.gd"
  - "test/test_loose.gd"
  - "test/test_coop_loose.gd"
---

# The body sled: a dead enemy under the player's boots

Idea 28 of issue 84: run, jump onto a body, and slide: down ramps, over blood, down the stairs, with the gun firing. The most important thing to keep: a ride always ends, and the player can jump off at any time.

To try: `sled` in the console, then run with SHIFT and jump onto the body with SPACE.

## Files

| File | What the file does |
|---|---|
| `game/sled.gd` | The ride (`me.sled`): which body, getting on, slope, friction, blood, steering, enemies in the way, walls, the edge, jumping off. |
| `test/test_loose.gd` | The suite `sled`. The last word starts one part alone: `-- sled over_the_edge`. |
| `test/test_coop_loose.gd` | The suite `loose`: the same as a friend sees the ride. |

## The rules here

- **Never by accident:** only a jump out of a sprint begins a ride (`ran`, `NEEDS`). A jump without a sprint is a jump, and a run over a body is a run.
- **The jump is bent a little to the body** (`aims`, `STRAYS`), but only sideways: bent back as well, the player arrived with half of the speed. The boots also catch a body that lies a step ahead (`CATCHES`).
- **An enemy who lies on the floor alive** counts too: two boots and the player's weight kill the enemy, and the ride begins. Brutes, bosses, stone and halves don't.
- **The player stays on the floor** (`me.position`), and only the boots are drawn on the chest (`boots`). So light, paths, friends and the edge know where the player is.

## How the ride goes

- **`go` is the speed across the floor.** Slope, friction (`RUBS`), blood, the boot of the player (S) and the player's weight to one side (A, D) change `go`, and so does every other push that `me.velocity` gets (`left`): a sawed-off in one hand, a blast, a blow. Every shot pushes against the aim (`recoils`), so a shot backwards makes the sled faster. `moves` gets the speed from before `walk`, or walking would brake the sled.
- **More blood, more speed:** `wet` in `pools.gd` says how much blood lies `SEES` metres ahead. Any nearer, and the sled would feel the sled's own trail. In blood the sled gets faster up to `FAST[0]`, down a slope up to `FAST[1]`. A second ride down the same trail is faster.
- **The trail** (`smears` in `pools.gd`) comes from every dead body that slides over the floor, also after a throw or a blast, and every machine paints the trail alone.
- **The chest follows the boots** (`carries`): head first, face up or down as the body lay, without weight and without collisions, one step ahead, because the physics engine shows where the body was before the step. Arms and legs hang on the joints and trail behind, and the floor pulls the legs back (`LEGS`): in one ride of four a leg pointed ahead. `mounts` ends the cramp of dying ([thrown](thrown.md)), or the arms would hug the boots.
- **Enemies go down like pins** (`bowls`). A brute, a boss, stone and ice are walls.
- **Crates break** (`CRATE`), a wall ends the ride (`crash`), and at a flat angle the body scrapes along.
- **At the edge of the tower** a sled faster than `OVER` goes over parapet, window or railing, and the player catches the edge ([edge](edge.md)). Slower, the parapet is a wall. The tag warns `WARNS` seconds before (`looks_ahead`), which is long enough for SPACE.

## Friends

- **Who rides which body** is the message `sled`, and every machine keeps that body under the friend's boots (`follows`). With the messages about bodies alone (`pack_bodies` in `coop.gd`) the body came 2 m behind the friend. The boots come with the friend's body. On the friend's machine something else may lie in the way (a crate, a chair, another body), or the machine stands still for a moment: then the body stayed behind and the friend slid on alone, 2 to 6 m ahead. So a body further behind than `LOST` is put under the boots at once (2027-01-01). The suite `loose` puts a block in the way.

## Sound

- One player per sled mixes cloth and blood at the speed of the ride. Friends use the motion of the boots and the blood ahead. After two missed steps both layers fade. A friend's channel can disappear during the ride. Keep the lookup a Variant until the validity check. `--fight=sled_run` checks the mount, the pins and the end.
