---
paths:
  - "game/boss.gd"
  - "game/ram.gd"
  - "game/hurler.gd"
  - "game/climber.gd"
  - "game/antenna.gd"
  - "game/wheel.gd"
  - "game/giants.gd"
  - "game/scars.gd"
  - "game/wreck.gd"
  - "game/redrain.gd"
  - "test/duels.gd"
---

# The four bosses

Every fifth floor (`BOSS_EVERY`) has a boss with three phases: the ram, the hurler, the Climber or the wheel. The most important thing to keep: every attack has a warning the player can see, and an answer (a step aside, a jump, a wall, a dodge). Issue #4 has the user's ideas and what every boss needs.

## Files

| File | What the file does |
|---|---|
| `game/boss.gd` | What all bosses share: which boss comes when, how strong bosses are, the three phases, the ring in the floor the player jumps over, boulders. |
| `game/ram.gd` | The boss of floor 5: a church bell on the head, a gravestone on the arm, crosses in the back. The ram charges. |
| `game/hurler.gd` | The boss with four arms: a zombie in each, thrown at the player one after another, a hook on a chain, and in the end all six limbs on the floor. |
| `game/climber.gd` | The Climber: a giant that hangs on the outside of the tower, with both hands and the head over the edge. |
| `game/antenna.gd` | The antenna in the Climber's head, the marks on the floor, and the lightning that strikes the marks. |
| `game/wheel.gd` | The boss that flies: a ring of people round an eye, with wings made of arms, that rolls over the roof and ends as a snake. |
| `game/giants.gd` | What the bosses look like: the bosses' blocks, and what the bosses wear. |
| `game/scars.gd` | What shots do to a boss: skin, flesh, bone, and what comes off at each change of phase. |
| `game/wreck.gd` | What bosses do to the roof: cracks, pits, pieces torn out of the parapet and the floor. |
| `game/redrain.gd` | The fountain out of a dead boss, and the blood that rains. |
| `test/duels.gd` | How long a bot needs for each boss with what a player usually has there. For setting `Boss.health`. |

## The rules here

- **Ask `e.boss`**, never `kind == "boss"` (only the ram), for anything all bosses share.
- **The floor gets dark first** where a blow will come down: under the Climber's hand (`show_shade`), a boulder, and whatever the wheel is about to do (`darken`). Keep to that.
- **Nothing in a `deed` may hurt the boss, pay anybody or tell the other machines** (see "With friends").
- **A new boss** needs a place in `KINDS` and `NAMES` (`boss.gd`), a branch in `is_face` and in `by_hand` (`scars.gd`), and `part_name` if the boss isn't built by `enemy.gd`.

## What all bosses share

- **`chief`** (a class from `boss.gd`) is what bosses share. `who` says which boss comes: the ram on floor 5, and from 10 on the tower seed decides, with no boss twice until all have been. `health` goes by the floor, not by the kind of boss.
- **How a boss feels a hit** (`takes` in `boss.gd`): no hit goes further than the end of a phase, so `changes` always shows, and what hurts a boss faster than `THICK` counts for less, or a gun Pack-a-Punched twice would be done in seconds. `open` is how much more a boss feels while the boss is dazed. Only a KABOOM (`sure`) and the console (`FINAL`) get past all that.
- **Over walls, never through a wall**: a jump (`lands_near` in `brute.gd`) and a thrown piece of the roof (`boulder` in `boss.gd`). Right behind a wall the player is safe from both.
- **A boss gets the player anywhere**: an enemy that hasn't seen the player for `LOST` seconds (`enemy.gd`) goes under and comes up near the player, the ram and the hurler too. `gets_you` in `test/test_bosses.gd` checks that.
- **Dying takes a boss a while** (`ending` in `brute.gd`, `wheel.gd`): the boss is in the group `bowing`, everybody has been told and paid already, and the next floor waits until the boss is done.

## With friends

- **What a boss does to everybody** goes through `does(what, at, way, much)` (`enemy.gd`), which runs `deed` on each machine, with `quiet` on: what the player sees of the deed, what the deed does to `arena.player`, and to the zombies that are `mine`.
- **What only the machine that moves the boss knows** (which attack, how far along) stays in `act` and `t`.
- **What everybody has to see of the phases** belongs in `changes`, which each machine works out from the boss's health. The scars too.

## The ram

- **What the ram does** (`ram.gd`) is a function called from `temper`, and how the ram looks meanwhile is `bearing` (hips and chest) and `uses_arm`.
- **Gravestone, bell and heart**: the gravestone is a body part (`STONE`) that chips. The bell hides the head until the first change, and the heart (`bare_heart`) lies bare after the second.

## The hurler

- **The sack** (`linen` in `hurler.gd`) is blocks like a body part, hollow, and soaks up blood until the sack comes off.
- **Throwing** is the hurler's `errand`, with `charge` for the next round. The rest are acts like the ram's, with `idle` for the next act.
- **The second pair of arms**: `reach` and `lower_of` (`enemy.gd`) work for the second pair as well, and the second pair only shows in a friend's game as `move_spare` and `spread_spare` say.
- **The player on a rope**: code that pulls the player first asks `holds.take`, and then sets `dragged` in `player.gd`. `holds.end` puts `dragged` back to zero.

## The Climber

- **Too big for `enemy.gd`** (`giant`): the Climber uses little of `enemy.gd` but health, wounds and being found. `place` (`climber.gd`) puts all 34 parts where the parts belong from a handful of things: where the chest and head are, and for each hand where the hand is, how the hand is turned and how far the fingers are bent. Friends are told no more than this either (`tell_pose`).
- **Never set a position directly**: chest, head and hands have springs, so give each a place to go (`move_hand`, `trunk_to`, `head_to`).
- **Size** (`SCALE` in `giants.gd`): the parts are made in small units and drawn `SCALE` times as big, so `gore.gd` works on the parts as on any enemy's.
- **`position`** is only the part that is nearest to the player, for whatever aims at a `position`. `nearest_to` answers for blasts and blades.
- **Hands** (`perches`, `worn`, `HOLDS`): `perches` are the places on the edge the Climber can hang from. What a hand takes adds up in `worn` until the hand lets go.
- **A fall costs a third once and not twice** (`fell_in`): the phase in which the Climber began to fall.

## Lightning out of the antenna (issue #73)

- **The antenna comes with the first fall**, at two thirds of the health, so the player sees the antenna before the lightning begins at half (`BELOW` in `antenna.gd`). The first lightning comes as soon as the Climber is down to half, later about every other time (`often` in `STORM`), never twice in a row (`last_act`).
- **How the attack goes** (`storm` in `climber.gd`): the current fills the antenna, marks light up, `WARNS` seconds later all marks are struck at once. Each step is a `does`, so friends see the same marks.
- **Always fair** (`plan`): the first mark lies where the player stands, and a lane as wide as `LANE` on the longest free way stays without marks. With no way out there are no marks at all. `helpless` (`boss.gd`) says when the player can't walk away: no lightning begins then, and no lightning hurts.
- **What ends the lightning early** (`fizzles` in `begin`): a hand that lets go, a fall, ice, another machine taking over.
- **The antenna's health** (`LASTS`) is a share of the Climber's, so the antenna's health grows with the floor. The Climber feels only `FELT` of such shots. Before `ROUNDS` rounds of lightning the antenna bends but never breaks. After that the Climber `reels` and feels more for `REELS` seconds.
- **The antenna is a piece without blocks** (`ANTENNA`): `struck` asks `meets`, and `pieces` says `gone`, so all code that looks for flesh leaves the antenna alone.
- **Under a ceiling or a walkway** (`way_to`) the lightning goes into the steel from above and comes out over the mark.
- **A friend's hits on hands and antenna** go to the machine that moves the Climber as `worn`. `hear_deed` (`coop.gd`) lets only `worn` through on that machine. Before 2026-12-28 no such hit ever counted.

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

- **Holes** (`hole` in `wreck.gd`) are real: the cell is gone from `map`, the grid and the floor, and there's a fence around the hole. `can_tear` keeps holes away from people, shops, graves, the stairs and other holes, so nobody is ever cut off.
- **Blood rains when a boss dies** (`redrain.gd`, issue #39): a fountain out of the boss, and then for some ten seconds all of the blood comes down on the whole floor, on the player's eyes and clothes too. The drops are streaks around the player's eyes, like the city's rain. Under a ceiling there's no rain.
- **Rain on the floor**: each drop is painted into the floor's picture (`paint` in `pools.gd`), but not written down, or the drops would push out the blood of the fight.

## Pack-a-Punch, on the floor before a boss

- **When the machine is there** (`has_press` in `floors.gd`, also on floors with the twist `brutes`): only while the player fights. When every enemy is dead the machine goes (`close_down` in `shop.gd`), and the player gets the gun that was in the machine (the user). Leave the floor without the gun and the gun comes along.
- **Twice** (`MAX_LEVEL` in `guns.gd`): guns can be Pack-a-Punched twice.
- **The machine keeps the player's gun for 5 seconds** (`hand_over`, `take_back` in `loadout.gd`): the gun stays in `guns`, marked `away`, so anything new that uses `weapon()` must cope with an empty hand.
- **With friends** there's one machine for all: `press` and `unpress` say whose gun is in the machine (`whose`), and nobody else can use the machine until the gun is out.
- **What the player reads** about each gun and perk is `what` in `guns.gd` and `perks.gd`, at the stands and in the pause menu. A new gun or perk needs a `what`, short enough to fit beside the menu (tested).
