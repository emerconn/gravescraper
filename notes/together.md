---
paths:
  - "game/coop.gd"
  - "game/mate.gd"
  - "test/test_coop.gd"
---

# Playing together: what friends must see, and which machine moves what

Up to four players in one tower, each in a separate game that shows the same fight. `arena.coop` is null when the player plays alone, and then nothing may cost anything. The top of `coop.gd` has the rules. How the games find each other, and what goes over the line, is in [host](host.md) and [meeting](meeting.md).

## Files

| File | What the file does |
|---|---|
| `game/coop.gd` | Playing together: which machine moves which zombie, what everybody is told, friends who are down, going up, joining, starting again. |
| `game/mate.gd` | The other players as the player sees the other players, and how positions and turns are packed. |
| `test/test_coop.gd` | Two or three games at once, for all co-op suites (`test/coop.sh`, [tests](tests.md)). |

## A new thing that friends must see

- **Step 1, look whether the effect shows on a zombie:** a gun or an upgrade needs no co-op code as long as the effect shows in health, lost pieces, being limp, frozen or reeling. `step` in `coop.gd` compares each zombie with what the friends know, and tells the friends the difference.
- **Step 2, a new message for everything that isn't a zombie:** `arena.coop.net.tell("pit", [values])` in the function that does the deed, only if there is an `arena.coop` and `arena.quiet` is off. Then a line in `hear` (`coop.gd`) and a function named after the message (`hear_pit`).
- **Step 3, check the message** (`fits`, first thing in `hear_pit`): the values come from another player's computer. Check kinds and ranges too, and do nothing if anything is wrong.
- **Step 4, do the deed again with `arena.untold`**, so that the deed pays nobody and isn't told once more. Never set `quiet` by hand: `false` at the end, in the middle of another friend's doing, lets the rest go out once more. Long functions keep `was_quiet`.
- **Step 5, a deed that belongs to the friend's body** (a shot, an arrow, a throw): put the name into the `hear_later` line of `hear` and a branch into `reveal`. Then the deed shows `BEHIND` late, just as the friends' bodies do, or shots would come out of thin air ahead of the friend.
- A voice adds the enemy tag to `heard`. Use the local head for the direction, or the reported place after the enemy has gone.
- **Step 6, a sound:** `play_for_all` (`arena.gd`, `sounds.gd`). What a zombie says unprompted is a name in `SPOKEN` (`coop.gd`).
- **Step 7, something in the player's hands:** a line in `LOOSE` (`mate.gd`), the place in `snap_hands` and the look in `loose_one`.
- **Step 8, something in the air:** a word in `AIR` (`mate.gd`). What a gun throws gets a line in `in_air` and a look in `thing` (`smith.gd`), and what comes out of the pockets gets a line in `snap_drones` and a look in `take_drones` (`mate.gd`).
- **Step 9, something that begins with a floor or changes during a floor:** a friend who joins in the middle gets everything a floor begins with from `given` in `arena.gd`, also on floor 1, and then how far each event is, from `state` and `hear_state` in `coop.gd`. The new thing belongs in both, with a scene in `amid` (`test_coop.gd`).
- **Step 10, look from a friend's side:** test the new thing in `shows` (`test_coop_world.gd`). A new kind of zombie: see Zombies below.

## The rules here

- **Friends see everything the player does** (the user asked for exactly that). Nearly everything is sent without extra code: see What is sent without extra code.
- **`arena.player` always means the player at this machine.** Other players are in `mates`.
- **Never send more often** (`PACE` in `net.gd`): everything goes up the host's line to the internet, once for each friend. Put new data in the message that goes out anyway. A fight of 14 zombies is about 25 kB a second.
- **Never count zombies** (`roll`): a list of living zombies keeps all machines in agreement, and `arena.alive` follows the list. Tell changes, not totals.
- **Dead is final** (`dead`): never bring back a dead zombie under the same `tag`. A raised zombie is a new zombie.
- **What hurts zombies without a player's shot** (acid, grates, fire) does so on one machine only (`is_ours` in `arena.gd`, `mine` in `coop.gd`), or the damage would come once for each player.
- **What only the leader knows** has to be told when the fact changes. After the bell was rung, friends had the old number of zombies still to come for two seconds and more, because only `born` brings the number. So `ring` in `rush.gd` tells `wave` too.
- **What every machine works out alone** runs in `only_here` (`arena.gd`): an explosion the machine has been told about, a zombie dying, the KABOOM, a shop. Otherwise friends see the bursts twice.
- **Nobody pauses the game for the other players** (`busy`): in the menu no key does anything, and no enemy hunts the player.
- **Messages may change freely**, because only the same version plays together. The one exception is the first message of a line ([host](host.md)).
- **A question from a friend is answered once in a message** (`asked` in `coop.gd`): a `state` is some 8 kB, and many questions in one message broke the host's own line.

## Zombies

- **Every living zombie belongs to the player the zombie hunts** (`whose`): only that player's machine lets the zombie think. On every other machine the zombie is a puppet: `_physics_process` is off, and the zombie shows a pose that comes over the line (`show_puppet`).
- **What the player does to a zombie happens on the player's machine at once**, whichever player the zombie belongs to. If the zombie then needs a step of the zombie's own (thrown, frozen, a leg lost), the player's machine takes the zombie over (`take`).
- **A new kind of zombie** has to be complete in `pack`. What a pose doesn't show goes into the two bytes of `shows` and comes out in `show_as`. `calm` says when the zombie may change hands, and `taken_over` leaves the zombie whole when the zombie had to change hands in the middle of something.
- **A kind that isn't made of the usual pieces** needs a separate pose: a parasite sends where each link is (`pack_links`, `links_of` in `leech.gd`), so the parasite shows on a face, in a hand and on the floor alike. Giants use `tell_pose` and `pose_of`.
- **Only the dead can be cut in half** (`cuts`): a death is told in the next `step`, and the cut goes out after the death. When a message left in between, the cut came before the death, and the zombie stayed whole on friends' machines for good.
- **Zombies hunt a friend who has only just joined**, and the friend's game has hardly any sounds for some seconds (20 on a busy machine). So `play` (`sounds.gd`) tells the other machines what a zombie does before `play` asks whether the sound is made here.
- **After a stall friends and zombies hurry to the right place** (`catch_up` in `mate.gd`). A line that stops for a tenth of a second put friends and zombies 1 to 3 m further in one frame, some 30 times a minute. When the messages of a second are lost, a runner is 7 m further: only more than `FASTEST` counts as put somewhere else. With such a stall every four seconds friends jumped more than 2 m some 30 times a minute in 0.3.0, and now twice.

## Friends' bodies

- **Friends are solid** (`elbow`, `coop.gd`): the player can't walk through a friend. Sprinting or dashing into a friend knocks the friend flat for two and a half seconds (`knocked` in `fall.gd`; the user), and nothing hurts the friend meanwhile.
- **A friend's body copies the player's body** (`snap`, `take` in `mate.gd`): what the player's body does shows on the friend's body without extra code.

## What is sent without extra code

- Start a friend's rocket exhaust on the first visible position. `Flyby` uses the distance to the local player for rockets and motors.

- **Bursts and marks:** every `burst`, `spray` and `mark` in `arena.gd` is passed on, packed into some 20 bytes when the message goes out (`pack_bits`).
- **The gun and the hands** (`snap_hands`, `mate.gd`): every part of the gun that isn't in the usual place, the hands off the gun, and what the hands hold.
- **What the player has in the air** (`snap_drones`, `mate.gd`).
- **Wounds, cuts and where a body goes** that the player has shot or thrown (`wounded`, `sliced`, `pack_bodies` in `coop.gd`).
- **Arrows and chains** fly on every machine. With `from_friend` arrows and chains do nothing there but fly.

## Friendly zombies

- **Friendly zombies** (`feud.gd`, see [rituals](rituals.md)) are in `pals`, never in `roll`, so no floor waits for a friendly zombie.
- **A friendly zombie never changes hands:** the machine of the player who raised the friendly zombie moves the zombie, and everybody else sees a puppet.
- **The messages of a raising:** `lifts` (a friend raises, and the player's machine only shows threads and bodies in the air), `raised` or `born` as for any zombie, `pal` (that zombie has changed sides), and `pal_falls` at the end.
- **An enemy that fights a friendly zombie** has to be on the same machine as the friendly zombie, or the two would fight in different places. So `turns_on` takes the enemy over, and while an enemy has a `feud` the enemy isn't `calm` and nobody gets the enemy.
- **`turns_on` refuses** an enemy in a friend's fist, and any enemy for 1.5 seconds after a friend has taken the enemy, or two machines would pull the enemy to and fro.
- **When a player leaves**, that player's friendly zombies fall apart (`drop_mate`). When only the line broke, the player tells the friends about the friendly zombies again (`pal_here`).

## Joining in the middle

- **Lamps that lightning has hit** are in `smashed` (`bolt.gd`) and in `state`. Everybody sees the bolt (`sky`), but a friend who came later once had one lamp more than the others.
- **What friends said before the state came** waits in `kept`, and is heard after the state.
- **When the leader's computer stalls while a friend joins**, the friend begins alone after 7 seconds (`ahead`), and two games of one floor exist. The game of the player who has been here longest goes on (`is_older`), also when two friends insist at once (`forced`). Before, the friend lacked all zombies from before for good. Suite `stalls`.

## Testing with friends

- **Real apps that host and join**, on Windows, Linux and Mac: `test/friends.mjs` ([host](host.md)).
- **Suites** are in [suites](suites.md). `shows` is for what one player does, `amid` for a friend who comes in the middle of an event, `climb` stops the line on purpose (`bad_line`): while the line doesn't stop, nobody ever jumps.
- **Two games without a window:** `Gravescraper --headless -- --host` prints the code once the router has answered, and `Gravescraper --headless -- --join=grave-…` joins. Without a mouse the games stay in the menu, where the room works all the same.
- **As in two homes**, with two containers that each have an address: `docker network create two`, then in one terminal `docker run --rm --network two -v "$PWD":/game godot-arm -- --host` and in the other `docker run --rm --network two -v "$PWD":/game godot-arm -- --join=grave-…`.
- **A whole fight in two containers:** start `test/test_coop.gd` once in each (as in `test/coop.sh`, with the numbers 0 and 1 and the same port), with one shared folder as the last word.
- **A test on an empty floor** begins with `empty_floor` (`test_coop.gd`): first the clocks of all players stand, then the floor is cleared. Before, a zombie that came in the last tenth of a second was still on the way to TWO, and TWO took that zombie for the zombie of the test.
- **Before you believe that two games see different things**, look whether a message was still on the way. So `same` stops the clock (`arena.timer` over `STOPPED` in `rush.gd`) and every game's own zombies while `same` looks.
- **With the clock stopped tides take longer to come**, so make sure that there are zombies to compare (`more_come`): two empty floors are always the same.
