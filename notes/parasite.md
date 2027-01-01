---
paths:
  - "game/leech.gd"
  - "game/stab.gd"
  - "game/maw.gd"
---

# The parasite: out of a dead host, onto the player's face, and the knife

Some zombies are hosts (from floor 4). The parasite gets out when the host dies, leaps for the player's face, and has to be ripped off and killed with a knife. What makes the parasite frightening is movement.

## Files

| File | What the file does |
|---|---|
| `game/leech.gd` | The parasite that gets out of a dead host, and sits on the player's face. |
| `game/stab.gd` | A parasite on the player's face: pulling the parasite off, and then killing the parasite with a knife: the moment to tap F, the two ways the parasite dies, and what the player's hands do. |
| `game/maw.gd` | The parasite's mouth up close: lips, fangs, rings of teeth, throat, tongue, claws and spit, and the blood that sticks to the player's eyes. |

## The rules here

- **No body parts**: the parasite extends `enemy.gd`, so anything that finds zombies finds the parasite. A new function in `enemy.gd` that touches `pieces` needs an empty one in `leech.gd`.
- **Counts right away** (`hatch` in `arena.gd`): the parasite is in `alive` as soon as the host dies, or the floor would be cleared without the parasite. No parasite comes out when an explosion or shattering killed the host, or when the host fell off the tower.
- **Health hardly grows with the floors** (`max_health` in `_ready`): zombies die of lost parts, so nobody notices how much health a zombie has on floor 100, but a parasite there couldn't be killed at all (the user found this).
- **While the parasite has the player** no other enemy can hurt the player (`holds.gd`; the user), and the parasite's own bites never kill (`tear`).
- **One parasite at a time** (`REST`, `waits`): after a parasite came off, no parasite gets at the player's face for `REST` seconds. The other parasites go round the player, out of reach, or a nest of parasites can't be fought off. Parasites also wait while the heap has the player.

- **The player has to see a parasite on the floor** (`BILE` in `leech.gd`; the user, 2026-12-31: "way too hard to see"): bile glows through the gaps of a glossy black shell, in a wave from the tail to the head, lights the floor and leaves a trail of glowing drops (`drips`). Before the leap all of the bile flares up: the glow is a warning, too. The bile goes out with the parasite's death (`bile_goes_out`).

## Blades

- **Cut in two whatever the health is** (`halve`), by blades and by the bow's chain: across between two links, or lengthwise from above.

## Ripping the parasite off, and the knife

- **On the face** the parasite's `body` hangs on the camera while the node stays in the world. `struggle` in `stab.gd` is ripping the parasite off with F. `hands_full` in `player.gd` is true the whole time, and at the gunsmith's bench too, so `struggle` asks for a parasite first.
- **One tap of F, timed** (`OPENS`, `LASTS`): the player holds the parasite by the neck, the parasite rears up, and at that moment one tap of F counts. Too early or too late and the player gets knocked off balance, and the parasite is alive on the floor with a third of the health gone (`slip`).
- **Timed, but never held** (the user wanted the kill timed, but never to have to hold F): mashing on from ripping the parasite off isn't "too early" (`STILL`).
- **Two ways to die** (`ENDS`, half and half, the user's idea): the knife down the parasite's throat and twisted, or five fast stabs in the belly while the parasite lies across the player's hand (`cradle` in `leech.gd`), and the parasite flinches less and less. The knife kills the parasite whatever the parasite's health is.
- **The toss** (`TOSS`): underhand (the user asked), the hand going down, up and on with the parasite. Keep the pause between the parasite's death and the toss at half a second: twice that was too slow for the user.
- **In the player's hand** the parasite is a chain of links with real weight (`dangle`).
- **A dead parasite stays in one piece** (`drop_dead`): `string_up` pulls the links together first, because the player's fist keeps the head further from the rest than the parasite is long.

## The mouth up close (`maw.gd`)

- **Blocks as big as the blocks of a zombie's face right in front of the player** (`BLOCK`), like everything that fills the view. Never smooth: the user hated the smooth mouth.
- **No two parts move exactly alike** (`roll` gives each bite a new order around the lips): as one piece the mouth looked like a machine (the user).
- **Opening and biting**: `unfold` opens the mouth during the leap, `chew` moves the whole mouth. The mouth comes at the player's eyes and shuts out the light with each bite (`dim` in `city.gd`, which leaves the F key readable).
- **Lips come off** one by one as the player pulls (`COMES_OFF`).

## A dodged parasite

- **Another enemy's face** (`misses`): a parasite the player dodges lands on an enemy behind the player and eats that enemy ([dodge](dodge.md)).
- **With a zombie in the player's fist** (`climbs_on`, `ride`): a parasite that comes from ahead lands on the zombie's back and climbs over the zombie's head to the player.

## Sound

- The sound `unfold` travels with the leaping parasite. The sound `clamp` marks contact.
- Keep `suction` on the parasite under the separate bites and fade the loop on a slip, a pull or game over. Parent the sound to the parasite so removal also ends the loop.
- `--fight=ridden` is in [dodge](dodge.md).
