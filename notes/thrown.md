---
paths:
  - "game/ragdoll.gd"
  - "game/muscles.gd"
  - "test/test_muscles.gd"
---

# Thrown zombies: ragdolls, throws and crashes

Throwing zombies off the roof must always be easy. Bursting and knocking over go through `arena.later`, because sixteen zombies can land in under a second.

## Files

| File | What the file does |
|---|---|
| `game/ragdoll.gd` | Going limp, being thrown, flying, crashing, and standing up again. |
| `game/muscles.gd` | How an enemy off the feet fights back: on the gallows, dragged, floating, falling, in the claw, in current, on the back, and dying. |
| `test/test_muscles.gd` | The suite `struggles`. |

What a limp enemy does in every step is `tumble` in `enemy.gd`. Getting up is in [zombies](zombies.md).

## The rules here

- **An enemy that goes limp over an edge** needs `slips_through`: nothing solid holds the enemy until the enemy is out of everything. Never give the parts the collisions back by the clock: a zombie with one half on either side of a parapet hangs there alive for good, and the floor never ends.
- **A zombie the player throws off** always gets off: see `detours` below.

## Going limp

- **Ragdoll** (`limp`): held, thrown and dead zombies are ragdolls. Each body part is a separate `RigidBody3D`, marked with a `zombie` meta, and `position` follows the torso. `stand` puts the parts back together (`gather`). Physics is Jolt.
- **Some of the dead never quite lie still**, although bodies fall asleep sooner since 2026-12-29 (below). Counted on real floors of four towers (2026-12-30): of 190 enemies killed beside walls, parapets and crates one still trembled after 8 seconds, but of 192 that fell on each other 18, and 6 for as long as the bodies lay there. With the old limit 64 of 296 bodies trembled after 8 seconds, and 37 for good. A second count, crowds killed round the player on 12 floors of three towers: 10 of 342 after 8 seconds, 4 after 14. `sleeping = true` doesn't hold, because each body wakes the bodies beside.
- **So such a body gets shadow twins** (`lies_calm`, `twins`, [light](light.md)), and loses the twins once thrown or raised (`stirs`). Never take the twins out: with six bodies that tremble the lamps draw 157 shadows a frame instead of 1,177, which is 235 frames a second instead of 211. At rest the twins cost nothing, and in the first five seconds after a fight, while all come to rest, the lamps draw a third less.
- **Bodies fall asleep below 0.15 m/s** (`sleep_velocity_threshold` in `project.godot`, 2026-12-29): of 12 bodies thrown about on floor 4 the last came to rest after 3 seconds, with the usual 0.03 after 12. Whatever creeps slower than that for half a second stops there.
- **Layers**: a limp zombie ignores `FENCE`, so the zombie can leave the roof. Only torsos bump into each other, which is enough and much cheaper.

## Muscles (`muscles.gd`, issue 89)

- **A muscle is one more joint** (`Generic6DOFJoint3D`, new in Godot 4.8) beside the old one: the muscle pulls the limb into a pose, up to a strength (`TORQUE`), and the old joint holds the parts together. The pose is "how the limb is turned as the part above sees the limb" (`a⁻¹ · b`), exactly, whichever way the joint stands. So `put(3, 2.4)` lifts the left arm by 2.4 radians, as `turn` in `enemy.gd` does for a standing enemy.
- **Nothing pushes from outside.** An enemy who kicks on a rope swings alone, because every muscle pulls at both parts. Only the turn to the wall (`falls`) is a push: a body in the air can't turn as a whole.
- **What an enemy does** comes from the state of the enemy (`wants`), a few times a second, so nobody has to call anything. What `wants` can't see is told: a rope and the claw write into `yanked`, a generator calls `shocks`. On a floor that leans, an enemy who lies there claws at the floor (`slides`).
- **Only the nearest eight** (`most`) have muscles. Measured in the debug engine (2026-12-30): 30 limp bodies that never rest 1.86 ms a step, with muscles 2.19 ms, 8 bodies 0.51 and 0.58 ms. So muscles cost next to nothing, and a body that doesn't rest costs. A pose that stands still doesn't tremble at all, and after the muscles every body falls asleep.
- **Limbs turn further while the muscles work** (`SPANS`), or no hand gets up to the neck: usually an arm turns 1.3 radians from where the arm hung when the enemy went limp. Afterwards the old limits come back (`ends`), but never narrower than the limb is turned just then, or the limb would jump.
- **Every limb can come off:** `vanish` in `wounds.gd` takes the muscle along, and whatever takes `joints` away (standing up, being raised) takes the muscles too.
- **Dying takes a moment** (`dies`, `CRAMPS`): the arms go to the floor to break the fall (`braces`), the body curls up, bends back or runs on with one leg, and some time later one limb twitches for the last time. Fire pulls both fists up. In current everybody bends back.
- **On friends' machines** the enemy is a puppet and shows the pose that comes over the line. The dead cramp on each machine alone.
- **A throw goes as far as before** (`still_easy` in the suite): the muscles never touch how fast the chest flies.

## Two ways to throw

- **`launch`** kicks a zombie flat along the ground and up a bit, for blasts, shotguns and boots. A living brute only flies from a push of 20 or more.
- **The gravity gun is exact, also downwards** (the user asked): `fling` in `shots.gd` finds the point the player is aiming at and `throw_to` flies each zombie straight there from where the zombie floats (`fly`), one zombie just after another.
- **Over the edge** (`way_out` in `ways.gd`): aiming past the roof, or at the top of a parapet, means over the edge.
- **Around obstacles** (`way_past` in `ways.gd`): finds a way around what the zombies float behind, over the top of the walls if need be.
- **`detours`** (`fly`): a zombie who swings back in and lies on the parapet, with the way down right through the parapet, first goes out over the drop, and after four `detours` the zombie is let go. Without the limit one zombie tried forever, and that floor never ended.

## On the way, and the end

- **Zombies in the way** (`run_over`) are hurt once and knocked over, and the thrown zombie goes on through every zombie. While a zombie flies the zombie doesn't touch other torsos, or the zombies behind would get stuck.
- **The end** (`crash`): the zombie stops dead, with a `crater`, and `smash` does the damage. A zombie marked `soft` was thrown by nothing but the zombie's own weight and leaves no crater ([dodge](dodge.md)).

## Sound

- **Walls** (`play_wall_hit` in `sfx.gd`): the first half second of `launch` pushes the torso even against a wall. `play_wall_hit` checks for a sudden loss of forward speed before the next push and on landing. A wall behind the stopped chest gets one crash. The gravity gun and the chain already know the point of impact.
- `--fight=fist_wall,late_wall,chain_wall,gravity_wall,gravity_floor` checks early and late hits, a dead walker and a floor landing without a wall sound.
- The running legs in `hangs` pull a creak from the rope at each half turn of the stride. Leave the final shivers silent.
- `--fight=last_motion` follows a cramp and the last knock on the floor. Missing limbs and bodies high in the air stay quiet. A crowd shares the gaps.
