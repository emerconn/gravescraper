---
paths:
  - "game/tailor.gd"
  - "game/tiny.gd"
  - "test/test_tailor.gd"
---

# THE TAILOR, and a player as small as a rat (TINY NIGHT)

The fifth boss (issue 84, number 49; the user: "should be a new enemy that does this to a player, or actually maybe a boss"). A tailor of the dead sews a loop of light around the player, and a player who stays in the loop is ten times smaller for a while. What all bosses share is in [bosses](bosses.md): read that note, too. `tiny` in the console: THE TAILOR comes, and once more: the curse.

## Files

| File | What the file does |
|---|---|
| `game/tiny.gd` | The small player (`player.tiny`): one number `k`, steps, jump, camera, what is drawn, the thread, F at a pistol. |
| `game/tailor.gd` | THE TAILOR: loops, needle, tape, sole, jar, spool, and the shop on the floor. How the tailor looks is in `giants.gd`. |

## The small player

- **The world stays, only the player shrinks.** `player.scale` is `k`, and that alone makes body, reach and everything that uses `basis` smaller, also for the physics engine. The rest is in few places of `player.gd`: `hurry` (steps of a tenth would be too slow to play), `hop`, and no `bulk` (a tiny player runs between the legs).
- **A camera never takes over a scale**, so the gun would stay big, and the arms and legs stand in the world. So `shows` works out arms and legs as for a usual player and then draws all that smaller around the feet. New code that places something in the player's hands goes through the same place (`limbs.show_at`).
- **The camera sees nearer** (`NEAR`), or the gun four centimetres before the eyes is cut off.
- **A friend's machine** gets the usual pose (`usual`) and one bit, and draws the friend smaller there (`big` in `mate.gd`).
- **`small` in `holds.gd`** takes nothing of the player but F: nothing made for people can be used. What is stronger (a jar) has the player at the same time.
- **Under a table the player stays small** until there is room to grow (`has_room`).
- **A shot of the tiny gun** counts `WEAK`. Each step of an enemy shakes the ground, and boots kick (`feels_steps`).

## What the tailor does, and the answers

- **Stitches of light** (`Loop`): from the tailor to the player and around the place where the player stood. The loop pulls tight `sews` seconds later: walk out, or dodge. Two loops from the second phase on, three in the third, and one side always stays free.
- **The needle** (`stabs`): a dark line on the floor, then the stab along that line: step aside. The needle sticks, and for `stuck` seconds every shot counts one and a half times.
- **The measuring tape** (`Tape`): once around at the height of the knee: jump, or stand behind a wall.
- **Against a tiny player** the sole (`stomps`) and the jar (`catches`). The floor gets dark first. In the jar five shots or blows of V break the glass right in the tailor's face.

## What helps a tiny player

- **The shop** (`unpacks`): tables, spools, books and two pistols, laid out from the tailor's number, so every friend has the same shop. The things are solid only on the layer `Tiny.LAYER`: a player of the usual size and enemies walk through, or everybody would get stuck on a stool.
- **A table takes one blow** (`table_takes`).
- **A pistol is a cannon** (`fires`): F, where the player looks, three rounds each, `SHOT` of the tailor's health a hit.
- **The red spool** on the hip: the thread runs from the player to the spool. `SPOOL` hits or one cannon ball tear the thread: the player grows, and the tailor reels. Only the thread of the player who shoots tears. Shots at the spool arrive through `worm.gd`, as for the [giant's hand](colossus.md).
- The curse ends alone after `lasts` seconds.

## Learned while building (2026-12-31)

- **How long the fight takes:** the bot of `test/duels.gd` needs 100 and 116 seconds on floor 10 and 115 on floor 15, the hurler 116, so the tailor has no line in `EASY`.
- **Frames** (1728x1080 twice as fine, tower 51): 363 a second in the empty shop, 320 with a loop and a tiny player, 288 with a tiny player among eight zombies, 278 while the jar breaks.
- **Everything measured in metres around the player's head has to be multiplied by `tiny.k`** (sway, steps, the gun before a wall): once forgotten, the gun of the tiny player swung ten times too far.
- **The needle ends `LONG` before the tailor's body reaches the player:** once the needle ended behind the camera, and the player saw no stab at all.
- **The fifth kind changed which boss a tower has.** After a new kind, look at all lines of `trials.gd` that name a boss and a tower.

## Sound

Each click comes from the newest stitch. The last stitches run twice as fast. As the player shrinks, new sounds in the world drop in pitch. The jar dulls the outside through the hearing filter, and the cracks reach the player through Contact. Check `--fight=sewing`.
