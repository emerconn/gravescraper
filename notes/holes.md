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
- **Never use `TIME` in the two shaders for holes**, and draw as little as possible with a shader that writes `DEPTH`. The reasons are in [light](light.md) (`TIME`) and [speed](speed.md) (`DEPTH`). `with_holes` (`paint.gd`) replaces every `TIME` with `now`, which only moves while something burns.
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
- **The parapet and railings** don't break this way, also below a window: enemies climb over exactly 1.2 m of stone (`lip` in `enemy.gd`), and crows, the horde and everybody who hangs at the edge need the stone too. Only bosses tear pieces out (`gap` in `wreck.gd`).

## Solid

- **Bullets and bodies** meet lumps of half a metre (`lumps`, `solid`), one cell in each step.
- **Each damaged cell has a separate body** (`stands`, `parts`), because any change in the body of the whole floor makes physics put the whole floor together again. No new body when no lump changed (`stood`), or every shot costs a frame.
- **`drops`** follows block after block that touch, from the floor or a cell beside, and whatever the way doesn't reach falls. `bits` has a bit for each block of a lump, so that costs a tenth of a millisecond. Going by whole lumps left single blocks in the air after every other explosion, and once 54 blocks of a window frame. When the side of a cell changes, `stirs` has the cell beside looked at again.

## Coming down

- **A whole cell falls** (`falls`) when 45% of the lower two metres are gone (`FALLS`). The map gets a `.`, and the way is open, like after a crate. A crate breaks at the same share (`smash`).
- **Cells beside the stairs and behind shops** lose blocks and never fall (`may_fall`), so that nobody is cut off and no shop hangs in the air.
- **Floors** (`tears`, `pit`): an explosion of more than 3.5 m on the ground tears a cell out with `Wreck.hole`, five at most on a floor (`pits`), and only where the eight cells around are open floor and no player or shop is near (`can_tear` in `wreck.gd`). Never on a dark floor, on the crane or before the boss is there.
- **What lay on a crate or stuck in a crate** comes down with `let_fall` (`breaks.gd`): stains go, bodies and arrows fall, and nailed zombies come loose unless another wall holds the nail.
- **An explosion** (`show_blast`) only shows. Everything that should notice an explosion on every machine has a line there: holes, fire, horde, mist, wind, photographs, blood.

## Doorways and windows (issue 61)

- **A frame is made of cells like a wall** (`frames` and `put_frames` in `shell.gd`). `kind` says what a cell is: `#` wall, `c` crate, `D` doorway, `W` window frame. Window frames stand outside of the map, so ask `kind` and `cell_at`, never `arena.map` and `arena.cell_of`, which pulls every place back into the map.
- **Most of such a cell is air** (`air`): `gone` has a 2 there, and 1 only for what was taken.
- **In a frame nothing hangs**: a doorway holds on to the walls on both sides and falls with the first of the two, a window's posts stand on the parapet and carry the lintel, and a piece of lintel without a post holds on to the pieces beside. With the rule for walls a lintel stayed in the air over nothing.
- **What goes along** (`loses` in `shell.gd`): the leaves of the door, and the glass beside. The door also bursts when a third of the posts is gone.
- **Sizes end at whole blocks** (`HEAD`, `DOOR`), or a strip as thin as paper stays in the air. The thin trim of a door is never solid, or the way through gets narrower.
- **A frame may always fall**: no way depends on a frame, and the fence outside of the windows stays.

## The next floor, from the stairs (issue 57)

- **Everything that breaks knows only the player's floor** (`arena.level`, `map`, `shell`, `holes`, `clings`). So for one call the next floor takes the place of this floor: `up_there` in `arena.gd`. Nothing in such a call may wait for anything, and what runs later (`shows`) goes by the `root` of the holes.
- **Each floor has separate holes** (`upper` in `arena.gd`), and `settle_in` hands the holes over when the player arrives. A player who falls down a floor before going up finds everything broken as before (`keeps_upper`).
- **Never through the stone**: an explosion belongs to the floor the explosion is on. `shock` measures only the distance, so a big explosion down here once broke windows up there.
- **Who decides**: `hits`, `picks`, `bullet`, `shot`, `tears` and `pit` ask `upstairs(where)`. For glass, ceilings and doors call `arena.pierce`, `arena.burst_through` and `arena.wears`, never `arena.shell` alone, because the shell is null in the open while the next floor may have windows.
- **Friends**: messages carry the number of the floor, and `on_floor` keeps what a friend broke until the next floor is in place here, too.
- **Fire** waits until the player is there (`heat` in `blaze.gd`).

## What goes with a wall (clings.gd; issues 60, 63 and 64)

- **The user** has complained about floating blood more than once, so nothing may ever hang in the air. The suite `clings` breaks the walls of every theme and looks for anything that hangs from nothing, and `stands` sprays blood at every stand, wall and crate.
- **`lets_go(cell, way)`** takes everything off a cell, or only what hung on blocks that are gone. Rags, tape and chains swing out, fall and stay on the floor (`falls` in `flutter.gd`), a lamp falls and bursts, a torch's light goes out, arrows drop, nailed enemies come loose, and blood flies off with the pieces (`sheds` in `stains.gd`).
- **Something new on a wall** that isn't one of the wall's boxes (`walls` of the floor) needs a line with `Clings.note` in `builder.gd`, or hangs in the air one day. A light made with `shines` gets the line alone.
- **No way at all means long ago**: with `Vector3.ZERO` nothing flies and nothing falls. An explosion once gave no way, so walls that blew up went without a sound and left all blood in the air. `hits` gives every wall a way out from the explosion.
- **How far out**: nails sit 14 cm in front of the wall, saints and sinks stand out 25 cm. A test with 12 cm found no rag, no tape and no chain, ever. So everything on a wall knows the wall's cell, and nobody measures.
- **A piece of the floor** (`floor_goes`) takes litter, rubble, fallen rags, light, blood and bodies along (`litter` of the floor: whatever lies on a cell for good needs an entry there), and a piece of parapet whatever is tied there (`unties`).

## Friends and memory

- **Shots at one place at the same moment** arrive in another order on every machine, and take other blocks. Blocks only ever go, so a second after the last hit each game tells which blocks of the cell are gone (`agrees`), and everybody takes out the blocks of all (`joins`). `storm` allows not one block of difference. A cell that falls is told at once (`fell`).
- **While a floor is still being dressed no wall may break**: the floor is solid some frames before the walls are drawn. A wall that fell in that moment was drawn all the same, with all rags, a door stayed whole, and a friend who had just joined walked through (2026-12-30). So every function that breaks a wall asks `waits`, and the call comes `later`, after the old holes (`was`). Never ask in the friends' messages: each game works out an explosion alone. `falls_early` in the suite `clings` checks both.
- **Walls that come back are looked at once more** (`unsettled` in `recalls`): at the friend's a piece may have been about to fall, and only a whole cell that falls is told.
- Messages `hole`, `blocks`, `fell` and `torn` (`coop.gd`). `about` packs all holes for the floor's note, and `recalls` brings the holes back. `all_broken` and `breaks_again` do the same for everything that breaks: for a friend who comes later, and for the next floor.

## Enemies come through (burrow.gd)

- **A way** is a hole a metre wide and high, up to a metre over the floor (`bores`, `tunnels`). The map never knows about holes, and brutes, bosses, rigs, cranes and leaning floors don't use holes (`find`, `WHO`).
- **Who goes through**: an enemy within 7 m of the hole who saves three cells of walking (`NEAR`, `SAVES`). The enemy goes down on both hands, crawls through head first, claws up to three times (`CLAWS`) at a player who stands at the mouth, tumbles out and gets up.
- **Inside the wall** the enemy follows a line by the clock, so nothing holds the enemy up and no floor waits for an enemy in a wall.
- **`stoops`** (`enemy.gd`) sets the hull and `crawling` for so long, and friends hear of that (`STOOPS` in `coop.gd`).
