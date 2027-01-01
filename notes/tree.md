---
paths:
  - "game/nails.gd"
  - "game/yew.gd"
  - "game/knacks.gd"
  - "test/test_graveyard.gd"
---

# The dead tree: what lasts from one climb to the next

The user (issue 7): the tree mostly unlocks options, with one branch for each build, and could look like a graveyard of the player's past runs, where each death adds a stone and earns something to spend. A tree that mainly made the player stronger would make the early floors boring. The most important thing to keep: the tree gives more to choose from, and hardly any strength.

## Files

| File | What the file does |
|---|---|
| `game/nails.gd` | What hangs on the tree and what each thing costs, the coffin nails, the file, what a climb pays, the kits and the changed prices. |
| `game/yew.gd` | The place: the tree behind the player's grave, the gravestones of the climbs, the axe, the words on the display. |
| `game/knacks.gd` | What the new upgrades, sodas and the twists BAD GAS and GLASS BONES do. |

## Add something

- **A new thing on the tree** is a line in `ALL` (`nails.gd`) and a picture in `shape` (`yew.gd`). `after` names what has to hang there first, always on the same branch. The place comes from that alone (`lays_out`): beside each other what needs nothing, and under each thing what needs the thing. A new branch also needs a place in `LIMBS`.
- **A new upgrade** is also a line in `perks.gd` with `grown = true`, and **a new twist** a line in `TWISTS` (`floors.gd`) with `grown = true`. Without `grown` an upgrade or a twist is open from the first climb, and that is right for most new things.
- **Everything that was in the game before the tree** is open from the first climb: 22 upgrades, 5 twists, every gun and soda. New guns and floors stay open as well, unless there is a reason.
- **What the player can do with something found on a floor** can hang there too: the branch WINGS (the user, 2026-12-31: "put the wings on the skill tree") brings beats, a dive and a gust for a gargoyle's wings, and `wings.gd` asks `Nails.has`. Without the branch the wings still have to be worth taking.
- **Two things for everything on 3 and 4, and for the hook** (the branch POCKETS; the user, 2026-12-31: "there should be stuff for every single consumable, including the zip line. things that improve consumables, and things that add to the consumables"): the lower thing of each pair makes the consumable better, the upper thing adds something new. What each does is in [pockets](pockets.md). A new consumable needs two lines in `ALL` and a line in `pocket` (`yew.gd`); the suite counts.
- **TWO ARMS** on THE BUTCHER: a second brute's arm, see [graft](graft.md).
- **What an upgrade does** is a function in `knacks.gd`, called with one line from where the effect happens. `player.knacks` is there for every player.

## Nails

- **What a climb pays** (`PAYS`): one nail for each cleared floor after floor 1, two for each floor reached for the first time, one for a job, three for a boss, five for getting out, two for the first death ever. Floor 1 alone pays nothing, so dying there again and again is worth nothing.
- **How fast:** a player who dies on floors 3 to 6 brings home 2 to 10 nails, and nothing costs more than 7. The whole tree costs some 205 nails, 26 to 45 climbs.
- **A player who leaves in the middle of a climb** (`quit` in `arena.gd`) gets the nails so far, and a stone.
- **A friend who joins on floor 5** is only paid from floor 5 on (`since`), and gets no record for floors that others have climbed.
- **Help from the console** (every command that is not in `HARMLESS`, `console.gd`) makes the climb worth nothing.

## Saving

- **The file** is `graveyard.cfg` beside the settings, saved like the settings (`Settings.saves`). Whatever is broken in the file counts as missing.
- **Nothing is saved** (`real`) in tests, in pictures and in things to try. After `tree` in the console nothing is saved either, until the app starts again or `tree real`, but the tree of the console stays through deaths, so that the player can try a kit.
- **Start over:** three blows with the axe beside the tree, within five seconds of each other. Everything is gone: nails, stones, records.

## With friends

- **Every player has a tree alone.** Coffins, sodas, prices and kits belong to one player anyway, so different trees never meet.
- **Twists are the leader's**, because everybody has to see the same two gravestones. The leader says at the end of each floor which twists of the tree are open (`clear`), and `state` tells a late friend (`Floors.grown`). `is_offered` in `coop.gd` refuses every other way.
- **BAD GAS:** every machine shows the body swell and burst and hurts the machine's own player, but only the machine of the player who killed the enemy hurts enemies.

## The place

- **Two steps** (`near`, `view`; the user, 2026-12-31: "hard to see the tree, see the upgrades, read the text", and the tree will hold far more one day): first the whole tree with a sign on each branch, which says how much is the player's and how much the player can buy. A click leads up to one branch. There the other branches are gone (`twigs`), a lantern shines, the city behind is out of focus (`soft`), and each thing has a tag with name and price. A and D lead to the next branch, Esc back. The eyes fit every branch alone, however much hangs there, and the words stand beside the branch, or below a wide one (`is_wide`).
- **What needs something else first hangs on the chain of that thing, under a padlock** (`hangs`; the user missed a "visual indicator"), and is made of iron. With the last nail the padlock springs off, the chain glows, and the thing gets a colour. With the mouse on a locked thing, everything that has to come first lights up (`needed` in `sways`).
- **Every sign is nailed to wood** (POCKETS once hung in the air), and the suite looks for that wood.
- **Dark mist stands behind the tree** (`mist`), or lit windows shine between the things.
- **Behind the player's head** (`STANDS`), and the player walks around the tree and looks back: behind the tree lie the grave, the fence, the tower, the sky and the moon.
- **The light** (`LIGHTS`): cold lamps behind the crown draw the edges, light from the front gives everything a colour, and each branch has a lantern. Every bought thing has a candle.
- **No orange walls** (`goes_down` in `city.gd`): the shader of the towers paints the glow of the streets on every wall near the ground, for a player who looks down from the tower.
- **The name of the game** goes up on the ropes meanwhile, or the letters hang in the crown.
- **Only before a climb and after a climb** (`bars` in `pages.gd`; the user, 2026-12-31): in the pause of a running climb there's no tab, and `tree` in the console shows no tree.
- **The way there** is the tab THE DEAD TREE, a door and no page (`door` in `pages.gd`), so `names` stays the list of pages. The tab glows while the player can pay for something. Who has set VIEW MOVEMENT to nothing is there at once.
- **Built when the player first goes there**, hidden otherwise: no frame and no light is lost in the menu.
- **What a thing does** stands on the display for the thing under the mouse (`says`).
- **THE HANGED MAN** starts with the rope and nothing else on purpose: a kit costs something, so no kit is the right choice every time.

## Sound

`--fight=yew,knacks` checks the nail and the last blow, the axe, the held breath, the heavier shot and BAD GAS. Each machine plays the tearing skin. Keep `meat` on the blast for the wall damage and friends.
