---
paths:
  - "game/last.gd"
  - "game/hauler.gd"
  - "game/brute_haul.gd"
---

# Dragged by the ankle: zombies and brutes take the player to the edge or to a grave, and how the player gets loose

The first part of dying (`drags` in `last.gd`). The rules for the whole chain, the fall and the floor below are in [falling](falling.md). The most important thing to keep: the player always has time to do something, and the hand is on the boot all the way.

To try: `die` and `die brute` in the console.

## Files

| File | What the file does |
|---|---|
| `game/hauler.gd` | A zombie that has the player by the ankle, or falls with the player. |
| `game/brute_haul.gd` | A brute that has the player by the ankle: through the crowd, one fist round the boot, the run, and the swing or the slam at the end. |

## Dragged by the ankle

- **How dying begins** (`done_for` in `player.gd`, `begins`): the player is put on the floor (`down`, also when the player is alone), and `choose` picks where the zombies take the player.
- **Where to** (`choose`, `digs`, `NEAR`, `FAR`): an edge or a window at the right distance by the path. Inside, sometimes (`in_a_grave`), a grave the zombies dig for the player, and also wherever no edge is at the right distance. Nobody digs a grave on a rig or on a floor that hangs from a crane.
- **On a rig's walkway** (`along_deck`) the zombies stay on that walkway: over the city, over the railing onto the floor below the walkway, or down the shaft.
- **The first zombie takes time** (`looms`): the player's eyes open on the first zombie standing over the player, the zombie looks at the player's boot, and only then takes the boot. Don't make that quicker.
- **The hand is on the boot all the way** (`TOWED`, `towed`, `lifts`): the player is on the end of the zombie's arm, a jerk with each step. A zombie that walks off with the player has only one arm behind the back, so the zombie stays nearer, turns that shoulder back and holds the boot higher. `hauler_hand` in `test_last.gd` measures the distance.
- **Legs and speed** (`drags`, `jerky`): the player's legs point to the zombie that has the player and not to the zombie that comes next, and no zombie goes faster than the player slides.
- **How many zombies** (`HANDS`, `stage`, `times`): the first time zombies come one at a time and three in all, then two at once, then three. `times` counts until a boss is dead.
- **The other zombies** (`crowd`) walk beside the player and keep off.
- **A boss doesn't drag** (`thrown_over`): the boss hits the player over the edge.

## Dragged by a brute

The user, 2026-12-29: "brutes should be able to drag me, too", and "much faster and more powerfully".

- **When** (`brute_near`, `brute_takes_over`, `clears`): any able brute within `SEES` metres takes the player, once in each dragging. While the brute is on the way no other zombie comes, and a zombie who has the boot already is thrown aside and doesn't take the boot along.
- **The brute a dying player rode** lets go of the rider and takes the boot in the next step, and that is meant (`ride.gd` ends first).
- **Who drags instead:** on a rig, on a floor that hangs from the crane, on a floor that leans, and where no way is `LEAST` metres long, ordinary zombies drag the player. A brute that kneels, hangs over the edge, carries a rider or is frozen, pinned or without both arms doesn't come.
- **The player has to have time:** a brute is more than twice as fast, so the way is longer too (`WAYS.brute`, some 16 m and not 8.5), and begins anew when the brute takes over. The suite wants 3.5 seconds from the grip to the edge.
- **How the brute holds the body** (`lugs` in `brute.gd`, `bears`, `reaches`): asked like `rider` in a ride, so the heavy walk, the springs and the steps that shake the floor stay as in every brute.
- **The fist on the boot** (`towed`, `raises`, `reach`): one arm behind, and the boot hangs higher than from an ordinary hand, or the arm is too short. When something holds the player back the brute slows down (`fast` in `drags`), and `brute_drags` in `test_last.gd` measures the distance.
- **Force** (`hauled_on`, `slews`, `hits_corners`, `ploughs`): the hips leave the floor with each pull, the player swings out in the turns, a corner is a thud and dust but never costs health, and bodies, limbs and zombies in the way go to the side.
- **How much the arm takes** (`hole_of` in `wounds.gd`, `TEARS`): seven to ten hits of a pistol, three to five of a revolver. Before the holes in that arm got smaller, two shots cut the arm in half.
- **Getting loose:** the arm that has the boot is the answer (`lets_go_of_you`): the fist stays on the boot, the brute goes down on a knee, and no other enemy dares (`nobody_else`). Half of the brute's whole health (`FEELS`), five or six kicks (`KICKED`), two loads of buckshot, ice or a lost leg open the fist too, but then other zombies may come.
- **The end** (`slings_you`, `whirls`, `thrown`): once around by the leg and out over the edge. Without free room round the brute (`is_clear`), as in every building, and with a low view movement slider, the player goes over the shoulder. Before a grave the same throw ends in the grave. The rules of `doomed`, the hook and the friends are the same as after a heave.
- **While the player swings** `me.position` goes along (`whirls`), out over the parapet too, without a body to bump with. Whatever ends the swing has to put the player back onto the floor (`drops_you`, `drops_from_swing`).

## Getting loose

- **What works on the floor:** shooting the zombie or the zombie's arm off, V in the zombie's face (a bruise, never a hole: `bruise` in [wounds](wounds.md)), F on whatever the player can reach (or the glove over the floor, `reaches`), and the player's pockets.
- **Free** (`FREES`, `is_coming`, `gets_free`, `FREE_WITH`): when no zombie has the player's leg and no zombie is on the way to the leg for a moment, the player is up on one knee with some health, less each time.
- **Room to breathe** (`gives_room`): a zombie that stood over the player is thrown over, a tide is broken and no new zombie comes for a few seconds. Without that the player was dragged off again at once.
- **Off the crane's floor is the end** (`adrift`; the user, 2026-12-29: "theres no tower below me because the crane moved the floor", a "perma death"): from the start of that floor until the floor is back on the tower there's no wall, no window and no floor below. Before, the player slid down a wall of air into the floor below, climbed back up and met no enemies.
- **Never a routine** (`on_this`, `ENOUGH`): after twice on the same floor the zombies make the dragging short, so that the chain goes on with the fall.
- **The boot** (`loses_boot`, `PRINTS`): a zombie that the player gets off the leg keeps the boot, and the player leaves blood behind until a boss is dead (`pays_off`).

`--fight=brute_drag,dragged,boot` compares the fist and the long skids with a walker dragging the player. Only a brute spins the player in the air. The nose cracks without a chunk coming off.

A doomed solo throw lets go of a coat. Only a hand on the stone slips off the edge. Listen for `coat_release` in `--fight=dragged`.
