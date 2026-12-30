---
paths:
  - "game/player.gd"
  - "game/loadout.gd"
  - "game/blows.gd"
  - "game/limbs.gd"
  - "game/hurdle.gd"
  - "game/near.gd"
---

# The player: how the player moves, the player's body and arms

Movement and view run on springs, so everything has weight. Most important: move the gun more than the view, and never draw where an arm ends.

## Files

| File | What the file does |
|---|---|
| `game/player.gd` | Movement, health, perks, key bindings, and how the gun in the player's hands moves. What a shot does is in `shots.gd` ([guns](guns.md)), and parasites on the player's face are in `stab.gd` ([parasite](parasite.md)). |
| `game/loadout.gd` | The guns the player carries (`player.loadout`): taking, filling and swapping guns, parts on a gun, into the Pack-a-Punch and back, and the gun in the player's hands (`draw_gun`). `weapon()` in `player.gd` is the gun in the player's hands. |
| `game/blows.gd` | Hitting by hand (`player.blows`): V, the blow with the gun, and the slashes of the scythe: what the blow hits, and how gun, hands and blade move. |
| `game/limbs.gd` | The player's own body: arms with elbows, the legs under the player, the player's shadow, the blood on the player's clothes, and the left hand when the left hand lets go of the gun. |
| `game/hurdle.gd` | Over a railing with a hand on the railing (`player.hurdle`): which railing, where the player lands, the way there, and what hand, boots and view do meanwhile. |
| `game/near.gd` | Keeps the gun, the gloves on the gun and the sleeves whole before a wall, a crate or an enemy (`player.near`). |

## The rules here

- **Never set the pose, add to a spring's `speed`** (`Spring` in `player.gd`): `neck` and `body` move the head, `wrist` and `arms` the weapon, `torso` the player's shoulders, `kick` and `shove` are recoil (`KICK` per gun in `shots.gd`).
- **The view:** `camera` only turns where the player points the camera; everything else moves `head`, which the camera sits on. Move the weapon more than the view and turn the view as little as possible, or players get seasick.
- **Anything multiplied by `gait`** must be zero, or go through a spring, when a foot lands, or the value jumps.
- **Whatever needs both hands** goes in `hand_free` in `limbs.gd`.
- **Something a moment later** (`soon` in `player.gd`): a timer of the tree outlives the game, and a helper that isn't a node (a blow, the throat, the bow) then uses what is freed. T and NEXT in the middle of a stab with an arrow ended the app.

## Moving

- **Weight** (`weight` in `guns.gd`, in kilos; `heft`): decides how long the player takes to get going and stop (`walk`), how far the gun trails a turn, swings and overshoots, and how late the gun settles. `jolt` leaves the player's head and gun behind when the player speeds up or stops.
- **Steps** (`bob`, `plant`, `gait`): a foot lands at every multiple of PI, which is where `plant` plays the foot's sound and lets the player's weight down, a little different each time. Between two steps the player rises over the hip. The player never stops with a foot in the air, and when the player turns on the spot the feet follow.
- **What the player has been through shows** (`lame`, `heave`, `hurt`): badly hurt the player limps on the left leg and sways, out of breath the player's shoulders heave with each `pant`, and `hurt` throws the player the way the blow went.
- **Tense, not run and gun** (the user): dodging, hitting and sprinting all cost stamina.

## Getting out of trouble

- **C dodges** (`dodge`, then `lunge`, `DODGE`): one long, low stride of over 4 m that ends with a foot slamming down. Nothing hits the player for most of the stride.
- **V hits with the gun** (`melee`, `strike` in `blows.gd`): pistols whip with the right hand alone and the bow with the left (`WHIPS`), every longer gun drives the butt into the enemies, as the user asked, and a gun with a bayonet stabs.
- **V kept down** (`v`, `puts_away` in `blows.gd`; the user) puts away what the player hits with, or gets the axe out. With no enemy in reach the blow waits until the player lets go of V, so the player doesn't chop at nothing.
- **A blow knocks a zombie off balance** (`stagger` in `enemy.gd`) and spoils what the zombie was about to do.

## Over a railing (`hurdle.gd`)

The user, beside a ramp of a rig: "i cant jump over the stairs when [the stairs are] angled like this". To try: `go railing` in the console on a rig, or the first line of the things to try.

- **Space before a railing** takes the player over: the sloping railings of ramps from both sides, the railings of walkways down to the floor, and the railing on the kerb of a shaft when a walkway hangs below. Also when Space came too early and the player is already in the jump. Only towards the railing, and only when the player looks over the railing.
- **Why a jump never did that:** the fence of a ramp (`FENCE`) stands 1.7 m over the steps, and a jump lifts the boots 1.4 m. So on the way over the player has no body to bump into (`collision_mask`), and `let_go` gives the body back, whatever ends the vault.
- **The railing is found with rays on the layer `RAILS`** (`finds`), and the slope comes from the top face of the railing. Railings on a kerb are only drawn, so the kerb says where such a railing is.
- **As high as `TALL`**, measured from the floor the player jumped from. Higher up the ramp Space is only a jump.
- **Room first** (`plans`): a place to stand behind the railing at most a storey below, and a free way for a body with the legs drawn up. Without room Space is the old jump. A railing with nothing but air behind stays with `vault` in `edge.gd`.
- **`hurdle.vault` is asked before `edge.vault`:** beside the low end of a ramp in a shaft `edge.gd` finds an edge, and the player went over that edge through the railing.
- **The hand stays on one place** (`grip`, `clenched` in `limbs.gd`). That only works while the player's eyes are no more than `EYES` over the railing: any higher, and the arm is too short.
- **With the left hand busy** the hold is `hurdle` and not `vault`: the boots go over without the hand, a reload goes on, and the player keeps club and axe. (A jump always lets go of a throat, see `throat` in `holds.gd`.) With a pair of pistols the left fist comes down on the railing, pistol and all (`props`).
- **One press of Space is one vault** (`spent`), or the player went back over the other railing of the ramp at once.
- **The stairs to the next floor** need nothing of this: without a railing and a fence a jump gets the player onto the side.

## The body (`limbs.gd`)

- **Feet stay where the feet were put** (`feet`): the player's body is placed in the world. `feet` lift and land with `bob`, which keeps the feet in step with the sound.
- **Looking down the player bends over** (`bent`), or the player would see into the player's own belly.
- **The shadow** (`show_shade`): the player's legs, arms and gun throw the player's shadow, and `show_shade` puts a chest and a head between the arms and legs that are never drawn, so the shadow does whatever the player does. `shade.gd` throws the shadow for all pieces ([light](light.md)): a piece of the player or of the gun never throws a shadow alone.
- **Blood gets on all the player wears** (`wears`, `stains`, `splashed`, `dries`; the user, 2026-12-26: on the entire player, not only on hands and gun): every piece has a material alone, so what is nearest to the bleeding enemy gets most. The stains build up over several kills, dry brown, and wear off or wash out in the rain. `soiled` in `paint.gd` draws the stains.
- **Blood elsewhere:** friends' bodies are built from the same pieces and get bloody the same way (`mate.gd`). Gun and gloves are in `grime.gd`.

## Arms (`limbs.gd`)

- **From shoulder to hand** (`show_arms`, `STANCE`, `hand_of`): arms run from shoulders that only turn with the player's body, over an elbow, to wherever `hand_of` says each hand is. So the arms bend without more code whenever a gun or a hand moves.
- **Hands of a gun model** (`shape` in `armory.gd`): a gun model only has hands (fist, cup, support, shaft, hook ...; a second hand for reloading). Each hand has a `wrist`, where the arm joins, and a `way` the forearm would like to come from, which decides where the elbow goes.
- **An arm is as long as an arm** (the user hated how the arm stretched): a shoulder comes forward a little when the player reaches (`socket`), then the gun comes nearer (`keep_hold`), and the free hand only touches what the hand can reach (`too_far`).

- **The gun goes over the left arm** (`clears`, `off_arm`, `OVER` in `limbs.gd`; the user, 2026-12-29: never shoot through the arm): whatever the left hand holds, each step measures how near the gun and the first metre of the shot come to the left arm, and the right hand lifts the gun just far enough, tipped to the left, with the elbow out. The gun only moves and tips, so the shot goes where the shot would have gone. `clears` is the last thing in a step that moves the gun: a new pose for the gun goes before `clears`.
- **Which holds need that** (measured with a look all round): the post and the railing on the crane's floor, the ear of the brute, and the edge while the player looks along the wall. With a throat, a club, the staff, the axe or the brute's arm the left arm is never in the way.

## The gun never sinks into a wall (`near.gd`, issue 86, 2026-12-30)

- **Twins of the materials** (`twin`): while something solid is within `ROOM` of the gun, whatever the player holds wears a twin of the usual material, and the chip takes a twin for 5 to 6 cm away (`Z_CLIP_SCALE` in the shader). Size, light and shadow stay.
- **Only near something solid**, because a twin also lies over empty shells, smoke and rain between gun and eyes. With nothing near, the picture and the work are as before.
- **Counted with a robot player close to walls**: part of the gun was in a wall for 2 seconds of each minute with the pistol and 5 to 15 with longer guns, and never since then. Frames and shadows cost the same.
- **The lift before a wall straight ahead stays** (`close` in `player.gd`), or a long barrel looks painted over the wall.
- **Never `Z_CLIP_SCALE` in the shader that everything shares** (`paint.gd`): the engine then draws all shadows without the cheap shared shader. For the same reason a shadow never wears a twin (`plain`, in `shade.gd`).
- **A glove on something in the world never wears a twin** (railing, edge, throat, door, an enemy the player holds off), or the glove lies over what the glove holds. What the player carries in the left hand (axe, club, staff, a brute's arm) does, but not in a blow.
- **A new setting of a material on the gun** that changes while the player holds the gun goes through `Near.tell`, or the twin doesn't hear of the setting.

## The free hand (`touch` in `limbs.gd`)

- **Without a key** the hand lets go only of the guns in `LIGHT`, never of a gun that needs both hands (letting go of a two-handed gun takes F, see `holds.gd`): on a railing or a wall when nobody is shooting, or against a zombie nearly on the player.
- **Holding a zombie off** (`hold_off`, `contact`; `kept` in `enemy.gd`): the zombie comes right up to the player, leans on the player's fist and snaps past the fist, and the fist goes exactly where the zombie's jaw or shoulder goes. No random shaking and no wrist bent back: the user called both fake. Holding off is only for show, the zombie can still hit the player.
- **Never three hands** (`show_hand`): the hand on the gun hides while the free hand is out.

## Sound

- A suppressed burst can hide behind the hit sounds. Let impacts follow the bolt at 40 ms and use the attachment's `hushed` gain (`land` in `shots.gd`). Keep the usual timing and level on other guns.
- `brass.out` owns the sound of spent cases. Never schedule another one from the trigger.
