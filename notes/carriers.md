---
paths:
  - "game/carrier.gd"
  - "game/gear.gd"
  - "game/warhead.gd"
  - "game/belts.gd"
  - "game/gold.gd"
---

# Carriers: zombies who wear what the player wants, the warhead and the ammo belts

Whatever the player could want from a fight is on a zombie coming for the player, as real blocks (the user: no floating cubes, nothing that looks like an arcade machine). The player knows the carrier from across the floor by shape, then by light, then by sound, never by a name or an icon. The third carrier, the executioner, wears the [axe](axe.md).

To try: `carry bomb`, `carry ammo` or `carry axe` in the console.

## Files

| File | What the file does |
|---|---|
| `game/carrier.gd` | The carriers, which wear what the player wants: which carrier comes on which floor, what lies about of the gear afterwards, and what friends are told. |
| `game/gear.gd` | What each carrier wears while alive: the pieces the gear is made of, what the carrier does with the gear (the convict's dive), what a hit or fire does to the gear. |
| `game/warhead.gd` | The warhead: on a back, rolling about, taking off, going over the edge, and the fire that comes up from the street. |
| `game/belts.gd` | The dead soldier's belts and crate, the heap the belts make on the floor, and two seconds of belts going off. |
| `game/gold.gd` | The golden skull on the floor: double money for `LASTS` seconds. |

## The rules here

- **Double money** (`gold.gd`, `double`; the user, 2026-12-31: "we need a floor drop for double points"): one in `ONE_IN` dead enemies leaves a golden skull, never two within `APART` seconds. The player walks over the skull, and everything pays twice, for all friends. `carry gold` in the console.

- **A new carrier needs** a guise (`GUISES` in `bodies.gd`), a line in `ALL` and `WHO` in `gear.gd`, a branch in each function of `gear.gd`, and what the gear becomes in `lays`.
- **With friends** whatever takes the gear off the carrier has to use the carrier's tag and tell which pieces are gone (`unload` in `coop.gd`), or there's a second copy left on the dead carrier, and the copy goes off.
- **What lies about** (`loose`, by the tag of the carrier) stays until the player climbs on (`leave`): nothing blinks away.
- **Nothing about the KABOOM's times may change:** `flash` calls `kaboom` with the way the warhead went.

## Which carrier comes, and when (`carrier.gd`)

- **How often** (`who`): on two of every three ordinary floors, but never on the first, one of three carriers comes. `who` works out from the tower which, and the warhead is always among the first two.
- **When** (`due`): in the middle of a crowd. Carriers come AT the player, and count like any other enemy.
- **A player who has never met a carrier** (`gentle`, `brings`; remembered as `carrier`) gets a single carrier on the first four floors, on floor 2 and not the warhead: the player has to know that a carrier's gear can be shot before a convict dives at the player.
- **The warhead's crowd** (`HEAD`, `COMPANY`, `gather`): the warhead comes near the head of the last tide but one, and brings some more zombies. From the shot to the fire are five seconds, so with no zombie still to come there'd be nothing to keep the bang for, and the KABOOM would burn nobody.
- **Nearly out of bullets** (`helps`, `DRY`): on a floor where zombies never stop coming, and in the fight with the heap, the player is sent the soldier with the belts.
- **How a carrier is made** (`gear` in `enemy.gd`): a walker or a runner with a `look` beyond the usual, which `brings` something. The gear's pieces come after the carrier's own (11 and up), marked `gear`, so shots find the gear. A carrier that comes back without the gear (raised, remembered) only has the look.

## The convict (`gear.gd`)

- **The tensest second of the floor, not a delivery** (`runs_at_you`, `BEAT`): from a few steps off the convict dives at the player's feet with the bomb held high and beats the bomb on the floor three times, and then the bomb cracks in the player's face.
- **The first blow already splits the bomb** (`split`: the bomb leaks and glows), and from then on the bomb is no KABOOM any more, whatever hits the bomb.
- **What helps** (`spoil`): a shot in the head, V, the convict's throat, a wall or a dodge. Walking backwards isn't enough. Whatever breaks the convict's stride goes through `spoil`, and the convict has to come again.
- **The bang** (`crack` in `carrier.gd`): a claw just before doesn't save the player from the bang, a dodge does, and nobody pays the player for the bang.
- **Fire gets into what carriers wear** (`ticks`): a soldier's belts go off, and a convict gets a `fuse`, which also burns on when the warhead has fallen off the convict.

## The warhead (`warhead.gd`)

- **Hit before the convict's first blow on the floor** the motor lights, and the warhead screams off over the roofs with the convict still chained on, because the KABOOM is a nuke at the edge of the city and the warhead has to get there.
- **Kill the convict without hitting the warhead** and the warhead is the player's: the warhead rolls, V kicks the warhead, F rolls the warhead, the gravity gun throws the warhead.
- **What sets the warhead off** (`TOUGH`, `HARD`): a shot, a rocket or a hard throw, but not an exploding bullet. `busy` keeps two warheads from going off at once.
- **A blade sets the warhead off like a shot does** (the user; `cuts_bomb` and `cuts_load` in `blows.gd`): the scythe, in the player's hands or on the chain, and the axe. On the convict's back only when the blade gets to the warhead before the blade gets to the convict: from behind, or when the player looks right at the warhead. Cut the convict down from the front and the warhead is the player's.
- **Over the edge** the warhead goes off in the street, with a player on top if the player wants ([rodeo](rodeo.md)). Left behind on a cleared floor the warhead goes off under the player, which only shakes the player (`below` in `carrier.gd`).

## The belts (`belts.gd`)

- **How much ammo is left** (`cook`, `Cookoff`): a head shot leaves all the ammo on the floor. A hit on the belts, fire or blowing the soldier apart sets the belts off, the same on every machine from one seed, and leaves half.
- **Every player takes a separate share.**
- **A dead boss** leaves such a heap too: what the boss had swallowed (`swallowed`).

## Sound

- On seed 541946, floor 3, the drone beep on a convict below the player sounded like a shop above. The chain now scrapes at the last link. Only a nearby convict on the player's level has a ticking catch. A dropped warhead stays quiet at rest unless the fuse burns. Listen with `--fight=floor_beep,convict,loose_bomb`.
- A split casing hisses within eight metres on the back and on the ground. The roll has a cooldown shared with dust and shake. The hard impact still sounds during that cooldown. Short overlapping jets die away when the shell disappears. `--fight=convict,split_bomb,bomb_boot,bomb_fire` checks the dirty blast, a split shell, a loose one and fire.
- The launch and fall ride the shell. Freeing the shell at the flash cuts the motor at 0.75 seconds (`FLIES`). The street answers after 1.7 seconds (`FALLS`). A warhead left on the last floor sounds through concrete under the player (`--fight=bomb_up,bomb_over,bomb_below`).
- Belts settle with `brass_pile` or `links_crash` according to the first contact speed. No roll loop.
- `--fight=ammo_full,ammo_half,ammo_floor` follows the soldier's helmet and belts to the floor. A few links clack for half a load. Keep the two random draws per shot. The same generator picks where the next cartridge flies.
- Every machine plays the blast at the flash, the crack along the tracer and chips only at a world hit. A near miss tears past the local camera. Stop at the end of the tracer.
