---
paths:
  - "game/bets.gd"
  - "test/test_bets.gd"
---

# Bets: a gravestone by the stairs wagers the player's money against one coffin more

Issue 84, idea 12, picked by the user on 2026-12-30: "no reloading, only the left hand, done in 90 seconds, nobody hits you. Win, and take a coffin more. Lose, and the stone keeps a part of the money." To try: `bet dry` in the console, or `floor 2;clear;wait 4;go bet`.

## Files

| File | What the file does |
|---|---|
| `game/bets.gd` | `arena.bets`: which bet the stone offers, the handshake, how the bet stands, the sign on the display, and what happens when the bet is won or lost. The stand is the kind `bet` in `shop.gd`. |

## The rules here

- **Every player bets alone**, because money, coffins and hands are every player's own: a friend's mistake never costs the player anything. Only the player's own kills count (`quiet`). Friends see the stone and the hand that come out of the floor (message `bet`).
- **The bet is about the next floor.** On that floor the player gets `BREATH` seconds to load the gun before the bet counts.
- **Two sorts:** with `many` the bet is won as soon as so many are done, and lost when the floor ends before. Without `many` the bet is won when the floor is cleared and nothing has broken the bet. `settles` decides that, called by `open_market` in `yard.gd`.
- **Only what the player can win** (`possible`): no bet about bullets with a scythe, nobody to throw off the tower on a floor inside, ONE GUN only with two guns, and NO RELOADING asks for no more enemies than the loaded rounds can kill (`kills_loaded`).
- **The dead arm turns where the arm leaves the earth** (`Arm`, `sunk`), which is where the node stands. The shoulder used to be the pivot, and during the handshake the arm slid 67 cm through the floor.
- **The stake** is a third of the player's money, never less than a bandage costs, or the player would bet the last ten dollars for a coffin.
- **A finger slips:** running and aiming are allowed for `SLIP` seconds, standing still for `REST`. The stone on the display cracks meanwhile (`risk`).
- **An empty gun isn't loaded alone** while NO RELOADING runs (`is_dry`, asked in `shots.gd`), or the game would lose the bet for the player.
- **Nobody loses to the game:** a floor that goes by without being cleared (the player fell, the way down) gives the money back.
- **No stone** before a boss or the first crane floor (`one_way`), before a floor the player has been on, nor under a slab.

## A new bet

- A line in `ALL`, in `possible` and `needs`, and what breaks the bet in `breaks` or what counts in `died`, `did`. Then a line in the suite `bets`.

`--fight=wager,wager_loss,wager_win,wager_clock` checks three shakes as the hands meet, the stone cracking on the display at each quarter of risk, and the loss and win. The sound of money landing in the hand belongs to the player. A friend hears the catch from the stone.
