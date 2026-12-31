---
paths:
  - "game/bowels.gd"
  - "game/bowels_look.gd"
  - "test/test_bowels.gd"
---

# THE BOWELS: one floor of the tower is made of flesh

Idea 39 of issue 84. The user (2026-12-30) wants one unique floor and no whole tower of flesh. So once in a run, on the first floor under a roof from floor 6 on (`lives` in `floors.gd`), with only one way up. To try: `bowels` in the console, `bowels heart` in front of the wall with the heart behind, `bowels die` for the end of the heart.

## Files

| File | What the file does |
|---|---|
| `game/bowels.gd` | The heart, the beat, the mouths, wounds that close, and what happens when the heart dies. |
| `game/bowels_look.gd` | Walls, ribs, eyes, organs, sores, the ceiling, the jaws and the heart, all as boxes. |

## The rules here

- **No floor waits for the heart, and nobody is ever shut in.** The floor is cleared like any other floor. A shut mouth opens for every enemy, for a shot, for a player who runs into the mouth, and alone after `TIRES` seconds.
- **Blood stays the strongest red** (the user): flesh is pale and mauve, light under the skin is orange like a lamp behind a hand, veins are violet.
- **A mouth does the opposite of what the mouth did when shot** (`struck`, `pierced`): a shut mouth opens, and an open mouth snaps shut on enemies and players between the jaws. So the player can use a mouth as a trap.

## The heart

- **Where**: the plan (`bowels` in `floors.gd`) is made of chambers without a straight wall, and `walls_up` puts three by three cells of wall far from the stairs, so that every place can still be reached. The middle cell is the heart (`Floors.heart`): a wall on the map, but no wall in the world (`whole` in `mason.gd`) and nothing that breaks (`kind` in `holes.gd`).
- **How the player finds the heart**: each beat runs from the heart through every vein (`pulse_at`, `pulse`), so the player follows the light back. The beat gets louder and faster, and the light of the heart has no shadow, so the light comes through the walls around.
- **The veins** are in the pictures of `skin`, `sinew` and `gut` (`laid.gd`), in the channel that is metal elsewhere. `living` in `paint.gd` lets the beat run, lets a swell run under the skin (only light slides, no point moves, or boots would sink in and lamps would draw all shadows anew), and turns everything grey behind the last breath.
- **The first wound** makes the floor flinch and calls four enemies. **The end** (`ends`, `dies`): a cramp of `CRAMPS` seconds in which enemies fall and walls bleed, then death runs through the floor with `FADES` metres a second, and ordinary enemies die where death passes. Half of the enemies still to come never come, and there is one more coffin (`open_market`, `one_more` in `yard.gd`).

## Walls

- **`shot`** takes every shot at flesh (`shot` in `worm.gd` asks first), so no spark flies and no stone cracks. Flesh is `SOFT` times as soft as stone.
- **Wounds close** (`heals`, `mends` in `holes.gd`) after `CLOSES` seconds without a shot, block by block from the edge. Never while a player or an enemy is near, and never a wall that has fallen. Every machine closes the wound alone, because by then all have agreed about the lost blocks.

## Friends and memory

- **Message `bowels`** (`tells`, `happens`): the machine of the player who comes or shoots says what the mouth does. Each machine bites only the player at that machine and the machine's own enemies. Only the leader says that the heart is dead.
- **A friend who comes later** gets `state`. A floor the player falls back to is dead (`is_over`).

## Sound

The two halves of the beat follow the two pulses of light. The breath follows the listener until the first cramp. The last exhale leaves the room quiet. Try `--fight=chambers,ledger` for the mouth, heart and the three knocks against the beat.
