---
paths:
  - "game/net.gd"
  - "game/host.gd"
  - "game/door.gd"
---

# One player hosts: the room, the code, the door in the router

One player's game is the server, and friends connect to that computer (the user, 2026-12-27: no Cloudflare). No server runs on the internet, and no third party is asked for anything. The most important thing to keep: strangers can knock on the port, so nothing may trust a stranger. What the messages mean is in [together](together.md).

## Files

| File | What the file does |
|---|---|
| `game/net.gd` | The line to the others: one message from each player 20 times a second (`PACE`), through the room of the host. And the code. |
| `game/host.gd` | The room in the host's game: which players are here, which strangers get in, and passing on what everybody sends. |
| `game/door.gd` | The host's address at home and on the internet, and the door in the router between the two (UPnP). |

## Hosting and joining

- **Hosting:** PLAY WITH FRIENDS in the grave opens the room (`host.gd`) in that player's game, asks the router for a door (`door.gd`, some seconds, on a thread) and then copies the code (`copy_code` in `arena.gd`).
- **Joining:** the friend copies the message with the code and presses JOIN WITH A COPIED CODE. The friend's game starts again in that room, as the same tower.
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
