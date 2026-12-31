---
paths:
  - "game/hud.gd"
  - "game/signs.gd"
  - "game/eyes.gd"
  - "game/sight.gd"
  - "game/chest.gd"
  - "game/letters.gd"
---

# What the player sees that is not the world: the display, tags, arrows, letters

The display happens to the player and isn't an interface (the user: "way more fun, cool, edgy, unique, immersive"). The most important thing to keep: the user hates cluttered and shouting text, so nothing is written on the view except through `signs.gd` and `announce`. The menu is in [grave](grave.md).

## Files

| File | What the file does |
|---|---|
| `game/hud.gd` | The display: which enemies are left, ammo, pockets, prompts, announcements, the settings. Drawn by hand in `paint`. |
| `game/signs.gd` | What may be written on the player's view right now: one paper tag and one arrow, what each is worth, how often a lesson is shown, and where tag and arrow stand. |
| `game/eyes.gd` | What gets on the player's eyes: blood that lands, runs and dries, veins, the dark when the player is dying, the player's breath. |
| `game/sight.gd` | The dark that a badly hurt player sees, and the rings of light from the heart. |
| `game/chest.gd` | The player's heart (health) in the ribs (breath). |
| `game/letters.gd` | The game's own letters: a font file made in memory out of knife cuts. |

## The display

- **The look:** what's alive is flesh: a heart, ribs, veins, blood. What the player owns has a paper tag (`paper`). What the game says is scratched, slams in and falls apart.
- **What is there** (`see` in `hud.gd`): only what the player needs right now, at once when the need is urgent, and in a quiet moment next to nothing. Nothing may cover the middle of the view.
- **Always there:** the floor's number and the player's money (the user missed both), and ammo, gun and pockets, also while the player runs, in a quiet moment and with full hands. The corner with the ammo faded away once, and the user wants to know what there is to use.
- **The ammo** (`paint_ammo`) is in the lower right corner, across from the heart, and above the ammo are the player's other gun, the pockets and, smaller, the zipline hook (`paint_side`). Nothing is ever written on the gun: the user found an ammo tag on the gun weird. A gun in the Black Forge isn't on the display, because the gun can't be used until the player has taken the gun out.
- **The watchers** (`paint_watchers`): the enemies that are left hang over the top edge as heads and look down at the player, one head for each enemy, and one head falls with every kill. Each new head takes the freest spot and all heads make room (`free_spot`, `make_room`), or on floors where a new enemy comes for each dead enemy all heads would hang in one place.
- **The heartbeat** (`pulse`): the whole display beats with the player's heart. `pulse` is 1 at every beat the player hears, and at silent beats when things look bad (`dread`).
- **While the player tries something** (`paint_trial`, [trials](trials.md)), a small strip under the money says what to look for.
- **For other scripts:** `announce(text)`, `goal(text, share)` for a floor that wants something else than killing everybody, and `bare = true` hides health, ammo and crosshair while the player is in a machine with separate gauges.
- **Text sizes must be in `SIZES`** (`hud.gd`): only the sizes of that list are made while loading (`make_letters`).

## Tags and arrows

- **One paper tag and one arrow at a time** (`signs.gd`), and a second arrow only for a friend who's down. Never draw a tag or an arrow directly: fifteen scripts once each drew a tag, on top of other tags, on the gun and on the very key the player had to press.
- **A new tag or arrow** is a line in `TAGS` or `ARROWS` and a function named after the line (`tag_chain`, `arrow_chain`). The line says what the tag or arrow is worth: `NOW` something has the player, `HAND` what F or V would do, `WAY` where the floor wants the player to go, `NICE` to know.
- **When there's nothing:** while something has the player there's no arrow, and with an enemy near, in a tide or in the breath before a tide there's nothing merely nice to know (`is_busy`).
- **What lies on the floor below has no arrow** (`lies` in `signs.gd`, issue 72) once the player is on the stairs or up there, nor for a player who fell a floor. The floor below counts as the player's floor until the player steps off the stairs, so the arrow to the staff and to a boss's weapon stayed up there. The machine, the limbs and the bell need no such care: all three end when the floor is cleared. A new arrow to something that lies about goes through `lies`.
- **A tag that explains something** is also a line in `TEACHES`: the tag shows that often in all the player's games and that long at most, whether the player has done the action or not.
- **What the player has in the left hand:** the tag says what V and F do until the player has really done that a few times (`says` in `axe.gd`, `graft.gd`, `club.gd`, `reach.gd`; the user didn't understand the axe, the arm, the club and the box). So there the numbers in `TEACHES` are high.
- **Wording:** keep a tag to a few words, and name who the tag is about, an enemy, a friend, the dead, never a pronoun (the user).
- **Nothing lies on top of anything:** whatever else is painted on the display says where the painting is (`signs.takes`), and the `signs` suite fails when something overlaps.
- **An arrow points at the thing and at nothing else** (`point` in `signs.gd`; the user: "goes down further than where the thing is, moves around all over"). In view the tip is on the thing, the words stand over the arrow, and the arrow gives way only straight up and only a little (`MOST_LIFT`), or waits until the headline is gone. Out of view the arrow lies at the edge and turns towards the thing.
- **Writing in the world counts too** (`reads_stands` in `signs.gd`): an arrow goes beside what a stand or headstone says, and an announcement hides the writing underneath. Every `label` of `shop.gd` is in the group `writing`.

## Announcements

- **A big announcement that explains something** goes through `hud.teach`, which says the announcement once, when there's time to read.
- **Every other `announce` waits for a free moment**, unless the text is about a danger or a new floor (`now`). At most three texts wait, and the oldest falls out. The end of a floor throws out what still waits (`floor_cleared`), because the waiting texts are about the fight, but never cuts off the text the player is reading.
- **How long an announcement stays** (`reads`, `READS`): as long as reading the text twice takes, and a floor or a boss at least `READS.title` seconds. The user couldn't read the announcements in time.
- **For a player in the grave** (`tells`): the text also shows on the button in the grave, because no announcement can be read there.

## Nearly dead

- **The player sees by the heart** (`sight.gd`, issue 39): below 36 of health everything beyond arm's reach sinks into the dark, until at 10 only lamps, windows and eyes are left as points. The dark is one sheet before the eyes that multiplies the picture by how far off things are, and is only drawn when needed.
- **The ring of light:** every heartbeat sends out a ring of pale light, 13 m a second, that lights the floor, the walls and the enemies block by block and fades behind the front. The ring is in `paint.gd` (`heart_rings`), because on a black floor only light helps.
- **Zombies who drag the player away** are always to be seen: then there's no dark. While the player is down the dark is weaker.

## Blood on the player's eyes (`eyes.gd`)

- **A run never outlives the splash above** (`run`, `lasts`): the splash dried first, and a red bar one block wide was left in front of the city. The user took the bar for a banner that nothing holds (2026-12-29). Now a run is a second picture (`runs`), a dot for each block that says when the block is dry, always before the splash and from the end up. `blood_on_the_eyes` (suite `signs`) looks for such bars.

## Letters

- **Three fonts** (`letters.gd`): `heavy` for what's scratched, `plain` for what the player has to read, `signs` for every `Label3D`, without being asked. Never use another font.
- **All letters are capitals.** Small letters are the capitals cut a second time, a little lower.

`--fight=light_ring,hurt_reload` checks the low sound moving with the light at `Sight.FAST`. Only an audible heartbeat under 36 health starts a wave. The world filter follows `sunk` and clears on healing.

`--fight=dust_pay` checks the dry crumble 0.12 seconds after the last unpaid kill. No crumble while a paid amount hides the dust.
- **Upgrades in the pause** (`tag_spots` in `hud.gd`; the user, 2026-12-31): up to five upgrades hang there with what each does. More hang there as names in a grid, sorted by build, and the mouse on a name brings the text. Before, seven big cards in two columns covered the FPS counter and PLAY WITH FRIENDS.
