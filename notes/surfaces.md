---
paths:
  - "game/paint.gd"
  - "game/laid.gd"
---

# What everything solid looks like: the one shader for the world, and what floors and walls are laid out of

- **One shader for everything** (`paint.gd`), a ShaderMaterial that has a StandardMaterial3D's names (`albedo_color`, `emission`, `emission_energy_multiplier`, `metallic`, `roughness`), so whoever sets those on one needn't know. A second shader would cost the browser 50 to 600 ms the first time it's drawn, and whatever comes to lie on the world later (blood that stays, light that stops at walls, a skyline to reflect) would have to go into both. Its three places for those say NEXT. Bodies are in it too (`body()`): there the alpha of each corner says what it's made of (`tint.gd`), and everything is worked out from where on that part you look, so nothing crawls when they move. A new variable needs `@export`, or `duplicate()` forgets it. The same goes for a whole number given to `set_shader_parameter` for a `float`: every floor was white. Use `sets`, with `1.0` and not `1`.
- **Every theme has a floor of its own** (`laid.gd`, `OF`): flagstones, poured concrete, setts, timber mats, carpet, tiles, fire bricks, marble, a dance floor, earth, clay, steel plates, asphalt, boards. And what's around it is cut stone, brick or one big piece. The graphics chip draws each once into two pictures: colour and how rough, slope and how high and how much metal. That happens when somebody first asks for a floor (`ground_of`, `rock_of`), takes less than a frame, and four floors' pictures are kept.
- **Single things** (`Paint.thing`: scenery, guns) are laid out of something too: worn stone, steel that rusts, timber along the grain, leaves, gunmetal. `guess` goes by colour and shine; say it yourself where that's wrong (`paint(color, shine, "worn")` or `stuff` in `dressing.gd`). Their first block begins at the corner of each box, and the edges of every box are worn and round, because the shader knows how far it is to them: a box alone or among copies by its own corners, and one inside a merged mesh because `merge` writes that into UV, UV2 and the tangent. Whatever is made of many small blocks but is one thing (the headstone in your grave) needs `edge = 0`, or it looks like a tiled bathroom. `built` is for the bodies of walls, whose stones go on from cell to cell.
- **What's drawn together**: `ink` puts everything that differs only in colour (`alike`) into one batch per eight cells. Each further kind or shine is one more draw for each of them, so don't invent shades of shine.
- **Make a new one, or change one,** as a function in `LOOKS` that says for one block of 3 cm what's there. Large shapes first, then chips, then dirt. 64 blocks are a cell, so whatever you lay has to divide that, or its seams don't meet the walls. The picture repeats after 1,024 blocks, 512 for walls, so ask `grain`, `hills`, `patches`, `cracks` and `rnd`, which wrap round. Whatever has spread or run goes through `patches`, which is in blocks of two: smooth edges look as if they were from another game. `LOOKS` is plain GLSL, no `long`, no `cast`, no `?:` between two `Spot`s, and no function may use a uniform's name for one of its own.
- **Colours**: about as bright on average as `base`, which is the theme's `ground`, or zombies get harder to see. Blood has to stay the strongest red, so rust and brick are brown. Metal over 0.4 is black wherever no lamp shines on it, because there's nothing to reflect yet.
- **How the blocks stay sharp and still don't flicker**: the pictures are read smoothly but only over the width of one pixel, with `textureGrad`, and further off the graphics chip's own smaller copies take over. That's better than any `floor()` in the shader, and three reads are cheaper than one random number.
- **What stands near** (`Laid.about`) is one dot for each cell, smoothed by the chip: dirt along walls and into corners, earth around graves, and puddles on floors where it rains (`wet`). It comes with the material the mason makes for his own floor. It says where the walls were when the floor was built, so a crate's dirt stays when the crate has gone.
- **What stays and what moves**: the pattern lies where the world is, so floors made of many slabs have none of their edges. On something that flies or turns it would crawl, so use `loose()`, as the gravity gun's headstone does.
- Never bake in GDScript: a floor's picture would take seconds. Without a graphics chip (tests) the pictures stay empty, but the shaders are still read, so a mistake in them shows as `SHADER ERROR` in any suite.

## Files

| File | What it does |
|---|---|
| `game/paint.gd` | The material everything solid is made of, and its shader. |
| `game/laid.gd` | What each floor and wall is laid out of, block by block, drawn once by the graphics chip. |
