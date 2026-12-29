---
paths:
  - "game/brink.gd"
  - "game/ledge.gd"
  - "game/peer.gd"
---

# Pushing enemies over the edge, and leaning out to look

The slow way to throw an enemy off the roof, close up, and how the player looks down the wall. Keep pushing dangerous: a pushed zombie may come back at the player or take the player's arm.

## Files

| File | What the file does |
|---|---|
| `game/brink.gd` | An enemy up on the edge after a push: swaying, going over, coming back at the player, or hanging on the player's arm. |
| `game/ledge.gd` | Leaning out over a parapet, a railing or a broken window: which edge is in front of the player, and where the player's eyes and free hand go. |
| `game/peer.gd` | Where the player's eyes go while the player stays put: under a zombie who flies over the player, and out over the edge with a zombie on the player's arm. |

## The rules here

- **Never check for edges anywhere else** (`takes`, `NEAR`): every small push (`stagger`) near an edge ends up in `brink.gd` automatically, whatever the push comes from.
- **No enemy may stay in the stone** (`slips_through` in `ragdoll.gd`): an enemy that goes limp with the chest on one side of a parapet and the legs on the other hangs there by the joints for good, alive, below the window or under the floor, and the floor never ends. So whatever sends a body over an edge calls `slips_through`: nothing solid holds the body until all of the body is out. Never give the body collisions back by the clock.
- **The ways into the stone that were found:** the player swung up over an enemy that was only just coming, got up while an enemy was on the way past or on the player's leg, hit an enemy just as the enemy crossed the stone, or tipped an enemy over beside a corner.
- **What saves a stuck enemy:** an enemy that isn't on the stone yet when the player swings up is thrown back onto the roof (`booted` in `tread.gd`). An enemy that is alive and limp for `WEDGED` seconds (`enemy.gd`) gets out without help, over the edge or out of a grave.
- **`upset` in `enemy.gd`** holds `brink.gd` or `headlong.gd`. Both need `step`, `pushed`, `hit` and `lets_go`, and `limp` ends both.

## Over the edge by hand (`brink.gd`)

- **Which edge** (`edge`, `look_at_edge`): a parapet, a gap, a shaft, a walkway, or a window, whose glass goes first.
- **Swaying** (`sway`): a zombie pushed backwards stands on the rim with both arms going round, and a zombie who runs into the rim hangs belly down over the rim. One more push, any wound or a bump from another zombie and the zombie is gone.
- **Coming back** (`SAVES`, `comes_back`, `lands_on`): left alone, one zombie in three comes back at the player. If the player still stands there, the zombie comes down on top of the player and drives the player back, which the player can dodge like a blow.
- **On the player's arm** (`catches`, `on_your_arm`, `CATCHES`; `sleeve` in `holds.gd`): now and then, more often the higher the player is, the pushed zombie gets hold of the player's arm, pulls the player against the wall and hangs on the arm over the street, face to face, going up the arm hand over hand. Any shot, V, C or F and the zombie is gone. If the player does nothing the zombie is up and on the player.
- **Nothing kills the zombie up there** (`spared`), so the zombie goes over alive, which matters for [debt](debt.md).
- **What throws bodies** (`launch`, the gravity gun) knows nothing of `brink.gd`.
- **A bump between enemies** (`by_enemies`) tips nobody off a walkway, which is so narrow that half of a crowd would fall.
- **Pay** (`yours`, `unpaid`): only falls that the player had a hand in are paid.
- **Brutes** (`shoulder` in `brute.gd`): a brute that merely walks pushes zombies along an edge and not over the edge, and only a brute in a rage or charging doesn't care. Else brutes clear the roof for the player while the player stands there.
- **The fence** still holds the player, not the zombies.
- **Zombies who see a fall** (`gape`) draw back with both arms before the face, some stumbling or sitting down, once in a while. Zombies show no other fear: the user wants the zombies frightening.
- **The paper tag about V** (`LESSONS`, `learnt`) goes away after so many zombies that the player pushed.
- **The player goes along with a push** (`looks_after` in `ledge.gd`, `GLANCE`): up against the stone and out over the stone, for a second without a key, and for as long as the player looks down.

## Leaning out (`ledge.gd`)

- **Only the player's head and hands move.** Where the player is doesn't change, so nothing on the roof has to know about the leaning.
- **What makes the player lean out** (`PUSH`, `GLASS`, `STEEP`): walking into the edge for a third of a second, Q or E while facing the edge, or looking steeply down beside the edge. A window takes a little longer, because the player's elbow goes through the glass first (`through`).
- **The pipe** (`show_pipe`): the player's glove holds a pipe that is only there while the player looks, with every gun. A gun that takes two hands gets the other hand back when the player uses the gun.
- **How far down** (`nod`, `UNDER`): the player can look a little further than straight down, or the player couldn't aim at the wall below.
- **A hit while leaning** sends the player over the stone (`edge.gd`), and so does Space.
- **For other code** (`out_there`, `where`, `edge`, `find`): whatever asks whether the player sees down the wall asks `out_there`, which is also true while the player hangs there, and `where`. `edge` and `find` are there for whatever else happens at an edge.
- **What moves the view without the player** is multiplied by the view movement slider.

## Sound

- `--fight=sleeve,leap_back` follows the shove. Each pull on the player's arm tightens the cloth and brings the mouth closer. On the third pull stitches begin to go.
- `--fight=elbow` follows leaning through glass.
