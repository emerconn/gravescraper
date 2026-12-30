extends Node3D
# Draws every crow (crow.gd) with one call for each kind of part, however many crows there are, and sends the crows at the player.

const Arena := preload("res://game/arena.gd")
const Crow := preload("res://game/crow.gd")
const MOST := 60
const ALOFT := 1 << 9 # the crows' own render layer. The lamps leave that layer out (`shade` in arena.gd), and only the moon throws the shadow of a crow
const GAP := [3.5, 6.5] # seconds between two dives, and after you've killed one. A second or two was no time at all

var arena: Node3D
var middle := Vector3.ZERO # of the crows' circle. The circle follows the player, but not at once.
var turn := 1.0 # which way round
var gap := 2.0 # seconds until another may dive
var parts := {}
var drawn := {} # name of the part: for each copy, which crow the copy belongs to, and where the copy was a step ago

func _ready() -> void:
	process_physics_priority = 1 # after the crows have moved
	Crow.make_models()
	for name: String in Crow.models:
		var birds := MultiMeshInstance3D.new()
		birds.multimesh = MultiMesh.new()
		birds.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		birds.multimesh.use_colors = true
		birds.multimesh.mesh = Crow.models[name].mesh
		birds.multimesh.instance_count = MOST
		birds.multimesh.set_instance_transform(0, Transform3D()) # or the game waits for the graphics chip (notes/glide.md)
		birds.multimesh.visible_instance_count = 0
		if name not in ["eyes", "gut"]:
			birds.material_override = Arena.coat
		if name in ["eyes", "gut", "legs"]:
			birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		birds.multimesh.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4) # on the copies, not on the node (notes/light.md)
		birds.layers = ALOFT
		birds.physics_interpolation_mode = Arena.GLIDES
		drawn[name] = []
		drawn[name].resize(MOST)
		birds.hide()
		add_child(birds)
		parts[name] = birds

func _physics_process(delta: float) -> void:
	var all := get_tree().get_nodes_in_group("crows")
	draw(all)
	if all.is_empty():
		middle = arena.player.position
		return
	middle = middle.lerp(arena.player.position, 1 - exp(-delta * 0.9))
	all = all.filter(func(c: Node3D) -> bool: return c.lives_here()) # the other crows dive at a friend
	gap -= delta
	if gap > 0 or arena.over or arena.player.leech:
		return
	gap = 0.2
	if all.filter(func(c: Node3D) -> bool: return c.mood in ["hover", "dive", "claw", "roost"]).size() >= (1 if arena.wave < 9 else 2):
		return
	all.shuffle()
	for c: Node3D in all:
		if c.may_dive(): # one at a time, because the crow has to look for a way
			if c.comes():
				rest()
			return

func rest() -> void:
	gap = maxf(gap, randf_range(GAP[0], GAP[1]))

func draw(all: Array) -> void:
	var count := {}
	for c: Node3D in all.slice(0, MOST):
		var lit: float = c.tone * lerpf(1.0, 1.9, 1.0 if c.perched else clampf((c.position.distance_to(arena.player.position) - 2.5) / 4, 0, 1)) # or the crows would be black on black up there
		for name: String in c.placed:
			var n: int = count.get(name, 0)
			count[name] = n + 1
			var at: Transform3D = c.placed[name]
			parts[name].multimesh.set_instance_transform(n, at)
			parts[name].multimesh.set_instance_color(n, Color(lit, lit, lit))
			var was: Variant = drawn[name][n]
			if was == null or was[0] != c.get_instance_id() or was[1].distance_to(at.origin) > 1: # another crow, or the crow came in anew
				parts[name].multimesh.reset_instance_physics_interpolation(n)
			drawn[name][n] = [c.get_instance_id(), at.origin]
	for name: String in parts:
		parts[name].multimesh.visible_instance_count = count.get(name, 0)
		parts[name].visible = count.has(name)

# For warmup.gd: one of everything.
func sample() -> void:
	for name: String in parts:
		parts[name].multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		parts[name].multimesh.set_instance_color(0, Color.WHITE)
		parts[name].multimesh.visible_instance_count = 1
		parts[name].show()
