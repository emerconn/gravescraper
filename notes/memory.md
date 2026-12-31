---
paths:
  - "game/memory.gd"
  - "game/vigil.gd"
---

# Memory: floors the player comes back to, and the fight in the dark

When the player leaves a floor, the tower notes what the player did to the floor, and can build the floor again from seed and note. Down there the lamps are out, and the dead get up again. `back 2` in the console shows a remembered floor, `back` alone the floor below.

## Files

| File | What the file does |
|---|---|
| `game/memory.gd` | What the tower remembers of the floors the player left, and how a floor comes back: broken things, blood, the dead as the bodies lay, coffins, the lamps out. |
| `game/vigil.gd` | The fight on a floor the player has come back to in the dark: who gets up when, who comes nearer while the player can't see, and the zombie in the coffin. |

## The rules here

- **Anything new that the player can do to a floor for good** belongs in the note (`leave`) and in `break_again` (what is broken, before the scenery) or `haunt` (blood, bodies and coffins, after the scenery).
- **Whatever stands there without being on the map** needs `in_the_way` (`arena.gd`), or zombies walk into the obstacle.
- **`arena.vigil` owns the fight in the dark**, and no other enemies come (`arena.is_dark()`). Ask `still_to_come()` whether a floor is over, never `to_spawn` alone: the vigil counts from the start every body that will still get up.

## The note of a floor

- **What is in the note** (`leave`): crates, holes, burnt and torn cells, panes, doors and ceiling, the crane's railings, the medkit, the worst of the blood (`BLOOD`), up to 14 dead (`DEAD`) and 14 limbs (`LIMBS`), and the coffins the player turned down. Some 5 kB, packed on another thread, for the last 40 floors (`MOST`), because the player runs back down through all 40.
- **The dead** lie part by part exactly where each part lay (`pack_body`, `lay_body`), without what the player took. Bodies that lie alone come first (`spread`), so the floor isn't one heap in a corner. Only the `KINDS` stay: the others burst, fly away or turn to stone.
- **Only what still has a hold down there** goes into the note (`stays`): blood and limbs on the Black Forge, a stand, a door or the steps would hang in the air on the dark floor, because stands, doors and steps don't come back.
- **When a floor is left**: `memory.leave` runs in `enter_next`, `come_to`, `go_to_floor` and `go_back`, once per visit (`noted` in the floor's metadata).
- **Bodies go with the floor below the player** (`clear_away` in `mason.gd`): a body at rest hung in the air there for some seconds without a floor, and a player who fell back down found each body twice, one in the other.
- **A friend who joins** in the dark gets the note from the friends (`goes_dark` in `arena.gd`).

## Building a floor again

- **`arena.mason.ask(n, {remembered = true, dark = true})`** builds the floor. `site.dead` are zombies like any other body, only stiff, with the eyes out. `arena.come_to(site)` puts the player there and returns the floor the player was on, for the caller to clear away. `memory.stir(site)` after that starts the fight, with friends only in the game that leads.
- **When the player climbs** to a floor the player has been on before, the floor remembers the player too (`above` in `mason.gd`), with the lamps on. The hole over the stairs is open again there, so nothing lies in the hole (`over_hole`): no pieces of the ceiling, blood, limbs, bodies or coffins (the user, 2026-12-31).
- **`break_again` lends the arena** the floor under construction (`level`, `map`, `grid`, `wave`) and gives everything back at the end, because `wreck.gd` only knows the player's floor. So never `await` in there.
- **The usual floor sent away** for the other gravestone drops the dead onto the player's floor (`rain`), and the note forgets the dead.

## The fight in the dark (vigil.gd)

- **Order**: nothing, then one pair of eyes far away (`ALONE`), then twos and threes, the furthest first. From the eyes to the feet always takes at least `WARNS` seconds. Until then a shot that takes the head off keeps the zombie down for good.
- **Noise** (`noise`): shots, the cords of old generators and most of all the death of the last lamp wake the next zombies sooner.
- **Bodies come nearer in the dark** (`steal`): whenever the floor has been dark for a while and the lamp catches, or lightning strikes, a body lies nearer, never within 4.5 m (`STEALS`).
- **The coffin** (`box_up`, `pound`, `burst_out`): one zombie is in a coffin the player turned down, nailed shut, with a trail of blood to the coffin, and breaks out when the player comes near.
- **After a fall** (`fell`, `first_face`): the first body lies right before the player's boots, and the next bodies lie between the player and the stairs.
- **When all zombies are down** there are only the stairs: no money, coffins or shops, or falling would be the best way to get rich (`floor_cleared` in `arena.gd`).

## Light in the dark

- **`arena.gloom`** makes the floor dark in `city.gd`, and out in the open much darker: the fog closes in, every light in the city is out, and the player's own shots light the place.
- **A weak light goes with the player** (`glimmer` in `player.gd`), so the player sees what the player is about to walk into and nothing further off.
- **One lamp that won't die** hangs over the dead (`LastLamp`). Once the player shoots the lamp, or an explosion or the falling ceiling gets the lamp, the floor is dark for good. A second lamp by the stairs only glows (`Ember`), so that the player knows where the stairs are.
- **Old generators** give a few seconds of light for a few loud pulls (`play_old` in `goals.gd`).

## Sound

- `--fight=bluebottles,dead_rain` moves in and out of the nearest swarm of flies before the vigil begins, then checks a remembered floor sent away with the other gravestone. Falling bodies make a rush on release and a second sound on contact. Both checks leave the floor.
