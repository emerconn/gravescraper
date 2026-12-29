---
paths:
  - "game/holes.gd"
  - "game/breaks.gd"
  - "game/clings.gd"
  - "game/burrow.gd"
---

# Holes: walls, crates and floors that break block by block

A shot takes some blocks out of a wall, an explosion hundreds (issue 39). The same hit takes the same blocks on every machine. No mesh is made in a fight. Fire uses the same blocks: [blaze](blaze.md).

## Files

| File | What the file does |
|---|---|
| `game/holes.gd` | Which blocks are gone, how the hole looks, what is still solid, and when a wall comes down. |
| `game/breaks.gd` | Crates and pieces of wall that fly apart, what lay on a crate and comes down, and what an explosion looks like. |
| `game/clings.gd` | What is on a wall, a crate, a ceiling or a piece of floor goes along: rags, tape, chains, lamps, small lights, arrows, bodies. And where on a wall or a crate the player sees something (`shown`). |
| `game/burrow.gd` | Enemies who come through a hole in a wall. |

## The rules here

- **Smaller holes never change a path**, so no enemy gets stuck: enemies walk by the map, but see and strike through holes. The map only changes when a whole cell falls.
- **Never use `TIME` in the two shaders for holes**, and draw as little as possible with a shader that writes `DEPTH`. The reasons are in [speed](speed.md). `with_holes` (`paint.gd`) replaces every `TIME` with `now`, which only moves while something burns.
- **After a change to the blocks call `shows_soon`**, and `shows` for a cell that falls: the pictures go to the graphics chip once per step, and lamps draw shadows again only when something has moved.
- **Tell friends**: a bullet goes through `bullet`, a fist or a body through `shot`, and both tell the friends. `hits` and `picks` only do the work, for what each game works out alone.

## Blocks

- **A cell of wall** is 8 x 16 x 8 blocks of a quarter of a metre (`N`, `SIZE`). `hits(where, how far, which way)` takes blocks out. `gone` has a byte for each block, and nothing is kept for a cell nobody has hit.
- **A bullet takes a counted number of blocks** (`bite`, `bullet`, `picks`), the blocks nearest to the hit: one for a pistol, more with the root of the damage. `wall` in `guns.gd` makes a gun harder on walls. What is left over of a block counts for the next bullet (`owed`), and every bullet raises chips and dust. Never go by a radius: bullets that met a lump without a front half took nothing, and 700 shots of a sawed-off left the wall standing.
- **A bullet that explodes takes no more than a bullet** (`BULLETS` in `breaks.gd`). Before, the explosion of each bullet of the packed pistol tore out a metre, and a wall fell after three shots (issue 62).
- **How long does a wall stand?** `test_holes.gd -- table pistol smg` prints that for each gun and level. Aim: a packed pistol 100 shots, a sawed-off up close 9, a grenade 1.
- **The picture of the blocks** (`blocks`, `plan`): red for gone, green for burnt. There is room for `SLOTS` broken cells on a floor; a wall beyond that doesn't lose blocks.

## Look

- **A box that a hole reaches** (`walls` and `crates` of the floor, from `dress`) is taken out of what is drawn together (`cuts`), and drawn twice, by two more versions of the world's shader (`paint.gd`).
- **`holed`** draws the outside of the box without the blocks that are gone.
- **`hollow`** draws what the player sees in the hole, and only where the hole is (`hollow` in `holes.gd`). The shader follows the line of sight into the box from block to block until one stands there, moves the point there (`DEPTH`, `LIGHT_VERTEX`), and draws nothing where the line comes out on the other side. So light and shadows go through holes too.
- **Why twice**: a shader that writes `DEPTH` is worked out in full for every wall behind a wall, with all lamps, while leaving points out (`discard`) costs next to nothing.
- **The parapet, windows, doors and railings** don't break this way yet.

## Solid

- **Bullets and bodies** meet lumps of half a metre (`lumps`, `solid`), one cell in each step.
- **Each damaged cell has a separate body** (`stands`, `parts`), because any change in the body of the whole floor makes physics put the whole floor together again. No new body when no lump changed (`stood`), or every shot costs a frame.
- **`drops`** lets lumps fall that no longer hang on the floor or on a wall beside.

## Coming down

- **A whole cell falls** (`falls`) when 45% of the lower two metres are gone (`FALLS`). The map gets a `.`, and the way is open, like after a crate. A crate breaks at the same share (`smash`).
- **Cells beside the stairs and behind shops** lose blocks and never fall (`may_fall`), so that nobody is cut off and no shop hangs in the air.
- **Floors** (`tears`, `pit`): an explosion of more than 3.5 m on the ground tears a cell out with `Wreck.hole`, five at most on a floor (`pits`), and only where the eight cells around are open floor and no player or shop is near (`can_tear` in `wreck.gd`). Never on a dark floor, on the crane or before the boss is there.
- **What lay on a crate or stuck in a crate** comes down with `let_fall` (`breaks.gd`): stains go, bodies and arrows fall, and nailed zombies come loose unless another wall holds the nail.
- **An explosion** (`show_blast`) only shows. Everything that should notice an explosion on every machine has a line there: holes, fire, horde, mist, wind, photographs, blood.

## What goes with a wall (clings.gd; issues 60, 63 and 64)

- **The user** has complained about floating blood more than once, so nothing may ever hang in the air. The suite `clings` breaks the walls of every theme and looks for anything that hangs from nothing, and `stands` sprays blood at every stand, wall and crate.
- **`lets_go(cell, way)`** takes everything off a cell, or only what hung on blocks that are gone. Rags, tape and chains swing out, fall and stay on the floor (`falls` in `flutter.gd`), a lamp falls and bursts, a torch's light goes out, arrows drop, nailed enemies come loose, and blood flies off with the pieces (`sheds` in `stains.gd`).
- **Something new on a wall** that isn't one of the wall's boxes (`walls` of the floor) needs a line with `Clings.note` in `builder.gd`, or hangs in the air one day. A light made with `shines` gets the line alone.
- **No way at all means long ago**: with `Vector3.ZERO` nothing flies and nothing falls. An explosion once gave no way, so walls that blew up went without a sound and left all blood in the air. `hits` gives every wall a way out from the explosion.
- **How far out**: nails sit 14 cm in front of the wall, saints and sinks stand out 25 cm. A test with 12 cm found no rag, no tape and no chain, ever. So everything on a wall knows the wall's cell, and nobody measures.
- **A piece of the floor** (`floor_goes`) takes litter, light, blood and bodies along, and a piece of parapet whatever is tied there (`unties`).

## Friends and memory

- Messages `hole`, `fell` and `torn` (`coop.gd`). `about` packs everything for a friend who comes later and for the floor's note, `recalls` brings everything back.

## Enemies come through (burrow.gd)

- **A way** is a hole a metre wide and high, up to a metre over the floor (`bores`, `tunnels`). The map never knows about holes, and brutes, bosses, rigs, cranes and leaning floors don't use holes (`find`, `WHO`).
- **Who goes through**: an enemy within 7 m of the hole who saves three cells of walking (`NEAR`, `SAVES`). The enemy goes down on both hands, crawls through head first, claws up to three times (`CLAWS`) at a player who stands at the mouth, tumbles out and gets up.
- **Inside the wall** the enemy follows a line by the clock, so nothing holds the enemy up and no floor waits for an enemy in a wall.
- **`stoops`** (`enemy.gd`) sets the hull and `crawling` for so long, and friends hear of that (`STOOPS` in `coop.gd`).
