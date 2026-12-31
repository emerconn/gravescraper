---
paths:
  - "game/lobby.gd"
  - "game/plot.gd"
  - "game/sitter.gd"
  - "game/pelt.gd"
  - "game/tower_sign.gd"
  - "game/churchyard.gd"
  - "game/epitaph.gd"
  - "game/wakers.gd"
  - "game/clinger.gd"
---

# The lobby: friends gather in the cemetery, ring the bells, and climb together

Once the player plays with friends, the menu's grave ([grave](grave.md)) is one of four graves in a half circle (issue 82, the user: "very cool and unique and fun no other game has done"). The most important thing to keep: alone, nothing is different, and one click still begins the climb.

To try alone: `lobby 3` in the console, in the menu, with three pretended friends.

## Files

| File | What the file does |
|---|---|
| `game/lobby.gd` | The circle, who is there, who is ready, the keys, the start, what goes over the line, pretended friends, being buried. |
| `game/plot.gd` | One grave: the hole, the headstone, the bell with the cord, the lantern, the earth in the grave. |
| `game/sitter.gd` | The body of a player in the grave, and the player's own arms: standing up, throwing, digging, pulling the cord. |
| `game/pelt.gd` | Bones, skulls and clods that fly from grave to grave, the spade, caps that fly off, the crows. |
| `game/tower_sign.gd` | The sign in the middle: which tower comes next. |
| `game/churchyard.gd` | What stands and drifts around the circle: stones, trees, red candles, the fence, the mist. |
| `game/wakers.gd` | The dead who come out of the ground when all bells ring. |
| `game/clinger.gd` | On the ropes: the zombie on the leg of the slowest player, and bones thrown at that zombie. |
| `game/epitaph.gd` | The highest floor, the best shot and the stupidest death of the last climb, for the headstones. |

## What the player does

- **Space** stands up and lies down again. Standing, the mouse turns the head. Lying down, the mouse belongs to the writing on the walls, as always.
- **F, or a click when lying down,** pulls the cord: the bell rings, and that means ready. Pulling again takes the word back.
- **Left click** throws what the right hand holds, **right click** throws a spade full of earth, and every key and click digs a buried player out in eight strokes (`FREE`). Then no earth stays in that grave for `FRESH` seconds, so nobody can keep a friend buried.
- **The leader** ([together](together.md)) presses R for another tower or for the tower of the last climb, or types a number, and holds F to begin without the friends who sleep, also when the leader's own bell rings already. **A leader who sleeps holds up nobody:** a friend whose bell has been ringing for `PATIENCE` seconds holds F as well, and the leader's game begins for everybody (`hurry`).
- **All bells ring for `RINGS` seconds,** then the leader says `go`: the dead wake up, and after `RISEN` seconds the letters fall and the helicopter comes ([arrival](arrival.md), any sooner and nobody saw one hand come out of the ground), or everybody flies up when the helicopter has been there in this sitting.
- **The page FRIENDS** of the menu (`writes_page`, [settings](settings.md)) has the same for the mouse: the code, the tower, the start, who is ready, and the keys.
- **After a climb** the same lobby is there again around the dead player's grave, and one pull each begins the next climb.
- **A friend who comes in the middle of a climb** never sees the lobby (`climb_is_on`).

## How the lobby works

- **Every machine shows the player's own grave in the same place**, right before the tower, and the friends' graves around that grave (`placed`). What goes over the line is seen from the sender's own grave. So nobody knows, and nobody needs to know, where a grave lies on another machine. What is the same for everybody (crows, the sign) is placed with `common`.
- **A half circle, not a row:** in a row the friend in the middle hid the others, and nobody saw a face.
- **How a player looks is `BLOCK` bytes in every message** (`block`, `read`), between the drones and the zombies of `looks` in `coop.gd`: ready, act, eyes, earth, last climb, tower. A lost message does no harm, and a late friend needs nothing extra. Once-only things (`toss`, `load`, `struck`, `crow`, `go`) go with `tells`.
- **The body is moved from numbers on every machine** (`sitter.gd`), not copied piece by piece as in `mate.gd`. So a slow line never makes a friend jump, and pretended friends need only the numbers.
- **Who was hit** says the machine of the player who threw. **How much earth lies in a grave** says the machine of the player in that grave.
- **The game isn't stopped in the lobby** (`gathers` in `arena.gd`), so rain, city and dirt move, and `_physics_process` in `arena.gd` begins no wave. So everything that runs in the game now also runs for minutes at floor 0: the mason looked for the other way up from there, divided by zero, and ended every app on Windows and Linux (2026-12-29).
- **The fence, the tree and the hearse** ([debt](debt.md)) stand where the friends' graves are, so `shows_circle` swaps the scenery when the player's head comes over the edge.
- **Who stands sees no writing** (`stood`): the menu's letters stood under the player's hands and behind the keys, and earth that falls into the grave begins under the player's eyes (`crumble` in `grave.gd`), or black squares hung before the sky.
- **The cord of the player's own bell hangs straight down** (`hangs` in `plot.gd`): the bell is too far away for the hand, so the handle comes to the hand for the pull and swings back. Before, the handle always was where the hand would pull, and floated over the bell when the player lay in the grave (the user, 2026-12-30: "looks like floating in the middle of the air").
- **The bells in the row over the keys** (`paint_bells`) are the players in the players' colours: a bell that rings is gold and swings. So everybody sees who is missing.
- **The mist** (`churchyard.gd`) has the shader of `mist.gd`, only shows while the player stands, and gives way around players, the dead, graves that break open and the helicopter.
- **A buried friend** is a hill with a cap on top and one waving hand. The blocks of the hill are 1.4 m tall: with lower blocks the hill hung in the air, and the friend's legs showed below. The waving arm turns where the arm leaves the hill (`hole` in `sitter.gd`), and the fist has to point up, or the fist hangs beside the wrist.
- **The ground breaks open only when the player sees the ground** (`breaks_open`), so a friend who joins while the player lies there makes the same entrance a moment later.
- **Another tower in the menu** builds the game anew for everybody (`goes_to` in `coop.gd`), and `keeps` and `recalls` put the player back as the player stood.
- **Friends are bigger than in the fight** (`BIG`) and the friends' graves are narrower than the player's own (`NARROW`), or nobody could see what a friend does. The eyes stay in the right place, because a throw has to hit on both machines.
- **How the player stood is kept only for another tower in the menu** (`keeps`), never for the climb: a player who died soon stood in the grave at once and never saw the headstone.
- **A lobby belongs to one opening of the grave:** `open` in `grave.gd` ends the lobby, and the next frame begins another. The old lobby stayed after a climb, still awake, and no bell worked.
- **The code on the player's headstone** shows only both ends (`room_says`): the whole code would tell everybody who sees the screen where the host lives.
- **Friends' numbers for the headstones** are three numbers and never text, so nobody can write on a stone.

## Testing

- **Suites:** `gathers` (ready, start, die, start again), `parts` (throwing, burying, leaving, coming late), `deserted` (the host leaves), `picks` (another tower, on a bad line), `restless` (four friends on a bad line do everything at the same moment, and the host leaves while the dead wake up; `ROUNDS=5` for more climbs), `latecomer` (a friend comes while the helicopter flies, goes and comes again), and `test/friends.mjs` goes through the lobby with real apps ([host](host.md)).
- **Pictures:** `lobby 3` in a scene for `film.mjs`, and `Lobby.seat` for the eyes of another player. Set `wave = 0` first, because the first floor may have begun, and give every wait an end.

The four bells keep separate pitches. Only the mass ringing at wake-up drops 13 dB. The grave plays straight to Master like the menu, with at most 3 dB of extra gain close to the ear. The ankle grab and blows on the rope use the game mixer. `bell_pull,grave_play` in the sound check cover the cemetery.
