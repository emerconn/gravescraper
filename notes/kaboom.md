---
paths:
  - "game/kaboom.gd"
  - "game/burnt.gd"
---

# The KABOOM: a nuke at the edge of the city

A warhead goes off, a wave of fire comes through the city, rolls over the player's roof and throws down everybody who stands in the open. The user: "we just got hit with a fucking nuke". Being thrown down must never be a punishment (the user).

In the console: `drop nuke` puts a warhead before the player. What sets the warhead off is in [carriers](carriers.md) (`warhead.gd`).

## Files

| File | What the file does |
|---|---|
| `game/kaboom.gd` | The KABOOM: the KABOOM's clock, and the shader code that burns the city. |
| `game/burnt.gd` | The shapes of the crowd that a KABOOM burns into floor and walls. |

What the wave does to the player is in `game/fall.gd` ([flight](flight.md)) and under "Thrown down" below, what the wave does to zombies in `swept` in `game/deaths.gd`.

## The rules here

- **Anything new that lives needs a `swept`** (`roll` in `kaboom.gd` calls `swept` for each enemy, body and drone).
- **Anything new outside must call `through_air`** in the shader, or the thing shows through the fire and the dust ([outside](outside.md)).
- **Any code that clears a floor asks `is_awed` first** (`arena.gd`).
- **Any new enemy or danger leaves a player on the floor alone** (`safe`, `dodged`, `fall.spared`).
- **Everything the KABOOM changes goes back to normal** without more code, because everything is worked out from the clock (`since`). What would jump when the player picks up a second warhead changes in the brightest light.

## The clock

- **Build-up, one blow, the time after** (constants at the top of `kaboom.gd`): no mushroom cloud, because the user wants the feeling all around. For `ARRIVES` seconds the player sees the wave come through the city, and the wave needs `CROSSES` seconds from one side of the roof to the other, slow enough to see the wave coming.
- **Blind for a second** (`glare` in `kaboom.gd`, `tonemap_exposure` in `city.gd`): too much light, as in a camera. A player who looks at the flash sees only white, and a player who looks away a glaring roof with hard shadows. No mode for HDR screens: black turned gray.
- **Enemies look at the light** for that second (`stares` in `kaboom.gd`) and then go on as before. Enemies don't stop and burn in the light: the user disliked the burning.
- **The player's free hand comes up** between the player's eyes and the light, slowly (`SHIELDS` in `fall.gd`), goes along with the player's breath, steps and turns, never shakes, and isn't raised again once the player has been thrown down (all three are what the user asked for).
- **An arm comes up whatever the hands have got** (`comes_up`, `by` in `fall.gd`; the user, 2026-12-29: with two pistols the left hand stayed down). Two pistols: the left arm with the pistol, muzzle up and away, and only the right pistol shoots meanwhile. Axe, staff, club: the left fist with that thing (`wards`). A post, a railing, a throat, the edge: the left hand can't let go, so the right arm comes up with the gun, and goes down at once to shoot or aim. Reloading: both hands go on, nearer to the eyes, and the free hand comes up after that. With two pistols a reload comes first. The brute's arm has separate code (`shields` in `graft.gd`).
- **One thing first goes down before another thing comes up** (`by` only changes when `raised` is 0), so nothing jumps when a reload ends or a zombie dies in the light.
- **Before the wave everything trembles** (`TREMBLES`, `tremble`), and the air is sucked away in the last half second (`GUSTS`).
- **The wind blows back once** (`RETURNS`, `returns`), more than 8 seconds after the wave.

## The wave

- **One instant** (`met` in `kaboom.gd`): where the wave meets the player, shockwave, bang, push and light come together. The bent air is at the very front, and nothing the player can see or hear may get there before, or one big blow becomes three small blows.
- **The air at the front** (`AIR`) bends what's behind the air in blocks, like glass bricks. Not smooth: smooth air turns all the fire into marble.
- **Fire and dust in the city** aren't objects: `through_air` works out in the shaders of sky, towers and streets where the player looks past the fire and the dust.
- **Fire on the roof** (`WASH`): one sheet over the whole view does the same from the depth of the picture. `wall` is six layers of flames, soot and gaps, one behind the other: a single layer is a flat yellow screen.
- **What the wave does to zombies** (`swept`): the zombies catch fire, turn black and are hurled off, flung at walls, torn apart or run about burning. One zombie each step, because `swept` is a lot of work. A boss loses a third of the boss's health. `kindle` keeps things burning and smouldering.
- **What the wave does to the floor** (`fragile`, `bare`, `tinder` in `kaboom.gd`): breaks some crates, eats into walls that face the fire (`holes.gd`), sets things on fire (`blaze.gd`), and `gale` blackens walls with soot.
- **Rubble** (`gale`) goes along rays, because bursts don't touch anything and would fly through walls.

## Where the player is safe

- **In the shadow of the blast** the player is out of the wind (`shelter` in `ways.gd`: a ray from the player's chest, one from the knees), so the player can see where the roof is safe.
- **Which direction** (`somewhere` in `kaboom.gd`): in view, with a wall the player can run to in time.

## Thrown down

- **Nothing hurts the player** until the player stands (`TIMES.down.over`, `safe`, and `dodged` for code that asks `dodged` instead), enemies who are left keep off (`KEEPS_OFF` in `enemy.gd`), and no new enemy comes.
- **Not into anything** (`room` in `fall.gd`): the wave keeps the player off walls, edges and stairs. The engine tries the way with the player's whole body (`test_move`): measured along a line through the middle, a shoulder scraped along something in 5 of 100 throws.
- **Over the edge** the wind takes the player only within about two metres of an edge, with nothing before the player (`shoved` in `edge.gd`). Then the fire goes over the player's head while the player hangs there.
- **Longer, scarier and more intense** (the user): black while things come down around the player (`RAINS`), double vision and a pounding heart (`twice`, `stunned`), the roof moving (`SHOCKS`), an arm that gives way (`SINKS`), then hanging on all fours, coughing blood.
- **The view** of the fall is laid over the player's head and gun after `move_head` and `move_weapon`, never mixed into the two.
- **The hand on the floor** is a real hand on a real arm (`hand_of` in `limbs.gd`). If the hand can't reach the floor the player goes further down (`stoops`).

## The next floor waits

- **`is_awed`** (`arena.gd`; the user: so the player feels the whole KABOOM): the next floor comes only once the wind has blown back and the player has stood up for `AWE` seconds, also while a warhead is still on the way.

## Shadows burnt into the walls

- **Burnt shapes** (`burnt.gd`, issue #39): where the wave takes an enemy, or throws the player down, the shape stays, black and with raised arms, on the floor and on the wall behind, and the stone around the shape is bleached.
- **How a shape is made** (`shape`, `burns` in `burnt.gd`): one of the engine's decals with one of six pictures of blocks, thrown along the fire's light (`shines` in `kaboom.gd`). At most `MOST` on a floor, gone with the floor.
- **The shapes glow at first** (`hot`, `GLOWS`, `COOLS` in `burnt.gd`, issue 86): a second picture of the same decal, embers in patches, thickest along the edge, gone after 25 to 40 seconds, because a player who was thrown down stands again only some ten seconds after the wave, and the glow is half gone by then. A thin line all along the edge looked like a neon sign. The pictures are made in the warm-up.
- **Shapes lie on the walls' render layer only**, and enemies and what the player holds are not on that layer (`show_in_the_dark` in `arena.gd`): otherwise the shape would lie on every enemy who walks by.

## Sound

- Seed 552994, floor 2: a KABOOM once started a new fire sound every 0.38 s. After the first second leave the crackle to the floor fire while the floor burns. Space the embers on a body unevenly (`smoulder`).
