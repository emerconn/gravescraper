---
paths:
  - "game/flight.gd"
  - "game/fall.gd"
---

# The player in the air: thrown by a friend or by the player's own gravity gun, and knocked down

Throwing is the user's best verb, turned on the player. Keep every way out of the air safe: no player may stay in the air, on top of a wall, on a ceiling or over the street.

To try: `throw` in the console, twice.

## Files

| File | What the file does |
|---|---|
| `game/flight.gd` | The player is the thing that is thrown: the gravity gun kicks the player off whatever is right before the gun, or a friend's gravity gun picks the player up and throws the player. Everything about being in the air, until the player is down on one knee. |
| `game/fall.gd` | What the wave of a KABOOM does to the player: standing behind a wall, brought down to a knee, or thrown over, and getting up. Also being knocked over by a friend, and the landing knee. |

## The rules here

- **Three ways out of the air** (`how`): `lifted` (a friend's gravity gun has the player), `flies` (straight where the friend aimed, `THROWN`, slower with a crowd in the way, `AMONG`) or `leaps` (falling, with a little steering). Whatever interrupts the flight, the player falls on in `leaps`, so there are only three ways out: `lands`, `catches` (a hand on the edge as the player goes past the edge) and `goes_down`. All three states are one line in `holds.gd`: `lifted`.
- **Where the player can stay** (`stands_well`, `nearest_floor`): the player's boots slip to the nearest floor otherwise. `anywhere` in `test_flight.gd` throws the player from everywhere in every direction, so run the suite `flight` after changing anything that is solid.
- **The air is no hiding place** (`spared` in `fall.gd`): hanging there and kneeling after the landing the player can be hurt as always. An enemy that holds back while the player is helpless has to ask `fall.spared`, which leaves out `lands`.

## Kicking the player off something (`off_what`)

- **What the kick is** (`KICK`): an empty gravity gun with a wall, a crate, the floor or a boss right before the gun, for a whole charge, some 8 metres far or 4.5 high. An ordinary enemy in between is picked up instead.
- **Which way:** always away from where the gun points, so the kick takes aim, but the player keeps some of the speed from before. Run at enemies, look at the player's boots, and the player goes over the enemies' heads.
- **The player's head comes up alone** (`looks_there`), and if an enemy stands where the player will come down the player's body turns round to the enemy, because staring at the floor the player would never see the stunt. Look down by hand and the turning stops.
- **Once each time the player is in the air,** and never again before the player is up from the landing knee (`lands` in `fall.gd`), because the kick is an escape and an entrance and not a way to get about: keep both.
- **Backwards off the roof** the player comes down along the stone with a hand on the stone, whatever key the player held. Only pressing the key again out there takes the player away from the stone (`let_up`). The tag warns of that before anything else (`risk`).
- **Out over the street,** hanging from the edge or falling, the kick works again and against thin air, since there the kick saves the player. Not when the zombies threw the player off (`last.doomed`).
- **When the kick does nothing:** while the player lies on the floor, while the player leans out, or at the floor with the headstone on the gun, because there the gun has something else to do.

## Throwing a friend

- **How** (`aimed_friend`, `throws`): point the gravity gun at the friend and click, click again. An enemy in between, or nearer to where the player points, always comes first, or the gun would fail in every fight.
- **Hanging on the rope** (`hangs_at`, `HANGS`): the friend hangs 3 metres before the player's gun, over the heads of the crowd, wherever the player turns the gun, swings with real weight and shoots at will. The friend's machine works the place out from how the player holds the gun, so nothing has to be sent.
- **Getting free** (`LOOSE_IN`, `WEARS`, `HOLDS`): after a second of kicking about the friend is free. The rope also wears out alone, and flickers first.
- **Aimed at a crowd** (`target`) the friend goes through the whole crowd and comes down at the end of the crowd. The first two enemies burst on the friend's boots on any floor (`BURSTS`), a blade cuts every enemy the friend passes (`cuts`), and a brute the friend hits goes down on a knee (`buckles` in `brute.gd`) without turning wild.
- **Aimed off the roof** the friend gets a hand on the stone. The throw never costs the friend health.
- **The throw saves a friend** from the edge, a fall, a rope or a giant's fist too.
- **Messages** (`lift`, `throw`, `shook`): the thrown friend's machine does the moving, and `aloft` in `mate.gd` says the friend is off the ground.
- **Holding a zombie by the throat** the player flies with the zombie in hand and comes down on the zombie. If the player goes over the edge with the zombie, the zombie is on the player's leg and falls when the player does (`takes_along`).
- **Where a player comes down the floor breaks** (`ring`, `broken`), the same on every machine from one number (`breaks`).

## Pushing up from the floor (`fall.gd`)

- **The elbow is always bent, and the player sees the elbow** (`planted`, `hold_up`, `show_hand`; the user: a straight arm isn't real). For that the hand stands under the chest and turned in (`UNDER`, `TURNS_IN`), the shoulder comes ahead (`LEANS_ON` in `limbs.gd`, only while the hand carries weight), and the body goes further down until the arm is folded to `PROPS` (`stoops`). A hand further away makes a straight arm again.

## Sound

- When the player swings up off the edge, `gives_way` plays `vault_land` even after a short drop. Leave out the second crater on a hard landing.
- In `--fight=braced` listen for two palms and two scrapes. Only a jolt with the glove down and space for the player to slide can drag the glove.
- The gravity rope sounds at the chest. On a friend the glow carries the hum. The light and sound flicker together from 5 s (`WEARS`) to the break at 7.5 s (`HOLDS`). `--fight=rope,rope_fails,rope_drop,hurled` checks kicking loose, wearing out, releasing and throwing.
- `--fight=self_kick,ceiling_hit,flight_dead,flight_wall,boot_row,blade_row,brute_stop` covers hard landings and collisions. The first cut starts one whistle. Each body adds a short tear. After a shot into the floor, only the landing breaks the slab.
