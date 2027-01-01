---
paths:
  - "game/mech.gd"
  - "game/mech_look.gd"
  - "game/vise.gd"
  - "game/pane.gd"
  - "game/overboard.gd"
---

# The iron coffin: a walking machine around the player

The player throws a flare, the iron coffin comes down from the sky, and the player climbs in (`give mech` in the console). `player.suit` is the coffin the player is in, or null. **Anything new that moves the player, takes hold of the camera or hurts the player other than through `hurt` has to ask for `player.suit`.**

## Files

| File | What the file does |
|---|---|
| `game/mech.gd` | The iron coffin the player climbs into: coming down, getting in and out, walking, cannon, fist, jets, what the coffin takes and how the coffin blows up. |
| `game/mech_look.gd` | What the iron coffin is made of, inside and out, painted block by block. |
| `game/vise.gd` | What the iron coffin's claw does to an enemy in the claw: lifted before the glass, crushed notch by notch, or a brute's arm or head. |
| `game/pane.gd` | The iron coffin's glass: how thick the glass is, scratches, dust, rain, breath, cracks, blood that runs down, and what the glass reflects. |
| `game/overboard.gd` | How the iron coffin goes over the edge of the tower: teetering, falling, the door that the player kicks open, and the street. |

## The player inside

- **Who moves the player** (`drive`): `drive` runs instead of `_physics_process` in `player.gd`, and `show_at` draws the coffin for the frames in between.
- **`hands_full` is true the whole time**, so no gun, shop, pocket or attachment does anything.
- **There are two levers, so two hands**: `boarding` frees whatever the hands still held, or a third hand stops `show_at` with an error in every frame.
- **What would hurt the player** goes to `hit` (the coffin's hull), a parasite `splat`s on the glass, a KABOOM is `rocked`, and nobody knocks the player over.
- **Fuel** (`LASTS`) only burns while there's an enemy to fight.
- **What the levers do** stays on the display as long as the player is inside (`paint_levers` in `hud.gd`; the user).
- **F gets out** and leaves the coffin standing, open, for as long as that floor exists.

## The machine

- **Size** (`TALL`, `WIDE`): about 2.7 m tall and 0.8 m in radius, so the coffin fits through passages, under ceilings and up the stairs. **Keep that size**: the suite `mech` checks.
- **The parts are in the world**, each a node in `look`, posed for every frame (`pose`). From inside the player doesn't see the coffin's box, only the shadow the box throws, but does see the coffin's arms and legs. `cabin` hangs on the player's camera.
- **From the dead tree** (see [pockets](pockets.md)): THICK PLATE bolts slabs onto the parts (`bolts_on`, hidden on the hull from inside), and BOILING OVER blows steam (`boils`). Steam in big blocks looked like stones before the glass: keep the drops at 0.1.
- **Made of chunks with a painter each** (`chunks` in `mech_look.gd`), welded into one mesh a part on other threads.
- **Feet stay on the spot** (`walk`), and `stomp` crushes.
- **Coming down**: `lands_at` picks where, and `comes_down` brings the coffin there. The player can't call the coffin once the floor is cleared, because the next floor is over the player's head (`keys` in `kit.gd`).
- **One dash goes through a wall** (`bursts`; the user): the wall or doorway ahead comes down like after an explosion, and the coffin always comes out on the other side. The walls that carry stairs and stands stay. The suite `dashes` checks.
- **Nothing passes through the coffin**: `bulk.gd` says what the coffin runs into, `tramples`, `clang` and `bowls_over` what that does, and `jars` is how a blow feels in there (away from the enemy, and how hard).
- **Friends** get each part as something in the air (`mech_` in `AIR` in `mate.gd`), and the coffin falls apart there when the coffin is gone.

## Over the edge (`overboard.gd`)

- The driver hears the shell and the weight inside hit in `asphalt`, then a blackout before loose steel settles. Only an empty coffin sends `empty_hull` back up the tower.

- **The user, 2026-12-29:** "the mech should be able to fall off the side of the tower": walk off where the parapet is missing, jump off, and get pushed off. "the only way to live is if the player has the zipline hook", otherwise "a massive thud that sounds like a true metal mech hitting the ground from a tower".
- **Where** (`ahead`, `is_open`): `find` in `edge.gd` finds the edge, and the coffin only walks off where no parapet, kerb or railing stands on the whole width of the coffin. The invisible fence stops the coffin everywhere else, and `fence(false)` takes the fence out of the coffin's way only while the coffin goes over.
- **Jets** go over the parapet above 1.2 m. **A dash** breaks the parapet (`breaks`, `Wreck.gap`): a player who looks out there flies on, and a dash sideways or backwards in a fight stops with one foot over the edge.
- **Blows** (`shoved`): a brute's blow counts at an open edge, a boss breaks the parapet too, a KABOOM and big explosions throw the coffin out. A single walker never moves the coffin, but four enemies behind the coffin push (`crowd`), and never against a player who walks back in.
- **Teetering** (`teeter`): 0.95 seconds. Walking back in saves the player, and the tag names the key.
- **The player's place waits at the edge** (`me.position`), as in `edge.gd`, and only the eyes fall (`poses`). `worn()` is false in the fall, so nothing at the levers does anything. Ask `over.falls()`.
- **The fall is a curve by the clock** (`deep_at`, `out_at`), so the fall always ends: 3.9 to 4.8 seconds, 0.9 more with a hook. The view turns as far as the view movement slider says (`seen`).
- **With the hook** (`kicks`, `comes_out`): F kicks the door open, and from there the fall is the usual one in `last.gd` (`cast_off`: no window, no glove) with the hook's own rule. The rope is as much longer as the coffin had fallen (`spare` in `hook.gd`), so the hook's moment comes two times at least, however late the player kicks (`hook_moments` in the suite).
- **In the street** (`strikes`, `lies`): white, black, the crushed cabin on one side, quiet, then the grave. With god mode, and with friends, the player comes to by the stairs (`wakes`), with friends with no health left.
- **Down a shaft** (`shaft`) the coffin falls by physics and the player keeps the levers: onto a walkway, or through the ceiling of the floor below (`drops_in`).
- **Another floor or the way down** in the middle of a fall ends the fall at once (`stops`).
- **Friends** see the parts fall like everything in the air, hear `gap` for the parapet, and see and hear the street.
- **To try:** `ride`, then `edge` (the parapet goes) or `fall`. The suite `overboard` checks every way over.

## The claw

- **The claw brings an enemy up right before the glass** (`vise.gd`; the user: "lift zombie into view to see a visible crush"), and closes in three `NOTCHES` before the enemy bursts. Each notch bites blocks out of the chest from both sides, so blood goes out to the sides and never at the pane, or the blood would hide what the claw does.
- **`grip`** is where the arm is then, as the player sees the arm, so the arm stays before the glass wherever the player looks.
- **A brute stands** (`seized`, `pulls` in `brute.gd`) and loses an arm, or the head once the brute is badly hurt (`WEAK`).

## The glass

- **The glass has to look like glass** (`pane.gd`): the user couldn't tell the glass was glass.
- **What lies on the glass** is in one small picture of `W` x `H` blocks, a byte each for blood, slime, cracks and water, changed block by block and handed to one shader that draws all the rest.
- **The outline of the glass is worked out three times** (`paint_frame`, `paint_rim` in `mech_look.gd`, and the shader in `pane.gd`): change all three.
- **The middle stays clear** (`CLEAR`): a crack never starts there, and what turns white when the hull is nearly gone leaves the middle out. The player's own blood never gets on the display in there.
- **Rain, blood and breath let the player see through** (`RUNS_OFF`, `aims` in the shader; the user, #69): few small drops, gone after three seconds and in the middle after one, blood only a red film where the player aims, breath only below. The reflected gauges and the reflected face are half as clear there. In a storm 91% of an enemy's contrast at 15 and 25 m comes through (73% before, 2026-12-29), with blood and breath 80% (23% before).
- **Whatever is bright outside lights up the dirt on the glass** (`glare` in `pane.gd`; point 106 of issue 86, the user's pick, 2026-12-30): dust, scratches and thin blood shine right before an explosion, a glowing grate or a fire. The shader reads the picture behind the glass, blurred, so the light is always in the right place. The nearest lamp and the player's own gun did that before already (`lamp`, `blaze`).
- **Enemies jump up at the glass** (`climb_up`): an enemy of the player's size is a head shorter than the coffin, so an enemy that hits the coffin from ahead jumps up, and leaves a hand there.
- **Nothing that flies may come in through the glass**: `past_glass` turns blood aside and leaves some on the pane, `stays_out` pushes lumps and falling bodies along ahead of the coffin, and `glass` in `bits.gd` hides every drop nearer to the eyes than the pane.

## Sound

- A right click drives the piston even on a miss. The heaviest enemy struck, including a capture, sets the sound of the whole punch. Friends hear the same blow at the body.

- The right gun carries one motor. `spin` drives the pitch all the way down after release or overheating. Keep a turning motor on a second squeeze. Leaving or ejection cuts the motor, even while the barrels still turn. Friends hear the catch, shots and brake.

- `--fight=ram_brute,vise,pane` records the iron coffin. The clang goes to friends, the cabin rattle stays with the driver. The grind runs only while the coffin presses against a brute. The brute's weight still hits the floor on the actual collision (`topple`).
- Inside the iron coffin, drops follow the rain that reaches the pane. A hard hit makes the player breathe on the glass. Leaving silences both, even if the suit stays on the floor.

`--fight=breach` checks the dash through a wall. Only a real hole earns `hull_breach`. Keep `iron_wall` for a wall that stops the suit.
