---
paths:
  - "game/paint.gd"
  - "game/laid.gd"
  - "game/boxes.gd"
  - "game/light.gdshaderinc"
---

# Surfaces: the one shader for the world, and what floors and walls are laid out of

Everything solid is made of one shader (`paint.gd`), and floors and walls are laid out of blocks of 3 cm in two pictures (`laid.gd`). Blood on surfaces is in [stains](stains.md), light in [light](light.md), reflections in [reflections](reflections.md), holes in [holes](holes.md).

## Files

| File | What the file does |
|---|---|
| `game/paint.gd` | The material everything solid is made of, and the material's shader. |
| `game/laid.gd` | What each floor and wall is laid out of, block by block, drawn once by the graphics chip. |
| `game/boxes.gd` | The boxes everything is built of: solid boxes, what each layer stops, meshes and materials that everybody shares, and many boxes drawn as one thing. `arena.gd` extends the file, so the whole game says `Arena.mesh_box`, `Arena.glow` and `Arena.batch`. |
| `game/light.gdshaderinc` | Colours as on the screen into light, and back. In every shader. |

## The rules here

- **One shader for everything**: add to `LOOK` in `paint.gd`, never make a second shader for something solid. A second shader costs 50 to 600 ms the first time the shader is drawn, and whatever comes to lie on the world later (blood, light that stops at walls, reflections) would have to go into both. The only exception is made by the game: `near.gd` takes the text of `paint.gd` and adds one line, for what the player holds near a wall ([player](player.md)).
- **Every `fragment()` ends with `ALBEDO = to_light(ALBEDO)`**, and the same for `EMISSION` and `RADIANCE` (`light.gdshaderinc`, included at the top of every shader). What a shader reads from the picture so far goes through `to_screen` first. Without both, everything comes out pale and much too bright, because in the game's shaders colours are as on the screen, and Forward+ wants light.
- **A script hands a colour to a shader as plain numbers** (`Paint.raw`, or a `Vector3`), because the engine turns every `Color` into light without being asked: with a `Color` the wall came out twice as dark. A `StandardMaterial3D` does all of that alone, but needs `vertex_color_is_srgb`.
- **A new variable in `paint.gd`** needs `@export`, or `duplicate()` forgets the variable. Settings go through `sets`, with `1.0` and not `1`: a whole number given to `set_shader_parameter` for a `float` is forgotten too, and every floor was white.
- **Never change a shared mesh or material** (`mesh_box`, `matte`, `glow`): `duplicate()` first.
- **No baking in GDScript**: a floor's picture would take seconds. Without a graphics chip (tests) the pictures stay empty, but the shaders are still read, so a mistake in a shader shows as `SHADER ERROR` in any suite.

## Which material

- **A `Paint` has the names of a StandardMaterial3D** (`albedo_color`, `emission`, `emission_energy_multiplier`, `metallic`, `roughness`), so code that sets the names needn't know. Only what is drawn without light (the moon, steam) is still a StandardMaterial3D.
- **From `boxes.gd`**: `plain`, `glow`, `matte` (a thing of that colour, laid out of what `guess` says), `coat` for things painted block by block (doors, crates, the iron coffin, a headstone) with a separate fine worn grain, `flesh` and `made_of` for bodies. The letters are made of the same shader.
- **`cloth`** (`sewn`) is `coat` without the grain, for the arms and legs of the player and friends: with chips of stone in the cloth a sleeve looked like a camouflage net.
- **Bodies** (`body()`): the alpha of each corner says what the corner is made of (`tint.gd`), and everything is worked out from where on the part the player looks, so nothing crawls when bodies move.
- **Ice** (`frost`; `ice.gd` cuts the plates): what lies deeper than the surface is looked up where the line of sight is 5 cm further down, which gives the ice depth without being see-through.
- **Single things** (`Paint.thing`: scenery, guns) are worn stone, steel that rusts, timber along the grain, leaves or gunmetal. `guess` goes by colour and shine; name the material where the guess is wrong (`paint(color, shine, "worn")` or `stuff` in `dressing.gd`).
- **Walls** (`Paint.wall`, `built` in `dressing.gd`): the stones go on from cell to cell.

## Edges and things that move

- **The first block begins at the corner of each box**, and the edges are worn and round, because the shader knows how far away the edges are: from the corners of a box that is alone or among copies, and from UV, UV2 and the tangent for a box inside a merged mesh (`merge` writes the distance there).
- **Many small blocks that are one thing** (the headstone in the player's grave) need `edge = 0`, or the thing looks like a tiled bathroom.
- **The pattern lies where the world is**, so floors made of many slabs don't show the slabs' edges. On something that flies or turns the pattern would crawl, so use `loose()`.
- **Where a thing's pattern begins** (`other` in `vertex`) may only depend on the thing: the size, the side and the number of the copy, never on how the thing is turned in the world. The size is rounded to half millimetres with an odd offset, or a box whose size lies right between two steps jumps between two patterns while the box turns (the eyeball on the MOUSE slider; the user). With the world's `up` the pattern jumped in every frame while the shooting target rocked (issue 70).
- **Sharp blocks without flicker**: the pictures are read smoothly but only over the width of one pixel, with `textureGrad`, and further off the graphics chip's own smaller copies take over. Better than any `floor()` in the shader, and three reads are cheaper than one random number. The chip takes up to 16 looks along a floor seen at a flat angle (`anisotropic_filtering_level` 4), so on a floor the blocks blur from some 24 m on instead of 12 (worked out for 1,200 lines). That costs nothing: with 4 and with 16 looks the chip took the same 3.2 to 4.6 ms at five places, and the picture flickers as little as before (2026-12-30).

## Nothing may flicker while the view moves

- **Two faces in exactly the same place flicker**: the chip shows now one face and now the other. Every theme had 200 to 6,500 such pairs (pipes, door frames, trims; the user, #56). So `hair` in `boxes.gd` draws each box of a batch 0.1 to 1.5 mm too big, small boxes more than big boxes, and the suite `flush` looks for pairs down to 4 cm². A pair in `flush` means that something is drawn twice or that a mesh doesn't go through `batch`.
- **`hair` only helps by chance when two boxes are meant to lie in one plane**, so give one box 2 mm more. A thin box grows less, and once every box of 8 mm grew by the same: the teeth of the zombie on the target came and went with the mouth (the user, twice), and `flush` was looking at nothing under 80 cm².
- **Parts that are not in a batch each get a separate hair** in one central place: body parts in `part` (`enemy.gd`), what bodies wear in `prop_mesh` (`bodies.gd`), the Choir's knots in `piece` (`wheel.gd`), the iron coffin's chunks in `weld` (`mech_look.gd`). `-- flush THINGS` looks at every enemy, gun, pocket item, the menu and the knobs (the parasite's eye in the host's belly, straight elbows; the user).
- **`INSTANCE_ID` is only true for copies**: for a single thing the number is the engine's turn of drawing, so equal boxes swapped patterns when something came into view. `which` in `paint.gd` is 0 for a single thing. The shader knows a copy by the corners of the metre-wide box: for a copy the engine's `NODE_POSITION_WORLD` is the place of the copy, and with that question every copy had the same pattern, and the headstone in the grave was striped. So single things of the same size look the same: use a batch when the things should differ.
- **To see flicker**: `await row("name", 8, looks)` in a scene for `film.mjs` ([measuring](measuring.md)).

## Drawn together

- **`batch` draws many boxes as copies of one box.** `ink` puts everything that differs only in colour (`alike`) into one batch per eight cells. Each further kind or shine is one more draw for each batch, so don't invent shades of shine.

## What floors and walls are laid out of (laid.gd)

- **Every theme has a separate floor and parapet** (`OF`), and the graphics chip draws each once into two pictures: colour and how rough, slope and how high and how much metal. That happens when the game first asks (`ground_of`, `rock_of` in `builder.gd`). Four floors' pictures are kept (`KEEP`).
- **Pictures are painted over, never made in a fight**: a new picture waits 5 to 11 ms for the graphics chip, and painting a floor in one go takes up to 12 ms. So five pairs are made while the game loads (`spares`), a floor paints over a pair that no material shows any more, a strip in each frame (`goes_on`), and the mason waits until the floor is painted.
- **What stands near** (`about`) is one dot for each cell, smoothed by the chip: dirt along walls and into corners, earth around graves, and puddles on floors with rain (`wet`). The dots say where the walls were when the floor was built, so a crate's dirt stays when the crate has gone.

## A new look, or a change to a look

- **A function in `LOOKS`** says for one block of 3 cm what is there. A new look also needs the name in `KINDS` and a `case` with the same number, and pieces that shouldn't lie quite level need a line in `lean`. Large shapes first, then chips, then dirt.
- **The size of a stone or tile has to divide 64** (64 blocks are a cell), or the seams don't meet the walls. The picture repeats after 1,024 blocks for floors, 512 for walls and 256 for single things, so ask `grain`, `hills`, `patches`, `cracks` and `rnd` with `wrap`, which go round.
- **Whatever has spread or run** goes through `patches`, which is in blocks of two: smooth edges look as if from another game.
- **On floors that shine each block leans more than elsewhere** (`lean`), or the reflection of a lamp is a smooth round spot, the only smooth thing in the picture.
- **Plain GLSL**: no `long`, no `cast`, no `?:` between two `Spot`s, and no function may use a uniform's name for a variable.
- **Colours**: about as bright on average as `base`, which is the theme's `ground`, or zombies get harder to see. Blood has to stay the strongest red, so rust and brick are brown. Metal over 0.4 is black wherever no lamp shines on the metal, because hardly anything else reflects.
