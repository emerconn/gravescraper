---
paths:
  - "game/fits.gd"
  - "game/sets.gd"
  - "game/extras.gd"
  - "game/torch.gd"
  - "game/bench.gd"
  - "game/rack.gd"
  - "game/smith.gd"
  - "game/ice.gd"
  - "game/lob.gd"
---

# Attachments: parts and special attachments for each gun

Every weapon has parts of that weapon only (`sets.gd`) and exactly two special attachments (`fits.gd`). The player fits the parts by hand at the gunsmith's bench. The bench and the board as a stand are built in `shop.gd` ([shops](shops.md)).

## Files

| File | What the file does |
|---|---|
| `game/fits.gd` | Table of the special attachments, two for each weapon: price, what the attachment changes, looks. Add special attachments here. |
| `game/sets.gd` | The standard attachments of every weapon: name, price, place, what the part changes, and the blocks. |
| `game/extras.gd` | Putting standard attachments on a weapon, what the parts do to the numbers, and the laser's beam. |
| `game/torch.gd` | The flashlight's light, and the shadow of the gun's own barrel in that light. |
| `game/bench.gd` | Working on a gun by hand at the workbench: the gun on the bench, taking a part from the board, putting the part on and taking the part off. |
| `game/rack.gd` | How an attachment hangs on the gunsmith's wall without the gun: the pieces, which side shows, the pegs, the painted shape, and the pieces in the player's hand. |
| `game/smith.gd` | What special attachments do while the player plays (`me.smith`), and how attachments move: fire, current, ropes, ice, smoke. |
| `game/ice.gd` | A patch of BLACK ICE on the floor: the plates, crystals and crumbs, and how the ice freezes and melts. What the ice looks like inside is `frost` in `paint.gd`. |
| `game/lob.gd` | Something thrown that flies in a curve until the throw hits something (the urn launcher). |

In the console, `give laser` puts the part on the gun in the player's hands, and `give` with the name of a special attachment gives the gun too.

## Rules from the user

- **Every weapon has parts of that weapon only, drawn for that weapon** (the user, 2026-12-27, about one long barrel between the two barrels of the sawed-off: "wtf is that?"): five to eight for each. **Never make one part for all weapons again.**
- **Each weapon has exactly two special attachments** (`fits.gd`; the user), and everything else is standard.
- **Never one part over another** (the user): one part goes in each place, and a special attachment takes one or two places (`takes` in `fits.gd`, `beside` in `extras.gd`).
- **A special attachment changes what the player does and visibly moves**, and is not only a number (the user: creative, unique, immersive).
- **A bigger magazine follows the gun's own magazine** (`more_mag` in `sets.gd`; the user): the same slant and the same thickness, right where that magazine ends.
- **The laser goes where the barrel points** (`show` in `extras.gd`; the user), also while the player sprints or reloads. Only while the gun is ready the dot lies exactly where the next shot goes.
- **Attachments get bloody, wet and worn like the gun** (`draw` in `extras.gd`; the user, 2026-12-31): the boxes are cut by `forge.gd` and painted with the material of the gun. On the wall a part has a material without blood (`spotless`). **Dark and grey colours of a part become the steel of the guns** (`stuff_for`): as typed, the parts were "dulled and grayed out with no definition" (the user).
- **With the gun in a wall, beam and lamp begin before the stone** (`out_of_stone`): in the stone the beam stayed behind in the air.
- **Each pistol of a pair has a laser and a flashlight** (`rays` and `lamps` in `extras.gd`; the user, 2026-12-31), but not in the holster.
- **With a foregrip on, the player's left hand holds the foregrip** (`foregrip` in `pose` in `armory.gd`; the user), and a reload still starts from where the hand usually is.

## Add a part

- **A standard part** is a line in `build` in `sets.gd`: weapon, id, place, name, what the part does, price, blocks as the gun sees the blocks (with the group of the gun that the block moves with), `times` or `sets` for the numbers, `longer` for the muzzle, `hold` for the left hand.
- **A special attachment** is a line in `fits.gd` (price, places, numbers, boxes, a group that moves) and what the attachment does in `smith.gd`, with a test in the suite `fits`.
- **Put a special attachment on the left side**: from the hip the player looks at a gun from above and behind on the left, so what hangs under the barrel is never seen.
- **G (or the middle mouse button)** is there for attachments that need a key (`use` in `smith.gd`). `gauge` is the bar beside the gun's name.
- **Whatever changes a gun the player has goes through `rebuild`** in `loadout.gd` (bench, Black Forge, bone gun, console). `Guns.make` alone gives a new gun: a clean gun was dirty again after each new part (issue 101).

- **What a part does is said in plain words**: "50% more arrows". `check_words.mjs` fails at the other wording.
- **Nothing stands before the sights** (the user could see nothing past the air tank): a check in the suite `fits` holds every part of every gun against the line the player looks along.
- **The barrel's shadow in the flashlight's beam is a picture** (`shadow` in `torch.gd`, on the lamp as `light_projector`), worked out once for each set of parts. The twins that throw the player's shadow follow on a beat (`shade.gd`), so the barrel's shadow hopped while the player aimed (the user). The twins have a separate render layer (`MINE`, `FRIENDS`), which the carrier's own lamp leaves out (`shadow_caster_mask`).

- **No band of the gun goes across through a part** (the user, about the minigun's heavy barrels): a part around the barrels lies between the bands.

## The bench

- **How the player works** (`bench.gd`): F puts the gun down on the bench, F on a part on the board puts the part on or takes the part off, and Space (or S, C, V) takes the gun back. Gunsmith and workbench are one stand (the user).
- **An attachment is paid for once in a run** (`bought` in `player.gd`; issue 67) and goes on for nothing from then on, also on the next gun of that kind after the player swapped, packed or lost the first gun. Whatever is on a gun when the gun comes into the player's hands (`draw_gun` in `loadout.gd`) belongs to the player too.
- **With a part in that place** the hand first takes the old part off (`in_place_of`, `next_job`).
- **The arms never cross** (`hands_for`): the left hand works on the left half of the gun, the right hand on the right half, and the other hand holds the gun. A long part takes both hands (`WIDE`), and a part from the other side of the board goes from hand to hand (`OVER`). What is screwed on turns with the wrist (`turned`). **The eyes lead the hand** (the user): up to the board to take or to hang back, down to the gun to put on or to take off (`down`, `GLANCE`).
- **The gun lies in one place, whatever goes on** (`bed`). Place and size are worked out from the blocks of the gun with every part there is: on the thin side, the far edge propped up by two blocks of wood, above the wood and below the player's line to the lowest price.
- **The rag** (`wipe`; the user: "an option to clean off the gun ... brand spankin new"): the player looks down at the gun, F, and four strokes from the muzzle to the butt take off blood and wear for nothing. `clean` on the gun says how many blocks look new (`like_new` in `forge.gd`), and shots and blood wear the gun again.
- **The wall** (`build_bench`, `restock`, `hang`, `pick_part` in `shop.gd`) shows what goes on the gun in the player's hands: the two special attachments on top, the standard parts below. What is on the gun or in the player's hand is gone from the wall, and what the player owns has a green tick instead of a price. What hangs still is never set in place again (`rests`), or every lamp nearby draws all shadows in every frame ([light](light.md)). Behind each attachment the shape is painted on the boards, a little bigger.
- **Special attachments hang there alone, never on a gun** (the user, issue 54), as big as the standard parts. `lay` in `rack.gd` brings the pieces together, turns the broadest side to the player, puts each back on the boards and each piece on pegs. The pieces go back to the places on the gun while the hand brings the attachment.
- **What the player looks at is worked out at the boards** (`looked_at` in `shop.gd` with `BOARDS`): worked out at the front of the bench, the crosshair on the FLASHLIGHT chose the LASER.
- **What says nothing without the gun gets more parts for the wall only** (`wall` in `fits.gd`): PYRE is a burning arrow, CROW FEATHERS an arrow, the GRAVE CHAIN has links. And what only holds the attachment on the gun can stay away (`hides`): the long clamps of the HEADSTONE made the gravestone small.
- **The blocks of a special attachment without the gun are cut again** (`ready_alone` in `guns.gd`), on the other thread, once the gunsmith needs the blocks. Each gun the player carries has a separate wall (`walls`), filled out of sight one attachment after the other, and the player only sees a full wall. F at the bench hangs up whatever is still missing (`fills`). When a game starts over, the other thread forgets the work, so `arena.gd` empties `Guns.coming`, or the unfinished attachments never hang on the wall again.
- **A pair of pistols gets no foregrip** (`fits_on` in `extras.gd`): no hand is free.

## The scythe on a chain

- **Right click throws the scythe out** (`tether` in `fits.gd`, `throw_scythe` in `smith.gd`), and the scythe cuts once more on the way home.
- **Until the player has the scythe back, the player looks about where the scythe is** (`ties`, `TIED`): turning away gets heavier and stops at about 35 degrees, and the chain pulls at the player's hand. Turning right round wasn't real (the user). `faces` follows the scythe, so walking round the scythe also turns the place the player can look at.

## What attachments do to zombies

- **For anything else that wants the same effects**: `smith.light` sets a zombie on fire, which hurts, spreads and ends in a black body (the fire uses the KABOOM's flames and one light), `electrify` puts zombies in the circuit, `e.hark` makes a zombie stand still and listen, and `e.lose_track` lets a zombie wander off without knowing where the player is.
- **`hark` and `lose_track` only work on the machine that moves the zombie**, so friends are told (`toll`, `smothered`, `lit` in `coop.gd`).
- **BLACK ICE is made of plates, not one flat glowing box** (`ice.gd`): the user missed everything ice has. Every plate has another height and tilt and reflects a lamp another way.
- **Friends see the parts and the flashlight's light** (`parts_as` in `mate.gd`, one bit for each part). Friends' machines count the children of the gun, so `put_on` in `extras.gd` always goes in the same order.

## Sound

- `--fight=bench` listens for the gun reaching the bench at `COMES`, the hand taking a part at `TAKES`, two rail taps or two turns of a muzzle part, and the lock. A swap has to put each old part back on a peg before the next part comes free. Putting a bayonet on a rifle with a long barrel and the urn gives two clinks before pickup. Use the time on the job for both directions and speeds.
- Bone Mill counts the cuts on each warhead. Each contact gets louder and higher with depth until the shell gives way. `--fight=mill,mill_crowd,apache` checks the build, release and air support.
- The Grave Chain rattles under tension only when the chain resists a turn, at most once per 320 ms (`links_taut` in `smith.gd`). Check `--fight=tight_chain,chain_bomb,blade_load,blade_bomb` for a turn against the chain and blade strikes on both kinds of warhead.
- Fire on a zombie makes separate pops only away from the roar of a burning floor. Keep the cry and the first ignition on the zombie.

`--fight=rag` checks the four strokes on the rifle. Fade the oil away and bring up dry cloth over steel. The shine ends with the rag lifting off the gun.
