---
paths:
  - "game/flutter.gd"
  - "game/drapes.gd"
  - "game/mist.gd"
  - "game/city.gd"
  - "game/gusts.gdshaderinc"
---

# The air: wind, what hangs in the wind, mist and fog

There is one wind for rain, rags, chains and mist, and one fog for near and far that takes the light of every lamp. The rest of `city.gd` is in [outside](outside.md), and how drops fall and land in [rain](rain.md).

## Files

| File | What the file does |
|---|---|
| `game/flutter.gd` | The one wind, and everything that hangs in the wind: rags, hair, banners, tape, plastic, chains. |
| `game/gusts.gdshaderinc` | The gusts: which gust came by last at a place, and how many seconds ago. For everything that hangs and for the rain. |
| `game/drapes.gd` | The strips of cloth in doorways, with weight: bodies take the strips along, and the strips swing back. |
| `game/mist.gd` | The air on the player's floor, and the mist that bodies and blasts push aside. |
| `game/city.gd` | Weather (`WEATHER`): how strong the wind blows, and how thick the haze is over the city (`apply`). |

## The wind

- **The wind is a set of numbers that all shaders share** (`wind`, `wind_pull`, `puff0` to `puff3`, `puffs` in `project.godot`), told by `_process` in `flutter.gd`.
- **Strength**: the wind blows the way the rain slants, as hard as the weather in `city.gd` says, drops before the enemies come (`rush.hush`), and is weak under a ceiling.
- **A gust** is a front that runs over the floor at 5 to 9 m/s, one every 34 metres, so the player sees the gust come (`gust` in `gusts.gdshaderinc`). The gust swells in a third of a second and dies down in two or three, and each gust has a separate strength, length and direction. Mist drifts with the same wind (`drift`).
- **No steady beat**: `lull` in `flutter.gd` makes the wind stronger and weaker and the front faster and slower, over about half a minute. `lull` goes by the metres that the gusts have run (`run`), because `clock` runs faster in a storm and under an Apache, and there the swells came every few seconds.
- **The front must not run faster when the wind is strong**: the seconds since the front came by would change at once when the player walks out of the storm into a room, and all cloth would jump.
- **The sound works out the same front** (`gust` in `sounds.gd`, with 34 metres, 0.13 and 0.14 written out once more, and `run`). A change to the front belongs there too.
- **What a gust does to cloth** (`sway` in `LOOK`; the user, 2026-12-31: "too jerky", not real, not natural). Before, the gust was there within 1.7 metres, and the whole strip leaned at once: up to 18 cm from one frame to the next in calm air, now 5 cm at most. `sway` is a weight on a nail in a wind that swells and dies down, worked out exactly, so no script has to remember where the cloth was: the cloth comes late, swings past the resting place once or twice and calms down. Long and heavy things swing slowly, short and light things fast.
- **A wave runs down a strip** because each block feels the gust 0.3 seconds later for each metre from the nail. The shader adds up the strip bit by bit from the nail down, so a bent strip never gets longer. Before, every block was laid out from the nail, and in the wind of a rotor single blocks were stretched to bars a metre long.
- **What still hits the whole strip at once** (`rough`): explosions, a KABOOM, a rotor, and the way a zombie runs.
- **An Apache** (`rotors`, `wind` in `gunship.gd`): while the Apache is still below the roof, the rotor draws all the air (`pull`) to the place where the Apache will come up. As soon as the Apache is over the edge, the wind turns round and presses everything away.
- **Pushes**: the wave of a KABOOM comes from `city.gust` as `pull`. `blast` is for explosions, called by `show_blast`: things fly away from the blast and swing back once. Four pushes at most, Apaches first.

## What hangs in the wind

- **All rows of hard little blocks**, and no script moves any of the blocks (but the cloth in doorways, below): the shader works out where each block hangs, from the block's own numbers (metres down from the nail, how light, any number, how long the whole thing is, less than 0 for a thing on a wall).
- **The wind presses cloth against a wall, and never into the stone**: the nail on a wall is 14 cm out, so the loose end may go 10 cm behind the nail. The nail on a parapet is 1.5 cm out, and there the loose end stays in front of the nail: the third number of a block on a parapet is over 1 (`edge`). With 10 cm everywhere, half of all strips on parapets ended as stumps. So look at a parapet AND a wall after a change to `into`.
- **`Hangs`** collects what hangs somewhere (`strip`, `chain`, `noose`, `sheet`, `tape`), and `hang` makes one MultiMesh of everything, one for each patch of eight cells. Use the dice in `Hangs`, never `randf()`.
- **What a theme has** is in `HANGS`, by the kind of wall. No red in there: blood is the strongest red there is.
- **Cloth with light behind** (`VEIL` in the alpha of the colour): only such cloth lets light through, and only from a lamp that stands low (`light`), or rags would glow in the light of lamps behind the wall.
- **The cloth in a doorway has weight** (`drapes.gd`; the user, 2026-12-30: the cloth "just perfectly lays back down, no physics"). The shader only knew where a body stands, not where a body came from, so the strips sank back like in syrup. Now each strip is a chain of seven points: a body and the gun before the chest push the points, the strips take on some of the speed, slide off, swing back past the middle, twist and hang still after some seconds. Sixteen strips at most on a floor, and only while a body is near, so the script costs little. The shader gets how far each point is from the resting place (`strips`), and adds the wind. The number of a strip stands before the point in the block's third number, which is a dice everywhere else.
- **A shot kicks the strip** (`kicks`) at the height of the shot. Before, a shot was a small explosion for all strips.
- **Nothing is solid, and nothing throws a shadow** (a lamp would draw the lamp's shadows again and again). Nothing hangs lower than a head where the player or enemies walk.
- **What hangs has to hang from something the player sees**: the nail is 14 cm in front of the wall, so `peg` puts an iron peg between wall and nail, and chains over a shaft hang from a beam of the tower (`lattice`). The suite `clings` follows every block back to the wall.
- **Where nothing may hang**: on a side of a wall where something glows (`faces` in `dressing.gd`), on a crate or on a ceiling. What hangs on a wall is in the group `hangs`, and `on` says what hangs on which cell, so that `clings.gd` takes everything down with the wall.
- **What has come down** (`falls`): the same blocks once more, and the shader lays the blocks out on the floor (`going`), chains fast and cloth slowly. The newest `HEAPS` stay there.
- **How big** (`custom_aabb` in `hang`): the engine only knows where the nails are, so `hang` says how big the whole thing can get.
- **Who pushes strips and chains aside** (`bodies`, `BODIES`): the player and the nearest nine bodies. The list comes from the mist (`wakes`). An empty place is 0 wide, and the shader stops there: before, every empty place pushed whatever hung low on floor 1 (the only floor at height 0) away from the middle of the world, and the strips on the parapets lay level and stiff.

## Rags and hair on zombies (`dress` in flutter.gd)

- **A zombie has rags or hair, never both**, because each is one more draw. All zombies of the same look share one MultiMesh, drawn up to `NEAR` metres.
- **Rags hang on the chest, hair on the head**, so whatever is shot off goes without rags. Rags have the zombie's own dye, paler than the shirt, or nobody sees the rags. Rags trail behind a zombie who runs (`going`).

## Fog

- **The haze over the city's first 64 metres** is `volumetric_fog_density` and `volumetric_fog_emission` in `city.gd`. `through_air` in `kaboom.gd` goes on from there, so the skyline stands in the same air as the floor.
- **`mist.gd` adds what is on this floor only**: thicker air in rooms (`AIRS`, by kind of wall), so a lamp has a glow, a zombie before a lamp is a black shape, and moonlight falls through every hole in shafts. And mist that lies on the floor.
- **What moves the mist**: every body pushes the mist aside and leaves a wake, a blast sweeps the mist away for some seconds (`sweep`), rain beats the mist down, and a KABOOM blows all of the mist away (`swept`).
- **Blood in the air has the same fog as everything else** ([stains](stains.md) says why).
- **Fog knows nothing of a light's picture**, so a church window's light counts next to nothing in the fog (`light_volumetric_fog_energy`), or the fog would be white.
- **The moon** counts six times in clear air, and less the thicker the haze is, or the haze is a white wall.
- **Pictures of fog** need some 60 frames before each picture (`shot` in `film.mjs`), because the engine smooths fog over many frames. All fog together costs 0.1 to 0.2 ms.

Only a nearby body crossing a veil makes a rustle. `parts` also tests sight lines, so keep playback in the loop over moving bodies. Falling links and cloth sound on the same timer as the visible landing.

`gusts` checks the nearest hanging chain, tape and rag using the nails left in `on`. Check a single nail per patch cell at intervals. The Apache draws air in from the first pull at 0.45 s.

After a body crosses a doorway, up to two quieter slaps follow the loose ends back past the middle. Shots flap the cloth at the hit. `--fight=hinges,plastic` checks both materials.
