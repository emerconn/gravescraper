---
paths:
  - "game/worm.gd"
  - "game/worm_look.gd"
  - "game/tunnel.gd"
  - "game/gullet.gd"
  - "test/test_worm.gd"
  - "test/test_worm2.gd"
---

# The worm eats through the tower and leaves tunnels

Idea 9 of issue 84 (the user, 2026-12-29): "A worm as thick as a tunnel eats through the tower, through walls and floors, and leaves real tunnels behind." To try: `worm` in the console, on any floor without a rig or a crane, and `worm floor` for the next floor with a worm.

## Files

| File | What the file does |
|---|---|
| `game/worm.gd` | When the worm comes, the way of the worm, what the worm eats, how the worm is hurt, and the end of the worm. |
| `game/worm_look.gd` | What the worm looks like: rings, mouth, teeth and arms, and where each part is on the way (`Way`). |
| `game/tunnel.gd` | The holes in the floor, the tubes underneath, the round doorways in walls, and the column that leads up. |
| `game/gullet.gd` | The player inside: sliding down a tunnel, climbing up a column, or swallowed. |

## The rules here

- **No floor waits for the worm.** The worm is no enemy: nobody counts the worm, every pass ends by the clock (`moves`), and a pass without a possible way is left out (`seeks`).
- **What decides anything** (when, which way, the death, the way up) runs in the game that leads. The way is worked out from three places and a direction (`route`), so friends are told only `comes`, and see the same worm eat the same walls.
- **Walls and holes of a pass** are done with `arena.quiet` on, because every machine does the same.
- **The big moments cost next to nothing**: the shapes are made when the floor begins (`Look.prepare`), and the tube is hung under the slab three seconds before the hole opens (`digs`).

## When

- **Which floors** (`is_due`): one in each six floors from floor 9 on, by the tower's seed, never with a boss, a rig, a crane, a slab overhead or a job.
- **Which moment** (`wants`): in the middle of a tide that is all here, so that the worm eats a crowd, or in a lull. `stage.gd` knows the moment as `worm`.
- **How often**: two to four times. `made` remembers passes and health for a player who falls down and comes back.

## The way

- **Two ways in**: up through a hole, or over the parapet and through the windows. Always out through a hole in the floor.
- **Holes** (`may_open`) take four cells of open floor, and everybody has to get around the hole close by (`goes_round`), so no hole cuts a floor in two. At most `MOUTHS` holes on a floor.
- **The way leads past the player** (`tries`), further away the longer the search takes, and never through shops, medkits or walls that may not fall.
- **A wall on the way** loses every block within the reach of the worm (`gnaws`, `pierces` in `holes.gd`): straight sides, round overhead. The rest of the wall stays up over the way, as long as the blocks hold on to the walls beside. A piece overhead only stays beside a wall that stands on the floor, or two pieces held each other in the air. `through` in `holes.gd` has the cells where everybody walks although a piece of wall is overhead: the map says `.` there, and `kind` says `#`.
- **Dead trees, bones and lights in the floor** on the way break (`tramples` in `clings.gd`): the worm once went through a tree, and the tree stood there as before. A landmark is part of the `litter` of the cell for that.
- **`arch`** puts rubble and slime on both sides of such a hole.

## Tunnels

- **A hole** (`mouth`) takes four cells out of the slab (`Wreck.cut`) and is written into `Wreck.list` like a boss's damage. So remembered floors and friends who come late have the hole, too. The tower of the city gets a shaft there (`stands_up` in `city.gd`), or the player would look onto the roof of the tower.
- **A fence keeps enemies out**, and a player on foot is an exception from the fence (`lets_in`). For the iron coffin a hole is a shaft (`falls_down_shaft` in `overboard.gd`): the coffin teeters, and falls through to the floor below. On the way down through the tower the fence holds the player, too.
- **Enemies climb out** of the holes with every tide: in the open the edges of a hole are edges like any other, inside `rims` adds the edges. `is_rim` says that no parapet stands there.
- **Several floors**: the floor that a tunnel leads down to has a hole as well (`goes_on`), and the floor above the worm's floor has a way up again (`leads_up`). `is_due` takes floors first that a tunnel can lead up from: not under a rig, a crane, a slab or a boss.
- **Down**: the player slides (`slides`) and arrives with `drops_in` of `last.gd`, awake and nearly unhurt. The floor below stays hidden until then (`shows_below` in `gullet.gd`): that floor is built right across the tube, and the player fell through a black ceiling and saw the whole floor for a moment (the user, 2026-12-31). That is not one of the falls that cost health.
- **Friends go down together** (`waits`, `steps_in`, `all_in`): each player hangs in the mouth of the tunnel, 3.6 m down, or a friend who jumps in would be pushed aside (`elbow` in `coop.gd`). When all are in, the player who leads sends the note of the floor below, and `together` in `last.gd` brings everybody to the same floor. `fellows` has to be set, or the game was over at once. After 14 seconds, or with Space, the player climbs out.
- **With friends the hole of the player who leads decides** where the hole in the floor below is (`under` in `gullet.gd`). Two friends in two holes once made two different holes below.
- **Never on floor 1**: no floor is below, and a player who jumped into a hole there broke the game (`calls`).
- **Up**: on the cleared floor a column stands under a hole in the next floor (`column`). When the player chooses the other floor, the hole flies off, and the column is built again (`looks_anew`). On each floor the search for a place begins anew: the search once went on where the search on the floor before had ended, and three of five floors had no column.
- **The hole of the floor overhead has no tube** until the player is there (`is_here`, `deepens`), or the tube would hang through the player's floor.

## The player and the worm

- **Swallowed**: 5 seconds in the throat, which hangs 5 m under the floor, away from every hole (`apart`). Beside a hole the shots met the wall of the tube. The sea of clouds around floor 12 goes right through there, so `clouds.gd` hides the sea while the player is in a tunnel or in the throat. Shots count, and so do five blows with V, also without bullets. The player comes out of the side of the worm, and the worm leaves the player alone for a moment (`spares`), or the same worm swallowed the player again at once. Too late means the end for a player alone. Friends find the player on the floor with no health.
- **The flank** throws the player aside, near the edge also over the parapet (`shoved` in `edge.gd`), and never into a wall (`move_and_collide`).
- **Who is eaten**: every enemy, also a brute. Bosses, giants and enemies who carry something are thrown aside.
- **The iron coffin** holds the worm by the mouth for a moment (`GRIP`, `held` for friends), and the mouth is soft.
- **Soft skin** (`is_soft`): between the plates every shot counts, on a plate an eighth. The mouth counts double. A warhead down the throat kills the worm.
- **The death** (`bursts`, `spills`): blood rains like after a boss, and out come bullets, the money of the eaten, an executioner's axe, and up to five eaten enemies.
- **A friend who joins while the worm is on the way** is told the way and how far the worm is (`state`, `hear_state`), and sees the rest of the pass. Before, the friend had no hole and whole walls where the others had none. The suite is `amid4`. The worm of that friend waits until the walls are ready (`is_ready` in `holes.gd`).

## Tests

- **`mistakes`** (`test_worm2.gd`): on five towers the player dies beside the worm, falls off, uses the zipline hook, jumps floors with the console from the throat and from the tunnel, meets a KABOOM and the bell in the throat, and so on. Afterwards the count, the place of the player and the end of the floor have to be right. **`robot`**: a bot climbs in two towers while the worm comes again and again.

- `worm_bore` follows the cracks two metres below the player. `worm_maw` follows the mouth until the dive or death. The throat grinds only during the hold, with a double beat on each contraction.
