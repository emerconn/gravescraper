---
paths:
  - "game/rope.gd"
  - "game/ropes.gd"
  - "game/ballast.gd"
  - "game/lifeline.gd"
  - "test/test_rope.gd"
  - "test/test_snarl.gd"
---

# HANGMAN'S ROPE: a gun that ties two things together

The gun shoots a rope with two ends (idea 8 of issue 84: "Tie an enemy to an enemy, to a crate, to the brute, to the crane, to a warhead. Kick one end over the edge, and watch the rope get tight"). The most important thing to keep: whatever goes over the edge takes everything on the rope along, and no floor ever waits for an enemy on a rope.

To try: `give hangman`, or `rope edge`, `rope wall`, `rope crowd` and `rope hang` in the console, which tie the ropes without a shot.

## Files

| File | What the file does |
|---|---|
| `game/ropes.gd` | All ropes (`arena.ropes`): the trigger, the harpoon in the air, what cuts a rope, drawing, friends, the console. |
| `game/rope.gd` | One rope: two ends, the knot that winds, the pull, the edge, the noose, the tripwire, and how the rope hangs. |
| `game/ballast.gd` | A crate that a rope has torn out of the crate's place. |
| `game/lifeline.gd` | The player falls with the rope still in the gun, hangs on the rope, and climbs up. |
| `test/test_rope.gd`, `test/test_snarl.gd` | The suite `rope`, and `snarl`: a bot that ties everything together in the middle of everything else. `-- snarl 7 3` plays seed 7 for three minutes. |

The gun's numbers are the line `hangman` in `guns.gd` ([guns](guns.md)), and the two special attachments are `gallows` and `fuse` in `fits.gd`.

## The trigger (`ropes.gd`)

- **One round is one rope with both ends.** The first shot sticks one end. Then a tap (`TAP`) shoots the second end, and holding the trigger pulls the enemy to the player (`hauls`). With the first end in a wall there is nothing to pull, so the second end flies as soon as the trigger is down: before, a long press did nothing at all, and the gun seemed broken. R lets go of the rope.
- **While one end is in the gun** (`held`) the gun doesn't reload, and changing the gun drops the rope.
- **A harpoon makes the smallest hole of all** (`bores` in `ropes.gd`, `hole_of` in `wounds.gd`): with the hole of an arrow one harpoon in twenty shot off the very arm the harpoon stuck in, and the rope fell.
- **The first step of a harpoon asks how far the gun is**, so `shoots` works out both ends first. Without that the gun was at 0, 0, 0, and no harpoon got further than one step from floor 5 on.
- **Pulling is no switch** (`hauled`, `is_hauling`): only the step in which `waits` looks at the trigger counts. As a switch the rope pulled on for good when a blast threw the player down with the trigger held.
- **Crows and parasites** (one body part) take the harpoon like a bullet. A parasite never goes limp, so a rope on a parasite would have tried again in every step.
- **An enemy who hangs on the outside of the wall** (`clinging`, `debt.gd`) lets go and falls when a rope pulls, because `debt.gd` counts that enemy.
- **What an end sticks in** (`bites`, `sticks`, `on_thing`): a body part, a wall, a crate, or anything loose (a warhead). `End.kind` is gun, flies, enemy, thing, fixed or loose. When a body part comes off or a wall breaks, the end is loose (`lets_go`, `looks_after`).

## The pull (`rope.gd`)

- **Everything is one rule** (`pulls`): when the way between the ends is longer than the rope, both ends get speed towards each other, shared by weight (`weight`, `HEAVY`). `INF` doesn't move: a wall, a boss, the player.
- **The knot** (`winds`, `meets`): the rope gets shorter faster and faster until the ends meet. Two enemies break each other's bones (`slams` in `guns.gd`), a wall gets a crater. After that the rope is a leash (`LEASH`), or a gallows if the end in the wall is higher than `HIGH`.
- **A healthy walker lives through the first blow** (`slams`, on the floor where the gun is first sold), or there would be only dead bodies on every rope, and nobody to drag, hang or throw over the edge.
- **Speeds, not forces:** the rope raises the speed of all body parts along the rope and never lowers the speed. Forces on one light arm made the joints stretch.
- **`resting` has to be 0** when a rope takes an enemy off the feet: with an old value the enemy stood up again in the same step, and a brute pulled at a statue.
- **One enemy goes limp in each step** (`may_fell`), because eleven bodies are made for each.

## Over the edge

- **The rope runs over the parapet** (`find_bend`). The parapet stands outside the last cell of the floor, so the corner of the rope is 0.72 m past the floor.
- **`rope edge` only takes an edge where a push works** (`free_edge` asks `look_at_edge` in `brink.gd`), and the row there has five times the health: beside a post V never sends an enemy over, and two blows killed the first two enemies at the rim, so nobody went over and the rope lay there.
- **Whatever hangs outside is five times as heavy** (`sinks`, `SINKS`), and so is every enemy that is on the way there (`sinking`). Without that three standing enemies held a fourth who hung outside for good.
- **Up the parapet and over** (`heaves`): 1.7 m before the edge the enemy is carried over the stone with nothing solid in the way. Pulled straight at the stone, the enemy got stuck with one half on each side.
- **An enemy who is over the parapet falls down along the wall:** the rope only stops the flight outwards. Before, the rope pulled the enemy back in, and a kick was worth nothing.
- **A leash holds and doesn't throw** (`speed` in `pulls`): with the strength of the knot, a post flung a kicked enemy four metres back over the post.

## No floor waits for a rope

- **A living enemy on a wall** works loose after `FRAYS.wall` seconds, a brute or a boss after `FRAYS.heavy`, and any rope is gone after `LASTS`.
- **Hanging in the air kills** (`strains`, `CHOKES`): nine seconds by the neck, a little longer by a leg or an arm. So nobody hangs outside the tower alive. The enemy fights all that time, weaker and weaker ([thrown](thrown.md), muscles). Before, the noose killed in three seconds and the shins were pushed about.
- **A long fall into the rope** (`jerks`) tears off the head, the arm or the leg that the rope is tied to.
- **When an enemy is put somewhere else** (`goes_under`, `astray.gd`) the rope is far too short and tears (`FAR_OFF`). All ropes go with the floor (`floor_no`).

## What cuts a rope

- **Fire** (`scorched`): a burning floor under the rope, a burning enemy at one end, and the wave of a KABOOM. **Blades** (`slashed`): the scythe and the axe.

## The player on the rope (`lifeline.gd`)

- **The rope holds a player who falls** when the first end is stuck in a wall or the floor and the other end is still in the gun: a jerk, then Space climbs hand over hand. Each rope does that once, and gives way after `HOLDS` seconds.
- **The rope counts on the crane's floor too:** no floor lies below there, but the rope is tied to the floor that hangs from the crane.
- **After a gap of two steps the old fall is forgotten** (`stepped`): the console or a new floor can take the player away in the middle, and the next fall would have hung on a rope that is long gone. Whenever the rope lets go, `slips` starts the fall again from right there.
- **F belongs to the zipline hook alone** ([edge](edge.md)). The last metres over the edge are the hook's (`arrives` in `hook.gd`). `last.doomed` counts here too.

## With friends

- **The machine of the player who shot the rope pulls**, and takes over every enemy on the rope (`ties`, `has_hold`). The message `noose` tells the friends about each end that gets hold of something or comes loose, and each friend's machine works out how the rope hangs.
- **A friend who hangs outside or falls takes a rope that flies past** (`saves_friend`, `CATCH`): the message `noose` with `save` goes to the friend, and the friend comes up without a key (`saved` in `lifeline.gd`).
- **`about` looks at both ends once more:** when both enemies are gone in the same step, the rope has only noticed one end, and the message asked a freed enemy for a number.
- **A friend who comes later** hears about all ropes: the leader's with the state of the floor, everybody else's three seconds later (`meets_friends`). When a friend leaves, the friend's ropes fall on every screen.
- **A crate on a rope** moves on the machine of the rope, and the friends are told ten times a second where the crate is (`follows` in `ballast.gd`).

## What the rope looks like

- **The rope goes round the body part** (`noose`, `loop`): twice, right where the harpoon went in, with the hangman's knot on the side that the rope leaves. A rope in the head ends at the neck, in the knot under one ear (`under_the_ear`), so everybody sees a noose, and the rope goes up beside the head instead of through the skull. Before, a rope just ended in an enemy, and looked like an arrow with a tail.

## What the ropes cost

- **One multimesh for all ropes, one for the hooks and one for the loops.** `trips` first asks how far away an enemy is. Ropes sleep when nothing moves (`calm`). Six ropes that pull twelve enemies together cost 0.3 ms a step on average and 1.7 ms at most in the debug engine (`cost` in the suite, 2026-12-29).

## Sound

- `--fight=harpoons,noose` checks the powder charge, line whistle, winding knot, noose and fuse. Send each short pull through `ropes.sound` so friends hear the same rope. The fuse follows `along` to the second end. A hanging player hears individual strands break before the snap.

The gasp thins as health falls. Leave more space between breaths near the end. `--fight=gallows` waits for silence.
