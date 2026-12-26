---
paths:
  - "game/player.gd"
  - "game/limbs.gd"
---

# You: how you move, your body, your arms

- **Movement** in `player.gd` runs on springs (`Spring`): `neck` and `body` move the head, `wrist` and `arms` the weapon, `torso` your shoulders, `kick` and `shove` are recoil (`KICK` per gun). To react to something, add to a spring's `speed`; never set the pose. `camera` only turns where the player points it; everything else moves `head`, which it sits on. Move the weapon more than the view and turn the view as little as you can, or people get seasick.
- **Weight:** every gun has a `weight` in kilos (`guns.gd`). `heft` comes from it, and decides how long you take to get going and stop (`walk`), how far the gun trails a turn, swings and overshoots, and how late it settles. `jolt` leaves your head and gun behind when you speed up or stop.
- **Steps** are `bob`: a foot lands at every multiple of PI, which is where `plant` plays its sound and lets your weight down, a little different each time (`gait`). Between two steps you rise over the hip. You never stop with a foot in the air, and when you turn on the spot your feet follow. Anything multiplied by `gait` must be zero, or go through a spring, when a foot lands, or it jumps.
- **Your body** (`limbs.gd`) is placed in the world, so a foot stays where it was put. `feet` lift and land with `bob`, which keeps them in step with the sound. When you look down you bend over (`bent`), or you'd see into your own belly. Your legs, arms and gun throw your shadow themselves, and `show_shade` puts a chest and a head between them that are never drawn, so it does whatever you do.
- **What you've been through shows:** badly hurt you limp on the left leg and sway (`lame`), out of breath your shoulders heave with each `pant` (`heave`), and `hurt` throws you the way the blow went.
- **Arms** (`show_arms`) run from shoulders that only turn with your body (`STANCE` per weapon) over an elbow to wherever `hand_of` says each hand is, so they bend by themselves whenever a gun or a hand moves. A gun model only has hands (`shape` in `armory.gd`: fist, cup, support, shaft, hook ...; a second one for reloading). Each has a `wrist`, where the arm joins, and a `way` the forearm would like to come from, which decides where the elbow goes. An arm is as long as an arm (the user hated how it stretched): a shoulder comes forward a little when you reach (`socket`), then the gun comes nearer (`keep_hold`), and the free hand only touches what it can reach (`too_far`).
- **The free hand** (`touch`) by itself lets go only of the guns in `LIGHT`, never of one that needs both hands (that takes F, see `holds.gd`): on a railing or a wall when nobody's shooting, or against a zombie that's nearly on you (`hold_off`). That one (`kept` in `enemy.gd`) comes right up to you, leans on your fist and snaps past it, and your fist goes exactly where its jaw or shoulder goes (`contact`). No random shaking and no wrist bent back: the user called both fake. It's only for show, it can still hit you. The hand on the gun hides while it's out, so you never have three. Whatever needs both hands goes in `hand_free`.
- **Getting out of trouble:** C dodges (`dodge`, then `lunge`: one long, low stride of over 4 m that ends with a foot slamming down; nothing hits you for most of it) and V hits with the gun (`melee`; `strike` moves the gun: pistols whip with the right hand alone, everything longer drives its butt into them, as the user asked). Both cost stamina, like sprinting, because the user wants the game tense, not run and gun. `stagger` in `enemy.gd` knocks a zombie off balance and spoils what it was about to do. In a browser never use Ctrl for anything: Ctrl and W closes the tab.

- `brass.out` owns the sound of spent cases. Never schedule another one from the trigger.

## Files

| File | What it does |
|---|---|
| `game/player.gd` | Movement, health, perks, carrying and firing guns, key bindings. |
| `game/limbs.gd` | Your own body: arms with elbows, the legs under you, your shadow, and the left hand when it lets go of the gun. |
