---
paths:
  - "meet/*"
  - ".github/workflows/meet.yml"
---

# The meeting point: how two games behind two routers find each other

Many routers have UPnP turned off, and players shouldn't have to turn UPnP on (the user, #68). So both games open the way from inside: each game sends towards the other, and each router then lets the answers in. For that each game has to know the other's address, and the meeting point passes the addresses on. The game never goes through the meeting point. The room, the code and the second way (UPnP) are in [host](host.md).

## Files

| File | What the file does |
|---|---|
| `meet/worker.js` | The meeting point, a Worker on Cloudflare's free plan: a room for each code, one line from the host that stays open, and guests who come for some seconds. |
| `meet/test.mjs` | The tests, with the real Worker on this computer: `npm ci --prefix meet`, then `node meet/test.mjs`, 10 seconds. With `MEET=wss://…` against the internet. |
| `.github/workflows/meet.yml` | Tests the Worker and puts the Worker online after every change in `meet/` on `main`, and never from another computer. |

## The meeting point

- **Free plan only** (the user pays nothing): a Durable Object of the SQLite class that stores nothing, and lines that sleep (`acceptWebSocket`). A host's open line costs nothing while nobody writes. Never add storage, alarms or `setInterval`.
- **The meeting point can't read a letter and logs nothing** (`observability` is off). What the games write is sealed with the code, and the name of a room is a hash of the code, so the meeting point never learns the code.
- **Limits:** 30 lines a minute from one address (`ratelimits`), 60 letters a minute on one line, 1,024 bytes in a letter, 8 guests at a time in one room. Then the line ends with a number that says why (`NOBODY` and the others in `worker.js`).
- **One other Worker lives in the same account:** never touch that Worker, and never run `wrangler` with the key anywhere but in the workflow.
- **A line closed from another request still says that the line is open** on Cloudflare, though not in `wrangler dev`: letters went to the old host. So the room marks such a line (`gone`, `ends` in `worker.js`), and never asks only for `readyState` (2026-12-28).
- **Every upload ends all open lines**, so hosts must come back alone.
- **A line on which nobody has written yet hears of the end only much later** (`wrangler dev` 4.173.1, 2026-12-28). A game writes at once, so only a test can notice.
- **Nothing but functions and classes may be exported from `worker.js`**, or the Worker doesn't start.
