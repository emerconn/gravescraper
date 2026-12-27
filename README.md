# Gravescraper

A zombie shooter in the browser. Fight your way up an endless tower with no ceiling: clear a floor, and the next one drops in above you.

**Play: https://emerconn.com/gravescraper/** (desktop, needs a mouse and keyboard)

- Every run is a new tower, generated from a seed. The death screen shows it; add `?seed=123456` to the address to replay or share one.
- WASD to move, mouse to aim, left click to shoot, right click to aim down sights, Shift to sprint, C to dodge, V to hit with your gun (and to kick or stamp on what crawls), Space to jump, R to reload, Q and E to lean (around a corner, or out over the edge), 1 and 2 for your guns, 3 and 4 for what's in your pockets (drones, an Apache, a walking iron coffin), G for some attachments, hold the left button to draw a bow, F to buy, to grab one of them by the throat (V kicks him off, F lets go, right click puts your gun under his chin), to shove your hand into a brute's arm you've shot off (V hits with it, keep it down to pound the floor), and to rip off what sits on your face. A tap of F takes, and F kept down puts away what's in your left hand. Esc to pause.
- A hard blow takes you over the edge of the tower, or Space against the parapet. You hang there by one hand and shoot with the other: Space pulls you up, or swings you up over their heads boots first if they're waiting for you, A and D take your hand away from their boots, F takes a lifted boot by the ankle and pulls its owner past you, V kicks him off your leg. A friend takes your wrist with F.
- Up to four play together: press Esc, then PLAY WITH FRIENDS, and send the link it copies. Everybody has their own money, guns and upgrades. Whoever goes down can be helped up by standing next to them.
- **Somebody can be the tower.** INVITE THE TOWER in your grave cuts a code into your headstone. Whoever scans it with a phone sees your floor from above and plays against you with a finger: puts out lamps, slams doors, brings down the ceiling, reaches over the edge with a hand as big as a truck, and pulls the dead about on strings. Shoot that hand.
- To try things out, press \` for a console (type `help`, Tab completes), or put commands in the address: `?cmd=god;give grav 2`.
- You start with a pistol. Clear a floor and three coffins rise by the stairs, each with an upgrade: take one for free and build a way to kill. Throw them off the roof, cut them up, chain headshots or freeze them solid.
- Kills earn money for guns, ammo, healing, other coffins and two rounds of Pack-a-Punch. The gunsmith by the stairs has two or three attachments for every weapon, from a coffin bell to a scythe on a chain. The mystery box, with its wonder weapons, is somewhere on each floor: a coffin with a hole in it, and you put your arm in. Hold F to go deeper, let go to pull out what you feel, and hold on while it's something alive.
- From floor 3 on, what you shoot off isn't gone: it crawls to a grave, and goes up the tower with you. Stamp on it, or what climbs out is made of all of it.
- Floor 7 hangs from a crane on four chains, and leans to where the weight is. Two of the chains are yours to shoot.
- Every fifth floor has a boss. Zombies get tougher as you climb, but some guns can throw them off the roof.
- **There is a way out.** A dead boss leaves its bell by the stairs. Hit it twice and the tower comes down, with you running ahead of it, floor by floor, down to your own grave. The higher you ring it, the longer the way.
- Running out of health isn't the end yet: they drag you to the edge by your leg. Shoot them off it, or fall past your own floors and get in through a window, one floor down, in the dark.
- Some of them wear what you want: a warhead that burns the city, belts of ammunition, an axe in the skull. The gravity gun throws them, your friends, and you.
- About half of those you throw off climb back up the outside, without whatever you had shot off them. Walk on into the parapet and look down.
- They come in tides. First everybody stands still and listens, and the lamps on one side go out towards you. Or ring the bell yourself and have all of them at once: dead before it hangs still, and you may take one more coffin.
- Shots take off chunks, limbs and heads. Zombies that lose a leg crawl.
- Headshots do extra damage and pay more. Red crosses heal you.

## Run it locally

Needs Docker and Node 22+. Docker builds an ARM64 image, so it is made for Apple Silicon or ARM Linux.

```sh
./build.sh                                            # export the game to build/
npx wrangler@4.177.0 dev -c web/wrangler.jsonc        # then open http://localhost:8000/gravescraper/
```

`./test.sh` runs every test against a fresh build. It also needs Chrome.

Built with [Godot](https://godotengine.org) 4.8. Every push to `main` is published to Cloudflare.

Working on the code? Read [AGENTS.md](AGENTS.md), and for the part you change its note in [notes/](notes/).
