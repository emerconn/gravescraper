---
paths:
  - "game/heap.gd"
---

# The heap: what climbs out of the strays' grave

The heap is one long chain, sewn together from exactly the parts in the grave ([strays](strays.md) says which parts, and when the heap rises). What the heap can do is only what the player sees on the heap. Try the heap out with `spawn heap 14` in the console: a heap made of 14 pieces.

## Files

| File | What the file does |
|---|---|
| `game/heap.gd` | The heap: what climbs out of that grave, sewn together from exactly the pieces in the grave. |

## The rules here

- **No numbers anywhere** (the critics of #38 were right about that): `fastest` counts legs, `reach_out` arms, without a head the heap `listens`, without a leg the heap `gathers` and jumps.
- **Whatever hurts the heap goes through `hurt`**, after `wound` or with a separate place.
- **`lets_go` is the one way out of `dragged`**, which the heap sets while the heap holds the player.

## How the heap is built

- **One rule**, or the heap is a random pile: a back of chests and halves with the widest in front (with too few, arms and legs lie down in a row), legs along both sides, two arms ahead, heads where none should be. `arrange` in `rest.gd` sorts the pieces, `build` and `grow` seat the pieces.
- **The chain goes where the heap's front went** (`trail`), so the heap never cuts a corner.
- **Pieces**: `pieces[0]` is only a mark for whatever aims at a chest, `pieces[1]` the heap's first head, and `part_of` says what a piece belongs to.
- **Hands and feet** stand still while carrying the link (`Limb.tread` in `rest.gd`: a wave from front to back; `walk` when the heap only shuffles about), and the tests measure that.
- **Under the ground** (`in_earth`): only while the heap climbs out is any part under the ground. The heap may stand below the heap's grave later, under a rig.

## How the heap hunts

- **Like a snake** (`rear`, `cranes`): with the player in sight the front stands up on the links behind, face at the player's height or above, and the heap goes round the player, so the player sees the whole heap from the side.
- **The warning** (`paws`): the heap drops flat and all the heap's feet drum on the spot.
- **The run** (`gallops`): faster than the player can run and hardly able to turn. Step aside, and the heap may crash into a wall, or into the fence at the edge (`FENCE`). A heap that does fall off the tower is dead.
- **The opening** (`heaves`, `OPEN`): after the run the heap heaves for breath and feels everything more.
- **The hold** (`holds`): the heap takes hold of the player once and then not for ten seconds (`HOLDS.again`). The heap turns the player round to the heap's face, and every V counts whichever way the player looks and whatever the player carries (`beaten_off`). The heap lets go if a parasite gets to the player, and parasites wait while the heap has the player.
- **Without a head** the heap goes to the last sound and forgets the sound there (`heard`, `hunts`). Whether the heap hears the player (`hears`) is decided before the forgetting: decided afterwards, a heap of only legs drove the player round the whole roof and never kicked (2026-12-28).

## Shooting the heap apart

- **Health** is the sum of what holds the heap together (`strength` of each link, limb and head): `give_way` takes the strength away, `drop` lets fall what that strength held, and behind a cut link everything falls.
- **From in front** the heap's arms and chest take what's meant for the thin places behind (`covers`), so the player has to get to the heap's side to cut the heap.
- **Where the cut is** (`angers`): cut near the front the heap reels, cut further back the heap comes for the player at once.

## Friends

- Friends are told what the heap is made of (`recipe` in `rest.gd`) before the heap is born, then only where the heap's front is and what the heap does.

## Sound

- **Drumming**: the heap's feet drum faster through the 0.8 second warning. In full stride, every hand and foot sounds where the limb lands. The staggered gasps after a collision mark the opening to shoot. Listen with `--fight=heap_run,heap_blind`.
- `--fight=heap_arms` records two real V blows to break the grip. `heap_heads` loses every head, turns to listen, then loses a stretch of back. The final rip follows each falling link. `heap_throw` checks a legless heap.
- The rush, landing and strikes follow the same calls on every machine, and only the leader sends the cries.
