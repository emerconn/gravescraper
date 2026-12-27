# How Gravescraper sounds

Codex directs the sound. [Issue #40](https://github.com/emerconn/gravescraper/issues/40) holds the full record of shipped work, current work, open questions and new feedback.

The player should be afraid before anything attacks, feel their heart race, feel unstoppable when they hit back, and know this game with their eyes closed. As of 2026-12-25 the sounds are good, but the user says they aren't immersive, terrifying, powerful or unique enough yet. They were made to be correct, one at a time, and nobody asked what they make you feel.

## The direction

**The idea: the tower is a grave, and it's alive.** Fear is made of the building and what's buried in it: groaning girders, lift cables under strain, wind in hollow steel, cracked bells, earth, stone, bone, throats. No stock horror strings, no jump-scare stings, no ordinary zombie growls.

**Fear has a shape.** Each floor goes through these, and never stays in one for long:
1. **Dread:** almost silent. Something is wrong and you can't see what. One small sound where there should be none.
2. **Hunted:** it's near, and you know from where. The world gets smaller: your breath, your heart, its steps.
3. **The fight:** loud, physical, close. You hear what you do to them.
4. **The release:** the last one falls, everything lets go, and the quiet afterwards isn't quite empty.

Silence is the strongest sound you have. Something loud only frightens after something quiet.

**Sound knows how much danger you're in**, from 0 to 1. `game/danger.gd` reads how near they are, how many, how many out of sight, your health and an empty magazine. That drives your breath, the groaning of the building, and how much of the rest of the world you still hear. It rises fast and falls slowly until the last kill. Keep the script out of gameplay. **Your heart only beats louder when you're hurt or out of breath**, never because of shooting or a crowd: the user hated it.

**Power.** Everything else steps back for a moment before the biggest hits, and then they land with full force: a crack, a punch in the chest, and the answer from the towers. A kill is a reward, and a kill with a big gun is a bigger one.

**Voices.** Each kind of zombie has its own, and it tells you what it's about to do. Layer a human, an animal and an object, with one thing wrong about it: breathing in instead of out, two pitches at once, far too slow, stopping halfway. A recording rebuilt from its shape only keeps 20 pitch ranges, which makes voices rough, so put a throat made in code (`v` in `sfx.gd`) under or over it.

**Everything belongs to one place.** Sounds share the same roof, stone and steel. If one could be from any other game, it isn't finished.

## When it's done

1. **Record two minutes of real play**, not single sounds, and listen to them as the player. Write down, moment by moment, what you'd feel, and where you'd be bored. "Audible", "clear" and "distinct" aren't feelings.
2. **Make three really different versions of each important sound**, not one with three settings. Keep the most frightening or most satisfying one, not the most correct one.
3. **Redo what leaves you cold.** Be bold, not minimal: the Ponytail skill is for code, not for how things sound.
4. **Only then check the numbers** below. They're limits, not the goal, and passing them doesn't make a sound good.
5. **The user's ears decide.** Tell them what to listen for and how to get there, in two or three moments of play and with `sound <name>`. If they dislike a sound twice, take a completely different approach.

It has to work on laptop speakers as well, where there's no deep bass and hardly any left and right. There, fear comes from rhythm, nearness, roughness and silence.

## Where to work

- Start with the body and new comments on [#40](https://github.com/emerconn/gravescraper/issues/40). Use only the emerconn account. Keep the log in that issue.
- After syncing with main, run `node test/sound_changes.mjs <reviewed-commit>` with the revision recorded there. It compares playback calls by function, shows changed game files for review and lists cues that appear in more than one place with `--map`. Check timing, computed names, new silent actions and co-op by hand. A shared cue can be intentional.
- Record new findings in the issue, including the action, temporary cue or silence, and a way to hear it. Focus on the changed events and leave unrelated work in place. Publish each clear improvement and check its workflow. Then update the issue with its commit, listening check and remaining gaps. Advance the reviewed revision only after checking the intervening game changes.
- Work in `.worktrees/sound-design` and never remove it: some recordings are only in its `reference/`. Another worktree has none. Copy it from there with `cp -Rc`, which takes no extra space.

## Making sounds

- Every sound is generated in code on worker threads, and no recordings ship. The user has confirmed that, so don't suggest it again.
- Recordings are raw material. Start from CC0 recordings of real things, because sounds made up from theory came out wrong, then combine and bend them into something nobody has heard. Plain things like shells, boots and reloads should stay true to theirs.
- Keep them in the ignored `reference/`, list sources in `test/fetch_references.sh` and takes in `test/match_sounds.json`. Check the attack for clipping, then run `node test/match_sounds.mjs <name>`, which writes measured envelopes to `game/shapes.gd`. The pictures show an intermediate reconstruction, so listen to the finished game.
- Keep each gun's crack and outdoor reflections distinct. `REPORT` adds brief weight in the mids and bass and the action closing. Give the gun room over other sounds, and preserve gaps between bursts.
- Keep `default_playback_type.web=0` for the World effects and master limiter. Rooftop sends two stereo returns through World. Contact keeps the grip and the scrape on your back clear when you're nearly out. It shares World's volume and silence.
- The player heard a quieter muffled SMG with Dead Man's Pillow. Give the pressure pop, escaping air and the bolt separate times, all over in 55 ms. No rooftop echo, even from a friend. Compare with `--fight=pillow`.
- Keep the approach audible in lulls. `strain` plays as the next floor settles.

## Listening

- `node test/check_sounds.mjs --fight=blood,shock,pillow` makes all sounds once, then records each scene in a fresh arena. Run one command at a time. Each run replaces `reference/.game`. Add names after the flag, as in `--fight=pillow gun_smg gun_pillow`, to save and draw every take of each named sound. Without `--fight`, the full check saves every take.
- `node test/check_sounds.mjs --fight=roof` records a minute on floor 4 to `reference/fight_roof.wav`. The test stages the entrances and turns to shoot. In play the same sounds follow whoever comes for you, whenever they get there.

- **Codex can hear (Astra models), so listen, don't only measure.** There is no playback, but the exec tool's `audio()` passes a file straight to the model. Make a small clip with `test/audio.sh ffmpeg -v error -y -i reference/a.wav -t 8 -ac 1 reference/clip.mp3`. Then, in one exec call, read it with `base64 -i reference/clip.mp3` (set `max_output_tokens` high enough that nothing is cut off) and call `audio("data:audio/mpeg;base64," + text)`. Use `-ac 2` to judge where something comes from. Claude Code can't hear and must say so.
- For ffmpeg, ffprobe and sox use `test/audio.sh sox reference/a.wav -n stat`, which runs them in Docker. Installed copies may not start. It only sees files inside the worktree.
- Before and after a change, run `node test/check_sounds.mjs [name]`, or a sequence with `--fight=behind,surrounded --headphones`. Listen to `reference/.game/<name>.0.wav`, then its source, then the actual master captures in `reference/fight_*.wav`, `reference/reload_*.wav` and `reference/stairs.wav`. Keep a copy before rerunning. Default fights respect fire rates. Add `--stress` for faster pistol, shotgun and revolver fire.
- For a mono approximation of a laptop use `test/audio.sh sox reference/fight_pistol.wav reference/laptop.wav remix - gain -4 highpass 220 highpass 160 lowpass 10500`.
- The console's `sound <name>` uses game gain at full volume, without distance.

## Limits

- **Loudness:** ordinary fights stay below 1 dB of average estimated limiter reduction. The few biggest moments may go over it, because everything steps back for them. Fights that never touch the limiter at all are too polite.
- **Masking:** `node test/hear.mjs` estimates what gets lost on a laptop. That's a hint, not a verdict. Never auto-level the mix to make every sound cut through.
- **Loading:** all sounds are ready about a second after the menu (`node test/load.mjs`).
- **Frames:** none over 8.3 ms because of sound.
