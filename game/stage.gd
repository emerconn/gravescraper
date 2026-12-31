extends RefCounted
# Which big moment has the turn. A floor has many big moments, and two at once are none: the limbs climbed out in the middle of a
# tide, and all enemies held still for the thrown enemies that came back over the edge while the giant went on hunting. So there's one moment at a time, and
# the other moments wait for the lull afterwards. Nobody tells this script anything: the script looks at what's there each time, so nobody can forget to give a
# turn back. Whatever wants to begin something big asks `free_for` first, and tries again later.
#   kaboom  until you're on your feet
#   freefall  the floor breaks, and everybody falls
#   lift    the lift goes up (lift.gd)
#   slab    the next floor comes down on this floor (slab.gd), until everybody in the hole is dead
#   owed    enemies the player threw off arrive (debt.gd). Until the first such enemy is over the edge nobody moves, not even a giant
#   heap    the limbs have climbed out (rest.gd, heap.gd), or are on the way through the floor to the player
#   last    the last enemy (rush.gd), until the enemy bursts
#   bell    the bell swings
#   bridge  the tower next door falls, or lies against the floor (bridge.gd)
#   hand    the giant's hand is on the floor (colossus_hand.gd). Tides go on meanwhile, because the hand takes enemies too
#   corner  a corner of the floor that hangs from a crane is down
#   limbs   every enemy is dead, and what's left of the dead is about to come up
#   worm    the worm is on the way through the floor (worm.gd). The worm also comes in the middle of a tide that is all here
#   breath, feint, tide
#   ride    the player sits on a brute (ride.gd). A tide goes on meanwhile, but nothing new begins
# Only the bell doesn't ask. A player who rings the bell wants everything at once.

const FOLLOWS := {hand = ["breath", "feint", "tide"], limbs = ["heap"], feint = ["tide"], tide = ["worm"], breath = ["tide", "feint"]} # what belongs to the moment, and needn't wait

var arena: Node3D

func _init(from: Node3D) -> void:
	arena = from

func now() -> String:
	if arena.next or arena.over or arena.wave < 1 or arena.collapse:
		return ""
	if arena.city.kaboom.since < arena.City.Kaboom.ARRIVES + arena.City.Kaboom.CROSSES + 1:
		return "kaboom"
	if arena.freefall.how:
		return "freefall"
	if arena.slab and arena.slab.is_on():
		return "slab"
	if arena.lift and arena.lift.rides():
		return "lift"
	if arena.debt.phase:
		return "owed"
	if arena.rest.fights() or arena.rest.digs >= 0:
		return "heap"
	var rush: Node3D = arena.rush
	if is_instance_valid(rush.last_one) and rush.last_one.health > 0 and not rush.last_one.is_queued_for_deletion():
		return "last"
	if rush.calls():
		return "bell"
	if arena.goal and arena.goal.bridge and arena.goal.bridge.is_busy():
		return "bridge"
	if is_instance_valid(arena.city.colossus.hand):
		return "hand"
	if arena.crane and arena.crane.falling:
		return "corner"
	if arena.worm.comes():
		return "worm"
	if rush.mood in ["breath", "feint", "tide"]:
		return rush.mood
	if arena.player.holds.has("ride"):
		return "ride"
	return "limbs" if arena.alive == 0 and arena.to_spawn == 0 and arena.rest.unfinished() else ""

func free_for(what: String) -> bool:
	var act := now()
	return act in ["", what] or what in FOLLOWS.get(act, [])
