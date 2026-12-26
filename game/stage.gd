extends RefCounted
# Whose turn it is. A floor has many big moments, and two of them at once are none: the rest of them climbed out in the middle of a
# tide, and everybody held his breath for those who came back over the edge while the giant went on hunting. So there's one at a time, and
# the others wait for the lull after it. Nobody tells this anything: it looks at what's there each time, so nobody can forget to give his
# turn back. Whatever wants to begin something big asks `free_for` first, and tries again later.
#   kaboom  until you're on your feet
#   owed    those you threw off arrive (debt.gd). Until the first of them is over the edge nobody moves, not even a giant
#   heap    the rest of them have climbed out (rest.gd, heap.gd), or are on their way through the floor to you
#   last    the last one (rush.gd), until it bursts
#   bell    it swings
#   corner  a corner of the floor that hangs from a crane is down
#   limbs   everybody's dead, and what's left of them is about to come up
#   breath, feint, tide
# Only the bell doesn't ask. Whoever rings that wants everything at once.

const Arena := preload("res://game/arena.gd")
const FOLLOWS := {limbs = ["heap"], feint = ["tide"], breath = ["tide", "feint"]} # what belongs to it, and needn't wait

var arena: Node3D

func _init(from: Node3D) -> void:
	arena = from

func now() -> String:
	if arena.next or arena.over or arena.wave < 1 or arena.collapse:
		return ""
	if arena.city.kaboom.since < arena.City.Kaboom.ARRIVES + arena.City.Kaboom.CROSSES + 1:
		return "kaboom"
	if arena.debt.phase:
		return "owed"
	if arena.rest.fights() or arena.rest.digs >= 0:
		return "heap"
	var rush: Node3D = arena.rush
	if is_instance_valid(rush.last_one) and rush.last_one.health > 0 and not rush.last_one.is_queued_for_deletion():
		return "last"
	if rush.calls():
		return "bell"
	if arena.crane and arena.crane.falling:
		return "corner"
	if rush.mood in ["breath", "feint", "tide"]:
		return rush.mood
	return "limbs" if arena.alive == 0 and arena.to_spawn == 0 and arena.rest.unfinished() else ""

func free_for(what: String) -> bool:
	var it := now()
	return it in ["", what] or what in FOLLOWS.get(it, [])
