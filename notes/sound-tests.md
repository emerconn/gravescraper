---
paths:
  - "test/check_sounds.*"
  - "test/compare_sounds.mjs"
  - "test/match_sounds.*"
  - "test/sound_changes.mjs"
  - "test/hear.*"
  - "test/picture.mjs"
  - "test/audio.sh"
  - "test/fetch_references.sh"
---

# Scenes for listening: which `--fight` plays which sound (Codex)

How the game should sound, and how to listen, is in [SOUND.md](../SOUND.md). Below is what each scene of `node test/check_sounds.mjs --fight=...` plays, and what to check.

## Run a scene

- `node test/check_sounds.mjs --fight=blood,shock,pillow` runs the real mixer in real time. One render, a fresh arena for each name, 180 seconds per name. A failed check names the scene at the end. A broken `sfx.gd` stops the whole run before rendering, so a compile error never costs the timeout for every scene.
- At most three recordings at once, none while the user plays. `--out=take1` keeps the waves, pictures and `.game` in a new `reference/take1/` folder. Without `--out` only one run can use `reference/.game`. Add `gun_pillow` to save all takes of that sound. Without `--fight`, every take is saved. The shockwave peak is checked in memory on every run.
- `--fight=behind,brute_rush,pistol_II,reload_pistol,stairs,black_room --headphones --stress` checks both master peaks, the temporary crate and pressing and releasing keys across scenes.
- `airlift` runs from the falling title through the pistol catch and salute. Check that the transport motor and the wind on the rope end. `airlift_skip` leaves the rope in flight.
- `--fight=flyby,airlift,apache,kamikaze,drone,crow,plummet,window,hurler` checks passing sounds. `flyby` takes the same path past the player for each motor and tests a turn, slow movement and a jump in position.
- The playback map and `checkCalls` also follow `toss`, `on_landing`, `show_blast`, `blast` and `engine`. Count commas outside nested calls, lists, strings and dictionaries. Check computed choices in a recorded scene.

## Compare three designs

`node test/compare_sounds.mjs reference/blood.json --fight=blood blood_floor gore` records three designs at once. Put three names in `reference/blood.json`. Each change replaces one exact match in the container copy of `sfx`, `foley`, `sounds` or `mixer`. An empty design uses the checkout unchanged.

```json
{
  "light": {"sfx": {"blood_floor = 0.0": "blood_floor = -15.0"}},
  "base": {},
  "heavy": {"sfx": {"blood_floor = 0.0": "blood_floor = 7.0"}}
}
```

`--both` records the same list on speakers and headphones after one render. Each `compare-*` folder keeps the mix and short listening copies, filtered mono for laptop and stereo for headphones. Compare integrated loudness, sample peaks and four frequency bands before MP3 encoding. Masking estimates how much energy in the first 1.2 seconds of `blood_floor` would hide under `gore` (default cover `gun_pistol`) starting together. Compare the two separate recordings in 20 ms steps. Listen to the fight for real timing and distance.

## Guns and wounds

- `--fight=room_roof,room_church,room_morgue,room_tile,room_club,room_worm --both` records six 24-second fights per output. The first rifle shot is by the stairs. Listen for a scream, a warning or the slide down the worm tunnel, and a KABOOM. Compare the quieter morgue on tower 11 with the boilers in `room_tile` on tower 861501.
- `--fight=room_crypt --both` adds a gun drone on tower 264315, floor 2. Listen for the motor and a single shot under stone before the walkers arrive. The `noises` suite follows the drone, pistol and steps through the bus sends to World.
- `--fight=acoustics,shaft,spinup` checks an output change under a ceiling, a wall breach, a panel coming down, a shaft and boarding the iron coffin.
- `--fight=landings,crowd_chunks` checks a silent slide, three impact speeds, a gun against a wall, twelve lumps together and a close shotgun fight on floor two. Only the nearest lump sounds. All contact reports stop.
- `--fight=ducking` measures the same bed before and after compression with a rifle, a fist, a suppressed shot and a muted gun. `--fight=crowd_rifle,crowd_smg,crowd_sawed,crowd_nuke` plays two minutes on floor eight. Listen for voices between shots and a steady crowd under bursts.
- `--fight=pillow,pillow_hits` compares the bare SMG with every level of Dead Man's Pillow, a friend's shot, a wall and a walker. All eight takes must end before the next round at the slowest upgrade pitch, also at level II, and a friend's shot stays dry. The burst must stay distinct through the impacts.
- `noises` checks for a drop in high frequencies between the muzzle pop and the bolt on every suppressed SMG round. A steady hiss across the gap sounds like shaking sand.
- `--fight=roof_pillow` puts the suppressed SMG through the minute on floor four.
- `--fight=innards,pillow_hits` checks the ribs, lung, heart and belly separately from the gun, then together with the gun. Count the 11 pulses after death because death restarts the heart.
- `--fight=belly,mouth` checks all five belly hits in order or the throat strike, turn and withdrawal before the body lands.
- `--fight=blood` follows three sprays to the ground and checks walls and small drops stay quiet.
- `--fight=brass` listens for the four sizes at first contact and checks the one thrown off the roof stays quiet.
- `--fight=hurt_reload,hearing` compares pistol reloads at full health, at 10 and after healing, then checks hearing after a fall. `noises` checks the mixer path for every reload event.
- `--fight=hearing,braced` checks the World filter through a blast, standing, low health, healing and a change of floor during the ram's death. `faint` can stay high while the heart pounds. Check the actual filter too, as `chaos` does.

## Enemies and hands

- `--fight=leech,face_slip` checks the leap, seal, bite and a single feeding loop. The loop must last across bites and stop when the player pulls the parasite off or loses the hold.
- `--fight=box_sleeve,fourth,full_hand,sleeve` checks the arm climbing your sleeve out of the box, the fourth escape with each hand state, then the enemy hanging from your sleeve at the edge.
- `--fight=chant_cut,chant_floor,priest_cut` interrupts a cast just after the reply begins. Check both voices and the beam. `amid`, `amid2` and `hangs` also check the bell, running motors and the sounds of the rescuer's grip.
- `--fight=cliff_hand` checks the downswing, slap, retreat and two pulls before the throw.
- `--fight=worm_pass,worm_meal,worm_spills,room_worm` checks the moving mouth, swallowing and escape, death, the end of both loops and a tunnel slide.
- `--fight=ride_grip,ride_duck,ride_rim` compares the closing fist, a duck, knuckles and the final bellow at the edge.
- `--fight=locks,drop_slab` hears the hanging load, lock damage and a fall on eight walkers. The steel stops before the blow, pitch returns at the blow and the muffling in the hole clears.
- `--fight=skyline` follows the separate tower from first crack through the crossing, street hits and dust filter.
- `--fight=bridge_hit,bridge_fight` checks windows and impact, the crowd inside, a leaking pipe, the tear and the delayed street blow.
- `--fight=turn_voice,face_voice,voice_pack` checks the same groan in both directions, a head in motion, a tagged voice from a friend and a zombie freed mid-cry. `behind,surrounded,brute_rush` checks warnings.
- `--fight=pressure,pressure_tide,crowd_rifle,crowd_smg` gives two minutes of fights. `tower_quiet,roof,escape` measures the synchronized tower layers, briefly mutes the drone and checks health, death, the last kill and the silence at the bottom.
- `--fight=mast,mast_off` records the Climber on floor 10, including a strike, a cancelled warning and shooting the mast off.
- `--fight=zip_fire,zip_wait` checks an early tap, the missed window, a second glint and the shot through to the upward pull.
- `--fight=iron_tip,iron_drop,iron_escape` checks the last loose bolt after the street impact and the separate door kick and release on escape.
- `--fight=spinup,mech` taps the trigger below firing speed, resumes during the coast, holds until the vent and automatic restart, then checks leaving the suit and ejection.
- `--fight=iron_fist,vise` compares a missed punch, a walker, a brute, both together and a boss before the claw closes on a walker and a brute.
- `--fight=ammo_cross,ammo_half,ammo_floor,ammo_full` checks left and right passes, walls, a stopped round, the soldier and the dropped belts. Compare `--fight=roof,ammo_roof` for a fight with belts going off to the left, right and behind at 13, 22 and 37 seconds.
- `--fight=shock` records a generator catching seven zombies, through the release.
- `--fight=bomb_boot,blade_bomb,blade_load` plays the dropped warhead. The suite `carry` checks both sound calls and both distances.

## Falling, floors and the outside

- `--fight=dragged` records the player being dragged to the edge. `--fight=boot` kicks the first one in the face. `--fight=window` brakes into the room below and checks both loops stop and hearing comes back. `--fight=plummet` misses every window.
- `--fight=glass_shot,elbow,return_inside,window` breaks a window with a shot, an elbow, an enemy and the falling player. A second shot through the hole must stay clear of glass.
- `--fight=ledge,rig` checks that the wind stops and footsteps below the grating still sound.
- `--fight=leave_fire,leave_coffin,leave_stairs,stair_seal` changes floor during a burning cry, a moving lid and rising stone, then finishes the climb normally. No more callbacks from a discarded floor.
- `--fight=fallout,quench,kaboom,leave_fire` checks one continuous fire after the nuke on floor 2 of 552994, a burning pallet breaking, rain on a second pallet and a change of floor with fire still burning.
- `--fight=storm --both` plays thunder close to the left, far to the right, across the sky, on the roof and finally six metres away during rifle fire. Listen through the crackle and clap for the rifle coming back.
- `--fight=pursuit` waits for the tower to bury the player and checks the speed and end of the tower's rumble. `--fight=escape` records the bot running from floor 5 to the grave.

## Files

| File | What the file does |
|---|---|
| `test/check_sounds.mjs`, `test/check_sounds.gd` | Records the real mix, single sounds or whole scenes, and says how loud each is. |
| `test/compare_sounds.mjs` | Records three designs and compares both outputs. |
| `test/match_sounds.mjs`, `test/match_sounds.json` | Measures real recordings and writes `game/shapes.gd`. |
| `test/fetch_references.sh` | Downloads the CC0 recordings into `reference/`. Never commit or ship the recordings. |
| `test/hear.mjs`, `test/hear.gd` | Estimates which sounds get lost on laptop speakers. |
| `test/sound_changes.mjs` | What the game plays differently since the last review in issue #40. |
| `test/picture.mjs` | Draws sounds as pictures: time across, pitch up. |
| `test/audio.sh` | ffmpeg, ffprobe and sox in Docker. |

- `--fight=first_gun,company` checks the first gun rack with empty pockets, then exact change. The first floor no longer has a soldier handing over a gun.
