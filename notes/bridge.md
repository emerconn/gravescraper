---
paths:
  - "game/bridge.gd"
  - "game/bridge_look.gd"
  - "game/throng.gd"
---

# The fallen skyscraper: a bridge of broken offices, and thousands of enemies on the bridge

Once in a run, as the job of an open floor, the tower next door leans over and gets stuck against the player's floor (issue 84, number 10). The most important thing to keep: the bridge is a real place that everybody can walk into, and the crowd behind the bridge never gets less.

## Files

| File | What the file does |
|---|---|
| `game/bridge.gd` | The job: which floor and which side, the clock, the gap in the parapet, who comes over the bridge, the gas pipes, the end. |
| `game/bridge_look.gd` | The offices box by box, the tower in parts and how each part moves, dust, rubble, lamps. |
| `game/throng.gd` | The mass of enemies behind the wreckage: a picture, like the horde. |

## Trying the bridge out

- **`bridge` in the console** goes to the floor of this tower with the bridge and begins at once. The same word once more, and the bridge gives. The first line of TODAY in the things to try does the same.
- **Pictures:** set `b.t` forward instead of waiting, and call `Horde.prepare()` early, or the mass is missing.

## Which floor, which side

- **Which floor** (`is_due`): the first open floor from 8 on that doesn't hang from a crane and has a side with room (`find`). Floor 7 hangs from a crane and was the only open floor from 6 to 9, so `turn_of` in `floors.gd` gives floors 6 to 9 one more open floor and one building less: in 40 of 40 towers the bridge is on floor 8 or 9. A floor the player chose with a twist has no job, and then the bridge comes on a later floor.
- **Which side** (`SIDES`, `find`): two towers next door are made for the fall (`raise`, in `skyline` of `city.gd`), on the left and at the back. The gap is always in the outermost side of the floor, or the tower would come down on another part of the floor.
- **Never together with the other skyscraper** (`wants` in `topple.gd`), and the bridge has the turn from the first crack until the tower is down (`stage.gd`).

## The fall

- **Everything is worked out from the clock** (`t`, `fell`, `pose`), so every friend sees the same fall. `home` is the place of the edge while the tower stands, and in the end `home` lies on the edge of the player's floor, always with the same slope (`LEAN`), however far away the tower stands.
- **The tower is drawn by the city's own shader**, with a copy of the material (`begins`): the copy has separate numbers for `falls` and `doom`, so the other skyscraper isn't disturbed, and no new shader has to be compiled. The parts are the stump, the part under the bridge, the storey of the bridge with everything above, the front of that storey (gone with the slam), and the top.
- **The sea of clouds tears open** (`torn` in `clouds.gd`) from the first crack until the player leaves the floor: on floors 8 and 9 the clouds hang right overhead and hid the tower.
- **The top goes down behind the tower**, or the top would hang over the floor when the next floor comes.
- **The offices** are built one thing in each step before the first crack (`prepare`), hidden and not solid until the slam.

## The bridge as a place

- **The map doesn't know the slope.** The cells of the bridge are `=` on the map (`ON`): neither floor nor nothing. So nobody falls off there, and no grave, stand or edge is looked for there. `path` in `arena.gd` puts everybody on the bridge into the gap (`mouth`), and `leads_past` leads enemies around the walls across the bridge.
- **A new thing in the offices** has to leave the way free: from gap to gap, and between the gaps. Enemies stood head-on against a desk for ever.
- **Walls across** are high beside a pipe and low in the middle, so that the player sees the mass from the floor, but has to go in to shoot a pipe.
- **Holes in the floor** are real, with a shaft of 60 m below. A player who walks in falls (`drops`), and the zipline hook helps as anywhere.

## The fight

- **`shares` of the job** is all that friends have to know: how far the fall is, how long the bridge has held, each pipe, how far the end is. A player who comes later, or comes back after a fall, gets the bridge from the same numbers (`recalls`).
- **Who comes** (`many`, `way_in`): real enemies climb over the wreckage out of the mass, more in rushes (`EVERY`, `RUSHES`), and with every rush but the first a brute. With the second rush comes what the floor has for the player: a warhead, ammo or an axe (`brings` in `carrier.gd`). Nobody on wings.
- **The mass** (`throng.gd`) costs the scripts ten numbers a step. Bodies that reach the front go down under the others and begin anew far behind. Shots and blasts leave a hole for two seconds. The invisible wall with the word `flesh` stops the shots.
- **A pipe** has a body with the word `pipe`. Whatever the player aims or strikes asks `wears_down` and `shakes` in `arena.gd`, the same two that the crane's chains use.

## The end

- **`gives`** begins the last seven seconds: after 90 seconds, three pipes, or the wave of a KABOOM. **`tears`** takes away solid bodies and cells, puts a fence across the gap, throws down everybody on the bridge and ends the job. An iron coffin on the bridge falls as over any edge (`over.goes` in `overboard.gd`), with and without the player.
- **The next floor waits** until the tower is down (`is_down`), also after `clear` in the console (`clears`).
- **Only the stump stays** in the city for the rest of the run, also for a friend who joins later (`was_here`). When the player leaves the floor in the middle, the tower stands again until the player is back.
- **What the bridge costs** (2026-12-29): 0.06 ms of script a step during the fall, up to 0.17 ms in the fight, without the enemies. Frame rates are not measured yet.
