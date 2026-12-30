---
paths:
  - "game/climber.gd"
  - "game/antenna.gd"
---

# The Climber: hands, falls, and lightning out of the antenna

The boss that hangs on the outside of the tower. What all bosses share, and the rules for every attack, are in [bosses](bosses.md): read that note, too.

## Files

| File | What the file does |
|---|---|
| `game/climber.gd` | The Climber: a giant that hangs on the outside of the tower, with both hands and the head over the edge. |
| `game/antenna.gd` | The antenna in the Climber's head, the marks on the floor, and the lightning that strikes the marks. |

## How the Climber is made

- **Too big for `enemy.gd`** (`giant`): the Climber uses little of `enemy.gd` but health, wounds and being found. `place` (`climber.gd`) puts all 34 parts where the parts belong from a handful of things: where the chest and head are, and for each hand where the hand is, how the hand is turned and how far the fingers are bent. Friends are told no more than this either (`tell_pose`).
- **Never set a position directly**: chest, head and hands have springs, so give each a place to go (`move_hand`, `trunk_to`, `head_to`).
- **Size** (`SCALE` in `giants.gd`): the parts are made in small units and drawn `SCALE` times as big, so `gore.gd` works on the parts as on any enemy's.
- **`position`** is only the part that is nearest to the player, for whatever aims at a `position`. `nearest_to` answers for blasts and blades.
- **Hands** (`perches`, `worn`, `HOLDS`): `perches` are the places on the edge the Climber can hang from. What a hand takes adds up in `worn` until the hand lets go.
- **A fall costs a third once and not twice** (`fell_in`): the phase in which the Climber began to fall.

## The slap and the throw

The user, 2026-12-30: "doesnt look realistic, at all". Before, the hand hovered flat over the player and dropped eight metres in an eighth of a second, while the body did nothing.

- **The order is always the same**: the body winds up, the body moves, the arm comes after, the wrist last, and then the weight lands and body and head feel the hit (`goes_along`, `trunk_speed`, `head_speed`).
- **A blow goes along a curve** (`arc`) and is set directly, faster and faster (`pow`): a spring would be fastest in the middle. `h.speed` is kept, so the spring goes on from there.
- The hand whistles on the downswing, strikes once and drags across stone for the last 45% of the rest. The two wall tugs sound before the stone comes out.
- **On the floor** the hand jumps once, the fingers spread, claw, and the hand drags back over the stone (`grit`).
- **The throw** (`TOSS`): two pulls at the wall, the stone comes loose with a jerk, low and far out, up behind the shoulder, over the head. The rocks leave the hand on the way (`lets_go`) and the arm swings through. Pieces of a broken rock fly on the way the rock flew (`Boulder` in `boss.gd`).
- **When a blow lands never changes** (`follows`, `falls`, `lets_go`): the player reads the shadow and the arm. `whips` only says how much of that time is the blow.

## Lightning out of the antenna (issue #73)

- Only the first mark starts `ground_charge`. The warning stays above gunfire and ends with the coil on a strike, a cancelled attack or a broken mast. The snap in the player’s arms needs a hit.

- **The antenna comes with the first fall**, at two thirds of the health, so the player sees the antenna before the lightning begins at half (`BELOW` in `antenna.gd`). The first lightning comes as soon as the Climber is down to half, later about every other time (`often` in `STORM`), never twice in a row (`last_act`).
- **How the attack goes** (`storm` in `climber.gd`): the current fills the antenna, marks light up, `WARNS` seconds later all marks are struck at once. Each step is a `does`, so friends see the same marks.
- **Always fair** (`plan`): the first mark lies where the player stands, and a lane as wide as `LANE` on the longest free way stays without marks. With no way out there are no marks at all. `helpless` (`boss.gd`) says when the player can't walk away: no lightning begins then, and no lightning hurts.
- **A player who looks up at the Climber doesn't see the floor**, so the blocks of a mark rise to the player's eyes, and the gun sparks and trembles in the player's hands (`tingles`) while the player stands in a mark.
- **Two marks lie where the player looks** (first tries in `plan`), 3.3 to 4 m ahead: a player who aims at the head sees no floor nearer than 3 m.
- **What ends the lightning early** (`fizzles` in `begin`): a hand that lets go, a fall, ice, another machine taking over.
- **The antenna's health** (`LASTS`) is a share of the Climber's, so the antenna's health grows with the floor. The Climber feels only `FELT` of such shots. Before `ROUNDS` rounds of lightning the antenna bends but never breaks. After that the Climber `reels` and feels more for `REELS` seconds.
- **The antenna is a piece without blocks** (`ANTENNA`): `struck` asks `meets`, and `pieces` says `gone`, so all code that looks for flesh leaves the antenna alone.
- **Under a ceiling or a walkway** (`way_to`) the lightning goes into the steel from above and comes out over the mark.
- **Friends don't know `perch`** (`knows_perch`): friends are only told where the body is, so each deed and `die` ask for the nearest perch first. Before, stones, parapet and antenna fell at the wrong side of the tower.
- **A friend's hits on hands and antenna** go to the machine that moves the Climber as `worn`. `hear_deed` (`coop.gd`) lets only `worn` through on that machine. Before 2026-12-28 no such hit ever counted.
