---
paths:
  - "game/kit.gd"
  - "game/quad.gd"
  - "game/dart.gd"
  - "game/pit.gd"
  - "game/judge.gd"
  - "game/gunship.gd"
  - "game/flare.gd"
---

# Usables on 3 and 4: drones, the grave, Judgement, the Apache

Usables are things the player sets off that then fight for the player (issue #31). Usables get the player out of trouble and never play the game for the player. The iron coffin has a separate note ([mech](mech.md)), and the zipline hook (`hook.gd`) is in [edge](edge.md).

- **The zipline hook is never in a pocket** (the user, 2026-12-29), but still a line in `ALL` and `UNLOCKS`, so the stand, the mystery box and `give` know the hook. `add` and `full` in `kit.gd` send the hook to `me.hook.has`, and `news` says what the player reads about a thing the player just got.

## Files

| File | What the file does |
|---|---|
| `game/kit.gd` | What the player carries on 3 and 4 (`player.kit`), what each usable costs, and what the player's hands do while the player sets a usable off, drinks a can or pulls a cord. |
| `game/quad.gd` | The gun drone: flying, picking who to shoot, and coming down when the battery is empty. |
| `game/dart.gd` | The kamikaze drone: thrown like a paper plane, up, around, and howling down on the thickest crowd. |
| `game/pit.gd` | The bottomless grave: a small coffin the player throws, which opens full size and drags everyone around down a shaft. |
| `game/judge.gd` | Judgement: a pillar of fire from the sky that goes where the player looks. |
| `game/gunship.gd` | The Apache: up from below the roof, round the roof with a minigun and rockets, away between the towers. |
| `game/flare.gd` | The flare that calls the Apache or the iron coffin: the flare's core, sparks, smoke and light, in the player's hand, on the floor and in a friend's game. |

## Rules for every usable

- **One for each floor** (`taken` in `shop.gd`; the user, 2026-12-31): whatever the player buys leaves the stand, and the plaque says TAKEN.
- **Usables cost something**: usables are used up, take both hands for a second, and cost more than the kills pay.
- **Whatever interrupts the player** (`cancel` in `kit.gd`), the player keeps the usable.
- **As many in the air as the player likes** (the user asked), so the drones have to keep apart and not all go for the same zombie.
- **While the stairs are open** the time of the drones stands still, so the player can shop as long as the player likes (the user). But the gun drone shoots the enemies who wait at the hole of the stairs, and then the battery runs: the user (2026-12-30) saw a drone fire with a full bar, and took that for a bug.
- **Upgrades work for usables**: shots go through `deal` in `shots.gd`, and damage grows with `sqrt(toughness)`.
- **What's new after which floor** (`UNLOCKS` in `kit.gd`): wilder the higher the player gets (the user: "unlock cooler and cooler stuff"), and the first of each kind is free, so everybody tries the new kind. `for_floor` picks what the stand by the stairs has.
- **The stand** is a museum plinth (`build_plinth` in `shop.gd`; the user), where any new usable floats and turns automatically, at the right size.

## What the dead tree adds (branch POCKETS)

Each script asks `Nails.has`, and only the player's own machine knows the player's tree: whatever friends have to see goes with the messages.

| Consumable | Better | New |
|---|---|---|
| Gun drone | SPARE BATTERY: `lasts` | BOMB BAY: `Bomb` in `quad.gd` falls on the thickest crowd, never nearer than `BOMBS.clear` to the player |
| Kamikaze | MORE POWDER: `wide` | HYDRA: `splits` makes two more drones up there, and `thickest_of` counts a crowd that is taken for a fifth |
| Grave | DEEPER GRAVE: `deep`, `LONGER` | BONES TO SPARE: `spits`, real bones that fly and lie there. With a glowing tracer the bones looked like lasers |
| Judgement | HARSH VERDICT: `wide` | SECOND PILLAR: `hunts`, leaves the first pillar's crowd alone and goes round the player |
| Iron coffin | THICK PLATE: `THICK`, `bolts_on` | BOILING OVER: `boils`, after a blow with three enemies near |
| Hook | SPARE CLAW: `spent` | LIKE A COMET: `comes`, and `quakes` in `wings.gd` on the landing |
| Apache | FULL PODS: twice the salvo | DOOR GUNNER: `guns_from_the_door`, with green shots and never at the big gun's enemy |

- **Friends**: a grenade is in the group `rockets` with the meta `kind`, a wide and a thin pillar are `judge_wide` and `judge_thin` in `AIR` (`mate.gd`), `pit` says whether the grave is deep, `detonates` how wide the bang is. Friends see neither the plates, nor the gunner, nor the flying bones (the burst has bones of the burst's own).
- **More drones in the air** go into `kit.flying`, or friends don't see the drones.

## Add a usable

- **In `kit.gd`**: a line in `ALL`, a line in `UNLOCKS`, a line in `MOVES` and a `throw_` function for the hands, and the script in `model`.
- **A script for what flies**, with `model`, `left`, `LASTS`, `velocity`, `swept`, and in the group `drones`.
- **On the dead tree**: two things, see [tree](tree.md).
- **In the console**: `give drone`, `give kamikaze`, `give apache`, and so on with each name in `ALL`.

## Aiming without the player

- **What shoots without the player aims at `Quad.chest(e)`**, the middle of an enemy however low the enemy is.
- **A parasite comes before anybody else** (the user asked why the Apache doesn't shoot parasites): drone and Apache pick a parasite first, and the Apache breaks off the burst. Shooting at the nearest enemy, nearly every parasite got to the player's face (tested).

## The kamikaze drone

- **How high** (`HIGH` in `dart.gd`): up past the tops of the skyscrapers. The user wanted the drone even higher, but friends are told no place further than 160 m (`put_place` in `mate.gd`).
- **The lights** (`blink`) grow with the distance so the player never loses the drone (the user did). `blaze` is all the player sees, hears and feels of the bang.

## The bottomless grave

- **How the grave works** (`pit.gd`; the user's idea): the coffin slams down full size, the lid flies open, and everyone around is dragged across the floor and down a shaft without a bottom. Then the coffin bursts.
- **The shaft** (`ABYSS`) is worked out from where the player's eyes are.

## Judgement

- **The pillar always burns the full time** (`LASTS` in `judge.gd`; the user, 2026-12-31: "the player paid for the laser, and gets the full time"), also with no enemy left. Before, the pillar was gone two seconds after a floor was cleared.
- **Called on the stairs the pillar waits** (`waits`) in the clouds, which glow, until the player is up and the first enemy is there, for `PATIENT` seconds up there at most. A burning pillar goes along to the next floor.
- **Straight up on the floor, also when the floor leans** (the user, 2026-12-31): the player looks level with the floor, so a pillar along the real vertical came in at a slant.

## The Apache

- **On the stand the Apache has no searchlight** (`build_plinth` in `shop.gd`; the user, 2026-12-31: "why is the apache so small"): the light is hidden there, but 60 metres long, and the stand measured the Apache together with the light. The suite `drones` measures what the player sees of each item.
- **Where the Apache flies** (`NEAR`, `SEEN` in `gunship.gd`; the user): 24 to 32 m from the player and never over the roof. Nearer, the Apache hung in the player's face.
- **Several Apaches** (`others`; the user) spread out around the tower and keep clear of each other, also of friends' Apaches.
- **An Apache moves the air** (`wind`, `lifts`; issue #39): while the Apache is on the way up, everything that hangs on the floor is pulled to where the Apache will come up, and afterwards the rotor blows everything away from the Apache. `flutter.gd` does the rest.

## The flare

- **A flare isn't red smoke** (`KINDS` in `flare.gd`). Red smoke was made of the same red blocks as blood, gave no light, and the user said the smoke looked like neither smoke nor a flare. A real flare is a white-hot tip that lights everything around, and grey smoke that is only red where that light gets into the smoke. Red calls the Apache, orange the iron coffin.

## Sound

- Keep rotor speed and the dive separate from pitch changes on passing. `Flyby` in `sounds.gd` reads the distance on each machine.

- `--fight=kamikaze,drone,apache` compares all three engines. A marked kamikaze has two more sounds. Air tearing through the frame rises in pitch as the mark gets closer. The roar below the air drops in pitch and swells. Both sounds live on the drone, also in a friend's game, and end at impact.
