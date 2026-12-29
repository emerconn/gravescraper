---
paths:
  - "game/crane.gd"
  - "game/mast.gd"
  - "game/crane_look.gd"
---

# The floor that hangs from a crane

A crane takes the floor off the tower and swings the floor out over the cemetery (`arena.crane`, null elsewhere). The floor leans to where the weight is, and the player shoots one of two chains to drop a corner with the crowd on the corner. After a change, look at a drop from the best seat: at a post, looking down the slope.

How the floor leans, who slides and how the player holds on is in [lean](lean.md).

## Files

| File | What the file does |
|---|---|
| `game/crane.gd` | The floor that hangs from a crane: what the floor weighs, the four chains, how zombies come down the chains, railings that break, what rolls and slides, being carried off and put back. |
| `game/mast.gd` | The body of the crane, which stands in the city: the crane comes up on the floor before and goes down again on the floor after. |
| `game/crane_look.gd` | What all of that is made of, box by box. |

## The rules here

- **Nobody goes over the edge without the player**, or the floor empties without a fight: only while a corner is down (`falling`) the edge lets people out (`pours_out` in `lean.gd`), and only then anybody slides limp. Sliding piles press zombies through the invisible fence, so `keeps_in` puts such a zombie back on the deck (2026-12-29, one fight in some 60).
- **No stray shot may wear down a chain**: only what the player aims (`chain` in `hits_wall` in `arena.gd`), never a shot of a drone or the Apache.
- **Ask `arena.is_cleared()`** whether the fight is over, not `arena.next`: `next` is still null until the floor is home.
- **A post on the corner between four cells is in the way of a diagonal step**, and enemies stood head-on against such a post for ever. So `path` in `arena.gd` goes round every corner in `corners`, past the side without fire and without the block of a chain. A new thin thing on a corner needs a line there.
- **No enemy out of thin air**: nobody comes out of a grave here, or over the railing.

## Which floors

- **Which floors hang from a crane** (`HOIST`, `hoisted` in `floors.gd`): floor 7 always, so everybody meets the crane, which is why there's only one way up to floor 7 (`one_way`), and about every other open floor from 13 on.
- **The sea of clouds has a hole** around the crane (`crane` in `clouds.gd`), or nobody on floor 7 sees the crane.

## Weight

- **The balance** (`weigh`, `balance` in `crane.gd`): `weigh` adds up who stands and lies where, and `balance` leans the floor there. Weight alone never leans the floor further than `MOST`. `lurch` lets the floor slip a little every few seconds.
- **The dead stay and count** (`keeps`), and rot only after the floor has landed.
- **Railings break under a pile** that lies against the railing at `MOST` (`press`, `rammed`). That is how the floor gets rid of the dead, so nobody has to clean up.

## The chains, and a corner that drops

- **Two chains are the player's** (`yours`), and the other two always hold. `strain` is a hit, anywhere along the two chains, with whatever the player aims: guns, arrows, V, the axe, explosions, the iron coffin's cannon and fist.
- **The drop** (`gives`, `snap`, `hang_down`): a second of groaning, the corner drops, all of that corner's railing goes in long pieces (`peel`), the winch slips once more (`slips_again`), and the winch heaves the floor up again.
- **The first second of a drop belongs to the view**: nobody at the player's leg (`catches` in `lean.gd`), and piles of girders only pass the player by, never from behind onto the player (`break_loose`).
- **The best seat is on the slope, looking down the slope**, from uphill of a post. For that view there are posts close to each of the player's chains (`put_posts`), no walls between the corners, nothing that stands still on a slope (whatever lies about is loose: `put_litter`), and no money before the drop is over (`holds_back`).

## How zombies come

- **Three roads** (`ROADS`, `let_in` in `crane.gd`): down the chains (`rope` in `enemy.gd`, `climbs_down`), dropped from the arm (`let_fall`), or up through hatches, because the zombies hung under the floor all along.
- **A zombie on a chain that goes, goes too** (`shaken_off`).

## The way home

- **Home takes a while** (`home`, `is_home`): `floor_cleared` calls `home` first, which waits for a corner that is down, and comes again once the floor has landed and the chains are out of the way. No chain goes any more then, and if the player dies nobody clears the floor.
- **The chains go up like real chains** (`whip`; the user, 2026-12-27): once the floor is down, all four are loose ends, and while the hook rises the links stay where the links lie until the links above pull. So the lower end drags over the floor to the middle and swings away.
- **Points of a loose end** are measured from the rigging, so `whip` takes off what the rigging has risen (`rose`).

## With friends

- **The player who leads** says how the floor leans (`lean`) and when a chain goes (`chain_goes`). Each machine works out everything after that alone.
- **What slides hurts** only the zombies that hunt that machine's player, and only such zombies come down the chains.
- **A drop is everybody's** (`FELL` in `coop.gd`, `SUMS`): one player is the bait and another shoots, so each player counts and is paid for all the zombies who went, a moment after the drop is over, when all the falls have been reported.

## Sound

- `--fight=chain,kamikaze` follows a corner all the way back up. The groan gives a second to grab a post. A double horn means the winch has the load again. The dive scream belongs to the drone alone.
- `--fight=chain,corner_paid` compares a falling corner empty and with a crowd. The shackle snaps where the chain goes, the floor drops under both boots. A single tally only after the winch horn and only with money owed. `hoisted` checks both players hear the break and the payout.
- `--fight=heel_free,heel_lost` tests a kick after the first pull and losing the post after five pulls. `hull_slope` uses a straight wall to hear a sliding empty coffin strike once and come to rest.
