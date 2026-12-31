extends RefCounted
# Every move of the game (issue 83): what the page MOVES in the grave lists (move_page.gd), and what the gravedigger teaches first (digger.gd). A new move is a line in ALL, and one line
# `hud.did("name")` where the player has done the move. A click on a line loads a situation for that move, in a new game, by commands of the console, as in trials.gd.
# [group, title, the tag on the display while the lesson runs, what to know, names under which hud.gd remembers the move (one is enough), commands, tower (0: tower 1), whether the move is
# a surprise]. A surprise stands there scratched out until the player has met the thing: the page says that there is more, and never what (the user, 2026-12-30: "dont spoil the game").
# Commands "friend": only with friends, so nothing to load. No line here names a boss, or says how a player gets out of the tower.

enum {GROUP, TITLE, TAG, KNOW, NAMES, RUNS, TOWER, SECRET}
const ALL := [
	["BASICS", "School", "[WASD] Go to the gravedigger", "A dead teacher, and the eleven moves without which nobody gets far.", ["schooled"], "school", 0, false],
	["BASICS", "Walk and look", "[WASD] Walk", "Walk with the keys, look with the mouse.", ["walk"], "god;floor 1;calm", 0, false],
	["BASICS", "Run", "[SHIFT] Run", "The ribs at the bottom left are your breath. No breath, no running, no dodging, no hitting.", ["sprint"], "god;floor 1;calm", 0, false],
	["BASICS", "Jump", "[SPACE] Jump", "Jump before something and you climb over.", ["jump"], "god;floor 1;calm", 0, false],
	["BASICS", "Climb over things", "[SPACE] Over the crate", "Crates, railings and broken windows, walking or running.", ["hurdle"], "god;floor 2;calm;wait 1;go crate", 861501, false],
	["BASICS", "Lean round a corner", "[Q] Lean left, E: right", "Look round a corner while the rest of you stays behind the wall.", ["lean"], "god;floor 2;calm;wait 1;go wall", 861501, false],
	["BASICS", "Dodge", "[C] Dodge", "One long stride the way you walk. Nothing hits you meanwhile.", ["dodge"], "god;floor 1;calm", 0, false],
	["BASICS", "Dodge in the last moment", "[C] Dodge just before the blow", "Wait until the arm comes down. The enemy falls past you, and lies before your boots.", ["sidestep"], "god;floor 1;calm;spawn walker 3", 0, false],
	["BASICS", "Doors", "[WASD] Walk into the door", "Your glove pushes the door open. Run, and your shoulder breaks through.", ["door"], "god;floor 2;calm;wait 1;go door", 0, false],
	["THE GUN", "Shoot", "[CLICK] Shoot", "Heads count most. Legs come off, too.", ["shoot"], "god;ammo;floor 1;calm;spawn walker 3", 0, false],
	["THE GUN", "Aim", "[RIGHT] Aim", "Slower on your feet, and straight where you look.", ["aim"], "god;ammo;floor 1;calm;spawn walker 3", 0, false],
	["THE GUN", "Reload", "[R] Reload", "Not with an enemy at your throat.", ["reload"], "god;ammo;floor 1;calm", 0, false],
	["THE GUN", "The other gun", "[1] First gun, 2: second gun", "The mouse wheel swaps as well.", ["swap"], "god;ammo;give rifle;floor 1;calm", 0, false],
	["THE GUN", "Hit", "[V] Hit", "Costs breath, never ammunition. Throws an enemy off balance.", ["hit"], "god;floor 1;calm;spawn walker 3", 0, false],
	["THE GUN", "Stamp", "[V] Stamp on what crawls", "What has no legs any more still has teeth.", ["crushes", "stamp"], "god;floor 1;calm;spawn crawler 3", 0, false],
	["THE GUN", "A gun out of bones", "[F] Take a bone out of a dead body", "Chest, head, legs and arms all fit somewhere. What the enemy could do, the bone can do.", ["boned"], "ammo;give bone;floor 1;calm;spawn brute;spawn runner 3", 0, true],
	["THE GUN", "A hungry gun", "[R] Feed the gun", "Kills are better food, and a dead body on the floor is free. An empty stomach bites.", ["fed the gun"], "ammo;give hungry;floor 1;calm;spawn walker 5", 0, true],
	["THE LEFT HAND", "By the throat", "[F] Take the enemy by the throat", "Your left hand is free with a small gun.", ["throat"], "god;floor 1;calm;spawn walker 4", 0, false],
	["THE LEFT HAND", "A shield", "[F] Hold the enemy before you", "Whatever comes at you hits the enemy in your fist first.", ["shield"], "god;floor 1;calm;spawn walker 7", 0, false],
	["THE LEFT HAND", "Kick the enemy off", "[V] Kick, with the enemy in your fist", "Into the others, or over the edge.", ["kick"], "god;floor 1;calm;spawn walker 4", 0, false],
	["THE LEFT HAND", "Under the chin", "[RIGHT] The gun under the chin", "Then click.", ["chin"], "god;ammo;floor 1;calm;spawn walker 4", 0, false],
	["THE LEFT HAND", "An arm as a club", "[F] Pick up an arm, V: hit", "Shoot an arm off first, or find one.", ["slap"], "god;floor 1;calm;arm walker;spawn walker 4", 0, false],
	["THE LEFT HAND", "The axe", "[F] Pull the axe out, V: chop", "Some of the dead still carry an axe in the skull.", ["cuts"], "god;floor 2;calm;wait 1;go middle;drop axe;spawn walker 5", 0, false],
	["THE LEFT HAND", "Away with that", "[V] Keep V down to put things away", "What your left hand holds goes into your belt, or on the floor.", ["stowed", "dropped club"], "god;floor 2;calm;wait 1;go middle;drop axe", 0, false],
	["THE LEFT HAND", "Throw things", "[F] Take what lies there, V: throw", "Sinks, skulls, bells, heads. Some things break, some ring, and some blow up.", ["pitched"], "god;floor 2;calm;wait 1;go middle;things;spawn walker 6", 0, false],
	["THE LEFT HAND", "Off my face", "[F] Rip the parasite off, fast", "Then watch for the right moment.", ["leech"], "ammo;floor 2;calm;wait 1;go middle;spawn host 3", 0, true],
	["THE LEFT HAND", "A bigger arm", "[F] Put on the arm of a brute", "Shove your hand in, and hit with V.", ["put on"], "god;floor 2;calm;wait 1;go middle;arm brute;spawn walker 6", 0, true],
	["THE LEFT HAND", "The slam", "[V] Keep V down with the big arm", "Jump, and slam the floor.", ["pounds"], "god;floor 2;calm;wait 1;go middle;arm brute;spawn walker 9", 0, true],
	["THE LEFT HAND", "The staff", "[F] Take the staff, V: raise", "The dead can work for you.", ["raised"], "god;floor 2;calm;wait 1;go middle;arm necromancer;spawn walker 5", 0, true],
	["THE LEFT HAND", "The doll", "[V] Keep V down, and shake the mouse", "What happens to the doll happens to the enemy whose face the doll wears.", ["doll_shaken", "doll_torn"], "god;ammo;floor 2;calm;wait 1;go middle;doll;spawn walker 6", 0, true],
	["THE LEFT HAND", "A hand gone bad", "[V] Slap the hand down", "Medicine helps. So does a knife: keep F down, and don't look away.", ["slapped hand", "sawn"], "god;ammo;floor 2;calm;wait 1;go middle;hand bad;spawn walker 4", 0, true],
	["THE LEFT HAND", "A ride", "[F] Climb onto the back of a brute", "Pull the ears to steer. Jump off in time.", ["ride"], "god;floor 2;calm;wait 1;go middle;saddle", 0, true],
	["THE EDGE", "Push enemies over", "[V] Shove the enemy over the edge", "The edge is the best gun you have.", ["shove", "tip"], "god;floor 1;calm;spawn walker 4;go edge", 0, false],
	["THE EDGE", "Look down", "[WASD] Walk on into the edge", "Lean out over the parapet. Some of the dead hold on down there.", ["lookover"], "god;floor 1;calm;go edge", 0, false],
	["THE EDGE", "Hang by one hand", "[SPACE] Over the edge", "Your left hand holds you. The gun still shoots.", ["vault", "edge"], "god;floor 1;calm;go edge", 0, false],
	["THE EDGE", "Shoot while you hang", "[CLICK] Shoot at the enemy who leans over", "Nobody expects that.", ["hangshot"], "god;ammo;floor 1;calm;spawn walker 5;wait 3;edge", 0, false],
	["THE EDGE", "Mind your hand", "[A / D] Move your hand along the edge", "Boots come down on the hand that holds you.", ["boot"], "god;ammo;floor 1;calm;spawn walker 5;wait 3;edge", 0, false],
	["THE EDGE", "Pull enemies down", "[F] Take an ankle, and pull", "While you hang, everybody up there has ankles.", ["ankle", "arm"], "god;floor 1;calm;spawn walker 5;wait 3;edge", 0, false],
	["THE EDGE", "Back up", "[SPACE] Pull yourself up", "With a crowd up there, press once more and swing over all heads.", ["climb", "swung"], "god;floor 1;calm;edge", 0, false],
	["THE EDGE", "Brake", "[WASD] W: brake at the wall while you fall", "The wall takes your gloves, and gives your life back.", ["brake"], "god;floor 10;calm;edge;fall", 0, true],
	["THE EDGE", "In through a window", "[WASD] W: brake beside a window", "And you are back in the tower, some floors down.", ["window"], "god;floor 10;calm;edge;fall", 0, true],
	["THE EDGE", "Wings", "[SPACE] Open the wings in the air", "Look down for speed and up to rise, C folds the wings. Nothing carries you back from the street.", ["glided"], "god;floor 1;calm;wait 1;go middle;wings on", 0, true],
	["THE EDGE", "Not today", "[V] Kick, F: hold on, CLICK: shoot", "The dead drag you to the edge when you lie there. Get free before the edge.", ["freed"], "floor 10;calm;wait 1;go middle;spawn walker 3;wait 4;die", 0, true],
	["THE EDGE", "The last ride", "[F] Ride the warhead down", "Nobody comes back from that ride, but the floor is won.", ["rodeo"], "god;floor 2;calm;wait 5;rodeo", 0, true],
	["THE EDGE", "To the other half", "[SPACE] Jump when the gap is small", "Run up, and wait for the wind. A little too short, and your hand gets the rim.", ["leaped"], "god;crack;wait 14", 0, true],
	["THE FLOOR", "Get well", "[WASD] Walk over the medkit", "One on every floor, for the moment when the heart turns black.", ["medkit"], "god;floor 1;calm;health -70;go medkit", 0, false],
	["THE FLOOR", "Up the stairs", "[WASD] Walk up the stairs", "Nobody left, and the next floor comes down with stairs.", ["stairs"], "god;floor 1;clear;wait 5;go stairs", 0, false],
	["THE FLOOR", "Ring the bell", "[V] Hit the bell, or shoot the bell", "Everybody comes at once. Live, and there is one coffin more.", ["bell"], "god;ammo;give rifle;floor 2;wait 1;bell", 0, false],
	["THE FLOOR", "Break things", "[CLICK] Shoot crates, doors, glass and walls", "Everything breaks. So does your cover.", ["breaks"], "god;ammo;give rifle;floor 2;calm;wait 1;go door", 0, false],
	["THE FLOOR", "Start a machine", "[F] Keep F down", "Some floors want something else than dead enemies. The arrow says where.", ["cord"], "god;floor 4;calm;wait 1;go generator", 0, false],
	["THE FLOOR", "Turn a valve", "[F] Keep F down at the wheel", "Oil in the eyes is part of the job.", ["valve"], "god;floor 3;calm;go valve", 5, true],
	["THE FLOOR", "Stop what crawls away", "[V] Stamp on the limb", "Arms and legs that nobody stops do not simply stop.", ["stamp"], "god;floor 13;calm;wait 1;go grave;spawn walker 8", 0, true],
	["THE FLOOR", "The warhead", "[F] Roll the warhead", "Then run. Behind a wall is good. Far away is better.", ["warhead"], "god;ammo;floor 2;calm;wait 1;go middle;drop nuke;spawn walker 9", 0, true],
	["THE FLOOR", "The fire hose", "[F] Take the hose from the red box", "Every floor indoors has a hose. Water pushes, puts out fires, and carries current.", ["hose"], "god;ammo;floor 2;calm;wait 1;hose;spawn walker 8", 861501, false],
	["THE FLOOR", "Ride a body", "[SPACE] Run, and jump onto a dead enemy", "Lean with A and D, brake with S. Blood is quick, and so are stairs.", ["sled"], "god;ammo;give rifle;floor 2;calm;wait 1;sled", 861501, true],
	["THE FLOOR", "Hold on", "[CLICK] Shoot a chain, and get to a post", "The floor hangs on four chains. Chains break. At a post your hand takes hold.", ["rail"], "god;ammo;give rifle;floor 7;calm;wait 14;go middle", 0, true],
	["BETWEEN THE FLOORS", "Open a coffin", "[F] Open the coffin", "One upgrade after each floor, for nothing. Upgrades like company: take what fits.", ["coffin"], "god;floor 1;clear;wait 5;go coffin", 0, false],
	["BETWEEN THE FLOORS", "Buy ammunition", "[F] Buy", "Money lies in dead enemies. Heads pay best.", ["ammo"], "god;money 9000;floor 1;clear;wait 5;go ammo", 0, false],
	["BETWEEN THE FLOORS", "Buy a gun", "[F] Buy the gun", "You carry two. The third takes the place of the gun in your hand.", ["rack"], "god;money 9000;floor 1;clear;wait 5;go gun", 0, false],
	["BETWEEN THE FLOORS", "Drink", "[F] Take the can", "A can lasts until you die once.", ["soda"], "god;money 9000;floor 2;clear;wait 5;go soda", 0, false],
	["BETWEEN THE FLOORS", "The gunsmith", "[F] Work on your gun", "Lenses, barrels, magazines, and things that nobody should sell.", ["bench"], "god;money 9000;give rifle;floor 2;clear;wait 5;go gunsmith", 0, false],
	["BETWEEN THE FLOORS", "Another way up", "[F] Choose the gravestone", "Two gravestones, two floors. One is harder, and pays for that.", ["way"], "god;floor 2;clear;wait 5;go stairs", 0, false],
	["BETWEEN THE FLOORS", "Bet with the dead", "[F] Shake the hand", "A dead hand by the stairs bets against you. Hold the bet on the next floor, and there is one coffin more.", ["bet"], "god;money 9000;floor 2;clear;wait 5;go bet", 0, false],
	["BETWEEN THE FLOORS", "The lift", "[F] Pull the lever", "The fewer stand on the deck, the faster the lift.", ["lift"], "god;ammo;give rifle 2;lift", 0, true],
	["BETWEEN THE FLOORS", "The mystery box", "[F] Put your hand in", "Deeper is better, and deeper is worse.", ["took", "got out"], "god;money 9000;floor 2;wait 1;go box", 0, false],
	["BETWEEN THE FLOORS", "The Black Forge", "[F] Give the machine your gun", "The gun comes back angrier.", ["forge"], "god;money 90000;give rifle;floor 8;calm;wait 1;go press", 0, false],
	["BETWEEN THE FLOORS", "Your pockets", "[3] Use what is in the first pocket", "Two pockets, on 3 and 4. New things come the higher you get.", ["pocket"], "god;give drone;floor 2;calm;wait 1;go middle;spawn walker 6", 0, false],
	["STRANGE THINGS", "A coffin with legs", "[F] Climb in", "Every lever does something you will like.", ["suit"], "god;floor 5;calm;wait 1;go middle;ride empty", 0, true],
	["STRANGE THINGS", "Hands off", "[RIGHT] Grab, CLICK: throw", "Also straight down, to kick yourself up.", ["fling"], "god;ammo;give grav;floor 2;calm;wait 1;go middle;spawn walker 6", 0, true],
	["STRANGE THINGS", "Two ends", "[CLICK] Tap: the other end, hold: pull", "Tie an enemy to an enemy, and kick one over the edge.", ["roped"], "god;ammo;give hangman;floor 13;calm;wait 1;go middle;spawn walker 5", 0, true],
	["STRANGE THINGS", "The last hook", "[F] When the claw glints", "One chance, on the way down.", ["hook"], "god;floor 10;calm;give hook;edge;fall", 0, true],
	["STRANGE THINGS", "A tunnel", "[WASD] Walk in", "Up or down. The one who dug the tunnel may be home.", ["tunnel"], "god;ammo;worm floor;worm", 0, true],
	["TOGETHER", "Talk", "[B] Keep B down and talk", "Switch VOICES on, on the page SOUND. Your friend hears you from where you stand.", ["talked"], "friend", 0, false],
	["TOGETHER", "Get a friend up", "[WASD] Stand beside your friend", "Stay there until your friend stands.", ["helped"], "friend", 0, false],
	["TOGETHER", "Play on when you are dead", "[RIGHT] Hold the enemies near your body fast", "With friends: when you have fallen off the tower you walk on inside an enemy. Three saves, and you climb out of a grave.", ["soul"], "ammo;give rifle;floor 2;calm;spawn walker 7;wait 5;soul", 0, true],
	["TOGETHER", "By the wrist", "[F] Take your friend by the wrist", "When your friend hangs over the edge.", ["wrist"], "friend", 0, false],
	["TOGETHER", "Ring your bell", "[F] Pull the cord", "In the cemetery: ready. Bones and earth fly until all bells ring.", ["cord bell"], "friend", 0, false],
]

static var now := -1 # which lesson runs. Outlives the new game

static func tower(i: int) -> int:
	return maxi(ALL[i][TOWER], 1)

# Whether the player has done the move at least once, in any game.
static func knows(hud: CanvasLayer, i: int) -> bool:
	return ALL[i][NAMES].any(func(what: String) -> bool: return hud.learnt(what) > 0)

# Whether the player has done what the lesson wants, since the lesson stands ready (in ms).
static func done(hud: CanvasLayer, ready := 0) -> bool:
	return ALL[now][NAMES].any(func(what: String) -> bool: return hud.did_at.get(what, -1) > ready)

static func groups() -> Array[String]:
	var found: Array[String] = []
	for of: Array in ALL:
		if of[GROUP] not in found:
			found.append(of[GROUP])
	return found

# The next lesson that the player hasn't done and may see, in the order of the page, or -1.
static func next_after(hud: CanvasLayer, i: int) -> int:
	for k in ALL.size():
		var at := (i + 1 + k) % ALL.size()
		if at != i and not knows(hud, at) and not ALL[at][SECRET] and ALL[at][RUNS] != "friend":
			return at
	return -1
