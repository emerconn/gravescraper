---
paths:
  - "game/sidestep.gd"
  - "game/headlong.gd"
  - "game/bulk.gd"
---

# Dodging a blow, and bodies in the way

Two things that decide where an enemy near the player goes: a blow the player dodges goes on without the player, and no body walks through another body.

## Files

| File | What the file does |
|---|---|
| `game/sidestep.gd` | Dodging just before a blow lands. |
| `game/headlong.gd` | What a dodged blow does without the player: the enemy runs on or dives, into any enemy who stands there. |
| `game/bulk.gd` | How much room the player, the iron coffin and every enemy take. |

## The rules here

- **The prize of a dodge is the body that flies** (issue #38): never slow motion, words, breath or money.
- **No zombie passes closer than `clear_of` allows**, or the player sees the zombie from inside. `near_misses` in the `edge` suite measures the distance.
- **An enemy can never hold the player by standing there** (`bulk.gd`).
- **A new kind of enemy that isn't as wide as the other kinds** needs a line in `body_of` (`bulk.gd`).

## When a dodge counts (`sidestep.gd`)

- **`WINDOW`**: dodge while a blow is about to land and the blow goes on without the player, with the enemy's whole weight behind the blow. A blow from behind gets a little longer (`BEHIND`), because the player only hears that blow.
- **`coming` looks before the dodge does anything**, because a dodge also staggers every enemy nearby and the stagger would spoil the blow.
- **Where the enemy goes** (`clear_of`): every enemy's way is turned just as far as the enemy needs to miss the player. The function works out how far the player can really go, so with the player's back to a wall the zombie's head hits the wall beside the player's ear.
- **Dodging at a runner** (`under`): the runner flies over the player's head.
- **With A or D** the player goes back a little as well (`step_aside`), or the player would never see what the zombie hits.
- **The hand past the eyes** (`CLAWS` in `headlong.gd`, `SLIP`): in `CLAWS` the zombie's hand crosses the player's eyes, and the player's feet wait for `SLIP` seconds, so that the hand can.

## What each enemy does without the player

- **Any zombie** (`Headlong.new(zombie, way, dives)`): shamblers run on for a few steps, runners dive head first through crates, doors and windows and over the parapet, and any enemy in the way gets the blow (`hits`). `soft` marks a zombie that is thrown only by the zombie's own weight, so the zombie leaves no crater.
- **Going limp waits for a turn** (`down`): a zombie who runs into something goes limp in a separate step, because eight at once took a whole frame.
- **Brutes** go after the fist (`headlong` in `brute.gd`), a parasite gets another enemy's face (`misses` in `leech.gd`), acid burns the enemy behind the player (`missed` in `orb.gd`). Bosses have separate answers.
- **Perks**: Last Dance helps along any zombie who goes past the player, and Dominoes send on any zombie who is hit.

## Bodies take up room (`bulk.gd`)

- **`meets`** finds which body the player's next step would lead into, and only that part of the step is taken away, just before `move_and_slide`. Collision layers don't do this job. The suite is `bulk`.
- **Leaning** (`leans`): on foot, an enemy of the player's size gives way slowly and is shouldered aside after `BARGES` seconds.
- **Running into an enemy** (`runs_into`): the enemy falls or stumbles, which costs breath. A brute, a boss and a gargoyle are walls.
- **Shut in** (`is_shut_in`): with no way out in any of eight directions, every enemy around the player steps back.
- **Falling bodies** (`topples`): a body that is still falling is in the way too, and is pushed along, or the player would run through the body. A body that lies on the floor isn't in the way.
- **In the coffin** (`in_coffin`): enemies of the player's size are trampled, and a brute stops the coffin dead (`clang` in `mech.gd`). With the coffin's jets on the brute is `bowled` over ([brute](brute.md)). A boss throws the coffin back.

## Sound

- `--fight=miss,duck,plough,barge`: the claw crosses the player's ear in 0.17 s. The body and voice move with the runner. Keep the grunt on the player when a sprint stops at a brute.
- `--fight=spat,ridden` puts a walker behind the dodge. Acid hisses on the victim. A mouth under a parasite tries to cry out with each bite.
