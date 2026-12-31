---
paths:
  - "game/lift.gd"
  - "game/lift_look.gd"
  - "test/test_lift.gd"
---

# THE LIFT: the floor with the broken stairs, and the ride up on the outside of the tower

Floor 14 (`LIFT` in `floors.gd`, plan `shaft`) is a separate, unique floor in every run (issue 84, number 30; the user, 2026-12-31: the lift skips no floor, the stairs are broken, and the lift stands next to the broken stairs). The lift is the only way to floor 15, a boss's (`arena.lift`, null elsewhere). The most important thing to keep: the weight on the deck decides the speed, and the player sees that from the lamps and the motor. `floor 14` in the console begins the floor, `lift` puts the player before the lift, and once more goes up.

Until 2026-12-31 the lift came after every boss and skipped four floors. The user didn't want that.

## Files

| File | What the file does |
|---|---|
| `game/lift.gd` | How the stairs break and the lift comes, the way up, the storeys that slam down, who jumps on, falling off, the arrival, friends. |
| `game/lift_look.gd` | The broken stairs, the deck with the cage, the masts, the motor with the row of lamps, the storeys, the counterweight. |

## The floor

- **Which floor, and why 14:** the last floor before a boss is the only one where nothing else big comes (no falling floor, no chains, no crane). Before floors 5 and 10 the first runs and the bridge need the room.
- **The place is always the same** (`DECK`, `MOUTH`, `BROKEN`): floor 14 and floor 15 both end one cell beside the stairs (`area` in `floors.gd`), and there hangs the lift. Suite `-- sides` looks at 120 towers.
- **Nothing shows before the floor is cleared** (the user, 2026-12-31): no broken stairs, no lift and no word on the display. The stairs are built with the floor, but hidden and soft (`wrecks`, `is_hard`), and where the lift will be stands an ordinary piece of parapet (`bars`), because `gates` leaves a gap in the parapet of the floor (`gates_of` in `builder.gd`).
- **What happens then** (`breaks`, `frames`): the stairs grow as on every floor (`GROWS`), the upper half cracks off and comes down (`CRACKS`, `CRASHES`), the steel frame shoots up past the edge (`FRAME`), and the lift comes up the frame (`COMES`) and breaks the parapet away. The lift is ready some nine seconds after the last enemy.
- **A player who stands where the stairs grow is pushed aside** (`stands_aside`).
- **A floor the player comes back to** has the broken stairs from the start (`known`).
- **Fewer enemies than elsewhere** (two of three, `start_wave`), because the ride is the second half of the fight.
- **`lower_next` in `arena.gd` wakes the lift** instead of a floor, and no whole stairs grow (`build_stairs`). `next` is an empty node far up then, so everything that asks `arena.next` knows that the floor is cleared.
- **`stairs_foot` is the place before the lift there**, so the arrow, the lamps and the zombies between the player and the way up are right.
- **A player who falls from floor 15 back down** finds the lift again, and nobody jumps on (`calm`).

## Nobody moves on the way up

- **The deck is a small floor** (plan `lift` in `floors.gd`) with the number of the floor the player leaves. So enemies walk, fly and fall there as anywhere, and the player hangs from the edge of the deck. The city, the old floor and the storeys sink (`sinks`, `tilt` in `city.gd`).
- **Between the two floors lie four dead storeys that are in no count.** The storeys and the tower under the player sink 30 metres, the city only a fifth of that, because the player really climbs one floor. So nothing jumps at the top.
- **Only at the top** everybody and the deck are put one floor higher at once (`arrives`), because the new floor belongs there. The jolt and the sparks hide that.
- **`rides()`** stops everything that belongs to an ordinary fight: no enemy of the floor comes, and no floor is cleared. The last enemy aboard dies long before the lift is up, and once a dead boss's bell and the coffins rose out of the deck (2026-12-31): `floor_cleared` in `arena.gd` asks too.
- **Every way to another floor ends the lift first** (`ends`, called by `settle_in`, `go_to_floor` and `go_back`): on the way up the old floor's number belongs to the deck, and a floor built then would be a deck. After the end the lift takes no step more, or the step meets a deck that is gone (suite `lift2`).
- **The tower below keeps the shape of the old floor** (`tower`): code that raises the tower on the way up gives the tower the shape of the deck, so `raise_to` runs again after that.

## The fight

- **Speed** (`weighs`, `SLOWS`): 1.7 m/s for one player alone, less than half of that with three more. A brute counts four, a dead body half: throw bodies off as well. Never slower than `SLOWEST`, so every ride ends.
- **Who comes** (`JUMPERS`, `DROPS`, `sends`): by the height and not by the clock, so a fast lift meets more enemies at once. Who hasn't jumped when the windows are gone has missed the lift.
- **What the lift costs** (2026-12-31, 1728x1080x2): 290 frames a second with a crowd aboard, 301 while the lift waits.
- **How hard** (`-- robot` on the way from floor 5 to 10, when the lift still did that, a bot that never misses, 2026-12-31): 40 to 50 seconds, and up to half of all health. With a quarter fewer enemies the bot lost nothing on three of four towers.
- **All storeys come down in one piece** (`stacks`, `block`; the user, 2026-12-31), with the boss's floor on top, when the player pulls the lever, and only then the lift moves. Before, each storey fell alone, just ahead of the lift.
- **The enemies in the windows are real enemies** (`prepares`, `pounds`, `jumps`; the user: "look fake and like shit"): whole bodies, two deep, who look at the player and beat against the glass. The enemy who jumps is the very enemy who stood there. Before, each was a box with a box for a head from the night train. The enemies are made one by one while the player takes a coffin, and drawn only near the deck.
- **The frame has a head** (`LONG` metres over the deck) that comes nearer on the way up, and the cables end there (`stretches`).
- **Falling off** (`catches`): a chain with a hook hangs under the deck, and the player comes to on the deck again for 40 health (`wakes` in `edge.gd`), alone and with friends. With less health the fall is the end. No window and no cradle there (`falls_from`, `catches_rope` in `last.gd`): both would hang beside a tower that sinks.

## Friends

- **Everybody has to stand on the deck** before the lever works. The leader says who comes and when the lift is up, and every machine works out the speed alone and follows the leader's height once a second (`high`).
- **The message is called `cage`**: `lift` is what the gravity gun does with a friend, and for an hour the new message swallowed the old one.
- **A friend who joins** on the way up stands on the deck at once (`joins`). Suites `aboard` and `amid4`.

## Sound

- `hoist` records the ride on 14. The motor follows speed and a second rough layer follows load. Both end at the buffer. The body on the planks waits for the chest to reach the deck. The crash below follows the cable break by 5.8 seconds.
