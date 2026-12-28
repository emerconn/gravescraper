# Gravescraper

A zombie shooter for Mac, Windows and Linux. Fight your way up an endless tower with no ceiling: clear a floor, and the next one drops in above you.

**Play:** the newest apps are under [Actions](https://github.com/emerconn/gravescraper/actions/workflows/build.yml), at the bottom of the newest run (needs a GitHub account, a mouse and a keyboard).

- Every run is a new tower, generated from a seed. The death screen shows the number of the tower. Start the game with `-- --seed=123456` to climb the same tower again.
- WASD to move, mouse to aim, left click to shoot, right click to aim down sights, Shift to sprint, C to dodge, V to hit with your gun (and to kick or stamp on what crawls), Space to jump, R to reload, Q and E to lean (around a corner, or out over the edge), 1 and 2 for your guns, 3 and 4 for what's in your pockets (drones, an Apache, a walking iron coffin), G for some attachments, hold the left button to draw a bow, F to buy, to grab a zombie by the throat (V kicks the zombie off, F lets go, right click puts your gun under the zombie's chin), to shove your hand into a brute's arm you've shot off (V hits with the brute's arm, keep V down to pound the floor), and to rip off what sits on your face. A tap of F takes, and F kept down puts away what's in your left hand. Esc to pause.
- A hard blow takes you over the edge of the tower, or Space against the parapet. You hang there by one hand and shoot with the other hand: Space pulls you up, or swings you up over the enemies' heads boots first if enemies are waiting for you, A and D take your hand away from the enemies' boots, F takes a lifted boot by the ankle and pulls the boot's owner past you, V kicks an enemy off your leg. A friend takes your wrist with F.
- Up to four play together: press Esc, then PLAY WITH FRIENDS, and send the code the game copies. The friend copies the message with the code and presses JOIN WITH A COPIED CODE. Every player has separate money, guns and upgrades. A player who goes down can be helped up by a friend standing next to the player.
- **A friend can be the tower.** INVITE THE TOWER in your grave cuts a code into your headstone. A friend in your Wi-Fi who scans the code with a phone sees your floor from above and plays against you with a finger: puts out lamps, slams doors, brings down the ceiling, reaches over the edge with a hand as big as a truck, and pulls the dead about on strings. Shoot the giant hand.
- To try things out, press \` for a console (type `help`, Tab completes), or start the game with commands: `-- "--cmd=god;give grav 2"`.
- You start with a pistol. Clear a floor and three coffins rise by the stairs, each with an upgrade: take one for free and build a way to kill. Throw enemies off the roof, cut enemies up, chain headshots or freeze enemies solid.
- Kills earn money for guns, ammo, healing, other coffins and two rounds of Pack-a-Punch. The gunsmith by the stairs has two or three attachments for every weapon, from a coffin bell to a scythe on a chain. The mystery box, with the wonder weapons, is somewhere on each floor: a coffin with a hole in the side, and you put your arm in. Hold F to go deeper, let go to pull out what you feel, and hold on while your hand feels something alive.
- From floor 3 on, what you shoot off isn't gone: a limb crawls to a grave, and goes up the tower with you. Stamp on the limb, or what climbs out of the grave is made of all the limbs.
- Floor 7 hangs from a crane on four chains, and leans to where the weight is. Two of the chains are yours to shoot.
- Every fifth floor has a boss. Zombies get tougher as you climb, but some guns can throw zombies off the roof.
- **There is a way out.** A dead boss leaves a bell by the stairs. Hit the bell twice and the tower comes down, with you running ahead of the collapse, floor by floor, down to your own grave. The higher you ring the bell, the longer the way.
- Running out of health isn't the end yet: zombies drag you to the edge by your leg. Shoot the zombies off your leg before the zombies throw you off, because then the game is over. If you fall any other way, get to the wall and in through a window, one floor down, in the dark.
- Some zombies wear what you want: a warhead that burns the city, belts of ammunition, an axe in the skull. The gravity gun throws zombies, your friends, and you.
- About half of the enemies you throw off climb back up the outside, without whatever you had shot off. Walk on into the parapet and look down.
- Enemies come in tides. First every enemy stands still and listens, and the lamps on one side go out towards you. Or ring the bell yourself and have all enemies at once: dead before the bell hangs still, and you may take one more coffin.
- Shots take off chunks, limbs and heads. Zombies that lose a leg crawl.
- Headshots do extra damage and pay more. Red crosses heal you.

## Run the game locally

Needs Docker and Node 22+. Docker builds an ARM64 image, so the image is made for Apple Silicon or ARM Linux.

```sh
./build.sh                                  # makes build/Gravescraper.app
FOR="Mac Windows Linux" ./build.sh          # all three
open build/Gravescraper.app
```

`./test.sh` runs every test, without a window.

Built with [Godot](https://godotengine.org) 4.8. Every push to `main` is built for all three systems. One player hosts, and friends connect to that player's computer: the game needs no server.

Working on the code? Read [AGENTS.md](AGENTS.md), and for the part you change the part's note in [notes/](notes/).
