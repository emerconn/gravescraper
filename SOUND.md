# How Gravescraper sounds

Codex directs the sound. [Issue #40](https://github.com/emerconn/gravescraper/issues/40) holds the full record of shipped work, current work, open questions and new feedback.

The player should be afraid before anything attacks, feel a racing heart, feel unstoppable when the player hits back, and know this game with closed eyes. As of 2026-12-25 the sounds are good, but the user says the sounds aren't immersive, terrifying, powerful or unique enough yet. The sounds were made to be correct, one at a time, and nobody asked what the sounds make the player feel.

## The direction

**The idea: the tower is a grave, and the tower is alive.** Fear is made of the building and what's buried in the building: groaning girders, lift cables under strain, wind in hollow steel, cracked bells, earth, stone, bone, throats. No stock horror strings, no jump-scare stings, no ordinary zombie growls.

**Fear has a shape.** Each floor goes through the stages below, and never stays in one stage for long:
1. **Dread:** almost silent. Something is wrong and you can't see what. One small sound where there should be none.
2. **Hunted:** the enemy is near, and the player knows from where. The world gets smaller: the player's breath, the player's heart, the enemy's steps.
3. **The fight:** loud, physical, close. The player hears what the player does to the enemies.
4. **The release:** the last one falls, everything lets go, and the quiet afterwards isn't quite empty.

Silence is the strongest sound you have. Something loud only frightens after something quiet.

**Wind on cloth.** `gust_luck` follows the shader's first random value. A light strip rustles around 0.48 seconds after the front and a long or heavy banner slaps around 0.91 seconds. Check `--fight=flag,gusts`.

**One room follows the player.** `listen_room` in `game/sounds.gd` reads the shell, ceiling and nearby wall holes. `Sfx.move_room` slides the World reverb and fades both outdoor delays inside. Keep the hand sounds dry and the rear delay separate. The stairs have an open roof even in the cathedral, but the lobby walls still answer. Try `--fight=room_roof,room_church,room_tile,room_club,room_worm`.

The cathedral and morgue keep the original decay at half the original reverb level. The boilers keep the louder tile reflections. The fallen skyscraper uses the short office echo. Check `--fight=room_church,room_morgue,room_tile,bridge_fight,room_worm`.

The wall of skulls on tower 264315 is the Catacombs. Give stone a short answer and keep the long, muffled tail for shafts. Under a ceiling the outdoor delays fade out, wind and rain drop another 8 dB and the danger rumble drops 4 dB. The drone motor, bursts and player shots all reach World. Check `--fight=room_crypt --both`.

The feet stay inside while hanging or leaning through a window. Follow the camera across the wall and fade the reverb and both tower delays to zero outside. On tower 1 try `god;ammo;floor 2;calm;give pistol;edge`, fire, climb back in and fire again.

**Passing sounds.** `Flyby` in `game/sounds.gd` bends the pitch from the change in distance to the player. Ignore speeds under 8 m/s, a single bad step and jumps to a new floor. Use `passing` for short flights and `engine` for motors. The kamikaze scream already rises on the way in. Only bend the scream down on the way out.

**Things that land** use the velocity at the contact point in `game/sounds.gd`. The speed across the floor adds nothing. Below 1.25 m/s the floor stays quiet. At 7.5 m/s use the hard take. A dozen lumps at once get one slap, nearest first.

**Shots and big blows** pull the crowd back for the attack and leave the voices in the gaps. `game/mixer.gd` listens after the sliders. Keep danger calls, sounds behind the player and cries for help clear. A long release leaves the room empty after a shotgun blast.

**Close lightning** must leave the crackle and the clap intact. `Mixer.under_thunder` dips the fight for the flash and releases over 1.35 seconds. The old Master cut swallowed the clap 250 ms after the flash. Check `--fight=storm --both`.

**Danger belongs to the tower.** `game/danger.gd` reads the crowd, distance, unseen enemies, wounds and an empty gun. Three 8 kHz loops of equal length run in step under the fight. `tower` in `sounds.gd` changes the mix with danger and keeps the hush before a tide. The tower falls quiet on a cleared floor, on the way down, in the menu and on death. Keep the player's heartbeat and gasps tied to wounds and exertion alone.

**Power.** Everything else steps back for a moment before the biggest hits, and then the hits land with full force: a crack, a punch in the chest, and the answer from the towers. A kill is a reward, and a kill with a big gun is a bigger reward.

**Which way a voice points.** `Mouth` in `sounds.gd` follows the skull, including a thrown head, and finishes the cry at the last place after the skull goes. Keep rear warnings, lunges and brute windups clear. `turn_voice` compares the same groan at the same distance.

**Voices.** Each kind of zombie has a separate voice, and the voice tells the player what the zombie is about to do. Layer a human, an animal and an object, with one thing wrong about the voice: breathing in instead of out, two pitches at once, far too slow, stopping halfway. A recording rebuilt from a measured shape only keeps 20 pitch ranges, which makes voices rough, so put a throat made in code (`v` in `sfx.gd`) under or over the recording.

**Everything belongs to one place.** Sounds share the same roof, stone and steel. If a sound could be from any other game, the sound isn't finished.

## When a sound is done

1. **Record two minutes of real play**, not single sounds, and listen to the recording as the player. Write down, moment by moment, what the player would feel, and where the player would be bored. "Audible", "clear" and "distinct" aren't feelings.
2. **Make three really different versions of each important sound**, not one with three settings. Keep the most frightening or most satisfying one, not the most correct one.
3. **Redo what leaves you cold.** Be bold, not minimal: the Ponytail skill is for code, not for how things sound.
4. **Only then check the numbers** below. The numbers are limits, not the goal, and passing the limits doesn't make a sound good.
5. **The user's ears decide.** Tell the user what to listen for and how to get there, in two or three moments of play and with `sound <name>`. If the user dislikes a sound twice, take a completely different approach.

The sound has to work on laptop speakers as well, where there's no deep bass and hardly any left and right. There, fear comes from rhythm, nearness, roughness and silence.

## Where to work

- `game/sfx.gd` makes the sounds, and `game/sounds.gd` plays the sounds: from where, how loud, how many at once, what friends hear too, wind, rain and the breath behind the player. `arena.play`, `arena.play_for_all` and `arena.hush` are short ways to say the same in `sounds.gd`. The rest is `arena.sounds.play_on`, `arena.sounds.engine` and so on.
- Start with the body and new comments on [#40](https://github.com/emerconn/gravescraper/issues/40). Use only the emerconn account. Keep the log in that issue.
- After syncing with main, run `node test/sound_changes.mjs <reviewed-commit>` with the revision recorded in the issue. The script compares playback calls by function, shows changed game files for review and lists cues that appear in more than one place with `--map`. Check timing, computed names, new silent actions and co-op by hand. A shared cue can be intentional.
- Record new findings in the issue, including the action, temporary cue or silence, and a way to hear the action. Focus on the changed events and leave unrelated work in place. Publish each clear improvement and check the publish workflow. Then update the issue with the commit, listening check and remaining gaps. Advance the reviewed revision only after checking the intervening game changes.
- Work in `.worktrees/sound-design` and never remove the worktree: some recordings are only in the worktree's `reference/`. Another worktree has none. Copy `reference/` from there with `cp -Rc`, which takes no extra space.

- Commit and start `scripts/try.sh` in the background. Work on the next sound in this worktree. Never overlap two runs with the same suites. After green, fetch. If main moved, rebase and check again. Otherwise push exactly the checked commit with `git push origin <commit>:main`. Never push while the release pull request is ready.

## Making sounds

- Every sound is generated in code on worker threads, and no recordings ship. The user has confirmed the rule, so don't suggest shipping recordings again.
- Recordings are raw material. Start from CC0 recordings of real things, because sounds made up from theory came out wrong, then combine and bend the recordings into something nobody has heard. Plain things like shells, boots and reloads should stay true to the recordings.
- Keep recordings in the ignored `reference/`, list sources in `test/fetch_references.sh` and takes in `test/match_sounds.json`. Check the attack for clipping, then run `node test/match_sounds.mjs <name>`, which writes measured envelopes to `game/shapes.gd`. The pictures show an intermediate reconstruction, so listen to the finished game.
- `node test/match_sounds.mjs handgun` measures four parts of the same reload at 1 ms intervals. `Foley.pistol` uses the same spacing (`fine`). A pitched steel chord on each part sounded artificial. Keep the magazine catch light and the slide stop short.
- `node test/match_sounds.mjs knife` measures six wet breaks at 1 ms intervals. The belly gets five short, different punctures. Save the enamel scrape, three turns and long withdrawal for the throat. Delay the whine until the point has gone in.
- `--fight=leech,face_slip` follows the leap and slap, then the draw of air through wet lips. Keep the seal and teeth on Contact while the bite dulls the room. Pitch and volume follow the closing mouth.
- Window glass needs the high clatter after the initial snap. Give each chip a pair of pitches and shorter bounces. `boots_through` has just 250 ms before the blackout, so pack the fracture up front.
- Keep each gun's crack and outdoor reflections distinct. `REPORT` adds brief weight in the mids and bass and the action closing. Give the gun room over other sounds, and preserve gaps between bursts.
- `barrel_drive` on the mech turns four times per loop, with six rollers per turn at 34 radians a second. The pilot hears the gears rise before the first shot and fall under the vent. Try `--fight=spinup,mech`.
- The iron coffin hits with steel knuckles, then the piston bottoms out 47–87 ms later. Bigger enemies delay the stop and shake the plates longer. The second knock at 346 Hz carries the weight on laptop speakers. Compare `hammer_blow`, `hammer_drive` and `hammer_crush` in `--fight=iron_fist,vise`.
- In a soldier's belts the fastest shots come 28 ms apart. Skip the 30 ms repeat limit for the cartridges, keep the voice limits and listen for a separate rifle crack downrange (`--fight=ammo_cross,ammo_half,ammo_floor`).
- Rooftop sends two stereo returns through World. Reload shares the World hearing filter and sends straight to Contact. The slide stays dry and dulls with the gunshot at low health. Contact keeps the grip and the scrape on the player's back clear when the player is nearly out. Contact shares World's volume and silence.
- Dead Man's Pillow sounded like shaking sand. Two layers of hiss lasted nearly the whole shot. `node test/match_sounds.mjs gun_pillow` measures four 50 ms shots from [a CC0 suppressed SMG burst](https://freesound.org/people/Kodack/sounds/257364/). `Foley.baffles` drops the resonance through the first 29 ms. Keep the pressure pop separate from the two bolt contacts and leave tower echoes off for friends. Try `god;ammo;floor 1;calm;give pillow` and `--fight=pillow,pillow_hits,innards,roof_pillow --both`.
- Seed 552994, floor 2, `--fight=fallout,quench`. One continuous `floor_fire` for the whole floor. Firing a short crackle every 0.38 s made a regular beat over the end of the shockwave.
- KABOOM starts `nuke` and `ringing` together at contact. Keep the pressure peak inside 10 ms. Leave the first quarter second of `ringing` silent, then fade the high tone through the 10.5 seconds the player needs to stand. Compare `--fight=open,crate,wall,kaboom`. The World filter opens from hands and knees until standing. In `--fight=hearing` compare pistol shots while the heart still pounds, at 10 health, after healing and at rest.
- Keep the approach audible in lulls. `strain` plays as the next floor settles.

## Listening

- `node test/check_sounds.mjs --fight=blood,shock,pillow` makes all sounds once, then records each scene in a fresh arena. Run at most three checks at once on the Mac and none while the user plays. Give each check a fresh folder with `--out=take1` under `reference/`. With no `--out`, the check replaces `reference/.game`. Add names after the flag, as in `--fight=pillow gun_smg gun_pillow`, to save and draw every take of each named sound. Without `--fight`, the full check saves every take.
- `node test/compare_sounds.mjs reference/blood.json --fight=blood blood_floor gore` compares three designs at once, first on laptop speakers and then on headphones. Listen to the MP3s beside the original WAVs. See [sound tests](notes/sound-tests.md) for the three designs and the masking estimate.
- `node test/check_sounds.mjs --fight=roof` records a minute on floor 4 to `reference/fight_roof.wav`. `--fight=roof_pillow` swaps the revolver for Dead Man's Pillow. The test stages the entrances and turns to shoot. In play the same sounds follow any zombie that comes for the player, whenever the zombie gets there.

- **Codex can hear (Astra models), so listen, don't only measure.** There is no playback, but the exec tool's `audio()` passes a file straight to the model. Make a small clip with `test/audio.sh ffmpeg -v error -y -i reference/a.wav -t 8 -ac 1 reference/clip.mp3`. Then, in one exec call, read the clip with `base64 -i reference/clip.mp3` (set `max_output_tokens` high enough that nothing is cut off) and call `audio("data:audio/mpeg;base64," + text)`. Use `-ac 2` to judge where a sound comes from. Claude Code can't hear and must say so.
- For ffmpeg, ffprobe and sox use `test/audio.sh sox reference/a.wav -n stat`, which runs the tools in Docker. Installed copies may not start. The script only sees files inside the worktree.
- Before and after a change, run `node test/check_sounds.mjs [name]`, or a sequence with `--fight=behind,surrounded --headphones`. Listen to `reference/.game/<name>.0.wav`, then the sound's source, then the actual master captures in `reference/fight_*.wav`, `reference/reload_*.wav` and `reference/stairs.wav`. Keep a copy before rerunning. Default fights respect fire rates. Add `--stress` for faster pistol, shotgun and revolver fire.
- For a mono approximation of a laptop use `test/audio.sh sox reference/fight_pistol.wav reference/laptop.wav remix - gain -4 highpass 220 highpass 160 lowpass 10500`.
- The console's `sound <name>` uses game gain at full volume, without distance.

## Limits

- **Loudness:** ordinary fights stay below 1 dB of average estimated limiter reduction. The few biggest moments may go over 1 dB, because everything steps back for the biggest moments. Fights that never touch the limiter at all are too polite.
- **Masking:** `node test/hear.mjs` estimates what gets lost on a laptop. The estimate is a hint, not a verdict. Never auto-level the mix to make every sound cut through.
- **Loading:** all sounds are ready about a second after the menu (measured in the browser version).
- **Frames:** none over 8.3 ms because of sound.
