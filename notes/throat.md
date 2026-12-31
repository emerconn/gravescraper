---
paths:
  - "game/throat.gd"
  - "game/club.gd"
---

# A zombie by the throat, and the arm that is left

F with a zombie right in front of the player: the player holds the zombie as a shield. Blows take the held zombie apart, until the player holds an arm or a head (`club.gd`) and beats enemies with that. The pieces are the only clock: no bar, no breath.

## Files

| File | What the file does |
|---|---|
| `game/throat.gd` | A zombie at the end of the player's left arm, held by the throat: the player's shield, until all the player is holding is an arm. |
| `game/club.gd` | The arm or the head left of a held zombie: a flail in the player's left hand, slap by slap until the flail is a bone. |

## Holding the zombie

- **The held zombie is still the same zombie** (`clutch` in `enemy.gd`), with every block the zombie has left. `clutch.step` runs instead of the zombie's own `step`.
- **Who can be held** (`KINDS`, `can_hold`): no brute, no boss, no carrier with an axe, and nobody who lies, crawls or climbs out of a grave.
- **Where the zombie hangs** (`show_at`, `walk`): on the player's arm in every frame, a little behind when the player turns, and the zombie's feet step along.
- **The held zombie never collides** (`room`): `room` pulls the zombie in at walls and pushes the player back.
- **The fist and forearm must always show** under the zombie's chin, which the fist and forearm force up, and the crosshair stays free beside the zombie. Held lower or nearer, the zombie only looked like a zombie standing too close.
- **No shaking and no bent wrist** (the user): only the zombie's weight moves the player's arm.
- **The zombie fights the fist** (`heave`, issue 89): now and then both hands push against the player's fist and the whole body goes back, and when the player drags the zombie along backwards, the zombie digs both heels in. The held zombie is posed and no ragdoll, so `muscles.gd` has nothing to do with that.
- **The held zombie is on the layer `PLAYER`**, so the player's own shots go past the zombie and acid meets the zombie. Whatever picks zombies near the player asks `holds.keeps` first.
- **Behind a shut door** (`way_to`) the player can only grab a zombie who hammers on that door, and the player's fist goes through the wood.

## The shield

- **What comes from ahead** (`catches`, `take_apart`): takes pieces off the zombie instead of hurting the player, and in the end the player holds an arm or a head (`all_thats_left`).
- **Never call `hurt` for a blow the held zombie takes** (`smarts` only makes the zombie flinch), or a hit that kills at once kills the zombie. A frozen zombie is the exception, and shatters.
- **The player's own shots** (`shot_through`) go past the zombie's ear, but tear out whatever is in the way.
- **Holding a zombie isn't safe**: only the front is covered (`COVERS`). The zombie's free hand gets through now and then (`CLAWS`): the player sees the hand go back, right where the player aims, and may shoot the hand off. A burning zombie burns the player (`BURNS`).
- **A blow much harder than usual** (`HARD`, `ripped_away`), like a brute's, tears the zombie out of the player's hand.
- **A parasite from ahead** (`ride` in `leech.gd`): lands on the zombie's back, looks at the player past the zombie's ear and climbs over to the player's face. The player has to kick zombie and parasite off in time.
- **A host** (`cracks_open`, `hatches`): after `OPENS` blows the chest breaks open, and `HATCHES` seconds later the parasite in the chest comes at the player.

## What the player can do with the zombie

- **V kicks the zombie off** (`hit`, `boot`; the leg is `boot` in `limbs.gd`), into other enemies or over the edge. With a brute's arm on, V crushes the throat instead (`squeezes` in `graft.gd`).
- **F lets go**, and with a parapet right behind the zombie F tips the zombie over the parapet (`at_edge`, `tip`). Space and C also let go.
- **Right click** puts the player's gun under the zombie's chin (`under_chin`, `point_blank`).
- **Looking up** holds the zombie over the player's head, against what comes from above (`lifted`).
- **The kind of zombie decides the use** (top of `throat.gd`): a spitter turns away from the player and spits where the player looks, a bloated zombie is held by the leg and is about to burst, a host the player kicks away hatches where the host lands, a frozen zombie slides.

## Clubs: an arm or a head

- **An arm is a flail** (`swing_hand`): held by the stump, and the forearm is a weight on a joint that flies after the player's fist. A head goes on biting.
- **The club wears out, not by a clock** (`worn_of`, `WORN`): each slap (V) costs the club flesh until the club is a bone, and the next slap breaks the bone.
- **The club is a separate hold**, held at the player's side so that the player sees past the club. F takes the next zombie by the throat instead, V kept down drops the club, R drops the club and reloads.
- **The whole look is one number** (`code_of`, one byte), and friends get only the number, so friends see the same arm. With the gargoyle's arm the byte is full (`GARGOYLE`).
- **To put any limb in the player's hand**: `Club.new(me, "arm0", Club.code_of(e, 0), where_the_limb_is)`.
- **Which arms are clubs** (`fits` in `club.gd`): the arms of walkers, runners, gargoyles and most other enemies, lying on the floor too, but only if the player looks right at the arm (`finds_club` in `graft.gd`), because arms lie about everywhere. A boss's arm is only debris.
- **A gargoyle's arm is still stone** (`code_for`) if the player breaks the arm off at the shoulder before the arm's stone is gone.

## Sound

- `--fight=arm_club,head_club,stone_club,club_drop,tip_over` starts with a miss, then four V hits. An arm slaps twice, a head bites, stone sheds chips, bare bone cracks. Dropping with a free hand gets a flop. Tipping a captive over the parapet with F starts a long cry.

`--fight=fist_push` checks the grunt at the push and a scrape at each planted heel while the player backs away.
