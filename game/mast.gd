extends Node3D
# The crane (crane.gd is the floor that hangs from the crane): a mast that comes up from the street beside the tower, an arm as long as
# a street is wide, red lights, and a hook. The crane stands in the city, so the crane leans the way the city does (lean.gd), and belongs to no floor:
# the crane is up there from the start of the floor before, and goes back down once the player has left the floor the crane carried.
# There's only one crane, `arena.mast`, and `of` finds the crane or puts the crane up.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/crane_look.gd")
const HOOK := 21.0 # how high over the floor the hook hangs
const STANDS := Vector3(30, 0, -28) # from the middle of the tower. The arm swings from there, and out over the cemetery
const ARM := 13.0 # how high the arm is over the hook
const RISES := 7.0 # seconds until the whole crane is up
const LOW := 105.0 # metres further down, where nobody sees the crane
const ASIDE := 1.5 # how far to the side the arm waits, in radians

var arena: Node3D
var number := 0 # the floor the crane is here for
var arm := Node3D.new()
var cable := Node3D.new()
var block := Node3D.new() # an empty hook, as long as nothing hangs on the hook
var red: Array[MeshInstance3D] = []
var up := 0.0 # 0-1, how far the crane has come up
var goes := false
var hook: Variant = null # where the crane's floor wants the hook, or null
var aside := 1.0 # and how far from there the hook is
var way := 0.0 # where the arm looks

static func of(from: Node3D, floor_number: int) -> Node3D:
	var was: Variant = from.mast
	if is_instance_valid(was) and was.number == floor_number and not was.goes:
		return was
	if is_instance_valid(was):
		was.goes = true
	var m := new()
	m.arena = from
	m.number = floor_number
	from.mast = m
	from.game.add_child(m)
	return m

# A floor begins: does the next floor hang from a crane, or is this floor done with the crane?
static func looks_ahead(from: Node3D) -> void:
	var n: int = from.wave
	if from.Floors.plan_of(from.tower_seed, n + 1) == "crane":
		of(from, n + 1)
	elif is_instance_valid(from.mast) and from.mast.number != n:
		from.mast.goes = true

func _ready() -> void:
	top_level = true
	var ground: float = Arena.floor_y(number)
	var foot: Vector3 = arena.city.middle * Vector3(1, 0, 1) + STANDS
	arm.position = foot + Vector3.UP * (ground + HOOK + ARM)
	add_child(arm)
	for at in Look.lamps():
		var one := Arena.mesh_box(Vector3.ONE * 0.7, Arena.glow(Color("ff1c10"), 5.0), at)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(one)
		red.append(one)
	cable.position = Vector3(0, 0, -Vector2(STANDS.x, STANDS.z).length())
	arm.add_child(cable)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.35, 0.35]:
			cable.add_child(Arena.mesh_box(Vector3(0.09, 1, 0.09), Look.paint(Look.DARK, 0.5), Vector3(x, -0.5, z)))
	arm.add_child(block)
	way = atan2(STANDS.x, STANDS.z) # towards the tower
	_process(0)
	for part: Callable in [func() -> void: Look.draw(self, Look.mast(foot, arena.city.STREET, ground + HOOK + ARM), false), func() -> void: Look.draw(arm, Look.arm(Vector2(STANDS.x, STANDS.z).length())), func() -> void: Look.draw(block, Look.hook())]:
		part.call()
		await get_tree().process_frame # the crane is still far below

func _process(delta: float) -> void:
	if arena.get_tree().paused and delta > 0:
		return
	up = move_toward(up, float(not goes or aside < 0.6), delta / RISES) # the arm turns away first
	if goes and up <= 0:
		if arena.mast == self:
			arena.mast = null
		queue_free()
		return
	aside = move_toward(aside, float(hook == null), delta / 4.0)
	var low := LOW * pow(1 - up, 2.2)
	global_transform = arena.lean.laid * Transform3D(Basis(), Vector3.DOWN * low)
	var drop := 9.0
	if hook != null:
		var to: Vector3 = hook - arm.position
		way = atan2(-to.x, -to.z)
		drop = -to.y - 3.4
		cable.position.z = -Vector2(to.x, to.z).length()
	arm.rotation.y = way - ASIDE * smoothstep(0, 1, aside)
	cable.scale.y = maxf(lerpf(drop, 9.0, aside), 0.2)
	block.visible = hook == null
	block.position = cable.position + Vector3.DOWN * (cable.scale.y + 3.4)
	for i in red.size():
		red[i].visible = fposmod(Time.get_ticks_msec() / 1000.0 * 0.7 + i * 0.13, 1.0) < 0.55
