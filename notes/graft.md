---
paths:
  - "game/graft.gd"
  - "game/staff.gd"
---

# The brute's arm on the player's arm, and the necromancer's staff

The player shoots off a brute's arm, shoves a hand into the arm, and hits with the brute's fist until the arm is a bone and breaks. The necromancer's staff is held in the same left hand, and raises three friendly zombies, once. In the console: `arm brute`, `arm both` and `arm necromancer`.

## Files

| File | What the file does |
|---|---|
| `game/graft.gd` | A brute's arm (`me.graft`): how the arm comes off, how the player's hand goes into the arm, what the arm does on V, what the arm does without the player, and how the arm wears down to a bone. |
| `game/staff.gd` | The necromancer's staff with the necromancer's dead hand on the wood: on the floor, in the player's hand, and how the staff is lifted, once, and bursts. |

## Which arm, and where the arm lies

- **Only a brute's arm goes on, and no nails** (the user, 2026-12-26: "no nailing arms. i shove my hand into the brute's hand"; `WAYS`). Other enemies' arms are clubs ([throat](throat.md)).
- **The arm on the player is the very arm the player shot off**, holes and all: an arm that comes off with the hand is `tag`ged with the arm's own blocks (`cells`).
- **The holes have a purpose**: players should aim for the shoulder. An arm shot through at the shoulder falls whole (`falls`), and holes in the fist count most against the player (`share`, `strength`; `quality` tells the player).
- **An arm good enough to wear** (more than `RAGS` left) lies there for `LIES` seconds and crawls to the player over the floor (`Loose`). An arrow shows the arm until the player has put an arm on once (`points_out`).
- **The grave wants the arm too** (`rest.gd`): a brute's arm crawls to a grave like other limbs, but for the first `YOURS` seconds the arm is the player's (`is_yours`), and after that the player can still steal the arm on the way there.

## Putting the arm on

- **The steps** (`STEPS`, `put_on`; about a second): the player's boot kicks the arm up, the arm hangs across the view with the open end to the player, the fist goes in with a jerk and sticks at the wrist, a second shove takes the fist in past the elbow, the big hand twitches and closes. Only then does the arm belong to the player.
- **Blood round the wrist in small drops** (`wells`): the ordinary `bleed` filled half the screen from there.
- **How deep the fist is** (`deep`, in metres past the big elbow): the same line draws the whole move, and F kept down draws the fist back out (`pulls`).
- **The big hand is open before the last shove** (`opens`, `curl`): the blocks of the big fist hang on the hand as four fingers, folded out. Folded in, the fingers are the fist again.
- **The arm hangs in the air until the hand is in** (`LIES_ACROSS`), and doesn't follow the player's hand, or the player wouldn't see the fist go in.
- **Any hit or a dodge stops the player** (`still`) while the hand goes in, and the player can't shoot. The arm then lies there again.

- **Close to something the elbow bends out** (`elbows_out`, `touches_wall`; the user, 2026-12-31: "the forearm retracts and clips through the bicep"): the forearm turns up along the wall. Before, the forearm turned back towards the player, through the upper arm.

## Hitting

- **V is a haymaker**, and V kept down is a jump and a pound (`HOLDS_BACK`, `pounds`), harder the further the player falls. No enemy is hit through a wall (`gets_to`), and without breath every blow is half as strong (`tired`).
- **V with a zombie by the throat** closes the fist round the throat (`squeezes`).
- **Only the big blows have a separate path** (`swung`), in from the left: the fist meets the enemy's face in the middle of the view and stays there for a moment (`stuck`) before the enemy flies, and the blood goes away from the player. Otherwise the player would see neither the fist nor the face.
- **How long the arm lasts** is only ever what is left of the arm, never a clock or a number: `wear` takes blocks off (`meat`, the bone last), and `breaks` leaves the end in an enemy's face.

## How the arm looks and moves

- **The arm is a costume over the player's left arm** (`dress`): `limbs.gd` puts the left arm wherever the left arm belongs, then `dress` lays both pieces of the brute's arm over the left arm, the upper piece always from behind the player's eyes (`ROOT`), so that the player never sees where the arm ends.
- **Nothing else has to know about the brute's arm**: `graft` in `holds.gd` is the weakest hold of all, and takes the hand again when the hand is free. While something else has the hand, the brute's fist is where the player's fist is (`bent` 1). **Try anything new for the left hand with a brute's arm on**, and look at the result.
- **When nothing wants the left hand** (`flow`) the brute's arm is longer than the player's arm: the player's hand ends in the brute's elbow, and the arm moves late, on springs.
- **The arm isn't dead, and the player has to see so** (`lives`, `wants`): carried low in the corner of the view, and in a quiet moment the arm feels along the player's gun or points at an enemy through the walls. The arm never moves the player's aim.
- **The knuckles only leave blood while the arm is `wet`**, because a trail would push the fight's own stains out (`SPLATS` in `stains.gd`).

## Two arms

- **TWO ARMS on the dead tree** (`arms` in `nails.gd`; the user, 2026-12-31: "putting on dual brute arms, instead of just the left arm"): with a brute's arm on the left, F puts the next one on the right (`next`). With both on, a third takes the place of the weaker one.
- **The right arm is the left arm in a mirror** (`me.graft2`, a second `graft.gd` with `side` 1): every pose is written down for the left arm, `view` gives mirrored eyes, and `flip` and `turned` mirror pushes and turns. Change a pose for the left arm, and the right arm changes too.
- **No gun**: the hold `graft_right` leaves no SHOOT, and `graft2.how` puts the gun away (`move_grip`), not `away` in `holds.gd`, because then the player could neither dodge nor reach into a pocket.
- **The mouse** (`clicks`): left click the left fist, right click the right fist, both within the wind-up or V the slam (`slams`). In the slam the left arm does the work of both (`paired`, `SLAM`), and both wear down.
- **The left arm is gone first** (`crosses_over`): the right arm goes over to the left within `CROSSES` seconds, and the gun comes back. So there is never an arm only on the right. F kept down takes the right arm off first.
- **The player's right fist** (`glove`, `shows_glove`) is in the big elbow, as the left palm is, and `hand_of` in `limbs.gd` knows the glove.

## The gun meanwhile

- **The gun is in one hand, but never locked** (`onehand.gd`; `cradles`, `cradling`, `swaps_hands`): the gun is laid across the brute's arm to reload, and the player's right hand does what the left hand always did, with the gun's own reload. The right hand drinks sodas, too.

## Friends

- **What the arm is made of** (`said`) is told only when the arm changes. A friend's machine keeps the news for players the friend can't see yet (`wears` in `coop.gd`). Where both pieces are goes with the player's hands (`graft upper`, `graft lower` in `mate.gd`).
- **An arm that falls whole is sent as the arm is** (`tells_lies`, `lies_too`), because from the missing pieces friends would only get half of the arm.
- **Two players can't have the same arm** (`friend_took`): the arm goes to the player who came into the game first.

## The necromancer's staff

- **Where the staff comes from** (`drops_staff` in `rites.gd`): when a necromancer dies over a floor, or loses the right arm, the hand comes off with the staff still in the hand. Without the staff the necromancer raises nobody and comes for the player.
- **On the floor** (`Lying`, `LASTS`): the staff lies there for a minute, and an arrow shows the staff until the player has taken a staff once.
- **Held like a trophy** (the user; `CARRIED`): the player's fist has the dead forearm by the stump, the staff stands upright on the left, the light in the upper left of the view and never on the crosshair. Two small skulls turn round the light, and the light breathes (`Look`, the same on the floor, in the player's hand and in a friend's hand).
- **V lifts the staff, once** (`LIFT`, `begins`, `bursts`): three friendly zombies get up (`feud.gd`, see [rituals](rituals.md)), then the staff bursts and the dead hand falls. A hit doesn't stop the ritual, and if something tears the staff out of the hand the ritual goes on.
- **With no enemy left V does nothing**, and the tag says to keep the staff for enemies (`idle`).
- **The tag with V shows for as long as the staff can raise** (`says`; the user, 2026-12-31), however often the player has raised zombies before.
- **The staff is a hold as weak as `club`**: whatever makes the player drop an arm makes the player drop the staff (V kept down, R, F on a throat). Then the staff lies there and can be taken again.
- **With friends** (2026-12-27): friends see the threads go from the staff to the bodies, and the three friendly zombies belong to the player who lifted the staff (`pals` in `coop.gd`, see [together](together.md)). Once one player has taken the staff, the staff is gone for all players.

## Sound

- `--fight=graft,wrist_free,half_on` checks both shoves, the fist, and letting go halfway through a pull or after the first shove. Blood starts at the wrist stop. The grunt starts with the second shove.
- `--fight=haymaker,arm_slam,strangle,bare_arm` covers the hits and the break. Keep the sounds of the graft out of `APPROACH` in `sfx.gd`, or the arm sounds like an enemy who comes up behind the player. Keep the wind-up short. Missing meat changes contact to the sound of bone.
- The player feels `arm_shock` through the forearm on the bus Contact, only on a hit. Friends hear the knuckle crack at the enemy, then ribs giving way 75 ms later on launch.
- `--fight=staff_drop,staff` checks the hum on the floor, in the hand and gone after V. The wood hits when the fall stops. The call belongs to the staff and ends when the staff breaks.
