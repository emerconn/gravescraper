---
paths:
  - "game/hud.gd"
  - "game/signs.gd"
  - "game/eyes.gd"
  - "game/chest.gd"
  - "game/grave.gd"
  - "game/letters.gd"
  - "game/console.gd"
---

# What you see that is not the world: the display, tags, the menu in your grave, letters

- **The display** happens to you and isn't an interface (the user: "way more fun, cool, edgy, unique, immersive"). What's alive is flesh: a heart, ribs, veins, blood. What you own has a paper tag (`paper`). What the game says is scratched, slams in and falls apart. The ones that are left hang over the top edge and look down at you, one for each, and one falls with every kill (`paint_watchers`). Each new one takes the freest spot and all of them make room (`free_spot`, `make_room`): on floors with a job, where one comes for each that dies, they once all hung in one place. `see` decides what's there: only what you need right now, at once when it's urgent, and in a quiet moment next to nothing. The floor's number and your money are always there (the user missed both). What's in your gun is in the lower right corner, across from your heart, and always there with the gun (`paint_ammo`): it once hung from the gun on a paper tag, and the user found that weird, so nothing is ever written on the gun itself. All of it beats with your heart: `pulse` is 1 at every beat you hear, and at silent ones when it looks bad (`dread`). Nothing may cover the middle of the view. For other scripts: `announce(text)`, `goal(text, share)` for a floor that wants something else than killing everybody, and `bare = true` hides health, ammo and crosshair while you're in something with gauges of its own.
- **What's written on your view** (`signs.gd`): one paper tag and one arrow at a time, and a second arrow only for a friend who's down. Fifteen things once each drew their own, on top of each other, on your gun's tag and on the very key you had to press; the user hates cluttered and shouting text. Never draw a tag or an arrow yourself: it's a line in `TAGS` or `ARROWS` with what it's worth (`NOW` it has you, `HAND` what F or V would do, `WAY` where the floor wants you to go, `NICE` to know) and a function named after it. While something has you there's no arrow, and with somebody near, in a tide or in the breath before one there's nothing that's only nice to know (`is_busy`). What explains something is also a line in `TEACHES`: it's there that often in all your games and that long at most, whether you've done it or not. What you have in your left hand is different: it says what V and F do until you've really done that a few times (`says` in `axe.gd`, `graft.gd`, `club.gd`, `reach.gd`; the user didn't understand them), so there those numbers are high. Keep it to a few words, and name who it is, an enemy, a friend, the dead, never "them" or "him" (the user). A big announcement that explains something goes through `hud.teach`, which says it once, when there's time to read it; every other `announce` waits for its turn unless it's a danger or a new floor (`now`). It stays as long as it takes to read it twice (`reads` in `hud.gd`), a floor or a boss at least 4.6 seconds: the user couldn't read them in time. Whatever else you paint on the display says where it is (`signs.takes`), so that nothing is put on it, and the `signs` suite fails when something is.
- **The menu is a place** (`grave.gd`): your open grave in the cemetery at the foot of the tower, a block of `city.gd` without towers (`GRAVE`) from where you always see the moon. It has a camera of its own (`eye`), and hud.gd's `lie` puts you there and gets you out: a flight up along the tower when you start (`climb`), at once when you were paused (`shut`), and a fall all the way back down when you die (`drop`). It runs while the game is stopped. What you can use is in `spots`, on one of the `walls`, and found with the mouse by calculation (`on_wall`); a click anywhere else starts the game. The settings themselves are still the sliders and buttons in `hud.gd`, which you never see. Whoever leans over never takes their eyes off you. Whatever changes the picture up there must not be seen from down here (`is_in`, which `city.gd` asks in `apply`): no dark, fire, lightning, blur or drained colours, and none of the tower's lamps (`LAMPS`), because only 32 lights are ever drawn and a cleared floor has more than that.
- **Brightness** is one of the things you pull on the left wall. It changes the contrast of the tone mapping (`contrast` in `film.gd`), which lifts or sinks the dark and leaves the bright alone, and costs nothing. While your mouse is on it a lid slides over your grave with a face under it (`close_lid`) that takes no light, so it's a true measure: at the right setting you only just see it. The right wall is full, and on the left one there's no room for a fifth.
- **Letters** come from `letters.gd`: `heavy` for what's scratched, `plain` for what you have to read, `signs` for every `Label3D`, by itself. They're all capitals; small letters are the same ones cut a second time, a little lower. Never use another font. New sizes have to be made while loading (`make_letters`).

- After the escape, wait for `OUT.click` to bring back the wind and `dawn_dust`. The stone has a short, dry cut of its own. The grave plays straight to Master.

## Files

| File | What it does |
|---|---|
| `game/console.gd` | Cheat console for testing: `` ` `` in the game, or `?cmd=god;give grav 2` in the address. `see` shows everybody through walls, what each is doing and what the floor still waits for (`Seer`): the user couldn't find the last one. |
| `game/hud.gd` | What you see that isn't the world: who's left, prompts, announcements, the settings. Drawn by hand in `paint`. Text sizes must be in `SIZES`. |
| `game/grave.gd` | The menu, the pause and your death: you lie in your grave at the foot of the tower. What's scratched on its walls, who leans over it, climbing out and falling in. |
| `game/eyes.gd` | What gets on your eyes: blood that lands, runs and dries, veins, the dark when you're dying, your breath. |
| `game/chest.gd` | Your heart (health) in its ribs (breath). |
| `game/signs.gd` | What may be written on your view right now: one paper tag and one arrow, what each is worth, how often a lesson is shown, and where they stand. |
| `game/letters.gd` | The game's own letters: a font file made in memory out of knife cuts. |
