---
paths:
  - "game/bones.gd"
  - "test/test_bones.gd"
---

# The bone gun

Idea 35 of issue #84: a gun built from what the player shoots off. A bare frame out of the mystery box or out of a boss, and five places that the player fills with bones of the dead. The most important thing to keep: what a bone does follows from the enemy the bone is from, and shows on the gun.

To try: `bones brute` in the console (or `bones` for five by chance), and F on a dead body with the gun in the hands.

## Files

| File | What the file does |
|---|---|
| `game/bones.gd` | The table of all bones (`DOES`), how each bone looks, taking a bone out of a body, and what the special bones do (`me.bones`). |
| `test/test_bones.gd` | The suite `bones`. |

The frame, the numbers and the reload are in `armory.gd` and `guns.gd`, as for every gun ([guns](guns.md)).

## How a bone gets onto the gun

- **Every bone is a standard part** ([attachments](attachments.md)): `parts` makes 40 parts for `sets.gd`, eight kinds in five places. So numbers, looks, Black Forge and prizes need no more code. The mark `grown` keeps the bones off the gunsmith's wall (`of` in `sets.gd`, `fits_on` in `extras.gd`).
- **Which piece gives which bone** (`OF`): the chest gives ribs, the head a jaw and then a skull, hips and legs a barrel, arms a stock. Each piece gives one bone (`boned`), and never a bone that the gun has already.
- **F takes the bone the player looks at** (`finds`), only with the bone gun in the hands, and before an arm, a throat or a loose thing (`ALL` in `grabs.gd`).
- **Bosses and giants have no bones to take.** A necromancer's bones are as good as a summoner's (`KIN`).

## What a bone does

- **A new bone** is a line in `DOES`: what the player reads, numbers to multiply, numbers to replace. A new kind of enemy also needs a line in `LOOKS` and a place in `KINDS`: always at the end, because friends get the place as a number.
- **Four numbers only this gun knows:** `melts` (a spitter's throat: acid eats on for two seconds, `eats_on`), `grows` (a host's ribs), `returns` and `heals` (a summoner's), `heads` (skulls).
- **The forge cuts the bones** into the same small blocks as every gun (`work`, `meshes`): smooth boxes looked like toys. Each bone is cut once for the whole run of the app, 1 to 3 ms each, and the other thread cuts all forty as soon as the player has the gun (`ahead`). `"o:8c9296"` in the forge is bone in that colour.
- **The skull sits on the left**, beside the line the player looks along, and looks back at the player.
- **The arm is two thin bones and an elbow.** One thick box for a stock filled the lower right corner of the view.

## Friends

- **The whole gun is one number** (`as_number`, `from_number`): in every place one of nine, and above that a bit for each part from the gunsmith. For that a friend's snapshot has four bytes for the parts and not one (`snap` in `mate.gd`).

## From the gunsmith

- **MARROW CANDLE** sets enemies on fire. **KNUCKLEBONES:** after eight kills G rolls five new bones (`rolls`), and the small bones in the cup rattle when the time has come. `pose` runs every frame and nothing puts the group `dice` back, so the place is set anew each time and never added to.

Measured on 2026-12-31, with twelve walkers: 234 frames a second with the bone gun, 232 with the rifle, 224 while acid flies, and no slow frame while the bones are cut.

`dentures` fires all eight barrels, reloads the ribs and rolls the dice. The bare frame shares the walker crack. Acid hisses on the damage ticks, with no loop left on a lost limb.
