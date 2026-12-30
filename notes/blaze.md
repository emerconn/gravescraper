---
paths:
  - "game/blaze.gd"
---

# Fire that eats what the fire touches

Coffins, pews, desks, hedges, carpet and boards catch fire, glow in the seams, turn black and go block by block (issue 39). `burn` in the console lights what the player looks at. The burnt blocks are the blocks of the walls ([holes](holes.md)), in the second channel of the same picture.

## Files

| File | What the file does |
|---|---|
| `game/blaze.gd` | What burns, how the fire jumps on, what the fire does to everybody who touches the fire, flames, smoke and lamps. |

## The rules here

- **Every fire ends, so no floor waits for a fire**: each cell has fuel for some 6 to 20 seconds (`FUEL`), each jump counts (`JUMPS`), 24 cells burn at once (`MOST`) and 70 on a floor in all (`EVER`). Nothing burns twice (`black`).
- **No fire ever shuts a way**: enemies rather walk around a fire (`weigh`), and through the fire if there is no other way.
- **Whatever is hot ends in `heat(where, how far, odds)`**: explosions (`show_blast`), and through `scorched` in `rest.gd` burning enemies, burning arrows, the dragon's breath and grates. Torches the player shoots off a wall go through `knocks`. Only the KABOOM lights cells directly (`catches`).

## How a fire goes

- **What burns** (`FUEL`, `what`) goes by the kind of crate or wall in the theme and by the floor in `OF` (`laid.gd`). A new thing that burns is a line in `FUEL`.
- **The game that leads decides what catches** (`catches`) and tells the others. From there every game burns the cell by the cell's own dice (`order`), so all players see nearly the same blocks go.
- **Jumps** (`spreads`): often to a neighbour, sometimes across a way that enemies walk, and further with the wind.
- **What has fallen apart** burns on low for some seconds (`rubble`).
- **A floor of carpet or boards burns too**, and one cell in five gives way, by the same rule as for explosions (`can_tear` in `wreck.gd`), up to `PITS` torn cells on a floor.
- **Rain** puts a fire out after three seconds (`RAIN`), also where the ceiling has a hole (`drowns`).
- **Everybody who touches the fire burns** (`scorches`). For enemies that is `light` in `smith.gd`, so burning enemies carry the fire on.
- **Work goes round the cells**, one cell in each step (`turn`).

## Look

- **Flames** are tongues of 24 blocks (`EACH`) in one MultiMesh that only the shader moves.
- **Lamps and smoke**: all fires share three lamps (`LAMPS`), one for all that burns within 6 m (`NEAR`), brighter the more there burns, and `mist.gd` draws six columns of smoke (`SMOKES`) and the smoke under the ceiling. The lamps move in leaps of 12 cm (`LEAPS`) and only on the beat of all shadows (`beats` in `shade.gd`), like the blocks that the fire eats, because a lamp that creeps draws all shadows anew in every frame ([light](light.md)).

## Tests

- Suite `blaze`, and "a fire" in `amid2` (`test_coop_events.gd`).

## Sound

- One `floor_fire` follows the nearest flames and takes the strength of nearby fires (`sound_of_fire`). Not one crackle per cell. Walls dull the roar.
- The first ignition (`wood_flare`), breaking wood (`charred_wood`), sparks from a torch (`torch_sparks`) and rain (`wet_ash`) have separate sounds.
- Stop the roar on the last cell and on a floor change, even with cells left (`ends`, `moves_in`).
