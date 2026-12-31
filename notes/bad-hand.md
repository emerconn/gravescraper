---
paths:
  - "game/rot.gd"
  - "game/lefty.gd"
---

# The left hand goes bad, is sawn off, and crawls along

Idea 5 of issue 84. In the console: `hand bad`, `hand off`, `hand back`. Suites `rot`, and `hands` with a friend.

## Files

| File | What the file does |
|---|---|
| `game/rot.gd` | The infection (`me.rot`): which bite, how far the veins are, what the hand does, the saw, the stump, the medicine. |
| `game/lefty.gd` | The hand on the floor: following, strangling, tripping, fetching, fooling about. |

## The hand on the arm

- **Only a bite into the left hand** (`bitten`, from `hurt` in `player.gd`): while the hand holds a zombie off (`limbs.gd`), or while the mystery box has the arm. From floor `FROM` on, by chance (`ODDS`), and never for `RESTS` floors after medicine.
- **In suites no bite goes deep** (`chance`, set in `test_fps.gd`), but for `rot` and `chaos`: the suite `box` failed now and then, because the box bit and the hand acted in the middle of the next check.
- **Black veins** (`dress`): from the wrist to the elbow to the shoulder (`CLIMBS`), and with each stage the hand does something more often (`EVERY`).
- **What the hand does** (`DEEDS`): waves (enemies near by hurry), pulls the trigger, pulls the barrel aside, goes for the player's throat, or takes an enemy by the throat. The hand twitches first (`TWITCH`), and V slaps the hand down.
- **Never the player's life, and never control for long:** the deed is a hold (`bad` in `holds.gd`) that leaves walking, looking and shooting. The hand only begins when nothing else has the player and no reload runs.

## The saw

- **F kept down, with nothing there to take** (`saws`): the player always has the knife of `stab.gd`. Letting go stops the saw, and the cut stays. The saw costs `HURTS` of the health and never the last of the health.
- **Or medicine** (`heals`, from the cabinet in `shop.gd`): cures a bad hand, or sews a hand on again, also with full health. The seam stays for the run.

## One hand

- **The hold `handless`** is as strong as a club, so nothing of that kind can be taken (`HANDS` in `grabs.gd`), and whatever is stronger (the edge, a railing, a parasite) borrows the arm. `step` takes the hold again afterwards.
- **Long guns** hang from the right hand as with any busy left hand (`onehand.gd`), and for a reload the gun lies across the stump (`props`): the same `cradles` and `gun_at` as with a brute's arm in `graft.gd`.
- **No glove on a stump** (`hides`): every left hand there is, on the gun, free or before the eyes, is hidden after the arms are drawn.

## The hand on the floor

- **No fingers**, as everywhere: a glove that lurches (`lurch`), with a wrist, a bone and the veins.
- **A friend with a will** (`wants_more`): first an enemy that crawls, then now and then a walker's ankle, then ammunition for the gun in the player's hands out of the dead. Else the hand stays ahead of the player on the left, where the player sees the hand, and fools about.
- **No floor waits for the hand, and nothing hurts the hand.** After a fall, or on another floor than the player for `LOST` seconds, the hand digs out of the ground near the player (`returns`).
- **Friends** get the stage of the arm in three bits of the byte that says who hangs from an edge (`snap` in `mate.gd`), and the hand among what the player has in the air (`AIR`).

`wrist` records the twitch and the whole cut. Depth selects cloth, flesh or bone and raises the pitch and force of each stroke. After the break, the little glove sounds come from the floor.
