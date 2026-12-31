---
paths:
  - "game/lessons.gd"
  - "game/move_page.gd"
  - "game/digger.gd"
  - "test/test_lessons.gd"
---

# How to play: the gravedigger's school, and the page with every move

The user (issue 83): the tutorial has "everything the game has to offer so players really understand how to play the game. but dont spoil the game either. just the basics". The most important thing to keep: a new move is one line in one table, and a surprise stays a surprise.

## Files

| File | What the file does |
|---|---|
| `game/lessons.gd` | The table `ALL` with every move: key, what to know, names, commands, tower, whether the move is a surprise. |
| `game/move_page.gd` | HOW TO PLAY in the player's grave: the list, crossed off, and a click loads a lesson. |
| `game/digger.gd` | The gravedigger, who teaches eleven moves on floor 1 of the very first climb. |

## A new move

- **One line in `ALL`, and one line `hud.did("name")`** where the player has done the move (`learn.call("name")` does the same and counts). The suite `lessons` says when no script notices the name.
- **`did`** writes only the first time into the settings. `did_at` says when the player did a move last in this game: so a lesson and the gravedigger see the move.
- **A surprise** (the last value `true`) stands on the page scratched out until the player has met the thing. Never a line about bosses, the bell of a dead boss or the way down.
- **Commands** are written as for THINGS TO TRY ([trials](trials.md)): both begin the same way (`runs`, `where`, `goes` in `trials.gd`), and nothing in a lesson is a record (`helps`).
- **The tag** of a lesson shows when nothing else in reach has a tag (`lesson` in `signs.gd`), so "Take the enemy by the throat" gives way to what F does right now.

## The gravedigger

- **When** (`wanted`): the first climb of a player who plays alone and has no best yet, and once more if the player has not heard the gravedigger out. `school` in the console and the first line of the page bring the gravedigger at any time.
- **The floor waits** because `arena.timer` stands at 99: over 60 no tide, worm or last enemy begins. Every enemy of the school is an extra enemy, so the floor still has all enemies afterwards.
- **Nothing hurts the player** (`god`) until school is out.
- **A shot at the gravedigger ends school.** What the player sees is a puppet, which can't come apart. So `struck` puts a real zombie in the same place, and that zombie dies.
- **A step** is a line in `STEPS`, a branch in `begins` and a branch in `is_done`. In one of six towers floor 1 has no coffin to jump over, and that step is left out.
- **The enemy at the edge** stands still with the back to the player until the player is near, or the shove would never be over the edge.

The gravedigger murmurs before each task. Two spade knocks mean success. The hat sounds only on contact with the floor. HOW TO PLAY stamps paper. `--fight=teacher` checks the lantern and the last laugh.
