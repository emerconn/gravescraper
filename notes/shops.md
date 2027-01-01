---
paths:
  - "game/shop.gd"
  - "game/yard.gd"
  - "game/perks.gd"
  - "game/soda.gd"
  - "game/target.gd"
  - "game/gunrack.gd"
---

# Money, stands, coffins and upgrades

When a floor is cleared, `open_market` in `yard.gd` brings up one yard in front of the stairs: coffins with free upgrades, and stands that sell the rest. So cash buys the basics, and the coffins make the build. What the player carries on 3 and 4 is in [pockets](pockets.md), the parts at the gunsmith's in [attachments](attachments.md), the mystery box in [box](box.md).

## Files

| File | What the file does |
|---|---|
| `game/shop.gd` | Everything the player walks up to and uses: coffins, the stands by the stairs, the soda machine, the mystery box, ammo, Black Forge, and the prices. |
| `game/yard.gd` | The yard in front of the stairs at the end of a floor (`arena.yard`): which stands come up and where, dealing coffins, and how many coffins the player may still take. |
| `game/perks.gd` | Every upgrade a coffin can hold, which build the upgrade belongs to, and how coffins are dealt. Add upgrades here. |
| `game/soda.gd` | The cans in the soda machine, and the player's hands drinking a can. |
| `game/target.gd` | The target opposite the gunsmith: a coffin lid with a painted zombie, and a counter for the damage. |
| `game/gunrack.gd` | The stand that sells a gun: a looted armoury's wall with a pegboard, the gun on sale in two cradles, and other guns and painted outlines around that gun. |

## The yard in front of the stairs

- **One yard, in front of the stairs** (`open_market`, `ALTAR`, `beside_stairs` in `yard.gd`; the user asked for that place twice, with pictures: in front of the stairs, not to the left of the first step). Coffins, shovel, pocket item and soda machine stand in an arc some five metres in front of the first step and face the steps, so a player who comes round the side of the stairs sees every front.
- **Along the side of the stairs** stand gun, ammo, health and gunsmith.
- **The two headstones for the next floor** stand right at the corners of the first step like gateposts (`before_stairs`; the user: close to the corner, but not on the corner), turned to the player who comes. Not behind the coffins: the headstones were hidden there.
- **The place is kept free of walls** (`landing` and `lane` in `floors.gd`), with room behind the coffins and in front of the stands beside the stairs: the player must be able to step back and look at everything (the user).
- **Every stand has a separate shape** (the user: patching up and digging again were the same stone wall), so nobody has to read what the stand is: a gun rack, a low crate, a morgue's medicine cabinet with a red cross.
- **A stand only sells to a player right before the front** who looks at the stand (`before_you`, `NEAR`; the user). A new kind of stand needs a line in `FRONTS` ([left-hand](left-hand.md)).
- **Solid is what the player sees** (`Arena.hard`; issue 60): blood hung across the open front of the Black Forge, because the machine was one solid box. The suite `stands` sprays every stand from four sides.
- **During a floor** only the mystery box and an ammo crate are out, and Black Forge on floor 4 and on every floor from 6 on (`has_press` in `floors.gd`; the user, 2026-12-30), at half the price with the twist `brutes`.

## Coffins

- **How many** (`picks` in `yard.gd`): three coffins come up and the player takes one for free, two after a boss, and one more after the twist `restless` or a bell the player has beaten (`rush.won`). The shovel (`redeal`) that digs again for money leans against the last coffin with a lantern.
- **The three coffins read as one group**: close together, the outer coffins turned in, with candles before the coffins. The coffin's lid goes down into the floor, because an open lid hid the next coffin.
- **What's in a coffin shows from behind too** (`through`, `seeps` in `shop.gd`), because the player comes from behind: light seeps out between the boards, and the sign is cut through the boards.
- **Only what's near is written out**: a coffin has only a name on the lid, and what the coffin does shows on the coffin the player looks at (`is_looked_at`), from `READS` metres. What the two ways up are like shows once the player is past the coffins (`PAST`). Otherwise all the texts lie on top of each other and on the bright steps, which is also why the outline of the letters is so thick.

## Upgrades and builds

- **Builds** (the user wants to lean into the roguelike side): an upgrade should change what the player does and feed other upgrades of the same build, not only raise a number. `Perks.deal` leans towards what the player has started (`LEANING`).
- **Upgrades for two builds** (`also` in `perks.gd`): six upgrades link two builds and count for both, so all six turn up when the player has started on either.
- **An upgrade's effect is where the effect happens**: search for the upgrade's id in quotes. A new upgrade is a line in `ALL` in `perks.gd`.
- **Upgrades with `grown`** are only in the coffins once the player has nailed the upgrade to the [dead tree](tree.md), which also changes some prices, the number of coffins (`fourth`) and the first gun on the rack (`heir`).
- **What decides a fight alone comes only now and then** (`LUCK` in `perks.gd`, 1 in 5; the user, 2026-12-31: NEXT OF KIN "is way too OP"): also SEND-OFF and COLD CASE.
- **Each upgrade has a test** in `test/test_wares.gd`, under "What the upgrades do" or in `more_upgrades`.

## Sodas

- **The four basic perks are sodas** (the perks with a `price` in `perks.gd`), shown as cans over the player's heart. The machine is one stand, and `choose` in `shop.gd` says which can the player is looking at.
- **Sodas are gone when the player dies** (`lose_sodas` in `player.gd`; the user), also if the player gets away or a friend gets the player up again. What the coffins gave stays.
- **The player's hand takes the real can out of the machine** (the user: no copy). `use` hides the can on the shelf and gives the can's place to `kit.drink`, and `pull_out` in `soda.gd` lets the hand reach in, close round the can and pull the can out, before the drinking begins at `PULLED`.
- **The cans in the machine are as big as the can in the hand** (the user, 2026-12-31), so each window has shelves full of cans (`stock`, one draw for each window), and the hand takes the can in the middle. A can once `taken` never comes back into that machine: the window goes dark and says TAKEN.
- **Both gloves crush the empty can, then one hand tosses the can** (the user, 2026-12-29). The can lies across between two flat palms (`PRESSED`, the glove's shape `open`) and gives way three times (`BUCKLES`): each time another mesh of the same can, shorter and with more folds (`look`, `LONG`), and the palms go exactly where the ends go. All of that adds half a second to the drink.
- **The flat can is litter like any other** (`flies`): the can spins, hops, clatters and lies there for `GIB_TIME` seconds. `cancel` in `kit.gd` throws the can too, so a can never vanishes out of the hand, and a shot, aiming, running or V after the last gulp only cancels.
- **Friends** get `falls` with which can and how often the can has given way. Until 2026-12-29 friends never saw the can fly: `soda` in `kit.gd` was empty again after the last gulp, so nobody knew which can.

## The gun rack (gunrack.gd)

- **The user, 2026-12-29**: the wall that sells a gun should look like a real, immersive gun rack in blocks. Before, the wall was one wooden box with glowing edges.
- **The rack is on every floor, floor 1 too** (the user, 2026-12-29). Until then a dead soldier on both knees held the first real gun out to the player, and the user asked why. The first gun costs $500, so a player who played badly can pay for the gun: a second gun decides whether a new player survives floors 3 and 4 (tried with bots).
- **What says "guns" from afar** is the pale tube in the cage over the beam and the pale board in the tube's light. The board is painted darker than the board looks: with `b3aa90` the board outshone the gun. A pale border round the gun on sale was worse: the bow of bone vanished, and thick guns had a ghost beside the gun.
- **The gun on sale lies in two cradles** (`rests_of`): `undersides` measures how low the gun reaches in strips of 2 cm, and `rest` takes the most level place before and behind the middle. So a new gun needs no numbers. Only the bow is different: the bow hangs by the upper limb, and a peg holds the arrow.
- **Everything around the gun depends on the gun** (`leftovers`): rusty guns and outlines come from the boxes in `armory.gd`, not from `forge.gd`, so all are in one batch and cost no time. What would touch the gun on sale isn't hung up (`hang`).
- **A gun that the player carries is gone from the rack** (`shows`; the user), at any level and in either slot, also a gun in the Black Forge. The cradles and the outline stay, and the tag says TAKEN. The gun is back as soon as the player has no such gun. Only set when the answer changes ([light](light.md)).
- **Layers of paint on the board** are a millimetre apart: dirt, outline, the board's paint inside the outline, holes, blood. A new layer needs a separate thickness, or the suite `flush` complains.

## Trying a gun

- **The target opposite the gunsmith** (`stands` in `target.gd`; issue 43: "the player tries the gun on a target"): a coffin lid with a painted zombie, some seven metres in front of the bench, wherever there's room and a clear line. `trace` in `shots.gd` tells the target about every hit (`struck`).
- **Green paint is no leaves** (`coated` in `dressing.gd`; issue 70): `guess` takes green for leaves, which have dark gaps, and the painted zombie lost half of the face. Stands and the target ask `coated`.
- **Trying costs nothing**: each round comes back to the player's reserve. The counter adds up the damage of a burst, and a hit on the head counts twice.

## Money

- **`earn` in `arena.gd`** adds to both `cash` (spent) and `score` (kept). There are no bonuses, neither for a floor nor for throwing an enemy off, and no number on the display that says so (issue #38: the reward is what the player sees happen).
- **What a kill pays** (`per_head` in `arena.gd`: use `per_head` for whatever is paid for a kill): on the first floors there are more enemies than there would be without tides, so each enemy pays less.
- **From floor `RICH` on** each enemy pays less as the enemies become more, so a floor earns the player about one purchase, on 6 as on 16. Otherwise the player has far too much money up there.
- **What a coffin has promised** (`EVICTION` in `enemy.gd`) is paid in full, once for each body, not for enemies worth nothing, and not for the enemies who go when a corner of the crane's floor drops.
- **A floor with a job stops paying** once as many enemies are dead as the floor would have had ([goals](goals.md)).
- **An enemy that the mystery box wakes is worth nothing** (`worthless`).
- **Clearing a floor** also gives back half of each gun's spare ammo.
- **Pickups are kept rare on purpose**, because more made the game too easy: one medkit a floor, and what the carriers wear.

## Sound

- PATCH UP plays `bandage` only on purchase. A packet tears, the strip pulls free and the player presses the dressing down twice. `--fight=patch_up,market` checks purchase, refusal at full health and the other shop sounds.
- `--fight=shelf,market` checks the glove, the scrape across the shelf and the clink over the lip starting at `GRABS * PULLS` (0.34 s). Only a can from the machine makes the scrape.
- The target's planks knock low on a body hit (`lid_body`) and split high at the head (`lid_skull`). Both sounds follow the shot by 85 ms, replacing the usual wall hit.

`--fight=shelf` checks the three buckles in order, the toss and the separate contact with the ground.
