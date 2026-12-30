---
paths:
  - "game/warmup.gd"
  - "scripts/shaders/**"
  - "export_presets.cfg"
---

# Loading: what happens before the first picture, and what keeps the start short

What has to be drawn once in `warmup.gd` is in [speed](speed.md). `LOAD=1 node test/film.mjs scene.gd` says how long the app loads ([measuring](measuring.md)).

- **The first start of a new app takes half a minute,** a later start 2.5 seconds, because shaders are prepared once.
- **What keeps loading short:** letters are made before the letters are drawn (`make_letters`), zombies and sounds are made on other threads, and the first floor is dressed before anyone sees the floor.

## Finished shaders

- **The Windows app of a release has finished shaders inside** (`scripts/shaders/plugin.gd`): the app that starts in the check leaves the shaders behind (`test/windows.ps1`), and the release puts the shaders into `res://.godot/shader_cache`, where the engine looks second. The names come from the engine's version and the shader's text, not from the chip, and the app prepares whatever is missing. On GitHub's Windows (4 cores, no chip) the first start took 57 seconds instead of 70, like a later start, with 2 shaders missing instead of 134. The download is 8 MB bigger.
- **Not on Linux and Mac:** Linux gained 6 of 83 seconds, for one more machine in every check. A Mac gained nothing, because Apple's own translation takes the time, and GitHub's Macs crash while drawing the game.
- **Leave `pipeline_cache/save_chunk_size_mb` alone** (2026-12-30): only Vulkan has that file, and the Linux driver keeps every finished shader anyway: 22 seconds after a hard end, not 113.
- **Godot's own shader baker** needs a real renderer while building, so not `--headless`, and never finds the shaders that are texts in our scripts.

## Files

| File | What the file does |
|---|---|
| `game/warmup.gd` | What happens before the first picture: the black cover with the game's name, and everything there is, drawn once behind the cover. |
