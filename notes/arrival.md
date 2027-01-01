---
paths:
  - "game/arrival.gd"
  - "game/copter.gd"
  - "game/pilot.gd"
  - "game/beam.gd"
  - "game/hemp.gd"
  - "game/clinger.gd"
  - "test/test_arrival.gd"
---

# How a run begins: the helicopter, the rope and the soldier

Every climb begins with a scene (issue 51, the user's idea): a helicopter lets a rope down into the grave, flies the player around a skyscraper and up to the roof, a soldier tosses the starting pistol and salutes, and the helicopter weaves away. The most important thing to keep: half a minute at most, and nothing of the scene is left afterwards.

To try: `arrive` in the console, also as `"--cmd=arrive"`.

## Files

| File | What the file does |
|---|---|
| `game/arrival.gd` | The scene: when what happens, the way of the helicopter, the rope, the player on the rope, the toss, the pistol in the player's hands, friends on the rope, the wind of the rotor. |
| `game/copter.gd` | What the helicopter and the soldier look like, and how the soldier's joints move. |
| `game/pilot.gd` | How a helicopter flies: a smooth curve, the speed that a pilot could fly there, and the body that leans because of the forces. |
| `game/beam.gd` | The light of a searchlight in the air, also for the Apache, and what a searchlight throws on a wall. |
| `game/hemp.gd` | The rope: three twisted strands of blocks, and a shader that bends each piece along a curve. |
| `test/test_arrival.gd` | The suite `arrives`. The suite `flown` in `test/test_coop_lobby.gd` has two players on two ropes. |

## When the scene comes

- **Always** (the user: "helicopter should always get the player"; the scene was once in a sitting before): after a death the last picture stays until the next game has loaded (`climbs_again` in `arena.gd`), and then the helicopter comes. Space held skips the scene. With friends who start again together the players still fly up at once.
- **Never with a seed, `--cmd` or View movement at 0**, and never in tests or films (`arrives` in `arena.gd`). `arrive` in the console asks for the scene anyway.
- **A click does nothing while the game still loads** (`_unhandled_input` in `arena.gd`): the first start of a version takes half a minute, and an impatient click took the player up without the helicopter.
- **Holding Space for half a second skips the scene** (`skip`) from anywhere: the player stands on the roof with the pistol, and the helicopter leaves. Pictures say so, not words.
- **The first floor waits** (`holds`, asked in `_physics_process` of `arena.gd`) until the helicopter leaves.

## How the scene works

- **All times** are at the top of `arrival.gd`, in seconds of the scene.
- **The way** (`comes`, `climbs`, `goes`) is a few places that `curve` in `pilot.gd` joins to one smooth line: down past the tower, over the grave, on around the tower and up, along the edge of the roof, and away. `best` tries five heights and three widths and takes the way with the most room between the buildings (`clear`).
- **The helicopter never touches the tower** (the user, 2026-12-29: "should never clip through the tower"). The helicopter stood 1.2 m inside the parapet in every tower: `EDGE` said 1.8 m to the edge, and the edge was 3 m away. The check had asked the same number, so the check was green. `every_tower` now takes points on the outside of the helicopter and asks the map and the city.
- **How the helicopter flies** (the user: "very jerky, needs to move like a real chopper does"): `times` gives every place of the line a speed (slower in a tight turn, `TURNS`; no faster change than `SPEEDS`), `softened` takes out every jerk, and `stands` leans the body by the push alone: nose down to go faster, nose up to stop. Never turn the body by hand. `flies_well` in the suite measures push, jerk and turning. When a part of the way gets longer, give that part more time, or the pilot has to dive.
- **The soldier's door is on the right,** and the hold in `plans` points the nose so that the right side is on the side of the player. The other way round the player saw the soldier's back.
- **The soldier's left hand holds a pole** (`POLE` in `copter.gd`) at the height of the chest. Up at the rail over the door the arm went through the helmet (the user).
- **The streets:** 38 m around the tower on all sides, 14 m between other blocks, and the player's own block before the tower is open. The rotor needs 11 m.
- **Where the player lands** (`finds_spot`): `EDGE` metres from an edge without a lamp post, so the helicopter can stand right outside the parapet (`BESIDE`, or the skids go through the stone), with the soldier's face and salute close enough to read. Floor 1 is always open.
- **The player on the rope** (`drive`, `show_at`): as in the iron coffin, `player.gd` hands everything over. The player turns around the rope, and the rope stays before the player. The rope feels less than half of the helicopter's turns (`SWAY`), or the player would fly into the walls.
- **The player's arms are long only while the rope pulls** (`HANGS`), and then the rope is at the player's chest. With the hands over the head all the time the arms hid the city.
- **The rope bends like a rope** (`hemp.gd`; the user, 2026-12-30: "two pieces of blocks phasing through each other", "a perfectly straight line", "not natural"). The rope was 40 straight boxes. Now each piece runs along a curve, and two pieces that meet run the same way, so no joint shows. A copy's transform there holds no turn, but where the piece begins, how far the piece goes, and which way the rope runs at both ends. The pieces are counted from the lower end, so the strands stay in the hands while the helicopter takes the rope in.
- **What moves the rope** (`bends`, `BOWS`): the wind bends the rope backwards, the middle stays behind in every turn and swings back, the rotor shakes the upper half, and the jerk at the start runs along the rope. The rope swings in one, two and three bows at once, like a string. Hook and hands stay where hook and hands were (`hold`), so nothing else has to know about the bows. The end under the boots flies behind and flaps.
- **A fist follows the forearm** (`grips`; the user: hands "perfectly up and down, looks unnatural"): the fist goes round the rope to the side of the shoulder and tips along the forearm, up to `SLANT`, so the rope runs slantwise through the palm. `rope` in the suite measures wrists (7 degrees at most), kinks and bows at the end of a frame: earlier in the frame the player is half a metre ahead of the rope.
- **After the click the view stays still** (`joins`; the user, 2026-12-30: "the camera should not move, the gravescraper text should fall down, then, the helicopter starts to fly in and i can look around"). The scene begins at `-LETTERS`: the player's eyes take over the menu's camera exactly, without a blink, a nod or another width of view, the letters fall, and the mouse turns nothing yet (`lets_look`). At 0 the helicopter shows, sounds and comes, and in the grave only the mouse moves the view.
- **Everything of the menu goes in plain view** (`parted` in `grave.gd`): the writing goes out one by one, the headstone sinks, the zombies step back. The menu's colours stay until the rope pulls (`apply` in `city.gd`), or the light jumps at the click: the old blink had hidden all of that.
- **On the rope and on the roof the player's eyes go to what there is to see** while the mouse rests (`turns_eyes`). The mouse always wins.
- **The player turns to the helicopter the short way** (the user: "a real player would turn left if that meant less degress to turn"). The eyes had followed the helicopter, which hung right over the player's head, so the direction flipped, and the player turned by 392 degrees. From before the roof on, the eyes now have one fixed direction, out over the edge, where the helicopter will stand.
- **The grave without a menu** (`sets_stage`, `plays` in `grave.gd`): no writing, the headstone sunk in, the letters gone, and the zombies a step back, or nobody sees the helicopter come. The zombies go for the player as soon as the player gets away.
- **Without a gun** the pistol is `away`, as in the Black Forge. The left hand catches, and `inspects` moves the gun while the player looks at the gun. Shooting, aiming or running ends that at once.
- **The lamps at the sides grow with the distance** (`shine`), or nobody finds the helicopter.
- **The searchlight** (`beam.gd`; the user: the light "looks like a solid cone"): no cone with a skin, but dust that shines. The shader walks along the line of sight and adds up the light: soft edges, strongest at the lamp, stops at walls, and brighter when the lamp points at the player. The lamp throws a picture (`picture`) and is the one light of the scene with a shadow.
- **The letters of the title fall** (`comes_down` in `grave.gd`; the user): each at a different moment, on one rope first, behind the headstone. Every rope is 23 m long, snaps far over the picture, runs through the picture from above, folds and piles up behind the headstone (`gallows.gd`; why so long: [grave](grave.md)). `LETTERS` is long enough that the last rope lies before the mouse turns the view. In the menu in the middle of the scene the title stays down. Esc opens the menu from anywhere in the scene (`staged` ends in `open`): before, the view stayed on the rope.
- **A falling rope:** pieces never get longer, but hardly push back when squeezed, or the rope stands on the ground like a stick. Never less than 8 ms in one step (`owed`): in a step of no time a tiny push became a huge speed, and the ropes flew about.
- **A lamp that nobody sees shines on the helicopter from the player's side** (`work` in `copter.gd`), further away and stronger with the distance. Without the lamp the helicopter was a white dot like a street lamp until the helicopter was over the grave.
- **To film the scene**, wait for a node with a late `process_priority` before each `shot`. After `process_frame` the player is half a metre ahead of the rope, and the hands float without arms.

## Friends

- **Friends gather in the cemetery first** ([lobby](lobby.md)), and the scene begins for everybody when all bells ring (`arrive` in `coop.gd`). Every machine flies the same way. The helicopter stands over the middle of all graves (`between_graves`), which each machine sees from the player's own grave.
- **One rope for each player** (`HOOKS`, `LOWER`), out of each player's own grave (`rests`), so the players hang side by side and see each other. One below the other nobody saw anybody. The hooks go along the belly in the order of the landing places (`lands_at`): with the hooks across the belly the players swung through each other over the roof, 0.9 m apart (2026-12-29; `apart` in the suite).
- **The slowest player** gets a zombie on the leg (`clinger.gd`): F takes the rope as soon as the rope is there, every machine tells when (`rope`), and the leader says who was last (`leg`). A click on the rope throws a bone (`bone`).
- **Friends are moved to the rope** (`places`), because at that speed a friend is shown some metres behind.
- **All land at the same place** only because `finds_spot` begins in the middle of the floor with friends. From the player's own first place two machines chose two places. Each player has a place beside the others (`lands_at`): two players at the same place pushed each other 5 m apart in the air (2026-12-29).
- **A player who skips** stands on the roof alone, and the first floor waits until nobody hangs on the rope any more.

## Sound

- `airlift` records the rotor from the title through departure. Count `LETTERS` before `GONE` when waiting for silence.

- The transport has a second rotor beat. `line_wind` follows flight speed under the helicopter and stops on release or skip. Listen for two grips, a jerk out of the soil, two missed grabs, the walls on alternate sides, the pistol and salute.

`hemp_turn` follows the load in the middle of the player’s rope. Check the turn and a skip with `--fight=airlift,airlift_skip`.
