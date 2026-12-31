---
paths:
  - "game/glutton.gd"
  - "test/test_glutton.gd"
---

# The hungry gun

Idea 27 of issue #84: a living gun out of the mystery box or out of a boss. Kills feed the gun, a full gun shoots harder than anything else, and after twenty seconds without a meal the gun bites the hand. The most important thing to keep: the hunger shows on the gun alone, never on a bar.

To try: `give hungry` in the console, `starve` for the hunger, `give stomach` and `give dog` for the two special attachments.

## Files

| File | What the file does |
|---|---|
| `game/glutton.gd` | Everything that makes the gun alive (`me.glutton`): meals, hunger, the bite, the holster, eating from the floor, how hard a shot is, and how jaw, eye, tongue and belly move. |
| `test/test_glutton.gd` | The suite `glutton`. |

Numbers are in `guns.gd`, blocks and the reload in `armory.gd`, attachments in `fits.gd` and `sets.gd`, as for every gun ([guns](guns.md), [attachments](attachments.md)).

## How the gun lives

- **On each gun** (`fed`, `since`): how full the stomach is, and seconds since the last meal. Two hungry guns are two animals.
- **What the player sees of the hunger** (`pose`): after `GROWLS` seconds a grumble, then the belly sinks in between the ribs, the gun trembles and drools, and the eye turns round and stares at the player. Full, the belly swells out between the ribs, and the lid hangs.
- **The eye sits on the left and higher than the ribs.** At first the eye sat on the snout, and from the hip the ribs hid the eye.
- **A meal** is a kill with the gun in the player's hands (`killed`, through `smith.gd`). Three pieces of meat fly into the mouth, and friends see the meat (`in_air` in `smith.gd`).
- **How hard a shot is** (`loads`, `STRONG`): from 0.4 to 5 times the damage, and through up to four more enemies. The numbers on the gun never change, only the copy for this shot.
- **The gun sleeps while nobody is left to eat** (`sleeps`): between two floors no hunger grows, or every walk through the yard would cost health.

## The bite

- **The gun turns round first** (0.3 seconds), so the player sees the bite come. A kill in that moment stops the bite.
- **Never deadly:** a bite costs `HURTS`, and nothing below `LEAVES` of all health.
- **What helps:** a kill, a reload (meat from the pocket calms the gun for a while), a body on the floor, the DOG MUZZLE, or another gun in the hands.
- **In the holster** (`gnaws`) the gun eats cartridges of the gun in the player's hands, and the brass falls out at the hip.

## Reloading is feeding

- **With a body before the player** (`body_near`, `FEAST`) the gun dips down and tears three times at the body, for nothing, also with empty pockets. `update_gun` in `shots.gd` asks `feasts`, or the spare meat on the display jumped up and down.
- **Else out of the pocket:** the left hand holds meat before the snout (`reload` in `armory.gd`). `chomp` in the events is both.

`feeding` records three stomach levels, the pocket reload, the second stomach and hunger. The three hunger calls lead up to the snarl. Reload bites follow the meal on the floor or in the glove.
