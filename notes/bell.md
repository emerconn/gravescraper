---
paths:
  - "game/bell.gd"
  - "game/above.gd"
---

# The bell, and the enemies who wait upstairs

The bell hangs on every ordinary floor and calls all enemies at once. Zombies wait around the hole in the next floor while the player shops. What the bell does to the floor is decided in `rush.gd` (`ring`, `rings`), and the rest of the fight is in [fights](fights.md). The most important thing to keep: ringing must be a bet.

## Files

| File | What the file does |
|---|---|
| `game/bell.gd` | The bell that calls all enemies at once, and the enemies who climb over each other to get at the bell. |
| `game/above.gd` | The zombies who are up there already while the player shops: steps over the player's head, and two or three who hang over the edge of the hole. |

## The bell

- **What rings the bell** (`struck`): a shot, a blow, a blast or a thrown body. Everything that isn't the player's own doing must not ring the bell: `deaf` for whatever shoots for the player, `deafened` around such explosions.
- **What ringing does** (`ring`, `rings`): every enemy left comes at once, and half as many again (`MORE`), faster than without the bell (`MAD`, `HURRY`). Some go to the bell first (`TO_BELL`; `called`, and `mob` moves the enemies at the bell, one on top of the other), the others straight for the player.
- **All dead before the bell hangs still** means one more coffin (`won`), and nothing else.
- **Ringing must be a bet:** when all enemies stood at the bell for nine seconds, ringing at once was simply the best thing to do. Of twenty bots that aim badly and ring the bell as soon as possible, six were dead by floor 3, and none of twenty that never ring. Check the bots again after changing any of the numbers.
- **The bell's swing is the clock** (`LONG`, and `EACH` for everyone who comes): with each stroke every lamp and every head on the display goes along, so never add a timer. The clock stands still while a KABOOM has the player on the ground, and a KABOOM gives a swinging bell a whole new push (`swept`).
- **Too late** (`is_too_late`): the bell's clapper falls out with fewer than half of the floor still to come, or the player would always ring the bell for the last two enemies. On the first three floors the clapper falls when the last tide begins.
- **The bell on floor 1** stands on the roof right in front of the player.

## Enemies upstairs

- **What the player hears and sees** (`above.gd`): steps cross the next floor over the player's head, stop at the hole, and where the steps stopped (`arrives`) a hand comes over the edge, then a face: one zombie kneels, one zombie hangs head down like a bat. The first zombie comes alone, so the player can follow the steps by ear.
- **When** (`begin`): after about half of the floors and always after floor 2, never before a boss, never after floor 1. After some other floors a zombie only walks about.
- **The zombies are real** and in the group `enemies`, but with `lurks` on, and with `hold` instead of the zombie's own step, and count in `alive`. Ask `rush.above.waiting()` before taking such a zombie for an enemy on the player's floor.
- **The next floor** (`join`): the zombies wait for as long as the player shops, back off as the player climbs, and are the first of the next floor, which has as many fewer enemies.

## Sound

- **Upstairs** (`above` in the sound check) follows the feet across the ceiling, both hands and the arm falling on the steps. `overhead` belongs to the tower player. `slab_heel` means a real walker.
