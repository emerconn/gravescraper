---
paths:
  - "game/carrier.gd"
  - "game/gear.gd"
  - "game/warhead.gd"
  - "game/belts.gd"
  - "game/axe.gd"
  - "game/prize.gd"
---

# Those who wear what you want: the warhead, the belts, the axe, and what sticks in a boss

- **They wear what you want** (`carrier.gd`; the user: no floating cubes, nothing that looks like an arcade machine). Whatever you could want from a fight is on somebody who's coming for you, as real blocks: you know him from across the floor by his shape, then by his light, then by his sound, never by a name or an icon. On two of every three ordinary floors, but never on the first, one of three comes, in the middle of a crowd: `who` works out from the tower which, and the warhead is always among the first two. Whoever has never met one (`gentle`, remembered as `carrier`) gets a single one on the first four floors, on floor 2 and not the warhead (`brings`): you have to know that what they wear can be shot before one of them dives at you. The warhead comes near the head of the last tide but one, with company (`HEAD`, `COMPANY`): from the shot to the fire it's five seconds, so with nobody still to come there'd be nothing to keep the bang for. On a floor where they never stop coming, whoever is nearly out of bullets is sent the one with the belts (`helps`). He's a walker or a runner with a `look` beyond the usual (`GUISES` in `bodies.gd`) that `brings` something: then he has a `gear` whose pieces come after his own (11 and up), marked `gear`, so shots find them. Whoever comes back without it (raised, remembered) only has the look. They come AT you, and count like anybody else. A new one is a guise, a line in `WHO`, a branch in each function of `gear.gd`, and what it becomes in `lays`.
  - **The convict** has to be the tensest second of the floor, not a delivery (`runs_at_you`): from a few steps off he dives at your feet with the bomb over his head and beats it on the floor three times (`BEAT`), and then it cracks in your face. The first blow already splits it (`split`: it leaks and glows), and from then on it's no KABOOM any more, whoever hits it. What helps is a shot in the head, V, his throat, a wall or a dodge. Walking backwards isn't enough. Whatever throws him off his stride goes through `spoil`, and he has to come again. A claw just before doesn't save you from the bang, a dodge does, and nobody pays you for it.
  - **The warhead** (`warhead.gd`): hit it before that and its motor lights, and it screams off over the roofs with him still chained to it, because the KABOOM is a nuke at the edge of the city and has to get there. `flash` then calls `kaboom` with that way, and nothing about its times may change. Kill him without hitting it and it's yours: it rolls, V kicks it, F rolls it, the gravity gun throws it, a rocket sets it off and an exploding bullet doesn't (`TOUGH`). Over the edge it goes off in the street, and left behind on a cleared floor it goes off under you, which only shakes you. It comes with the thickest crowd of the floor, and brings some more on the first three (`gather`), or it would burn nobody. `busy` keeps two from going off at once.
  - **Fire** gets into what they wear (`ticks`): a soldier's belts go off, and a convict gets a `fuse`, which also burns on when it has fallen off him.
  - **The belts** (`belts.gd`): a head shot leaves all of it on the floor, a hit on them, fire or blowing him apart sets them off (`Cookoff`, the same on every machine from one seed) and leaves half. Everybody takes their own.
  - **The axe** (`axe.gd`, `me.axe`): F pulls it out of him, V swings it, and each living body takes a piece out of the blade until it breaks in the last one (`LASTS`). No clock and no bar: you see how much is left. It chops what's in its way (`chop`): doors off their hinges, crates and windows for nothing, and stone costs a piece. It never goes through a wall. It has the lowest rank in `holds.gd`, so whatever else needs your left hand gets it, and the axe waits in your belt and comes back by itself. V kept down puts it there, and kept down again takes it out (`stows`, `draws`, and `v` in `player.gd`; the user). You hold it with its edge away from you, like anybody (`REST`): once it showed you its broad side, and the user found that unreal. If two of you pull at the same one, whoever leads says who has it (`wants_skull`).
  - **What a boss wears** (`prize.gd`): a wonder weapon nobody has, in plain view from the first second, where you look at it the whole fight: in the eye or the skull of the giants, which always face you, and much too big there. Only the last change tears it loose. There's one for all of you: whoever leads decides who has it (`wants`, `give`). If your hands are full, the gun you give up for it stands there in its place, as you left it, and F swaps them back (`stands`): one press may never cost anybody their best gun. What it had swallowed is a heap of ammo where it dies.
  - What lies about is in `loose`, by the tag of whoever had it, and stays until you climb on (`leave`): nothing blinks away. What stands in a crate or in the roof falls when that breaks (`holds` in `axe.gd`). With friends, whatever takes it off him has to use his tag and tell which pieces are gone (`unload` in `coop.gd`), or there's a second one left on the dead man, and it goes off.

## Files

| File | What it does |
|---|---|
| `game/carrier.gd` | Those who wear what you want: who comes on which floor, what lies about of it afterwards, and what friends are told. |
| `game/gear.gd` | What each of them has on him while he lives: the pieces it's made of, what he does with it (the convict's dive), what a hit or fire does to it. |
| `game/warhead.gd` | The warhead: on a back, rolling about, taking off, going over the edge, and the fire that comes up from the street. |
| `game/belts.gd` | The dead soldier's belts and crate, the heap they make on the floor, and two seconds of them going off. |
| `game/axe.gd` | The executioner's axe: out of his skull, in your left hand, what it chops, and how it wears down. |
| `game/prize.gd` | The wonder weapon that sticks in a boss until its last change, and the gun you leave there for it. |
