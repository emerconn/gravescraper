---
paths:
  - "game/boss.gd"
  - "game/ram.gd"
  - "game/hurler.gd"
  - "game/climber.gd"
  - "game/wheel.gd"
  - "game/giants.gd"
  - "game/wreck.gd"
---

# The four bosses

- **Bosses** (issue #4 has the user's ideas and what every boss needs) have `chief`, one of `boss.gd`, for what they share. `who` says who comes: the ram on floor 5, and from 10 on the tower seed decides, with nobody twice until all have been. `health` goes by the floor, not by who it is. No hit goes further than the end of a phase, so `changes` always shows, and what hurts them faster than `THICK` counts for less, or a gun Pack-a-Punched twice would be done in seconds. `open` is how much more they feel while they're dazed. Only a KABOOM (`sure`) and the console (`FINAL`) get past all that. An attack needs a warning you can see, and an answer: a step aside, a jump, a wall, a dodge. So a jump (`lands_near`) and a thrown piece of the roof (`boulder`) go over walls and never through one, and right behind a wall you're safe from both. Whoever hasn't seen you for `LOST` seconds goes under and comes up near you, bosses too: the ram and the hurler get you anywhere within 20 seconds, mostly within 5 (`gets_you` in the tests, 5,000 times).
- **What a boss does to everybody** goes through `does(what, at, way, much)`, which runs `deed` on each machine, with `quiet` on: what you see of it, what it does to `arena.player`, and to the zombies that are `mine`. So nothing in a `deed` may hurt the boss, pay anybody or tell the others. What only the one who moves it knows (which attack, how far along) stays in `act` and `t`. What everybody has to see of its phases belongs in `changes`, which each machine works out from its health.
- **Dying takes a boss a while** (`ending` in `ram.gd`): it's in the group `bowing`, everybody has been told and paid already, and the next floor waits until it's done.
- **The ram** (`ram.gd`): everything it does is a function called from `temper`, and how it looks meanwhile is `bearing` (hips and chest) and `uses_arm`. Its gravestone is a body part (`STONE`) that chips. Its bell hides its head until the first change, and its heart (`bare_heart`) lies bare after the second.
- **The hurler** (`hurler.gd`): throwing is its `errand`, with `charge` for the next round, and the rest are acts like the ram's, with `idle` for the next one. `reach` and `lower_of` work for its second pair of arms as well, and those only show in a friend's game as `move_spare`, `spread_spare` say. Whoever has you on a rope first asks `holds.take`, and then sets `dragged` in `player.gd`. `holds.end` puts that back to zero.
- **The Climber** (`climber.gd`) is too big for `enemy.gd` (`giant`), and uses little of it but health, wounds and being found. `place` puts all 34 parts where they belong from a handful of things: where its chest and its head are, and for each hand where it is, how it's turned and how far its fingers are bent. Those have springs, so give it somewhere to go (`move_hand`, `trunk_to`, `head_to`) and never set where it is. That's also all friends are told (`tell_pose`). Its parts are made in small units and drawn `SCALE` times as big, so `gore.gd` works on them as on anyone. `position` is only the part that's nearest to you, for whatever aims at a `position`; `nearest_to` answers for blasts and blades. `perches` are the places on the edge it can hang from. What a hand takes adds up in `worn` until it lets go (`HOLDS`), and `fell_in` is the phase in which it began to fall, so a fall costs a third once and not twice.
- **The wheel** (`wheel.gd`) works like the climber: `place` puts the ring, its eye, 24 heads and 92 arms (two multimeshes) where they belong from where its middle is, how it's turned, how far it has rolled and how far it is from ring (`form` 0) to snake (1). As a snake its people follow `trail`, which each machine draws for itself. What a shot at a wing meets is a piece without a mesh. `steer` changes `way`, so what it's going to do is kept somewhere else (`lane`). Whatever it's about to do, the floor gets dark there first (`darken`), as under the climber's hand and a boulder: keep to that.
- **Holes** (`Wreck.hole`) are real: the cell is gone from `map`, the grid and the floor, and there's a fence around it. `can_tear` keeps them away from people, shops, graves, the stairs and each other, so nobody is ever cut off.
- **Every fifth floor** (`BOSS_EVERY`) has a boss, and Pack-a-Punch is on the one before it (`has_press`), out there only while you fight: when everybody's dead it goes (`close_down`), and you get what was in it (the user). Ask `e.boss`, never `kind == "boss"`, for anything all of them share. Guns can be Pack-a-Punched twice (`MAX_LEVEL`). The machine keeps your gun for 5 seconds (`hand_over`, `take_back`): it stays in `guns`, marked `away`, so anything new that uses `weapon()` must cope with an empty hand. Leave the floor without it and it comes along. With friends there's one for all: `press` and `unpress` say whose gun is in it (`whose`), and nobody else can use it until it's out. `what` in `guns.gd` and `perks.gd` is what the player reads about each, at the stands and in the pause menu, so a new one needs it, short enough to fit beside the menu (tested).

## Files

| File | What it does |
|---|---|
| `game/boss.gd` | What all bosses share: who comes when, how strong they are, their three phases, the ring in the floor you jump over, boulders. |
| `game/ram.gd` | The boss of floor 5: a church bell on its head, a gravestone on its arm, crosses in its back. It charges. |
| `game/climber.gd` | The Climber: a giant that hangs on the outside of the tower, with its hands and its head over the edge. |
| `game/wheel.gd` | The boss that flies: a ring of people round an eye, with wings made of arms, that rolls over the roof and ends as a snake. |
| `game/giants.gd` | What the bosses look like: their blocks, and what they wear. |
| `game/wreck.gd` | What bosses do to the roof: cracks, pits, pieces torn out of the parapet and the floor. |
| `game/hurler.gd` | The boss with four arms: a zombie in each, thrown at you one after another, a hook on a chain, and in the end all six limbs on the floor. |
