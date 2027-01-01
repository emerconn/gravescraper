---
paths:
  - "game/edge.gd"
  - "game/wrist.gd"
  - "game/hook.gd"
---

# The edge of the tower: the player goes over, hangs by one hand, and gets up again

The player only goes over the edge on purpose or when something big hits the player, always catches the edge, and always sees the catch. Enemies at the hanging player: [tread](tread.md). Leaning out, and pushing enemies over: [brink](brink.md). What comes after the hand slips: [falling](falling.md).

To try: `edge` in the console (`edge 1`: from the upper walkway of a rig, `edge -1`: from the lower walkway). For the hook `give hook`, `edge`, then `fall`.

## Files

| File | What the file does |
|---|---|
| `game/edge.gd` | The player goes over the edge of the tower and hangs there by one hand: what takes the player over, the catch, the grip, going along, climbing up, swinging up, letting go, falling. |
| `game/wrist.gd` | The player's hand round the wrist of a friend who hangs there. |
| `game/hook.gd` | The zipline hook: the right moment for F, the shot, the rope that yanks the player up, and what the launcher and the claw look like. |

## The rules here

- **Never over the edge by accident:** never by a step, never by the player's own gun, and by a dodge only when the player looks out over the edge (`MEANT`); otherwise the stone holds the player with a thud (`holds_you`). Being pushed over by accident would be hated.
- **Where the player is** (`me.position`, `eyes`): while the player hangs, `me.position` stays on the roof, right inside the edge and without a body, so paths, maps, shops, light and friends work as always. Only `eyes` is out there, and the player's arms, gun and legs hang from `eyes`. Use `me.camera` for where the player really is, and never set `head.position` elsewhere while `edge.how` isn't empty.
- **A push has to add to `me.velocity`** (`watch`, `HARD`, `yours`): whatever hits the player hard only adds to `me.velocity`, and `watch` takes the player over. Code that moves the player on purpose calls `edge.yours()` afterwards, or the movement counts as a blow.
- **Lamps on the parapet** have no shape to bump into. Whatever puts a player or a zombie on the edge, or takes a player or a zombie over the edge, asks `post_by` in `builder.gd` first (`look_at_edge` and `has_room` in `edge.gd` do, and `look_at_edge` in `brink.gd`).

## Over the edge

- **The fence** (`FENCE`) is still there and only stops steps.
- **What takes the player over** (`watch`, `shoved`, `blast`): a push of more than `HARD` that isn't the player's own movement; whatever calls `shoved` (a big blast, a friend's sprint, the wind of a KABOOM); a jump or a dodge towards the edge; and sliding down a floor that drops, with nothing to hold on to. A small explosion only makes the player sway.
- **Where an edge is** (`find`): `find` says whether there's an edge that way with nothing but air behind the edge: a parapet, a gap, a window, a walkway of a rig, a hole a boss tore.
- **Vaulting on purpose** (`vault`): Space against the parapet, also from a standstill and backwards.
- **The catch** (`catches`, `faces_hand`): the player's eyes are turned to the hand, which hits the stone, slides (`SKIDS`) and holds.
- **The short scene after the hand holds** (`scene`, `SCENE`; issue 41, the user): the player sees the hand grab the stone, then looks down past the boots to the street, then up to where the enemies come from, and the tag says the way up. The next scenes of a run go faster (`again`).
- **The scene never costs the player anything:** grip and health stay, and no enemy begins to stamp or to grab a leg. A shot, a key or a mouse move ends the scene at once. The view movement slider scales the look down, and at nothing there is no scene. More urgent tags (a boot over the hand, an enemy on the leg) come before the way up.

## Hanging there

- **The arm** (`hangs_at`): the player's eyes go round the shoulder of the hanging arm, so that arm is always as long as an arm. With the wall on the right the arm would go right through the player's eyes, so the player ducks under the arm there (`from_shoulder`, `DUCKS`; the user, 2026-12-31: "im able to look through my arm"). `limbs.gd` asks the same function.
- **The grip is only shown, never written** (`grip`, `seen_grip`, `worn`, `spent`): the glove slides off the stone in jerks, the player sinks, grit falls, the world gets quiet and the player's heart pounds. In the last third (`LAST`) the glove turns sideways and the wrist comes out of the sleeve.
- **What costs grip** (`LASTS`, `KICKS`, `COSTS`): hanging still takes some 20 seconds. A shot costs what the gun kicks, and each zombie on the player's leg costs as much as hanging does.
- **The light from below** (`glow`) is the light of the street: without `glow` nobody could tell a black boot from the night.
- **The tag** (`says`, `TEACHES`) stays out of the middle and says each thing only until the player has done that thing twice.
- **Pay** (`owed`, `paid`): what the player earns there is paid when the player is up again, without any text in the view.
- **In the menu, with friends** (`away`): nothing happens to the player.

## Up again

- **Space always counts** (`wants_up`, `UP_WAITS`; the user): whatever of W, A, S and D the player holds down, and also while the hand is on the way to the next hold. `wants_up` remembers Space and stops the hand from going on.
- **With nobody near** (`pull_up`, `rise`): the player climbs, and for the first second and a half nobody hurts the player.
- **With a zombie waiting** (`expected`, `swings_up`, `winds`; the user couldn't get back up through a crowd): Space swings the player up over the waiting zombies. The player kicks off the wall, out over the street on one arm, over the stone boots first (`goes_over_enemies`, `vault_over`), and down among the zombies on one knee. The landing throws every near zombie to the floor or off the roof and gives the player a few seconds (`gives_way`, `CLEARS` in `flight.gd`).
- **The swing always works,** whatever zombie stands on the player's hand or hangs on the player's leg, and costs some grip (`SWINGS`).
- **Nothing turns the player on the way** (`keeps_looking` in `flight.gd`): the player looks where the player looked before, and goes that way if that way is back in. Not a turn to the enemies: the user noticed at once, "i should just look and go wherever i am facing".

## Letting go inside the tower

- **C lets go** (`drops`, `below_hand`, `in_shaft`) while the player hangs over a shaft. The user: on a walkway the player must be able to let go and fall, on the outside of the tower never. A tag says what is under the player.
- **A walkway below** catches the player without damage.
- **No walkway below** (`drops_in` in `last.gd`): the player falls down the shaft, breaks through the ceiling of the next floor and lands on one knee, `DROP` health poorer, awake and armed, with the sodas kept. That fall doesn't count towards the falls that end a run, and the view stays where the player looks.
- **With friends only a walkway counts,** because a floor changes for everybody together.
- **Over the drill of an oil rig C is the last fall** (`well` in `last.gd`; the user, 2026-12-29: the pipe goes straight down through the building, so landing on the next floor made no sense). The tag says that the shaft has no bottom. The pipe and the rings throw the player about (`tumbles`), and only the zipline hook helps.
- **While the tower comes down** (`collapse.gd`) C lets go of any edge, because falling is a way down too.

## A friend's hand (`wrist.gd`)

- **F at the edge:** the helper lies over the stone, head out over the street, and looks into the hanging friend's face.
- **Who decides** (`sure`, `ANSWERS`): the machine of the player who hangs says where the hand is and does all the counting. The helper's machine only says take, let go, or torn away, and has to get an answer, or there's nothing in the helper's hand.
- **Hammering F never lets go** (`loosens`, `OPENS`): people hammer F when a friend hangs there. Only F kept down for a second, after F has been up once, opens the helper's hand, and the hanging friend feels the hand opening (`WARNS`). Then the helper looks after the falling friend.

## The zipline hook (`hook.gd`, issue 42)

- Only `opens` plays the bright `zip_ready` snap. Early F presses the stop. A missed window drops the latch before the next snap.

- **A place just for the hook** (`has`; the user, 2026-12-29: "the zipline should not consume a 3 or 4 spot"): never in a pocket, and one hook at most. Sold after floor 6 (`UNLOCKS` in `kit.gd`), and `kit.add("hook")` and `kit.full("hook")` know the separate place.
- **Without a hook nothing changes:** the user wants falling and coming in through a window of a lower floor exactly as before.
- **One tap of F at the right moment** (`aims`, `OPENS`, `LASTS`; the user's idea, the feeling is from `stab.gd`): the launcher comes up into the left fist and sways in the wind. Soon the launcher comes to rest on the ledge for half a second: the claw spreads, glints and clicks. The tag says what to wait for, and then F.
- **F before the moment costs nothing, and the moment comes again and again** (`aims`, `AGAIN`) for as long as the rope reaches the ledge (`ROPE`): three times in a long fall. The rope is so short that a player who misses all three can still brake into a window; with 85 m one in six hit the street. F held down fires at the first moment. Before 2026-12-29 a player had two tries, and the user, who hammered F, was "too early" twice and thought the hook was broken.
- **As long as the hook can help, F is the hook's and not the glove's** (`busy`, `drags_hand` in `last.gd`), also at the wall. Further down the launcher goes away, and F is the glove's again.
- **When the hook can't help** (`helps`): down a shaft with a floor below, when all friends fall together, while the tower comes down, and when the zombies threw the player off (`last.doomed`). While an enemy clings to the player the launcher stays down, and comes up once the enemy is off (`hand_free`).
- **Never a moment that comes too late** (`time_left`, `plans`): in a fall that is soon over (the short fall with friends, a fall with no window left) the moment comes sooner, and none comes once the ledge is further than `ROPE`. The last fall doesn't end while the claw flies.
- **What the hook does** (`fires`, `step`, `arrives`): the claw bites the ledge the player fell from, the rope stops the fall and yanks the player up along the wall. From the edge on the way is `goes_over_enemies`, only `higher`.
- **Order of calls:** `fall` in `edge.gd` asks the hook before `last.gd`, so the hook also works in the short fall with friends.
- **On the display** (`paint_side` in `hud.gd`) a smaller tag with F, a little above the pockets, dim until the player falls.
- **Dead tree**: SPARE CLAW leaves the hook after the first shot (`spent`), LIKE A COMET makes the landing a blow (`comes`).

## Sound

- `--fight=ledge` follows the glove. Keep the slap and grit on Contact while the roof goes dull. The 240 ms before the shoulder takes the player's weight belong to the slide. The wind under the player's boots (`ledge_wind`) lasts only while hanging.
- `--fight=shaft,deck_drop,ledge` checks both voluntary drops on floor 3. C releases the palm deliberately (`palm_free`). The grate rings on landing, or the air rushes past before the ceiling breaks. Save `glove_off` for a failed grip.
- When the glove comes off, the roof wind falls away. `last.gd` brings up the wind of the fall.
- `--fight=vault` follows a swing up.
