---
paths:
  - "game/near.gd"
---

# The gun never sinks into a wall, a crate, an enemy or a friend

While something solid is near, whatever the player holds wears a twin of the usual material, and the graphics chip takes a twin for 5 to 6 cm away. Size, light and shadow stay (issue 86, 2026-12-30).

## Files

| File | What the file does |
|---|---|
| `game/near.gd` | Keeps the gun, the gloves on the gun, the sleeves and what is in the left hand whole before anything solid (`player.near`). |

## How the twins work

- **A twin** (`twin`) is a copy of the material with one more line in the shader (`Z_CLIP_SCALE`). `warmup.gd` draws one of each kind (`sample`).
- **Only near something solid** (`meets`, `ROOM`), because a twin also lies over empty shells, smoke and rain between gun and eyes. With nothing near, the picture and the work are as before.
- **What counts as solid:** everything on the layers `AIR` and `ROOF`, enemies, and friends. The bell and the empty iron coffin are on the layer of the ceilings, and a friend has no body at all, so `meets` asks how far off the friend is.
- **Counted with a robot player close to walls**: part of the gun was in a wall for 2 seconds of each minute with the pistol and 5 to 15 with longer guns, and never since then. Frames and shadows cost the same.
- **The lift before a wall straight ahead stays** (`close` in `player.gd`), or a long barrel looks painted over the wall.
- **Never `Z_CLIP_SCALE` in the shader that everything shares** (`paint.gd`): the engine then draws all shadows without the cheap shared shader. For the same reason a shadow never wears a twin (`plain`, in `shade.gd`).

## What never wears a twin

- **A glove on something in the world** (railing, edge, throat, door, cord, wheel, an enemy the player holds off), or the glove lies over what the glove holds. What the player carries in the left hand (axe, club, staff, a brute's arm) does.
- **Axe, club and a brute's arm in a blow** (`in_left_hand`), because blade, club and fist go into the enemy. The gun, the bayonet and the scythe keep the twins: 15 pictures of blows with twins and without look the same.
- **Whatever leaves the hands.** A copy of a thing with a twin is seen through every wall for as long as the copy lies there: the eyes of a zombie's head and a whole brute's arm were (2026-12-30). Before such a copy is made, `near.takes_off()` has to run, as in `throw_out`, `falls` in `club.gd` and `add_gib` in `arena.gd`. `clear` in `test_fps.gd` looks for such copies in every suite.

## Something new on the gun or in a hand

- **A setting that changes** while the player holds the thing goes through `Near.tell`, or the twin doesn't hear of the setting. A setting for one node (`set_instance_shader_parameter`) needs nothing.
- **Something hung on the thing later** (the fire of a flare, an open hand) is found because `step` counts the children. Hung deeper than that, the new thing vanishes behind the gun near a wall.
- **A new kind of shader** on the gun goes into `held` in `warmup.gd`. The shader needs the words `void vertex() {`, or the twin is no twin. The suite `hand2` checks every gun, attachment, pocket thing and can.
