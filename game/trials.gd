extends RefCounted
# Things to try: every change that waits for the user's verdict, each as a situation that one click puts the player into (trial_page.gd shows the list). A new
# thing to try is a line in ALL and nothing else. The suites `trials`, `trials2` and `trials3` start every line once.
# [issue (0: none), group, title, commands of the console, tower (0: tower 1), what to do and what to look for]
# The commands run one after the other in a new game, and `wait 3` waits three seconds. `floor` comes before `calm` and `go`. Commands like `god`
# switch on and off, so only once. "" starts in the menu, and "friend" starts nothing, because the player needs a friend for that: the page only takes the verdict.

const ALL := [
	[0, "TODAY", "Burn three roots in the gardens", "god;ammo;give smg 1;floor 13;calm;go job", 26, "Take a torch out of the drum with F, shoot the arms of a root short, and throw the torch with V. A wet root only hisses. Do the roots feel alive? Enough time before the arms grow back?"],
	[0, "TODAY", "The plant that eats the dead", "god;ammo;give smg 1;floor 2;go job;spawn walker 6", 13, "Shoot the heads while the heads are open. Every meal heals the plant. Or throw a gas bottle from a heater into an open mouth. Scary enough? Do you see when a head is soft?"],
	[0, "TODAY", "Cold drawers in the morgue", "god;ammo;give smg 1;floor 2;go job", 11, "Wait until a drawer opens, slam the drawer with F or V while the body climbs out, then keep F down to turn the handle. Enough time to get there? Does the drawer feel heavy?"],
	[0, "TODAY", "Bury the dead in open graves", "god;ammo;give sawed;floor 11;calm;go 12 6 90;spawn walker 9", 11, "Kick, throw or blast an enemy near a grave: the enemy falls in and the earth slides in. F rolls a dead body in. Four graves, then the end. Real enough? Too easy, or right?"],
	[0, "TODAY", "A wall of skulls, three missing", "god;ammo;give rifle;floor 2;go 10 15 90", 7, "Two skulls with burning eyes lie about, and an enemy wears the third over the head. F takes a skull and puts the skull into the wall, or V throws. Frightening enough when the eyes light up?"],
	[0, "TODAY", "Hang five enemies", "god;ammo;floor 3;calm;go 17 8 -180;spawn walker 9", 8, "Stand behind a trapdoor, let an enemy walk onto the trapdoor, then F at the lever, or shoot the lever. Watch the jerk and the kicking. Is five right? Is the trapdoor ready again soon enough?"],
	[0, "TODAY", "Drop a scaffold on the crowd", "god;ammo;give rifle 1;floor 11;calm;go job;spawn walker 9", 69, "Shoot two of the striped supports, and the scaffold leans. Wait until the display counts a crowd below, break the last support, and get out. Heavy enough? Enough time to get away?"],
	[0, "TODAY", "Three boilers burst", "god;ammo;give rifle 1;floor 2;calm;go job;spawn walker 9", 6, "Keep F down at the wheel until the needle is in the red, then run: five seconds. Lead the enemies to the boiler. Then the other two boilers. Frightening? Big enough?"],
	[0, "TODAY", "Light the flare", "god;ammo;give rifle 1;floor 3;calm;go job;spawn walker 9", 2, "Open both gas wheels with F, follow the arrows, then shoot the burner at the top of the stack. Watch the fire, the burning drops, and the stack that falls off the tower. Real enough?"],
	[0, "TODAY", "Things on the floor shine", "god;ammo;floor 2;calm;go middle;arm brute;arm necromancer;doll", 0, "A band of light runs over the arm, the staff and the doll every two seconds, and over chairs and bottles near you. Easy to find now? Too much, or right?"],
	[84, "TODAY", "The wings rot and fall off", "god;ammo;floor 1;sky clear;calm;go middle;wings rotten", 0, "Fly, or wait 20 seconds: both wings tear off your back, fall and lie there, and a notice says so. Lose the wings over the street, too. Do you notice at once, and does the loss feel real?"],
	[84, "TODAY", "Glide off the tower for good", "god;ammo;floor 3;sky clear;calm;go middle;wings on", 0, "Fly over the edge. Nothing brings you back now. Turn round, sink, and fly in through a lit window: that is the floor below. Or fly on and look down. Do you see the danger in time?"],
	[84, "TODAY", "Stand on a container with wings", "tree all;god;ammo;floor 19;calm;go middle;wings on;spawn walker 8", 564421, "Fly up and land on a row of containers. Your boots stay there: walk, shoot, take off again, and dive onto the top. The enemies gather below. Too safe up there, or right?"],
	[84, "TODAY", "Two more beats of the wings", "tree all;god;ammo;floor 1;sky clear;calm;go middle;wings on;spawn walker 6", 0, "Jump, SPACE opens the wings, and SPACE lifts you two more times. Then only your boots on the floor bring the beats back. Look down for speed and up to rise. High enough? Heavy enough?"],
	[84, "TODAY", "Dive on wings, slam the floor", "tree all;god;ammo;floor 1;sky clear;calm;go middle;wings on;spawn walker 12", 0, "Jump, SPACE, SPACE, then look at the crowd and press C. From higher up the blow is harder. Then dive past the edge once. Does the floor feel hit? Is the short stop before the dive right?"],
	[84, "TODAY", "One gust, and nobody stands", "tree all;god;ammo;floor 1;sky clear;calm;go edge;wings on;spawn walker 12", 0, "Let the enemies come close at the edge, and keep V down. The wings hang beside the view until the wings are rested. Strong enough? Do you see when the next gust is ready?"],
	[0, "TODAY", "A laser on both pistols", "god;ammo;give pistol 1;give laser;floor 2;spawn walker 6", 0, "Both pistols of the pair have a laser now, and both beams meet at the crosshair. The pistol in the holster has none. Too much red, or right?"],
	[0, "TODAY", "A flashlight on both pistols", "god;ammo;give pistol 1;give torch;floor 2;spawn walker 6", 0, "Both pistols of the pair have a flashlight now. Look at a near wall and down a dark room. Too bright, or right?"],
	[0, "TODAY", "The surprise in the Choir", "god;ammo;give rifle 2;give minigun 2;floor 15", 7, "Nothing sticks in the eye any more, and nothing in the head of the Climber. At one third of the health a special gun bursts out and lands near you. A good surprise?"],
	[0, "TODAY", "A normal gun in a boss", "god;ammo;give rifle 2;floor 5", 0, "The special gun in the head of the boss has the normal size now. Beat the boss and take the gun with F. Easy enough to see during the fight?"],
	[100, "TODAY", "The ropes of the title", "", 0, "Look up in the menu as far as the mouse goes: no rope ends any more. Then click CLIMB OUT and watch the ropes come down after the letters. Real? Too wild for a moment?"],
	[98, "TODAY", "The curve of the scythe", "god;ammo;give scythe;give scythe 2;floor 1;sky clear;calm;go middle;spawn walker 9", 0, "The blade is one smooth curve down to a sharp point now, plain and out of the Black Forge. Look, slash, and try LONG BLADE at the gunsmith. Sharp enough?"],
	[99, "TODAY", "Wind on the walls", "god;floor 1;sky storm;calm;go 8 13 180", 0, "Stand still and watch cloth and tape on the walls and the parapet. A gust swells, runs down the strip, and the strip swings back and settles. Then type sky clear. Like real cloth?"],
	[102, "TODAY", "Arms out of the graves", "god;ammo;give rifle 1;floor 1;wait 3;tide", 0, "Look at the graves when everything goes quiet. The arm stands where the arm leaves the earth, and the hand feels about, grabs the edge and slips. Real and frightening?"],
	[101, "TODAY", "A clean gun stays clean", "god;money 90000;ammo;give rifle;floor 2;clear;wait 4;go gunsmith", 0, "F at the bench, clean the gun with the rag, then put parts on and take parts off. The gun stays spotless, also out of the Black Forge."],
	[0, "TODAY", "The morning after the way down", "god;ring 2", 0, "Run down, out of the front and into the grave. After the dark comes a soft morning sky, brown dust falls, and no blood hangs in the air where the tower was. Beautiful enough?"],
	[0, "TODAY", "The stairs break, the lift comes", "god;ammo;give rifle 2;floor 14;wait 3;clear", 0, "Watch the stairs grow and break, then the frame and the lift. Before the floor is clear nothing shows. Too long until you can go up?"],
	[0, "TODAY", "The windows on the way up", "god;ammo;give rifle 2;lift", 0, "Pull the lever with F: all storeys come down as one. Real enemies beat against the glass, and jump. Real enough now?"],
	[84, "TODAY", "Only a full death makes a ghost", "friend", 0, "One of you dies and does nothing: dragged away, over the edge, into the street. Only then the dead player walks on as an enemy. Before that you can fight free, or a friend saves you."],
	[84, "TODAY", "A gun out of bones", "ammo;give rifle;give bone;floor 13;calm;wait 1;go middle;spawn brute;spawn runner 3;spawn spitter 3", 0, "Shoot all, then F at a dead chest, head, leg or arm: the bone goes on the gun. Mix kinds and shoot. Does each bone feel like the enemy? Which mix is too strong?"],
	[84, "TODAY", "The hungry gun", "ammo;give rifle;give hungry;floor 2;wait 2;spawn walker 9", 0, "Kills feed the gun, and a full gun shoots through a crowd. R feeds the gun, best with a body before you. Wait 20 seconds and look at the eye. Is the hunger clear without a bar? Is the bite fair?"],
	[84, "TODAY", "Wings of a dead gargoyle", "god;ammo;floor 1;sky clear;calm;go middle;wings on;spawn walker 6", 0, "Jump, and SPACE once more in the air. Look down for speed, up to rise, and C folds. Open the wings in a fall, too. Heavy enough? Do the wings ever block the view?"],
	[84, "TODAY", "THE TAILOR makes you tiny", "ammo;give rifle 2;floor 10", 51, "Stay in the loop of light once, and you are as small as a rat. Hide under a table, fire a pistol that lies about with F, shoot the red spool. Funny and frightening? Fair?"],
	[84, "TODAY", "The tower splits in two", "god;ammo;give rifle;crack;spawn walker 8", 0, "Get off the line of light, then jump to the other half with SPACE when the gap is small. Look down into the storeys. Too short, and your hand gets the rim. Frightening? Is a near moment easy to see?"],
	[84, "TODAY", "Dead friends play on", "ammo;give rifle;floor 2;calm;spawn walker 7;wait 5;soul", 0, "You lie dead, and look out of an enemy's eyes. Right click holds an enemy fast, click claws, F takes your gun. After three saves you climb out of a grave. Fun? Too hard?"],
	[84, "TODAY", "The night train", "god;ammo;give rifle;train;go tracks", 0, "Stand across the tracks from the crowd. Red lamps, a bell, singing rails: ten seconds. Enemies stare into the light, then the train comes. Then stand on the tracks yourself. Enough warning?"],
	[84, "TODAY", "THE COLLECTOR", "money 2000;ammo;give rifle;perk deep;floor 8;clear;wait 4;collector", 0, "Three knocks, and a tall figure comes up the old stairs. Bullets do nothing. Let the hand miss you at the edge, then push. Or kick, throw, or go up. Frightening? Too slow?"],
	[7, "TODAY", "The dead tree in your cemetery", "tree 24;tree", 0, "Point at the branches and click: nails go in, and a thing hangs there in colour. Esc leads back, the tab THE DEAD TREE returns. Clear without reading much? Worth coming back to after a death?"],
	[7, "TODAY", "Four coffins, new upgrades", "god;money 9000;tree all;floor 3;clear;wait 4;go coffin", 0, "Four coffins now, and new upgrades among the old. The first DIG AGAIN and the first can are free, and the gun on the rack comes with a part. Too much to choose from?"],
	[7, "TODAY", "Hard landing and penalty kick", "god;ammo;give rifle;floor 2;calm;perk slam;perk penalty;perk ice;go crate;spawn walker 9", 0, "Jump off a crate: enemies near fall. Kick a loose limb with V: the limb flies at an enemy. Dodge: ice stays behind. Strong and funny enough?"],
	[7, "TODAY", "Hold still for one big shot", "god;ammo;give revolver;floor 2;calm;perk silence;perk rites;spawn walker 9", 0, "Stand still for two seconds: a ring closes around the crosshair, and the next shot does three times the damage. A kill with the last round loads the gun. Worth standing still for?"],
	[84, "TODAY", "The fire hose", "god;ammo;give tesla;floor 2;calm;wait 1;hose;spawn walker 14;spawn brute 1", 861501, "F at the red box, a click opens the valve. Sweep the crowd out through a window, make puddles, let go with F, and shoot the TESLA COIL into the wet. Strong enough? Does the pull feel right?"],
	[84, "TODAY", "Throw a sink", "god;ammo;floor 2;calm;wait 1;go middle;things;spawn walker 8", 861501, "F takes a thing, V throws, F puts the thing down. Try the sink, the bucket on a head, the bell, the brain, the red bottle and the lantern. Heavy enough? Which thing is the best, and which is missing?"],
	[84, "TODAY", "The floor made of flesh", "god;ammo;give rifle;bowels", 0, "Follow the light in the veins back to the heart, shoot the wall open, and kill the heart. Shoot shut mouths open, and open mouths shut when an enemy walks through. Disgusting enough? Clear enough?"],
	[84, "TODAY", "Ride a dead enemy", "god;ammo;give rifle;floor 2;calm;wait 1;sled", 861501, "Run with SHIFT, and SPACE onto the body. A and D lean, S brakes, SPACE jumps off. Shoot on the way, ride through enemies and down the stairs. Fast enough, and does the ride feel like weight?"],
	[83, "TODAY", "School with the gravedigger", "school", 0, "A gravedigger climbs out in front of you. Do what the tag says, to the end, then once more and shoot the gravedigger. Would a friend who has never played understand every step?"],
	[83, "TODAY", "How to play", "", 0, "Click HOW TO PLAY in the menu, then a move. Do what the tag says, and ENTER goes on. Is every move there that a new player needs, and is no surprise given away?"],
	[84, "TODAY", "Ride the warhead", "floor 2;calm;wait 5;rodeo", 0, "F beside the warhead. Look where you want to fly, between the towers down to the street. V slaps the warhead. SPACE gets you off before the edge. Then look at your grave. Worth dying for?"],
	[84, "TODAY", "The hand goes bad", "god;ammo;floor 2;calm;wait 1;go middle;hand bad;spawn walker 5", 0, "Wait: the left hand waves, shoots, pulls the gun aside, goes for your throat. V slaps the hand down. F kept down saws the hand off. Funny, frightening, or only a nuisance?"],
	[84, "TODAY", "Your hand, a small nasty friend", "god;floor 2;calm;wait 1;go middle;give rifle;hand off;spawn crawler 4;spawn walker 4", 0, "Your own hand crawls along, strangles crawlers, trips walkers and fetches ammunition. You reload over the stump. Is the hand worth a hand? Where is the hand in the way?"],
	[89, "TODAY", "Hanged by the neck", "god;ammo;floor 4;calm;rope hang", 861501, "An enemy hangs by the neck and fights: hands at the noose, legs that run, weaker and weaker. Watch to the end, about ten seconds. Cruel enough, or too long?"],
	[89, "TODAY", "Dying takes a moment", "god;ammo;give rifle;floor 1;sky clear;calm;spawn walker 9", 0, "Shoot enemies one by one and watch each on the floor: curled up, bent back, one leg runs on, and a last twitch some time later. Real? Too much?"],
	[89, "TODAY", "Enemies fight the fall", "god;ammo;give grav;floor 1;sky clear;calm;spawn walker 9", 0, "Lift enemies with the gravity gun and throw some over the edge. In the air arms and legs row, and an enemy who falls outside turns to the wall and claws. Look down after the enemy."],
	[0, "TODAY", "Three altars", "god;ammo;floor 2;wait 1", 1, "A dim church. Hold F at each altar until all candles burn, and keep enemies away from the altars. All three at once, and the church is bright. Good? Too easy, too long?"],
	[84, "TODAY", "Church glass holds and breaks", "god;ammo;floor 21;calm;go church", 564421, "Climb onto the sill and walk into the glass: the glass holds, and the stone around stays lit. Cut the glass with the scythe, vault through, or sprint and jump through. Does the glass feel like glass?"],
	[84, "TODAY", "Down the worm's hole", "god;ammo;floor 9;worm", 0, "Wait for the hole, and jump in. Nothing black in the way, and no floor in the tube. Then climb back up: nothing hangs over the stairs."],
	[7, "TODAY", "The crown of the dead tree", "tree 60;tree", 0, "Two new things for everything you carry on 3 and 4, and for the hook: better below, something new above. Do you find your way, and what would you buy first?"],
	[7, "TODAY", "Drones with more in the belly", "god;tree all;floor 1;sky clear;calm;go middle;give drone;give kamikaze;spawn walker 24", 0, "3 throws the gun drone, and grenades fall on the thickest crowd. 4 throws the kamikaze: up there the drone splits into three. Too strong together?"],
	[7, "TODAY", "A deeper grave, and bones", "god;tree all;floor 1;sky clear;calm;go middle;give pit;give judge;spawn walker 24", 0, "3 throws the grave: longer, from further away, and then the bones fly through the enemies who are left. 4 rings for JUDGEMENT: a second pillar hunts alone. Real enough?"],
	[7, "TODAY", "The iron coffin boils over", "god;tree all;floor 1;sky clear;calm;go middle;ride;spawn walker 14", 0, "Let enemies crowd around the coffin. At the next blow steam comes out of every seam, and all fly. The plates on the arms are new too. Hot and heavy enough?"],
	[7, "TODAY", "The Apache has a door gunner", "god;tree all;floor 1;sky clear;calm;go middle;give apache;spawn walker 20;spawn brute 2", 0, "3 throws the flare. Green shots come from a dead gunner in the door, and twice as many rockets. Can you tell the two guns apart?"],
	[7, "TODAY", "The hook, like a comet", "tree all;give hook;floor 4;calm;wait 1;spawn walker 9;fall", 0, "F when the claw glints. You fly higher, and where you land, enemies fly. The hook is still there for a second fall. Worth falling for?"],
	[7, "TODAY", "Two brute arms", "god;tree all;floor 1;sky clear;calm;go middle;arm both;spawn walker 8;spawn brute 1", 0, "Left click is the left fist, right click the right fist, V or both buttons the slam. When one arm breaks, the gun comes back. Heavy enough? Do you miss the gun?"],
	[84, "TODAY", "Hang and look to the left", "god;give scythe;floor 5;edge", 0, "Hang from the edge and turn all the way round. The arm goes over your head, and you never look through the arm."],
	[89, "TODAY", "A zombie who pushes your fist", "god;ammo;floor 1;sky clear;calm;spawn walker 3", 0, "F takes one by the throat. Walk backwards: both heels dig in. Now and then both hands push against your fist and the whole body goes back. Does your arm feel the weight?"],
	[85, "TODAY", "Friends over a relay", "friend", 0, "Two computers, each on another phone's hotspot. One player hosts, the other player joins. After some seconds the game says PLAYING OVER A RELAY. Does the fight feel as quick as without a hotspot?"],
	[84, "TODAY", "Live on air", "god;ammo;give rifle;give sawed;show;go stage", 0, "Walk onto the stage, and wait for the enemies. Kill in many ways: by hand, by throwing, three at once, thrown to the seats. Watch the needle and the audience. Funny? Do the presents come too often?"],
	[84, "TODAY", "Bets with the dead", "money 3000;ammo;give rifle;floor 2;clear;wait 5;go bet", 0, "Shake the dead hand with F, climb, and hold the bet. Win: the stone breaks and a coffin more waits. Lose: a hand takes the money. Type bet and a name for others. Fair, and fun?"],
	[88, "TODAY", "Enemies hear your voice", "friend", 0, "The host turns ENEMIES HEAR YOUR VOICE on (page SOUND). Whisper, talk, then scream while enemies hunt the friend. Do the enemies turn to the loud player? Frightening, or unfair?"],
	[88, "TODAY", "Talk with a friend", "friend", 0, "Both set VOICES on the page SOUND to HOLD B. On a Mac start the game once more. Talk, turn round, walk away and go behind a wall. Clear enough? From the right side? Too late?"],
	[88, "TODAY", "Hear yourself", "", 0, "Page SOUND: turn VOICES on, put headphones on and click HEAR YOURSELF. Speak softly, then loudly. Is every word clear? Do the first and the last letters of a word come through?"],
	[88, "TODAY", "The voice of a dead friend", "friend", 0, "One of you dies and goes on talking. The word breaks off, and then the dead friend sounds like a ghost, hollow and from nowhere. Frightening? Do you still understand the words?"],
	[88, "TODAY", "A friend falls and screams", "friend", 0, "One of you jumps off the roof and holds the key to talk down. The voice gets quieter and deeper on the way down. Does the scream sound like a fall?"],
	[84, "TODAY", "The doll with an enemy's face", "god;ammo;floor 2;calm;go middle;doll;spawn walker 6;spawn brute", 0, "F takes the doll. Shoot an enemy: the doll wears the face. Keep V down and shake the mouse, V tears off an arm, and at an edge V lets go. Fun? Too strong?"],
	[84, "TODAY", "Something behind the city", "god;ammo;floor 6;colossus 2", 43, "Wait some 15 seconds, and look out over the edge, all round. Something walks through the city, stops, and bends down to look at you. Big and slow enough? Frightening, or too much to miss?"],
	[84, "TODAY", "The giant's hand", "ammo;give rifle 2;floor 12;colossus 4", 25, "The giant comes, and after some 40 seconds a hand reaches over the edge. Get out of the dark under the hand, lure enemies in there, and shoot three fingers off. Fair, and big enough?"],
	[86, "YESTERDAY", "Shadows on the cloth", "god;ammo;give rifle;floor 2;calm;wait 1;go cloth;spawn walker 6", 0, "In some doorways hangs cloth, with a lantern behind. Wait: enemies who come from there are black shadows on the cloth, and part the strips. Shoot through. Frightening? Too bright?"],
	[86, "YESTERDAY", "The Gravekeeper in the dark", "god;ammo;give rifle 2;floor 5", 0, "Shoot the bell off. From then on the light goes out around the boss, and later around half of the roof. Dark enough, or too dark to see the blows coming?"],
	[86, "YESTERDAY", "Doors that hang crooked", "god;ammo;give rifle;floor 2;calm;go door", 0, "Shoot at a door: first a hinge tears, then the door bursts. At some doors a torn piece stays on one hinge, swings and groans. Walk past close by. Real enough?"],
	[86, "YESTERDAY", "An explosion in the rain", "god;floor 1;calm;go 9 14 0;sky storm;give kamikaze;spawn walker 9", 0, "Send the drone down with 3 and look at the rain around the blast: all drops fly outwards, and for a moment no rain falls there. Strong enough to be seen?"],
	[0, "YESTERDAY", "The start after the click", "", 0, "Click CLIMB OUT and leave the mouse alone. The view stays still, the writing goes out, the letters fall, and only then the helicopter comes. Now look around. Too long, or right?"],
	[0, "YESTERDAY", "The rope of the helicopter", "arrive", 93745, "Hang on the rope and look all round: at your hands, up to the helicopter, and down. The rope is twisted now, bows in the wind and swings after each turn, and the fists follow the arms. Real enough?"],
	[0, "YESTERDAY", "Soft steam over the grates", "god;floor 2;calm;wait 1;go grate", 675276, "Watch the glowing grates from near and far. The steam is soft now, curls and frays, and has no boxes any more. Natural enough? Too thick, or too thin?"],
	[86, "YESTERDAY", "Dirt on the glass lights up", "god;floor 2;calm;ride;wait 6;spawn walker 8", 675276, "You sit in the iron coffin. Shoot the cannon at the enemies and look at the glass: dust, scratches and dried blood light up right before the blast. Real, or too much?"],
	[0, "YESTERDAY", "Soft gun smoke", "god;ammo;give sawed;give rifle;floor 2;calm;wait 1;go wall", 0, "Shoot each gun once, then empty the rifle and hold still. The smoke is soft now, curls and frays, and a thread rises from the hot barrel. Dust from the wall is still blocks. Too thick to aim?"],
	[0, "YESTERDAY", "Cloth with weight", "god;ammo;give rifle;floor 2;calm;wait 1;go cloth;spawn walker 3", 0, "Run through the strips, turn round and watch. The strips come along, swing back past the middle, twist and settle. Let an enemy walk through, and shoot at one strip. Like real cloth?"],
	[0, "YESTERDAY", "The cord of your bell", "", 0, "Click PLAY WITH FRIENDS and look at the bell to the left over the grave. The cord hangs straight down now, the handle at the end. Press F: does the handle come to your hand and swing back right?"],
	[0, "YESTERDAY", "The helicopter flies for real", "arrive", 93745, "Touch nothing. The view stays still, the letters fall, the helicopter circles the tower and leans into every turn, and the player turns to the soldier the short way. Does the light look real?"],
	[0, "YESTERDAY", "Church windows", "god;ammo;give rifle;floor 2;calm;go church", 0, "One picture for both sides, and soft colours on the floor. Shoot the glass, look through, then jump through with SPACE. Beautiful enough? Do the colours stay when you walk away?"],
	[0, "YESTERDAY", "Frames in the church", "god;ammo;fps on;give smg;floor 2;go church;spawn walker 12", 0, "Fight your way once through the whole church and look at the windows. The counter should stay near 120. Where does the counter fall?"],
	[0, "YESTERDAY", "Vault over crates", "god;floor 2;calm;go crate", 861501, "SPACE before a crate, once walking and once running. One leg goes first, the other leg follows. Then up onto a crate. Does the vault look and feel real?"],
	[0, "YESTERDAY", "From the ramp onto the walkway", "god;floor 6;calm;give rifle;go railing", 93745, "Go up the ramp, turn to the walkway beside the ramp, and press SPACE. You climb over from the side. Is there any place where you want to climb and can't?"],
	[0, "YESTERDAY", "Oil, never blood", "god;ammo;give rifle;floor 3;go valve", 5, "Shoot at the pipes and shut the valves. The rig spits black oil onto the floor and into your eyes, and no drop is red. Thick, black and shiny enough?"],
	[0, "YESTERDAY", "A valve from the front", "god;floor 3;calm;go valve", 5, "Walk around the valve. F turns the wheel from the front and from both sides, never from behind. The arrow says only VALVE. Is the angle right?"],
	[0, "YESTERDAY", "The Climber slaps and throws", "god;ammo;give rifle 2;floor 10", 967332, "Stay near the edge for the slap, then far away for the rocks. The body winds up first, the arm whips after, and the floor shakes. Real, and is there time to get away?"],
	[0, "YESTERDAY", "Lamps stutter back on", "god;floor 1;calm;go 9 14 0;sky storm;wait 2;bolt near", 0, "Lightning hits your roof, and the lamps go out. The lamps stutter before the light is steady, and some stay dead for good. Type bolt near once more. Real enough?"],
	[0, "YESTERDAY", "How often lightning hits your roof", "god;ammo;give rifle 1;floor 1;sky storm", 0, "Fight as usual and count. Lightning hits your own roof three times as often as before. Often enough, or too often now?"],
	[0, "YESTERDAY", "Run with the axe", "god;floor 2;calm;drop axe", 0, "F takes the axe. Run with SHIFT, look to both sides, stop and run again. The arm swings with your steps. Real now? Is the axe ever in the way?"],
	[0, "YESTERDAY", "The drone at the open stairs", "god;give drone;floor 2;clear;wait 5;go stairs;above", 0, "Walk up a few steps and press 3. The bar of the drone runs down while the drone shoots at the enemies up there, and the drone ends in time."],
	[0, "YESTERDAY", "Kick a zombie off your leg", "floor 3;calm;spawn walker 3;wait 3;die", 0, "The zombie drags you away. Kick with V, again and again, and look around afterwards. No boot and nothing else hangs in the air."],
	[0, "YESTERDAY", "The arrow to the stairs", "god;floor 2;clear;wait 4;go middle", 0, "Look around for STAIRS, also while a headline is there. The arrow stands right on the stairs, and never high up in the air."],
	[0, "YESTERDAY", "Black Forge from floor 6 on", "god;money 90000;ammo;give rifle;floor 8;calm;go press", 0, "The Black Forge stands on every floor from 6 on now. Forge the rifle. Are the prices still right, now that you walk past the machine so often?"],
	[0, "YESTERDAY", "Stands without names", "god;money 90000;floor 2;give rifle;clear;wait 4;go ammo", 0, "No text hangs over the ammunition, the bandages and the gunsmith any more. Do you still know at once what each stand is?"],
	[0, "YESTERDAY", "No blood through the next floor", "god;ammo;give rifle 2;floor 5;wait 9;clear", 0, "The boss dies, the next floor comes down, and blood rains for 12 seconds. Under the next floor no drop falls on you. Out at the edge, in the open, the blood goes on."],
	[0, "YESTERDAY", "The same holes for a friend", "friend", 0, "Shoot at one wall together, then compare the holes. One of you turns the Wi-Fi off for 15 seconds in the fight, and the walls are still the same for both."],
	[86, "EARLIER", "Rubble in real light", "god;floor 4;ring 4", 861501, "Run down, and look back at the dust again and again. Lamps, windows and your own shots light slabs and dust now. On the front the stones fall past you. Clear to see, and still frightening?"],
	[86, "EARLIER", "Splinters of fire", "god;floor 2;calm;wait 1;go grate", 675276, "Wait by the glowing grates. A grate hisses, flickers and blows: the fire is splinters that tumble, white at the bottom and black at the top, and the steam is blocks. Wild enough? Steam thick enough?"],
	[86, "EARLIER", "Crisp edges of shadows", "god;ammo;give rifle;floor 17;calm;go wall;spawn walker 5", 861501, "Look at the shadow of the plant to the right on the wall, then at the walkers. The edges are crisp now, no longer a wide grey seam. Crisp enough? Does an edge crawl while you turn slowly?"],
	[86, "EARLIER", "The gun before a doorpost", "god;ammo;give minigun;give rifle;floor 2;calm;go door;spawn walker 3", 0, "Go right up to the doorpost, a wall and a crate, look all round, and let an enemy come close. Gun, gloves and sleeves stay whole and never sink in. Does the gun ever look painted over the wall?"],
	[86, "EARLIER", "Sharper floors far away", "god;floor 1;calm;go middle", 861501, "Look along the floor to the far parapet, and walk there slowly. Joints and cracks far away are lines now, not mud. Does anything far away flicker while you walk or turn?"],
	[86, "EARLIER", "VSYNC FAST, not on a Mac", "god;ammo;fps on;vsync fast;give rifle;floor 2;calm;spawn walker 6", 0, "Only Windows and Linux. Turn the view fast and aim, then type vsync on in the console and do the same. With fast the view follows the mouse sooner, and no picture tears. Do you feel the difference?"],
	[86, "EARLIER", "Ropes and rockets glide", "god;ammo;floor 1;give hangman;give apache;calm;spawn runner 4;spawn walker 8", 0, "Tie a runner to a walker, then call the Apache with 3. The rope stays round the neck, and ropes, rockets and the Apache move as smoothly as the enemies. Does anything tremble, or fly in from nowhere?"],
	[86, "EARLIER", "Enemies glide", "god;ammo;give rifle 1;floor 2;calm;spawn runner 6;spawn walker 4", 861501, "Turn slowly while runners cross your view, then throw enemies about with V. Enemies and flying bodies move as smoothly as the view. Does anything streak or tremble? Do shots hit where you aim?"],
	[86, "EARLIER", "Sound in slow motion", "god;ammo;give rifle 2;slab 2", 0, "Shoot one more orange lock, run into the light and listen. In the last second everything goes slowly, all sound sinks into a deep growl, and jumps back with the blow. Deep enough, or too deep?"],
	[86, "EARLIER", "A pointer of bone", "", 0, "Move the mouse over the writing in your grave. A splinter of bone points, and over what a click does something with the splinter becomes a dagger. Right size, sharp, and does the tip hit?"],
	[86, "EARLIER", "Hard or soft dots", "god;ammo;give rifle;floor 2;calm;spawn walker 6", 0, "Type dots in the console, again and again: hard dots with crisp edges, or soft dots. Stand still, then walk and fight. Which do you want? UPSCALING in the menu, under GRAPHICS, does the same."],
	[86, "EARLIER", "Ribbons behind blades", "god;ammo;give scythe;floor 2;calm;carry axe;spawn walker 8;spawn runner 3", 0, "Swing the scythe through the crowd, pull the axe out of one enemy's skull with F, and swing the axe with V. A broken ribbon of blocks follows both blades. Strong enough in the dark? Ever in the way?"],
	[86, "EARLIER", "Ribbons behind what flies", "god;ammo;floor 1;give bow;give kamikaze;give apache;calm;spawn walker 14", 0, "Shoot arrows, throw the drone with 3 and look up, then call the Apache with 4. Arrows, rockets and the diving drone pull ribbons of steel, fire and smoke. Which one is too much, or too little?"],
	[86, "EARLIER", "The first seconds of the game", "", 0, "Your settings and your best result are as before. Click CLIMB OUT at once: wind, steps and shots are there from the first second. Is anything still silent?"],
	[86, "EARLIER", "The window on an enlarged desktop", "friend", 0, "On a Windows PC with a 1440p or 4K screen and the desktop at 150% or more: Esc, GRAPHICS, SCREEN on WINDOW. The first window is bigger than before. Letters big enough? Whole title bar there?"],
	[86, "EARLIER", "The screen goes dark as usual", "friend", 0, "Leave the game open, go to another app and touch nothing. The screen goes dark after the time set in your system. While you play, the screen never goes dark. Right like that?"],
	[86, "EARLIER", "What bullets and boots really meet", "god;ammo;give rifle;floor 2;calm;spawn walker 5;boxes", 861501, "Lines show every body near you: walls green, invisible walls blue, enemies red, the rest yellow. Walk and shoot. Type boxes in the console to end that. Do the lines help to find a fault?"],
	[86, "EARLIER", "Slips in the console", "god;floor 2;calm", 0, "Open the console with ` and type flor, spwan or give rifel. The yellow line still finds the name, and Tab fills the name in. Is anything in the list that you didn't mean?"],
	[86, "EARLIER", "A photograph in the folder", "ammo;give sawed 1;floor 2;spawn walker 9", 0, "Kill a few, then let the dead have you. In your grave click a photograph, and then the same photograph once more: Finder shows the picture. Is the text on the print clear?"],
	[86, "EARLIER", "Burnt shapes that glow", "god;floor 1;calm;go 9 14 0;spawn walker 12;wait 1;drop nuke", 0, "Shoot the warhead, get up, and look at the floor and the walls behind the crowd. The burnt shapes of the dead glow orange and slowly go dark. Dramatic enough, and long enough?"],
	[86, "EARLIER", "No stripes in the dark", "god;floor 1;sky clear;calm;go 9 14 200", 0, "Look up at the moon and the sky around the moon, then into the haze between the towers. There used to be rings, one shade apart. Is the dark smooth now, and is black still black?"],
	[86, "EARLIER", "The game behind another app", "god;fps on;floor 2;calm", 0, "Esc, GRAPHICS, and take a WINDOW instead of the full screen. Then click on another app: the counter drops to 30. Click on the game: all frames are back at once, and the picture is sharp."],
	[86, "EARLIER", "The icon calls for you", "friend", 0, "PLAY WITH FRIENDS, paste the code into a chat, and stay there. The icon in the Dock jumps when your friend has come in, until you are back. Helpful, or annoying?"],
	[0, "EARLIER", "A brute drags you", "ammo;give revolver;give sawed;floor 2;calm;spawn walker 5;wait 4;die brute", 0, "The brute takes your ankle and runs. Shoot the arm off, or hold on with F. Once more, and do nothing: at the edge the brute swings you round. Fast and strong enough?"],
	[0, "EARLIER", "Walk through a door", "god;ammo;give rifle;floor 2;calm;go door", 0, "Walk, don't run. The left glove goes flat onto the door, the door swings because the glove pushes, and then the hand is back on the gun. Real enough? Ever in the way?"],
	[0, "EARLIER", "Run through a door", "god;ammo;give rifle;floor 2;calm;go door", 0, "Step back a little, then run at the door. The left shoulder hits the door, with a jolt and a stumble. Hard enough? Too much for the eyes?"],
	[0, "EARLIER", "Over the railing of a ramp", "god;ammo;floor 6;calm;give pistol 1;give rifle;go railing", 93745, "SPACE before the railing, walking or running, then back over from the ramp. The left hand grips the railing, and both boots swing over. Fast enough, and real? Try both guns."],
	[0, "EARLIER", "Two pistols against the light", "god;ammo;floor 2;calm;give pistol 1;spawn walker 6;wait 1;drop nuke", 0, "Shoot the warhead and look at the light. The left arm comes up with the pistol in the fist. Try the same with an axe or a zombie's arm in the left hand."],
	[0, "EARLIER", "The gun over the left arm", "god;ammo;floor 7;calm;give revolver;wait 14;go post;tip 20;wait 2", 0, "The left hand holds a post. Look all the way round, to the left and to the right, and shoot. The right hand lifts the gun over the left arm. Does any shot go through the arm?"],
	[0, "EARLIER", "Crush the can", "god;money 90000;floor 2;clear;wait 4;go soda", 0, "F at the soda machine. After the last gulp both gloves crush the can, and the left hand tosses the flat can. A shot or V cuts that short. Long enough, or too long?"],
	[0, "EARLIER", "Blood in the mist", "god;ammo;give pistol 2;floor 4;spawn walker 9", 93745, "Kill near and far. Far blood fades into the mist like the walls, and blood in a shadow is dark. Is the blood part of the world now?"],
	[0, "EARLIER", "Blood on the Gravekeeper", "god;ammo;give pistol 2;floor 5", 93745, "Shoot the boss all over, also when the boss is dead. No blood in the air around the boss."],
	[0, "EARLIER", "Hands over the wall", "god;ammo;give rifle 1;floor 2;wait 3;tide", 0, "Look at the parapet when everything goes quiet. The arms come up over the wall, slam down and haul. Do the arms look like real arms?"],
	[0, "EARLIER", "Let go over the drill", "floor 3;calm;wait 1;go valve", 5, "Jump over the edge of the shaft with the drill, hang there, and press C. The shaft has no bottom. Frightening enough?"],
	[0, "EARLIER", "The chains of the crane", "god;ammo;give rifle 2;floor 7", 93745, "On the way out all chains are gray. Two chains turn orange when hits begin to count. Look up all the time: no cloud ever hides the chains."],
	[84, "EARLIER", "The fallen skyscraper", "god;ammo;give rifle;give sawed 1;bridge", 2480, "Look at the tower next door. Hold the bridge for 90 seconds, or run in and shoot the three burning gas pipes. Then get out of there. Does the wrecked tower around the opening look real?"],
	[0, "EARLIER", "Friends from the staff", "god;ammo;give rifle;floor 2;calm;arm necromancer;spawn walker 9", 0, "F takes the staff from the floor, V lifts the staff. The three friends are weaker now. Shoot one of the three: wounds and blood, and twice as many shots as for an enemy. Too weak?"],
	[84, "EARLIER", "Ride the brute", "god;ammo;give revolver;floor 1;calm;go 9 14 0;spawn walker 14;wait 3;saddle", 0, "F climbs up. A and D pull the ears, W runs, V hits the skull, C ducks the hand. Run over the crowd, through walls, and jump off with SPACE before the edge."],
	[84, "EARLIER", "The floor breaks away", "god;ammo;floor 13;give smg 1;spawn walker 7;spawn runner 3;wait 2;freefall", 0, "The floor cracks, and five seconds later everybody falls. WASD steers, V kicks a zombie off, F and SPACE use the slabs. Get something under your boots before the roof comes."],
	[0, "EARLIER", "Clean your gun", "god;money 90000;ammo;give rifle;floor 2;clear;wait 4;go gunsmith", 0, "F at the gunsmith, look down at the gun, and F again. The rag takes off scratches, and after a fight the blood. Does the gun look brand new?"],
	[0, "EARLIER", "The gun on the bench", "god;money 90000;floor 2;give rifle;clear;wait 4;go gunsmith", 0, "Put on parts one after the other. The gun lies still, goes through no wood and hides no price. Names and prices are there all at once."],
	[0, "EARLIER", "The flashlight and the barrel", "god;floor 2;calm;give rifle;give torch", 0, "Aim left and right along a wall. The barrel's shadow is soft and stands still in the beam."],
	[0, "EARLIER", "The axe on the floor", "god;floor 2;give rifle;carry axe", 0, "Knock the executioner down with V or a blast, and pull the axe out with F while the executioner lies there or gets up."],
	[0, "EARLIER", "The coffin off the tower", "floor 4;calm;ride;wait 6;edge", 0, "Walk on where the parapet is gone. First the coffin teeters: S saves you. Then the fall, and the street. Heavy enough, and does the end feel like tons of steel?"],
	[0, "EARLIER", "Out of the falling coffin", "give hook;floor 4;calm;ride;wait 6;edge", 0, "Walk off the tower with the hook. F kicks the door open, and F when the claw glints brings you back up. Is there enough time?"],
	[0, "EARLIER", "The coffin through a wall", "god;floor 2;calm;give mech", 0, "Get into the iron coffin and dash with C at a wall. One dash, and the coffin is on the other side."],
	[0, "EARLIER", "Aiming with the bow", "god;ammo;floor 2;give bow;give laser;spawn walker 4", 0, "Draw with everything on the bow. The bow no longer hides the target, and the red dot lies on the crosshair."],
	[0, "EARLIER", "Sights without anything in the way", "god;ammo;floor 2;give nail_gun;spawn walker 4", 0, "The air tank sits behind the nail gun now. Look through the sights with every part of every gun."],
	[84, "EARLIER", "Hangman's rope", "god;ammo;floor 2;calm;give hangman;spawn walker 6;spawn runner 3", 0, "Shoot one enemy, then a second enemy, or a wall. Hold the trigger after the first shot to pull. Does the knot feel strong?"],
	[84, "EARLIER", "A chain of enemies over the edge", "god;ammo;floor 1;calm;give hangman;wait 1;rope edge", 0, "Four enemies are tied to each other at the edge. Kick the first one over with V, and watch the rope take the rest."],
	[84, "EARLIER", "The gallows", "god;ammo;floor 2;calm;give hangman 1;wait 1;rope hang;spawn walker 5", 0, "One enemy hangs already. Do the same with the others: shoot the neck, then something high up. Cruel enough?"],
	[0, "EARLIER", "Blow the rig", "god;ammo;give rifle 2;floor 3;go valve", 5, "Shut the three red valves with F, then run from the derrick. The derrick blows up, folds and falls off the tower, and only then the next floor comes. Big enough?"],
	[0, "EARLIER", "The mirror ball in the club", "god;ammo;give rifle 1;floor 2;calm;go ball", 967332, "Look up, then around: squares of light wander over floor, walls and gun. Shoot the ball down. Bright enough, and slow enough?"],
	[84, "EARLIER", "The worm", "god;ammo;give rifle 2;worm floor;wait 4;spawn walker 10;worm", 861501, "Wait for cracks in the floor, then step aside and shoot between the plates. Jump into the hole afterwards. Frightening? Too fast?"],
	[84, "EARLIER", "In the throat of the worm", "ammo;give rifle 2;worm floor;wait 4;worm", 861501, "Stand in the way of the worm. In the throat shoot, or hit with V, before 5 seconds are over. Then clear the floor, and look for the column that leads up. Scary?"],
	[84, "EARLIER", "The next floor as a weapon", "ammo;give rifle 2;slab", 0, "Shoot three of the four orange locks over the edges of the floor, best with the crowd close, then run into the light. The slab crushes everything else. Big enough? Is there enough time to run?"],
	[81, "EARLIER", "The pages of the menu", "", 0, "Click GRAPHICS, CONTROLS, COMFORT and SOUND under CLIMB OUT. The walls turn over. Is every letter easy to read, and does the first page look as before?"],
	[81, "EARLIER", "Graphics from LOW to BEST", "god;fps on;floor 2;calm", 861501, "Press Esc, open GRAPHICS and pull ALL to the left. The counter shows many more frames. Is LOW still good to look at? Then back to BEST."],
	[81, "EARLIER", "Your own keys", "god;floor 2;calm;drop axe", 0, "Press Esc, open CONTROLS, click HIT and press another key. The new key hits, and the paper tag names the new key. START VALUES brings all keys back."],
	[81, "EARLIER", "A wider view", "god;ammo;give rifle;floor 2;calm;spawn walker 4", 0, "Press Esc, open COMFORT and pull VIEW to 60, then to 110. Do gun, hands and sights look right at both ends? Which number do you like best?"],
	[81, "EARLIER", "Soft flashes", "god;floor 1;calm;sky storm", 0, "Press Esc, open COMFORT and set FLASHES to SOFT. Shoot, wait for lightning, and type shock in the console. Fire and lightning only glow, and nothing blinks."],
	[81, "EARLIER", "Volumes for guns and enemies", "god;ammo;give smg;floor 2;spawn walker 6", 0, "Press Esc, open SOUND and pull GUNS or ENEMIES down. Only the group you pull gets quieter. Then go to another app: the game is quiet there."],
	[51, "EARLIER", "The start of the game", "arrive", 0, "Touch nothing first, then again with F to let go and Space held to skip. Is 30 seconds too long? Once in a sitting, or more often?"],
	[82, "EARLIER", "The lobby, pretended friends", "lobby 3", 0, "SPACE stands up, a click throws, the right button buries a friend until one hand waves, F rings your bell. Then the dead come up. Funny, scary, beautiful? What is boring?"],
	[82, "EARLIER", "A zombie on the slowest leg", "lobby 2", 0, "Ring with F. When the ropes come down, wait too long before F: the zombie takes your leg. Look down and click to throw bones at the zombie. Once more, and be fast."],
	[82, "EARLIER", "The lobby with a friend", "friend", 0, "PLAY WITH FRIENDS, send the code, and gather. Throw, bury the friend, choose a tower with R, ring the bells, climb, die, and ring again."],
	[53, "EARLIER", "The writing in the grave", "", 0, "Read PLAY WITH FRIENDS and JOIN WITH A COPIED CODE. No twig and no grass stands in front of a letter."],
	[52, "EARLIER", "A report for bugs and crashes", "", 0, "Press PROBLEM? SAVE A REPORT on the right wall. Finder shows one zip in Downloads. Then type crash in the console and start the game again: the button asks whether the game crashed."],
	[54, "EARLIER", "The gunsmith's wall", "god;money 90000;floor 2;give rifle;clear;wait 4;go gunsmith", 0, "The special attachments hang there alone, without the whole gun. Put one on the gun: the attachment leaves the wall."],
	[67, "EARLIER", "An attachment is bought once", "god;money 90000;floor 2;give rifle;clear;wait 4;go gunsmith", 0, "Buy a part, put another part in the same place, then take the first part again. The first part costs nothing any more, also on the next floor."],
	[55, "EARLIER", "Out of the game and back", "god;fps on;floor 2;calm", 0, "Go to another app and come back, a few times. The picture is sharp at once, and the frames are as many as before."],
	[56, "EARLIER", "Doors hold still", "god;floor 2;calm;go door", 0, "Stare at the door, then look around slowly. Nothing on the door changes or flickers."],
	[56, "EARLIER", "Beams and walls hold still", "god;floor 2;calm;go wall", 861501, "Look along the beams on the walls and up to the ceiling. Nothing changes or flickers, and there are no bright dots."],
	[56, "EARLIER", "The ceiling of the club", "god;floor 4;calm;go 12 9 0", 861501, "Look up and around. No bright dots on the ceiling or on the upper walls."],
	[57, "EARLIER", "The next floor breaks too", "god;ammo;give rifle 2;floor 1;clear;wait 6;go stairs", 861501, "Go up the stairs, but stay on the steps, and shoot at windows, walls and doors up there. Everything breaks, and is still broken when you arrive."],
	[58, "EARLIER", "Frames on a cleared floor", "god;fps on;floor 2;clear;wait 5;go stairs", 861501, "Look over the coffins, at the stairs, then stand at the foot of the stairs. The counter stays near 120."],
	[58, "EARLIER", "Frames in the cleared club", "god;fps on;floor 4;clear;wait 5;go coffin", 861501, "Look at the coffins, then down the long shiny floor. The counter stays near 120."],
	[59, "EARLIER", "No endless money", "god;ammo;give minigun 2;floor 4", 861501, "Start no generator and keep killing. After as many enemies as the floor usually has, a kill pays nothing: the number turns gray and falls apart."],
	[60, "EARLIER", "Blood on the Black Forge", "god;ammo;give sawed;floor 4;calm;go press;spawn walker 6", 861501, "Shoot enemies in front of the machine. The blood lands in the opening or on the frame, never in the air."],
	[60, "EARLIER", "Blood on a coffin that sinks", "god;ammo;give sawed;floor 2;calm;go stairs;spawn walker 8", 861501, "Kill the enemies before the stairs, then type clear. Shoot the bodies beside a coffin and take the coffin: the blood drops like a curtain the moment the coffin sinks."],
	[61, "EARLIER", "Doorways break", "god;ammo;give minigun 2;floor 4;calm;go door", 861501, "Shoot at the stone over the door, then shoot away the wall beside. The doorway breaks block by block, and falls with the wall, door and all."],
	[61, "EARLIER", "Window frames break", "god;ammo;give rifle;floor 4;calm;go window", 861501, "Shoot through a post between two windows. The post, the beam over the post and the glass fall, and the beam further on stays up."],
	[62, "EARLIER", "Walls against the packed pistol", "god;ammo;give pistol 1;floor 4;calm;go wall", 861501, "Shoot at one place of the wall. The wall holds about 100 shots, some 19 seconds. Long enough?"],
	[62, "EARLIER", "Walls against buckshot", "god;ammo;give sawed 1;floor 4;calm;go wall", 861501, "Go close and shoot at one place. The wall is open after about five seconds, and blocks fly with every shot. Too quick?"],
	[63, "EARLIER", "Blood falls with the wall", "god;ammo;give sawed 2;floor 4;calm;go wall;spawn walker 6", 861501, "Get blood on a wall, then shoot that wall away from close by. The blood goes with the wall, and none hangs in the air."],
	[64, "EARLIER", "What hangs on a wall falls", "god;ammo;give minigun 2;floor 4;calm;go wall", 861501, "Shoot away walls with tape, neon tubes, signs and lamps. All of that falls with the wall."],
	[64, "EARLIER", "A lamp falls off the wall", "god;ammo;give minigun 2;floor 3;calm;go 8 4 -90", 861501, "Shoot at the wall around the lamp. The lamp drops, lights the floor from below, flickers and bursts."],
	[65, "EARLIER", "Enemies come up the walkways", "god;see;floor 3;go walkway;spawn walker 12;spawn brute", 861501, "Stay up there. The enemies come up the ramps without getting stuck."],
	[65, "EARLIER", "The ramp over the shaft", "god;see;floor 3;go 10 -4 270;spawn walker 12", 13, "Walk up the ramp in front of you and stay at the top. You get up there, and so do the enemies. An invisible fence used to stand across the last step."],
	[71, "EARLIER", "Enemies in a narrow place", "god;see;floor 9;go 24 9 0;spawn walker 15", 967332, "Stay there and look along the strip to the Black Forge on the right. The enemies walk past the machine towards you, and no enemy stands still in front of the machine."],
	[71, "EARLIER", "Posts on the crane's floor", "god;see;floor 7;spawn walker 15", 0, "Walk away from the enemies across the floor. The enemies go around the thin posts, and no enemy stands still against a post."],
	[69, "EARLIER", "The iron coffin in the rain", "god;floor 3;go middle;sky storm;ride;wait 6;spawn walker 8", 0, "Look through the glass. You see every enemy in time, and the drops run off quickly."],
	[75, "EARLIER", "Rain", "god;floor 7;calm;sky storm", 0, "Walk about and look at the floor, a puddle and your gun. Drops burst into blocks where the drops hit, rings run out in the puddles, and gusts drive the rain across the floor. Bold enough, or too much?"],
	[70, "EARLIER", "The painted target", "god;floor 2;give rifle;clear;wait 4;go target", 0, "Walk around the target and look at the face. The paint never flickers, and nothing turns black."],
	[72, "EARLIER", "The staff you leave behind", "god;floor 2;arm necromancer;clear;wait 5;go stairs", 0, "Leave the staff where the staff is and go up. The arrow to the staff is gone on the next floor."],
	[73, "EARLIER", "The climber's lightning", "god;ammo;give rifle 2;floor 10;wait 3;bolt climber", 967332, "The antenna glows, marks light up around you, and a second later lightning hits every mark. Time enough to get out? Then shoot the antenna off: after three rounds of lightning the antenna can break."],
	[74, "EARLIER", "The boss of floor 10", "health 250;give rifle 1;give sawed 1;floor 10", 967332, "Fight the boss without god. Is the fight long enough, and does the end feel earned?"],
	[0, "LOOKS", "Reflections on shiny floors", "god;floor 4;calm;go 12 9 0", 861501, "Walk about slowly. Lamps, walls and enemies show in the shiny floor and hold still there."],
	[0, "LOOKS", "KABOOM along the walls", "god;floor 4;calm;spawn walker 8;drop nuke", 861501, "Shoot the warhead. The wave runs along the walls and rolls over the roof. Is the KABOOM as good as before?"],
	[0, "LOOKS", "Every fire looks different", "god;ammo;give smg 2;give revolver", 0, "Shoot both guns, then hold still. Fire, smoke and shells differ, and a hot barrel smokes on."],
	[0, "LOOKS", "A gun after a long fight", "god;ammo;give smg;sky rain;spawn walker 8", 0, "Fire a long burst and look at the barrel. The barrel glows and cools, and blood and rain stay on the gun. Enough, or too much?"],
	[0, "LOOKS", "Blood on all of you", "god;ammo;give sawed;floor 2;spawn walker 8", 0, "Kill enemies right in front of you, then look down. Stains on sleeves, trousers and boots, which turn brown and wear off."],
	[0, "LOOKS", "Faces and skin", "god;ammo;floor 1;calm;go 9 14 0;spawn walker 6;spawn runner 4;spawn spitter 2", 0, "Let the enemies come close. No two mouths are alike. Can you still tell the kinds of enemies apart from far off?"],
	[0, "LOOKS", "A boss loses the face", "god;ammo;give rifle 2;floor 5", 0, "Shoot at the head for a long time. A piece goes for good at two thirds and at one third of the health."],
	[0, "LOOKS", "Lightning", "god;floor 1;calm;go 9 14 0;sky storm;wait 2;bolt;wait 6;bolt near", 0, "First a bolt far away, then a bolt on your own roof. Is the near bolt dramatic enough?"],
	[0, "LOOKS", "Stars", "god;floor 1;calm;go 9 14 0;sky clear;sky star", 0, "Look up. The stars hold still, and now and then a shooting star crosses the sky. Often enough?"],
	[0, "LOOKS", "Black ice", "god;ammo;give ice;floor 1;calm;go 9 14 0;spawn walker 5", 0, "Spray the floor in front of the enemies. The ice is cracked and reflects the lamps, and enemies slip."],
	[0, "LOOKS", "Blood that flies", "god;ammo;give sawed;floor 2;calm;spawn walker 8", 0, "Shoot from close up, then from further away. Blood flies in ropes, sheets and arcs that tear into drops. Enough, or still more?"],
	[0, "LOOKS", "Blood runs to the last enemy", "god;ammo;give smg 1;floor 2;wait 4;last", 0, "Kill the other enemies on both sides of a wall first. The blood runs round corners into the last enemy, never through a wall."],
	[0, "LOOKS", "Guns made of small blocks", "god;ammo;give tesla;give smg 2", 0, "Look at both guns from the hip, aim and reload. Is each gun still easy to know? Blocks too small, or right?"],
	[0, "LOOKS", "Walls and floors made of blocks", "god;floor 11;calm;go wall", 0, "Go close to walls, crates and the floor. Stone, tiles, plaster and steel. Are the blocks too small, too big, or right?"],
	[0, "LOOKS", "The colours of a floor", "god;floor 9;calm;go middle;spawn walker 8", 0, "Walk from lamp to lamp. The dark is dark, and fire burns white in the middle. Do you see every enemy in time?"],
	[0, "LOOKS", "Brightness", "god;floor 2;calm;wait 2;pause", 0, "Pull at BRIGHTNESS. A lid with a face slides over you, and you should only just see the face. Which setting feels right?"],
	[0, "LOOKS", "Up again after a KABOOM", "god;floor 2;calm;spawn walker 8;drop nuke", 0, "Set the warhead off and watch your left arm as you push yourself up. Does the arm look real, and is the rest after the KABOOM long enough?"],
	[0, "FIGHTS", "A tide", "god;ammo;give rifle 1;floor 2;wait 4;tide", 0, "The quiet, the lamps that go out, then all enemies from the dark side. Does the quiet frighten you?"],
	[0, "FIGHTS", "A false alarm", "god;ammo;give rifle 1;floor 13;go middle;wait 4;feint", 0, "The lamps come back and nobody is there. Seconds later the real tide comes."],
	[0, "FIGHTS", "A brute with company", "god;ammo;give rifle 1;floor 13;go middle;wait 4;brute", 0, "A tide with a brute in the middle of the other enemies."],
	[0, "FIGHTS", "The last enemy", "god;ammo;floor 2;wait 4;last", 0, "The last enemy screams, grows and runs at you. Is that a good end for a floor?"],
	[0, "FIGHTS", "Enemies over the stairs", "god;floor 2;clear;wait 4;go stairs;above", 0, "Listen, then look up through the hole. Steps, a hand, then a face. The enemies up there wait for you."],
	[0, "FIGHTS", "Generators and the current", "god;floor 4;calm;go generator;shock", 0, "Every enemy near the generator shakes for four seconds and falls over like a board when you run into the enemy. Too strong?"],
	[0, "FIGHTS", "Friendly zombies", "god;floor 2;calm;raise;spawn walker 8", 0, "Three zombies with green light fight for you, and climb the stairs with you. Strong enough, or too strong?"],
	[0, "FIGHTS", "The warhead on a back", "floor 2;calm;carry bomb", 0, "Shoot the warhead early, or kill the convict without hitting the warhead. Too harsh?"],
	[0, "FIGHTS", "Belts and a crate", "floor 2;calm;carry ammo", 0, "A clean head shot leaves all of the ammo. A hit in the belts sets the bullets off."],
	[0, "FIGHTS", "The rest of the dead", "god;ammo;give sawed;floor 2;calm;spawn heap 16", 0, "Shoot the heap in two from the side, and step aside when the feet drum. Scary enough?"],
	[0, "FIGHTS", "Horde on the wall", "god;ammo;give minigun 2;floor 16;wait 4;horde", 0, "Look down over the edge. Thousands climb the outside of the tower."],
	[0, "FIGHTS", "A sidestep", "god;floor 2;calm;spawn runner 2", 0, "Press C just before the arm of the runner comes down. The runner goes on without you."],
	[0, "FIGHTS", "A tide of runners", "god;ammo;give smg 1;give sawed;floor 13;go middle;wait 4;runners", 0, "Only runners, and all at once. A good change from the other tides?"],
	[0, "FIGHTS", "The bell", "ammo;give rifle 1;floor 1;wait 4;bell", 0, "Every enemy left comes at once, and 50% more. Kill all before the bell hangs still, and you may take one more coffin. Worth the risk?"],
	[0, "FIGHTS", "A floor with a job", "god;ammo;give rifle 1;floor 4;go generator", 0, "Start the generators. Each generator calls a big tide. Generators, the ring, the marked enemies: which job is fun, which job is a chore?"],
	[0, "FIGHTS", "Limbs crawl to a grave", "god;ammo;give sawed;floor 3;calm;go grave;spawn walker 10", 0, "Shoot off arms and legs. The limbs crawl to the darkest grave. Stamp on the limbs with V, at the grave too: a hand gives you something."],
	[0, "FIGHTS", "Parasites", "ammo;floor 2;calm;spawn host 3", 0, "Shoot a host and let the parasite jump at your face. Press F fast, or stab the parasite. How often is too often?"],
	[0, "FIGHTS", "Bodies in your way", "god;floor 2;calm;spawn walker 6;spawn brute", 0, "Walk into an enemy, then run into an enemy, then into the brute. You shoulder enemies aside, and the brute is a wall. Do you ever feel stuck?"],
	[0, "FIGHTS", "Bosses and walls", "god;ammo;give rifle 1;floor 5", 0, "Hide behind a wall while the boss throws pieces of the roof. The pieces fly over the wall, never through the wall. Is a wall real cover?"],
	[0, "YOUR HANDS", "An enemy by the throat", "god;ammo;floor 2;calm;spawn walker 4", 0, "Press F right in front of an enemy and shoot past the ear. The other enemies tear up your shield. Do you see enough?"],
	[0, "YOUR HANDS", "Big guns in one hand", "god;ammo;give minigun;give rifle;floor 2;calm;spawn walker 4", 0, "Take an enemy by the throat and fire both guns. The rifle climbs, and the minigun hangs down."],
	[0, "YOUR HANDS", "The arm of a brute", "god;floor 2;calm;arm brute;spawn walker 6", 0, "F takes the arm. V hits, and V held down slams the floor. Too strong? Does the arm hide too much?"],
	[0, "YOUR HANDS", "The axe", "god;floor 2;calm;drop axe;spawn walker 5", 0, "F takes the axe, V hits, and V held down puts the axe away. Does the axe feel right?"],
	[0, "YOUR HANDS", "The staff", "god;floor 2;calm;arm necromancer;spawn walker 8", 0, "F takes the staff, and V raises three friendly zombies."],
	[0, "YOUR HANDS", "The scythe on a chain", "god;give scythe;give tether;floor 2;calm;spawn walker 6", 0, "Right click throws the scythe. You can only turn a little until the scythe is back. Too tight?"],
	[0, "YOUR HANDS", "Bow and crossbow", "god;ammo;give bow;give crossbow;floor 2;calm;spawn walker 8", 0, "Pin enemies to walls and get the arrows back. Strong enough for the price?"],
	[0, "YOUR HANDS", "The gravity gun and a jump", "god;ammo;give grav;floor 2;calm;spawn walker 6", 0, "Run at the enemies, look at your boots and click. You fly over the heads and come down hard."],
	[0, "YOUR HANDS", "An arm as a club", "god;floor 2;calm;arm walker;spawn walker 3", 0, "F takes the arm, V hits a face, and V held down drops the arm. Every hit takes meat off the arm, and the fourth hit breaks the bone."],
	[0, "YOUR HANDS", "Shoot an arm off a brute", "god;ammo;give rifle 1;floor 2;calm;spawn brute", 0, "Aim at the shoulder. The arm comes off whole and crawls to you over the floor. Holes in the fist make the fist weaker."],
	[0, "YOUR HANDS", "The laser on the barrel", "god;ammo;give rifle;give laser;floor 2;calm;go wall", 0, "Sprint and reload in front of the wall. The beam goes where the barrel points, and only a gun that is ready hits the dot."],
	[0, "YOUR HANDS", "Iron sights", "god;ammo;floor 2;calm;spawn walker 3", 0, "Aim the pistol with the right mouse button at something small. Two posts, one peg, three white dots. Can you aim well?"],
	[0, "YOUR HANDS", "The warhead and a blade", "god;give scythe;floor 2;calm;carry bomb", 0, "Hit the convict with the warhead from behind: the warhead goes off. From the front the warhead falls and is yours."],
	[0, "YOUR HANDS", "Attachments for other guns", "god;money 90000;give sawed;give minigun;floor 2;clear;wait 4;go gunsmith", 0, "Look at the parts for both guns, 1 and 2 change guns. Which parts make no sense, and are the prices right?"],
	[0, "THE EDGE", "Hanging from the edge", "health 200;floor 2;calm;spawn walker 5;wait 3;edge", 0, "Shoot up, move with A and D, pull at a boot with F, and swing up with Space. Fair, or too much at once?"],
	[0, "THE EDGE", "The hand catches the ledge", "god;floor 4;calm;edge", 0, "Take your hands off the keys. Your hand grabs the stone, and you look down past your boots. Too long, too short?"],
	[0, "THE EDGE", "The zipline hook", "god;floor 4;calm;give hook;edge;wait 2;fall", 0, "The hook comes up into your fist. Tap F once at the moment the claw glints and clicks. Is half a second fair? Then try too early and too late."],
	[0, "THE EDGE", "Enemies climb back up", "god;ammo;floor 13;calm;thrown 20;go edge", 0, "Walk into the parapet and keep W down. A column of enemies climbs up at you."],
	[0, "THE EDGE", "Dragged away", "floor 3;calm;spawn walker 3;wait 3;die", 0, "Shoot the enemy that has your leg, kick with V, hold on with F. Do you always know what to do?"],
	[0, "THE EDGE", "The long fall", "floor 10;calm;wait 1;edge;fall", 0, "W to the wall, hold F to brake, and in through a window. The floor below is dark."],
	[0, "THE EDGE", "Swing over a crowd", "health 200;floor 2;calm;spawn walker 6;wait 4;edge", 0, "Look to one side, wait until the enemies stand over you, then Space. You come up over the heads of the enemies. Is the swing too easy?"],
	[0, "THE EDGE", "A brute over your hand", "god;floor 2;calm;spawn brute;wait 4;edge", 0, "The brute leans over the edge on both fists. Move your hand away with A or D before the fist lands, and the brute hangs from the edge, too."],
	[0, "THE EDGE", "Push enemies off by hand", "god;floor 13;calm;spawn walker 3;go edge", 0, "Hit an enemy with V when the back of the enemy is to the edge, then V again. The enemy sways, falls, and lands on the street."],
	[0, "THE EDGE", "The dead around your grave", "god;give grav;floor 1;calm;spawn walker 6", 0, "Throw some enemies off the roof, then press Esc. The fallen enemies lie on the fence, in the tree and on the hearse."],
	[0, "THE BOX", "Feel what is in the box", "god;floor 3;calm;box steel", 0, "Hold F until something touches your hand, then let go. Do you know what you touch before you see the thing?"],
	[0, "THE BOX", "Something alive in the box", "floor 4;calm;box warm", 861501, "Keep holding F until the living thing is gone. Try once more and let go early: the living thing bites."],
	[0, "THE BOX", "The box holds a breath", "floor 4;calm;box breath", 861501, "Let go of F at once when every sound stops."],
	[0, "THE BOX", "What comes out of the box", "god;floor 4;calm;box whole", 861501, "Keep the hand in too long. The thing bites, and comes out after your arm."],
	[0, "THE BOX", "Tug-of-war", "god;floor 4;calm;box tug", 861501, "Let go of F when you feel the gun, then press F as fast as you can. Something has the other end of the gun. Win, and the gun is yours."],
	[0, "FLOORS", "The end of a floor", "god;money 90000;floor 2;clear;wait 5;go stairs", 0, "Coffins, shovel, pocket item and sodas stand in an arc before the stairs. Near enough, far enough?"],
	[0, "FLOORS", "A soda out of the machine", "god;money 90000;floor 2;clear;wait 5;go soda", 0, "Buy a can and watch your left hand. Is the pace right?"],
	[0, "FLOORS", "The floor on the crane", "god;ammo;give rifle;floor 7", 0, "Wait until the crane lifts the floor, then lure the enemies to one side. Does the leaning floor make you dizzy?"],
	[0, "FLOORS", "A floor in the dark", "god;floor 3;calm;spawn walker 8;wait 3;kill;floor 4;back 3", 0, "Your dead lie where the dead fell, and get up again in twos and threes. Dark enough, or too dark?"],
	[0, "FLOORS", "The ring of the drill", "god;ammo;give minigun 2;floor 6;go generator", 126, "Stand in the ring until the bar is full. New enemies keep coming. Fun, or a chore?"],
	[0, "FLOORS", "The way down", "god;floor 5;ring 5", 0, "Run down through your floors to where the light comes up, and out at the front. Is the way clear, and tense?"],
	[0, "FLOORS", "The skyscraper falls", "god;floor 1;calm;topple", 0, "Look out of the tower. The tower next door leans, and falls past the floor."],
	[0, "FLOORS", "The Butcher", "god;ammo;give rifle 2;give minigun 2;floor 20", 7, "Fight the boss, also once without god. Too much health, or too little?"],
	[0, "FLOORS", "The Choir", "god;ammo;give rifle 2;give minigun 2;floor 15", 7, "Fight the boss, also once without god. Which of the five bosses is weakest?"],
	[0, "FLOORS", "The bell of a dead boss", "floor 5;clear;wait 5;go stairs", 0, "Hit the huge bell by the stairs twice with V. The tower comes down behind you, all the way to the street. Can you get out?"],
	[0, "FLOORS", "The first gun", "money 1000;floor 1;clear;wait 5;go gun", 0, "A gun rack stands beside the stairs. Buy the gun with F. Is the gun a good first choice, and the price fair?"],
	[0, "FLOORS", "Crows and walkways", "god;ammo;give smg 1;floor 16;go generator", 905298, "Stand in the ring of the drill and watch the crows. No crow flies through steel, and a crow may land over your head and drop in."],
	[0, "FLOORS", "A whole run", "", 0, "Climb out and play one run as far as you get. Too easy, too hard, and where? Do you have to choose what to buy, or are you just poor?"],
	[0, "POCKETS", "The Apache", "god;give apache;floor 2;calm;spawn walker 10;spawn host 3", 0, "Press 3. The Apache shoots parasites first. Do too many parasites still get through?"],
	[0, "POCKETS", "Drone and kamikaze", "god;give drone;give kamikaze;floor 2;calm;spawn walker 10", 0, "Press 3 and 4. Is each drone worth the price?"],
	[0, "POCKETS", "Grave and Judgement", "god;give pit;give judge;floor 2;calm;spawn walker 12", 0, "Press 3 and 4 with enemies near. Is each item worth the price?"],
	[0, "POCKETS", "The coffin crushes an enemy", "god;floor 2;calm;ride;wait 6;spawn walker 6;spawn brute", 0, "Hold the right mouse button close to an enemy. C runs down the brute. Is the coffin heavy enough?"],
	[0, "POCKETS", "The flare", "god;give apache;floor 2;calm", 0, "Press 3 and look at the flare in the hand and on the floor. Does the flare look real?"],
	[0, "POCKETS", "The drone and the bloated", "god;ammo;give drone;floor 3;calm;go middle;spawn floater 3", 0, "Press 3, and shoot a bloated enemy too. Do the drone and the bloated look and sound as different as you want?"],
	[0, "SOUND", "Empty shells", "god;ammo;give sawed;give minigun;floor 1;calm;go 9 14 0", 0, "Shoot on stone and look down. The shells ring where the shells land, and each size sounds different."],
	[0, "SOUND", "Rooms fly past", "floor 10;calm;wait 1;edge;fall", 0, "You hear the rooms fly past, then glass, then nothing at all."],
	[0, "SOUND", "The tower behind you", "god;floor 5;ring 5", 0, "Run and listen. You hear how close the falling tower is, and a warning before a slab lands."],
	[0, "SOUND", "Hands of the tower", "god;floor 1;calm;haunt slap", 2, "Every trap has a warning of the trap's own, and the stone hand breaks as you shoot the hand."],
	[0, "SOUND", "A dark floor", "god;floor 4;clear;wait 1;floor 5;back 4", 0, "Listen. The dead breathe before the dead get up, and something beats against a nailed coffin."],
	[0, "SOUND", "Shots with a throat in your fist", "god;ammo;floor 2;calm;spawn walker 4", 0, "Take an enemy by the throat with F, shoot, and reload the pistol. You hear the grip, the slide over the teeth, and the shots."],
	[68, "FRIENDS", "Play without UPnP", "friend", 0, "Host with UPnP turned off in the router, and let a friend join with the code. The friend gets in."],
	[68, "FRIENDS", "The Wi-Fi goes away", "friend", 0, "A friend plays with you and turns the Wi-Fi off for 15 seconds. The friend is back in the same place soon after."],
	[0, "FRIENDS", "A friend by the wrist", "friend", 0, "One of you goes over the edge, the other presses F there. Hammer F to pull."],
	[0, "FRIENDS", "A friend joins in the middle", "friend", 0, "A friend joins during a tide, a bell or a power cut, and sees the same floor as you."],
	[0, "FRIENDS", "A phone as the tower", "friend", 0, "Not in the menu for now: type haunt invite in the console, then choose SHOW THE CODE AGAIN in the grave and scan the code. Does the phone show the floor, and does each trap work?"],
	[0, "FRIENDS", "Two dying friends", "friend", 0, "Let both players go down. Enemies drag you and the friend side by side, and the first player through a window takes the other player in."],
	[0, "FRIENDS", "Out of the box by the collar", "friend", 0, "One player reaches into the box, the other player presses F from behind. The friend comes out with whatever was in the hand."],
	[0, "FRIENDS", "Throw a friend", "friend", 0, "Point the gravity gun at a friend, click, and click again. The friend flies where you look, boots first through a crowd."],
]

const Settings := preload("res://game/settings.gd")
const Lessons := preload("res://game/lessons.gd") # begin the same way
const FILE := "user://trials.cfg" # the verdicts, for Claude Code to read (notes/trials.md)
const MARKS := {good = Color("ffc84a"), bad = Color("e2452f"), skip = Color("6d8ea3")}

static var now := -1 # the thing the player tries right now, also while the game starts anew
static var file := FILE # the suites have a separate file
static var marks: ConfigFile

static func all_marks() -> ConfigFile:
	if not marks:
		marks = ConfigFile.new()
		Settings.mends(file)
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
	Settings.saves(marks, file)

static func tower(i: int) -> int:
	return ALL[i][4] if ALL[i][4] > 0 else 1

# The next thing without a verdict, from there on and then from the top, or -1.
static func next_after(i: int) -> int:
	for k in ALL.size():
		var at := (i + 1 + k) % ALL.size()
		if mark_of(at) == "":
			return at
	return -1

# Whether the console has helped the player. Such a run is no record, and a run that began in the menu is.
static func helps() -> bool:
	return runs() != ""

# The commands with which a game begins, of the thing to try or of the lesson, and the tower that the commands need.
static func runs() -> String:
	return Lessons.ALL[Lessons.now][Lessons.RUNS] if Lessons.now >= 0 else ALL[now][3] if now >= 0 else ""

static func title() -> String:
	return Lessons.ALL[Lessons.now][Lessons.TITLE] if Lessons.now >= 0 else ALL[now][2] if now >= 0 else ""

static func goes() -> bool:
	return now >= 0 or Lessons.now >= 0

static func where() -> int:
	return Lessons.tower(Lessons.now) if Lessons.now >= 0 else tower(now)

static func groups() -> Array[String]:
	var found: Array[String] = []
	for of: Array in ALL:
		if of[1] not in found:
			found.append(of[1])
	return found
