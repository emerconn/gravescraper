---
paths:
  - "game/player.gd"
  - "game/loadout.gd"
  - "game/blows.gd"
  - "game/limbs.gd"
---

# You: how you move, your body, your arms

- **Movement** in `player.gd` runs on springs (`Spring`): `neck` and `body` move the head, `wrist` and `arms` the weapon, `torso` the player's shoulders, `kick` and `shove` are recoil (`KICK` per gun in `shots.gd`). To react to something, add to a spring's `speed`; never set the pose. `camera` only turns where the player points the camera; everything else moves `head`, which the camera sits on. Move the weapon more than the view and turn the view as little as possible, or players get seasick.
- **Weight:** every gun has a `weight` in kilos (`guns.gd`). `heft` comes from the weight, and decides how long the player takes to get going and stop (`walk`), how far the gun trails a turn, swings and overshoots, and how late the gun settles. `jolt` leaves the player's head and gun behind when the player speeds up or stops.
- **Steps** are `bob`: a foot lands at every multiple of PI, which is where `plant` plays the foot's sound and lets the player's weight down, a little different each time (`gait`). Between two steps the player rises over the hip. The player never stops with a foot in the air, and when the player turns on the spot the feet follow. Anything multiplied by `gait` must be zero, or go through a spring, when a foot lands, or the value jumps.
- **The player's body** (`limbs.gd`) is placed in the world, so a foot stays where the foot was put. `feet` lift and land with `bob`, which keeps the feet in step with the sound. When the player looks down the player bends over (`bent`), or the player would see into the player's own belly. The player's legs, arms and gun throw the player's shadow, and `show_shade` puts a chest and a head between the arms and legs that are never drawn, so the shadow does whatever the player does.
- **What you've been through shows:** badly hurt you limp on the left leg and sway (`lame`), out of breath your shoulders heave with each `pant` (`heave`), and `hurt` throws you the way the blow went.
- **Blood gets on all the player wears** (the user, 2026-12-26: on the entire player, not only on hands and gun): every piece in `limbs.gd` has a material alone (`wears`, `stains`), so what is nearest to the bleeding enemy gets most (`splashed`), the stains build up over several kills, dry brown, and wear off or wash out in the rain (`dries`). `soiled` in `paint.gd` draws the stains. Friends' bodies are built from the same pieces and get bloody the same way (`mate.gd`). Gun and gloves are in `grime.gd`.
- **Arms** (`show_arms`) run from shoulders that only turn with the player's body (`STANCE` per weapon) over an elbow to wherever `hand_of` says each hand is, so the arms bend without more code whenever a gun or a hand moves. A gun model only has hands (`shape` in `armory.gd`: fist, cup, support, shaft, hook ...; a second hand for reloading). Each hand has a `wrist`, where the arm joins, and a `way` the forearm would like to come from, which decides where the elbow goes. An arm is as long as an arm (the user hated how the arm stretched): a shoulder comes forward a little when the player reaches (`socket`), then the gun comes nearer (`keep_hold`), and the free hand only touches what the hand can reach (`too_far`).
- **The free hand** (`touch`) without a key lets go only of the guns in `LIGHT`, never of a gun that needs both hands (letting go of a two-handed gun takes F, see `holds.gd`): on a railing or a wall when nobody is shooting, or against a zombie nearly on the player (`hold_off`). The held-off zombie (`kept` in `enemy.gd`) comes right up to the player, leans on the player's fist and snaps past the fist, and the fist goes exactly where the zombie's jaw or shoulder goes (`contact`). No random shaking and no wrist bent back: the user called both fake. Holding off is only for show, the zombie can still hit the player. The hand on the gun hides while the free hand is out, so the player never has three hands. Whatever needs both hands goes in `hand_free`.
- **Getting out of trouble:** C dodges (`dodge`, then `lunge`: one long, low stride of over 4 m that ends with a foot slamming down; nothing hits the player for most of the stride) and V hits with the gun (`melee` in `blows.gd`; `strike` moves the gun: pistols whip with the right hand alone, every longer gun drives the butt into the enemies, as the user asked). Both cost stamina, like sprinting, because the user wants the game tense, not run and gun. `stagger` in `enemy.gd` knocks a zombie off balance and spoils what the zombie was about to do. In a browser never use Ctrl for anything: Ctrl and W closes the tab.

- A suppressed burst can hide behind the hit sounds. Let impacts follow the bolt at 40 ms and use the attachment's `hushed` gain. Keep the usual timing and level on other guns.
- `brass.out` owns the sound of spent cases. Never schedule another one from the trigger.

## Files

| File | What the file does |
|---|---|
| `game/player.gd` | Movement, health, perks, key bindings, and how the gun in the player's hands moves. What a shot does is in `shots.gd` ([guns](guns.md)). |
| `game/loadout.gd` | The guns the player carries (`player.loadout`): taking, filling and swapping guns, parts on a gun, into the Pack-a-Punch and back, and the gun in the player's hands (`draw_gun`). `weapon()` in `player.gd` is the gun in the player's hands. |
| `game/blows.gd` | Hitting by hand (`player.blows`): V, the blow with the gun, and the slashes of the scythe: what the blow hits, and how gun, hands and blade move. |
| `game/limbs.gd` | The player's own body: arms with elbows, the legs under the player, the player's shadow, and the left hand when the left hand lets go of the gun. |
