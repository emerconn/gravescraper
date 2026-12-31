---
paths:
  - "game/wings.gd"
---

# A dead gargoyle's wings on the player's back

Idea 18 of issue 84, only the wings (the user: "do 18 but only for the gargoyle wings"). In the console: `wings`, and `wings on` for the player's back at once. Suites `glides`, and `winged` with a friend.

## Files

| File | What the file does |
|---|---|
| `game/wings.gd` | The pair on the floor, putting the wings on, opening, beats, gliding, rot, what the wings look like (`me.wings`). |

## The rules here

- **Where the wings come from** (`die` in `gargoyle.gd`): a gargoyle that dies without stone drops both wings as one pair. A gargoyle that dies in the stone only breaks. `tag` says which pair, so that friends lose the pair that one player takes.
- **Putting on** (`takes`, `bites`): both hands, over the head and onto the back, and the bones go in between the ribs. A stronger hold ends that, and the pair lies there again.
- **SPACE in the air opens the wings** (`can_open`): after a jump, and in a fall past the tower down to `DEEP`. **Never when enemies threw the player off** (`last.doomed`, see [falling](falling.md)), and not while the tower comes down.
- **`flight.gd` keeps the player** (`how` is "leaps"): landing, enemies under the boots and the hold are the same as after any flight. Only the way through the air comes from `moves`, and `after` in `flight.gd` lets nobody fall while the wings are open. So everything that ends a flight also folds the wings (`step`).
- **How the player flies:** the keys steer, slowly, and the player sinks at `SINKS`. A beat (`beats`) lifts the player some 1.7 m, never higher than `ceiling`, because over that the next floor or a ceiling comes. Looking down and forwards is a dive.
- **Out over the street** a wind brings the player back from `OUT` metres on (`home`). C out there folds the wings, and the player falls as ever, past the windows: that is the way to the floor below.
- **At the stone under the edge** the hand takes the edge only when the player flies into the wall, or nobody could leave the roof over the parapet.
- **Rot** (`ROTS`, `life`): time, seconds in the air, beats and blows. No bar: the player sees the holes (`torn`), sinks faster (`strength`), and in the end both wings tear off, in the air too.
- **What the player sees:** folded wings are behind the back. Open wings reach forward beside the view (`ahead` in `poses`), much further than for friends, or the player would never see the wings.
- **Friends** get one byte with the hands (`byte`): holes, open or folded, and how far into a beat.

`leather` follows the wings from the floor through a beat, a puncture and the break. Each stage of rot adds faster, louder flaps. The ground answers only within five metres. Friends hear the opening, beats, folding and loss.
