extends RefCounted
# Things to try: every change that waits for the user's verdict, each as a situation that one click puts the player into (trial_page.gd shows the list). A new
# thing to try is a line in ALL and nothing else. The suite `trials` starts every line once.
# [issue (0: none), group, title, commands of the console, tower (0: tower 1), what to do and what to look for]
# The commands run one after the other in a new game, and `wait 3` waits three seconds. `floor` comes before `calm` and `go`. Commands like `god`
# switch on and off, so only once. "" starts in the menu, and "friend" starts nothing, because the player needs a friend for that: the page only takes the verdict.

const ALL := [
	[51, "TONIGHT", "The start of the game", "arrive", 0, "Touch nothing first, then again with F to let go and Space held to skip. Is 30 seconds too long? Once in a sitting, or more often?"],
	[53, "TONIGHT", "The writing in the grave", "", 0, "Read PLAY WITH FRIENDS and JOIN WITH A COPIED CODE. No twig and no grass stands in front of a letter."],
	[52, "TONIGHT", "A report for bugs and crashes", "", 0, "Press PROBLEM? SAVE A REPORT on the right wall. Finder shows one zip in Downloads. Then type crash in the console and start the game again: the button asks whether the game crashed."],
	[54, "TONIGHT", "The gunsmith's wall", "god;money 90000;floor 2;give rifle;clear;wait 4;go gunsmith", 0, "The special attachments hang there alone, without the whole gun. Put one on the gun: the attachment leaves the wall."],
	[67, "TONIGHT", "An attachment is bought once", "god;money 90000;floor 2;give rifle;clear;wait 4;go gunsmith", 0, "Buy a part, put another part in the same place, then take the first part again. The first part costs nothing any more, also on the next floor."],
	[55, "TONIGHT", "Out of the game and back", "god;fps;floor 2;calm", 0, "Go to another app and come back, a few times. The picture is sharp at once, and the frames are as many as before."],
	[56, "TONIGHT", "Doors hold still", "god;floor 2;calm;go door", 861501, "Stare at the door, then look around slowly. Nothing on the door changes or flickers."],
	[56, "TONIGHT", "Beams and walls hold still", "god;floor 2;calm;go wall", 861501, "Look along the beams on the walls and up to the ceiling. Nothing changes or flickers, and there are no bright dots."],
	[56, "TONIGHT", "The ceiling of the club", "god;floor 4;calm;go 12 9 0", 861501, "Look up and around. No bright dots on the ceiling or on the upper walls."],
	[57, "TONIGHT", "The next floor breaks too", "god;ammo;give rifle 2;floor 1;clear;wait 6;go stairs", 861501, "Go up the stairs, but stay on the steps, and shoot at windows, walls and doors up there. Everything breaks, and is still broken when you arrive."],
	[58, "TONIGHT", "Frames on a cleared floor", "god;fps;floor 2;clear;wait 5;go stairs", 861501, "Look over the coffins, at the stairs, then stand at the foot of the stairs. The counter stays near 120."],
	[58, "TONIGHT", "Frames in the cleared club", "god;fps;floor 4;clear;wait 5;go coffin", 861501, "Look at the coffins, then down the long shiny floor. The counter stays near 120."],
	[59, "TONIGHT", "No endless money", "god;ammo;give minigun 2;floor 4", 861501, "Start no generator and keep killing. After as many enemies as the floor usually has, a kill pays nothing."],
	[60, "TONIGHT", "Blood on the Pack-a-Punch", "god;ammo;give sawed;floor 4;calm;go press;spawn walker 6", 861501, "Shoot enemies in front of the machine. The blood lands in the opening or on the frame, never in the air."],
	[61, "TONIGHT", "Doorways break", "god;ammo;give minigun 2;floor 4;calm;go door", 861501, "Shoot at the stone over the door, then shoot away the wall beside. The doorway breaks block by block, and falls with the wall, door and all."],
	[61, "TONIGHT", "Window frames break", "god;ammo;give rifle;floor 4;calm;go window", 861501, "Shoot through a post between two windows. The post, the beam over the post and the glass fall, and the beam further on stays up."],
	[62, "TONIGHT", "Walls against the packed pistol", "god;ammo;give pistol 1;floor 4;calm;go wall", 861501, "Shoot at one place of the wall. The wall holds about 100 shots, some 19 seconds. Long enough?"],
	[62, "TONIGHT", "Walls against buckshot", "god;ammo;give sawed 1;floor 4;calm;go wall", 861501, "Go close and shoot at one place. The wall is open after about five seconds, and blocks fly with every shot. Too quick?"],
	[63, "TONIGHT", "Blood falls with the wall", "god;ammo;give sawed 2;floor 4;calm;go wall;spawn walker 6", 861501, "Get blood on a wall, then shoot that wall away from close by. The blood goes with the wall, and none hangs in the air."],
	[64, "TONIGHT", "What hangs on a wall falls", "god;ammo;give minigun 2;floor 4;calm;go wall", 861501, "Shoot away walls with tape, neon tubes, signs and lamps. All of that falls with the wall."],
	[65, "TONIGHT", "Enemies come up the walkways", "god;see;floor 3;go walkway;spawn walker 12;spawn brute", 861501, "Stay up there. The enemies come up the ramps without getting stuck."],
	[71, "TONIGHT", "Enemies in a narrow place", "god;see;floor 9;go 25 1 180;spawn walker 15", 967332, "Stay there and look down the strip to the Pack-a-Punch. The enemies walk around the machine, and no enemy stands still in front of the machine."],
	[71, "TONIGHT", "Posts on the crane's floor", "god;see;floor 7;spawn walker 15", 0, "Walk away from the enemies across the floor. The enemies go around the thin posts, and no enemy stands still against a post."],
	[69, "TONIGHT", "The iron coffin in the rain", "god;sky storm;ride;wait 6;spawn walker 8", 0, "Look through the glass. You see every enemy in time, and the drops run off quickly."],
	[75, "TONIGHT", "Rain", "god;floor 1;calm;sky rain", 0, "Look at the floor, a wall, a puddle and your gun. Drops hit in small hard splashes, with rings in the puddles, and none fall under a roof."],
	[70, "TONIGHT", "The painted target", "god;floor 2;give rifle;clear;wait 4;go target", 0, "Walk around the target and look at the face. The paint never flickers, and nothing turns black."],
	[72, "TONIGHT", "The staff you leave behind", "god;floor 2;arm necromancer;clear;wait 5;go stairs", 0, "Leave the staff where the staff is and go up. The arrow to the staff is gone on the next floor."],
	[73, "TONIGHT", "The climber's lightning", "god;ammo;give rifle 2;floor 10", 967332, "Below half of the health marks light up around you, and a second later lightning hits every mark. Time enough to get out? The antenna in the head can be shot off."],
	[74, "TONIGHT", "The boss of floor 10", "health 250;give rifle 1;give sawed 1;floor 10", 967332, "Fight the boss without god. Is the fight long enough, and does the end feel earned?"],
	[0, "LOOKS", "Mirrors on shiny floors", "god;floor 4;calm;go 12 9 0", 861501, "Walk about slowly. Lamps, walls and enemies show in the shiny floor and hold still there."],
	[0, "LOOKS", "KABOOM along the walls", "god;floor 4;calm;spawn walker 8;drop nuke", 861501, "Shoot the warhead. The wave runs along the walls and rolls over the roof. Is the KABOOM as good as before?"],
	[0, "LOOKS", "Every fire looks different", "god;ammo;give smg 2;give revolver", 0, "Shoot both guns, then hold still. Fire, smoke and shells differ, and a hot barrel smokes on."],
	[0, "LOOKS", "A gun after a long fight", "god;ammo;give smg;sky rain;spawn walker 8", 0, "Fire a long burst and look at the barrel. The barrel glows and cools, and blood and rain stay on the gun. Enough, or too much?"],
	[0, "LOOKS", "Blood on all of you", "god;ammo;give sawed;floor 2;spawn walker 8", 0, "Kill enemies right in front of you, then look down. Stains on sleeves, trousers and boots, which turn brown and wear off."],
	[0, "LOOKS", "Faces and skin", "god;ammo;floor 1;calm;spawn walker 6;spawn runner 4;spawn spitter 2", 0, "Let the enemies come close. No two mouths are alike. Can you still tell the kinds of enemies apart from far off?"],
	[0, "LOOKS", "A boss loses the face", "god;ammo;give rifle 2;floor 5", 0, "Shoot at the head for a long time. A piece goes for good at two thirds and at one third of the health."],
	[0, "LOOKS", "Lightning", "god;floor 1;calm;sky storm;wait 2;bolt;wait 6;bolt near", 0, "First a bolt far away, then a bolt on your own roof. Is the near bolt dramatic enough?"],
	[0, "LOOKS", "Stars", "god;floor 1;calm;sky clear;sky star", 0, "Look up. The stars hold still, and now and then a shooting star crosses the sky. Often enough?"],
	[0, "LOOKS", "Black ice", "god;ammo;give ice;floor 1;calm;spawn walker 5", 0, "Spray the floor in front of the enemies. The ice is cracked and mirrors the lamps, and enemies slip."],
	[0, "FIGHTS", "A tide", "god;ammo;give rifle 1;floor 2;wait 4;tide", 0, "The quiet, the lamps that go out, then all enemies from the dark side. Does the quiet frighten you?"],
	[0, "FIGHTS", "A false alarm", "god;ammo;give rifle 1;floor 4;wait 4;feint", 0, "The lamps come back and nobody is there. Seconds later the real tide comes."],
	[0, "FIGHTS", "A brute with company", "god;ammo;give rifle 1;floor 6;wait 4;brute", 0, "A tide with a brute in the middle of the other enemies."],
	[0, "FIGHTS", "The last enemy", "god;ammo;floor 2;wait 4;last", 0, "The last enemy screams, grows and runs at you. Is that a good end for a floor?"],
	[0, "FIGHTS", "Enemies over the stairs", "god;floor 2;clear;wait 4;go stairs;above", 0, "Listen, then look up through the hole. Steps, a hand, then a face. The enemies up there wait for you."],
	[0, "FIGHTS", "Generators and the current", "god;floor 4;calm;go generator;shock", 0, "Every enemy near the generator shakes for four seconds and falls over like a board when you run into the enemy. Too strong?"],
	[0, "FIGHTS", "Friendly zombies", "god;floor 2;calm;raise;spawn walker 8", 0, "Three zombies with green light fight for you, and climb the stairs with you. Strong enough, or too strong?"],
	[0, "FIGHTS", "The warhead on a back", "floor 2;calm;carry bomb", 0, "Shoot the warhead early, or kill the convict without hitting the warhead. Too harsh?"],
	[0, "FIGHTS", "Belts and a crate", "floor 2;calm;carry ammo", 0, "A clean head shot leaves all of the ammo. A hit in the belts sets the bullets off."],
	[0, "FIGHTS", "The rest of the dead", "god;ammo;give sawed;floor 3;calm;spawn heap 16", 0, "Shoot the heap in two from the side, and step aside when the feet drum. Scary enough?"],
	[0, "FIGHTS", "Horde on the wall", "god;ammo;give minigun 2;floor 16;wait 4;horde", 0, "Look down over the edge. Thousands climb the outside of the tower."],
	[0, "FIGHTS", "A sidestep", "god;floor 2;calm;spawn runner 2", 0, "Press C just before the arm of the runner comes down. The runner goes on without you."],
	[0, "YOUR HANDS", "An enemy by the throat", "god;ammo;floor 2;calm;spawn walker 4", 0, "Press F right in front of an enemy and shoot past the ear. The other enemies tear up your shield. Do you see enough?"],
	[0, "YOUR HANDS", "Big guns in one hand", "god;ammo;give minigun;give rifle;floor 2;calm;spawn walker 4", 0, "Take an enemy by the throat and fire both guns. The rifle climbs, and the minigun hangs down."],
	[0, "YOUR HANDS", "The arm of a brute", "god;floor 2;calm;arm brute;spawn walker 6", 0, "F takes the arm. V hits, and V held down slams the floor. Too strong? Does the arm hide too much?"],
	[0, "YOUR HANDS", "The axe", "god;floor 2;calm;drop axe;spawn walker 5", 0, "F takes the axe, V hits, and V held down puts the axe away. Does the axe feel right?"],
	[0, "YOUR HANDS", "The staff", "god;floor 2;calm;arm necromancer;spawn walker 8", 0, "F takes the staff, and V raises three friendly zombies."],
	[0, "YOUR HANDS", "The scythe on a chain", "god;give scythe;give tether;floor 2;calm;spawn walker 6", 0, "Right click throws the scythe. You can only turn a little until the scythe is back. Too tight?"],
	[0, "YOUR HANDS", "Bow and crossbow", "god;ammo;give bow;give crossbow;floor 2;calm;spawn walker 8", 0, "Pin enemies to walls and get the arrows back. Strong enough for the price?"],
	[0, "YOUR HANDS", "The gravity gun and a jump", "god;ammo;give grav;floor 2;calm;spawn walker 6", 0, "Run at the enemies, look at your boots and click. You fly over the heads and come down hard."],
	[0, "THE EDGE", "Hanging from the edge", "health 200;floor 2;calm;spawn walker 5;wait 3;edge", 0, "Shoot up, move with A and D, pull at a boot with F, and swing up with Space. Fair, or too much at once?"],
	[0, "THE EDGE", "The hand catches the ledge", "god;floor 4;calm;edge", 0, "Take your hands off the keys. Your hand grabs the stone, and you look down past your boots. Too long, too short?"],
	[0, "THE EDGE", "The zipline hook", "god;floor 4;calm;give hook;edge;wait 2;fall", 0, "Press 3 while you fall. The rope yanks you up and over the edge. High enough?"],
	[0, "THE EDGE", "Enemies climb back up", "god;ammo;floor 2;calm;thrown 20;go edge", 0, "Walk into the parapet and keep W down. A column of enemies climbs up at you."],
	[0, "THE EDGE", "Dragged away", "floor 3;calm;spawn walker 3;wait 3;die", 0, "Shoot the enemy that has your leg, kick with V, hold on with F. Do you always know what to do?"],
	[0, "THE EDGE", "The long fall", "floor 6;calm;wait 1;edge;fall", 0, "W to the wall, hold F to brake, and in through a window. The floor below is dark."],
	[0, "THE BOX", "Feel what is in the box", "god;floor 3;calm;box steel", 0, "Hold F until something touches your hand, then let go. Do you know what you touch before you see the thing?"],
	[0, "THE BOX", "Something alive in the box", "floor 4;calm;box warm", 861501, "Keep holding F until the living thing is gone. Try once more and let go early: the living thing bites."],
	[0, "THE BOX", "The box holds a breath", "floor 4;calm;box breath", 861501, "Let go of F at once when every sound stops."],
	[0, "THE BOX", "What comes out of the box", "god;floor 4;calm;box whole", 861501, "Keep the hand in too long. The thing bites, and comes out after your arm."],
	[0, "FLOORS", "The end of a floor", "god;money 90000;floor 2;clear;wait 5;go stairs", 0, "Coffins, shovel, pocket item and sodas stand in an arc before the stairs. Near enough, far enough?"],
	[0, "FLOORS", "A soda out of the machine", "god;money 90000;floor 2;clear;wait 5;go soda", 0, "Buy a can and watch your left hand. Is the pace right?"],
	[0, "FLOORS", "The floor on the crane", "god;ammo;give rifle;floor 7", 0, "Wait until the crane lifts the floor, then lure the enemies to one side. Does the leaning floor make you dizzy?"],
	[0, "FLOORS", "A floor in the dark", "god;floor 3;calm;spawn walker 8;wait 3;kill;floor 4;back 3", 0, "Your dead lie where the dead fell, and get up again in twos and threes. Dark enough, or too dark?"],
	[0, "FLOORS", "The ring of the drill", "god;ammo;give minigun 2;floor 6;go generator", 739637, "Stand in the ring until the bar is full. New enemies keep coming. Fun, or a chore?"],
	[0, "FLOORS", "The way down", "god;floor 5;ring 5", 0, "Run down through your floors to where the light comes up, and out at the front. Is the way clear, and tense?"],
	[0, "FLOORS", "The skyscraper falls", "god;floor 1;calm;topple", 0, "Look out of the tower. The tower next door leans, and falls past the floor."],
	[0, "FLOORS", "The Butcher", "god;ammo;give rifle 2;give minigun 2;floor 20", 0, "Fight the boss, also once without god. Too much health, or too little?"],
	[0, "FLOORS", "The Choir", "god;ammo;give rifle 2;give minigun 2;floor 15", 0, "Fight the boss, also once without god. Which of the four bosses is weakest?"],
	[0, "POCKETS", "The Apache", "god;give apache;floor 2;calm;spawn walker 10;spawn host 3", 0, "Press 3. The Apache shoots parasites first. Do too many parasites still get through?"],
	[0, "POCKETS", "Drone and kamikaze", "god;give drone;give kamikaze;floor 2;calm;spawn walker 10", 0, "Press 3 and 4. Is each drone worth the price?"],
	[0, "POCKETS", "Grave and Judgement", "god;give pit;give judge;floor 2;calm;spawn walker 12", 0, "Press 3 and 4 with enemies near. Is each item worth the price?"],
	[0, "POCKETS", "The coffin crushes an enemy", "god;floor 2;calm;ride;wait 6;spawn walker 6;spawn brute", 0, "Hold the right mouse button close to an enemy. C runs down the brute. Is the coffin heavy enough?"],
	[0, "POCKETS", "The flare", "god;give apache;floor 2;calm", 0, "Press 3 and look at the flare in the hand and on the floor. Does the flare look real?"],
	[0, "SOUND", "Empty shells", "god;ammo;give sawed;give minigun;floor 1;calm", 0, "Shoot on stone and look down. The shells ring where the shells land, and each size sounds different."],
	[0, "SOUND", "Rooms fly past", "floor 6;calm;wait 1;edge;fall", 0, "You hear the rooms fly past, then glass, then nothing at all."],
	[0, "SOUND", "The tower behind you", "god;floor 5;ring 5", 0, "Run and listen. You hear how close the falling tower is, and a warning before a slab lands."],
	[0, "SOUND", "Hands of the tower", "god;floor 1;calm;haunt slap", 2, "Every trap has a warning of the trap's own, and the stone hand breaks as you shoot the hand."],
	[68, "FRIENDS", "Play without UPnP", "friend", 0, "Host with UPnP turned off in the router, and let a friend join with the code. The friend gets in."],
	[0, "FRIENDS", "A friend by the wrist", "friend", 0, "One of you goes over the edge, the other presses F there. Hammer F to pull."],
	[0, "FRIENDS", "A friend joins in the middle", "friend", 0, "A friend joins during a tide, a bell or a power cut, and sees the same floor as you."],
	[0, "FRIENDS", "A phone as the tower", "friend", 0, "Choose INVITE THE TOWER in the grave and scan the code. Does the phone show the floor, and does each trap work?"],
]

const FILE := "user://trials.cfg" # the verdicts, for Claude Code to read (notes/trials.md)
const MARKS := {good = Color("ffc84a"), bad = Color("e2452f"), skip = Color("6d8ea3")}

static var now := -1 # the thing the player tries right now, also while the game starts anew
static var file := FILE # the suites have a separate file
static var marks: ConfigFile

static func all_marks() -> ConfigFile:
	if not marks:
		marks = ConfigFile.new()
		marks.load(file) # missing before the first verdict
	return marks

static func mark_of(i: int) -> String:
	return all_marks().get_value(ALL[i][2], "mark", "")

static func words_of(i: int) -> String:
	return all_marks().get_value(ALL[i][2], "words", "")

# The verdict stays under the title, with everything Claude Code needs to know.
static func judge(i: int, verdict: String, words: String, version: String) -> void:
	var of: Array = ALL[i]
	var about := {mark = verdict, words = words, issue = of[0], when = Time.get_datetime_string_from_system(false, true), version = version, commands = of[3], tower = tower(i)}
	for key: String in about:
		all_marks().set_value(of[2], key, about[key])
	marks.save(file)

static func tower(i: int) -> int:
	return ALL[i][4] if ALL[i][4] > 0 else 1

# The next thing without a verdict, from there on and then from the top, or -1.
static func next_after(i: int) -> int:
	for k in ALL.size():
		var at := (i + 1 + k) % ALL.size()
		if mark_of(at) == "":
			return at
	return -1

static func groups() -> Array[String]:
	var found: Array[String] = []
	for of: Array in ALL:
		if of[1] not in found:
			found.append(of[1])
	return found
