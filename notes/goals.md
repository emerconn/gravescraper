---
paths:
  - "game/goals.gd"
---

# Goals: floors that want something else than every enemy dead

Three generators in the dark, a drill to hold, or three marked zombies to find. `arena.goal` is the goal of the player's floor, and null on most floors.

## Files

| File | What the file does |
|---|---|
| `game/goals.gd` | Which floor has a goal, what stands there, how the goal is played, and how the floor ends. |

## The rules here

- **Ask `goal` first** when code counts zombies to find out whether a floor is over: as long as the goal isn't done, `to_spawn` never runs out.
- **The display always says what to do**: `line` and `share` for the text and the bar, `next_place` for the arrow, `prompt` for what the player does there. The user once stood by a generator without knowing what to do.
- **A floor with a job pays for as many enemies as the floor would have without the job** (`purse`, `pays`, `counts`; issue 59), because enemies come until the job is done. Every death counts, on every machine alike, and a fall and the way back up fill nothing up (`writes_down` in `last.gd`). What comes on top on any floor takes no other enemy's pay: a parasite and a raised zombie. The marked enemies and the heap always pay. Whatever pays for an enemy asks `pay` in `arena.gd`, never `earn`.
- **The player sees that nothing more is to be had** without a text: the number of a kill slams in gray and falls apart into blocks (`crumbles` in `hud.gd`), and the player's money is gray. As many enemies come as before, and ammo still comes when the player runs dry (`helps` in `carrier.gd`), or the job could not be done.
- **On dark floors** no such care is needed: the old generators only wake the dead who lie there, and the dead who lie there are counted.
- **The player who leads keeps count** (`leads`, `people`, which also asks where friends stand) and tells the rest (`hear`, `about`, `catch_up`).

## Which floors

- **`of` says which floor has a goal**: floor 4 is always the power cut, later floors about one in three (`OFTEN`), never two in a row, never a boss's floor or a crane floor.
- **Never a floor the player chose with a twist** (`Floors.picked`).
- **Not more often**: only the other floors have a bell, and enemies the player threw off only come there.

## How a goal floor goes

- **Every step of the goal brings a tide** out of the dark (`STEPS`, `many_come`, `surge` in `rush.gd`), each bigger than the tide before and together nearly a whole floor. In between come only a few enemies (`stream` in `rush.gd`).
- **Each marked zombie** comes in the middle of a separate tide, and the next only when the marked zombie before is dead (`play_marked`).
- **The end** (`finish`, `finish_off`): every enemy left dies, all but one. What the rest had runs into that enemy, and that enemy is the last enemy (`spared`). When the last enemy is dead, the floor is cleared as always. Code that asks whether the floor may end asks `lets_go`, not `done`.

## Generators

- **Started by hand** (`pull_cord` in `kit.gd`), and the player can't shoot meanwhile. A generator that is left alone forgets the pulls slowly.
- **A generator that catches** throws the player's hands off the cord (`thrown_off` in `kit.gd`) and holds up every enemy near the generator for four seconds (`shock.gd`), which is the player's time to get out.
- **On dark floors** the old generators do the same, weaker each time (`WEAKER`), or the player could hold all enemies up for ever. Some loud pulls give a few seconds of light (`play_old`, `sputters`), and the noise wakes the dead ([memory](memory.md)). On such a floor the old goal is `arena.relic`, not `arena.goal`.

## A new goal

- A line in `KINDS` and in `STEPS`, a branch in `setup`, a `play_` function, texts in `line`, `next_place` and `finish`, what ends the goal, and a test in the suite `goals`.

## Sound

- When a friend joins in the middle of a floor, lamps that are on already stay quiet. Every running generator needs a motor, also after the goal has ended. The join can come before the sounds are made, and the 30 ms limit for one sound spreads starts at the same moment over several frames. Check with `--fight=join_loading,join_power,power_tide`.
