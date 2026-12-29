extends Node3D
# A dead man kneeling who holds a gun out to the player. As long as the player has nothing but the pistol, the gun after a floor isn't on a
# board behind the coffins: the dead man comes up out of the ground on the player's way there, under a lantern, turns to the player wherever the player goes, and lifts
# the gun to the player. What the player can't pay the dead man pulls back. Once the player has the gun the dead man's hands are empty, and the dead man goes back down.
# The offer is a stand like any other (shop.gd, kind "gun"), and this script is only what the dead man looks like, and where the dead man stands (`spot`).

const Arena := preload("res://game/arena.gd")
const Rest := preload("res://game/rest.gd")
const Bodies := preload("res://game/bodies.gd")
const Guns := preload("res://game/guns.gd")
const Floors := preload("res://game/floors.gd")
const Shade := preload("res://game/shade.gd")
const FLAT := Vector3(1, 0, 1)
const LONG := 1.12 # metres the offered gun is, a little more than the real length, because the player should see the gun from far off
const HOLDS := Vector3(0, 1.62, -0.3) # where, with the gun's side in front of the dead man
const GIVES := 1.3 # seconds the dead man's hands stay up once the hands are empty
const AWAY := 3.4 # metres from the player when the dead man comes up, at least
const HANGS := Vector3(0, -0.3, -0.45) # where the light is in the lantern
const NEAR := 8.0 # metres from which on the dead man throws a shadow and the lantern swings: both make every lamp around draw all shadows anew
const BESIDE := 1.7 # and from the way the player goes, so that the dead man isn't in the way

var arena: Node3D
var gun: Node3D
var tag: Node3D
var body: Array = [] # [piece, joint, which way the piece hangs, the piece's front]
var head := {}
var arms: Array = [] # Rest.Limb, left and right
var lantern := Node3D.new() # over the dead man's head, on a separate gallows
var lamp := OmniLight3D.new()
var ground := Node3D.new() # the gallows, the earth and the candles, which stay as the dead man turns. The stand adds the ground (shop.gd)
var t := 0.0
var lifts := 0.0 # how far the dead man holds the gun out, 0 to 1
var bows := 1.0 # how far the dead man's head hangs
var rattle := 0.0
var shrinks := 0.0 # seconds the dead man holds the gun back
var shade := Shade.new(self, 0.03)
var empty := -1.0 # seconds since the player took the gun
var tips: Array[Vector3] = [Vector3.INF, Vector3.INF]

# You're climbing with what you began with.
static func needed(p: CharacterBody3D) -> bool:
	return p.guns.size() == 1 and p.guns[0].id == "pistol" and p.guns[0].get("level", 0) == 0

# On the player's way to the stairs, where the player sees the dead man from afar: in front of the coffins or beside the stairs, where nothing else may stand.
static func spot(arena: Node3D) -> Vector3:
	var p: Vector3 = arena.player.position
	var view: Vector3 = (-arena.player.basis.z * FLAT).normalized()
	var way: Array = arena.path(p, arena.stairs_foot()).map(func(c: Vector2i) -> Vector3: return arena.cell_center(c.x, c.y))
	var stands: Array = arena.yard.market.map(func(m: Array) -> Vector3: return m[2]) + arena.get_tree().get_nodes_in_group("shops").filter(func(s: Node3D) -> bool: return s.get_parent() == arena.level).map(func(s: Node3D) -> Vector3: return s.position)
	stands = stands.filter(func(at: Vector3) -> bool: return at.is_finite())
	for k in 3: # and where you stand to look at the coffins
		stands.append(arena.by_stairs(arena.yard.ALTAR.x + (k - 1) * 1.6, arena.yard.ALTAR.y - 1.9))
	var ground: float = arena.floor_y(arena.wave)
	var best := -INF
	var found: Vector3 = arena.by_stairs(1.3, 8.6)
	for area: Rect2i in [Floors.landing(arena.wave), Floors.lane(arena.wave)]:
		for x in range(area.position.x, area.end.x):
			for y in range(area.position.y, area.end.y):
				var at: Vector3 = arena.cell_center(x, y)
				if arena.map.get(Vector2i(x, y), " ") != "." or Floors.near_stairs(Vector2i(x, y)) or stands.any(func(s: Vector3) -> bool: return ((s - at) * FLAT).length() < 2.6):
					continue
				var off: Vector3 = (at - p) * FLAT
				if off.length() < AWAY:
					continue
				var beside := 9.0
				var comes := 0 # how far along the way the player passes the dead man
				for i in way.size():
					var far: float = ((way[i] - at) * FLAT).length()
					if far < beside:
						beside = far
						comes = i
				var good := -absf(beside - BESIDE) * 1.2 - comes * 0.12
				var sees := func(from: Vector3) -> bool: # past the other stands, which aren't there yet
					return stands.all(func(s: Vector3) -> bool: return ((Geometry3D.get_closest_point_to_segment(s * FLAT, from * FLAT, at * FLAT) - s) * FLAT).length() > 1.2) \
							and arena.ray(from * FLAT + Vector3.UP * (ground + 1.6), at * FLAT + Vector3.UP * (ground + 1.6), Arena.WORLD).is_empty()
				if off.length() < 14 and sees.call(p): # the player sees the dead man from where the player is
					good += 1.5 + 1.5 * view.dot(off.normalized())
				for i in range(0, way.size() - 2): # or on your way, straight ahead
					var to: Vector3 = (at - way[i]) * FLAT
					if to.length() > 3 and to.length() < 14 and to.normalized().dot(((way[mini(i + 3, way.size() - 1)] - way[i]) * FLAT).normalized()) > 0.8 and sees.call(way[i]):
						good += 0.6
				good -= 2.6 * maxf(4.2 - stands.reduce(func(least: float, s: Vector3) -> float: return minf(least, ((s - at) * FLAT).length()), 9.0), 0) # or F would mean something else
				if good > best:
					best = good
					found = at
	return found

func _init(from: Node3D, item: String) -> void:
	arena = from
	name = "offer"
	var look := Bodies.LOOKS + Bodies.GUISES.find("soldier")
	for part: Array in [["hips", Vector3(0, 0.6, 0.02), Vector3(0, -1, 0), Vector3.FORWARD], ["chest", Vector3(0, 0.58, 0), Vector3(0, -1, 0.12), Vector3.FORWARD],
			["thigh0", Vector3(-0.13, 0.46, 0), Vector3(-0.12, -1, -0.3), Vector3.FORWARD], ["thigh1", Vector3(0.13, 0.46, 0), Vector3(0.12, -1, -0.3), Vector3.FORWARD],
			["shin0", Vector3(-0.17, 0.13, -0.1), Vector3(0, -0.1, 1), Vector3.DOWN], ["shin1", Vector3(0.17, 0.13, -0.1), Vector3(0, -0.1, 1), Vector3.DOWN]]:
		body.append([piece(look, part[0]), part[1], part[2].normalized(), part[3]])
	head = piece(look, "head")
	Rest.light_eyes(head.mesh, head, Color("ffd23a"))
	for side in 2:
		arms.append(Rest.Limb.new([piece(look, "arm%d" % side), piece(look, "hand%d" % side)]))
	gun = Guns.displayed(item, 0, LONG)
	add_child(gun)
	Arena.shadeless(gun)
	tag = Node3D.new() # what the dead man wants for the gun
	tag.add_child(Arena.mesh_box(Vector3(0.012, 0.16, 0.012), Arena.matte(Color("8a7a58")), Vector3(0, 0.17, 0)))
	tag.add_child(Arena.mesh_box(Vector3(0.44, 0.2, 0.014), Arena.matte(Color("e2d6b0"))))
	tag.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.02), Arena.matte(Color("5a4a30")), Vector3(0, 0.07, 0)))
	add_child(tag)
	Arena.shadeless(tag)
	for side: float in [1, -1]: # the player may come from behind the dead man
		var price := Label3D.new()
		price.text = "$%d" % Guns.ALL[item].price
		price.font_size = 40
		price.outline_size = 0
		price.pixel_size = 0.0042
		price.modulate = Color("7a1008")
		price.position = Vector3(0, -0.02, -0.012 * side)
		price.rotation.y = PI if side > 0 else 0.0
		tag.add_child(price)
	lamp.light_color = Color("ffe2b0")
	lamp.omni_range = 8.5
	lamp.light_energy = 0.0
	lamp.top_level = true # the light follows the swinging lantern in steps of a centimetre (_process)
	lantern.position = Vector3(0, 2.86, -0.5)
	add_child(lamp)
	for b: Array in [[Vector3(0.02, 0.3, 0.02), Vector3(0, -0.12, 0), "1c1a18"], [Vector3(0.26, 0.05, 0.26), Vector3(0, -0.28, 0), "2a2622"], [Vector3(0.26, 0.05, 0.26), Vector3(0, -0.56, 0), "2a2622"]]:
		lantern.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
	lantern.add_child(Arena.mesh_box(Vector3(0.17, 0.23, 0.17), Arena.glow(Color("ffc870"), 3.0), Vector3(0, -0.42, 0)))
	add_child(lantern)
	Arena.shadeless(lantern)
	var still := []
	var beam := func(from_here: Vector3, to_there: Vector3, thick: float) -> void:
		still.append([Transform3D(Basis.looking_at(to_there - from_here, Vector3.UP if absf((to_there - from_here).normalized().y) < 0.95 else Vector3.RIGHT), (from_here + to_there) / 2), Vector3(thick, thick, from_here.distance_to(to_there)), Arena.matte(Color("4a3524"))])
	beam.call(Vector3(0.85, 0, 0.5), Vector3(0.8, 2.98, 0.42), 0.13)
	beam.call(Vector3(0.98, 2.92, 0.62), Vector3(-0.08, 2.9, -0.58), 0.1)
	beam.call(Vector3(0.81, 2.35, 0.43), Vector3(0.42, 2.9, -0.02), 0.07)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(item)
	for k in 22: # the ground the dead man came up through
		var a := k * 2.399
		var far := rng.randf_range(0.5, 0.85)
		var big := Vector3.ONE * rng.randf_range(0.1, 0.24)
		still.append([Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())), Vector3(cos(a) * far, 0.03, sin(a) * far + 0.1)), big, Arena.matte(Color(["3a2818", "261a10", "4a3420"][k % 3]))])
	for k in 6: # and the candles that burn around the dead man
		var a := PI + (k - 2.5) * 0.42
		var at := Vector3(sin(a) * 0.92, 0, cos(a) * 0.92)
		var high := rng.randf_range(0.1, 0.26)
		still.append([Transform3D(Basis(), at + Vector3.UP * high / 2), Vector3(0.075, high, 0.075), Arena.matte(Color("d8ccb0"))])
		still.append([Transform3D(Basis(), at + Vector3.UP * (high + 0.05)), Vector3(0.04, 0.08, 0.04), Arena.glow(Color("ffb040"), 2.2)])
	Arena.batch(ground, still)
	add_child(shade)

func piece(look: int, part: String) -> Dictionary:
	var bone: Dictionary = Rest.scrap("walker", look, part)
	bone.mesh = MeshInstance3D.new()
	bone.mesh.mesh = bone.shape
	bone.mesh.material_override = Arena.flesh
	add_child(bone.mesh)
	return bone

# Which way the dead man looks when the dead man comes up.
func faces(at: Vector3) -> void:
	var to: Vector3 = (at - global_position) * FLAT
	if to.length() > 0.1:
		global_rotation.y = atan2(-to.x, -to.z)
		ground.rotation = rotation

func _process(delta: float) -> void:
	t += delta
	var p = arena.player
	var to: Vector3 = (p.position - global_position) * FLAT
	var far := to.length()
	if empty < 0 and to.length() > 0.3: # kneeling, in jerks
		var off := wrapf(atan2(-to.x, -to.z) - global_rotation.y, -PI, PI)
		global_rotation.y += off * (1 - exp(-delta * (0.6 + 3.2 * maxf(sin(t * 5.0), 0))))
	shrinks = maxf(shrinks - delta, 0)
	var held_back := smoothstep(0, 0.3, shrinks)
	lifts = lerpf(lifts, (1.0 if far < 6 else 0.55 + 0.2 * sin(t * 1.7)) * (1 - held_back), 1 - exp(-delta * 4))
	bows = lerpf(bows, 0.1 if far < 7 and empty < 0 else 1.0, 1 - exp(-delta * 2.5))
	lamp.light_energy = lerpf(lamp.light_energy, (5.0 if empty < 0 else 0.0) * (0.94 + 0.06 * sin(t * 23) * sin(t * 7)), 1 - exp(-delta * 3))
	if far < NEAR:
		lantern.rotation = Vector3(0.1 * sin(t * 1.9), 0, 0.13 * sin(t * 1.5 + 1))
	shade.visible = far < NEAR
	var hangs := lantern.global_transform * HANGS
	if hangs.distance_to(lamp.position) > 0.01 and Shade.beats(): # a lamp that moves draws all shadows anew: a thousand in each frame, while the lantern swings by 4 cm in two seconds
		lamp.position = hangs
	if empty < 0 and far < 7 and is_visible_in_tree() and absf(p.position.y - global_position.y) < 2.5:
		var chest := global_position + Vector3.UP
		var cycle := t * 2.1 + PI * 0.5
		if floori(cycle / PI) != floori((cycle - delta * 2.1) / PI):
			arena.play("soldier_in" if cos(t * 2.1) > 0 else "soldier_out", chest)
		rattle -= delta
		if rattle <= 0 and lifts > 0.77 and shrinks <= 0:
			arena.play("shaking_stock", gun.global_position, randf_range(0.81, 1.14))
			rattle = randf_range(0.72, 1.58)
	var breath := sin(t * 2.1) * 0.012
	var shakes := Vector3(sin(t * 31), sin(t * 27 + 1), 0) * 0.004 * lifts
	for b: Array in body:
		put(b[0], b[1] + Vector3.UP * (breath if b[1].y > 0.55 else 0.0), b[2], b[3])
	put(head, Vector3(0, 1.1 + breath, -0.07), Vector3(0, -1, 0.15 + 0.75 * bows).normalized(), Vector3(0, -0.8 * bows, -1).normalized())
	var at := HOLDS + Vector3(0, 0.1 * lifts - 0.42 * held_back, -0.2 * lifts + 0.16 * held_back) + shakes
	if empty >= 0:
		empty += delta
		at = at.lerp(Vector3(0, 0.75, -0.3), smoothstep(GIVES * 0.5, GIVES * 1.4, empty))
	gun.position = at
	gun.rotation = Vector3(-0.35 - 0.2 * sin(t * 1.3), 0, 0.05 * sin(t * 0.9))
	gun.visible = empty < 0
	tag.visible = empty < 0
	tag.position = at + Vector3(-0.5, -0.3, -0.06)
	tag.rotation = Vector3(0.1 * sin(t * 2.2), 0.25 * sin(t * 1.1), 0.12 * sin(t * 1.9))
	for side in 2:
		var s := side * 2.0 - 1
		var shoulder := Vector3(s * 0.37, 1.02 + breath, -0.04)
		var grip := at + Vector3(s * (0.3 if empty < 0 else 0.24), -0.09, 0.02)
		tips[side] = grip if not tips[side].is_finite() else tips[side].lerp(grip, 1 - exp(-delta * 14))
		arms[side].pose(global_transform * shoulder, global_transform * tips[side], global_basis * Vector3(s * 0.7, -0.5, 0.3))

# In the dead man's own space.
func put(bone: Dictionary, joint: Vector3, d: Vector3, front: Vector3) -> void:
	Rest.Limb.put(bone, global_transform * joint, global_basis * d, global_basis * front)

# You haven't got that much.
func refuses() -> void:
	if shrinks <= 0:
		arena.play("gun_withheld", global_position + Vector3.UP)
	shrinks = 1.3

# The gun belongs to the player.
func gives() -> void:
	arena.play("empty_gloves", global_position + Vector3.UP)
	empty = 0.0
