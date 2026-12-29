---
paths:
  - "game/arrival.gd"
  - "game/copter.gd"
  - "test/test_arrival.gd"
---

# How a run begins: the helicopter, the rope and the soldier

The first climb of a sitting is a scene (issue 51, the user's idea): a helicopter lets a rope down into the grave, flies the player around a skyscraper and up to the roof, a soldier tosses the starting pistol and salutes, and the helicopter weaves away. The most important thing to keep: half a minute at most, and nothing of the scene is left afterwards.

To try: `arrive` in the console, also as `"--cmd=arrive"`.

## Files

| File | What the file does |
|---|---|
| `game/arrival.gd` | The scene: when what happens, the way of the helicopter, the rope, the player on the rope, the toss, the pistol in the player's hands, friends on the rope, the wind of the rotor. |
| `game/copter.gd` | What the helicopter and the soldier look like, and how the soldier's joints move. |
| `test/test_arrival.gd` | The suite `arrives`. The suite `flown` in `test/test_coop.gd` has two players on one rope. |

## When the scene comes

- **Once in a sitting** (`seen`): after a death the player flies up at once in two seconds, as ever. Nobody wants to watch the same scene ten times.
- **Never with a seed, `--cmd` or View movement at 0**, and never in tests or films (`arrives` in `arena.gd`). `arrive` in the console asks for the scene anyway.
- **A click does nothing while the game still loads** (`_unhandled_input` in `arena.gd`): the first start of a version takes half a minute, and an impatient click took the player up without the helicopter.
- **Holding Space for half a second skips the scene** (`skip`) from anywhere: the player stands on the roof with the pistol, and the helicopter leaves. Pictures say so, not words.
- **The first floor waits** (`holds`, asked in `_physics_process` of `arena.gd`) until the helicopter leaves.

## How the scene works

- **All times** are at the top of `arrival.gd`, in seconds of the scene.
- **The way** (`comes`, `climbs`, `goes`) is a list of places and times from the middle of the tower. `plans` tries each part on both sides and at five heights, and takes the way with the most room between the buildings (`clear`). `every_tower` in the suite checks 59 cities: the first way flew through a wall in three of the cities. Choosing takes 7 ms, because the buildings are sorted into cells.
- **The streets:** 37 m around the tower, 14 m between other blocks, and the player's own block before the tower is open. The rotor needs 11 m.
- **Where the player lands** (`finds_spot`): `EDGE` metres from an edge without a lamp post, so the helicopter can stand right outside the parapet (`BESIDE`, or the skids go through the stone), with the soldier's face and salute close enough to read. Floor 1 is always open.
- **The player on the rope** (`drive`, `show_at`): as in the iron coffin, `player.gd` hands everything over. The player turns around the rope, and the rope stays before the player. The rope feels less than half of the helicopter's turns (`SWAY`), or the player would fly into the walls.
- **The player's arms are long only while the rope pulls** (`HANGS`), and then the rope is at the player's chest. With the hands over the head all the time the arms hid the city.
- **The player's eyes go to what there is to see** while the mouse rests (`turns_eyes`). The mouse always wins.
- **The grave without a menu** (`sets_stage` in `grave.gd`): no writing, the headstone sunk in, the letters higher, and the zombies a step back, or nobody sees the helicopter come. The zombies go for the player as soon as the player gets away.
- **Without a gun** the pistol is `away`, as in the Pack-a-Punch. The left hand catches, and `inspects` moves the gun while the player looks at the gun. Shooting, aiming or running ends that at once.
- **Lamps grow with the distance** (`shine` in `copter.gd`), or nobody finds the helicopter between the lit windows. Inside the shaft of light there is none, or the whole screen is white.
- **A lamp that nobody sees shines on the helicopter from the player's side** (`work` in `copter.gd`), further away and stronger with the distance. Without the lamp the helicopter was a white dot like a street lamp until the helicopter was over the grave.
- **To film the scene**, wait for a node with a late `process_priority` before each `shot`. After `process_frame` the player is half a metre ahead of the rope, and the hands float without arms.

## The two soldiers

- **The living soldier gives the pistol, a dead soldier the first real gun** (`offer.gd`, after floor 1; [shops](shops.md)). Both wear the same helmet, so the player knows whose dead man kneels there.

## Friends

- **The first player who climbs out** begins the scene for everybody (`arrive` in `coop.gd`), and every machine flies the same way. A friend who climbs out before the rope comes down hangs on the rope too, one below the other. A friend who comes later just appears.
- **Before the roof the helicopter takes the rope in** (`reeled`), so the lowest player hangs over the roof. The second player's boots were in the floor before.
- **Friends are moved to the rope** (`places`), because at that speed a friend is shown some metres behind.
- **A player who skips** stands on the roof alone, and the first floor waits until nobody hangs on the rope any more.

## Sound

- All sounds are borrowed (`sounds` in `arrival.gd`), and issue 40 has the list.
