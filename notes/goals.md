---
paths:
  - "game/goals.gd"
  - "game/valves.gd"
---

# Goals: floors that want something else than every enemy dead

Three generators in the dark, a rig to blow up, a drill to hold, three marked zombies to find, or [the bridge](bridge.md), once in a run. `arena.goal` is the goal of the player's floor, and null on most floors.

## Files

| File | What the file does |
|---|---|
| `game/goals.gd` | Which floor has a goal, what stands there, how the goal is played, and how the floor ends. |
| `game/valves.gd` | BLOW THE RIG: where the three valves stand, what each shut valve does to the rig, and the pipes that burst. |

## The rules here

- **Ask `goal` first** when code counts zombies to find out whether a floor is over: as long as the goal isn't done, `to_spawn` never runs out.
- **The display always says what to do**: `line` and `share` for the text and the bar, `next_place` for the arrow, `prompt` for what the player does there. The user once stood by a generator without knowing what to do.
- **A floor with a job pays for as many enemies as the floor would have without the job** (`purse`, `pays`, `counts`; issue 59), because enemies come until the job is done. Every death counts, on every machine alike, and a fall and the way back up fill nothing up (`writes_down` in `last.gd`). What comes on top on any floor takes no other enemy's pay: a parasite and a raised zombie. The marked enemies and the heap always pay. Whatever pays for an enemy asks `pay` in `arena.gd`, never `earn`.
- **The player sees that nothing more is to be had** without a text: the number of a kill slams in gray and falls apart into blocks (`crumbles` in `hud.gd`), and the player's money is gray. As many enemies come as before, and ammo still comes when the player runs dry (`helps` in `carrier.gd`), or the job could not be done.
- **On dark floors** no such care is needed: the old generators only wake the dead who lie there, and the dead who lie there are counted.
- **The player who leads keeps count** (`leads`, `people`, which also asks where friends stand) and tells the rest (`hear`, `about`, `catch_up`).

## Which floors

- **Every floor with a derrick has BLOW THE RIG** (`DERRICKS` in `rig.gd`: the plans `gantry` and `derrick`), also a floor the player chose with a twist, and floor 3. The user asked for the job so that the derrick is gone before the next floor comes down ([rig](rig.md)). HOLD THE DRILL is only left for rigs without a derrick.
- **`of` says which floor has a goal**: floor 4 is always the power cut, a rig without a derrick has HOLD THE DRILL from floor 6 on (`is_rig`; before that the flare of the refinery, because the first heap of limbs needs a floor 3 without a goal), and [the bridge](bridge.md) comes once. Every other type of floor has an objective that only fits there ([jobs](jobs.md); the user, 2026-12-31).
- **From floor 16 on** (`LATE`, `OFTEN`), where the types of floors come again, a power cut or the marked take the place now and then, never two in a row.
- **On a floor the player chose with a twist** (`Floors.picked`) only the two goals of rigs.

## How a goal floor goes

- **Every step of the goal brings a tide** out of the dark (`STEPS`, `many_come`, `surge` in `rush.gd`), each bigger than the tide before and together nearly a whole floor. In between one more enemy comes at once for every `GROWS` seconds that the goal takes (`stream`). In between come only a few enemies (`stream` in `rush.gd`).
- **Each marked zombie** comes in the middle of a separate tide, and the next only when the marked zombie before is dead (`play_marked`).
- **The end** (`finish`, `finish_off`): every enemy left dies, all but one. What the rest had runs into that enemy, and that enemy is the last enemy (`spared`). When the last enemy is dead, the floor is cleared as always. Code that asks whether the floor may end asks `lets_go`, not `done`.

## Generators

- **Started by hand** (`pull_cord` in `kit.gd`), and the player can't shoot meanwhile. A generator that is left alone forgets the pulls slowly.
- **A generator that catches** throws the player's hands off the cord (`thrown_off` in `kit.gd`) and holds up every enemy near the generator for four seconds (`shock.gd`), which is the player's time to get out.
- **On dark floors** the old generators do the same, weaker each time (`WEAKER`), or the player could hold all enemies up for ever. Some loud pulls give a few seconds of light (`play_old`, `sputters`), and the noise wakes the dead ([memory](memory.md)). On such a floor the old goal is `arena.relic`, not `arena.goal`.

## Blow the rig (valves.gd)

- **The user** (2026-12-29): "something fun and unique that makes sense with the oil rig, and then the oil rig explodes and crumples and falls off the tower".
- **Three valves** (`places`): one up on a platform, one beside the shaft, one as far from both as the floor allows. `open_side` takes a cell only if the free cells around stay in one piece, so a valve never cuts a way off. The suite `valves` walks to every valve on 40 floors.
- **Only from in front** (`in_front`, `ASIDE`; the user, 2026-12-30): 70 degrees to each side of the wheel, and the same for the cord of a generator, which comes out on a free side.
- **F kept down turns the wheel** (`turns_wheel` in `kit.gd`), three seconds for each valve. A valve stays as far shut as the player left the valve, also after a fall (`writes_down` in `last.gd`).
- **Each shut valve** (`shuts`) brings a tide, turns the drill faster, raises the needles on the derrick (`push` in `derrick.gd`) and bursts three pipes. A pipe hisses first, then throws a jet that throws over enemies and a careless player (`strikes`).
- **The last share is time**: after the third valve `shares[3]` runs for nine seconds (`FLEES`), and only then the job is done and the derrick blows. So a friend who joins knows how much time is left without another message.
- **The floor ends** when the last enemy is dead and the derrick is down (`lets_go`).

## A new goal

- A line in `KINDS` and in `STEPS`, a branch in `setup`, a `play_` function, texts in `line`, `next_place` and `finish`, what ends the goal, and a test in the suite `goals`.

## Sound

The wheel squeals higher with each valve. `pipe_warn` gives 0.9 s to get clear before the oil. Check the three wheels, pressure, nine seconds of warning and the fall with `--fight=blowout`.

- When a friend joins in the middle of a floor, lamps that are on already stay quiet. Every running generator needs a motor, also after the goal has ended. The join can come before the sounds are made, and the 30 ms limit for one sound spreads starts at the same moment over several frames. Check with `--fight=join_loading,join_power,power_tide`.
