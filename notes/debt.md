---
paths:
  - "game/debt.gd"
  - "game/strewn.gd"
---

# Thrown off is a loan: enemies climb back up the outside, and the rest lie around the player's grave

About half of the zombies the player throws off the tower live, hang and climb on the wall under the player, and arrive all together some floors later. Never a zombie twice, and no zombie may ever vanish from the wall while the player looks at the wall.

To try: `thrown 20` in the console, then lean over the edge.

## Files

| File | What the file does |
|---|---|
| `game/debt.gd` | The zombies the player threw off: who lives, the column that climbs the outside of the tower, how the column falls, and the night the zombies arrive. |
| `game/strewn.gd` | The zombies who don't come back, around the player's grave: on the fence, in the tree, on the hearse, and the last two still on the way down. |

## The rules here

- **One zombie, one place** (`climbing`, `lying`, `body`): what a thrown zombie is and what the zombie had lost is a dictionary, in `climbing` or in `lying` and never in both. The zombie that hangs on the wall (`body`) is the very zombie that comes over the edge later, so no zombie can be there twice.
- **A new way to hit a zombie** has to go through `hurt`, `launch` or `arena.blast`: `clinging` makes any such hit let a zombie on the wall go. On the wall the zombies aren't in the group `enemies` and don't count in `alive`.
- **Anything new that lives has to keep still while `debt.phase` is `hush`.**
- **Whatever becomes solid after being moved needs `force_update_transform` in between** (`set_wall`), or for one step the thing is still in the old place. That pushed the player back in when the player leaned out.

## Who lives, and where the zombies hang

- **Who falls past the edge** ends up in `over`. Only the five plain kinds in `LIVES` can live (brutes less often), only with a head and an arm: no bosses, parasites, crows, enemies with powers, or a convict with the warhead.
- **Caught by a ledge** (`held`, `CATCH`, `hanging`): the first zombie, and some others, never get to the street. Such a zombie catches a ledge just below the player and hangs there by one hand, because the first time the player is told to look there must be something to see.
- **Always under the player who threw the zombies** (`homes`, `DEEP`), whatever edge that player leans over, and nearer with every floor (`DEEP`, by how many floors are left).
- **Falling takes others along** (`knock_down`, `fall_past`): a falling zombie takes along the zombies below, and so does anything else that falls past.
- **An explosion on the roof** doesn't get through the floor to the climbing zombies (`blast`).
- **Nothing is drawn or moved while nobody looks,** and the wall (`set_wall`) is only solid while a player, a zombie or something else is out there.
- **Floors that hang from a crane** have no wall, so nobody climbs there (`has_wall`).

## The night the thrown zombies arrive (`comes`)

- **When** (`AFTER`, `FEW`, `due_on`): so many floors after the first zombie went over, once only a few enemies are left. Only on an ordinary floor: no boss, no goal, no crane, not a floor the player has come back to, and not the first floor of the heap for a player who has never met the heap. `comes` is called by the machine that runs the waves.
- **The floor can't end** (`hush`): the climbing zombies go into `to_spawn` at once.
- **The floor goes quiet** (`hush`, `quiver`): no wind, no groans, all zombies left stand still, crows sit down on the parapet, parasites press flat to the floor.
- **Until the player can see the arrival** (`SIGHTS`, `PATIENT`): the floor stays quiet until the player is somewhere from where so many places on the edge would be seen, but never longer than `PATIENT`.
- **Where the zombies come over** (`plan`, `around`) is only picked then: right under the player if the player is leaning out (the zombies come up past the player's face and throw the player back in, `face_to_face`), then what the player sees, the front first, then what's near. Always an edge or a window, never a grave.
- **Never more than `CROWD`:** the rest hang on the edge until there's room, in the group `hanging` (`holds_on`), and V knocks off any zombie who only holds on by the hands (`loses_hold` in `enemy.gd`).
- **The night mustn't feel like a fine:** the climbed zombies are worn out (`WORN`), the climbed runners only come in rushes and stumble (`be_moody`; the player can walk away from such runners, and the user wants no running from behind), and one good throw down the side settles the whole debt.
- **With friends** everybody has the same list, the player who leads says when and where, and the zombies hunt the player who threw the zombies (`came_back`).

## Ordinary zombies who climb over the edge

- **Not out of a grave** (`way_over` in `ways.gd`, `vaults` in `enemy.gd`): in the open and on rigs, from floor 2 on, about a quarter of the ordinary zombies climb over the parapet. Shoot a zombie that hangs there and the zombie falls to the street.
- **While the player leans out or hangs** (`starts_below`, `scale_wall`, `LOW`; `below` in `enemy.gd`): more zombies come that way, on the player's side, and start nine metres down instead of in thin air, so there's always a zombie on the wall. The enemies who hang at the edge before a tide start there too ([fights](fights.md)).
- **How high the edge is** (`gets_over` in `ways.gd`; `lip`, `hugs`, `juts` in `enemy.gd`): on a parapet the hands lie on the stone, and where no parapet stands (the crack, a tunnel of the worm, a piece that a boss has torn out) on the floor. A new kind of edge belongs there.

## Around the player's grave (`strewn.gd`)

- **Places** (`PLACES`): where the bodies lie, in the order the places are filled. The `lies_` functions are how.
- **Built one body each frame** while the player is down there, so pausing doesn't stutter.
- **The zombies who lean over the player** make room for the bodies (`ASIDE`).
- **No words and no numbers:** the bodies are the score screen.

## Sound

- `--fight=below,returning,hearse` follows the catch and the falling cry, the silence before all hands hit, and both late arrivals in the grave. The hearse horn loses pressure once and stops. Only the street cars have a repeating alarm.
