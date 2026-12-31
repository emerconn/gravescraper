---
paths:
  - "game/holds.gd"
  - "game/grabs.gd"
  - "game/onehand.gd"
  - "game/glint.gd"
---

# The left hand: who has hold of the player, what F takes, and guns in one hand

`holds.gd` is the only place that knows who has hold of the player. F is the player's left hand: **F takes, V hits**. When something needs only the left hand, the gun hangs from the right hand and goes on shooting. A zombie by the throat and the clubs are in [throat](throat.md), the brute's arm and the staff in [graft](graft.md), the mystery box in [box](box.md).

## Files

| File | What the file does |
|---|---|
| `game/holds.gd` | Who has hold of the player (`me.holds`): the one list of everything that can, how strong each hold is, and what each hold leaves the player free to do. |
| `game/grabs.gd` | What F takes hold of (`me.grabs`): the one list of what F can take, what each paper tag says, and what taking does. |
| `game/glint.gd` | The light that runs over whatever lies there and can be taken (`arena.glint`). |
| `game/onehand.gd` | Every gun in one hand (`me.one`), while something has the left hand: how the gun hangs, kicks and climbs, a pistol reloaded on the player's belt, stabbing with an arrow. |

## Holds

- **What a hold is** (`ALL` in `holds.gd`): a parasite, a KABOOM's floor, a hook, a giant's fist, a zombie on the player's sleeve, the iron coffin, a can, a throat in the player's fist: each is a line with `needs` (legs, left hand, right hand, face), `leaves` (what the player can still do), `rank`, and if wanted `pace` and `away` (the gun is put away).
- **Ask `can_you`** (`holds.gd`): `me.holds.can_you(Holds.SHOOT)`, or `MOVE`, `DODGE`, `JUMP`, `USE`, says whether everything that has the player leaves the player that. Never add another `me.something != null` elsewhere.
- **Two holds that need the same body part** (`clash`, `take`): both can't have the player. The hold with the higher `rank` gets the player at once and the weaker hold lets go. With the same rank the second hold waits. Holds that need different parts and still can't be together are in `APART`.
- **To add a hold** (`holds.gd`): a line in `ALL`, `if me.holds.take("edge", self)` and `me.holds.end("edge")`, and a `let_go()` on the script that has the player. If wanted, the script also has `use()` for F, `hit()` for V, `says()` and `more()` for the paper tag, `show_at()` for every frame, `pace()`, and `still()` (false as soon as the hold is over).
- **To test a new hold** (`starts` in `test/test_hand.gd`): put how the new hold begins there. The suite `hand` tries every pair of holds and fails when a hold is missing.
- **Where the left hand is meanwhile** (`hold_on` in `limbs.gd`): `me.limbs.hold_on(where, "fist")`, and `clenched` makes a fist there on a straight wrist. The gun goes into the right hand without more code.
- **An enemy that a hold keeps** (`keeps` in `holds.gd`): whatever picks zombies near the player asks `holds.keeps` first, so that the player's guns and friends leave that enemy alone.

## F takes

- **What can be taken shines** (`glint.gd`; the user, 2026-12-31: "really hard to see things on the floor that can be picked up and used", and no arrow for everything): every `EVERY` seconds a band of light runs over each thing within `FAR` metres, near things first, like a wave from the player outwards. One material laid over the thing's own blocks. A new kind of thing on the floor needs a line in `near`. Of the arms that lie about only the two nearest shine.

- **The list** (`ALL` in `grabs.gd`): the most important thing first, from a friend's wrist, something to hold on to and an axe, over the shops, the iron coffin, cords, a brute's arm and throats, down to clubs and a warhead. F takes the first thing the player can take, before a thing the player can't take (a crate of ammo when the player is full).
- **To add something for F** (`grabs.gd`): a line in `ALL` and the functions `find_`, `says_` and `take_` with the name of the line, and `more_` for lines under the tag. What a tag says goes through `signs.gd` like every other tag.
- **The search runs in every step, on purpose:** the whole list takes about 0.1 ms. Twenty searches a second (tried on 2026-12-31) won no frames, and the tag came late.
- **While something has hold of the player** F goes to the hold (`use` in `holds.gd`).
- **F only takes what is right before the player and what the player looks at** (the user kept buying things by accident, also from behind). Stands only from the front, no further than `NEAR` from the front (`before_you` in `shop.gd`). A new kind of stand needs a line in `FRONTS`. Generators and the iron coffin only close up.
- **A zombie between the player and a stand comes first** (`find_shop` in `grabs.gd`), so F takes the zombie and buys nothing.
- **F kept down** takes off only a brute's arm, because V does something else with that arm, and not while the player holds the axe (`pulls` in `graft.gd`).

## V hits, and puts away

- **V kept down** (`V_LONG`, `v` in `blows.gd`; the user asked for exactly this): puts away what the player hits with, the axe into the belt, an arm, a head or the staff on the floor, and gets the axe out again.
- **When a tap of V hits** (`v_waits` in `blows.gd`): at once with an enemy in reach. If there is something to put away or an axe to draw and no enemy in reach, the blow waits until the player lets go of V, so putting a weapon away is no blow.
- **With a brute's arm on**, V kept down is the slam while an enemy is near ([graft](graft.md)).

## Guns in one hand

- **How a gun hangs** (`arm`, `hold` in `onehand.gd`): on a spring that shots throw about. The spring's swing is part of `drift`, so shots go where the barrel points and every swing counts.
- **What each gun does** (`GUNS`, with what each number means): a revolver goes to the sky, a sawed-off throws the player back, a rifle climbs, and the minigun hangs down and tears up the floor (`chews`) until the minigun's own recoil has lifted the barrels. **A new gun needs a line there.** Look at the gun in one hand at every level.
- **Reloading with one hand** (`reloads`, `BELT`): only the pistol, on the player's belt. With a zombie by the throat, the slide goes back over the zombie's teeth, but not while the gun is under the chin. With a brute's arm on, every gun can be reloaded ([graft](graft.md)).
- **R with a club or the staff in the hand** (`fumbles`): drops the club or the staff and reloads.
- **A pair of pistols** (`holster`): the left pistol goes into the holster first.
- **The bow** (`STAB`, `stab`): is on the player's back, and the player stabs with an arrow.
