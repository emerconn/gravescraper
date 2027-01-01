---
paths:
  - "game/loose.gd"
  - "game/lug.gd"
---

# Things to throw: chairs, sinks, skulls, bells and heads

Idea 29 of issue 84: whatever is loose can be picked up and thrown, and breaks on a skull. Friends can throw things to each other. The most important thing to keep: a thing costs nothing until a hand, a boot, a bullet or a blast touches the thing.

To try: `things` in the console lays one of each kind around the player, `things sink` only a sink. F takes, V throws, F puts down again.

## Files

| File | What the file does |
|---|---|
| `game/loose.gd` | The things (`arena.loose`): what each thing is, where things lie, how things fly, hit, break and do more, and what friends hear. |
| `game/lug.gd` | What the player has picked up (`player.lug`): in the left fist or in both hands, the throw, putting down. |

The suites are `throws` (`test_loose.gd`) and, with a friend, `loose` (`test_coop_loose.gd`).

## Something new to throw

- **One line in `THINGS`** (`loose.gd`): weight, damage, the speed that breaks the thing, one hand or both, colour of the splinters, three sounds, in which themes the thing lies and how often, and the boxes. The suite takes and throws every kind.
- **What a thing does when the thing breaks or hits** is `does`, and a function `does_<name>`. The function runs on every machine; `ours` says whether this machine decides what happens to enemies.
- **`code`** is only for heads: whose head, as in `club.gd`.

## On the floor

- **The mason lays the things out** (`lays`, called at the end of `dress` in `mason.gd`), with dice from the tower's seed, so the number of a thing is the same for every friend. Never on the stairs or in the lane before the stands (`kept_clear`), mostly beside walls and crates.
- **Frozen until touched** (`wakes`). From then on a thing is in the group `gibs`, and every blast, wind and brute throws the thing about like a loose limb. The thing also moves from the floor's node to `arena.game`: all loops over loose limbs compare `position` with places in the world, and on the floor's node no blast reached a thing from floor 2 on.
- **`looks_at_one`** asks one thing in each step whether the floor is still there, and whether an enemy walks into the thing.
- **Heads of the dead** (`is_head`) are found among the gibs, also while a head waits to crawl off ([strays](strays.md)).

## In the hand

- **`thing` is the last line in `grabs.gd`**, because things lie everywhere: an urn beside the warhead once took F away from the warhead.
- **Two holds** in `holds.gd`: `lug` for the left hand, `load` for both hands with the gun away. V throws, with both hands full the trigger, too. F puts the thing down, so nothing is bought by accident with a sink in the hands.
- **What has a handle hangs from the handle** (`grip` in `THINGS`, `grip_of`; the user, 2026-12-31): the bell and the lantern. F rings the bell (`rings`), and goes on for as long as the player holds F. The arm shakes the bell (`stroke`), and bell and wrist follow: a bell that swung on a still hand looked wrong to the user. Every enemy within `RING.reach` hurries to the player, and enemies still to come come sooner. V throws the bell, as before.
- **The weight** (`kg`) says how far the thing swings on the spring, how long the arm winds up, how fast the thing flies (`full_speed`), how slowly the player walks and how much breath a throw costs.
- **The throw** goes to where the player looks, a little higher the further away that is, plus half of the player's run.

## In the air

- **`flies`** traces the way of each step like a shot, so glass breaks and no thin enemy is missed. The engine moves the thing, and a sudden change of speed is a wall (`lands`).
- **Damage** is `hurts` times the share of the full speed, twice on the head, and grows with the floor like the health of enemies. From some 5 kg on an enemy goes down.
- **A bucket or a cone on the head stays there** (`puts_on`, `HATS`), and the enemy stumbles about without seeing anything.
- **A bell rings with every bump, and a brain out of the jar smells:** enemies within `CALLS.reach` go there (`called` in `enemy.gd`) and always forget about that in the end (`calls`), or a floor would wait for good.
- **Gas bottles and cans** hiss for a moment after a shot (`leaks`), then blow up. After a blast the next one follows, one by one.

## Friends

- One message, `thing`, with a word first (`SAYS`): `take`, `head`, `throw`, `breaks`, `hat`, `rests`. The thrower's machine says what a thing hits and when a thing breaks, and all others see the same flight.
- **Catching** is F on something that flies by: the thing belongs to the catcher as soon as the thrower hears `take`.
- **A friend who comes in the middle** gets `list` with the `state`: what is gone, and where the rest has moved.
- **In a friend's hands** the thing is `thing` in `LOOSE` (`mate.gd`).

`THINGS.sounds` gives the grip, bump and break for each material. Weight slows the arm and adds breath. The bell follows speed. `sundries` records a catch, throws, breaks and a gas leak.
