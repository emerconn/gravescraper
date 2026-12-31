---
paths:
  - "game/pools.gd"
  - "game/clots.gd"
  - "game/bleeds.gd"
  - "game/stains.gd"
---

# Stains: blood on floors, walls and the outside of the tower

Blood on the floor is painted into a picture (`pools.gd`), blood that sprays lands as small blocks (`clots.gd`), blood and soot elsewhere are flat marks (`stains.gd`), and the tower bleeds on the outside (`bleeds.gd`). Blood has to be the strongest red in the game. Issue 39.

## Files

| File | What the file does |
|---|---|
| `game/pools.gd` | The blood on the floor: painting drops into the floor's picture, letting blood run and dry, boot prints and trails, and what a floor recalls. |
| `game/clots.gd` | Blood that lands: up to 262,144 small blocks that fly, stick, slide, drip and dry, all worked out by the graphics chip. |
| `game/bleeds.gd` | The blood that runs down the outside of the tower, below every floor. |
| `game/stains.gd` | Blood and soot on walls, crates and stairs: the marks and the look of a mark, drops in the air until the drops land, wounds that pump, and the crater of a body that hits a wall. |

## Who gets a stain

- **`splat`** (`arena.gd`) gives every red stain on the floor to `lands` (`pools.gd`). Soot, acid, and blood on walls, crates and steps stay stains (`sticks` in `stains.gd`), 500 at most, the oldest go first.

- **Never in the air** (issue 60): `sticks` asks `shown` (`clings.gd`) for the place where the player sees something, and without such a place there is no mark. A mark knows the wall or crate underneath (`cells`), goes along when the wall falls (`sheds`), and the shader leaves out what lies over blocks that are gone (`is_bare`). The shader knows the holes of the player's floor only, so on the next floor `strips` takes blood off.
- **A solid box bigger than the look** is the cause of every such complaint: use `hard` (`boxes.gd`) with boxes as the player sees the thing, never one big box.

## Blood on the floor (pools.gd)

- **One picture of the floor from above**, a dot for every 12 cm, red for how much blood lies there and green for how fresh the blood is. The graphics chip paints each drop into the picture (`DROP`), and three times a second lets the blood run into the neighbouring dots and dry (`RUN`), downhill when the floor leans.
- **The shader lays the picture over the floor** block by block (`bled` in `paint.gd`): the seams fill first, a pool covers the stones, and blood dries from the edges.
- **Boots** that step into a fresh pool leave prints (`treads`), and enemies without legs, limbs and the heap draw trails (`drags`).
- **The main thread can't read the picture**, so `wet` keeps a rough map for the boots, and `fell` writes down every stain for the day the player comes back (`recalls`; `memory.gd` keeps the biggest 220).
- **A trap in the engine**: after `blit_rect_multi` with two pictures (`laid.gd`) the second picture stays attached, and every later `blit_rect` is cut off at the size of that second picture. Blood vanished in the seconds after a wall was laid out. So paint with `blit_rect_multi` and an equally big `spare`.

## Blood that lands (clots.gd)

- **Whatever `gush.gd` throws** also throws small blocks (`pour`; `LEAVES` in `gush.gd` says how many for each kind), which land on floor, walls, crates, gratings, railings and enemies and stay there.
- **The graphics chip does all of the work** in one compute shader (`WORK`): three jobs a frame, first sorting the floor's boxes into cells (only when a box has changed), then throwing the new blocks, then moving all blocks and writing the blocks in view into the buffer of an indirect MultiMesh. So the main thread can't know where a block is, and pays 0.06 ms a frame however much blood there is.
- **What the blocks hit** are the floor's real collision boxes (`looks`, once every 1.5 s, and right after `soon`), so whatever `arena.box` builds counts without being told, and blood on a crate that breaks falls down. Walls and crates are what the player sees of each (`skin` in `clings.gd`), because the solid box of a pew is mostly air, and the chip looks into the picture of the holes (`is_gone`), so blood lies in a hole and falls when the blocks go. Gratings and railings are solid boxes for the physics, but bars for the blood (`meets`), or blood would stick to thin air.
- **When something solid goes or moves, call `soon`** (`let_fall` does): blood kept the shape of a sunken coffin in the air for more than a second. The chip lets a block fall as soon as nothing holds the block (`is_held`), and cuts a trace that runs over a hole.
- **A block** flies, slides down a wall and leaves a trace (the block and the trace are one long box), hangs as a drop and falls, lies, or rides on an enemy's head or chest (`dresses`, the 12 enemies nearby). The chip knows every single block of the head and the chest (`tells_blocks`, `rows`; `lands` and `is_flesh` in `WORK`): a drop flies on through the empty corners of the box and lies on the first block, and falls off when that block is gone. Blood on the whole box hung in the air around a boss, whose chest is more belly than box (the user, floor 5). A cut goes through the middle of blocks, so a cut part drops all blood (`holds`). An explosion throws the blood off again (`blast`). A deep fresh pool takes the blocks that lie in the pool.
- **Landed blood takes over whole blocks of the floor or the wall** (`BLOCKS`; the user, 2026-12-27: lighting and blood weren't "blending together well"): the same grid of 3 cm, flat, with the slope of the stone, the red of the pools, and the light of the floor. Not loose flakes at any angle and in any red: the floor after a fight looked strewn with confetti. One in five of the bigger flakes still sticks up.
- **Blood has the same haze and the same shadows as the stone** (the user, 2026-12-29: blood looked "not real", "a different element, not part of the world"): landed blood, jets and drops once skipped the haze, because under blue mist the film turned red into rust. Now `dusty` in `film.gd` keeps blood behind haze a pale red. Far blood that skips the haze is bright red or black before a pale wall.
- **How many** (`MOST`): the newest blocks take the places of the oldest. Beyond 9 m only some of the blocks are drawn, but bigger, and of the blocks that lie there only some from 5.5 m on: further away the pools show the blood, and many flakes look strewn. Each block has three sides, always the three sides that the player sees.
- **What landed blood costs** (2026-12-28, an explosion in a crowd, 200,000 blocks, some 60,000 in view): 0.65 ms of the chip, nearly all of that lamplight on the blocks 6 to 12 m away. What saves nothing: leaving blocks alone that lie still, no `discard`, no blood beyond 12 m, and no blood in the reflections. What saved a quarter is in [reflections](reflections.md).
- **To see all of this without a window** use `film.mjs`: `_process` gives the chip work in every frame, drawn or not. A mistake in `WORK` says `SHADER ERROR` only there, because the suites have no chip.

## The tower bleeds (bleeds.gd)

- **`leaves` (`pools.gd`) tells the outside of the tower** about every stain (`takes`), and the more blood on a floor, the more streaks run down the wall below that floor's edge (`many`, 44 at most), nearest to where the blood lies.
- **The streaks of all floors the player has been on** hang there, laid out anew whenever the tower gets the outline of another floor (`moves_in`, called by `raise_to` in `city.gd`). Never work out the outline in `bleeds.gd`: the tower changes some seconds after the floor, and all blood hung in the air.
- **The wall a player falls along** (`facade.gd`) has a copy.
- **One draw for all streaks**, and the shader cuts each streak into drips of different length.

## Sound

- **`blood_floor`** (`blood_lands` in `stains.gd`) comes from the first nearby floor hit of a spray, in `stain` or in the downward ray of `drip`. The next 155 ms of drops belong to that slap. No extra rays or network messages.

Use the existing hits in `blood_lands` to place clot patter and drips, including after blood falls through a gap. No readback from the graphics chip. The stronger floor slap keeps a separate limit.
