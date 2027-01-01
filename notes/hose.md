---
paths:
  - "game/hose.gd"
  - "game/nozzle.gd"
  - "game/torrent.gd"
---

# The fire hose: water that pushes, puts out fires and carries current

Idea 20 of issue 84: a red box on a wall of every indoor floor. The water throws whole crowds back and over the edge, puts out fires, leaves puddles, and one shot of the TESLA COIL does the rest. The hose drags the player along, too. The most important thing to keep: every machine works the water out alone, from where the nozzle is.

To try: `hose` in the console puts the player before the box, on this floor or the next indoor floor. F takes, a click opens the valve, F lets go.

## Files

| File | What the file does |
|---|---|
| `game/hose.gd` | The box, the hose as a rope, the water, puddles, wet enemies, current, and what friends hear (`arena.hose`). |
| `game/nozzle.gd` | The nozzle in both hands of the player (`player.nozzle`): the hold `hose`, the push of the water, the end of the hose. |
| `game/torrent.gd` | What the player sees of the water: the jet, and the spray, foam and mist where the jet hits. |

The suites are `hose` (`test_loose.gd`) and, with a friend, `loose` (`test_coop_loose.gd`).

## The box and the hose

- **The box** (`lays`, called in `mason.gd`): by dice from the tower's seed, on a wall with three open cells before the wall, away from doors, stands and stairs. Chosen before the floor is dressed: the cell goes into `taken`, so no cloth and no shelf covers the box (seen in the morgue).
- **When the wall behind the box is gone** (`falls`, asked three times a second on every machine), the box falls to the floor, and no water comes any more. A box that stayed there would hang in the air.
- **The hose is a rope of points** (`runs`), drawn with the bending shader of the helicopter's rope (`hemp.gd`), and as long as the player has pulled out of the box, up to `LONG`. The hose lies on the floor, goes round corners (`in_the_open`), and passes the player's hip (`HIP`): straight from the nozzle to the box the hose ran through the player's eyes.
- **Pressure moves the points to and fro** and never pushes the points, or the hose flies up before the camera.
- **At the end of the hose** (`tight`) `holds_back` takes away the speed outwards, with a jerk, and the tag says why.
- **Let go under pressure** the hose thrashes about for `WHIPS` seconds, and still hits enemies.

## The water

- **The arc** (`aims`) ends at the first solid thing, and breaks panes on the way.
- **What the water looks like** (`torrent.gd`; the user, 2026-12-31: "like water from a powerful hose does"; the old jet was a white plank with sparks): one shader runs 520 strands along the arc, hard at the mouth and torn further out. Where the jet hits, the engine's own particles do the rest (`SPRAYS`): a crown that comes back at the player, water that shoots along the wall and runs down (`sheet`) or over the floor (`ring`), drops that patter below a wall, white foam and mist. Around the first enemy the jet bursts (`meets`), with less mist, or nobody sees the enemy. Drops right before the eyes fade. The water has a blue of the water's own, or an orange lamp makes breadcrumbs of the drops. 191 frames a second with the jet on a near wall, 174 with the old water.
- **Enemies** (`pushes`, `strikes`): a stagger every tenth of a second, and after `PUSHES.throws` seconds in the water the enemy flies. A brute only feels a push of 12 or more (`stagger` in `enemy.gd`), and gives way step by step. Bosses don't.
- **The player** is pushed back (`BACK`), more in the air, and never over the edge (`edge.yours`).
- **Puddles** are the third channel of the picture of the blood (`waters` in `pools.gd`): the water spreads, dries within half a minute, and washes the blood away in the same step. `paint.gd` draws the puddle, and puddles reflect like all others. `damp` is the rough map for the main thread.
- **Fire:** the water wets burning cells like rain, only faster, and puts out burning enemies.
- **Current** (`conducts`, called by the TESLA COIL in `shots.gd`): a hit on a wet enemy or a puddle is a field of `shock.gd` for everybody who is wet or stands in a puddle, and that field pays.

## Friends

- One message, `hose`: `take` and `drop`. Where the nozzle points and whether the valve is open comes with the friend's hands (`nozzle` in `LOOSE`, `mate.gd`).
- **Only the machine of the player with the nozzle** pushes enemies. A hose without hands belongs to the machine that leads.
- **A friend who comes in the middle** gets `list` with the `state`.

`hydrant` records opening, spraying a walker, current and letting go. Pressure reaches the brass after the box thumps. Only the nozzle roar loops. Water hits are short and spaced across the whole crowd.
