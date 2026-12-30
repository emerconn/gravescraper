---
paths:
  - "game/reach.gd"
  - "game/dark.gd"
  - "game/hole.gd"
---

# The mystery box: an arm in a coffin

The mystery box is a coffin with a hole in the side. The player holds F and the left arm goes in, deeper and deeper, while the enemies the player woke by paying are coming. Reaching in is a gamble with the player's nerve: deeper is better and more dangerous, and nothing in there goes by the clock.

## Files

| File | What the file does |
|---|---|
| `game/reach.gd` | The player's arm in the mystery box (`me.reach`): kneeling, what the arm feels, dragging something out, the tug-of-war for the find, being bitten, and what comes out with the player's arm. |
| `game/dark.gd` | What's in the mystery box, and what comes past the player's hand, when and how deep. No nodes, so a test can put thousands of arms in there. |
| `game/hole.gd` | The mystery box: an old coffin with a hole in the side, everything that shows of what moves in the box, and the box's teeth. |

Try things out in the console: `box` with a name from `DARES` in `reach.gd` (`box tug`, `box whole`). The suite `box` runs thousands of arms.

## One key, and one way out

- **Hold F and the hand goes deeper, let go and the hand comes out** (the user asked which key to use when S pulled the hand out too), with whatever is against the hand, or with nothing, which costs nothing.
- **With something alive against the hand** (`is_alive`, `close_hand`) the player holds on until the creature has moved on. Letting go then closes the hand on the creature, and the creature bites at once. When the creature holds a breath the player lets go at once.
- **The tag** (`says` in `reach.gd`) never says more than what to do now, and falls silent once the player has done the right thing `TEACHES` times.
- **S and a dodge** still pull the hand out empty, for a player who does so by instinct, but no text mentions S or the dodge.
- **The player may go in again** until the player has got something, pulled out `HEADS` heads, or been bitten.

## What the hand feels

- **The same thing always feels, looks and sounds the same**: `feel` in `reach.gd` moves the player, `goes_on` in `hole.gd` shows the box, and both go together, beat by beat (`beat_no`). Change both or neither.
- **What there is** (top of `dark.gd`): cloth slides (something for the pockets, or a bandage that leaves the player with more health than before), cartridges rattle (full guns, and what's in the guns then burns: `hot`), steel yanks the player down (a gun, and light in the cracks means a better gun), hair pulls (a head), something wet closes (the parasite), something warm breathes (a zombie).
- **A light may lie** (`lure`, from floor `LIES_FROM`, and only once the player has seen a real light): the light swells and fades, doesn't knock and weighs nothing, and what holds the light up bites.
- **The whole body tells the player** (`moves`, `tips`), because the player's eyes are on the enemies who come. Along the wall the player leans back so that the shoulder and the hole stay in the picture (`seat`, `BESIDE`). `cape` in `limbs.gd` hides where the arm begins.
- **Nothing goes by the clock** (`rate`, `gap`, `luck`, `nerve` in `dark.gd`), so no player can learn one right depth. `weigh` says how likely each find is at each depth.
- **The odds** (suite `box` prints how three kinds of players do): a player who only wants the best should get the best in less than half of all boxes.

## The bite

- **A held breath comes before every bite** of a player who holds on (`HOLDS` in `dark.gd`): every sound stops, the rags are sucked in, the candles go down and the box drinks the light whichever way the player looks (`darkens`, less where the room is dark anyway).
- **The deeper, the longer the way out** (`WAY_OUT`): a hand that is still in there gets nipped (`caught`), or the player has a tug-of-war for the gun that the hand was dragging out (`tug`).
- **Each time the box snaps shut behind the hand** (`escaped`, `snaps`) more enemies wake and the biter sleeps less deeply, or every player would just go in again until the light shines.
- **After `PATIENCE` times the biter comes out** through the lid, into the player's hand (`climbs_out`). The box is done for and the money gone. Without that limit a player who only ever pulled out in time made a fortune.
- **Once bitten** (`bitten`, `chewed`): the player's face is against the boards beside the teeth, and the player tears loose as from a parasite, by pressing F. Shooting into the hole helps (`shot_at`). Then the box is done for.
- **What comes out with the bitten arm** (`tears_loose`): the parasite, or an arm that climbs up the sleeve to the throat, or now and then (`WHOLE`) a whole zombie, and the player has the zombie by the throat, nose to nose ([throat](throat.md)).
- **An arm on the sleeve** (`on_my_arm`, `knocked`): the player cuts or shoots the arm off, or hits the arm `ARM.blows` times and has the arm for a club.

## Money and finds

- **Paying** (`opens` in `shop.gd`) happens when the hand is in the hole, and wakes enemies (`wake` in `arena.gd`). An enemy that the box woke pays nothing (`worthless`).
- **When the money comes back**: after a bite (`bitten`), and when the floor is cleared or the box broken before the player got anything, but then only if the player never woke the biter (`snaps` is 0, `_physics_process` in `shop.gd`).
- **What the hand has closed on belongs to the player**, whatever interrupts the player (`give`).
- **A gun the player has no room for** (`offers`) hangs from the player's fist until the player has thrown the gun away (V) or let the gun take the place of another gun. A gun better than the new gun is only ever swapped if the player says so (F; `worse`). **Never take a gun from a player without asking.**
- **Once the floor is cleared the box stays shut**, or there'd be no risk.
- **What bursts right in front of the player's eyes must be small** (`gore` in `reach.gd`).

## Friends

- Each friend runs `gun_flies` for a thrown find. Play the impact locally on each machine to avoid a second hit.
- **`hole.says`** shows something on every friend's machine.
- **Whose arm is in there** goes with how the friend looks (`reaches` in `mate.gd`, `arm_in` in `coop.gd`), and a box without an arm inside forgets what was going on (`calm`, `FORGETS`), so no machine has to say when the reaching is over.
- **F takes a friend by the collar** and pulls the friend out (`Collar` in `reach.gd`).
