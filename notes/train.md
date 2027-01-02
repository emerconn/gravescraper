---
paths:
  - "game/train.gd"
  - "game/train_look.gd"
  - "test/test_train.gd"
---

# The night train: tracks right through a floor, and a train that takes everybody along

An elevated railway runs through the floor (issue 84, number 17), and again and again a train goes through at full speed (`arena.train`, null elsewhere). The most important thing to keep: the player sees and hears the train ten seconds before, and one step aside is the answer. `train` in the console puts the player on such a floor with a train on the way, and once more calls the next train. `go tracks` stands beside the tracks with everything in view, and `train` brings a crowd to the far side (`crowd`), or the player began in front of a parapet.

## Files

| File | What the file does |
|---|---|
| `game/train.gd` | The clock of a pass, what warns the player, the gates, who is hit, friends. |
| `game/train_look.gd` | The train, the rails, the arches, the crossing and the viaduct, as lists of boxes. |

## The floor

- **The plan `railway`** (`floors.gd`): a goods yard with two rows of cells `T` right through, on the side away from the landing (`tracks`). `T` is floor like any other, but nothing asks for a grave, a stand or scenery there. Code that looks for `.` never finds the tracks, and that is on purpose.
- **Three of four graves lie beyond the tracks** (`beyond`, `bury`), so the crowd has to come across. With graves everywhere the enemies rose on the player's side, and in three fights of a bot no train took anybody.
- **Which floors**: the other of the two ways up leads there on floor 3 or 4 (`first_train`), and from floor 11 on the plan takes turns with the other open plans. Never with the bridge, a slab, the falling floor or the worm (`may_be`, `slabbed`, `usual_plan`, `may_have`).
- **The floor of the train never breaks away** (`fits` in `freefall.gd`): that moment comes on any later floor when nothing else big is there. Until 2026-12-31 the free fall didn't know about the train, and floor 16 was a church from one tide to the next. The suite `horde` showed that in 1 of 4 runs.
- **Where the tracks lie**: 22 metres from the middle of the tower runs an avenue between the skyscrapers (`BLOCK` and `ROOM` in `city.gd`), so the viaduct goes on for half a kilometre on both sides without touching a house. Move the tracks and the viaduct goes through walls.
- **At both ends no parapet stands** (`gaps`, as `gates` of a rig), but a gate that slides up before the train, and the invisible fence as everywhere. The player can't hang there and no enemy climbs up there (`stands` in `edge.gd` and `brink.gd`, `open_air` in `debt.gd`).
- **The viaduct** is boxes for the shader of the city, the first 34 metres are real boxes. The viaduct belongs to the floor, so the viaduct comes down with the floor and goes with the floor.

## A pass

- **Everything comes from the clock `t`** (the list on top of `train.gd`). Only the player who leads says when a train comes, and which way (`train`). A friend who joins in the middle gets the same clock (`state`). Once a second the leader says the clock again, and a train that is late there catches up at once (`late`): a computer that stood still while joining had the train 0.5 to 0.85 s later, which is up to 30 metres (2027-01-01).
- **Like a deer before a car** (`dazzles`): in the last seconds everybody on the tracks stands still and stares into the headlight (`hark`), because a walker is over the tracks in two seconds. The player lures the crowd across, and counts.
- **The train takes everybody**, the brute too: half of the enemies burst, half fly. Who walks into the side is thrown back. A boss loses a third. Every enemy pays as if the player had shot the enemy.
- **The player loses 60 of 100** and flies aside over the tracks' edge (`leaps` in `flight.gd`). A player in stronger hands is pushed off, and the iron coffin takes the blow.
- **Shots and bodies meet `hull`**, a box that is as long as the part of the train on the floor. What the player sees of the train has no body.
- **Measured** (`-- lures`, 2026-12-31): the player waits across the tracks: 0 to 3 enemies a train. The player leads the crowd across four seconds before the train: up to 16.
- **What the train costs** (2026-12-31, 1728x1080x2, on a busy computer): 235 frames a second while the train goes through 12 walkers, 296 without a train.
- **No floor waits for the train**, and trains go on after the fight, while the player shops.

## The look

- **No shadow** comes from the train or the lamps on the train (group `bare`): all lamps would draw all shadows anew in every frame.
- **The train is on the layer of the enemies** (`SEEN`): puddles keep pictures of everything on layer 1, and the lit windows lay in the puddles long after the train had gone.
- **Who sits in the windows** is a dark shape before a bright wall, with eyes. In two cars the lamps are broken, and only the eyes shine.
- **Blood stays on the front** (`gore`), one patch more with each enemy.

## Sound

- The two bells alternate with the red lamps. The nearest rail sings from 7.5 seconds before the nose until the first axle. The train horn calls twice. Only the locomotive gets the pitch drop, and both loops stop on leaving. Check `--fight=crossing,train_hit`.
