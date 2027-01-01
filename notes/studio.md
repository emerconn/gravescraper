---
paths:
  - "game/studio.gd"
  - "game/live.gd"
  - "game/applause.gd"
  - "test/test_show.gd"
---

# LIVE ON AIR: a TV studio with a dead audience that wants to see style

Issue 84, idea 26, picked by the user on 2026-12-30, who wants a separate level for the studio. A round stage, cameras that follow the player, rows of dead people behind a rope. Style counts, repeats bore, and the audience claps, boos, and throws guns or bones. To try: `show` in the console, then `show roar`, `show boo`, `show gun`.

## Files

| File | What the file does |
|---|---|
| `game/studio.gd` | `arena.studio`: builds stage, seats, rope, screens, signs, cameras and light, and moves cameras, light and the dead. |
| `game/live.gd` | `arena.studio.live`: the show. How much the audience likes each kill, when the audience claps, boos and throws, what flies (`Tossed`), and what friends are told. |
| `game/applause.gd` | GIVE THE DEAD A SHOW, the objective: no way up before the audience has seen `WANTS` style (`pot` in `live.gd`). |

## The floor

- **Which floor** (`on_air` in `floors.gd`): the second floor under a roof from floor 6 on, so floor 11 to 14, and then every seventh. Never with a job, a slab, a crane or the floor that breaks away.
- **The map** (`studio` in `floors.gd`): the stairs on one side, the hall on the other side (`hall_of`, `stage_of`). The seats are cells with `/`: floor, but no way, no grave and no litter there. Behind the seats stand walls, never windows, or enemies would climb in among the audience.
- **`once`** in `THEMES` and `PLANS`: theme and plan never come in turns or as the other way up.
- **The rope is a wall only for players and enemies who walk** (`FENCE`), so nobody who lands in the seats gets out alone. An enemy who is thrown over is eaten (`eats`), and the audience throws the player out (`throws_out`), also on a floor in the dark.
- **That throw always ends in the lane before the rope** (`lane`): a free cell there, and as fast as the way needs. After two throws in a row the hands put the player down in the lane for good. A player who can't stand is carried there (`carries`). At first the throw was the same from everywhere, and a player who fell behind the last row leapt there for ever (2026-12-31). So the last step goes on to the wall now (`WALL`), and nothing may leave a pit behind the seats.
- **No earth:** enemies come out of the trapdoors of the crane's floor (`hatch`), also in the middle of the stage.

## The dead audience

- **Never enemies:** nobody in the seats is in a group or in `alive`, so no floor waits for the audience.
- **One mesh for a body** (`Horde.bake`), six draws for all, and the shader `LOOK` does the rest: sitting, clapping, fists, standing up, the head that follows the player, falling forward when shot. The scripts only set five numbers a frame. The first rows have the finer bodies, because the player sees the faces from three metres.
- **A shot at the audience** (`shot`) looks which head or chest the line passes, because nothing solid sits there: a solid box would hold blood in the air. The audience resents a hit: the needle falls, and bones fly.

## Style

- **What counts** is the table `WAYS`, and `ways_of` finds out which are true for a kill. One kill can be several. A new way is a line in both.
- **Repeats bore** (`FRESH`, `MEMORY`): each time the audience remembers a way, the way is worth half.
- **The needle** on both screens is the only meter. Nothing of the show is on the display, because the user wants the meter in the look of the studio.
- **Presents** come after `GIFT` style and a little more each time, for the player who did the trick: ammo for a player who runs dry, a gun while the audience roars, or hands that clap and pay, an arm to hit with, an axe.
- **Bones** fly to where the player stood, so a step to the side is enough.
- **No picture of what the cameras see:** a second view of the world costs a second frame, and the player has no body for the cameras to show.

## Friends

- One audience for all. Each game judges the player's own kills and tells the verdict (message `show`, `hear`), so all needles go up alike. A friend who joins gets `state`.

Each clap comes from a seat. A shot at the audience leaves a second before the gasp and boos. The studio hum follows the power. Try `--fight=broadcast`.
