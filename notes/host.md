---
paths:
  - "game/net.gd"
  - "game/host.gd"
  - "game/door.gd"
  - "test/friends.gd"
  - "test/friends.mjs"
  - ".github/workflows/friends.yml"
---

# One player hosts: the room, the code, the door in the router

One player's game is the server, and friends connect to that computer over UDP. The only thing on the internet is a small meeting point that helps the two games through the routers and never sees the game ([meeting](meeting.md); the user, #68). The most important thing to keep: strangers can knock on the port, so nothing may trust a stranger. What the messages mean is in [together](together.md).

## Files

| File | What the file does |
|---|---|
| `game/net.gd` | The friend's side: looking for the host, one message from each player 20 times a second (`PACE`), and the code. The line is `wire.gd` ([meeting](meeting.md)). |
| `game/host.gd` | The room in the host's game: which players are here, which strangers get in, and passing on what everybody sends. |
| `game/door.gd` | The host's address at home and on the internet, and the door in the router between the two (UPnP). |
| `test/friends.mjs`, `test/friends.gd` | Real release apps host and join each other, on one computer or on three, and the player inside each app who clicks, walks and shoots. |

## Hosting and joining

- **Hosting:** PLAY WITH FRIENDS in the grave opens the room (`host.gd`) in that player's game, opens a line to the meeting point (`desk`), asks the router for a door (`door.gd`, some seconds, on a thread) and then copies the code (`copy_code` in `arena.gd`).
- **Joining:** the friend copies the message with the code and presses JOIN WITH A COPIED CODE. The friend's game starts again in that room, as the same tower.
- **The restart waits for the end of the frame** (`start_over` in `arena.gd`): `reload_current_scene` takes the game out of the tree at once, and the code that called still wants the tree. In 0.2.0 the line after the click on JOIN was `get_viewport().set_input_as_handled()`, and every release app crashed there, on Windows (0xC0000005), Mac and Linux. The debug engine only prints an error, and no suite had pressed the button.
- **A player who plays alone** has no open port and no thread.
- **When the host leaves**, everybody goes on alone, where everybody is (`end` in `coop.gd`).
- **The host's own game** joins the room like a friend's game, over 127.0.0.1. So for the rest of the code nobody is special, and the host leads only because the host is there first (`runs_room`).
- **The code** is `grave-` and 31 letters (`writes` in `net.gd`): the host's address at home, the host's address on the internet, both with the port, the secret, and a letter that shows a typo or a missing piece.
- **Finding the host** (`looks_for_host`): the friend's game rings at the address at home and at the address on the internet at the same time, and after `SOON` seconds asks the meeting point as well. The first line that opens gets the first message, and when the host doesn't answer there, the next line does. After `SEARCH` seconds the player reads why nobody was found: `far`, or `blocked` when the host has written back but no way opened.
- **A full room keeps silent** while one of the players has said nothing for `QUIET` milliseconds (`greet`): a friend whose game crashed otherwise reads that the room is full, because of the friend's own old place.
- **A line that breaks** (`hang_on`) is tried again at once on the same way (`found`), and through the meeting point after `SOON` seconds.
- **Only the same version plays together** (`greet`, `Version.text()`): host and friend both read the two versions on the display. Between two releases the commit is part of the version, so two builds of `main` don't play together either.

## What a home needs

- **Nearly always nothing:** the two games open the way from inside ([meeting](meeting.md) says which routers let that happen). A door by UPnP or by hand is the second way, for two strict routers and for the day the meeting point is down. The very last way for two strict routers is a [relay](relay.md).
- **The grave says "home only"** (`shut_out` in `hud.gd`, `why` in `door.gd`) when neither the router nor the meeting point answers.
- **A yes from the player:** the Mac or Windows asks once whether the game may take connections. A new Mac also asks whether the game may look for devices at home.
- **A port opened by hand** (UDP 27414, `PORT`; until 0.3.0 TCP): the player says the address with `address 1.2.3.4` in the console, or `--host --address=1.2.3.4`.
- **What friends learn:** friends who get the code learn the host's address on the internet. The line is locked with the secret from the code.
- **The door was tried** against a real router program (miniupnpd, TCP, 2026-12-27) and in the suite `routers` against a pretended router (UDP): the first door is taken, the next one opens, a friend comes in, the door shuts. A real router at home has not been tried yet.
- **A router behind a provider's shared address** counts as not connected for the engine, so `ask` in `door.gd` looks at `igd_status`.

## The rules here

- **Trust nobody before the secret** (49 bits): a message that isn't locked with the secret ends the stranger's line (`wrong`). `KNOCKS` strangers at a time, `KNOCK` seconds each, `FIRST` bytes, and no word from the game. Only ENet's own greeting tells a stranger that something listens there. The port may be open to the whole internet.
- **A friend's letter may not name every address** (`is_place` in `meet.gd`), and the host tries only `TRIES` ways a minute: a changed game could else make the host send packets to anybody.
- **After that `wrong` ends nothing:** anybody can send a broken packet in a player's name, so such a packet is only thrown away.
- **A friend can still be a changed game:** messages have a longest length (`LONGEST`), a number for each second (`RATE`, with 25 a second for a [voice](voices.md)) and a longest queue (`JAMMED`).
- **Nonsense throws the player out for good** (`throw_out`): the address stays out, except for players from the same home who were in the room before (`known`). The room passes every message on to everybody, so the host's game sees all the nonsense there is.
- **Never a `WebSocketPeer` where strangers can knock:** in Godot 4.8 the request `GET /`, `A:b`, `B:c`, `C:d` ends the whole game with `Index p_index = 2 is out of bounds`.
- **The room passes messages on unread:** `bytes_to_var`, `decode_var` and `has_encoded_var` print an `ERROR` for each broken message.
- **The first message of a line must never change** (`looks_for_host` in `net.gd`, `greet` in `host.gd`), or two versions can't read any more that the versions are different.
- **The friend's game hangs up, never the room**, after "full" or "old" (`hear` in `net.gd`): a line that ends takes the last words along. When the host leaves, the hang-up says so (`LEAVES`), and ENet repeats the hang-up until the friend's game confirms.
- **Silence only counts while this computer listens** (`looked` in `wire.gd`): after a sleep or a long stall the room would otherwise throw out the host's own game, and a friend would lead from then on.

## Real apps on all systems (`test/friends.mjs`)

- **Why:** the suites run in the debug engine on ARM Linux, where a fault only prints a line that ends a release app. A friend on Windows found the crash of 0.2.0 before any test did.
- **What happens:** `test/friends.gd` goes into a copy of the app. The host clicks PLAY WITH FRIENDS and walks in a square. Each guest clicks JOIN WITH A COPIED CODE, sees the host move, makes a runner and shoots the runner dead, and the host has to see the runner die. A crash or an `ERROR` line makes the test red at once, a step that is never reached only the second time.
- **Here, without a window, in 20 seconds:** `node test/friends.mjs build Mac`, then `node test/friends.mjs play Mac Mac`. Up to three guests. `AT=v0.2.0` in front of the first command takes an older game.
- **Through the real meeting point:** `MEET=1` in front of the second command. Then no address in the code is right, so the guests can only come the new way. Without `MEET` no test asks the internet.
- **After every push** (the workflow Check the game): Windows hosts for Windows and Linux, and Linux hosts for Windows and Linux, so all four pairs, and three players at once. Both on Windows machines, where Linux runs in WSL 1, which shares the network. No Mac, because a release waits for that workflow, and GitHub has too few Macs: a job may wait for 15 minutes and is then cancelled (2026-12-28).
- **With a window** (`WINDOW="guest 1"`) and the real clipboard plays only one Windows guest before a release, with the Windows host (beside the Linux host the window took all processors on GitHub's slow machines, and four of ten tries failed, 2026-12-30), and that guest only looks: without a graphics chip the game draws one picture a second, and needs 100 seconds until the click on JOIN, however small the window is.
- **All nine pairs, before a release** (the pull request becomes ready) **and by hand** (`gh workflow run friends.yml`, the workflow Friends on all systems): three machines meet through the real meeting point, as players at home do. Every machine hosts a game and joins all three games, all at the same time, so four games run on each machine. The machines also tell each other through a room there how far along each machine is (`everywhere`), and nobody else can work out the names of the rooms. A cancelled run means that GitHub had no Mac.
- **Nobody waits for a guest who has given up** (2026-12-30): the host goes on with the guests who came (the file `fewer`), so only the pair that failed is red. Before, one Mac that found no host made six pairs red and the run 26 minutes long.
- **Each guest presses JOIN a second time after a refusal**, as a player would: a Windows machine without a graphics chip stood still for seconds while two others came in, and heard no knock of the third (2027-01-01).
- **A guest who doesn't get in says how far the search came** (`search` in `friends.gd`): whether the meeting point and the host answered, and how many knocks arrived. Never an address, because everybody can read what GitHub prints. That line showed on 2026-12-30 why a Mac now and then got to no host ([meeting](meeting.md), touchy routers).
- **Until 2026-12-29 the machines met over Tailscale**, which left out the part that can go wrong for players: the meeting point and the two routers. The user keeps the secrets `TS_AUDIENCE` and `TS_OAUTH_CLIENT_ID` in the repo in case Tailscale is needed again, so never delete the two. The old workflow is `friends.yml` in fc341737.
- **`node test/friends.mjs router` says whether a router is strict.** GitHub's three machines mostly have friendly routers (Linux once had a strict one, and all pairs got through). When a pair fails, look there first: behind two strict routers a pair only meets over the [relay](relay.md).
- **"NO LINE"** is a warning and never red: a machine or the meeting point didn't answer, and that says nothing about the game.
- **Try the three-machine mode on one computer:** `PEERS="Linux=127.0.0.1:9001 Mac=127.0.0.1:9002 Windows=127.0.0.1:9003"` in front of `node test/friends.mjs everywhere <Linux, Mac or Windows>`, three times at once.
