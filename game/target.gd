extends Node3D
# The target opposite the gunsmith (issue 43): a coffin lid on a post with a zombie painted on, to try a gun with new parts. The lid rocks with every hit and
# keeps the holes. A counter over the lid adds up what the player's shots did, until the player holds fire. Rounds that hit the target cost nothing.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const FAR := [7.4, 6.6, 8.2, 5.8, 9.0, 5.0] # metres from the bench, the best first
const HOLDS := 1.3 # seconds without a hit, and the next hit counts from nothing again
const SHOWS := 5.0 # and so long the number stays
const HOLES := 70
const DEEP := 2.9 # how far under the floor the target starts
const HEAD := [Vector2(0, 1.68), 0.17] # the middle, and how far around: a hit there counts like a hit on a real head
const PLANKS := [[0.3, 0.6], [0.35, 0.72], [0.4, 0.86], [0.42, 0.98], [0.3, 0.84], [0.28, 0.64]] # from the feet up: how high and how wide each part is, as on the coffins (shop.gd)

var arena: Node3D
var lid := Node3D.new() # rocks on a hinge at the foot
var holes: MultiMeshInstance3D
var counter: Label3D
var made := 0
var sum := 0
var quiet := INF # seconds since the last hit
var tilt := 0.0
var speed := 0.0
var given := -1 # the step when the last round was given back: buckshot counts as one round

# Opposite the bench, where the player turns round with the gun. Nothing, if there's no room.
static func stands(from: Node3D, bench: Vector3, turn: float) -> void:
	var way := Basis(Vector3.UP, turn).z
	for far: float in FAR:
		var at := bench + way * far
		var cell: Vector2i = from.cell_of(at)
		if from.map.get(cell, " ") != "." or from.yard.market.any(func(m: Array) -> bool: return m[2].is_finite() and m[2].distance_to(at) < 2.6):
			continue
		var up: Vector3 = Vector3.UP * (from.floor_y(from.wave) + 1.5)
		if from.ray(bench * Vector3(1, 0, 1) + way * 1.5 + up, at * Vector3(1, 0, 1) + up, from.WORLD):
			continue
		var one: Node3D = load("res://game/target.gd").new()
		one.arena = from
		one.position = at
		one.rotation.y = turn + PI
		from.level.add_child(one)
		from.in_the_way(at)
		return

func _ready() -> void:
	name = "target"
	var parts := []
	var high := 0.12
	for k in PLANKS.size():
		var size := Vector3(PLANKS[k][1], PLANKS[k][0], 0.07)
		for side: float in [-1, 0, 1]: # three boards beside each other
			parts.append([Vector3(side * size.x / 3, high + size.y / 2, -0.01), Vector3(size.x / 3 - 0.012, size.y - 0.006, 0.07), ["8a6034", "7a542c", "966a3c"][(k + int(side) + 3) % 3]])
		high += size.y
	parts.append([Vector3(0, 1.1, -0.07), Vector3(0.14, 2.2, 0.08), "3b2817"])
	for y: float in [0.5, 1.5]:
		parts.append([Vector3(0, y, -0.055), Vector3(0.7, 0.09, 0.04), "3b2817"])
	# The zombie, painted on by hand: sickly green, a red heart, and rings to aim at
	for b: Array in [[0, 1.68, 0.26, 0.28, "a3bd6a"], [0, 1.2, 0.4, 0.58, "6f8a52"], [-0.28, 1.28, 0.1, 0.46, "a3bd6a"], [0.28, 1.28, 0.1, 0.46, "a3bd6a"], [-0.11, 0.62, 0.14, 0.54, "5a6a48"], [0.11, 0.62, 0.14, 0.54, "5a6a48"]]:
		parts.append([Vector3(b[0], b[1], 0.028), Vector3(b[2], b[3], 0.008), b[4]])
	for b: Array in [[-0.06, 1.72, 0.055, 0.055, "1a0c08"], [0.06, 1.72, 0.055, 0.055, "1a0c08"], [0, 1.6, 0.15, 0.035, "1a0c08"], [-0.05, 1.603, 0.022, 0.024, "d8cfae", 0.002], [0.03, 1.597, 0.022, 0.024, "d8cfae", 0.002], [0.07, 1.27, 0.09, 0.09, "!ff2a1a"]]:
		parts.append([Vector3(b[0], b[1], 0.035 + (b[5] if b.size() > 5 else 0.0)), Vector3(b[2], b[3], 0.008), b[4]]) # the teeth stand out of the mouth, or teeth and mouth flicker
	for ring: Array in [[Vector2(0.07, 1.27), 0.17], [Vector2(0, 1.68), 0.36]]: # around the heart and around the head
		for k in 4:
			var out: Vector2 = Vector2.from_angle(k * PI / 2) * ring[1] / 2
			parts.append([Vector3(ring[0].x + out.x, ring[0].y + out.y, 0.034), Vector3(0.018 if k % 2 == 0 else ring[1], ring[1] if k % 2 == 0 else 0.018, 0.006), "!fff0c8"])
	draw(lid, parts)
	add_child(lid)
	draw(self, [[Vector3(0, 0.06, -0.02), Vector3(1.0, 0.12, 0.5), "3b2817"], [Vector3(0, 0.16, 0.02), Vector3(0.24, 0.12, 0.16), "5a636a"], [Vector3(-0.5, 1.4, -0.2), Vector3(0.09, 2.8, 0.09), "4a321c"], [Vector3(0.5, 1.4, -0.2), Vector3(0.09, 2.8, 0.09), "4a321c"], [Vector3(0, 2.76, -0.2), Vector3(1.2, 0.42, 0.08), "2e2a24"], [Vector3(0, 2.98, -0.19), Vector3(1.24, 0.03, 0.12), "8a6a2c"]])
	draw(self, [[Vector3(0, 2.34, 0.12), Vector3(0.05, 0.05, 0.6), "2b2f33"], [Vector3(0, 2.3, 0.42), Vector3(0.6, 0.05, 0.14), "2b2f33"], [Vector3(0, 2.27, 0.42), Vector3(0.52, 0.02, 0.09), "!ffd8a0"]]) # a lamp on an arm
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd8a0")
	lamp.light_energy = 2.2
	lamp.omni_range = 4.5
	lamp.position = Vector3(0, 2.1, 0.75)
	add_child(lamp)
	var boards := []
	high = 0.12
	for plank: Array in PLANKS:
		boards.append([Vector3(0, high + plank[0] / 2, -0.01), Vector3(plank[1], plank[0], 0.09)])
		high += plank[0]
	Arena.hard(self, boards).set_meta("target", self)
	var copies := Arena.box_copies(HOLES)
	for i in HOLES:
		copies.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		copies.set_instance_color(i, Color("0c0806"))
	holes = Arena.drawn(copies, Arena.ink(Arena.matte(Color("0c0806")))[0])
	lid.add_child(holes)
	counter = Label3D.new()
	counter.font_size = 40
	counter.outline_size = 12
	counter.double_sided = false
	counter.pixel_size = 0.0075
	counter.modulate = Color("ffc860")
	counter.position = Vector3(0, 2.76, -0.13)
	add_child(counter)
	var to := position.y
	position.y = to - DEEP
	var up := create_tween()
	up.tween_interval(1.8)
	up.tween_callback(func() -> void: arena.only_here(arena.dig.bind(global_position + Vector3.UP * (DEEP + 0.1), 0.6)))
	up.tween_property(self, "position:y", to, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func draw(root: Node3D, parts: Array) -> void:
	var paint := Dressing.new({}, 0)
	Arena.batch(root, parts.map(func(b: Array) -> Array: return [Transform3D(Basis.IDENTITY, b[0]), b[1], Arena.glow(Color(b[2].substr(1)), 0.9) if b[2].begins_with("!") else paint.coated(b[2])]))

# A shot, an arrow or a ray hits the lid there (trace in shots.gd).
func struck(at: Vector3, way: Vector3) -> void:
	var here := lid.global_transform.affine_inverse() * at
	var me: CharacterBody3D = arena.player
	var stats: Dictionary = me.weapon().stats
	var head: bool = Vector2(here.x, here.y).distance_to(HEAD[0]) < HEAD[1]
	if quiet > HOLDS:
		sum = 0
	quiet = 0.0
	sum += int(stats.damage * arena.Player.Guns.at_range(stats, me.global_position.distance_to(at)) * (me.shots.HEADSHOT if head else 1.0))
	counter.text = str(sum)
	var wide := randf_range(0.022, 0.034) * (1.4 if stats.damage > 100 else 1.0)
	holes.multimesh.set_instance_transform(made % HOLES, Transform3D(Basis(Vector3.BACK, randf() * TAU).scaled(Vector3(wide, wide, 0.012)), Vector3(here.x, here.y, 0.042)))
	made += 1
	speed += clampf(stats.damage / 45.0, 0.35, 4.0) * -signf((global_basis.inverse() * way).z)
	arena.only_here(func() -> void:
		var bits = arena.burst(at, Color("b08a5a"), 7, 0.03)
		bits.direction = -way + Vector3.UP * 0.4
		bits.spread = 50)
	if given != Engine.get_physics_frames() or head:
		get_tree().create_timer(0.085, false).timeout.connect(arena.play.bind("lid_skull" if head else "lid_body", at))
	if given != Engine.get_physics_frames(): # the player tries the gun for nothing
		given = Engine.get_physics_frames()
		me.weapon().reserve = mini(me.weapon().reserve + 1, stats.reserve)

func _physics_process(delta: float) -> void:
	quiet += delta
	if quiet > SHOWS and counter.text:
		counter.text = ""
	speed += (-tilt * 160 - speed * 5) * delta
	tilt = clampf(tilt + speed * delta, -0.3, 0.3)
	lid.rotation.x = tilt
