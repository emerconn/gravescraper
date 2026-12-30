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

**Out of the menu for now** (the user, 2026-12-30: the entry confuses players who only want to climb with friends, and nobody has tried the phone yet). `INVITES_TOWER` in `grave.gd` brings INVITE THE TOWER back; until then `haunt invite` in the console opens the line, and the grave has the code.

INVITE THE TOWER in the player's grave bends the headstone down to the player with a code cut into the stone. The friend who scans the code gets `game/tower.html`: the player's floor from above, the player as a heart, and one finger. `arena.haunt` is null until the player invites a friend. The most important thing to keep: every attack warns the player, and has an answer.

## Files

| File | What the file does |
|---|---|
| `game/haunt.gd` | A friend is the tower: what a friend with a phone can do to the player's floor, what each deed costs the friend, what the player can do about the deeds, and the picture the friend gets of the floor. |
| `game/stone_hand.gd` | The tower's hand: out of floors, walls and ceilings, with a tag on the wrist. |
| `game/phone.gd` | The line to the tower's phone: hands out the page, lets the phone with the code in, and says what a message is. |
| `game/qr.gd` | Makes the square code on the headstone. |
| `game/tower.html` | The page on the phone of the friend who is the tower: one file, plain JavaScript on a canvas, nothing from the internet. |
| `test/test_tower.gd` | The suite `tower`: the line, the page, broken requests, and every deed. |

## Trying the tower out

- **In the console:** `haunt door`, `haunt slap` and so on do what a phone would, for free and near the player (`try_out`). `haunt invite` opens the line, `haunt off` throws the tower out.
- **In an exported app:** start the Linux app in Docker with `--headless -- "--cmd=haunt invite"`, which prints the address (with `docker run -t`, or the line stays in a buffer), and fetch the page from another container. Chromium and WebKit of Playwright play the tower there.

## The rules here

- **A phone only says what a finger did**, never what the touch does, and everything the phone says is checked (`asks`, `ask`). The game says back what really began and where the deed ends (`BEGAN`, `ENDS`), and only then does the page draw the deed.
- **Every deed warns the player** for about a second (`WARNS`), where the player can see and hear the warning, and has an answer. Most deeds are done by a hand of stone, and shooting the hand is always an answer: the hand lets go, and the phone goes black (`struck`, `BLIND`).
- **Never put the player's eyes inside a hand:** the hand comes up in front of the player, on both sides of a door, and the player is thrown out from under the hand.
- **Nothing takes the last of the player's health** (`hurt_you`), pays the player for the tower's own dead (`unpaid`), or makes a floor longer: `wakes` takes from the zombies who were coming, only `spare` more, and on a full floor the tower `fetches` a zombie the player can't see.
- **What a touch changes, the touch puts back** (`touches`, `end`): `dragged` in `player.gd`, `dim` in `city.gd`, doors, and only the lamps the tower held (`touched`, `gripped`), because the power may be out for another reason. All touches end with the floor.
- **The phone is never idle.** While the player shops the phone sees the floor that hangs over the player (`view`), walks about on that floor over the player's head, and sets one `trap` there. When the player has died the phone is shown how, and told to hand the phone on. A line that breaks has `GRACE` seconds.

## What a deed costs, and what pays

- **Blood** (`COSTS`) fills slowly over time, and faster when a player is hurt.
- **Fright pays more:** `watch_you` sees whether the player turns round to a noise, runs or shoots at nothing, and `frightened` gives the tower blood.
- **Noises are free**, but each noise is weaker than the noise before, and after `LISTENS` noises the player doesn't listen for a while.
- **The tower may laugh once** for each time the tower bit or frightened the player (`jokes`).
- **The first few times a paper tag says what to do** (`lesson`, `prompt`).

## The hand

- **Out in the open** there's nothing to come out of, so there the hand is a giant's hand with an arm that comes over the edge (`stretch` in `stone_hand.gd`), for the strings and for `slap`.
- **On a floor that hangs from a crane** the tower isn't there at all: `ask` turns `rise` and `slap` into `claw`, and `grow` makes every hand a hand of steel, on a chain out of the dark above.
- **The claw** lifts the player up by the collar until the player tears loose (C). A friend sees the claw on the player (`has_there`).

## A new kind of enemy

- `KINDS` in `haunt.gd` and in `tower.html` are the same list, and a kind the list lacks is drawn as a walker. The suite `tower` compares the lists. The list is full with sixteen: the next kind needs a fifth bit. The heap is drawn as a chain that follows the front (`the_back`).

## A new deed

- **In `haunt.gd`:** a line in `COSTS`, `WARNS` and `DEEDS`, in `HURTS` if the deed hurts, a branch in `ask` and in `begin`, a `do_` function, and a test in `tower`. A deed that is drawn from one place to another needs a word in the `starts` check of `hear`.
- **On the page:** `DEEDS` in the same order as in `haunt.gd`, the price of the gesture in `COSTS`, a gesture and a picture.
- **A finger takes what's nearest:** a tap is for lamps and doors, whatever zombie stands in front, and holding still is for a zombie.
- **The page must look scratched into a tomb, never like an app.** The page writes with a copy of the cuts in `letters.gd`, draws the page's heart with the cuts of `chest.gd`, and has separate sounds, which are placeholders.

## With friends

- **The tower works alone and with friends**, because the tower's line has nothing to do with `coop.gd`: only the game that invited the tower has a line, decides everything (`ask`) and tells friends (`"haunt"`). Every machine shows the deeds separately (`begin`, then `do_` and the deed's name).
- **One tower for each room:** a friend's code that nobody used goes when a tower comes, and of two towers the tower of the player with the lower number stays (`hear`).

## The way to the phone

- **The game of the player who invites the tower is the server** (`phone.gd`; the user, 2026-12-27: no server on the internet). The code on the stone is `http://<address at home>:<port>/#<code>`, 33 to 40 letters, so the square stays small. The game hands out the page on any free port and takes the phone's WebSocket on the same port.
- **The phone has to be in the player's Wi-Fi.** The stone says so, a computer in no network says NO NETWORK HERE instead of cutting a code nobody can use, and a page that gets no answer says why (`TROUBLES` in `tower.html`).
- **Every device at home may knock**, so the page says nothing about the game, and only the right code gets the line.
- **One phone at a time** (`answer`): `me`, which the page makes up once, gives a phone whose line broke the same place back, another phone hears `taken`, a wrong code `nobody`. A phone that is silent for `ASLEEP` seconds loses the place to the next phone.
- **INVITE again after throwing the tower out** makes a new code and a new port.
- **Never give a stranger's line to `WebSocketPeer`** (`accept_stream`): in Godot 4.8 the request `GET /` without `HTTP/1.1` behind the address crashes the whole game, and every other broken request prints an error (tried 2026-12-27). So `phone.gd` reads requests and frames alone, never waits for a caller, and lets only `CALLERS` in at once. The suite `tower` sends all that.
- **The page comes without https**, because no phone trusts a computer at home. Never use anything in the page that needs https: `navigator.wakeLock`, `crypto.subtle`, the clipboard, turning and tilting the phone.
- **Keeping the screen on** (`stay_awake`): Chrome leaves the screen on while a film from a live source plays, so an unseen film of the page plays. Safari wants a film with sound, so an iPhone goes dark when no finger has touched the screen for as long as the phone's settings say, and the line comes back when the phone wakes. None of that has been tried on a real phone yet.
- **The page isn't a resource**, so `include_filter` in `export_presets.cfg` puts the page into the apps. Without that line the app would hand out nothing.
- **A yes from the player:** Windows asks once whether the game may be reached from the network, when the player presses INVITE THE TOWER for the first time, and a Mac asks when the firewall is on. Without a yes no phone gets in.

## Sound

- **Claw and stone** (`--fight=crane_claw,claw_shot,claw_miss,stone_hand`) checks steel on floor 7 against stone on floor 1. Listen for links, jaws opening, the drop and the stop. Only a loaded chain strains. The collar and the tear belong to the player caught.
- **On the phone** a swipe starts links and the drop. A floor strike waits for `DONE` 4 on a crane. `SPOILED` cuts the chain sound short, even before the jaws open.
- **Voice and steps** (`--fight=tower_name,tower_voice,tower_steps,tower_above`) hears the headstone, earth, five laughs, puppet strings and six false steps. The headstone test cuts a dummy code with no connection or clipboard access. False footsteps approach along the floor. Five heavy steps sound through the slab above the shops.
