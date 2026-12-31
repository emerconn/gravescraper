---
paths:
  - "game/relay.gd"
  - "meet/worker.js"
  - "test/turn.gd"
  - "test/test_relay.gd"
---

# The relay: the very last way between two strict routers

Two games that both sit behind a strict router find no way from inside ([meeting](meeting.md)). Then a server that both games can reach passes the packets on (issue 85, built on 2026-12-30). The most important thing to keep: all other players never touch the relay, and the user never gets a bill.

## Files

| File | What the file does |
|---|---|
| `game/relay.gd` | The host's side of a relay (TURN, RFC 8656), and the go-between for ENet. |
| `game/meet.gd` | When the host asks for a relay, and how the friend hears of the relay (`Desk`, `Way`). |
| `meet/worker.js` | Hands out the sign-ins, and counts for all rooms (`Purse`). The rest is in [meeting](meeting.md). |
| `test/turn.gd`, `test/test_relay.gd` | A pretended relay, as the RFC says, and the suite `relay` that talks to that relay on one computer. The scenes `relay…` of the suite `routers` go through two strict routers. |

## How the relay works

- **Cloudflare's relay (Realtime TURN) lets plain game data through:** tried on five machines of GitHub with packets like ENet's, locked and up to 1,392 bytes: all of some 4,400 packets arrived each way, with 2 to 6 ms on the way. Cloudflare's pages describe calls and say neither yes nor no to other data.
- **Only the host's game talks to the relay.** The relay gives the host an address, and the friend writes there as if the host were there, so the friend's side needs nothing new. Cloudflare counts only what goes from the relay to the host, which is the small direction.
- **Always the last way** (`HASTE`, `LATE` in `meet.gd`): after 3 seconds when both games know that both routers are strict, and after 7 otherwise. The relay is one more port of the try (`Way`), with the same knocks, so a direct way that opens late still wins, and the host gives the relay back.
- **The go-between** (`joins`, `pumps`): ENet can't talk TURN, so a socket on this computer stands in for each address that the friend writes from. The room pumps before looking for packets and once more after the last word, so the detour costs no picture.
- **A strict router gives the friend another port after a break.** The relay lets in by address and not by port, so the line comes back over the same relay.
- **The sign-in lasts for a quarter of an hour,** and the host asks for the next one in time (`asks_again`). Cloudflare takes a new sign-in for an address that is there already. A relay that doesn't would end the line, and the friend would come in anew after some 12 seconds.
- **When the relay stops in the middle** and forgets everybody, the friend is back after 12 seconds (scene `relay-stops`).
- **What can still fail:** a phone network that shows the relay another address than the server for addresses (STUN) sees. Then the relay lets no packet in, and the friend reads that the routers let nobody through.
- **To try the real relay:** `gh workflow run friends.yml -f relay=true`. On 2026-12-30 all nine pairs of Mac, Windows and Linux played that way. Then the apps on Mac, Windows and Linux take no other way (`--relay=only`). One run takes nine sign-ins and more, a tenth of the purse for the month, so not every day.

## What the relay may cost

- **The purse** (`Purse` in `worker.js`): one place for all rooms counts the sign-ins for the relay of the last 31 days, so that the relay never sends more than `LIMIT` (900 GB, and Cloudflare gives 1,000 a month away). Nobody but Cloudflare knows how much a game has really sent, so each sign-in counts with the most that Cloudflare lets a game send in that time (`WORST`, 100 megabits a second: 11.25 GB). That is enough for 80 sign-ins, some 17 hours of play over the relay a month for all players together. One note is written for each sign-in, against 100,000 free notes a day. Counting in memory alone would forget everything each time the purse sleeps.
- **With the secret `CLOUDFLARE_TURN_ANALYTICS_API_TOKEN`** (an API token that may only read the account's statistics) the purse asks Cloudflare every five minutes how much the relay has really sent, and the limit is hundreds of times wider. Tried only against a pretended Cloudflare. A new secret reaches the Worker with the next upload: `gh workflow run meet.yml`.
- **Who gets a sign-in:** the host of a room, for a guest, after host and guest have tried for `TRIED`, twice for each guest's line, `AT_HOME` at once for each home, and ten hours for each relay (`TURNS`). The guest never sees the sign-in. Without the secrets `CLOUDFLARE_TURN_SERVER_ID` and `CLOUDFLARE_TURN_SERVER_API_TOKEN` the meeting point says that there is no relay, and everything else works as before. The Worker keeps a secret that is once there: to switch the relay off, delete the key in Cloudflare.
- **Never print a sign-in, a key or an address**, not in the logs of the Worker either (`why`).
