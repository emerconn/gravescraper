---
paths:
  - "game/rodeo.gd"
  - "test/test_rodeo.gd"
---

# Riding the warhead down to the street

Idea 46 of issue #84. A warhead at the edge of the roof ([carriers](carriers.md)), F, and the player sits on top: one fist on the chain, a hat in the other hand, down between the skyscrapers. The most important thing to keep: the ride ends a run, so the player always gets a last chance to step off.

To try: `rodeo` in the console, then F.

## Files

| File | What the file does |
|---|---|
| `game/rodeo.gd` | The whole ride (`me.holds.on.rodeo`): getting on, tipping, the fall and the steering, enemies who jump after the rider, the street, the photograph, and winning the floor (`Won`). |
| `test/test_rodeo.gd` | The suite `rodeo`. With friends: `bombed` in `test/test_coop_hands.gd`. |

## The rules here

- **F near the edge means the ride**, everywhere else F rolls the warhead, and V always kicks (`finds`, `edge_by`). Just after a boot has sent the warhead over, F jumps after the warhead (`falls`, `leaps`).
- **Two seconds to change your mind** (`MOUNTS`, `TIPS`): SPACE takes the player back onto the roof, and the warhead rolls in after the player. After that nothing saves the player, not even the zipline hook.
- **The player's own place waits at the edge** (`me.position`), as in every fall, and only the eyes fall (`eyes`). So paths, light and the crowd work as ever. `base` says where friends see the body (`stands_at` in `mate.gd`), the warhead goes along under the body with every frame (`_process` in `warhead.gd`), and the rider says ten times a second how the warhead lies in the air (`goes`).
- **What the ride counts for** (`strikes`, `blinds`): every enemy who was still there or still to come counts for the score, as if shot, because the floor is won, and the floor is in `settled`, so the dead tree pays coffin nails for the floor. The headstone says RODE THE BOMB HOME (`epitaph.gd`). The enemies are counted at the street, before `Won` sends nobody any more.
- **With friends or `god`** the player comes to by the stairs. `Won` runs on the leader's machine: the wave of the KABOOM comes first, then whatever is left falls over, and the floor is cleared, a job and all.
- **No floor gets cleared while the player rides** (`is_awed` in `arena.gd`).

## The fall

- **The warhead flies where the player looks** (`DIVES`), a little above the middle of the view, or the player wouldn't see the warhead. For the first second the eyes go where the nose goes, down to the street.
- **The wind takes the warhead round the corners** (`round_corners`): a player who did nothing hit the tower next door after two seconds. The view turns along, or the still view pulled the warhead back into the wall. Now nobody has to steer to get down to the street. While the mouse moves the wind gives way (`STEERS`), so a player who wants a wall gets the wall.
- **Walls** (`learns_walls`, `wall_at`) are the boxes of the city (`list` in `city.gd`). Along a wall the warhead scrapes with sparks and glass, straight into a wall (`HEAD_ON`) or onto a roof the warhead goes off.
- **The close walls are picked once** (`picks_walls`), and the wind looks in one direction each step (`feels_ahead`). At first each of 270 questions in one step sorted out all 1,600 walls anew: 34 ms in the finished app.
- **Enemies beside the rider** are the bodies of the free fall (`Adrift.made`), only pictures, made ready when a warhead falls to the floor (`lays` in `carrier.gd`). Each has a place beside the rider and comes nearer (`place`), and bursts on the nose. A new multimesh begins with an empty transform, so at first nobody was there. The others jump out of windows ahead (`breaks_out`).
- **Eyes, warhead, chain, hat and hands are drawn together for every frame** (`show_at`), or the warhead would tremble before the eyes at 40 m/s.
- **`stab.hold_on` throws away the fists** whenever no parasite is there, so `move_grip` in `player.gd` leaves the ride alone. At first the rider had no hands.

## The photograph

- **Seen from outside** (`photographs`): for one frame a friend's body (`mate.gd`) copies the player, a second camera takes the picture, and a flash hides the frame. Two layers keep the two apart: `PHOTO` for the body, which the player's eyes leave out, and `OWN` for the player's own arms, or the picture shows two hats.
- **What the picture costs:** the second camera draws once in the warm-up (`camera`), and the pieces of a body are made only once (`sewn` in `limbs.gd` and `mate.gd`): a body cost 100 ms in the debug engine. One frame of some 20 ms is left, under the flash.
- **The hat goes up high for the picture** (`posing`).
- **`adds` in `album.gd`** takes a picture that something else has made.

`bomb_run` rides to the street. The fins follow speed and depth. One rising street cry starts in the last fifteen percent of the drop. The hit cuts the mix for one second.
