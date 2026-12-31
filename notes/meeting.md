---
paths:
  - "game/meet.gd"
  - "game/wire.gd"
  - "meet/*"
  - "test/routers.*"
  - ".github/workflows/meet.yml"
---

# Through two routers: the meeting point, the way from inside, the locked line

Many routers have UPnP turned off, and players shouldn't have to turn UPnP on (the user, #68). So both games open the way from inside: each game sends towards the other, and each router then lets the answers in. For that each game has to know the other's address, and the meeting point passes the addresses on. The game never goes through the meeting point. Only when both routers are strict, a [relay](relay.md) passes the packets on. The room, the code and the second way (UPnP) are in [host](host.md).

## Files

| File | What the file does |
|---|---|
| `game/meet.gd` | Opening a way: the letters to the meeting point (`Post`), one try from one end (`Way`), the friend (`Seeker`) and the host (`Desk`). |
| `game/wire.gd` | The line between two games over UDP: the lock (`Seal`), and one end of a line (`Line`) on top of ENet. |
| `meet/worker.js` | The meeting point, a Worker on Cloudflare's free plan: a room for each code, one line from the host that stays open, and guests who come for some seconds. Hands out sign-ins for the [relay](relay.md). |
| `meet/test.mjs` | The tests, with the real Worker on this computer: `npm ci --prefix meet`, then `node meet/test.mjs`, 10 seconds. With `MEET=wss://…` against the internet. |
| `test/routers.sh`, `test/routers.gd` | The suite `routers`: twenty-seven small internets out of Linux network namespaces, with real routers in between, once with UPnP. |
| `meet/domain.mjs` | Keeps the settings of the domain in line with the secret `DOMAIN_SETTINGS`, after each upload. |
| `.github/workflows/meet.yml` | Tests the Worker and puts the Worker online after every change in `meet/` on `main`, and never from another computer. |

## Opening a way

- **Step 1:** each game asks `stun.cloudflare.com` which address and port the internet sees (`learns`), from the same port that the game will use for the line.
- **Step 2:** the friend writes the addresses (at home, on the internet, IPv6) to the host through the meeting point, and the host writes back (`letter`, `reads`).
- **Step 3:** both games knock at all addresses of the other game at once. A knock says whether the other game's knocks arrive. The friend's game takes the first way that works both ways and says so (`TAKES`) until the host's game says so, too. Without that word each game could take another way, or a lost last knock left the friend knocking for ever.
- **Step 4:** both games close the plain socket and open ENet on the same port. The host's game goes on saying `TAKES` until the friend's game rings (`keeps` in `host.gd`).
- **A strict router gives every target another port**, so the port that STUN saw is worth nothing. A game notices that by asking STUN on two ports (3478 and 53). Then the strict side opens 64 ports and the other side guesses 60 ports with each knock (`MANY`, `GUESSES`): a hit after about a second.
- **Never more ports:** macOS gives an app that a player starts only 256 open files, and with 256 ports the game couldn't open anything else.

## Which routers work (suite `routers`, 2026-12-30)

| Host's router | Friend's router | Comes in |
|---|---|---|
| friendly | friendly | after 1.2 s |
| strict | friendly | after 1.7 to 3.9 s |
| friendly | strict | after 1.6 to 2.7 s |
| strict | strict | over the relay after 4 s. Without a relay **never**, unless both homes have IPv6 (1.3 s) or the host has UPnP or an open port (0.2 s): the friend reads why after 20 s (`SEARCH` in `net.gd`), the host after one try (`LONG`) |
| friendly | touchy | after 2 to 5 s, once after 11 |
| touchy | friendly | after 0.9 s |
| touchy | touchy | over the relay after 8 s, otherwise never |
| strict | touchy | only over the relay, but the other way round the friend gets in: seen once in six runs on GitHub (2026-12-30, Linux strict, Mac touchy) |
| looks friendly, but strict | friendly | after 5.5 to 7.8 s |
| friendly | looks friendly, but strict | after 2.3 to 3.6 s |
| the same router | | at once by the address at home, and after 1 s when the host's firewall keeps strangers out |

- **A touchy router remembers a stranger's packet**, and when the friend's game then writes to that stranger, the router gives the game another port. The host always knocks first, so a host behind such a router was fine, and a friend never got in. Found on GitHub's Macs (2026-12-30), which are behind such a router in about every second run, and rebuilt with a Linux router that takes strangers' packets (`INPUT ACCEPT`).
- **No knock for `SILENCE`, and the game treats one router as strict** (`knocks`): first the friend's router, after `SWAPS` the host's. So STUN's word that a router is friendly counts only for a second. A slow computer makes up for the time between two pictures with more guesses (`BEHIND`, scene `slow-host`): at four pictures a second one friend in four never got in.
- **Guessing on both sides doesn't help two strict routers** (mostly phone networks and offices): both ports have to be right at once, one chance in 4 billion for each pair of packets, so even 20,000 packets from each side bring in one pair in ten (worked out, 2026-12-29). Only the relay helps.

## When the line breaks in the middle of the game (suite `routers`, 2026-12-29)

- **2 seconds without Wi-Fi, or a host whose computer sleeps for 8:** the line holds.
- **20 seconds without Wi-Fi:** the friend is back a second after the Wi-Fi. For that the friend's game waits `PATIENCE` (`net.gd`), and the host keeps the friend's own way open for `SHUTS` (`host.gd`).
- **The host's home gets another address:** the friend is back after 12 seconds. The host's line to the meeting point is dead then, too, and the game would notice only after a minute. So the host rings there again (`renews`) as soon as a friend falls silent, and after a sleep.
- **300 ms there and back and 6% loss:** the friend is in after 4 seconds, and whole floors arrive complete.

## The line (`wire.gd`)

- **Every line has a separate stamp** (`marks`), made from the random beginning of the friend's first message, and the room takes each first message only once (`greet`). Before, a stranger without the code who had recorded a friend's packets sent the packets again, threw the friend out and sat in the friend's place (2026-12-29). Letters and knocks have separate stamps.
- **ENet, and a lock of our own:** AES and HMAC with a key out of the code's secret, 8 µs a message. ENet's DTLS needs certificates, and nobody could check the certificates.
- **`Seal` and the first message of a line may never change**, or two versions can't tell each other any more that the versions are different.
- **What happened is sent again until the message arrives, how things look isn't** (`say`): the next look is on the way already.
- **No word to a peer before the line is open** (`opens`): a `throttle_configure` before ENet is through with the greeting ends the line at once (2026-12-28).
- **Look a name up before `WebSocketPeer` does** (`looks_up`): a lookup that still waits when the game ends crashes the engine, and a freed `WebSocketPeer` leaves the lookup waiting. Without a name server the game crashed when the player quit (2026-12-29).
- **`set_timeout` with a day** in `opens`: ENet would end a line alone after a sleep of the computer.
- **A taken port prints an `ERROR` in ENet**, so `door` tries the port with a plain socket first.
- **Inner classes can't reach the static functions of the script around the classes** (Godot 4.8), so `at`, `stun`, `reads` and `serves` are in the classes.

## The meeting point

- **Free plan only** (the user pays nothing): rooms are Durable Objects of the SQLite class that store nothing, and lines that sleep (`acceptWebSocket`). A host's open line costs nothing while nobody writes. Never add alarms or `setInterval`, and no storage but the one note of the purse.
- **The meeting point can't read a letter.** Cloudflare logs each request with the address that a game came from (`observability` in `wrangler.jsonc`; the user switched the logs and Issues, Cloudflare's list of errors, on, 2026-12-29; an error that the Worker catches is only in that list after `console.error`), so a privacy text has to say so before the game goes on sale. Change that setting in the file, never only in the dashboard: the next deployment takes the file. What the games write is sealed with the code, and the name of a room is a hash of the code, so the meeting point never learns the code.
- **What an evening costs:** one request when the host asks friends in, one for each friend who comes in by a way from inside, one after each long break: under 20 of the 100,000 a day. When the 100,000 are used up (a stranger can do that on purpose, because Cloudflare counts refused requests, too), the meeting point says 429 until midnight UTC, and friends come in only by UPnP, an open port or at home.
- **Limits:** 30 lines a minute from one home (`ratelimits`, `home`: with IPv6 a home has more addresses than anybody can count), 60 letters a minute on one line, 1,024 bytes in a letter, 8 guests at a time in one room. Then the line ends with a number that says why (`NONSENSE` and the others in `worker.js`).
- **The address is `gravescraper.emerconn.com`** (the user's own domain, 2026-12-29), so that the meeting point can move without breaking games that are already sold. The domain has to stay for as long as anybody plays. The address on `workers.dev` is off.
- **What is set for the domain is not in this repo on purpose** (the user, 2026-12-29: strangers read along, in the notes, the commits and the logs). The secret `DOMAIN_SETTINGS` has the settings, `domain.mjs` applies the settings, and to change a setting change the secret and run `meet.yml`. When the meeting point answers in an unexpected way and the Worker looks fine, the reason is the domain: ask the user before testing anything, and never write the answer down here.
- **One other Worker lives in the same account:** never touch that Worker, and never run `wrangler` with the key anywhere but in the workflow.
- **A line closed from another request still says that the line is open** on Cloudflare, though not in `wrangler dev`: letters went to the old host. So the room marks such a line (`gone`, `ends` in `worker.js`), and never asks only for `readyState` (2026-12-28).
- **Hello and goodbye** (the user wants clean charts, 2026-12-29; measured with `wrangler tail`): Cloudflare counts a line as an error when the game never wrote on the line, hangs up without waiting for the goodbye, or when the Worker hangs up first (the engine then drops the line at once). A friend without a host therefore only hears `NOBODY`, and the friend's game hangs up. So each game writes two zeros at once (`greets`), which the Worker throws away, and `close` keeps the line in `leaving` until the goodbye is there (`is_gone`), also when the player quits. What stays an error: a game that crashes or loses the internet.
- **Every upload ends all open lines**, so hosts must come back alone.
- **A line on which nobody has written yet hears of the end only much later** (`wrangler dev` 4.173.1, 2026-12-28). A game writes at once, so only a test can notice.
- **Nothing but functions and classes may be exported from `worker.js`**, or the Worker doesn't start.
