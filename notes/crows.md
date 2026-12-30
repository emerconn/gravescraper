---
paths:
  - "game/crow.gd"
  - "game/flock.gd"
---

# Crows: a flock that warns, and then dives

Crows circle overhead and dive one at a time, always from in front, always after a warning: nothing may hit the player from behind without a warning.

## Files

| File | What the file does |
|---|---|
| `game/crow.gd` | Carrion crows: circling, diving, being shot to pieces, and what crows are built from. |
| `game/flock.gd` | Draws all crows at once and decides which one dives, and when. |

## The rules here

- **No body parts**: crows extend `enemy.gd`, like the parasite, and need an empty function for every new one that touches `pieces`.
- **`position` is `MID` below the bird**, because every gun and effect aims at a zombie's chest. Keep that for anything else that flies.
- **Few and slow** (`flock.gd`, `many`; the user had too many crows, too fast): one crow at a time gets at the player, two from floor 9 on, with a few seconds in between (`GAP`).
- **Crows fly through nothing**, walkways and railings least of all (the user). Above the walls nothing is in the way, so crows don't use `path`.
- **A crow the player can't see** for `STRAY` seconds comes in from the sky again, or the crow would block the next floor.

## How a crow attacks

- **The warning** (`hover`): down in front of the player, screeching. The crow dives only from where the player is looking (`may_dive`).
- **A place to hang** (`finds_way`): looks once for a place with a clear way to the player's eyes, from the open side if there's steel over the player.
- **On the steel** (`roost`): now and then a crow lands on the steel over the player instead, looks at the player through the steel, hops to the edge and drops in from there.

## How crows are drawn

- **No nodes to look at**: each crow works out where the crow's parts are (`pose`, into `placed`) and the flock draws the parts in one call for each kind of part (`draw`).
- **Only the moon throws the shadow of a crow** (`ALOFT` in `flock.gd`): the lamps leave crows out, or the shadow would stand still on the floor ([light](light.md)).
- **From further away** crows are drawn lighter, or crows would be black on black.

## Sound

- `--fight=roost,crow` compares a crow on the steel overhead with a dive. The claws and folded wings on a landing reach friends too. Only a dive gives the warning.
