---
paths:
  - "game/freefall.gd"
  - "game/gutted.gd"
  - "game/adrift.gd"
  - "game/faller.gd"
---

# Free fall: the floor breaks away once in a run, and the fight goes on in the air

Idea 6 of issue #84. Cracks run across the floor in the middle of a fight, the floor drops half a metre, the wind dies down, and then the whole floor breaks. The player, slabs, crates, coffins and the enemies fall down the gutted tower for twenty seconds, shooting and biting, and crash through a roof far below. `freefall` in the console starts the moment on any floor.

## Files

| File | What the file does |
|---|---|
| `game/freefall.gd` | When and how the floor breaks, steering, shots that push the player, who holds the player, the landing, and how the fight goes on (`arena.freefall`). |
| `game/gutted.gd` | The inside of the tower that goes up past the player: broken storeys, burning rooms, cables, and the roof at the end. |
| `game/adrift.gd` | What falls along: slabs, walls, crates, coffins, things to catch, and the zombies further off, who are only a picture. |
| `game/faller.gd` | An enemy in the air: tumbles, swims to the player, holds a leg or the coat, bites, bursts on a wall. |

## The rules here

- **Nobody really falls.** The player and everything else hang `LIFT` metres over the place of the floor, and the tower goes up past the player (`fallen` says how far). So guns, bodies and friends' messages work as on any floor, and no place is far below the street.
- **The number of the floor stays.** While the player falls, `arena.come_to` already puts another floor with the same number under the player (`prepare`, `way` in `Floors.picked`), out of sight until the landing. So the display, the stairs, the note of the floor and a later fall from the next floor all fit, and nothing had to learn to leave out a number. That is why the player doesn't land one number lower, as after the falls in [falling](falling.md).
- **`arena.freefall.how`** says what goes on: `""`, `cracks` or `falls`. While `how` says anything, no enemy comes and no floor is cleared (`is_awed` and `_physics_process` in `arena.gd`), and no other big moment begins (`stage.gd`).
- **Every way to another floor ends the fall** (`moves_in`, called by `settle_in`), and `stops` puts everything back: gravity, blood, the hold, the enemies.
- **`breaking`** is true only while `freefall.gd` changes the floor.

## When

- **The tower keeps a floor free** (`falls`, `falling_floor` in `floors.gd`): the first open floor from floor 11 to 14 on, or else the first floor under a roof, always from floor 11 to 18. That floor has no job, no worm and no hanging floor. At first the moment took any floor with nothing else that is big, and with all the other moments of the game half of all towers had no such floor before floor 22.
- **`fits`**: that floor, and if the moment didn't come there, any later floor without a job, a boss, a crane, a rig, a worm, a night train, a hanging floor or the lift.
- **`wants`**: in the second half of the tides, with enough enemies (`LEAST`, and fewer in the last tide, `IN_THE_END`). At first five enemies had to be within nine metres, and for a bot that never misses the floor broke on none of three towers. `freefall5` guards that. Few enemies are no harm: during the fall at least `MORE` zombies further off come nearer. Never while the player hangs, sits in the iron coffin, lies on the floor or has a parasite on the face (`holds_up`).
- **The fire far below shines through the cracks** (`embers`) from the drop until the floor breaks, and lights the enemies from underneath.
- **When the floor breaks and `holds_up` says no**, the black cracks stay and the floor holds, and the moment comes with a later tide.
- **The other floor and the walls of the tower are made ready early** (`prepare` from the first tide on, `builds` one wall a step while the floor cracks), so the breaking costs less. Enemies begin to fall two each step (`keeps_all`), and are thrown down in the crater one after the other (`hurl`).
- **Two steps are still late:** the step in which the floor breaks takes some 5 ms in the finished app (8 before the search for the most open place counted cleverly, 14 in the debug engine) and the step of the landing some 17 ms, without drawing (18 and 26 before the enemies took turns; measured in the debug engine). What is left is the change to the other floor (`come_to`) and `roomiest`.

## In the air

- **The hold is `airborne`** (`holds.gd`), and `me.dragged` moves the player. `steers` takes the hold back when something stronger has let go.
- **Steering** (`STEERS`, `HEAVY`): slow and heavy, where the player looks. Each shot pushes the player (`RECOIL`), F pulls the player to a slab, SPACE pushes the player off a slab or an enemy, V kicks an enemy who holds the player.
- **The wall** costs health and throws the player back (`scrapes`), and an enemy bursts on the wall (`bursts`).
- **Slabs are solid** (`AnimatableBody3D`), and each slab's way is worked out from the clock and the dice, so friends see nearly the same.
- **Enemies who swim are ordinary enemies** with a `clutch` ([dragged](dragged.md): the hauler). An enemy that a blast has thrown about is limp for a moment and is taken back (`keeps_all`, `adopt`). Brutes, crows and the like don't swim: brutes come down with the wreck, and a zombie further off takes the place of any other kind (a dead host would put a parasite on the player's face).
- **The picture of a zombie further off** becomes a real enemy when there are few (`comes_near`): then `to_spawn` goes down and `alive` goes up, so the count always fits.
- **A shot or a blast tears apart a zombie further off** (`shot_at`, `blast`, `torn` in `adrift.gd`), and the zombie counts as beaten. At first shots went through the pictures, and a player who shot at ten zombies in the air met nobody.
- **Nobody swims through the player's head** (`moves` in `faller.gd`, `show_crowd` in `adrift.gd`): on a picture from the middle of the fall the player saw nothing but the blocks of one face from the inside.
- **Blood, limbs and bodies go up** (`weightless`): an area without gravity, and `upwards` of `bits.gd` turned over.
- **A friend who joins** (`about`, `joins`): during the cracks the friend falls along. Later the friend waits on the floor on which everybody lands, with the same wreckage.
- **With friends everybody falls** (`lets_go_of_all`): a friend who hangs from the edge or sits in the iron coffin when the floor breaks falls as well, and the coffin stands open in the crater (`brings_enemies`). A player alone doesn't: then the floor holds.
- **Nobody dies in the air** (`saves`): without health the player is limp for a moment, with a little health left.
- **No step of the player is longer than `STEP`** (`keeps_in`): a slab that turned into the player threw the player six metres out through the wall of the tower, for one frame.
- **Everything the player rides** stays put (`step` in `adrift.gd` pushes big things away from the player's eyes, but never the slab under the boots: once a slab carried the player 11 m to the side within half a second).
- **With friends** all fall down the hole of the leader (`shared`), and a friend from the other end of the floor is pulled in while the dust hides the floor.

## The landing

- **What is under the boots counts** (`under`, `LANDS`): a slab, crate or coffin costs little, an enemy a little more, nothing at all nearly half of all health. Never death from more than half of all health.
- **Down there** (`begins_again`): nobody else comes, `rush.mood` is `end`, so the last enemy is still the last enemy, and then the next floor comes down as after every floor.
- **Wreckage** (`wreckage`) only stands on cells with eight free cells around, so no way is ever shut.

## What broke before

- **The maps of the two other floors with the same number** were mixed up, because `key_of` in `floors.gd` only asked whether the player had chosen another floor. Now the plan is part of the key.

- **The tower reached up through the fall** (`city.raise_to`): the old floor was thrown away while the new floor still hung 60 m up, so the player saw only the storey at eye level, with black above and below. The new floor's height is set first.
- **A slab over the player's head** is all the player sees, so slabs begin below the player or far above (`breaks` in `adrift.gd`), and nothing big stays right before the eyes (`step`). A slab that the player rides comes back to where the fight is (`steers`).

## Tests

- **`freefall4`** is a player who does nothing sensible: some towers, any key, and anything the console has, at any moment. Afterwards nothing of the fall may be left, and the next floor has to come. `-- freefall4 7 3` is one of the games. **`freefall5`** is a bot that waits for the moment and climbs on. **`plunge2`** (`test_coop.gd`): a friend in the iron coffin when the floor breaks, and a leader who leaves in the air.
- **`freefall`** goes through the whole moment and prints the script time of a step (0.7 to 0.9 ms). **`freefall2`** has what can come between: hanging, no health, blasts, a KABOOM, the console, a landing with little health. **`freefall3`** starts anything the console can start in the middle of the fall. **`plunge`** (`test_coop.gd`) is the fall with a friend, and `amid3` has a friend who joins in the air.
- **For pictures** set `freefall.t` and `freefall.adrift.t` forward by the same amount, instead of waiting for twenty seconds.

The crack runs out from the boots for `DROPS` seconds. Leave a gap after the half-metre drop before `gap_air`. `shaft_pass` follows each six metres of `fallen`, because the player barely moves. Keep the mix running through both impacts. The roof stops the wind while rubble settles and enemies keep fighting. Check `--fight=freefall`.
