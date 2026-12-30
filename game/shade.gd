extends Node3D
# The shadow of a body that stands there and never stands quite still: the player, a friend, and the enemies who hang into the hole of the stairs. When a thing that throws a shadow moves by a hair, every lamp
# in reach draws all shadows around the lamp anew. So a player who only breathed made the lamps of a cleared floor draw 4,000 shadows in each frame instead of 800 (#58).
# What is seen throws no shadow any more. Each piece has a twin that nobody sees and that throws the shadow, and the twins only follow once a piece has moved a centimetre or so,
# all twins at once, and never more often than the game steps (enemies don't move more often either). A small movement also waits for the next beat, the same beat for everything that sways
# or creeps: three bodies that each moved the shadow at another moment kept the lamps as busy as before.

const Near := preload("res://game/near.gd")
const TURNS := 2.5 # times as far as a piece may move, the end of an axis one metre long may go
const BEAT := 6 # steps: ten times a second
const SOON := 4.0 # times as far as a piece may move, and the shadow doesn't wait for the beat: a player who walks
const LOOKS := 15 # steps from one look for new pieces to the next: another gun, a hand that has come off

var of: Node3D
var pairs := [] # [what is seen, the twin, how the thing threw a shadow before, and which cameras saw the thing]
var due := 0
var step_was := -1
var far := 0.0 # metres a piece may move until the shadow follows
var own := 0 # the twins' own render layer, so a flashlight can leave the twins out (torch.gd)

func _init(from: Node3D, follows_after := 0.012, layer := 0) -> void:
	of = from
	own = layer
	far = follows_after
	top_level = true
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 100 # once everything is where the player sees everything

# Whatever creeps or sways, and makes lamps draw all shadows anew, moves the shadow or the lamp only now: the lantern, the lamps of a fire, what a fire eats.
static func beats() -> bool:
	return Engine.get_physics_frames() % BEAT == 0

func gathers() -> void:
	for p: Array in pairs.duplicate():
		if is_instance_valid(p[0]) and of.is_ancestor_of(p[0]):
			if p[0] is MeshInstance3D and p[1].mesh != p[0].mesh: # a piece has been shot out
				p[1].mesh = p[0].mesh
			continue
		if is_instance_valid(p[0]): # the thing belongs to another part of the game now
			p[0].cast_shadow = p[2]
			p[0].layers = p[3]
		p[1].queue_free()
		pairs.erase(p)
	for m: GeometryInstance3D in of.find_children("*", "GeometryInstance3D", true, false):
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not (m is MeshInstance3D or m is MultiMeshInstance3D) or m.get_parent() == self or m.is_queued_for_deletion():
			continue
		var twin: GeometryInstance3D = MeshInstance3D.new() if m is MeshInstance3D else MultiMeshInstance3D.new()
		if m is MeshInstance3D:
			twin.mesh = m.mesh
		else:
			twin.multimesh = m.multimesh
		twin.material_override = Near.plain(m.material_override)
		twin.layers = own if own else m.layers
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		twin.visible = m.is_visible_in_tree()
		twin.transform = m.global_transform
		add_child(twin)
		pairs.append([m, twin, m.cast_shadow, m.layers])
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: # was never seen, and still nobody may see the thing
			m.layers = 0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# From now on the pieces throw the pieces' own shadows again.
func ends() -> void:
	for p: Array in pairs:
		if is_instance_valid(p[0]):
			p[0].cast_shadow = p[2]
			p[0].layers = p[3]
	pairs.clear()
	queue_free()

func _process(_delta: float) -> void:
	if not is_instance_valid(of):
		queue_free()
	if Engine.get_physics_frames() == step_was or is_queued_for_deletion():
		return
	step_was = Engine.get_physics_frames()
	due -= 1
	if due <= 0:
		due = LOOKS
		gathers()
	if not is_visible_in_tree(): # no shadow for now
		return
	var moved := false
	var enough := far * (1.0 if beats() else SOON)
	for p: Array in pairs:
		if not is_instance_valid(p[0]):
			p[1].hide()
			due = 0
			continue
		var seen: bool = p[0].is_visible_in_tree()
		if p[1].visible != seen:
			p[1].visible = seen
			moved = true
		if seen and not moved:
			var a: Transform3D = p[0].global_transform
			var b: Transform3D = p[1].transform
			moved = a.origin.distance_to(b.origin) > enough or maxf(a.basis.x.distance_to(b.basis.x), a.basis.z.distance_to(b.basis.z)) > enough * TURNS
	if moved:
		for p: Array in pairs:
			if p[1].visible:
				p[1].transform = p[0].global_transform
