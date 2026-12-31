---
paths:
  - "game/slab.gd"
  - "game/slab_look.gd"
---

# The slab: the next floor hangs on chains over the fight, and the player drops the floor on the crowd

On some open floors the next floor hangs over the fight from the beginning (`arena.slab`, null elsewhere). The player shoots three of four padlocks, runs into the light under the hole of the stairs, and the slab crushes everything else. `slab` in the console puts the player under a slab, and `slab 2` breaks two locks. Idea 2 of issue 84.

## Files

| File | What the file does |
|---|---|
| `game/slab.gd` | The slab over the player's floor: how the slab comes, hangs, loses locks, falls and crushes, the way out of the hole, and the slab that comes down in peace. |
| `game/slab_look.gd` | What the player sees of the slab from below, box by box: concrete, girders, the striped frame around the hole, chains and padlocks. |

## Which floors

- **Which floors** (`SLAB`, `SLABS`, `slabbed` in `floors.gd`): floor 8 in half of all towers (`has_slab`), and nearly half of the open floors from 11 on. The open floors are few, and the bridge, the crane, the falling floor and the worm want open floors too. In a tower with a slab floors 8 and 9 both lie in the open (`course`): floor 8 for the slab, and floor 9 for the [bridge](bridge.md). In the other towers the bridge is on floor 8 or 9.
- **Never** under a boss's floor, with the crane, on a rig or inside, and no job and no bell on the same floor (`usual` in `goals.gd`, `hangs` in `bell.gd`). The crane of floor 7 goes away on floor 8 (`still_up` in `mast.gd`), or the slab would come down through the arm. The skyscraper doesn't fall meanwhile (`wants` in `topple.gd`).

## The rules here

- **What hangs there is not the real floor**, only what the player sees from below (`slab_look.gd`). The mason keeps the real next floor out of the world until the slab falls, so the lamps, shops and shadows of that floor cost the fight nothing.
- **Never move or build the slab in one step:** `tasks` builds one part in each step.
- **The clouds make room** (`opens` in `clouds.gd`): floor 8 lies right under the sea of clouds, and the clouds hid the whole slab (2026-12-29).
- **Only what the player aims wears down a lock** (`wears_down` in `arena.gd`, which every gun, arrow and the axe ask).
- **The light through the hole** (`lights`) is one spotlight high over the slab, and a picture before the lamp (`picture`) gives the light the shape of the hole. A picture before a lamp only works with `shadow_enabled`, also far from the lamp (`shade` in `arena.gd` ends all shadows 11 m from a lamp, so `own` has to come before the lamp is in the scene): without shadows the light was a stripe down the middle of the screen, wherever the player looked (2026-12-29). So the lamp has shadows, but nothing is on the layer that throws shadows (`NOBODY`). In the air the light is a mesh (`shaft`), clear at the bottom, or the player in the light looks through a blue fog.
- **Rain falls only through the hole and past the slab** (`umbrella`): the rain looks no higher than 13 m over the floor ([rain](rain.md)), so plates that only the rain sees hang there, well below the slab.
- **The slab covers the player's whole floor** (`covers`): concrete where the next floor is, steel plates everywhere else. So the light is the only way to live, and the player sees that.

## The blow (`blow`)

- **The next floor belongs 6 m over this floor, but the slab lies on this floor.** So in the moment of the blow the player and everybody in the light stand `LIFT` (4.3 m) higher, on a new ground (`pit`) over the old floor, which is hidden and lies below untouched. The view goes along, the dust hides that the city sinks 4.3 m, and all heights are right again: the loop of floors knows nothing about the slab. Nothing on an open floor is higher than 4.3 m.
- **Who lives:** everybody in the light (`in_light`), and the player also `GRACE` metres beside the light. The floor waits until the enemies in the light are dead.
- **The hands that stick out** (`pokes_out`) are the arms of `rush.gd`, and turn where the arms come out from under the slab.
- **The crushed are counted and paid a few in each step** (`doomed`, `counts`), and never come apart as bodies: twenty bodies in one step took far too long.
- **While the slab falls** nobody new comes, every enemy stands still and looks up (`stares`), and the floor can't be cleared (`lets_go`).
- **Slow motion** (`slows`, `SLOW`) only for a player alone, and never longer than `most` real milliseconds (`rushes`: before, the next step slowed the time down once more). This is the only place in the game that slows the time.
- **All sound sinks with the slow motion** (`AudioServer.playback_speed_scale`, for every sound at once): down to `deep` within `sinks` real seconds, and back in the moment of the blow. Not as far as the time (0.2 would be more than two octaves, and a laptop would play nothing). Measured in three recordings each: half of the power lies under 125 Hz instead of 226, as loud as before, and 3 dB quieter on a laptop. A sound that goes round once may go on for a third of a second longer.
- **`quickens` is the only way back** for time and sound: at the blow, for a dead player, on another floor, when the slab goes (`_exit_tree`), and in the menu (`NOTIFICATION_PAUSED`), which was as slow as the fall. The suites ask for both (`as_always`, `gives_back`).
- **A player who falls past the windows** in that moment isn't crushed, and the hook brings the player onto the slab (`clears_below`). The same function brings an enemy that dug down in the hole back into the hole, and crushes whatever still climbs onto the old floor, or the floor would never end. The function also works once the floor is cleared: a player who was thrown over the edge climbed back onto the old floor, and was shut in under the slab for ever (2026-12-29).
- **The player's gun in the Black Forge** comes back when the slab lands on the machine (`lands`). Before, the gun was gone for good.
- **Ropes snap** at the blow, or a rope would tie the hole to the floor below.
- **The blow knocks the letters down** (`bangs`): RUN TO THE LIGHT falls apart in the moment of the blow.
- **Broken locks stay broken** when the player falls from the floor and comes back (`owed` in `last.gd`).
- **After the blow** the coffins come up in the hole (`niche`), because the coffins are the player's pay for the floor. The other stands lie under the slab: that is the price of the slab.
- **`sealed` in `arena.gd` clears the hole away** (group `under_floor`), as soon as the stairs have closed behind the player.

## In peace

- **`lower_next` asks the slab first** (`brings_next`): the same slab comes down slowly, the real floor takes the place of the concrete, the girders stay under the floor until the next floor begins, and the chains go up into the dark.
- **The floor is over before the slab is built** (the first second, only by the console): the next floor comes as always, and the slab goes (`brings_next`). Before, the slab went on hanging over the next floor, and three locks would have dropped the slab on that floor.
- **The player takes the other floor** (`choose_way`): the girders fly off with the floor (`lets_go_of_next`).

## With friends

- **The leader says when a lock goes** (`lock_goes`), and each machine works out the fall, the blow and who of the machine's own enemies is crushed. Everybody is paid for everybody.
- **A friend's enemy that looked crushed from here** and is still alive for the friend comes back (`finds_friends_enemies`).
- **A crushed player** lies beside the hole on top of the slab, so a friend can help the player up.
- **A friend who comes later** gets the slab as the slab is (`about`, `joins`).

## Tests

- **`odd` in `test_slab.gd`** (suites `slab4` to `slab6`): what a player can do wrong in the middle, each time on another tower and floor. `-- slab4 flown` runs one alone.
- **`slab7`**: a bot fights under the slab, and drops the slab on the crowd on every other tower.
- **`mad`**, by hand: `-- mad 3` runs 18 random fights with 33 kinds of trouble. The check of 2026-12-29 ran some 1,200 such fights and 90 bots.

## Sound

- The lock rings higher with damage. Each lost corner makes the load louder and deeper. Cut the steel and wind 0.11 game seconds before the blow so the silence follows slow motion. Only a crowd under the slab adds the wet crush. Hearing in the light closes after the first crack and opens over 2.6 seconds.
