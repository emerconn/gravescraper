---
paths:
  - "game/guns.gd"
  - "game/armory.gd"
  - "game/forge.gd"
  - "game/fire.gd"
  - "game/brass.gd"
  - "game/lens.gd"
  - "game/fits.gd"
  - "game/smith.gd"
  - "game/ice.gd"
  - "game/arrow.gd"
  - "game/chain.gd"
  - "game/stake.gd"
  - "game/lob.gd"
  - "game/press.gd"
---

# Guns, aiming, arrows and attachments

- **Guns** are boxes in named groups (`armory.gd`). `pose` moves the groups through a reload, `work_parts` in `player.gd` moves them while firing, and `events` throw magazines away and jolt your hands. A hand must always hold something you can see: anything it pulls or twists needs a part on the side facing you. Every gun has its own reload and it should look like nothing else: coffin wood, girders, bone, gravestone. New guns need a `reload`, `grip` and `fore`. A gun with a `swap` has its new magazine in your hand before the old one is out; the rifle knocks one out with the other. Empty shells and cartridges fly out one by one (`empty_out`) and keep up with you, so you can watch them fall: thrown past your head in one piece, the user missed them. A gun in each hand has no hand free, so the pair reloads its own way (`pose_pair`): the left one flings its magazine out to the left, the right one to the right, then both are pushed down onto fresh ones.
- **They're built of small blocks** (`forge.gd`; the user asked for blocks as small as those of the faces). `parts` in `armory.gd` still says in boxes where a gun is, and `top_at`, the hands and the attachments go by that. `Forge.build` cuts each box into blocks of 6 mm on a grid of its own, paints every block with what it's made of (`STUFF`, and how in `dab`), wears the edges bare in long strokes, knocks off corners and puts dirt where two parts meet. The sixth entry of a box is what's cut into it or stands out of it: little pictures, one letter a block (the top of `forge.gd` has all letters), so vents, screws, serrations, numbers and engravings are typed, not modelled. `-` is only cut once it's Pack-a-Punched and has its light at the bottom, `=` only at level II. **To add a gun**: its boxes first, look at it from the hip and from the side, then the letters, then `reload`, `grip`, `fore` in `armory.gd` and its line in `guns.gd`. What you see most is its back, its top and the left side: spend the blocks there. Everything of a gun that moves together is one mesh and one draw, all in one material (`Armory.paint()`, `forged` in `paint.gd`): the colours are in the mesh, and UV says how metallic and rough each block is, or below 0 how much it glows.
- **Cutting one takes 2 to 10 ms**, so it's done on the other thread, one after the other, once the menu is there (`make_ahead` in `guns.gd`: all guns and attachments at level 0, then I, then II, about 1.5 seconds in a browser). Whatever is needed sooner is made at once. The tests make only what they use. The mesh of an attachment that lies on a moving part hangs inside that part's mesh, so it's thrown away with it.
- **Where a shot goes** is always where the barrel points (`aim_way`), also from the hip, and the crosshair goes along with it; the user saw at once that the minigun shot somewhere else. `drift` is how far that is from where you look: the gun comes after a turn, swings past and settles, wobbles with your steps and breath, and climbs as it kicks. Whatever turns the gun while it can shoot belongs in there. Your view has weight too (`carry`): it's a little behind the mouse, goes past and comes back. It's stepped with every frame, like the mouse, or it would stutter.
- **What a shot looks like** (`fire.gd`): every gun has a fire of its own shape (`ALL`), turned, stretched and thinned out by the shader so no two shots are alike, violet and bigger at level I, and at level II a picture (`SIGNS`): a cross, a coffin, a skull. Shots leave thin streaks (`tracer`), because wide ones hid the fire. It goes by frames (`_process`), because the flash comes on with the next step and lasts only two or three. A picture leaves the barrel, grows and burns apart block by block, and a gun that never stops shows it only now and then (`other`): the honeycomb of the SMG II, the same with each shot, was "just one static ring of smoke" to the user. `smokes` throws smoke out of the barrel and out of the gun's sides, no two shots alike, fast at first and soon stopped by the air, so it fills the whole way instead of hanging in one place, and tells `bits.flare` where it flared up: that lights whatever blood and smoke is near, also from inside. Then the hot barrel goes on smoking (`warm`, `smoulder`): a thread of single small blocks, thicker the longer you've shot, that curls as one because blocks that left at nearly the same time curl the same way. Smoke crumbles into smaller blocks instead of fading, and close to where you aim it's thin (`seen` in `bits.gd`), or it hides who comes at you. Everything else that shoots has one too (`at_end`): the iron coffin, drones, the Apache, friends. A blade leaves an arc (`sweeps`) made from the poses of the slash. Empty shells (`brass.gd`) are worked out once as they fly out, and the shader does the rest, so hundreds may lie about.
- **Aiming** (right click): `Guns.add_sight` puts iron sights on every gun (`IRONS`: most have their own kind, and they must stand on the gun), or an optic once Pack-a-Punched (`OPTICS`), and leaves the point to look through as `sight` on the model. `move_weapon` brings that point to the middle of the view. The gun keeps moving with recoil, breath and steps while aimed; the reticle shows where the barrel points (`aim_way`) and shots go there. Never lock it to the middle of the screen. The reticle glows inside the glass (`lens.gd`), at about its real size, never on the HUD: the user found that flat and too big. The scope magnifies only what's in its lens, from a copy of the screen, so anything see-through is missing in it. Sights zoom only a little (`SIGHTS`), because the user wants to see what comes from the sides. The gun is scaled to cancel the zoom.
- **Arrows** fly (`flies` in `guns.gd`), unlike bullets, which hit at once. Both go through `trace` and `deal` in `player.gd`. An arrow makes a small hole and never bursts anyone, or it would have nothing to stick in. `string` in `armory.gd` says where a string runs, and `pull` bends the limbs. Each gun has its own shot in `sfx.gd` or `foley.gd`.
- **Bolts pin the living** (`stake.gd`; the user: they were dead before they ever hung there): with a wall within `FAR` behind it, a bolt to the body leaves a zombie `KEEPS` of its health and nails it up, where it struggles, breaks the bolt and gets off with a hole in it. Heads, bosses, brutes, crawlers and whoever has no wall behind them just take the damage. Everything that throws it tears it off, and dead it stays hanging.
- **The bow's chain** (LONG GOODBYE II, `chain.gd`): `volley` in `guns.gd` nocks three arrows at once, each of them ammo. The middle one flies as before. The outer two are pulled apart until the chain is taut, and what it goes through is cut along it (`halve` in `enemy.gd`, one body a step through `later`). They scrape along walls for a while before they bite, further the more you drew, so in a hall it goes from wall to wall and then hangs across it (`trap`: walkers trip, runners are cut). A post between them catches it (`snag`), and an arrow that's still flying swings around whatever holds the other end (`leash`). You hold the bow flat (`bow_roll`), the chain flies in the plane of its limbs, and leaning tilts both. Nobody can have its arrows until it lets go. `again` in `guns.gd` is what only the second Pack-a-Punch changes, and `second` in `armory.gd` the parts it adds. Packed arrays are shared, not copied, when you assign them: `duplicate()` to keep the old one.
- **The bow** comes up first, then the string comes back to your cheek. `loosed` is how far it was drawn when you let go: the string hand flies open from there, back over your shoulder for the next arrow.
- **What attachments do to zombies**, for anything else that wants it: `smith.light` sets somebody on fire, which hurts, spreads and ends in a black body (it uses the KABOOM's flames and its one light), `electrify` puts them in the circuit, `e.hark` makes them stand still and listen, and `e.lose_track` lets them wander off without knowing where you are. The last two only work on the machine that moves the zombie, so friends are told (`toll`, `smothered`, `lit` in `coop.gd`). Planned next: a skill tree that unlocks options more than power.

- `brass.out` schedules the sound at first contact for every gun, including friends. The shader and the sound share the flight time and velocity. No ground, no clink. The Apache, belt and drone have different cases.

## Files

| File | What it does |
|---|---|
| `game/arrow.gd` | Arrows and bolts: flying, dropping, sticking in things, being picked up again. |
| `game/stake.gd` | A crossbow bolt that pins somebody alive to a wall: the slam, the struggle, breaking the bolt and getting off it. |
| `game/chain.gd` | The chain between two arrows of the bow at its second Pack-a-Punch: a rope that cuts, and hangs there as a trap. |
| `game/press.gd` | The Pack-a-Punch machine: what it looks like and its 5 seconds of work. |
| `game/fire.gd` | What comes out of each gun when it goes off: its fire, its smoke and the light in it. |
| `game/brass.gd` | Empty shells that fly out, bounce and stay on the floor. |
| `game/armory.gd` | What guns look like: parts, moving groups, hands, and each gun's own reload as keyframes. |
| `game/forge.gd` | Builds them out of small blocks: what each is painted with, what's cut into a box and what stands out of it. |
| `game/lens.gd` | The glass of optics: reticles, coating, and the scope's magnified picture, in one shader. |
| `game/guns.gd` | Table of every gun: numbers, specials, looks, sound, Pack-a-Punch changes. Add guns here. |
| `game/fits.gd` | Table of every attachment the gunsmith has: price, what it changes, looks. Add attachments here. |
| `game/ice.gd` | A patch of BLACK ICE on the floor: its plates, crystals and crumbs, and how it freezes and melts. What it looks like inside is `frost` in `paint.gd`. |
| `game/smith.gd` | What attachments do while you play, and how they move: fire, current, ropes, ice, smoke. |
| `game/lob.gd` | Something thrown that flies in a curve until it hits something. |
