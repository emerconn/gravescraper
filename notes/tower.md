---
paths:
  - "game/haunt.gd"
  - "game/stone_hand.gd"
  - "game/phone.gd"
  - "game/qr.gd"
  - "web/tower.html"
  - "web/tower.js"
  - "test/test_tower.gd"
  - "test/tower.mjs"
---

# Somebody with a phone is the tower

- **Somebody is the tower** (`haunt.gd`; `arena.haunt`, null until you invite one; `haunt door`, `haunt slap` and so on in the console does what a phone would, `haunt invite` opens the line): INVITE THE TOWER in your grave bends the headstone down to you with a code cut into it, and whoever scans it gets `web/tower.html`: your floor from above, you as your heart, and one finger. It works alone and with friends, because its line has nothing to do with `coop.gd`: only the game that invited it has one, decides everything (`ask`) and tells friends (`"haunt"`), and every machine shows it by itself (`begin`, then `do_` and its name). There's one for each game: a friend's code that nobody used goes when somebody comes, and of two the lower number stays (`hear`). Rules to keep:
  - A phone only says what a finger did, never what that does, and everything it says is checked. The game says back what really began and where it ends (`BEGAN`, `ENDS`), and only then does the page draw it.
  - Whatever it starts warns you for about a second (`WARNS`), where you can see and hear it, and has an answer. Most of it is done by a hand of stone, and shooting that is always one: it lets go, and the phone goes black (`struck`). The first few times a paper tag says what to do (`lesson`, `prompt`). Never put your eyes inside a hand: it comes up in front of you, on both sides of a door, and you're thrown out from under it.
  - It costs blood (`COSTS`), which fills slowly by itself. Fright pays more: `watch_you` sees whether you turn round to a noise, run or shoot at nothing. Noises are free, but each is weaker than the one before, and after `LISTENS` of them you don't listen for a while. It may laugh once for each time it bit or frightened you.
  - Nothing it does takes the last of your health (`hurt_you`), pays you for its own dead (`unpaid`), or makes a floor longer (`wakes` takes from those who were coming, only `spare` more, and on a full floor it `fetches` one you can't see).
  - `touches` is what's going on, all of it ends with the floor, and `end` has to put back what it changed: `dragged` in `player.gd`, `dim` in `city.gd`, doors, and only the lamps it held itself (`touched`, `gripped`), because the power may be out for another reason.
  - The phone is never idle. While you shop it sees the floor that hangs over you (`view`), walks about on it over your head, and sets one `trap` there. When you've died it's shown how, and told to hand the phone on. A line that breaks has `GRACE` seconds.
  - Out in the open there's nothing to come out of, so there it's a giant's hand with an arm that comes over the edge (`stretch` in `stone_hand.gd`), for the strings and for `slap`. On a floor that hangs from a crane the tower isn't there at all: `ask` turns `rise` and `slap` into `claw`, and `grow` makes every hand one of steel, on a chain out of the dark above. It has you off your feet by the collar until you tear loose (C), and a friend sees it on you (`has_there`).
  - Something new for it is a line in `COSTS`, `WARNS` and `DEEDS` (also in the page, in the same order), a branch in `ask` and `begin`, a `do_` function, a gesture on the page, and a test in `tower`. A finger takes what's nearest: a tap is for lamps and doors, whoever stands in front of them, and holding still is for one of the dead. The page writes with a copy of the cuts in `letters.gd`, draws its heart with those of `chest.gd`, and has sounds of its own, which are placeholders. It must look scratched into a tomb, never like an app. Look at it with `./build.sh && node test/tower.mjs 3` (which floor), from both sides.

## Files

| File | What it does |
|---|---|
| `game/haunt.gd` | Somebody is the tower: what a friend with a phone can do to your floor, what it costs them, what you can do about it, and the picture they get of it. |
| `game/stone_hand.gd` | The hand of whoever is the tower: out of floors, walls and ceilings, with a tag on its wrist. |
| `game/phone.gd` | The line to that phone: the code, the secret it comes from, and what a message is. |
| `game/qr.gd` | Makes the square code on the headstone. |
| `test/tower.mjs` | The game in one browser and the tower's page in another, at the size of a phone, which reads the code off a picture of your headstone. Both photographed: `reference/tower.png`. |
| `web/tower.html` | What whoever is the tower holds in their hand: one file, plain JavaScript on a canvas. |
| `web/tower.js` | The room for a game and that phone. |
