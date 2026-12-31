---
paths:
  - "game/voices.gd"
  - "test/test_coop_voices.gd"
---

# Voices: friends talk with each other, from the place where each friend stands

Issue 88. The voice comes from the friend's head: near or far, left or right, dull behind a wall, with the echo of the place. The most important thing to keep: off means off, and nobody's microphone opens before the player has asked for voices.

## Files

| File | What the file does |
|---|---|
| `game/voices.gd` | Voice chat (`arena.voices`): the microphone, packing, who hears which friend, the friend's mouth (`Speaker`), ghosts, the names of who talks. |
| `test/test_coop_voices.gd` | The suites `talks` and `hollers`, with a made-up voice. |

## What the user decided (2026-12-30)

- **The player chooses** in the settings: off (at first), talking while a key is held (B at first), or an open microphone.
- **Each friend can be muted alone**, and voices can be switched off altogether: no microphone, nothing sent, nothing received. Switching on again works in the middle of a game.
- **Dead friends go on talking, and should sound "like ghosts or something distant"** (the user): thin, hollow, a long echo, and slowly round the player, for the living and for the other dead. A friend who dies is cut off in the middle of a word (`CUT`), and then the ghost speaks. A friend who is being dragged away still lives, and screams.

## Never open the real microphone in a test

- **`feed` stands in for the microphone:** a function that gives samples, 48,000 a second. Without `arena.need_mouse` (tests, films) the real microphone never opens.
- **A made-up voice needs pauses**, as words have: the open microphone takes an endless tone for the noise of the room after a while (`still`).
- **Measure a tone in short pieces** (`hears` in the test): each hole in the line moves the wave, and over some seconds the pieces cancel each other out.
- **Starting a game reads the settings again**, so a test sets `voice` after the game has begun.

## The way of a voice

- **`gathers`** takes 40 ms from the microphone, **`packs`** makes 16,000 samples a second out of 48,000, takes out rumble, makes a weak microphone louder and shuts the gate when nobody speaks. **`squeeze`** packs with the engine's own QOA (a file in memory, 65 to 90 µs), **`unpack`** gives the samples back (12 to 20 µs). A script needs ten times as long.
- **QOA gives back two samples less than went in and begins badly:** so each piece has `EARLY` samples of the piece before in front, and `unpack` adds a block at the end. The head of a piece is always the same and is never sent, so no changed game can lie there.
- **A separate lane** (`speaks` in `wire.gd`, ENet channel 1, never sent again): on the other lane ENet holds everything back until a lost message has come after all. The two lanes count separately, and bit 30 of the number tells the lanes apart.
- **The host passes a voice only to players who want to hear the speaker:** each game says which friends the player wants to hear (`ears`), and the seventh byte of a piece has a bit for each player. So a muted friend costs no traffic, and nobody's microphone is open while no friend listens.
- **Traffic:** 25 pieces of 266 bytes a second, 9.2 kB/s with everything around, for each friend who listens, and nothing while the player is silent. With four players the host sends at most twelve times that.
- **Lost pieces** (`hears` in `Speaker`): up to three are filled with the last sound, quieter each time. `AHEAD` waits at the beginning, because pieces come unevenly, and with more than `BEHIND` waiting a piece is left out, so nobody hears a friend later and later.

## The microphone and the systems

- **`audio/driver/enable_input` stays off in the project.** On a Mac the engine reads the switch only at the start, and on a Mac without a microphone the engine then gives up all sound of the game. So the wish goes into `user://start.cfg` (`project_settings_override`), and voices begin with the next start of the game: the button says START THE GAME AGAIN. When such a start has no sound at all, `_ready` takes the wish back and says so.
- **Windows and Linux** take the switch at any time.
- **A Mac asks the player** the first time the microphone opens, with the sentence in `export_presets.cfg` (`privacy/microphone_usage_description`), and the signed app needs `codesign/entitlements/audio_input`. When the player says no, only silence comes: `hears_nothing`, and HEAR YOURSELF says that the system keeps the microphone.
- **Bluetooth headphones** make the whole sound worse while the headphones' own microphone is open. The game can't change that.
- **Loudspeakers and an open microphone:** the friends come back out of the microphone. While a friend talks and the player has no headphones, the gate asks for three times as much.

## In the menu

- **Page SOUND:** VOICES, MICROPHONE, HEAR YOURSELF (12 seconds), and at the player's feet for each friend how loud, and HEARD or MUTED, and the key to talk. Page FRIENDS: VOICES once more.
- **The key to talk** is `talk` in `START` of `keys.gd`, not in `WHAT`, because the page CONTROLS is full.
- **The microphone stays open in the menu**, because friends go on talking there (`PROCESS_MODE_ALWAYS`).
