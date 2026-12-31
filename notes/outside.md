---
paths:
  - "game/city.gd"
  - "game/clouds.gd"
  - "game/street.gd"
---

# Outside: the city, the sky, the sea of clouds and the street

Everything outside the tower is boxes in a few multimeshes, painted by shaders, so more towers, rooms and clouds cost next to nothing. The crowd on the player's floor must stay the most noticeable thing.

Neighbours: [lightning](lightning.md), [the KABOOM](kaboom.md), [the skyscraper that falls](topple.md), [the giant](colossus.md), [colours and darkness](colours.md), [wind and fog](wind.md), [lamps](light.md), [a floor that leans](lean.md).

## Files

| File | What the file does |
|---|---|
| `game/city.gd` | Everything outside: skyscrapers, streets, sky, weather. Shaders do nearly all the work. |
| `game/clouds.gd` | The sea of clouds around floor 12. |
| `game/street.gd` | What lies at the foot of the tower, and everybody who falls on the street. |

## A new shader for something outside

- **Three things every shader outside needs**: `seen_at` and `out_there` (`LOOK` in `kaboom.gd`), or the painted thing stays behind when the floor leans; `through_air`, or the painted thing shows through the wave of a KABOOM; and a place in `inks` (`city.gd`), or the shader hears of neither. `to_light` comes last ([surfaces](surfaces.md)).

## The city

- **The city's look** (`city.gd`): New York or Dubai, tall, detailed, far down. Towers are boxes in one multimesh: `building` has the shapes, the shader `TOWERS` paints the windows.
- **Weather** (`WEATHER` in `city.gd`): the kinds of weather. `Floors.weather` picks a kind for a floor, `turn_to` takes the kind as `want`, and `now` slides towards `want`. Read `now`, never `WEATHER`. In the console: `sky <kind>`.
- **The player's own tower** (`shaft`, `raise_to` in `city.gd`) grows as the player climbs.
- **Rain and roofs**: [rain](rain.md). Not the `shelter` in `ways.gd`, which is about the wind of a KABOOM.
- **Friends on another tower** (`move_to_friends` in `city.gd`): a player who joins gets the city and the street of the friends' tower.

## Rooms behind the windows

- **Rooms** (`ROOMS` in `city.gd`, issue #39): behind each window of the two nearest rings of blocks, and of the player's own tower, the shader follows the line of sight into a box and paints the first thing the line meets: walls, ceiling lamp, furniture, a picture, in some rooms a body (half of the bodies walk past) or a television. Nothing is built, so more rooms cost only the dots of lit windows.
- **How wide a room is**: as wide as one window, because each window has a separate lamp.
- **How bright a room is**: a room must stay darker than the flat window was, because the crowd on the player's floor is the most noticeable thing.
- **Windows far away** (`blur` in `TOWERS`): where a window is only a few dots wide the flat mixed colour takes over.

## The city stares

- **The city stares** (`stares` in `city.gd`, issue #39): when a fight goes badly (`danger.level` over 0.72, or less than 30% of health), the windows go out within five seconds until only pairs of eyes are left, yellow like the zombies' eyes.
- **How the eyes look at the player**: the bright part of each eye sits a little towards the player, so every pair turns along, and every pair blinks alone. Far away an eye is several windows wide.
- **Eyes need no power**, so the eyes are there in the dead city after a KABOOM too.

## Stars

- **Stars never fade in and out** (the user, 2026-12-26): each star has a fixed brightness in `SKY`, and nothing in the sky may use `TIME` for a star.
- **Shooting stars** (`shooting_star`, `wish` in `city.gd`; `sky star` in the console): every 15 to 45 seconds, in the part of the sky before the player, above the towers. One in five is big. None under thick clouds or during a KABOOM.

## The sea of clouds

- **The sea of clouds** (`clouds.gd`, issue #39) lies around `LEVEL`, so floor 10 is right below, floor 11 inside, floor 12 just above. 16,000 columns in five rings, each ring of blocks twice as big, stay in place, and the noise that sets the height of the columns drifts through. That looks like slow waves, and nothing jumps.
- **What the sea costs**: the columns are solid and hide what's behind the columns, so the sea costs no more than the streets the sea covers, and whatever stands in the sea is cut off cleanly. Frame rates are not measured yet (2026-12-27): compare moments 1 and 7 of `test/moments.gd` with the version before.
- **Gaps** (`gaps` in `clouds.gd`): on floor 1 there are only single clouds between the towers, so the moon, the stars and the tops of the towers stay in sight. The gaps close as the player climbs to floor 10.
- **The bowl around the player's floor** (`stands`, `under` in `clouds.gd`): the sea lies lower there, so no cloud ever stands on the floor and no fight goes blind. On floor 10 the bowl is only a gap overhead, a few metres wider than the floor.
- **Haze in the clouds** (`within`, `depth` in `clouds.gd`): thicker, paler haze on floors 10 to 12, never thicker than on a floor with mist, and half as much in rooms. The haze goes through `now` of the city, because `mist.gd` reads `now.fog` for the moon.
- **Holes in the sea**: from the tower to the floor that a crane has carried off (`crane`, `opens` in `clouds.gd`, see [crane](crane.md)), and while one of the two skyscrapers falls (`opens` in `topple.gd`, `torn` in `clouds.gd`).
- **No sea** from the player's grave, down the front of the tower and in the morning after.

## The street

- **Who falls on the street** (`takes` in `street.gd`): everybody who gets `FALL` (`enemy.gd`) below the floor. The fall takes some five seconds and ends on the nearest thing worth hitting (`where`).
- **Enemies who hold on** to a ledge, or come back up, belong to `debt.gd` ([debt](debt.md)).
- **The first metres of a fall** (`PASSES`, `follows` in `street.gd`): the enemy's own body falls, because the body takes along enemies who climb there. Below that a figure falls, bigger the deeper the figure is (`bigger`), or the player would lose sight of the body halfway.
- **Wrecks stay for the whole climb**: cars go on blinking, lamps stay dark. On the next floor the horns are silent (`make_way`).
- **What the street is made of**: two multimeshes, one of boxes and one of light, seen from 120 m up. Whatever stands where the tower stands on this floor is hidden (`make_way`), and so is what lies under the fallen skyscraper (`lies_on`).
- **The street's box** (`custom_aabb` in `street.gd`) must stay as big as the city's box, or there is another shader to compile the first time the player looks down.
- **With friends** (`plunge`): the machine that controls the falling body says where the body lands, by the landing place's number in `spots`, so every machine must have laid out the same street.

## Sound

- `--fight=street` checks a lamp, stall and car. The fall travels with the body. The impact takes time to reach the roof.
- `--fight=car_alarm` puts a body on a car below floor 3 on seed 541946. The alarm alternates double sweeps and rapid yelps at the blink rate of the car. Only the edge facing the car brings the alarm up close. The lights can keep flashing after the sound fades (22 seconds at most).

The hum follows `stares` down 39 dB with the windows, then comes back over nine seconds. Pause and death hush the hum. `blackout` checks both directions and the stop.
