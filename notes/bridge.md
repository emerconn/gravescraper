---
paths:
  - "game/bridge.gd"
  - "game/bridge_look.gd"
  - "game/bridge_face.gd"
  - "game/throng.gd"
---

# The fallen skyscraper: a bridge of broken offices, and thousands of enemies on the bridge

Once in a run, as the job of an open floor, the tower next door leans over and gets stuck against the player's floor (issue 84, number 10). The most important thing to keep: the bridge is a real place that everybody can walk into, and the crowd behind the bridge never gets less.

## Files

| File | What the file does |
|---|---|
| `game/bridge.gd` | The job: which floor and which side, the clock, the gap in the parapet, who comes over the bridge, the gas pipes, the end. |
| `game/bridge_look.gd` | The offices box by box, the tower in parts and how each part moves, dust, rubble, lamps. |
| `game/bridge_face.gd` | What the player sees of the tower from near, in blocks: windows, rooms, torn cladding. And the breaks: the crown, the lower end, the stump. |
| `game/throng.gd` | The mass of enemies behind the wreckage: a picture, like the horde. |

## Trying the bridge out

- **`bridge` in the console** goes to the floor of this tower with the bridge and begins at once. The same word once more, and the bridge gives. The first line of TODAY in the things to try does the same.
- **After a change** run some towers of the suite `crossing` (`test_crossing.gd`): the bot of the chaos suite does everything at once on the bridge.
- **Pictures:** set `b.t` forward instead of waiting, and call `Horde.prepare()` early, or the mass is missing.

## Which floor, which side

- **Which floor** (`is_due`): the first open floor from 8 on that doesn't hang from a crane and has a side with room (`find`). Floor 7 hangs from a crane and was the only open floor from 6 to 9, so `turn_of` in `floors.gd` gives floors 6 to 9 one more open floor and one building less: in 40 of 40 towers the bridge is on floor 8 or 9. A floor the player chose with a twist has no job, and then the bridge comes on a later floor.
- **Which side** (`SIDES`, `find`): two towers next door are made for the fall (`raise`, in `skyline` of `city.gd`), on the left and at the back. The gap is always in the outermost side of the floor, or the tower would come down on another part of the floor. Only the map counts: a friend who joins floors later knows only the map (`was_here`), and once took the wrong tower out of the city. What is for sale keeps out of the way of the gap (`add_shops` in `builder.gd`).
- **Never together with the other skyscraper** (`wants` in `topple.gd`), and the bridge has the turn from the first crack until the tower is down (`stage.gd`).

## The fall

- **Everything is worked out from the clock** (`t`, `fell`, `pose`), so every friend sees the same fall. `home` is the place of the edge while the tower stands, and in the end `home` lies on the edge of the player's floor, always with the same slope (`LEAN`), however far away the tower stands.
- **What the player sees from near is built of blocks, the rest is drawn by the city's own shader**, with a copy of the material (`begins`): the copy has separate numbers for `falls` and `doom`, so the other skyscraper isn't disturbed, and no new shader has to be compiled. The parts (`FULL`, `parts`) are the stump, the part under the bridge, the storey of the bridge with everything above, the smooth wall before the front (gone with the slam), the top, and the torn storeys, which stay away until the tower breaks.
- **The sea of clouds tears open** (`torn` in `clouds.gd`) from the first crack until the player leaves the floor: on floors 8 and 9 the clouds hang right overhead and hid the tower.
- **The front stays pale with dust** (`doom` in `shows`) as long as the tower lies there. When the front went dark after the slam, the enemies who crawl down the front hung in front of nothing.
- **The top goes down behind the tower**, or the top would hang over the floor when the next floor comes.
- **The offices** are built one thing in each step before the first crack (`prepare`), hidden and not solid until the slam.

## The front of blocks, and the breaks (bridge_face.gd)

- **Why** (the user, 2026-12-29): right beside the opening the painted tower looked "like a fake building compared to how the opening looks", and from the grave the tower looked "perfectly sliced in half".
- **The windows are where the shader paints the windows** (`plan`): `BAY`, `ROW` and `EDGE` are the numbers of `style` 0 in `TOWERS`, and the count begins at the same place, so no line shows where the blocks end. Change both together.
- **Where blocks are**: the front from `LOW` up to the crown, and the first seventh of both sides. There the painted boxes only begin behind the rooms (`ROOM`), so nothing flickers. Where the opening is right at the corner of the tower the rooms at the side are less deep (`deep`), or the furniture stands in the offices.
- **No swap is seen**: until the fall a smooth painted wall stands `COAT` before the blocks and bursts window by window (`bursts`).
- **How broken a window is** (`harm`) goes by how far the opening (`off`) and the crown are. In a storey that is torn (`breaks`) the wall is made of single blocks that end where the hole or the sky begins.
- **No lamp for a room**: walls that glow a little (`stock`), and one tube in three flickers. Two lamps in all: the fire at the crown, and what shines out of the opening.
- **The breaks** (`ruin`) are boxes of the city's shader, the same function for the crown, the lower end and the stump: slabs, pillars, bits of wall, a lift shaft, bent steel. Each box says in place of the lit windows (`look.z`) what the box is: `BARE`, `FIRE`, `SMOKE` or `DROPS`. Smoke and falling stones move by the shader's own clock, so both go on while the player looks up from the grave.
- **From the grave** the player looks up from a hundred metres below: a difference of two storeys looks like a straight cut there. So behind the front the tower ends up to nine storeys higher or lower (`heights`), and the flames stand out of the outer windows.
- **Nothing falls before the front** (`DROPS`): the crown leans four metres out over the player's floor, and the stones would fall through the floor.
- **The stump** gets the torn end for the rest of the run from the dice of the tower (`stump`), so every friend sees the same stump.
- **What the front costs**: some 9,100 boxes in 22 draws, 3,600 boxes more for the city's shader in two draws, built in some 35 steps of 1 to 2 ms. Frame rates are not measured yet (2026-12-29).

## The bridge as a place

- **The map doesn't know the slope.** The cells of the bridge are `=` on the map (`ON`): neither floor nor nothing. So nobody falls off there, and no grave, stand or edge is looked for there. `path` in `arena.gd` puts everybody on the bridge into the gap (`mouth`), and `leads_past` leads enemies around the walls across the bridge.
- **A new thing in the offices** has to leave the way free: from gap to gap, and between the gaps. Enemies stood head-on against a desk for ever.
- **Walls across** are high beside a pipe and low in the middle, so that the player sees the mass from the floor, but has to go in to shoot a pipe.
- **Holes in the floor** are real, with a shaft of 60 m below. A player who walks in falls (`drops`), also in the iron coffin, and the zipline hook helps as anywhere. The cells `=` are never a shaft inside the tower (`in_shaft` in `edge.gd`): the coffin once landed on the floor below, where no floor was.
- **A fall from deep inside** begins up to 25 m away from the player's tower. So the player slides back towards the tower (`falls_from` in `last.gd`), and the facade measures from the edge of the floor (`edge` in `facade.gd`). Before, everybody who fell from more than 8 m deep passed no wall and no window at all, and died for sure.
- **Inside the offices** wind and rain are far away and the light is as in a building (`inside` in `sounds.gd`).

## The fight

- **`shares` of the job** is all that friends have to know: how far the fall is, how long the bridge has held, each pipe, how far the end is. A player who comes later, or comes back after a fall, gets the bridge from the same numbers (`recalls`).
- **Who comes** (`many`, `way_in`): real enemies climb over the wreckage out of the mass, more in rushes (`EVERY`, `RUSHES`), each rush quicker than the rush before (`GAPS`), and with every rush but the first a brute. With the second rush comes what the floor has for the player: a warhead, ammo or an axe (`brings` in `carrier.gd`). Nobody on wings.
- **The mass** (`throng.gd`) costs the scripts ten numbers a step. The eyes are bigger and brighter than the eyes of the horde, and grow with the depth, or the mass looked like a heap of blocks. Bodies that reach the front go down under the others and begin anew far behind. Shots and blasts leave a hole for two seconds. The invisible wall with the word `flesh` stops the shots.
- **How hard:** `-- bridge3 holds_out 5` lets a bot with a rifle hold the bridge and prints enemies and lost health, and `holds_out 5 1` the same on a later floor. The bot never misses, so the bot says only which of two versions is harder. With 13 enemies at once the bot lost no health on two towers (2026-12-29). Now some 210 enemies come instead of 170, 16 at once, and the bot lost at most 19. On two of five towers a warhead came with the second rush, the bot hit the warhead, and the KABOOM ended the job after 43 seconds.
- **Nobody on the outside of the fallen tower** (the user, 2026-12-29: "floating zombies????"): a crowd that crawled down the front lay on a flat plane some metres before the real wall. A crowd there needs a real wall to hold on to.
- **A pipe** has a body with the word `pipe`. Whatever the player aims or strikes asks `wears_down` and `shakes` in `arena.gd`, the same two that the crane's chains use.

## The end

- **`gives`** begins the last seven seconds: after 90 seconds, three pipes, or the wave of a KABOOM. **`tears`** takes away solid bodies and cells, puts a fence across the gap, throws down everybody on the bridge and ends the job. An iron coffin on the bridge falls as over any edge (`over.goes` in `overboard.gd`), with and without the player.
- **The next floor waits** until the tower is down (`is_down`), also after `clear` in the console (`clears`).
- **What lay on the bridge falls along** (`let_fall` in `breaks.gd`): the dead, arrows, and ammo, which has no layer and once hung in the air.
- **Only the stump stays** in the city for the rest of the run, also for a friend who joins later (`was_here`), and for a player who fell with the bridge. When the player leaves the floor before the bridge tears off, the tower stands again until the player is back.
- **What the bridge costs** (2026-12-29): 0.06 ms of script a step during the fall, up to 0.17 ms in the fight, without the enemies.

- The crowd and pipe loops belong to the offices and stop on the tear. Street debris hits at 5.5 seconds. Waiting for `ends` made the crash two seconds late.
