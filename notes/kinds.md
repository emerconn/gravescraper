---
paths:
  - "game/floater.gd"
  - "game/downpour.gd"
  - "game/gargoyle.gd"
  - "game/orb.gd"
---

# The bloated, gargoyles and spitters

Three kinds that extend `enemy.gd` and have every body part. More kinds: [parasite](parasite.md), [crows](crows.md), [rituals](rituals.md) (summoners, necromancers, friendly zombies), [brute](brute.md), [heap](heap.md).

## Files

| File | What the file does |
|---|---|
| `game/floater.gd` | The bloated: fills up with gas, floats after the player, bursts. |
| `game/downpour.gd` | The acid that comes out of a floater, and the pool the acid leaves. |
| `game/gargoyle.gd` | The statue on the walls that moves when the player looks away, dives at the player, and is raw flesh under the stone. |
| `game/orb.gd` | Spitter acid, and how a spitter spits or throws. |

`together` in `arena.gd` says how many of a kind come at once.

## Floaters

- **The point** is where floaters are when floaters burst: a shot in the belly makes a hole that pushes the floater away (`wound`, `vent`), enough holes burst the floater (`go_off`), and the acid (`downpour.gd`) hurts everybody below, the player too.
- **When a floater floats** (`floats()`): floaters are ordinary zombies until the floaters are full (`air`). Then the floater's own movement takes over, and anything that would make a floater walk, crawl or fall over only pushes the floater (`drift`). Everything else, from the grave to the ragdoll, is `enemy.gd`.
- **Over the player** a floater bursts without a shot after `FUSE`.
- **The safe way** (`leaking`): a deadly headshot empties the floater instead, for when the floater is already above the player. Emptied floaters (`empty`) can be raised and then only walk.
- **In a KABOOM** (`swept`) a floater burns up without raining on the player: acid would be the player's own fault for picking up a power-up.

## Gargoyles

- **Stillness is the whole fright** (`is_watched`): while the player looks at a gargoyle on the wall nothing about the gargoyle may move, not even the wings. With friends, no player may see the gargoyle move (`look_at_statue`, `watchers`).
- **`mood`** says what a gargoyle does. Only on `ground` does `enemy.gd` move the gargoyle.
- **The warning** (`WAKES`): a gargoyle always warns the player before the dive, longer when the player isn't looking (`BEHIND`).
- **Stone first** (`crust`): takes all damage before `health`, and hardly grows after floor 15 (`HARDEST`). Zombies up there die of lost parts, but stone can't lose anything, and a gargoyle on floor 102 couldn't be killed.
- **Don't carve the gargoyle before `shed`**, which swaps every part for the part's raw twin (`gargoyle_raw` in `bodies.gd`).
- **No wall, no perch** (`pick_perch`): finds the walls around the player. Without any wall the gargoyle stays on the ground, so a gargoyle can't keep a floor from ending.

## Spitters

- **Acid is slow enough to dodge** (`SPIT` in `orb.gd`). Now and then a spitter throws a lump of the spitter's own body instead (`THROWS`). A hit while the spitter gets ready spoils the shot (`spoil`).
- **A dodged orb** (`missed`) is for the enemy behind the player ([dodge](dodge.md)). An orb from a spitter that a player holds by the throat is for the other enemies (`at_enemies`).

## A new kind of enemy also needs

- **A line in each table of this list:** `KINDS` in `enemy.gd` (health, speed, points) and the pitch of the voice there, `MAKES` and `RARE` in `arena.gd`, `BUILDS`, `SKINS`, `TURNS`, `SHIRTS` and `VARIES` in `bodies.gd`, the face in `faces.gd`, `TONES` in `innards.gd`, `BY` in `epitaph.gd`, `KG` in `crane.gd`, `LIVES` in `debt.gd`, `KINDS` in `haunt.gd` together with `tower.html`, `body_of` in `bulk.gd` and the outline in `shock.gd`. The voice belongs to Codex (`foley.gd`).
- **Lists that ask who is a usual zombie** take `COMMON`, `ROBED` or `PEOPLE` in `enemy.gd`, never a list written out once more.
