---
paths:
  - "game/film.gd"
---

# How colours come out, and how dark the game is

After the renderer's own film look (AgX) a table for each theme decides what becomes of every colour. The most important thing to keep: blood is the strongest red there is, and nothing else may come out as blood.

## Files

| File | What the file does |
|---|---|
| `game/film.gd` | The film look: what becomes of every colour, for each theme, and how the look slides from one floor to the next. |

## From a colour to the screen

- **AgX** (the renderer's tone mapping) turns whatever is bright white in the middle and leaves the colour around the middle: a glow of energy 1 has colour, a glow of 3 is nearly white.
- **A table for each theme** (`table`, `grade` in `film.gd`): 32 steps of red, green and blue, made on another thread. The table pulls lit things towards the theme's `lamp` and dark things towards the theme's `shade`, gives back the colour the film took, and leaves blood alone but redder.
- **Strong colours** (neon, acid, signs) mostly keep the colour (`strong` in `grade`), also on the gallows, where hardly any other colour is left.
- **The two colours of a theme** are `lamp` and `shade` in `floors.gd`. `apply` in `city.gd` tones the air, the moon and the haze with `shade`, which does most of the work.
- **From floor to floor** (`turn_to` in `film.gd`, `look_about` in `city.gd`): one table slides to the next while the player climbs the stairs. Only the stairs count (`goes_up` in `arena.gd`), never the height: a walkway of a rig is as high as the middle of the stairs, and the whole picture would get the colours of the next floor.
- **Without a theme** (`YOURS`): the player's grave, and the morning after the way down.
- **The menu asks for the grave's table in every frame** (`clear_eyes` in `grave.gd`), because `apply` in `city.gd` doesn't run there and tables come from another thread. When the user switched to another app while the game loaded, the menu kept the empty first table of two steps: everything dark was black, and everything bright burnt out (2026-12-29). Loading waits for the grave's table, too (`warmup.gd`).
- **Lightning** has a separate table (`STARK`, [lightning](lightning.md)).
- **Always on**: glow, adjustments and a table, or everything compiles again. Exposure stays 1 (but for the flash of a KABOOM), because materials that read the screen would get the exposure twice.

## Blood, and what must not look like blood

- **Bright blood** (`spilled` in `film.gd`): next to a lamp or an explosion AgX makes blood orange and then pink. So `spilled` works out what a colour was before AgX, and what was red and nothing else is made red again.
- **The slider for brightness** (`sees`): `spilled` depends on the slider, so the tables are worked out again once the slider comes to rest. Without that, blood is brown next to every explosion on the bright half of the slider.
- **Blood behind haze** (`dusty` in `grade`): paler and still red. Haze takes as much from green as from blue, and rust and brick always have more green, so the two stay apart.
- **Rust** (`grade`): what's nearly as red as blood (brick, rust, dark wood by lamplight) becomes rust.
- **Never paint a floor, a wall, a machine or a lamp in a red without some yellow**: coffins of dark brown wood, the soda machine and the red lamp of the drill all came out as blood.
- **Wood** is no darker than `6e502e`, or `50422a` where wood has to be dark: in a dim corner the table can't tell a dark brown from blood, because the table's first step of green is wider than what's left of the green.
- **Fire in a shader** is orange from half as much green as red, and `0.8, 0.11` is blood. Colours in a shader are as on the screen, not as light ([surfaces](surfaces.md)).
- **Bright blue or green that has to stay blue or green**, like the names over coffins, goes in with 1.6 times as much of the colour (`vivid` in `shop.gd`).

## Darkness

- **From lamp to lamp** (`apply` in `city.gd`, `MOONLIGHT` in `arena.gd`): hardly any light reaches everywhere, and the lamps are stronger instead, so the player goes from lamp to lamp.
- **`air` of a theme** (`floors.gd`): how many times the light that is everywhere, for themes with dark walls and floors (the boilers, the catacombs, the offices, the greenhouse, the club, the gallows). Without `air` 80 to 90% of the picture there is black, and the player can't tell a door from a wall three metres off. `air` doesn't count on a floor the player has come back to in the dark.
- **No enemy is lost in the dark** (`sheen` in `player.gd`): a light of the player's that only falls on enemies and on the player's own gun and arms (the layer `SEEN`), up to 11 m. Off on dark floors.
- **Anything new that attacks the player** and isn't made by `make_enemy` needs `show_in_the_dark` (`arena.gd`), or `sheen` doesn't fall on the attacker.
- **No stripes in dark gradients** (`use_debanding` in `project.godot`, issue 86): the last step of drawing adds noise of less than one shade, always the same at the same place of the screen. Around the moon there were ten rings from top to bottom of the picture, one shade apart, and now there is none. In the darkest corner no dot changed by more than 2 of 255, and the noise only shows with the contrast raised tenfold.
- **More about lamps, shadows and fog** is in [light](light.md).
