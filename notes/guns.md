---
paths:
  - "game/guns.gd"
  - "game/shots.gd"
  - "game/armory.gd"
  - "game/forge.gd"
  - "game/fire.gd"
  - "game/grime.gd"
  - "game/brass.gd"
  - "game/lens.gd"
  - "game/press.gd"
---

# Guns: how guns look, reload, aim and shoot

A gun is a line in `guns.gd` (numbers) and an entry in `armory.gd` (boxes, hands, reload), cut into small blocks by `forge.gd`. A shot goes where the barrel points, never to the middle of the screen. Parts and special attachments are in [attachments](attachments.md), arrows and bolts in [bow](bow.md), guns in one hand in [left-hand](left-hand.md).

## Files

| File | What the file does |
|---|---|
| `game/guns.gd` | Table of every gun: numbers, specials, looks, sound, Black Forge changes. Add guns here. Also iron sights and optics. |
| `game/shots.gd` | What the trigger does and where a shot goes (`player.shots`): bullets, arrows, lightning, the beam and the gravity gun, everything along a line of fire (`trace`), and what a hit does (`deal`). |
| `game/armory.gd` | What guns look like: parts, moving groups, hands, and each gun's own reload as keyframes. |
| `game/forge.gd` | Builds guns out of small blocks: what each block is painted with, what's cut into a box and what stands out of a box. |
| `game/fire.gd` | What comes out of each gun when the gun goes off: the fire, the smoke and the light in the smoke. |
| `game/grime.gd` | How hot, bloody and wet the gun in the player's hands is, for the gun's material. |
| `game/brass.gd` | Empty shells that fly out, bounce and stay on the floor. |
| `game/lens.gd` | The glass of optics: reticles, coating, and the scope's magnified picture, in one shader. |
| `game/press.gd` | The Black Forge machine: the machine's looks and `TIME` seconds of work. Money and taking the gun back are in `shop.gd`. |

## Add a gun

- **The order**: the gun's boxes in `parts` in `armory.gd` first, look at the gun from the hip and from the side, then the letters (`forge.gd`), then `reload`, `grip` and `fore` in `armory.gd`, and the gun's line in `ALL` in `guns.gd`.
- **A new gun also needs** a line in `GUNS` in `onehand.gd`, a fire in `ALL` in `fire.gd`, a separate shot sound in `sfx.gd` or `foley.gd` (Codex), exactly two special attachments (`fits.gd`) and standard parts (`sets.gd`).
- **Spend the blocks where the player looks**: the gun's back, top and left side.
- **What Black Forge changes** (`make` in `guns.gd`): `pap` is the first Black Forge, the second makes the numbers bigger, `again` in `guns.gd` is what only the second changes, and `second` in `armory.gd` the parts the second adds.

## Boxes and blocks

- **A gun is boxes in named groups** (`MODELS` in `armory.gd`). `parts` says where the gun is, and `top_at`, the hands and the attachments go by the boxes, not by the small blocks.
- **Every gun is one piece** (`hangs_alone` in the suite `guns`): each box touches the rest, and a leaning grip needs a flat box where the grip meets the body, or a triangle of air shows between grip and frame. The user saw such triangles on the revolver and the shotgun, and nine more guns had slits or boxes in the air.
- **Small blocks** (`Forge.build`; the user asked for blocks as small as the blocks of the faces): each box is cut into blocks of 6 mm on a grid per box, painted with the material of the box (`STUFF`, and how in `dab`), with edges worn bare in long strokes, corners knocked off and dirt where two parts meet.
- **The blade of the scythe is one arc of short blocks** (issue 98; four long blocks looked like steps): the edge is 0.8 long and turns from 14 degrees outwards to 70 degrees inwards. Each block is a little longer at the back, or the back has gaps, and a little thinner than the block before, or the tops flicker. The WHETTED EDGE takes the blocks `s` from the table, and the LONG BLADE goes on along the same arc.
- **Details are typed, not modelled**: the sixth entry of a box is little pictures, one letter a block, for vents, screws, serrations, numbers and engravings. The top of `forge.gd` has all letters. `-` is only cut once the gun is forged and has the light at the bottom, `=` only at level II.
- **One mesh and one draw for everything that moves together**, all in one material (`Armory.paint()`, `forged` in `paint.gd`): the colours are in the mesh, and UV says how metallic and rough each block is, or below 0 how much the block glows.
- **Cutting a gun takes longer than a frame**, so the cutting is done on the other thread, one gun after the other, once the menu is there (`make_ahead` in `guns.gd`). Whatever is needed sooner is made at once. The tests make only what the tests use.
- **A special attachment on a moving part** hangs inside that part's mesh, so the attachment is thrown away with the part.

## Hands and reloading

- **A hand must always hold something the player can see**: any part a hand pulls or twists needs a piece on the side facing the player.
- **Every gun has a different reload**, and the reload should look like nothing else: coffin wood, girders, bone, gravestone.
- **How a reload moves** (`armory.gd`): `pose` moves the groups through a reload, `work_parts` in `player.gd` moves the groups while firing, and `events` throw magazines away and jolt the player's hands.
- **A gun with a `swap`** has the new magazine in the player's hand before the old magazine is out. The rifle knocks the old magazine out with the new magazine.
- **Empty shells and cartridges fly out one by one** (`empty_out` in `player.gd`) and keep up with the player, so the player can watch the shells fall. Not thrown past the player's head in one piece: the user missed the shells.
- **A gun in each hand** (`pose_pair`) has no hand free: the left gun flings the magazine out to the left, the right gun to the right, then both guns are pushed down onto fresh magazines.

## Where a shot goes

- **Always where the barrel points** (`aim_way` in `player.gd`), also from the hip, and the crosshair goes along with the barrel. The user saw at once that the minigun shot off to the side.
- **`drift`** is how far the barrel is from where the player looks: the gun comes after a turn, swings past and settles, wobbles with steps and breath, and climbs with the kick. **Whatever turns the gun while the gun can shoot belongs in `drift`.**
- **The view has weight too** (`carry` in `player.gd`): the view is a little behind the mouse, goes past and comes back. `carry` is stepped with every frame, like the mouse, or the view would stutter.
- **Bullets hit at once, arrows fly** (`flies` in `guns.gd`). Both go through `trace` and `deal` in `shots.gd`, so upgrades work for both.

## Aiming

- **The Fanning Spur** changes the rate and recoil at the hip. The player and friends hear the full aimed revolver shot in both positions. Check `--fight=revolver_hip` with and without the spur, then a burst.
- **Right click** (`move_weapon` in `player.gd`): brings the point to look through (`sight` on the model) to the middle of the view. The gun keeps moving with recoil, breath and steps, the reticle shows where the barrel points, and shots go there. **Never lock the reticle to the middle of the screen.**
- **Iron sights** (`sights_of`, `add_irons` in `guns.gd`): most guns have a special kind (`IRONS`), and the sights must stand on the gun. Once forged, the guns in `OPTICS` get an optic.
- **The reticle glows inside the glass** (`lens.gd`), at about real size, never on the HUD: the user found a reticle on the HUD flat and too big.
- **The scope magnifies only what's in the lens**, from a copy of the screen, so anything see-through is missing in the scope.
- **Sights zoom only a little** (`SIGHTS`), because the user wants to see what comes from the sides. The gun is scaled to cancel the zoom.

## Fire and smoke

- **A different shape of fire for every gun** (`ALL` in `fire.gd`): turned, stretched and thinned out by the shader so no two shots are alike, violet and bigger at level I, and at level II a picture (`SIGNS`): a cross, a coffin, a skull. The picture leaves the barrel, grows and burns apart block by block.
- **A gun that never stops shows the picture only now and then** (`other`). With each shot, the honeycomb of the SMG II was "just one static ring of smoke" to the user.
- **The fire goes by frames** (`_process`), because the flash comes on with the next step and lasts only two or three frames.
- **Shots leave thin streaks** (`tracer` in `arena.gd`), because wide streaks hid the fire.
- **Smoke of a shot** (`smokes`): out of the barrel and out of the gun's sides, no two shots alike, fast at first and soon stopped by the air, so the smoke fills the whole way instead of hanging in one place. `bits.flare` lights whatever blood and smoke is near, also from inside.
- **Smoke of a hot barrel** (`warm`, `smoulder`): a thread of small clouds, thicker the longer the player has shot, that curls as one because clouds that left at nearly the same time curl the same way.
- **Smoke is soft** (the user, 2026-12-30: "yes make the gun smoke soft", after steam made of see-through blocks looked like glass): each puff is a cloud that curls, gets wide and frays, and is thin close to where the player aims (`seen` in `bits.gd`), or the smoke hides the enemies that come at the player.
- **Everything else that shoots has a fire too** (`at_end`): the iron coffin, drones, the Apache, friends. A blade leaves a ribbon instead ([ribbons](ribbons.md)).

## Wear, blood and shells

- **A gun shows what the gun has been through** (`grime.gd`, and `forged` in `paint.gd`): the barrel glows from the muzzle back after a burst, blood of an enemy who bleeds close in front of the player sticks to gun and gloves, dries brown and wears off, rain stands on the gun in drops and washes the gun, and towers and lit windows slide along bare steel as the player turns.
- **The grime costs no draw**: all of the grime is in the one material every gun and glove has (near a wall in a twin of the material, [near](near.md)). The grime only shows within 1.5 m of the player's eyes, or a gun on a wall would be bloody as well. Where a block is comes from `spot`, so a stain stays in place while the gun moves.
- **Empty shells** (`brass.gd`) are worked out once as the shells fly out, and the shader does the rest, so hundreds may lie about. Over an edge a shell falls (`rolls_off`). `lie` keeps where each shell lies, and the shells drop once more when a crate goes (`drops`), each in the shell's own place in the swarm.

## Black Forge, on every floor from 6 on

- **When the machine is there** (`has_press` in `floors.gd`: floor 4, and every floor from 6 on): only while the player fights. When every enemy is dead the machine goes (`close_down` in `shop.gd`), and the player gets the gun that was in the machine (the user). Leave the floor without the gun and the gun comes along.
- **Twice** (`MAX_LEVEL` in `guns.gd`): guns can be forged twice.
- **The machine keeps the player's gun for 5 seconds** (`hand_over`, `take_back` in `loadout.gd`): the gun stays in `guns`, marked `away`, so anything new that uses `weapon()` must cope with an empty hand.
- **With friends** there's one machine for all: `press` and `unpress` say whose gun is in the machine (`whose`), and nobody else can use the machine until the gun is out.
- **What the player reads** about each gun and perk is `what` in `guns.gd` and `perks.gd`, at the stands and in the pause menu. A new gun or perk needs a `what`, short enough to fit beside the menu (tested).

## Sound

- Dry Contact bus for slide and magazine. `slide_back` on pull, `rack` on stop. Keep the hand jolt on the old frame. Compare `--fight=reload_pistol,reload_belt,reload_smg,reload_tape,reload_rifle`.
- `brass.out` uses shader flight time and velocity for first contact, friends included. No ground, no clink. Apache, belt and drone have distinct cases.
- Hunger sets the shot, pitch and gain for friends too. See [glutton](glutton.md).
- Tooth shots follow the barrel. See [bones](bones.md).
