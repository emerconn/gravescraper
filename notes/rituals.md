---
paths:
  - "game/rites.gd"
  - "game/revival.gd"
  - "game/feud.gd"
---

# Rituals: summoners, necromancers, raised zombies and friendly zombies

Summoners and necromancers fight by ritual. The necromancer's staff in the player's hand raises friendly zombies instead (the staff is `staff.gd`).

## Files

| File | What the file does |
|---|---|
| `game/rites.gd` | Summoners and necromancers: clothes, rituals, and the light that shows which body or zombie the ritual is working on. |
| `game/revival.gd` | How a body is put back together: the spiral, the pieces slamming into place, the stitches, and the enemy who gets up. |
| `game/feud.gd` | Zombies that fight zombies: raising three friendly zombies, what tells friendly zombies from enemies, which enemies the friendly zombies go for, and how the friendly zombies end. |

## Rituals

- **Two kinds** (`RITES`; both use `casting` for how far along the ritual is): a summoner sets `frenzy` on every living zombie, a necromancer puts bodies that `can_rise` back together piece by piece (`revival.gd`), then calls `rise_again`.
- **Any hit** calls `spoil` and breaks the ritual off.
- **Too near** (`CORNERED`, `turn_on_you`; the user): summoners and necromancers keep away from the player while there's something to do, but a player who comes within `CORNERED` makes the summoner or necromancer attack.

## Raised zombies

- **Every raised zombie gets some kind of head back** (`patch_head`), because the user wants headshots to work on raised zombies.
- **The raised keep every hole and stump.** A severed limb knows which zombie the limb belonged to (`of` and `pieces` in the limb's meta), and flies back on if the limb still lies about.

## Friendly zombies

Try friendly zombies out with `raise` in the console.

- **Always exactly three** (`MANY`; the user wants that): three get up when the player lifts the necromancer's staff, bodies that lie near first, and the rest dig out of the ground.
- **Friendly zombies are weaker than before, and the player can shoot friendly zombies** (the user, 2026-12-29: "too strong and too much health"): `LIFE`, `HURTS` and `EVERY` in `feud.gd`. Shots and explosions make wounds as on any zombie and take half as much (`shot`), measured by what an enemy of that kind can take on this floor.
- **The fight** (`feud`): friendly zombies go for the nearest enemy, and an enemy that meets a friendly zombie fights the friendly zombie instead of the player (`angers`). Both have a `feud`, whose `step` runs instead of the usual way of hunting.
- **Friendly zombies stay until enemies kill the friendly zombies** (the user: the player has earned the friendly zombies), also on the next floors.
- **To the next floor**: a friendly zombie follows the player up the stairs (`comes_along`) and never stands in the way, and the closing steps lift a friendly zombie that still stands on the steps (`lifts`). A friendly zombie that came too late, fell, or whose player got to another floor in any other way digs out of the ground near the player (`digs_out`).
- **Told from enemies at a glance** (`marks`; the user wants that, also in a crowd and in the dark): green eyes, a green light, green stitches at every joint.
- **In the group `allies`**, not `enemies`, on no collision layer, and not in `alive`. So nothing aims at friendly zombies, no shot, blast or drone hurts friendly zombies, no bell or tide counts friendly zombies, and no floor waits for a friendly zombie. Anything new that looks for enemies leaves friendly zombies alone without extra code.
- **How friendly zombies end**: only enemies hurt friendly zombies (`takes`), and friendly zombies lose flesh until the bodies fall apart (`falls`). A KABOOM kills friendly zombies. When the run is over or the tower comes down, the friendly zombies stop, look at the player and fall apart (`bye`).
- **With friends in the game** the friendly zombies of all players fight for all players, but come along only with the player who raised the friendly zombies, and fall apart when that player leaves the game. How the other machines hear of friendly zombies: `pals` in [together](together.md).

## Sound

- The high breath and ring in a friendly voice come from the staff. Keep `friend_voice` out of `APPROACH` (`sfx.gd`) so the player can still tell when an enemy comes up behind.

`--fight=staff` checks the short answering cry after friendly fire. An enemy landing a hit keeps the other hurt sound.
