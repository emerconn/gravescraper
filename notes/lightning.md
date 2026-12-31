---
paths:
  - "game/bolt.gd"
---

# Lightning: the only light there is, for as long as a bolt lasts

A bolt near the player turns the picture black, white and blood red. A bolt out in the city only flickers. Lightning hurts nobody, and must not make any player ill.

## Files

| File | What the file does |
|---|---|
| `game/bolt.gd` | Lightning: which tower, what the bolt looks like, the bolt's light, the tower that goes dark, and the bolts that hit the player's own roof. |

## The rules here

- **Lightning must not make any player ill** (`pulses`, `HOLDS` in `bolt.gd`): at most three flashes in any second, however many are asked for, and all white for no longer than `HOLDS`.
- **Never set `flash`** (`city.gd`): `flash` is what comes out of the bolt. To make lightning, call one of the functions below.

## Make lightning

- **Functions**: `city.lightning()` for a bolt into a tower, `city.lightning(at)` for a bolt that comes down there, `bolt.home(at)` if the bolt should break what the bolt hits and make the zombies nearby flinch, `bolt.crawl()` across the whole sky, `bolt.glow()` for a flash without a bolt. The bolt is `arena.city.bolt`.
- **Console**: `bolt`, `bolt near`, `bolt sky`, `bolt glow`, and `sky storm` for the weather.
- **With friends** (`rod`, `comes` in `bolt.gd`, `sky` in `coop.gd`): each machine has separate bolts, but a bolt on the player's roof is the same for all friends, and the player who leads picks the place.

## How a bolt near the player looks

- **Near means** on the player's own roof, within `NEAR` metres (`is_near`; the user: a flash far away shouldn't make the screen black).
- **The bolt borrows the moon** (`shine` in `bolt.gd`) and puts the moon where the bolt stands, `LOW` over the horizon, so every zombie is a black shape with a shadow down to the player's feet. The moon goes home in the dark after the flash (`after`).
- **The ambient light goes down**, not up: more ambient light makes everything flat.
- **Black, white and blood** (`STARK` in `film.gd`): a colour table for lightning alone, so the look costs nothing. Don't add contrast to the table, or brown turns red first.
- **What's behind the zombies has to be light**: `lit_air` whitens the air around the bolt and leaves what stands before the bolt dark, and `struck_by` lights the walls that face the bolt, for everything outside.

## How a bolt out in the city looks

- **A bolt far away** only lights the sky and lifts the light on the floor a little. The moon stays in place, and nothing gets darker, not even after the flash.
- **Which tower** (`aim`, `is_seen`, `reaches` in `bolt.gd`): mostly a tower ahead, near, with nothing in front of the tower's top, and where the bolt's light gets to the floor the player looks at (six rays). With a wall behind the zombies the light comes from the side.
- **Inside a building** (`pane_in_sight`, `seen`): the bolt goes by a window near the player. With no window in sight hardly anything changes, because otherwise the flash makes such rooms darker.
- **The struck tower** (`goes_dark`, `put_out`, `DARK`): every lamp flares up, then the tower goes dark from the top down, and comes back floor by floor. `city.tops` has every tower and what lightning would hit on the tower.

## Kinds of bolts

- **No two bolts are alike** (shares at the top of `bolt.gd`): some fork and hit two towers (`FORKS`), some run across the whole sky and hit nothing (`crawl`), some stay behind the clouds (`glow`).
- **A bolt on the player's own roof** (`HOME`, `home`, `burst`): four in ten, if a tall point is near (`rod`), three times as many as before (the user, 2026-12-30). One lamp in three bursts for good (`breaks_for_good`), or a storm would put out the floor, and all lamps go out for a moment (`dip`).
- **A lamp that gets the current back stutters** (`wakes`; the user: "realistically and immersively"): weak strikes, dropouts that get rarer, too bright for an instant, and steady, each lamp in another way. Also after a tide (`burn` in `rush.gd`) and when a generator runs (`restore` in `shell.gd`). With soft flashes the lamps only get brighter.

## Sound

- **Thunder** (`thunder` in `bolt.gd`): the delay is the distance divided by `SOUND`. Keep the direction from the flash, even if another bolt comes first. At 180 m the tear gives way to a roll.
- **A fork** has a second answer (`fork_reply`).
- `bolt sky` tears across in `RUNS` and rolls back the other way.
- `bolt near` leaves the burst lamp spitting. A nearby lamp crackles on the first weak strike before the steady buzz.
- Keep Master up. A roof strike inside 26 m lowers the fight through the clap at 250 ms, then the fight returns under the rolling thunder. The closest strikes take 12 dB off the fight.
