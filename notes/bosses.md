---
paths:
  - "game/boss.gd"
  - "game/ram.gd"
  - "game/hurler.gd"
  - "game/wheel.gd"
  - "game/giants.gd"
  - "game/scars.gd"
  - "game/wreck.gd"
  - "game/redrain.gd"
  - "test/duels.gd"
---

# The five bosses

Every fifth floor (`BOSS_EVERY`) has a boss with three phases: the ram, the hurler, the Climber, the wheel or [THE TAILOR](tailor.md). The most important thing to keep: every attack has a warning the player can see, and an answer (a step aside, a jump, a wall, a dodge). Issue #4 has the user's ideas and what every boss needs. The Climber has [a separate note](climber.md).

## Files

| File | What the file does |
|---|---|
| `game/boss.gd` | What all bosses share: which boss comes when, how strong bosses are, the three phases, the ring in the floor the player jumps over, boulders. |
| `game/ram.gd` | The boss of floor 5: a church bell on the head, a gravestone on the arm, crosses in the back. The ram charges. |
| `game/hurler.gd` | The boss with four arms: a zombie in each, thrown at the player one after another, a hook on a chain, and in the end all six limbs on the floor. |
| `game/wheel.gd` | The boss that flies: a ring of people round an eye, with wings made of arms, that rolls over the roof and ends as a snake. |
| `game/giants.gd` | What the bosses look like: the bosses' blocks, and what the bosses wear. |
| `game/scars.gd` | What shots do to a boss: skin, flesh, bone, and what comes off at each change of phase. |
| `game/wreck.gd` | What bosses do to the roof: cracks, pits, pieces torn out of the parapet and the floor. |
| `game/redrain.gd` | The fountain out of a dead boss, and the blood that rains. |
| `test/duels.gd` | How long a bot needs for each boss with what a player usually has there. For setting `Boss.health`. |

## The rules here

- **What hangs over a gap in the parapet** goes with the parapet, also on a floor that is built again with the gap (`bare` in `wreck.gd`): `mason.gd` hangs cloth and chains up after the gap is made, and then takes down what would hang in the air.
- **No floor is cleared while the boss lives** (`boss_fights` in `arena.gd`): once the count was one too low, and FLOOR CLEARED came in the middle of the fight with the Climber (2026-12-31). `recount` now mends a count that is too low as well.
- **Ask `e.boss`**, never `kind == "boss"` (only the ram), for anything all bosses share.
- **The floor gets dark first** where a blow will come down: under the Climber's hand (`show_shade`), a boulder, and whatever the wheel is about to do (`darken`). Keep to that.
- **Nothing in a `deed` may hurt the boss, pay anybody or tell the other machines** (see "With friends").
- **A new boss** needs a place in `KINDS` and `NAMES` (`boss.gd`), a branch in `is_face` and in `by_hand` (`scars.gd`), and `part_name` if the boss isn't built by `enemy.gd`.

## What all bosses share

- `stone_air` rides on the boulder from launch until the rock hits. The sound slows on a long arc.

- **`chief`** (a class from `boss.gd`) is what bosses share. `who` says which boss comes: the ram on floor 5, and from 10 on the tower seed decides, with no boss twice until all have been. `health` goes by the floor, and only the hurler has more than other bosses (`EASY`).
- **How long a fight takes** (`STRONG` in `boss.gd`, issue #74): measured with `test/duels.gd`, a bot with what a player usually has on that floor. Until 2026-12-28 the fights got shorter from floor 10 on, because guns get better faster than `toughness` grows. After a change of guns, prices or bosses run the bot again.
- **How a boss feels a hit** (`takes` in `boss.gd`): no hit goes further than the end of a phase, so `changes` always shows, and what hurts a boss faster than `THICK` counts for less: 5% of the health a second on floor 5, 2% from floor 10 on. With a packed minigun the boss of floor 10 lasts 95 to 147 s that way (63 to 89 before), and with a rifle as long as ever. `open` is how much more a boss feels while the boss is dazed. Only a KABOOM (`sure`) and the console (`FINAL`) get past all that.
- **Over walls, never through a wall**: a jump (`lands_near` in `brute.gd`) and a thrown piece of the roof (`boulder` in `boss.gd`). Right behind a wall the player is safe from both.
- **A boss gets the player anywhere**: an enemy that hasn't seen the player for `LOST` seconds (`enemy.gd`) goes under and comes up near the player, the ram and the hurler too. `gets_you` in `test/test_bosses.gd` checks that.
- **Dying takes a boss a while** (`ending` in `brute.gd`, `wheel.gd`): the boss is in the group `bowing`, everybody has been told and paid already, and the next floor waits until the boss is done.

- **A boss looks at the player when the boss comes up** (`grips` in `_ready`: from when to when the hands are in the floor, and the boss doesn't turn).

## With friends

- **What a boss does to everybody** goes through `does(what, at, way, much)` (`enemy.gd`), which runs `deed` on each machine, with `quiet` on: what the player sees of the deed, what the deed does to `arena.player`, and to the zombies that are `mine`.
- **What only the machine that moves the boss knows** (which attack, how far along) stays in `act` and `t`.
- **What everybody has to see of the phases** belongs in `changes`, which each machine works out from the boss's health. The scars too.

## The ram

- **What the ram does** (`ram.gd`) is a function called from `temper`, and how the ram looks meanwhile is `bearing` (hips and chest) and `uses_arm`.
- **A circle of darkness** (`benights`, `NIGHT` in `ram.gd`, drawn by `sight.gd`; the user picked that from issue 86, and the ram is the first try): from the second phase on no lamp, torch or shot gets light through a ball around the ram, 5.5 m and then 8.5 m. The sheet before the eyes takes the light away, never all of the light, or nobody could read the blows. A lamp with less than no light would have made dark corners fully black. Another boss gets such a ball with a function `benights`.
- **Gravestone, bell and heart**: the gravestone is a body part (`STONE`) that chips. The bell hides the head until the first change, and the heart (`bare_heart`) lies bare after the second.

## The hurler

- **The sack** (`linen` in `hurler.gd`) is blocks like a body part, hollow, and soaks up blood until the sack comes off.
- **Throwing** is the hurler's `errand`, with `charge` for the next round. The rest are acts like the ram's, with `idle` for the next act.
- **The second pair of arms**: `reach` and `lower_of` (`enemy.gd`) work for the second pair as well, and the second pair only shows in a friend's game as `move_spare` and `spread_spare` say.
- **The player on a rope**: code that pulls the player first asks `holds.take`, and then sets `dragged` in `player.gd`. `holds.end` puts `dragged` back to zero.

## The wheel

- **`place`** (`wheel.gd`) works like the Climber's: the ring, the eye, 24 heads and 92 arms are put where the parts belong from where the wheel's middle is, how the wheel is turned, how far the wheel has rolled and how far the wheel is from ring (`form` 0) to snake (1).
- **The snake**: the wheel's people follow `trail`, which each machine draws alone.
- **A wing** (`WING`): what a shot at a wing meets is a piece without a mesh.
- **Plans of the wheel**: `steer` changes `way`, so what the wheel is going to do is kept somewhere else (`lane`).

## A boss keeps the face

- **Why** (`scars.gd`; the user): a boss's face fell off long before the boss was beaten, and the boss went on as if nothing had happened. So a face says how much health is left. Damage is not changed by any of that.
- **What a shot does** (`hit` in `scars.gd`, `is_tough` in `enemy.gd`): no blocks out of a boss's head, chest or legs while the boss is alive. The shot draws blood, takes the skin, then the flesh, and at most the outermost block. How far that goes depends only on how much health the boss has lost (`most`), so shooting the same place a hundred times changes nothing until the health falls. Eyes and teeth only get bloody (`is_face`).
- **What really comes off** comes off with the change of phase and is made by hand (`by_hand`, called with `maims` in `wounds.gd`): the ram's crown and one eye that hangs on the eye's nerve, the hurler's scalp and then the whole face down the middle, the Climber's eye, brow and teeth, the gash and the burst side of the wheel's eye. Phase 3 there is the boss's death, when the head comes apart.

## What bosses do to the floor

- **A torn parapet** (`gap` in `wreck.gd`; the user, 2026-12-31: "all i see is the broke parapet above me"): the broken ends go down to the foot of the wall, and between the ends only small rubble lies on the floor. Stones over nothing stood in the face of a player who hung there. The player hangs beside the ends (`past_stubs` in `edge.gd`).
- **Holes** (`hole` in `wreck.gd`) are real: the cell is gone from `map`, the grid and the floor, and there's a fence around the hole. `can_tear` keeps holes away from people, shops, graves, the stairs and other holes, so nobody is ever cut off.
- **Blood rains when a boss dies** (`redrain.gd`, issue #39): a fountain out of the boss, and then for some ten seconds all of the blood comes down on the whole floor, on the player's eyes and clothes too. The drops are streaks around the player's eyes, like the city's rain. Under a ceiling there's no rain.
- **Rain on the floor**: each drop is painted into the floor's picture (`paint` in `pools.gd`), but not written down, or the drops would push out the blood of the fight.

Blood rain sounds at the fountain, selected visible splashes and drops on the player. The same roof checks keep the player dry in `redrain.gd`.

In the Gravekeeper's dark circle, the wind and echo die down and the breath comes close. `dark_breath` checks crossing the rim.
