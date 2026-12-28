---
paths:
  - "game/bodies.gd"
  - "game/faces.gd"
  - "game/tint.gd"
---

# Bodies: what zombies look like

Every body is made of small painted blocks. Zombies look dead, and every kind that the player has to pick out of a crowd keeps a colour of the kind.

## Files

| File | What the file does |
|---|---|
| `game/bodies.gd` | Every zombie's shape, clothes and looks, in small painted blocks. |
| `game/faces.gd` | Zombies' heads, in blocks half as big: mouths, noses, eyes, scalps, ears, and which of each a look has. |
| `game/tint.gd` | Zombies' colours, and what each is the colour of: skin, wet, bone, something that glows. |

## The rules here

- **Never lime green** skin.
- **Never multiply a colour** (`Tint.dim`): every colour says in the alpha what the colour belongs to (`tint.gd`: skin, wet, bone, something that glows, or anything else), and a multiplied colour turns into something else.
- **Whatever is made of a body has `Arena.flesh`**, never `Arena.coat`, or the shader doesn't read the alpha.
- **Never glow blue on an enemy's skin**: blue is ice.

## Skin and clothes

- **Dead colours** (`SKINS`, `TONES`, `TURNS` in `bodies.gd`): ash, bruise, wax, drowned. Walkers go nearly all the way to one of the four. Spitters are bile with acid shining out of the spitters' bellies, brutes raw meat, hosts bled white, runners wax and red up to the elbows.
- **What the shader draws** (`flesh` in `paint.gd`): from the alpha come pores and veins in skin, threads in cloth, cracks in bone, and wet clots that catch the light in wounds, which is most of what the player sees up close.
- **Every zombie in a crowd differs** (`dye`): skin and clothes get another colour by the zombie's `tag`, so the zombie looks the same to friends and when the player comes back.
- **Rain** (`rains_on` in `arena.gd`): where rain falls the zombies are wet (`wet`).
- **Lost pieces** (`own` meta, `shed` in `arena.gd`) keep the material the enemy wore, as a copy that never glows. Not the same material: an enemy who falls to the street gets paler all the way, and the enemy's pieces on the roof shone like lamps along with the enemy.
- **Clothes and gear** (`Bodies.prop`) are one mesh for all boxes that have only a colour, in the same material. Rags and hair that swing in the wind (`rags`) are in `flutter.gd`.

## Glow: ice, fire and hits

- **Ice and fire** are done by the shader (`paint.gd`), from what `skin.emission` is set to: blue is ice with cracks and facets, orange (much red, some green, no blue) is embers in the cracks, and anything else just glows.
- **An enemy that is hit** flashes in the red of blood (`ff1810`), more on skin than on cloth, so the enemy's shape stays. Keep yellow out of the flash: with yellow the film look makes a flat orange ghost of the enemy.
- **The film** (`film.gd`) turns everything towards two colours but leaves blood alone, so old blood has some brown, and only wounds that the player has just shot open are really red.
- **Wet and red shines red without a lamp** (`bleeds` in `paint.gd`), or a lamp turns wounds into rust.

## Faces

- **Small blocks** (`DIMS` in `faces.gd`): 13 x 14 x 13 to a head, half as big as the rest. The head stores `fine`: seven of the head's blocks are one block of any other piece, so count blocks with `Gore.many`.
- **What the looks share** (`style`): the four looks of a walker, a host or a floater never share a mouth or hair: sewn shut, no lips, no jaw, out of joint, a cheek gone. The other kinds have separate lists in `style`, and there a mouth or hair can come twice.
- **Two heads** (`TWO_FACED` in `bodies.gd`): common kinds have a second head to each body, "headb", and a zombie's `tag` says which head the zombie wears. Code that keeps a head only by the kind and look (a grave, the player's left hand) gets the first head.
- **A new mouth or hair** is a branch in `mouth` or `hair` and a name in `MOUTHS` or `HAIRS`.
- **Nothing floats**: z 0 is only for what sticks out, and any block with nothing behind the block is thrown away when the head is made (`Gore.loose` in `sculpt`).
- **Eyes** (`eyes`, `blind`): ask the model for the place, never write numbers, because an eye may hang out on the nerve. `blind` is the side where an eye is gone. An eye lies in a socket, where there's no block, so `Gore.around` says whether the eye is still held.
