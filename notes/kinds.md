---
paths:
  - "game/leech.gd"
  - "game/stab.gd"
  - "game/maw.gd"
  - "game/crow.gd"
  - "game/flock.gd"
  - "game/floater.gd"
  - "game/downpour.gd"
  - "game/gargoyle.gd"
  - "game/rites.gd"
  - "game/revival.gd"
  - "game/feud.gd"
  - "game/orb.gd"
---

# Parasites, crows, the bloated, gargoyles, spitters, summoners and necromancers

- **Parasites:** from floor 4 some zombies are hosts. `die` calls `hatch` in `arena.gd` unless an explosion or shattering killed it, and the parasite counts in `alive` right away, or the floor would be cleared without it. It extends `enemy.gd`, so anything that finds zombies finds it, but it has no body parts: a new function in `enemy.gd` that touches `pieces` needs an empty one in `leech.gd`. That's also why its health hardly grows with the floors: zombies die of what they lose, so nobody notices how much health they have on floor 100, but a parasite there couldn't be killed at all (the user found it). Blades and the bow's chain cut it in two whatever its health is (`halve`): across between two links, or lengthwise from above. On your face its `body` hangs on the camera while the node itself stays in the world. `struggle` in `player.gd` is ripping it off, and then you hold it by the neck and kill it with a knife (`stab.gd`; `hands_full` in `player.gd` is true the whole time). All that time nobody else can hurt you (`holds.gd`; the user), and its own bites never kill. It rears up, and that's when one tap of F counts: too early, too late, or you get knocked down, and it's alive on the floor with a third of its health gone. The user wanted it timed, but never to have to hold F, so mashing on from ripping it off isn't "too early" (`STILL`). Then one of two things happens (`ENDS`, half and half, the user's idea): the knife down its throat and twisted, or five fast stabs in the belly while it lies across your hand (`cradle` in `leech.gd`), and it flinches less and less. You toss it underhand (`TOSS`), your hand going down, up and on with it. The knife kills it whatever its health is. In your hand it's a chain of links with real weight (`dangle`), and when it's dead it stays in one piece (`drop_dead`; `string_up` pulls the links together first, because your fist keeps its head further from the rest than it's long). Its mouth (`maw.gd`) is made of blocks as big as those of a zombie's face right in front of you, like everything that fills the view: it was smooth once, and the user hated it. No two parts of it move exactly alike (`roll` gives each bite its own order around the lips), because as one it looked like a machine. What makes it frightening is movement: `unfold` opens it during the leap, `chew` moves all of it, it comes at your eyes and shuts out the light with each bite (`dim` in `city.gd`, which leaves the F key readable), and its lips come off one by one as you pull (`COMES_OFF`). After that nobody gets at your face for `REST` seconds: the others go round you, out of reach (`waits`), because a nest of them used to be impossible to fight off.
- **Crows** (`crow.gd`) extend `enemy.gd` and, like the parasite, have no body parts. Their `position` is `MID` below the bird, because every gun and effect aims at a zombie's chest; keep that for anything else that flies. They don't use `path`: above the walls nothing is in their way. Below that they fly through nothing, walkways and railings least of all (the user): `finds_way` looks once for a place to hang with a clear way to your eyes, from the open side if there's steel over you, and now and then one lands on that steel instead (`roost`), looks at you through it, hops to its edge and drops in from there. They warn first (`hover`: down in front of you, screeching), dive only from where you're looking, and one at a time, two from floor 9 on, with a few seconds in between (`flock.gd`; the user had too many of them, too fast), because nothing may hit you from behind without a warning. One you haven't been able to see for `STRAY` seconds comes in from the sky again, or it would block the next floor. They have no nodes to look at: each works out where its parts are (`pose`, into `placed`) and the flock draws them in one call for each kind of part. From further away they're drawn lighter, or they'd be black on black.
- **Floaters** (`floater.gd`) are ordinary zombies with every body part, until they're full (`air`) and `floats()`: then their own movement takes over, and anything that would make them walk, crawl or fall over only pushes them (`drift`). Everything else, from the grave to the ragdoll, is `enemy.gd`. The point is where they are when they burst: a shot in the belly makes a hole that pushes them away, enough of them burst it (`go_off`), and the acid (`downpour.gd`) kills whoever is below, you too. Over you it bursts by itself after `FUSE`. A deadly headshot empties it instead (`leaking`), so there's a safe way when it's already above you. Emptied ones (`empty`) can be raised and then only walk. In a KABOOM it burns up without raining on you. `together` in `arena.gd` says how many of a kind come at once.
- **Gargoyles** (`gargoyle.gd`) are zombies with every body part, plus wings. `mood` says what they do; only on `ground` does `enemy.gd` move them. While you look at one on its wall (`is_watched`) nothing about it may move, not even its wings: that's the whole fright. It always warns you before it dives (`WAKES`), longer when you aren't looking. `crust` takes all damage before `health` (and hardly grows after floor 15: zombies up there die of what they lose, but stone can't lose anything, and one on floor 102 couldn't be killed), and `shed` swaps every part for its raw twin (`gargoyle_raw` in `bodies.gd`), so don't carve it before that. `pick_perch` finds the walls around you; without any it stays on its feet, so it can't keep a floor from ending.
- **Rituals** (`rites.gd`, both use `casting` for how far along they are): a summoner sets `frenzy` on every living zombie, a necromancer puts bodies that `can_rise` back together piece by piece (`revival.gd`), then calls `rise_again`. Everyone gets some kind of head back (`patch_head`), because the user wants headshots to work on them. Any hit calls `spoil`. They keep away from you while there's something to do, but come within `CORNERED` and they turn on you (`turn_on_you`; the user). The raised keep every hole and stump. A severed limb knows whose it was (`of` and `pieces` in its meta), and flies back on if it still lies about.
- **Friendly zombies** (`feud.gd`; `raise` in the console): three get up when the player lifts the necromancer's staff (`staff.gd`), bodies that lie near first, and the rest dig themselves out. Always exactly three, the user wants that. They go for the nearest enemy, and an enemy that meets one fights that instead of the player (`angers`): both have a `feud`, whose `step` runs instead of their own way of hunting. Between fights they come along with the player and never stand in the way.
  - **Friendly zombies stay with the player until enemies kill the friendly zombies** (the user: the player has earned the friendly zombies), also on the next floors. A friendly zombie follows the player up the stairs (`comes_along`), the closing steps lift a friendly zombie that still stands on the steps (`lifts`), and a friendly zombie that came too late, fell, or whose player got to another floor in any other way digs out of the ground near the player (`digs_out`). A KABOOM kills friendly zombies, and when the run ends the friendly zombies fall apart. A friendly zombie is never in `alive`, so no floor waits for a friendly zombie.
  - The user wants them told from enemies at a glance, also in a crowd and in the dark: green eyes, a green light, green stitches at every joint (`marks`).
  - They're in the group `allies`, not `enemies`, on no collision layer, and not in `alive`. So nothing aims at them, no shot, blast or drone hurts them, no bell or tide counts them, and they never keep a floor from ending. Anything new that looks for enemies leaves them alone by itself.
  - Only enemies hurt them (`takes`), and they lose flesh until they fall apart. When the floor is over, or the player leaves it or dies, they stop, look at the player and fall apart (`bye`).

- `--fight=spat,ridden` puts a walker behind the dodge. Acid hisses on the victim. A mouth under a parasite tries to cry out with each bite.

- `--fight=roost,crow` compares a crow on the steel overhead with a dive. The claws and folded wings on a landing reach friends too. Only a dive gives the warning.

- The high breath and ring in a friendly voice come from the staff. Keep `friend_voice` out of `APPROACH` so the player can still tell when an enemy comes up behind.

## Files

| File | What it does |
|---|---|
| `game/maw.gd` | The parasite's mouth up close: lips, fangs, rings of teeth, throat, tongue, claws and spit, and the blood that sticks to your eyes. |
| `game/crow.gd` | Carrion crows: circling, diving, being shot to pieces, and what they're built from. |
| `game/flock.gd` | Draws all crows at once and decides which one dives, and when. |
| `game/floater.gd` | The bloated: fills up with gas, floats after you, bursts. |
| `game/gargoyle.gd` | The statue on the walls that moves when you look away, dives at you, and is raw flesh under its stone. |
| `game/downpour.gd` | The acid that comes out of it, and the pool it leaves. |
| `game/leech.gd` | The parasite that gets out of a dead host, and sits on your face. |
| `game/stab.gd` | Killing that parasite with a knife once you've pulled it off: the moment to tap F, the two ways it dies, and what your hands do. |
| `game/orb.gd` | Spitter acid. |
| `game/revival.gd` | How a body is put back together: the spiral, the pieces slamming into place, the stitches. |
| `game/feud.gd` | Zombies that fight zombies: raising three friendly ones, what tells them from enemies, whom they go for, and how they end. |
| `game/rites.gd` | Summoners and necromancers: what they wear, their rituals, and the light that shows who they're working on. |
