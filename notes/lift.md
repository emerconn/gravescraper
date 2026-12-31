---
paths:
  - "game/lift.gd"
  - "game/lift_look.gd"
  - "test/test_lift.gd"
---

# The lift: five floors up on the outside of the tower, with enemies who jump on

After each boss a builders' hoist comes down beside the floor (issue 84, number 30; `arena.lift`, null elsewhere), and takes the player straight to the next boss. The most important thing to keep: the weight on the deck decides the speed, and the player sees that from the lamps and the motor. `lift` in the console puts the player before the lift, and once more goes up.

## Files

| File | What the file does |
|---|---|
| `game/lift.gd` | Where the lift stands, the way up, the storeys that slam down, who jumps on, falling off, the arrival, friends. |
| `game/lift_look.gd` | The deck with the cage, the masts, the motor with the row of lamps, the storeys, the counterweight. |

## Where and when

- **Only from a boss to the next boss**, so no boss is ever left out. The player misses four floors, and gets three more coffins after the boss at the top (`missed` in `yard.gd`).
- **The place** (`place`): a straight side that both bosses' floors have, clear of the next floor over the player's head. On 20 of 240 floors there is none, and then no lift comes (`-- sides`).
- **The way on** (`opens`, `gates_of` in `builder.gd`): below, the parapet breaks and a stand in the way sinks. The floor at the top is built with the gap, so no lamp, cloth or stand is there. A new thing along the edge of a floor has to ask `gates_of`.

## Nobody moves on the way up

- **The deck is a small floor** (plan `lift` in `floors.gd`) with the number of the floor the player leaves. So enemies walk, fly and fall there as anywhere, and the player hangs from the edge of the deck. The city, the old floor and the storeys sink (`sinks`, `tilt` in `city.gd`).
- **Only at the top** everybody and the deck are put 30 metres higher at once (`arrives`), because the new floor belongs there. The jolt and the sparks hide that.
- **`rides()`** stops everything that belongs to an ordinary fight: no enemy of the floor comes, and no floor is cleared. The last enemy aboard dies long before the lift is up, and once a dead boss's bell and the coffins rose out of the deck (2026-12-31): `floor_cleared` in `arena.gd` asks too.
- **Every way to another floor ends the lift first** (`ends`, called by `settle_in`, `go_to_floor` and `go_back`): on the way up the old floor's number belongs to the deck, and a floor built then would be a deck. After the end the lift takes no step more, or the step meets a deck that is gone (suite `lift2`).
- **The number on the display** counts the storeys (`storey` in `arena.gd`), and `wave` stays.
- **The tower below keeps the shape of the old floor** (`tower`): code that raises the tower on the way up gives the tower the shape of the deck, so `raise_to` runs again after that.

## The fight

- **Speed** (`weighs`, `SLOWS`): 1.7 m/s for one player alone, less than half of that with three more. A brute counts four, a dead body half: throw bodies off as well. Never slower than `SLOWEST`, so every ride ends.
- **Who comes** (`JUMPERS`, `DROPS`, `sends`): by the height and not by the clock, so a fast lift meets more enemies at once. Who hasn't jumped when the windows are gone has missed the lift.
- **What the lift costs** (2026-12-31, 1728x1080x2): 290 frames a second with a crowd aboard, 301 while the lift waits.
- **How hard** (`-- robot`, a bot that never misses, 2026-12-31): 40 to 50 seconds, and up to half of all health. With a quarter fewer enemies the bot lost nothing on three of four towers.
- **The storeys** (`stacks`) slam down just ahead of the lift, because the tower has no more floors yet. The boss's floor comes last.
- **Falling off** (`catches`): a chain with a hook hangs under the deck, and the player comes to on the deck again for 40 health (`wakes` in `edge.gd`), alone and with friends. With less health the fall is the end. No window and no cradle there (`falls_from`, `catches_rope` in `last.gd`): both would hang beside a tower that sinks.

## Friends

- **Everybody has to stand on the deck** before the lever works. The leader says who comes and when the lift is up, and every machine works out the speed alone and follows the leader's height once a second (`high`).
- **The message is called `cage`**: `lift` is what the gravity gun does with a friend, and for an hour the new message swallowed the old one.
- **A friend who joins** on the way up stands on the deck at once (`joins`). Suites `aboard` and `amid4`.

## Sound

- All cues are borrowed: `gears` for the motor, `slab_slam` for storeys and plate, `boots_through` for the glass, `groan_steel` and `link_tight` for the strain, `yard_pass` for the counterweight, `collision` for the top, `shackle_burst` for the fall of the lift.
