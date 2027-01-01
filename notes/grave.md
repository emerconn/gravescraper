---
paths:
  - "game/grave.gd"
  - "game/gallows.gd"
  - "game/album.gd"
  - "game/console.gd"
  - "game/version.gd"
  - "game/pointer.gd"
---

# The menu is a grave: settings, photographs, the console, the version

The menu, the pause and the player's death are one place: the player's open grave in the cemetery at the foot of the tower. The most important thing to keep: nothing that happens up on the tower may change the picture down here.

## Files

| File | What the file does |
|---|---|
| `game/grave.gd` | The menu, the pause and the player's death: what's scratched on the grave's walls, which zombies lean over the grave, climbing out and falling in. |
| `game/gallows.gd` | The ropes of the title: how the ropes hang, sway, and come down. |
| `game/album.gd` | Photographs of the best moments: which moments are worth a picture, taking a picture on the graphics chip, the prints on the wall of the grave, and keeping a print as a file. |
| `game/console.gd` | Cheat console for testing: `` ` `` in the game, or `-- "--cmd=god;give grav 2"` on the command line. `help` lists the commands. |
| `game/version.gd` | Which version of the game this is. |
| `game/pointer.gd` | The mouse pointer: a splinter of bone, and a dagger over whatever can be clicked. |

## The grave

- **The place:** a block of `city.gd` without towers (`GRAVE`), from where the player always sees the moon. The grave has a separate camera (`eye`), and the menu runs while the game is stopped.
- **Getting in and out** (`lie` in `hud.gd`): a helicopter's rope ([arrival](arrival.md)), a flight up along the tower when no helicopter can come (`climb`), at once when the game was paused (`shut`), and a fall all the way back down when the player dies (`drop`).
- **With friends** the grave is one of four, and a click rings the player's bell instead of starting ([lobby](lobby.md)).
- **What the player can use** is in `spots`, on one of the `walls`, and found with the mouse by calculation (`on_wall`). A click anywhere else starts the game, but not a near miss on the left or the right wall.
- **END THE RUN** (`ends_run`; the user, 2026-12-31) stands in the pause only, asks once more, pays the nails so far and leads back to the headstone of the start. With friends only the player leaves.
- **A red bar is as long as the words over the bar**, and as far out of the wall: deeper in the wall, and the bar stood beside the words.
- **Nothing is half built where the player can look** (`bottom`): from the helicopter on the mouse turns the view, and down there was one bare slab.
- **The tab THE DEAD TREE** leads out of the grave, to the [dead tree](tree.md) behind the player's head.
- **The walls have pages** ([settings](settings.md)): `write_walls` writes the first page, which is full, and `pages.gd` everything else. A new setting goes on another page. THINGS TO TRY ([trials](trials.md)) stands under the keys, and the report ([report](report.md)) and NEW CODE share the last place on the right wall.
- **Text in the menu is never covered, ever** (the user, after a dead head hung before PLAY and photographs over the tabs). Dead bodies move away until every letter is free (`keeps_off` in `strewn.gd`), photographs hang below the tabs (`pin` in `album.gd`), and earth lies behind the highest line. The suite `signs` looks at letters in the menu, the pause, after a death with 24 bodies, and on every page.
- **Nothing stands before a letter** (issue 53): `WRITTEN` says where each wall has writing. `earth` leaves out every root, tuft and clod that the player would see there (`hides_words`), and no pale stone or bone lies behind the letters. The two zombies who lean far in kneel and wear no rags or hair, or legs and rags hang before the letters. Knobs lie flat on the wall. A button's text stays on one line (`WIDE`: a long text gets smaller letters), or the red lines above and below run through the letters. The suite `signs` (`clear_letters`) looks along the player's eyes at every letter.
- **The oldest settings** are the sliders and buttons in `hud.gd`, which the player never sees, and all others are in `settings.gd`.
- **A dead player gets the mouse as soon as the player has hit the bottom** (`is_ready`), and can use everything there (the user, 2026-12-27). A click during the fall still starts the next climb at once.
- **What changes the picture up there must not be seen from down here** (`is_in`, which `city.gd` asks in `apply`): no dark, fire, lightning, blur or drained colours, and none of the tower's lamps (`LAMPS`), because only 32 lights are ever drawn and a cleared floor has more than that.
- **No view ever shows where a rope of the title ends** (`gallows.gd`, issue 100; the user asked twice: ropes of 1.3 m ended before the lit windows). The menu's view reaches 98 degrees up at most (tall window, mouse at the top, shake), so the ropes are 23 m long and lean over the player to 99 degrees (`TOP`). The last 12 m get thinner and thinner (`lost` in `hemp.gd`), for a friend who stands and looks straight up. The suite `title` fails when a rope ends in the picture. All ropes are one MultiMesh and cost nothing.
- **Red** (`RUST`, `WET`): the game's name and what's cut in red are the red of blood, dark and with next to no yellow, or the lamp above turns the letters orange.

## The mouse pointer (`pointer.gd`, issue 86)

- **Two pictures of 12 by 12 blocks, given to the system** for the shapes arrow and pointing hand, so every script that asks for one of the two shapes gets the pictures, and the pointer is never late. Never a hand: hands have no fingers.
- **The tip is the same block in both pictures** (`TIP`, `clicks_at`), so the pointer doesn't jump when the splinter turns into the dagger.
- **How big:** a Mac and Linux with Wayland take one dot of the picture for one point and enlarge the picture without being asked (`DOUBLES`). Windows and X11 take the picture dot for dot, so there a block grows with the enlarged desktop (`dots_for`).
- **When the window goes to another screen** only a Mac and Wayland say so (`dpi_changed`). So the grave asks again whenever the mouse comes over something new (`react`).
- **No test and no film shows the pointer,** because the system draws the pointer over the window. Only the pictures are checked (`pointers` in the suite `settings`).

## Brightness

- **The slider** changes the contrast of the tone mapping (`contrast` in `film.gd`), which lifts or sinks the dark, leaves the bright alone and costs nothing. Once the slider comes to rest the film look is worked out again for the new brightness (`sees` in `film.gd`).
- **The face under the lid** (`close_lid`): while the player's mouse is on the slider a lid slides over the grave with a face under the lid that takes no light, so the face is a true measure: at the right setting the player only just sees the face.

## While the game loads

- **Nobody sees the game being built** (the user met an orange box before the headstone twice). `warmup.gd` draws everything there is once, right in front of the camera in the player's grave, so `hides` in `warmup.gd` puts a black sheet with the game's name over everything until that is done: half a minute on the first start of a new version, a second or two later on.
- **Particles in the warm-up** ignore the scale of the node above unless `local_coords` is on. The orange box was one such particle.
- **Starting again after dying** (`start_over` in `arena.gd`): the last picture lies over the new game (`veil`), or the screen would be grey for a second. Both sheets fade.

## Photographs

- **What gets a picture** (issue 39): `arena.gd` and `breaks.gd` tell the album what happens (`died`, `bang`, `kaboom`, `ends`), and the album looks for hanging from the edge alone. Each moment has a kind and a worth. Only the best picture of each kind stays, never two within two seconds, at most `MOST`, and the last moment before death always.
- **When the picture is taken:** a few frames after the report, when the bodies fly, and only if the moment is still in view, with no wall in between, and the player isn't dazed.
- **A new kind of picture** is a call of `sees` with a kind, a worth, a line of few words and the place that has to be in view.
- **The prints** drop onto the wall at the player's feet, over the list of keys (`legend` in `grave.gd`), when the player is dead or has got out. The print under the mouse comes closer, and a click writes a PNG into the folder Gravescraper in the player's Pictures (`folder`; without a screen `user://photographs`, so no test writes there). The print then says so, and the next click shows the file in Finder or Explorer (`opens`): never the first click, because the window of the folder takes the player out of the full screen.
- **A thing that keeps a `Callable` bound to the same thing is never freed**: print and spot kept each other, and every death left up to 30 MB of pictures on the chip (`_exit_tree` in `album.gd` parts the two).
- **No hitch, and no display in the picture** (`Lens`): for one frame the world gets a compositor effect, which hands over the engine's own picture of the world, still as light and not yet as colours. The graphics chip copies that picture onto a print (`TONED`), with the engine's own tone mapping (AgX, the way that `film.gd` goes back) and the floor's table of colours, but without the glow.
- **Never `get_image()` while the player plays:** `get_image()` stops the game for a whole frame, so only a click calls `get_image()`. Both shaders are drawn once in `warmup.gd`. The prints need 45 MB on the graphics chip.

## The version

- **Tower and version are always on the display**, as one line (`version` in `hud.gd`; the user), light gray, small, at the bottom in the middle (the user, 2026-12-27).
- **What the version says** (`version.gd`): `config/version` in `project.godot`, and between two releases the short name of the commit, which `scripts/build.sh` writes into the app. Only the same version plays together ([host](host.md)).
- **`film.mjs` hides the version**, or no two versions would take the same picture.

## The console

- **`see`** shows everybody through walls, what each enemy is doing and what the floor still waits for (`Seer`): the user couldn't find the last enemy.
- **`boxes`** draws the bodies that bullets, boots and rays meet as lines (`Solids`), from what the engine says about a ball around the eyes. The engine's own switch (`debug_collisions_hint`) does nothing in a release app (2026-12-29), but `get_debug_mesh` works there. Drawn in Docker, a line right before the eyes can fill whole squares with green, never on the Mac's chip.
- **`go`** puts the player in front of something, `calm` keeps new enemies away, `ride` puts the player into the iron coffin, and `wait 2` between two commands waits two seconds (`does`).
- **Names are found in spite of a slip** (`suggest`; the engine's `FuzzySearch`): names that begin like the typed letters first, then names with the letters inside. Only when no name holds the letters, and from three letters on, names that the player may have meant: `sound ras` once listed 45 wrong names behind 12 right names. `max_misses` is 1 and only a score over 0 counts: with 2, or with lower scores, `gve` also found `edge`, `above` and `bridge`.
- **A new command** is a line in `HELP`, a word in `COMMANDS` (or Tab doesn't know the command) and a branch in `run`.

## Sound

- **After the escape**, wait for `OUT.click` to bring back the wind and `dawn_dust`. The stone has a short, dry cut.
- `sign_twine` snaps, `sign_iron` lands. `cord_whips` and `cord_grass` follow the free ends past the letters and onto the grass. One sound for each bunch. Check `title_drop`.
- **The grave plays straight to Master** (`noise` in `grave.gd`), so the muffling of the fight (`muffle` in `sfx.gd`) doesn't reach the grave.

`--fight=paper` follows six photographs and a click on a print. The camera runs only on the first click, before saving.
