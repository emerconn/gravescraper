---
paths:
  - "game/crane.gd"
  - "game/mast.gd"
  - "game/winch.gd"
  - "game/links.gd"
  - "game/crane_look.gd"
---

# The floor that hangs from a crane

A crane takes the floor off the tower and swings the floor out over the cemetery (`arena.crane`, null elsewhere). The floor leans to where the weight is, and the player shoots one of two chains to drop a corner with the crowd on the corner. After a change, look at a drop from the best seat: at a post, looking down the slope.

How the floor leans, who slides and how the player holds on is in [lean](lean.md).

## Files

| File | What the file does |
|---|---|
| `game/crane.gd` | The floor that hangs from a crane: what the floor weighs, the four chains, how zombies come down the chains, railings that break, what rolls and slides, being carried off and put back. |
| `game/mast.gd` | The body of the crane, which stands in the city: where there is room for the crane, the arm, the cable and the drum, and on which floors the crane stands. |
| `game/winch.gd` | What the crane does with the chains once the floor has landed: shackles burst, the winch pulls, the arm turns, and the load hangs still. |
| `game/links.gd` | Loose chains: how the links fall, lie on the floor in loops, push each other apart, and sleep. For the fight (`crane.gd`) and for the winch. |
| `game/crane_look.gd` | What all of that is made of, box by box. |

## The rules here

- **Nobody goes over the edge without the player**, or the floor empties without a fight: only while a corner is down (`falling`) the edge lets people out (`pours_out` in `lean.gd`), and only then anybody slides limp. Sliding piles press zombies through the invisible fence, so `keeps_in` puts such a zombie back on the deck (2026-12-29, one fight in some 60).
- **No stray shot may wear down a chain**: only what the player aims (`chain` in `hits_wall` in `arena.gd`), never a shot of a drone or the Apache.
- **Ask `arena.is_cleared()`** whether the fight is over, not `arena.next`: `next` is still null until the floor is home.
- **A post on the corner between four cells is in the way of a diagonal step**, and enemies stood head-on against such a post for ever. So `path` in `arena.gd` goes round every corner in `corners`, past the side without fire and without the block of a chain. A new thin thing on a corner needs a line there.
- **No enemy out of thin air**: nobody comes out of a grave here, or over the railing.

## Which floors

- **Which floors hang from a crane** (`HOIST`, `hoisted` in `floors.gd`): floor 7 always, so everybody meets the crane, which is why there's only one way up to floor 7 (`one_way`), and about every other open floor from 13 on.
- **The sea of clouds has a hole** from the tower to where the crane has carried the floor (`crane`, `opens` in `clouds.gd`): no cloud may ever hide the chains (the user, 2026-12-29). The floor never moves, the city goes the other way, so ask `city.outside` where the floor is over the city. The hole once stayed over the tower.

## Weight

- **The balance** (`weigh`, `balance` in `crane.gd`): `weigh` adds up who stands and lies where, and `balance` leans the floor there. Weight alone never leans the floor further than `MOST`. `lurch` lets the floor slip a little every few seconds.
- **The dead stay and count** (`keeps`), and rot only after the floor has landed.
- **Railings break under a pile** that lies against the railing at `MOST` (`press`, `rammed`). That is how the floor gets rid of the dead, so nobody has to clean up.

## The chains, and a corner that drops

- **Two chains are the player's** (`yours`), and the other two always hold. `strain` is a hit, anywhere along the two chains, with whatever the player aims: guns, arrows, V, the axe, explosions, the iron coffin's cannon and fist.
- **Orange means: shoot here** (`awake` in `crane.gd`; the user, 2026-12-29): on the way out and on the way back the two chains are plain steel, and light up at the moment from which hits count.
- **No hit counts before the floor hangs in place** (`strain`; the user, 2026-12-29): sparks and a ring, but no damage. Before, the chain gave the moment the floor arrived.
- **The drop** (`gives`, `snap`, `hang_down`): a second of groaning, the corner drops, all of that corner's railing goes in long pieces (`peel`), the winch slips once more (`slips_again`), and the winch heaves the floor up again.
- **The first second of a drop belongs to the view**: nobody at the player's leg (`catches` in `lean.gd`), and piles of girders only pass the player by, never from behind onto the player (`break_loose`).
- **The best seat is on the slope, looking down the slope**, from uphill of a post. For that view there are posts close to each of the player's chains (`put_posts`), no walls between the corners, nothing that stands still on a slope (whatever lies about is loose: `put_litter`), and no money before the drop is over (`holds_back`).

## How zombies come

- **Three roads** (`ROADS`, `let_in` in `crane.gd`): down the chains (`rope` in `enemy.gd`, `climbs_down`), dropped from the arm (`let_fall`), or up through hatches, because the zombies hung under the floor all along.
- **A zombie on a chain that goes, goes too** (`shaken_off`).

## The way home

- **Home takes a while** (`home`, `is_home`): `floor_cleared` calls `home` first, which waits for a corner that is down, and comes again once the floor has landed and the chains are out of the way. No chain goes any more then, and if the player dies nobody clears the floor.
- **`touch_down` gives hook and chains to the winch** (`takes` in `mast.gd`), and `leave` only waits until `is_clear` says that the chains are beside the next floor, never longer than `leaves` seconds.

## The crane takes the chains away (`winch.gd`)

- **The user, 2026-12-29**: the chains just floated into the sky and disappeared. The floor's own script used to lift the hook 60 m, right through the arm that hung 13 m over the hook, with no cable left, and then hid everything.
- **Nothing on the hook moves without the cable**: only the length of the cable and the turn of the arm are set, and hook, chains and lamp are worked out from there. When the crane comes for a floor, the hook also swings in with the arm and comes down on the cable (`came` in `crane.gd`).
- **The scene**: shackles burst one after another (`OPENS`), the drum pulls (`winds`), the arm turns (`turns`), the next floor comes some 11 s after the blow, the drum lets the load down beside the tower (`DOWN`, or the next floor would hide the load from the player below), and some 23 s after the blow the load hangs still.
- **What swings loses speed against the arm, not against the air** (`carried`): against the air a load that the arm carried at 8 m/s hung back as far as a load in a storm.
- **At rest nothing runs** (`rests`): both `_process` and `_physics_process` are off, and `mast.gd` sets no place twice, because even the same place again makes every lamp in reach draw all shadows.
- **The arm hangs as high as the chains are long** (`high`): some 20 m over the hook, or the ends of the chains would not come clear of the lamp posts.
- **The load goes with the crane, and the crane belongs to no floor**: the crane stays on the floors after (`still_up`, `LASTS`) until a floor could come down on mast, arm or chains, a boss comes, or another crane is needed.
- **A friend who comes late**, and a player from the console, get the load at rest (`put_at_rest`).

## Loose chains (`links.gd`)

- **How a chain moves** (`falls`): from the hook down, each point between two links is put back to the right distance from the point above, once, and the point above feels nine tenths of that. So chains never stretch.
- **Links never lie in things** (`looks_at_floor`, `stands`; the user, 2026-12-29): the chains ask the physics what stands around the hook and keep a height for every 20 cm, each thing wider by half a link. A pile was once one block for each cell, and links lay a quarter of a metre deep in the girders. The chains look again every second while awake. `sinks_in` in the suite `hoist` measures how deep a link lies.
- **A chain passes a post on one side** (`passes`; the user, 2026-12-30: "sticks and hugs"): where the first link touched the post. With the nearest side for each link the chain was threaded round the post.
- **Without a screen a multimesh forgets every place**: a test that asks `get_instance_transform` always hears the same, so work the links out from the points.
- **Links never lie in links** (`pushes_apart`; the user, 2026-12-29): two points that aren't neighbours push each other apart up to `LEAST`, on the same chain and between chains, so a chain piles up in loops. Both broken chains hung from the very same point before, and looked like one. Each chain now hangs from a separate corner of the hook's ring.
- **Pairs are looked for every fifth step** (`looks_for_near`): all points are sorted along one slanted line, and each point only looks at the next few.
- **What two broken chains cost** (2026-12-29): 0.06 ms a step and 0.02 ms a frame while awake, nothing while asleep.
- **Always asleep after some nine seconds** (`TIRES`): a chain that hangs over the edge of a crate slips back and up again for good, so after seven seconds each point may only move less and less.
- **What wakes the chains**: a shot past or into a chain (`rattles`), a blast or a blow (`shock`), a player who walks into a chain, and the floor leaning more than `TILT` away. Not the wind that rocks the floor all the time.

## Where the crane stands (`plan` in `mast.gd`)

- **Every floor reaches out to another side**, up to 48 m from the middle, and the mast at one fixed place went right through some floors. So the crane stands on the right or on the left, and the arm turns either way, wherever mast and chains are clear of the floors before and after, whichever of the two floors the player takes.
- **Always on the side of the cemetery**: on the other side the floor would hang in a skyscraper.
- **From floor 20 on floors are so big** that now and then there is no such place. Then the crane stands as clear as possible of the crane's floor, and goes down early.

## With friends

- **The player who leads** says how the floor leans (`lean`) and when a chain goes (`chain_goes`). Each machine works out everything after that alone, also what the winch does, with the same dice.
- **What slides hurts** only the zombies that hunt that machine's player, and only such zombies come down the chains.
- **A drop is everybody's** (`FELL` in `coop.gd`, `SUMS`): one player is the bait and another shoots, so each player counts and is paid for all the zombies who went, a moment after the drop is over, when all the falls have been reported.

## Sound

- `--fight=chain,kamikaze` follows a corner all the way back up. The groan gives a second to grab a post. A double horn means the winch has the load again. The dive scream belongs to the drone alone.
- `--fight=chain,corner_paid` compares a falling corner empty and with a crowd. The shackle snaps where the chain goes, the floor drops under both boots. A single tally only after the winch horn and only with money owed. `hoisted` checks both players hear the break and the payout.
- `--fight=heel_free,heel_lost` tests a kick after the first pull and losing the post after five pulls. `hull_slope` uses a straight wall to hear a sliding empty coffin strike once and come to rest.

- `--fight=take_chains` checks a loose link shot, links on the floor, the four pins, the drum, the arm and the brake. Each clatter uses the fastest link. Stay silent while catching up with a friend. Keep `winch` for a corner, `yard_drum` for taking the chains away.

A blow or shot on an orange chain lowers `link_strike` with force. A loose link rings higher.
