---
paths:
  - "game/wings.gd"
---

# A dead gargoyle's wings on the player's back

Idea 18 of issue 84, only the wings (the user: "do 18 but only for the gargoyle wings"). In the console: `wings`, and `wings on` for the player's back at once. `tree all` puts the whole branch on the tree. Suites `glides`, and `winged` with a friend.

## Files

| File | What the file does |
|---|---|
| `game/wings.gd` | The pair on the floor, putting the wings on, opening, beats, gliding, the way down past the windows, dive and gust, rot, what the wings look like (`me.wings`). |

## The rules here

- **Where the wings come from** (`die` in `gargoyle.gd`): a gargoyle that dies without stone drops both wings as one pair. A gargoyle that dies in the stone only breaks. `tag` says which pair, so that friends lose the pair that one player takes.
- **Putting on** (`takes`, `bites`): both hands, over the head and onto the back, and the bones go in between the ribs. A stronger hold ends that, and the pair lies there again.
- **SPACE in the air opens the wings** (`can_open`): after a jump, and in a fall past the tower. **Never when enemies threw the player off** (`last.doomed`, see [falling](falling.md)), and not while the tower comes down.
- **`flight.gd` keeps the player** (`how` is "leaps"): landing, enemies under the boots and the hold are the same as after any flight. Only the way through the air comes from `moves`. So everything that ends a flight also folds the wings (`step`).
- **How the player flies without the dead tree:** the opening beat lifts the player some 2.5 m, once in each flight, and then the player glides: the keys steer, slowly, and the player sinks at `SINKS`. Looking down gives speed, and looking up turns the speed back into height, never more than `SWOOPS.back` of the height that was lost (`swoops`), or the player could fly for ever. A flight ends when the boots are on a floor (`rests`), and nothing else brings the beats back, no fold and no opening either.
- **Out over the street and back:** some 8 m out works without the tree, 14 m with one more beat (measured in the suite).
- **On top of whatever is solid** (`stands_well` and `has_room` in `flight.gd`; the user, 2026-12-31, over a row of containers: the wings should let the player "land on top of other platforms", and "just pushes me off" was the answer of the game): on wings the boots stay on a container, a wall, a crate or a stand, and the next flight begins there. Before that the boots slipped off everything higher than 1.75 m, and after a kick of the gravity gun the boots still do. Enemies gather below: `path` in `arena.gd` leads as near as there is a way, and `astray.gd` ends the floor as ever. When the next floor comes down, there is no room for a head up there, and the player jumps down (`gets_down`).

## Off the tower

The user (2026-12-31), put back on the roof in the middle of a glide: "that is not fair, realistic, or immersive. falling off the building and either going a level below or dying if going down too far is a risk of using the wings".

- **What put the player back:** `arena.gd` took everybody who was 12 m under the floor back to the stairs. Now nobody who is out over the street. **Never move the player who has flown** (`flew`): every end of a flight out there goes through `falls_off`, and `goes_down` and `put_back` in `flight.gd` ask `flew` first.
- **No border:** `moves` lets the air fall instead, faster and faster, under the edge (`DEEP`) and far out (`FAR`), where a storm stands against the player as well. The player sees the air fall (`rushes_by`). Before that a wind blew the player back from 17 m on.
- **The windows** (`sees_wall`, `touches`): the wall of `facade.gd` is built when the player goes out over the street, looking away from the tower, wide, with light from the first storey on. One wall for each side the player flies past (`walls`). Close to a window that the player flies at, the wings help a little. In through the window everything is as after any fall (`goes_in` in `last.gd`): the floor below, and the price. Against the stone faster than `HITS` the wings fold, and the player slides down the wall.
- **Where no fall has a window** (floor 1, the third fall, with friends) the windows are nailed shut from the air too, and only a way up saves the player.
- **`falls_off`** hands the player to the fall of `last.gd` where the player is, that fast (`comes_down` in `edge.gd`): the same wall flies on past, and the depth counts from the edge. With friends the cradle catches only a player right under the edge.
- **SPACE in that fall opens the wings again**, at any depth, without a beat, and the player glides past the same wall.

## The dead tree (branch WINGS, [tree](tree.md))

- **SECOND WIND, THIRD WIND** (`flaps`): SPACE in the air is one more beat in each flight, or two, some 3 m up and a push ahead. Without a beat left the wings only twitch.
- **FALLEN ANGEL** (`dives`, `stoops`, `slams`): C tucks the wings in, the player hangs in the air for `DIVE.tucks`, and goes down where the player looks, never flatter than `DIVE.steep`. The floor breaks, crates too, the wings burst open, and enemies fly, harder from higher up. No harm for the player. No hand catches the edge in a dive.
- **FOUL WIND** (`gusts`, `blows`): V kept down (`v` in `blows.gd`), after the blow of the tap, and before V puts anything away. On the ground the brute's arm has V. The wings go up, and one beat throws everybody within `GUST.reach` away, over the edge too, but nobody behind a wall. Until the wings are rested both wings hang down beside the view, and then fold up: no number, no bar.

## More rules

- **At the stone under the edge** the hand takes the edge only when the player flies into the wall, or nobody could leave the roof over the parapet.
- **Rot** (`ROTS`, `life`): time, seconds in the air, beats, blows, and the floor after a dive. No bar: the player sees the holes (`torn`), sinks faster (`strength`), and in the end both wings tear off, in the air too.
- **When the wings are gone** (`tears_off`, `Torn`; the user, 2026-12-31: the wings "should fall off" the back when "fully degraded", with "a notification"): two loose wings fall behind the player, or down the tower, and lie there for `LIES` seconds, the player feels a jerk and reads THE WINGS ARE GONE. In the air the player falls like in any other fall. Friends build the same two wings (`wings_off` in `coop.gd`). Before that a last blow or beat took the life under zero outside of `step`, `worn` said no, and the wings stayed on the back for ever and did nothing. `wings rotten` in the console puts nearly rotten wings on the back.
- **What the player sees:** folded wings are behind the back. Open wings reach forward beside the view (`ahead` in `poses`), much further than for friends, or the player would never see the wings.
- **Friends** get one byte with the hands (`byte`): holes, open or folded, and how far into a beat.

`leather` follows the wings from the floor through a beat, a puncture and the break. Each stage of rot adds faster, louder flaps. The ground answers only within five metres. Friends hear the opening, beats, folding and loss. A dive borrows `updraft` and `heel_wave`, a gust `sail_lift`, `sail_beat` (deep) and `updraft`, rested wings `sails_shut` (high, quiet), and SPACE without a beat left `torn_flap`.
- **`quakes`** is the landing of the dive without the wings: the zipline hook uses `quakes` too (LIKE A COMET, `lands` in `hook.gd`).
