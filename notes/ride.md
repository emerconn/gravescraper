---
paths:
  - "game/ride.gd"
  - "game/saddle.gd"
  - "test/test_ride.gd"
---

# Riding the brute

Idea 4 of issue 84: jump onto a brute's back, hold on with the left hand, steer by the ears, run through the crowd and through walls, and at the end out over the edge. The most important thing to keep: a ride always ends, and every way off goes through `flight.gd`.

To try: `saddle` in the console, then F.

## Files

| File | What the file does |
|---|---|
| `game/ride.gd` | The ride (`me.holds.on.ride`, `rider` in `brute.gd`): getting on, the run, the bucks, the arm over the shoulder, the edge, and every way off. |
| `game/saddle.gd` | What the player sees: the ear in the left fist, the strands that tear, the boots on the ribs, and the ear on the display. |
| `test/test_ride.gd` | The suite `ride`. The last word starts one part alone: `-- ride at_the_edge`. |

## The player and the brute, step by step

- **The brute is moved from the player's step** (`carries`, called in `player.gd` instead of `move_and_slide`): brute first, then the player's eyes. In two separate steps the eyes were always 13 cm behind at full speed. `step`, which `enemy.gd` calls through `clutch`, does nothing while the player is up.
- **Between two steps** (`show_at`) brute and pieces are shown on the way from the last pose to this one, like the player's eyes. Without that the brute's head trembles before the player's eyes on a fast screen. `keeps_still` puts the true pose back before the next step.
- **Whatever is a `clutch` needs** `step`, `let_go(false)` and `smarts`: `vents.gd` calls `smarts` when an enemy in a hold stands in the fire of a grate. The ride had none, and the first brute ridden over a glowing grate was a script error.
- **`rider` in `brute.gd`** is asked how the brute holds hips, chest and arms (`bears`, `reaches`, `gallops`). A new pose belongs there, not into `walk`.
- **Where the player sits** (`seat`): low behind the head at a run, up on the neck at full speed. Lower, the brute's back hid gun and hand in the pictures. Friends see the rider 25 cm further up, or only the head shows (`mate.gd`).
- **The player has no body to bump with** while riding (`collision_mask` is 0, `let_go` sets the mask again). `sits` keeps the eyes out of walls and ceilings.

## The run

- **Walls and doorways break** (`bursts`) as for the iron coffin, a whole cell at a time, and cost the brute health and the player grip. Walls that carry the stairs or the stands stay (`may_fall`), and there the brute turns.
- **The fence stays** in the brute's way: only `tips_over` takes a brute over the edge, so no brute ever falls by accident with the player.
- **A brute in the brute's right mind turns before the edge** (`WARY`), unless the player drives the brute on or pulls there. After `LASTS` seconds the brute has had enough (`goes_mad`), runs for the nearest edge, and listens to the ears no more than a little. After `RAVES` more seconds the player flies in any case: on a walkway no edge is in reach, and a player with `god` rode there for ever.
- **A tunnel of the worm is no edge** (`in_hole`, `brink`): the hole is a gap in the map, and a ride at the rim once threw the player off the tower in the middle of the floor. The fence round the hole keeps the brute out.
- **Enemies in the way die** (`tramples`), one a step, because a body that goes limp is a lot of work. The bodies fly to the side: straight ahead the player rode blind in a cloud of blood.

## The grip

- **Both ears are bigger than a brute's** (`FLAP`), and the fist hauls the left ear a hand's breadth out from the head: before, the fist covered the ear, and the player saw a bald block.
- **The ear is the grip** (`grip`, `tears`): seven strands, in the player's fist and on the display. No bar and no number.
- **What costs grip** is in `COSTS`. Ducking under the arm gives some back, and the brute hits the brute's own skull.
- **C is right from the moment the tag says so** (`FIST.tells`): the duck lasts as long as the arm still needs. Ducking early is too early.
- **A shot into the arm** stops the arm too.

## Off again

- **SPACE** at any time. Near the edge, and always once the tag says so (`runs_out`), the player jumps back onto the floor, and the brute runs on alone (`alone`, `runs_on`). `over` is true by then, so `moves` must not stop there: for a day the brute ran on the spot, and only a jump in the very last moment sent the brute over.
- **`tips`** is the last moment: the brute has broken the parapet and hangs over the edge for `TIPS` seconds. After that the player falls with the brute like after any fall (`goes_with`), and the zipline hook helps.
- **While the brute hangs there the player sits out over the parapet.** Whatever ends the ride in that moment (ice, a shot, a brute that is gone, a KABOOM) ends with a hand on the stone, the fall, or a place on the floor (`falls_off`). Before, the player fell down through nothing, twelve metres deep. A dead brute takes the player along (`goes_with`).
- **Nothing deferred may live in the ride:** a call put off with `call_deferred` doesn't keep a RefCounted alive, and the ride is freed as soon as the ride is over. So `falls_off` is static and gets everything with the call. The saddle lets go of the ride (`goes`), or both stay in memory for ever.
- **A dead brute slides on** with the player on the back (`slides`). A brute blown to pieces doesn't, and the player jumps.
- **Whatever is stronger in `holds.gd`** ends the ride: a parasite, a KABOOM, a friend's gravity gun, the last blow. So do ice, current, a lost leg, another floor, and a friend who takes the brute over.
- **Nobody rides a brute that a friend rides** (`ridden`), and no brute lets anybody up again within `AGAIN` seconds.

## Sound

- Each lost strand snaps higher. A buck can tear several strands at once, so the game spaces the tears 55 ms apart. The reaching arm sounds on the side of the raised hand. A duck leaves a skull crack. The two-part bellow warns of the edge.

## Friends

- **Hardly anything is sent for the ride alone:** the brute belongs to the rider's machine, the pose goes over the line as for every enemy, and the friend's body copies the rider's body. Only the piece of parapet has a message (`ramming`).
- **Who sits there** is the second byte of `shows` in `brute.gd` (`ridden`). With that number `mate.gd` puts the friend onto the brute (`mount`, `seat`): the poses of brute and friend arrive apart, and the friend sat in the air, 1.6 m behind the brute. `goes_along` puts the friend there once more after the enemies have moved in the same frame (2026-12-31). A rider who has jumped off doesn't count (`over`), or friends see the rider run over the edge with the brute.
- **A friend who comes in the middle** of a ride sees the rider too, and the gap in the parapet: a line in `amid3` tests that.
