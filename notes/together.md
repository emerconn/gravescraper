---
paths:
  - "game/coop.gd"
  - "game/net.gd"
  - "game/mate.gd"
  - "web/worker.js"
  - "test/test_coop.gd"
  - "test/duo.mjs"
---

# Playing together

- **Playing together** (the top of `coop.gd` has the rules): `arena.coop` is null when the player plays alone, and nothing may cost anything then. Every living zombie belongs to the player the zombie hunts, `arena.player` always means the player at this machine, and on every other machine the zombie is a puppet: `_physics_process` off, showing a pose that comes over the line. What the player does to a zombie happens on the player's machine at once, whichever player the zombie belongs to; `step` compares the zombie with what the other machines know and tells the other machines. So a gun or an upgrade needs no co-op code, as long as the effect shows in health, lost pieces, being limp, frozen or reeling. Everything that isn't a zombie has to be told: `coop.net.tell` in the function that does the deed, a line in `hear`, (for a sound, `play_for_all`), and `arena.quiet` around doing the deed again there, so the deed pays nobody and isn't told once more. What comes in is from another player's computer: check the message (`fits`). Never count zombies (`roll`), never bring back a dead zombie under the same `tag`, and tell changes, not totals. A new kind of zombie needs the following to be shared: the pose must be complete in `pack` (a parasite sends where each link is, so the parasite shows on a face, in a hand and on the floor alike), what a pose doesn't show goes in the two bytes of `shows` and comes out in `show_as`, `calm` says when the zombie may change hands, and `taken_over` leaves the zombie whole when the zombie had to change hands in the middle of something. What hurts zombies without a player's shot (acid, grates) does so only on one machine (`ours`, `mine`), or the damage would come once for each player. Friends have bodies (`elbow`): the player can't walk through a friend, and sprinting or dashing into a friend knocks the friend flat for two and a half seconds (`knocked` in `fall.gd`; the user), in which nothing hurts the friend. Nobody pauses the game for the other players: in the menu the player is `busy`, no key does anything, and no enemy hunts the player. Cloudflare's free plan counts messages, so never send more often; put new data in the message that goes out anyway. Raise `PROTOCOL` in `net.gd` when a message changes. A friend who joins in the middle gets everything a floor begins with from `given` in `arena.gd`, also on floor 1, and then how far each event is, from `state` and `hear_state`: anything new that begins with a floor belongs in both, with a scene in `amid`.
- **Friends see everything the player does** (the user asked for exactly that), and nearly everything is sent without extra code, so test anything new in `shows` and look from a friend's side:
  - Every `burst`, `spray` and `mark` in `arena.gd` is passed on, packed into some 20 bytes when the message goes out. What every machine works out alone (an explosion the machine has been told about, a zombie dying, the KABOOM, a shop) has to run in `only_here`, or friends would see the effect twice.
  - Every part of the player's gun that isn't in the usual place, the player's hands off the gun and what the hands hold (`snap_hands` in `mate.gd`). A new item in the player's hands is a line in `LOOSE`.
  - Everything the player has in the air (`snap_drones`): a new flying item is a word in `AIR`, a line in `in_air` in `smith.gd` and a look in `thing`.
  - Holes, cuts and where a body goes that the player has shot or thrown (`wounded`, `sliced`, `pack_bodies` in `coop.gd`). Arrows and chains fly on every machine, and with `from_friend` arrows and chains do nothing there.
  - What friends do shows `BEHIND` late, just as the friends' bodies do (`due`), or shots would come out of thin air ahead of the friend. A fight of 14 zombies is about 25 kB a second.
- **What only the leader knows** has to be told when the fact changes: after the bell was rung, friends had the old number of zombies still to come for two seconds and more, because only `born` brings the number.
- **A friend may have sounds the player doesn't have yet.** A friend who has only just joined has hardly any sounds for some seconds (20 seconds on a busy test machine), but zombies hunt the friend already. So `play` tells the other machines what a zombie does before `play` asks whether the sound is made here.
- **Only the dead can be cut in half**, and a death is told in the next `step`. The cut goes out after the death (`cuts`): when a message left in between, the cut came before the death, and the zombie stayed whole on friends' machines for good.
- **A line that stops for a moment** (a tenth of a second is enough) put friends and zombies 1 to 3 m further in one frame, some 30 times a minute. Now friends and zombies hurry there (`catch_up` in `mate.gd`). In `climb` the room stops the line on purpose (`bad_line`); while the line doesn't stop, nobody ever jumps.
- **Before you believe that two games see different things**, look whether a message was still on the way. For a day `same` in `test_coop.gd` seemed to find a zombie that only one game knew (`down`, `fight`, `join`), but in 1,500 births the other game had always heard of the zombie a moment later: a tide sets `arena.timer` to 0 when the tide begins, so the two seconds `same` had added to the timer kept no zombie away, and on a busy machine every look fell between a birth and the birth's message. Now `same` stops the clock (`STOPPED` in `rush.gd`) and every game's own zombies while `same` looks. With the clock stopped tides take longer to come, so make sure that there are zombies to compare (`more_come`): two empty floors are always the same.

## Files

| File | What the file does |
|---|---|
| `game/coop.gd` | Playing together: who moves which zombie, what everybody is told, who's down, going up, joining, starting again. |
| `game/net.gd` | The line to the others: one message from each player 20 times a second, through the room in `web/worker.js`. |
| `game/mate.gd` | The other players as the player sees the other players, and how positions and turns are packed. |
| `test/duo.mjs` | Two browsers play the build together in a real room, photographed from both sides (`reference/duo.png`). |
| `web/worker.js` | Serves the compressed `index.wasm`, see below, and is the room where people who play together meet. |
