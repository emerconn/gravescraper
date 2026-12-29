---
paths:
  - "game/mech.gd"
  - "game/mech_look.gd"
  - "game/vise.gd"
  - "game/pane.gd"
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

## The player inside

- **Who moves the player** (`drive`): `drive` runs instead of `_physics_process` in `player.gd`, and `show_at` draws the coffin for the frames in between.
- **`hands_full` is true the whole time**, so no gun, shop, pocket or attachment does anything.
- **What would hurt the player** goes to `hit` (the coffin's hull), a parasite `splat`s on the glass, a KABOOM is `rocked`, and nobody knocks the player over.
- **Fuel** (`LASTS`) only burns while there's an enemy to fight.
- **What the levers do** stays on the display as long as the player is inside (`paint_levers` in `hud.gd`; the user).
- **F gets out** and leaves the coffin standing, open, for as long as that floor exists.

## The machine

- **Size** (`TALL`, `WIDE`): about 2.7 m tall and 0.8 m in radius, so the coffin fits through passages, under ceilings and up the stairs. **Keep that size**: the suite `mech` checks.
- **The parts are in the world**, each a node in `look`, posed for every frame (`pose`). From inside the player doesn't see the coffin's box, only the shadow the box throws, but does see the coffin's arms and legs. `cabin` hangs on the player's camera.
- **Made of chunks with a painter each** (`chunks` in `mech_look.gd`), welded into one mesh a part on other threads.
- **Feet stay on the spot** (`walk`), and `stomp` crushes.
- **Coming down**: `lands_at` picks where, and `comes_down` brings the coffin there. The player can't call the coffin once the floor is cleared, because the next floor is over the player's head (`keys` in `kit.gd`).
- **One dash goes through a wall** (`bursts`; the user): the wall or doorway ahead comes down like after an explosion, and the coffin always comes out on the other side. Windows and the walls that carry stairs and stands stay. The suite `dashes` checks.
- **Nothing passes through the coffin**: `bulk.gd` says what the coffin runs into, `tramples`, `clang` and `bowls_over` what that does, and `jars` is how a blow feels in there (away from the enemy, and how hard).
- **Friends** get each part as something in the air (`mech_` in `AIR` in `mate.gd`), and the coffin falls apart there when the coffin is gone.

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
- **Enemies jump up at the glass** (`climb_up`): an enemy of the player's size is a head shorter than the coffin, so an enemy that hits the coffin from ahead jumps up, and leaves a hand there.
- **Nothing that flies may come in through the glass**: `past_glass` turns blood aside and leaves some on the pane, `stays_out` pushes lumps and falling bodies along ahead of the coffin, and `glass` in `bits.gd` hides every drop nearer to the eyes than the pane.

## Sound

- The right gun carries one motor. `spin` drives the pitch all the way down after release or overheating. Keep a turning motor on a second squeeze. Leaving or ejection cuts the motor, even while the barrels still turn. Friends hear the catch, shots and brake.

- `--fight=ram_brute,vise,pane` records the iron coffin. The clang goes to friends, the cabin rattle stays with the driver. The grind runs only while the coffin presses against a brute. The brute's weight still hits the floor on the actual collision (`topple`).
- Inside the iron coffin, drops follow the rain that reaches the pane. A hard hit makes the player breathe on the glass. Leaving silences both, even if the suit stays on the floor.
