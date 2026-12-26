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

- **Playing together** (the top of `coop.gd` has the rules): `arena.coop` is null when you play alone, and nothing may cost anything then. Every living zombie belongs to the player it hunts, `arena.player` always means you, and on everybody else's machine it's a puppet: `_physics_process` off, showing a pose that comes over the line. What you do to a zombie happens on your machine at once, whoever it belongs to; `step` compares it with what the others know and tells them. So a gun or an upgrade needs nothing for this, as long as what it does shows in health, lost pieces, being limp, frozen or reeling. What has to be told is what isn't a zombie: `coop.net.tell` in the function that does it, a line in `hear`, (for a sound, `play_for_all`), and `arena.quiet` around doing it again there, so it pays nobody and isn't told once more. What comes in is from someone else's computer: check it (`fits`). Never count zombies (`roll`), never bring back a dead one under the same `tag`, and tell changes, not totals. A new kind of zombie needs this to be shared: its pose must be complete in `pack` (a parasite sends where each link is, so it shows on a face, in a hand and on the floor alike), what a pose doesn't show goes in the two bytes of `shows` and comes out in `show_as`, `calm` says when it may change hands, and `taken_over` leaves it whole when it had to in the middle of something. What hurts zombies by itself (acid, grates) does so only on one machine (`ours`, `mine`), or it would once for each player. Friends have bodies (`elbow`): you can't walk through them, and sprinting or dashing into one knocks them flat for two and a half seconds (`knocked` in `fall.gd`; the user), in which nothing hurts them. Nobody pauses the game for the others: in the menu you're `busy`, no key does anything, and nobody hunts you. Cloudflare's free plan counts messages, so never send more often; put it in the one that goes out anyway. Raise `PROTOCOL` in `net.gd` when a message changes. Whoever joins in the middle gets everything a floor begins with from `given` in `arena.gd`, also on floor 1, and then how far each of them is, from `state` and `hear_state`: whatever is new and begins with a floor belongs in both, with a scene in `amid`.
- **Friends see everything you do** (the user asked for exactly that), and nearly all of it goes by itself, so test anything new in `shows` and look at it from a friend's side:
  - Every `burst`, `spray` and `mark` in `arena.gd` is passed on, packed into some 20 bytes when the message goes out. What every machine works out by itself (an explosion they've been told about, somebody dying, the KABOOM, a shop) has to run in `by_itself`, or they'd see it twice.
  - Every part of your gun that isn't where it usually is, your hands off it and what they hold (`snap_hands` in `mate.gd`). A new thing in your hands is a line in `LOOSE`.
  - Everything of yours in the air (`snap_drones`): a new one is a word in `AIR`, a line in `in_air` in `smith.gd` and what it looks like in `thing`.
  - Holes, cuts and where a body goes that you've shot or thrown (`wounded`, `sliced`, `pack_bodies` in `coop.gd`). Arrows and chains fly on every machine, and with `theirs` they do nothing there.
  - What they do shows `BEHIND` late, like themselves (`due`), or shots would come out of thin air ahead of them. A fight of 14 zombies is about 25 kB a second.
- **What only the leader knows** has to be told when it changes: after the bell was rung, friends had the old number of those still to come for two seconds and more, because only `born` brings it.
- **A friend may have sounds you don't have yet.** Whoever has only just come has hardly any for some seconds (20 of them on a busy test machine), but zombies hunt them already. So `play` tells the others what a zombie does before it asks whether that sound is made here.
- **Only the dead can be cut in half**, and that somebody died is told in the next `step`. The cut goes out after it (`cuts`): when a message left in between, it came before the death, and that zombie stayed whole for your friends for good.
- **A line that stops for a moment** (a tenth of a second is enough) put friends and zombies 1 to 3 m further in one frame, some 30 times a minute. Now they hurry there (`catch_up` in `mate.gd`). In `climb` the room stops like that on purpose (`bad_line`); while it doesn't, nobody ever jumps.
- **Before you believe that two of them see different things**, look whether something was still on its way. For a day `same` in `test_coop.gd` seemed to find a zombie that only one of them knew (`down`, `fight`, `join`), but in 1,500 births the other had always heard of it a moment later: a tide sets `arena.timer` to 0 when it begins, so the two seconds `same` had added to it kept nobody away, and on a busy machine every look fell between a birth and its message. Now it stops the clock (`STOPPED` in `rush.gd`) and everybody's own zombies while it looks. With the clock stopped tides take longer to come, so make sure that there's somebody to compare (`more_come`): two empty floors are always the same.

## Files

| File | What it does |
|---|---|
| `game/coop.gd` | Playing together: who moves which zombie, what everybody is told, who's down, going up, joining, starting again. |
| `game/net.gd` | The line to the others: one message from each player 20 times a second, through the room in `web/worker.js`. |
| `game/mate.gd` | The other players as you see them, and how positions and turns are packed. |
| `test/duo.mjs` | Two browsers play the build together in a real room, photographed from both sides (`reference/duo.png`). |
| `web/worker.js` | Serves the compressed `index.wasm`, see below, and is the room where people who play together meet. |
