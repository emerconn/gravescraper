---
paths:
  - "game/haunt.gd"
  - "game/stone_hand.gd"
  - "game/phone.gd"
  - "game/qr.gd"
  - "game/tower.html"
  - "test/test_tower.gd"
---

# A friend with a phone is the tower

- **A friend is the tower** (`haunt.gd`; `arena.haunt`, null until the player invites a friend; `haunt door`, `haunt slap` and so on in the console does what a phone would, `haunt invite` opens the line): INVITE THE TOWER in the player's grave bends the headstone down to the player with a code cut into the stone, and the friend who scans the code gets `game/tower.html`: the player's floor from above, the player as a heart, and one finger. The tower works alone and with friends, because the tower's line has nothing to do with `coop.gd`: only the game that invited the tower has a line, decides everything (`ask`) and tells friends (`"haunt"`), and every machine shows the deeds separately (`begin`, then `do_` and the deed's name). There's one tower for each game: a friend's code that nobody used goes when a tower comes, and of two towers the lower number stays (`hear`). Rules to keep:
  - A phone only says what a finger did, never what the touch does, and everything the phone says is checked. The game says back what really began and where the deed ends (`BEGAN`, `ENDS`), and only then does the page draw the deed.
  - Whatever the tower starts warns the player for about a second (`WARNS`), where the player can see and hear the warning, and has an answer. Most deeds are done by a hand of stone, and shooting the hand is always an answer: the hand lets go, and the phone goes black (`struck`). The first few times a paper tag says what to do (`lesson`, `prompt`). Never put the player's eyes inside a hand: the hand comes up in front of the player, on both sides of a door, and the player is thrown out from under the hand.
  - A deed costs blood (`COSTS`), which fills slowly over time. Fright pays more: `watch_you` sees whether the player turns round to a noise, runs or shoots at nothing. Noises are free, but each noise is weaker than the noise before, and after `LISTENS` noises the player doesn't listen for a while. The tower may laugh once for each time the tower bit or frightened the player.
  - Nothing the tower does takes the last of the player's health (`hurt_you`), pays the player for the tower's own dead (`unpaid`), or makes a floor longer (`wakes` takes from the zombies who were coming, only `spare` more, and on a full floor the tower `fetches` a zombie the player can't see).
  - `touches` is what's going on, all touches end with the floor, and `end` has to put back what the touch changed: `dragged` in `player.gd`, `dim` in `city.gd`, doors, and only the lamps the tower held (`touched`, `gripped`), because the power may be out for another reason.
  - The phone is never idle. While the player shops the phone sees the floor that hangs over the player (`view`), walks about on that floor over the player's head, and sets one `trap` there. When the player has died the phone is shown how, and told to hand the phone on. A line that breaks has `GRACE` seconds.
  - Out in the open there's nothing to come out of, so there the hand is a giant's hand with an arm that comes over the edge (`stretch` in `stone_hand.gd`), for the strings and for `slap`. On a floor that hangs from a crane the tower isn't there at all: `ask` turns `rise` and `slap` into `claw`, and `grow` makes every hand a hand of steel, on a chain out of the dark above. The claw lifts the player up by the collar until the player tears loose (C), and a friend sees the claw on the player (`has_there`).
  - A new deed for the tower is a line in `COSTS`, `WARNS` and `DEEDS` (also in the page, in the same order), a branch in `ask` and `begin`, a `do_` function, a gesture on the page, and a test in `tower`. A finger takes what's nearest: a tap is for lamps and doors, whatever zombie stands in front, and holding still is for a zombie. The page writes with a copy of the cuts in `letters.gd`, draws the page's heart with the cuts of `chest.gd`, and has separate sounds, which are placeholders. The page must look scratched into a tomb, never like an app.

- **The way to the phone** (`phone.gd`, since 2026-12-27 without any server on the internet, the user): the game of the player who invites the tower is the server. The code on the stone is `http://<address at home>:<port>/#<code>`, 33 to 40 letters, so the square stays small. The game hands out the page on any free port and takes the phone's WebSocket on the same port. So the phone has to be in the player's Wi-Fi: the stone says so, a computer in no network says NO NETWORK HERE instead of cutting a code nobody can use, and a page that gets no answer says why (`TROUBLES`).
  - Every device at home may knock, so the page says nothing about the game, and only the right code gets the line. One phone at a time: `me`, which the page makes up once, gives a phone whose line broke the same place back, another phone hears `taken`, a wrong code `nobody`. A phone that is silent for `ASLEEP` seconds loses the place to the next phone. INVITE again after throwing the tower out makes a new code and a new port.
  - **Never give a stranger's line to `WebSocketPeer`** (`accept_stream`): in Godot 4.8 the request `GET /` without `HTTP/1.1` behind the address crashes the whole game, and every other broken request prints an error (tried 2026-12-27). So `phone.gd` reads requests and frames alone, some forty lines, never waits for a caller, and lets only `CALLERS` in at once. The suite `tower` sends all that.
  - The page comes without https, because no phone trusts a computer at home. So `navigator.wakeLock` isn't there. Chrome leaves the screen on while a film from a live source plays, and so an unseen film of the page plays (`stay_awake`). Safari wants a film with sound, so an iPhone goes dark when no finger has touched the screen for as long as the phone's settings say, and the line comes back when the phone wakes. None of that has been tried on a real phone yet. Never use anything in the page that needs https: `crypto.subtle`, the clipboard, turning and tilting the phone.
  - The page isn't a resource, so `include_filter` in `export_presets.cfg` puts the page into the apps. Without that line the app would hand out nothing. To try an exported app: start the Linux app in Docker with `--headless -- "--cmd=haunt invite"`, which prints the address (with `docker run -t`, or the line stays in a buffer), and fetch the page from another container. Chromium and WebKit of Playwright play the tower there.
  - Windows asks once whether the game may be reached from the network, when the player presses INVITE THE TOWER for the first time, and a Mac asks when the firewall is on. Without a yes no phone gets in.

- `--fight=crane_claw,claw_shot,claw_miss,stone_hand` checks steel on floor 7 against stone on floor 1. Listen for links, jaws opening, the drop and the stop. Only a loaded chain strains. On the phone a swipe starts links and the drop. A floor strike waits for `DONE` 4 on a crane. `SPOILED` cuts the chain sound short, even before the jaws open. The collar and the tear belong to the player caught.

- `--fight=tower_name,tower_voice,tower_steps,tower_above` hears the headstone, earth, five laughs, puppet strings and six false steps. The headstone test cuts a dummy code with no connection or clipboard access. False footsteps approach along the floor. Five heavy steps sound through the slab above the shops.

## Files

| File | What the file does |
|---|---|
| `game/haunt.gd` | A friend is the tower: what a friend with a phone can do to the player's floor, what each deed costs the friend, what the player can do about the deeds, and the picture the friend gets of the floor. |
| `game/stone_hand.gd` | The tower's hand: out of floors, walls and ceilings, with a tag on the wrist. |
| `game/phone.gd` | The line to the tower's phone: hands out the page, lets the phone with the code in, and says what a message is. |
| `game/qr.gd` | Makes the square code on the headstone. |
| `game/tower.html` | The page on the phone of the friend who is the tower: one file, plain JavaScript on a canvas, nothing from the internet. |
