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

One player's game is the server, and friends connect to that computer (the user, 2026-12-27: no Cloudflare). No server runs on the internet, and no third party is asked for anything. The most important thing to keep: strangers can knock on the port, so nothing may trust a stranger. What the messages mean is in [together](together.md).

## Files

| File | What the file does |
|---|---|
| `game/net.gd` | The line to the others: one message from each player 20 times a second (`PACE`), through the room of the host. And the code. |
| `game/host.gd` | The room in the host's game: which players are here, which strangers get in, and passing on what everybody sends. |
| `game/door.gd` | The host's address at home and on the internet, and the door in the router between the two (UPnP). |
| `test/friends.mjs`, `test/friends.gd` | Real release apps host and join each other, on one computer or on three, and the player inside each app who clicks, walks and shoots. |

## Hosting and joining

- **Hosting:** PLAY WITH FRIENDS in the grave opens the room (`host.gd`) in that player's game, asks the router for a door (`door.gd`, some seconds, on a thread) and then copies the code (`copy_code` in `arena.gd`).
- **Joining:** the friend copies the message with the code and presses JOIN WITH A COPIED CODE. The friend's game starts again in that room, as the same tower.
- **The restart waits for the end of the frame** (`start_over` in `arena.gd`): `reload_current_scene` takes the game out of the tree at once, and the code that called still wants the tree. In 0.2.0 the line after the click on JOIN was `get_viewport().set_input_as_handled()`, and every release app crashed there, on Windows (0xC0000005), Mac and Linux. The debug engine only prints an error, and no suite had pressed the button.
- **A player who plays alone** has no open port and no thread.
- **When the host leaves**, everybody goes on alone, where everybody is (`end` in `coop.gd`).
- **The host's own game** joins the room like a friend's game, over 127.0.0.1. So for the rest of the code nobody is special, and the host leads only because the host is there first (`runs_room`).
- **The code** is `grave-` and 31 letters (`writes` in `net.gd`): the host's address at home, the host's address on the internet, both with the port, the secret, and a letter that shows a typo or a missing piece.
- **Finding the host** (`dial`): the friend's game tries the address at home for `TRY` seconds, then the address on the internet, in turns for `SEARCH` seconds. The router knows the address on the internet, so nobody else is asked.
- **Only the same version plays together** (`greet`, `Version.text()`): host and friend both read the two versions on the display. Between two releases the commit is part of the version, so two builds of `main` don't play together either.

## What a home needs

- **A router with UPnP switched on.** Where the router says no, or the provider gives several homes one address together, the grave says so (`why` in `door.gd`, `shut_out` in `hud.gd`), and only friends at home get in: then a friend should host.
- **A yes from the player:** the Mac or Windows asks once whether the game may take connections. A new Mac also asks whether the game may look for devices at home.
- **A port opened by hand** (TCP 27414, `PORT`): the player says the address with `address 1.2.3.4` in the console, or `--host --address=1.2.3.4`.
- **What friends learn:** friends who get the code learn the host's address on the internet, and the line isn't encrypted.
- **The door was tried against a real router program** (miniupnpd in a container, 2026-12-27): opening, a friend from outside, closing. A real router at home has not been tried yet.

## The rules here

- **Trust nobody before the secret** (49 bits; `greet` in `host.gd`): `KNOCKS` strangers at a time, `KNOCK` seconds each, `FIRST` bytes, and no answer at all. The port may be open to the whole internet.
- **A friend can still be a changed game:** messages have a longest length (`LONGEST`), a number for each second (`RATE`) and a longest queue (`JAMMED`).
- **Nonsense throws the player out for good** (`throw_out`): the address stays out, except for players from the same home who were in the room before (`known`). The room passes every message on to everybody, so the host's game sees all the nonsense there is.
- **Never a `WebSocketPeer` where strangers can knock:** in Godot 4.8 the request `GET /`, `A:b`, `B:c`, `C:d` ends the whole game with `Index p_index = 2 is out of bounds`.
- **The room passes messages on unread:** `bytes_to_var`, `decode_var` and `has_encoded_var` print an `ERROR` for each broken message.
- **The first message of a line must never change** (`poll` in `net.gd`, `greet` in `host.gd`), or two versions can't read any more that the versions are different.
- **The friend's game hangs up, never the room**, after "full", "old" or "gone" (`hear` in `net.gd`), and the room waits for that (`close`). A line that ends while something on the line is still unread takes the last words along (also in Godot: status 3 and nothing to read).
- **Silence only counts while this computer listens** (`looked` in `host.gd`): after a sleep or a long stall the room would otherwise throw out the host's own game, and a friend would lead from then on.

## Real apps on all systems (`test/friends.mjs`)

- **Why:** the suites run in the debug engine on ARM Linux, where a fault only prints a line that ends a release app. A friend on Windows found the crash of 0.2.0 before any test did.
- **What happens:** `test/friends.gd` goes into a copy of the app. The host clicks PLAY WITH FRIENDS and walks in a square. Each guest clicks JOIN WITH A COPIED CODE, sees the host move, makes a runner and shoots the runner dead, and the host has to see the runner die. A crash or an `ERROR` line makes the test red at once, a step that is never reached only the second time.
- **Here, without a window, in 20 seconds:** `node test/friends.mjs build Mac`, then `node test/friends.mjs play Mac Mac`. Up to three guests. `AT=v0.2.0` in front of the first command takes an older game.
- **After every push** (the workflow Check the game): Windows hosts for Windows and Linux, and Linux hosts for Windows and Linux, so all four pairs, and three players at once. Both on Windows machines, where Linux runs in WSL 1, which shares the network. No Mac, because a release waits for that workflow, and GitHub has too few Macs: a job may wait for 15 minutes and is then cancelled (2026-12-28).
- **With a window** (`WINDOW="guest 1"`) and the real clipboard plays only the Windows guest before a release, and that guest only looks: without a graphics chip the game draws one picture a second, and needs 100 seconds until the click on JOIN, however small the window is.
- **All nine pairs, before a release** (the pull request becomes ready) **and by hand** (`gh workflow run friends.yml`, the workflow Friends on all systems): three machines meet over Tailscale, every machine hosts once, and all three join. All nine were green for the first time on 2026-12-28, in seven minutes. A cancelled run means that GitHub had no Mac. No key is stored: Tailscale trusts what GitHub says about the repo. A run uses about 20 of the 1,000 free minutes a month.
- **The setup in Tailscale** (only the user has the account): the policy lets `tag:ci` reach only `tag:ci`, because the repo is public. The credential is OpenID Connect with the scope Auth Keys (write), the tag `tag:ci` and the subject `repo:emerconn@11001576/gravescraper@1509346631:*`. GitHub puts the numbers in for every repo made after 2026-07-15 (`gh api repos/emerconn/gravescraper/actions/oidc/customization/sub`), and without the numbers no machine gets in.
- **"NO LINE"** is a warning and never red: Tailscale was down, and that says nothing about the game.
- **Try the three-machine mode on one computer:** `PEERS="Linux=127.0.0.1:9001 Mac=127.0.0.1:9002 Windows=127.0.0.1:9003"` in front of `node test/friends.mjs everywhere <Linux, Mac or Windows>`, three times at once.
