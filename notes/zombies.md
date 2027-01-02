---
paths:
  - "game/enemy.gd"
  - "game/deaths.gd"
  - "game/getup.gd"
---

# Zombies: how zombies walk, lose the player, die and get up

`enemy.gd` is every enemy: the states, the walk, the blows, the health. Most kinds extend `enemy.gd`. Give bodies weight, hands that hold on, and something different for each zombie: plain boxes that slide or wobble won't do.

## Files

| File | What the file does |
|---|---|
| `game/enemy.gd` | Zombies. `KINDS` has health, speed and points. |
| `game/deaths.gd` | How enemies die: on both feet, half out of the grave, off the tower, in a KABOOM. And how bodies go away. |
| `game/getup.gd` | Getting off the floor, depending on how the zombie lies. |

Other notes: [wounds](wounds.md) (losing parts, blades, blood, organs), [thrown](thrown.md) (ragdolls and throws), [bodies](bodies.md) (looks), [dodge](dodge.md) (dodged blows, and how much room bodies take), [brute](brute.md), [shock](shock.md).

## The rules here

- **Call the enemy's own function**: `wounds.gd`, `blades.gd`, `ragdoll.gd`, `deaths.gd`, `revival.gd` and `orb.gd` hold static functions that take the enemy, so that no enemy needs one more object. Where a boss, a parasite or the heap does the same another way, or `arena.later` calls by name, `enemy.gd` has a function of the same name, one line at the end. Always call `e.pop(1)`, never `Wounds.pop(e, 1)`, or a boss bursts like a zombie.
- **What runs for every enemy in every step stays in `enemy.gd`**: Godot is slower at reading another object's variables.
- **A new name in `enemy.gd`**: many scripts extend `enemy.gd`, so look for the name in all of the scripts first. A clash only shows when the scripts are compiled.
- **A new function that touches `pieces`** needs an empty one in `leech.gd` and `crow.gd`, because parasites and crows have no body parts.

## States and joints

- **States** (`enemy.gd`): rising, frozen, held, pinned, thrown. Held, thrown and dead zombies are ragdolls (`limp`, see [thrown](thrown.md)). `is_busy` lists what does the step instead of the usual hunt: a ragdoll, a fist, the current, an edge, ice, getting up.
- **Pieces**: a body has 11 jointed pieces (listed at the top of `enemy.gd`; `ON` says what hangs from what), the ram 12 and the hurler 15. `own` is how many pieces an enemy was made with, and only halves come after the first `own` pieces.
- **Second pair of arms** (`move_spare` in `hurler.gd`): the line to friends carries 11 poses, so the hurler works out the second pair of arms from the rest.
- **Posing joints**: joints are posed every frame. `turn` and `bring` move a joint, `reach` puts a hand or foot on a spot by bending the elbow or knee. The movements are `walk`, `crawl`, `climb` (out of the grave) and `hit_out` (a blow, which lands at `WIND_UP`).
- **Nobody turns while an arm goes through the earth** (`grips`): the enemy turns to the player at once below the floor (`turns_below`), holds still until the hands let go of the edge, and then turns on. With a body that turned all the time the arm was dragged half a metre through the earth.
- **An enemy with a separate `climb` needs separate `grips`** (`ram.gd`, `hurler.gd`, `tailor.gd`): when only the `climb` of `enemy.gd` turned, three bosses came up, roared and bowed with the back to the player (2026-12-31). The suite `buried` asks each boss.
- **One shoulder goes up for the hand that reaches out** (`strains` in `climb`): with level shoulders the elbow stayed under the earth and only a stump trembled. The elbow bends forward and hardly sideways, or the thick arm of a brute twists in the hole.
- **Posing the upper body** (casting, dying, burning) comes after `walk`, or the walk turns the joints back.

## Walking

- **Weight** (`walk`): the weight goes over one leg before the other leg lifts, and hips, chest (`trunk`, a spring) and head follow.
- **Feet that stay put** (`tread`): a foot or fist has a spot on the floor (`spots`), leaves the spot for part of each step and lands where the foot will be needed, which calls `foot_down`. `on_sole` keeps the toes or heel on that spot. `footing` in `test_gore.gd` measures how far feet slide.
- **Near and far** (`CLOSE`, `shamble`): only within `CLOSE` of the player do the feet stay put. Further off zombies walk the cheap way, every second or third step, because a crowd is 30 and more. Keep that split, and measure after a change.
- **No two zombies walk alike**: `lame`, `stiff`, `broken` (neck), `jerky`, `sway`, `carry`. Zombies hurry, dawdle and stop to listen (`be_moody`) without being slower on the whole.
- **In a crowd** (`jostle`): zombies knock shoulders and turn sideways to get past other zombies. Zombies trip over bodies and find the balance again (`stumble_on`), and feel along walls (`wall_at`).
- **Dead stops** (`unsticks` in `ways.gd`, called in each step of every enemy and of the player; 2027-01-02): where the floor meets the end of a railing or a fence, Godot (`floor_block_on_wall`) now and then stops a body dead and puts the body back. The next step begins at the same place to the last digit, and the same thing happens again, for ever. One walker of 600 stood there for good, and the player in one pass of 1500. After a dead stop the next step slides freely.
- **Nobody climbs over the edge into a thing** (`is_taken` in `ways.gd`): an enemy landed inside a stand that isn't on the map.
- **Crawlers** (`crawl`) prop up on the arms and haul: the hand stays planted while the body lurches past the hand. Lying flat with waving arms looks like swimming. Crawlers should be common: legs are shot off, some zombies that should have died lose the legs instead (`clings_on`), and some rise without legs (`LEGLESS` in `arena.gd`).

## Which zombies come, and zombies that lost the player

- **Rare zombies** (`RARE` in `arena.gd`): from which floor, how often one more, and how many at most. Rare zombies are spread over the wave and none are left out. Crows, floaters and gargoyles don't come on boss floors or inside.
- **An enemy that has lost the player** (`goes_under`) goes into the ground after `LOST` seconds and comes out where the way on foot is short (`way_back` in `ways.gd`): the nearest grave as the crow flies may be 46 m of walking.
- **A long way round isn't lost** (`nearest_way`, `find_way`): seconds in which the enemy's way gets shorter don't count, or the enemy goes under again and again. Never give the last enemy a shorter time than `LOST`: with 6 seconds the last enemy kept away from the player for up to two minutes.

## Dying

- **Last moments** (`last_moments` in `deaths.gd`, `lingers`): most shot zombies stay standing for a moment and only then go limp. `DEATHS` has the ways: to the knees, stumbling back, spinning, walking on without a head, and running about in flames in a KABOOM.
- **During the last moments** a dead zombie has no `parts`; `limp` ends the last moments. Zombies killed by an explosion and crawlers skip the last moments, and a cut through the body (`slice`) ends the last moments at once.
- **Killed halfway out of the grave** (`torn_out`): what is still in the ground stays there. With the chest still in the ground, whatever sticks out bursts.

## Getting up

- **Why** (the user: zombies stood up "like a lifeless pencil"): getting up (`getup.gd`, `rouse` in `enemy.gd`) is a chain of poses with a time each, picked by how the ragdoll lies: belly, back, side or sitting, with runners quick and crawlers short. Hands and feet are planted and the hips go over the hands and feet.
- **A new pose** is a new line among the constants in `getup.gd`, and a name in the lists in `_init`.
- **Order** (`stand` in `ragdoll.gd`): the zombie is put where the zombie's feet will be, facing the way the zombie will get up, while the zombie's parts stay where the parts lie. So the `getup.gd` object must be made before `gather`.
- **`stand` with a time** is the plain way: the parts only swing back into place. Only for zombies that a necromancer has put together already.

## Sound

- Pass the enemy as the source of a voice. The head mesh faces local −Z, as `mouth` shows. The voice belongs to the arena so freeing the zombie leaves the end of the cry.

- **The burning cry** belongs to the zombie (`fire_cry`). A floor change can free a burning zombie before `limp` has time to stop the cry. Keep the voice at the chest in world coordinates.
