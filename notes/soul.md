---
paths:
  - "game/soul.gd"
  - "test/test_soul.gd"
  - "test/test_coop_after.gd"
---

# Dead friends play on: a player who is down walks on inside an enemy

Idea 22 of issue 84: "A dead friend doesn't wait: the friend slips into any enemy and plays on as that enemy. Hold the others back, open a way, steal a gun. Three saves, and the friend climbs out of a grave again." The most important thing to keep: the enemy with the player inside is in no count, so no floor waits.

To try alone: `spawn walker 6;soul` in the console. The player's own body lies there then, and saves count for the body.

## Files

| File | What the file does |
|---|---|
| `game/soul.gd` | `arena.soul`: slipping in and out, the eyes, the saves, the grave, the gun, friends. `Rider`: the enemy with a player inside. `Grip`: an enemy who is held fast. |
| `test/test_soul.gd`, `test/test_coop_after.gd` | The suite `soul`, alone. The suite `souls`, with a friend. |

## How a dead player plays on

- **While the dead drag the body** (`dragged`, [dragged](dragged.md)) the player may fight, or leave the body with SPACE. With enemies alive every death begins with the dragging, and until 2026-12-31 nothing but the end of the dragging let the player go: a player who did nothing waited 38 seconds, over the edge and back.
- **After `LIES` seconds on the floor** with nobody at the body the player slips into the nearest enemy who fits (`fits`), sooner with SPACE, and into the next one (`NEXT`) when that body falls apart. A friend beside the player's own body still gets the player up, and a cleared floor does, too.
- **Nobody waits in vain** (`digs_out`): without an enemy who fits, `COMES` seconds later one more zombie digs out of the grave nearest to the friends, only for the player.
- **The enemy becomes a friendly zombie** (`Feud.befriend`, [rituals](rituals.md)), with a `Rider` instead of the usual `feud`. So the zombie leaves the count, other enemies fight the zombie, friends' shots hurt the zombie by half, and friends' machines show a puppet without extra code. `who` says which enemy has which player inside, and has to be known before `befriend` runs, here and on friends' machines (the message `in` goes out before `pal`).
- **Never write `new(...)` in a function of `feud.gd` that a `Rider` calls:** there `new` makes another `Rider`, and the enemy who was only angry fell dead at once. So `Rider` has a separate `angers`.
- **The zombie belongs to the dead player's machine:** `slips` takes the enemy over and says `yours` at once, or friends don't believe the word `pal`.
- **The eyes** (`eye`): a separate camera at the enemy's head, with the skull hidden on that machine only. The player's own camera stays with the body and goes on as before for the rest of the game. `player.gd` stops after `last.step`, and `looks` gets the mouse.
- **The player's own body** has a chest and a head while the player looks from outside (`shows_corpse`): otherwise the player's machine only draws arms and legs.
- **The gun** (`drops_gun`) lies beside the body only for the dead player, with `SHOTS` rounds and a wild aim (`WILD`). A bow or a gravity gun becomes a pistol.

## What counts as a save

- **An enemy within `NEAR` of a living friend** that the dead player kills or holds fast for `HOLDS` seconds (`saves_one`), each enemy once. After `SAVES` the player climbs out of the grave nearest to the friends (`climbs_out`), with `REBORN` health.
- **Friends see** the name over the enemy's head, eyes in the player's colour, and every save on the display.
