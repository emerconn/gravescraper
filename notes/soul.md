---
paths:
  - "game/soul.gd"
  - "test/test_soul.gd"
  - "test/test_coop_after.gd"
---

# Dead friends play on: a player who fell off the tower walks on inside an enemy

Idea 22 of issue 84: "A dead friend doesn't wait: the friend slips into any enemy and plays on as that enemy. Hold the others back, open a way, steal a gun. Three saves, and the friend climbs out of a grave again." The most important thing to keep: the enemy with the player inside is in no count, so no floor waits.

To try alone: `spawn walker 6;soul` in the console. The player's own body lies there then, and saves count for the body.

## Files

| File | What the file does |
|---|---|
| `game/soul.gd` | `arena.soul`: slipping in and out, the eyes, the saves, the grave, the gun, friends. `Rider`: the enemy with a player inside. `Grip`: an enemy who is held fast. |
| `test/test_soul.gd`, `test/test_coop_after.gd` | The suite `soul`, alone. The suite `souls`, with a friend. |

## How a dead player plays on

- **Only a full death makes a ghost** (the user, 2026-12-31: "you should only be able to come back as a ghost when playing with friends if you die-die, like a full death where you fall off the building"). A player who lies there or is dragged away still has a body: the player fights, or a friend helps. Before that SPACE left the body to the dead, and the user was furious about that.
- **When that is** (`gone` in `last.gd`, set by `lies_there(true)` in `edge.gd`): dragged over the edge, no friend took the wrist, no friend pulled the player out of the cradle, and the fall is over. The eyes stay shut for `DARK` seconds, then the player looks out of the nearest enemy who fits (`fits`), and out of the next one (`NEXT`) when that body falls apart.
- **No body lies on the tower then:** friends don't see the body (`mate.gd`) and can't help the player up (`help` in `coop.gd`). Friends hear that as `gone` and `back`. Three saves bring the player back, and so does a cleared floor, both out of a grave (`climbs_out`).
- **Nobody waits in vain** (`digs_out`): without an enemy who fits, `COMES` seconds later one more zombie digs out of the grave nearest to the friends, only for the player.
- **The enemy becomes a friendly zombie** (`Feud.befriend`, [rituals](rituals.md)), with a `Rider` instead of the usual `feud`. So the zombie leaves the count, other enemies fight the zombie, friends' shots hurt the zombie by half, and friends' machines show a puppet without extra code. `who` says which enemy has which player inside, and has to be known before `befriend` runs, here and on friends' machines (the message `in` goes out before `pal`).
- **Never write `new(...)` in a function of `feud.gd` that a `Rider` calls:** there `new` makes another `Rider`, and the enemy who was only angry fell dead at once. So `Rider` has a separate `angers`.
- **The zombie belongs to the dead player's machine:** `slips` takes the enemy over and says `yours` at once, or friends don't believe the word `pal`.
- **The eyes** (`eye`): a separate camera at the enemy's head, with the skull hidden on that machine only. The player's own camera stays with the body and goes on as before for the rest of the game. `player.gd` stops after `last.step`, and `looks` gets the mouse.
- **The player's own body** (only in the console's `soul`, alone) has a chest and a head while the player looks from outside (`shows_corpse`): otherwise the player's machine only draws arms and legs.
- **The gun** (`drops_gun`) lies where the player went over the edge, only for the dead player, with `SHOTS` rounds and a wild aim (`WILD`). A bow or a gravity gun becomes a pistol.

## What counts as a save

- **An enemy within `NEAR` of a living friend** that the dead player kills or holds fast for `HOLDS` seconds (`saves_one`), each enemy once. After `SAVES` the player climbs out of the grave nearest to the friends (`climbs_out`), with `REBORN` health.
- **Friends see** the name over the enemy's head, eyes in the player's colour, and every save on the display.

The switch of throats and the slow air in the skull belong to the dead player alone. `loses_body` stops the air, also on revival. `borrowed` records entry, the gun, a save and the return to the grave.
