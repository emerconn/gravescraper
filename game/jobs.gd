extends RefCounted
# Which floor has which objective (the user, 2026-12-31: "i want objectives to be required to move on to the next floor, every floor. on the boss floor, the boss is the objective").
# Floors with one of the old goals (goals.gd: power cut, valves, drill, the marked, the bridge) already want something else from the player. On the lift and on the floor that breaks away nobody gets on
# without the ride and the fall. Every other floor from the second on has the objective of the floor's type, and each objective is a separate script that extends job.gd.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Goals := preload("res://game/goals.gd")
const OWN := ["shaft", "lift"] # plans where the way up is the big moment already
const PLANS := {railway = "THE NIGHT TRAIN", studio = "LIVE ON AIR", rift = "THE CRACK"} # plans with an objective, whatever the floor is made of
# The floor's name, or the plan's: [script, title, what the player does].
const ALL := {
	"THE CATHEDRAL": ["altars", "THREE ALTARS", "light the candles, and keep all three burning"],
	"THE GREENHOUSE": ["flytrap", "THE PLANT EATS THE DEAD", "shoot the open heads, and keep the dead away"],
	"THE MORGUE": ["drawers", "THE COLD DRAWERS", "slam every drawer shut, and turn the handle"],
	"THE GARDENS": ["roots", "THREE ROOTS", "cut the roots short, then burn the stumps"],
	"THE GRAVEYARD": ["graves", "BURY THE DEAD", "throw the enemies into the open graves"],
	"THE CATACOMBS": ["skulls", "THE WALL OF BONES", "find the three skulls, and put the skulls back"],
	"THE GALLOWS": ["nooses", "HANG THE ENEMIES", "lure an enemy onto a trapdoor, and pull the lever"],
	"THE REFINERY": ["flarestack", "LIGHT THE FLARE", "open the gas, then shoot the burner of the stack"],
	"THE RIG": ["flarestack", "LIGHT THE FLARE", "open the gas, then shoot the burner of the stack"], # before floor 6, and later HOLD THE DRILL (is_rig in goals.gd)
	"THE BOILERS": ["boilers", "THREE BOILERS", "open the valves until the boilers burst, and run"],
	"THE SCAFFOLD": ["scaffold", "DROP THE SCAFFOLD", "break the striped supports when a crowd stands below"],
	"THE NIGHTCLUB": ["speakers", "KILL THE MUSIC", "smash every speaker, and the dancers lose the beat"],
	"THE OFFICES": ["shredder", "NO PAPER LEAVES THIS FLOOR", "feed every box of files to the shredder, and silence the phones"],
	"THE NIGHT TRAIN": ["railway", "THE TRAIN IS HUNGRY", "call the train, and bring the enemies onto the tracks"],
	"THE BOWELS": ["beats", "KILL THE HEART", "follow the beat, open the wall, and kill the heart"],
	"LIVE ON AIR": ["applause", "GIVE THE DEAD A SHOW", "kill with style, and never the same way twice"],
	"THE CRACK": ["chasm", "SOMETHING CREAKS", "this floor will not hold"], # what there is to do shows with the crack
	"THE HOIST": ["tipper", "TOO MANY ON BOARD", "let a corner down with the winch, hold on, and the enemies slide off"],
}

static var off := false # for tests that are about something else: a floor is over once every enemy is dead

# Which objective a floor has (a key of ALL), or "".
static func of(tower: int, n: int) -> String:
	if off or n < 2 or n % Arena.BOSS_EVERY == 0 or Goals.of(tower, n) != "" or Floors.plan_of(tower, n) in OWN or Floors.falls(tower, n):
		return ""
	var key: String = PLANS.get(Floors.plan_of(tower, n), Floors.theme(tower, n).name)
	return key if key in ALL else ""

static func make(key: String) -> Node3D:
	return load("res://game/%s.gd" % ALL[key][0]).new()
