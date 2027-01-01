extends Node3D
# The player's grave, in the cemetery at the foot of the tower. The grave is the menu: the player lies in the grave and looks up at the tower, the moon and
# the zombies who lean over the edge to look at the player. What the player can choose is scratched into the earth around the player, and what this climb has
# come to stands on your headstone. Starting means getting out and up. Pausing puts you back in, and dying drops you there.
# hud.gd opens and shuts the grave. The grave never stops moving, even when the game does.

const Arena := preload("res://game/arena.gd")
const Letters := preload("res://game/letters.gd")
const Sfx := preload("res://game/sfx.gd")
const Strewn := preload("res://game/strewn.gd")
const Report := preload("res://game/report.gd")
const Pages := preload("res://game/pages.gd")
const Lobby := preload("res://game/lobby.gd")
const Yew := preload("res://game/yew.gd")
const Gallows := preload("res://game/gallows.gd")
const DEEP := 1.5 # from the bottom to the edge
const OUTLINE := [Vector2(-1.32, -1.9), Vector2(1.32, -1.9), Vector2(2.05, -0.3), Vector2(1.4, 1.3), Vector2(-1.4, 1.3), Vector2(-2.05, -0.3)] # like a coffin, seen from above. Your feet are at -z
const EYE := Vector3(0, 0.42, 0.55)
const UP := 0.58 # how far up you look, in radians
const FOV := 72.0
const TITLE := "GRAVESCRAPER"
const RUST := Color("b40d0a") # the red of blood: any brighter, or with more yellow in the red, and the lamp makes the letters orange
const CLAY := Color("e6d3a8") # fresh scratches
const DIM := Color("a5977a")
const WET := Color("d8100c")
const INK := Color("2b1c12") # on something pale
const WRITTEN := [Rect2(-0.25, 0.26, 1.2, 1.3), Rect2(-1.2, 0.34, 2.4, 1.12), Rect2(-1.0, 0.26, 1.35, 1.3)] # where there's writing on the left wall, at the player's feet and on the right wall, in metres from the middle of the wall and from the bottom
const WIDE := 0.95 # metres, the longest text on a button
const RISES := 1.9 # seconds from lying there to standing on the roof
const ABOVE := 11.0 # metres over your head, where you come over the edge
const FALLS := [1.0, 2.05] # after you died: when you go over the edge, and when you hit the bottom
const LEANERS := [["walker", Vector2(-1.66, -1.3), 0.7], ["host", Vector2(1.74, -1.35), 0.66], ["runner", Vector2(-1.3, -2.75), 0.36], ["spitter", Vector2(1.45, -2.8), 0.36], ["walker", Vector2(2.75, -0.9), 0.42], ["runner", Vector2(-2.75, -0.85), 0.4]] # which zombie, where the zombie stands, and how far the zombie leans in
const CRUMBS := 60
const OUT := {stone = 8.3, line = 0.9, walls = 13.5, sooner = 10.8, click = 7.0} # seconds after the player got out: until the first line is on the headstone, and each line after the first; until there's anything on the walls, and how soon if the player moves the mouse, or clicks
const GLOOM := 0.3 # how much light there is besides the moon and your lamp
const INVITES_TOWER := false # the user, 2026-12-30: the phone as the tower stays out of the menu for now, or players who only want to climb with friends get confused. The console still has `haunt invite`
const CODE := 1.16 # metres across, of the code a friend scans to become the tower (haunt.gd)
const LAMPS := 1 << 10 # the layer all the lamps of the tower are on, so the player doesn't see the lamps from down here. Only 32 lights are ever drawn: there are more up there once a floor is cleared, and none was left for the grave
const LEANS := 1.62 # how near the stone comes with the code, so a phone can read the code

var arena: Node3D
var hud: CanvasLayer
var eye := Camera3D.new()
var lamp := OmniLight3D.new() # what the player sees by: the lamp goes where the player looks
var how := "" # menu, pause or death; empty while you play
var t := 0.0 # seconds since that began
var rising := -1.0 # seconds into getting out, below 0 when you aren't
var clock := 0.0
var no_code := -INF # when the player pressed JOIN A FRIEND without a code
var ending := -INF # and END THE RUN for the first time,
var no_network := -INF # and INVITE THE TOWER where no phone could get in
var reported := -INF # and SAVE A REPORT,
var report_state := "" # and what became of the report: writes, saved or failed
var look := Vector2.ZERO # where the mouse is, -1 to 1
var pointer := Vector2.INF # and on the screen
var shock := 0.0
var title := Node3D.new()
var letters: Array[Dictionary] = [] # of the title, each letter on a rope or two
var gallows := Gallows.new(DEEP) # and the ropes
var lifted := 0.0 # how far the title has gone up into the dark (yew.gd)
var leaners: Array[Dictionary] = [] # who lean over the edge
var stone := Node3D.new()
var engraved: Array[Node3D] = []
var spots: Array[Dictionary] = [] # what you can do something with: {on: which wall, area, node, use, slider, text}
var over: Dictionary = {} # the one under your mouse
var held: Dictionary = {} # and the slider you're pulling at
var go: MeshInstance3D # CLIMB OUT
var go_said := ""
var under: Label3D # the text under CLIMB OUT
var crumbs := MultiMeshInstance3D.new()
var falling: Array[Dictionary] = []
var walls: Array[Transform3D] = [] # left, foot and right: where on the wall, up, and out of the wall towards the player
var landed := false
var stone_down := 0.0
var waits := false # the grave lies there while the player comes down the front of the tower (wayout.gd)
var pages: Pages # which page of the menu is on the walls
var writing: Array[Node3D] = [] # everything written on the walls, on all pages
var legend: Array[Node3D] = [] # the keys, where the photographs come to hang (album.gd)
var strewn: Strewn # the enemies the player threw off, who lie around the grave
var from := Vector3.ZERO # where you died
var slab: Node3D # the code, cut into the stone
var holes: MultiMesh
var pits: Array[Transform3D] = [] # where the holes are, in the order of cutting
var shows_code := false
var lies_over := 0.0 # how far the stone leans over the player with the code
var chipped := 0.0
var tower_was := false
var from_turn := Quaternion()
var plunged := false # you were falling already
var wind := AudioStreamPlayer.new()
var beat := 1.0
var moan := 4.0
var lid: Node3D # over the player, while the player sets the brightness
var lidded := 0.0 # how far the lid is shut
var lid_walker: Node3D # the walker who lies under the lid with the player
var leans_in := 0.0
var around := Node3D.new() # the ground and what stands on the ground, which makes room for the friends' graves
var yew: Yew # the dead tree behind the grave, with what lasts from climb to climb
var lobby: Lobby # where friends gather, once the player plays with friends
var staged := false # a run begins, and the grave is only what the player sees around the player (arrival.gd)
var parted := 0.0 # how far the grave has turned from a menu into that, 0-1: everything goes in plain view, so nothing goes at once
var fades: Array[Node3D] = [] # what is still to read,
var faded := 0 # and how much there was to read

func _init(where: Node3D, on: CanvasLayer) -> void:
	arena = where
	hud = on

func _ready() -> void:
	var middle: Vector3 = arena.city.middle
	position = Vector3(middle.x, arena.City.STREET, middle.z - arena.City.GRAVE)
	rotation.y = PI # so your feet point to the tower
	for k: int in [5, 0, 1]:
		var a: Vector2 = OUTLINE[k]
		var b: Vector2 = OUTLINE[(k + 1) % 6]
		var along := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
		walls.append(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3((a.x + b.x) / 2, 0, (a.y + b.y) / 2)))
	add_child(around)
	dig()
	plant()
	strewn = Strewn.new(self)
	add_child(strewn)
	eye.fov = FOV
	eye.near = 0.05
	eye.far = 4000
	add_child(eye)
	lamp.light_color = Color("ffb066")
	lamp.omni_range = 4.2
	lamp.light_energy = 1.4
	add_child(lamp)
	add_child(wind)
	hang_title()
	add_child(stone)
	build_stone()
	for of: Array in LEANERS:
		var e: Node3D = arena.make_puppet(of[0], self)
		if of[2] > 0.5 and e.rags: # hair and rags would hang down before what's written on the walls
			e.rags.free()
			e.rags = null
		leaners.append({zombie = e, at = Vector3(of[1].x, DEEP, of[1].y), lean = of[2], phase = randf() * 20, near = 0.0, grab = 0.0})
	yew = Yew.new(self)
	add_child(yew)
	pages = Pages.new(self)
	pages.door(Yew.TAB, yew.opens)
	write_walls()
	remember()
	crumbs.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), CRUMBS, "colors", 0)
	crumbs.material_override = Arena.coat
	crumbs.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 10)
	add_child(crumbs)
	hide()

# --- What the grave is made of ---

func dig() -> void:
	Arena.batch(self, earth() + bottom())
	var rng := Arena.seeded(14)
	var d: RefCounted = arena.Dressing.new({}, 5)
	d.stuff = "worn"
	d.edge = 0.012
	d.add(Vector3(5, 0.2, 5), Vector3(0, -0.2, 0), d.paint("1c140e"))
	# The ground around the grave, and the other dead who lie here.
	for part: Array in [[Vector3(60, 0.4, 24), Vector3(0, DEEP - 0.22, -14.2)], [Vector3(60, 0.4, 24), Vector3(0, DEEP - 0.22, 13.6)], [Vector3(27, 0.4, 5), Vector3(-15.6, DEEP - 0.22, -0.2)], [Vector3(27, 0.4, 5), Vector3(15.6, DEEP - 0.22, -0.2)]]:
		d.add(part[0], part[1], d.paint("1b2318"))
	for i in 70:
		var at := Vector3(rng.randf_range(-24, 24), DEEP, rng.randf_range(-24, 22))
		at = Vector3(snappedf(at.x, 2.6), DEEP, snappedf(at.z, 3.4) - 1.0)
		if absf(at.x) < 3.4 and absf(at.z + 1) < 3.6 or absf(at.x) < 9.5 and at.z > 3.5: # there stands the dead tree, with the stones of the player's climbs (yew.gd)
			continue
		var tall := rng.randf_range(0.7, 1.7)
		var lean := Vector3(rng.randfn(0, 0.09), rng.randfn(0, 0.12), rng.randfn(0, 0.12))
		var paint: Material = d.paint(["4f5652", "3f4643", "5a615c"][rng.randi() % 3])
		if rng.randf() < 0.3: # a cross
			d.add(Vector3(0.2, tall * 1.3, 0.18), at + Vector3.UP * tall * 0.65, paint, lean)
			d.add(Vector3(0.85, 0.2, 0.18), at + Vector3.UP * tall * 0.95, paint, lean)
		else:
			d.add(Vector3(0.8, tall * 0.8, 0.18), at + Vector3.UP * tall * 0.4, paint, lean)
			d.add(Vector3(0.6, tall * 0.16, 0.18), at + Vector3.UP * tall * 0.88, paint, lean)
	Arena.batch(around, d.boxes)

# What the player lies on, and sees as soon as the helicopter is on the way and the mouse turns the view (the user, 2026-12-31: one bare slab "looks like shit"): trodden
# earth in clods, the boards of an old coffin that has given way, and what is left of the dead body in the coffin.
func bottom() -> Array:
	var rng := Arena.seeded(15)
	var d: RefCounted = arena.Dressing.new({}, 5)
	d.stuff = "worn"
	d.edge = 0.01
	var soil := ["1c140e", "241a12", "2c2016", "1e1610", "33251a", "3f2c1d"]
	var around_us := PackedVector2Array(OUTLINE)
	var size := 0.17
	d.add(Vector3(5, 0.06, 5), Vector3(0, -0.01, 0), d.paint(soil[0])) # the glowing street of the city runs through the grave just as high (STREET)
	for i in range(-13, 14):
		for j in range(-12, 9):
			var at := Vector2(i + rng.randf_range(-0.25, 0.25), j + rng.randf_range(-0.25, 0.25)) * size
			if Geometry2D.is_point_in_polygon(at * 0.94, around_us):
				d.add(Vector3(size * rng.randf_range(1.0, 1.6), 0.12, size * rng.randf_range(1.0, 1.6)), Vector3(at.x, -0.01 + rng.randf_range(-0.03, 0.02), at.y), d.paint(soil[rng.randi() % soil.size()]), Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)))
	for i in 90: # crumbs, and small stones
		var at := Vector2(rng.randf_range(-1.9, 1.9), rng.randf_range(-1.8, 1.25))
		if Geometry2D.is_point_in_polygon(at * 1.05, around_us):
			var big := rng.randf_range(0.02, 0.06)
			d.add(Vector3(big, big * 0.7, big * rng.randf_range(0.8, 1.5)), Vector3(at.x, 0.06, at.y), d.paint("5a5850" if rng.randf() < 0.2 else soil[rng.randi() % soil.size()]), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()))
	var wood := ["3b2a1a", "4a3522", "2e2115", "54402a"]
	for i in 7: # the boards, rotten and broken in the middle
		var x := -0.66 + i * 0.22
		for half in 2:
			var long := rng.randf_range(0.5, 1.0) if i != 3 else 0.42
			var z := (1.1 - long / 2) if half else (-1.45 + long / 2)
			var lies := Vector3(rng.randf_range(0.02, 0.07) * (1 - half * 2), rng.randf_range(-0.07, 0.07), rng.randf_range(-0.09, 0.09))
			var at := Vector3(x + rng.randf_range(-0.02, 0.02), 0.075, z)
			d.add(Vector3(0.19, 0.028, long), at, d.paint(wood[rng.randi() % wood.size()]), lies)
			for k in 9: # splinters where the board broke, no two alike
				var reach := rng.randf_range(0.02, 0.17) * (1.0 if k % 3 else 0.4)
				d.add(Vector3(rng.randf_range(0.01, 0.03), rng.randf_range(0.008, 0.022), reach), at + Vector3(-0.084 + k * 0.021, rng.randf_range(-0.006, 0.006), (long / 2 + reach * 0.42) * (half * -2 + 1)), d.paint(wood[rng.randi() % wood.size()]), lies + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.12, 0.12), 0))
			d.add(Vector3(0.022, 0.014, 0.022), at + Vector3(0, 0.02, (long / 2 - 0.07) * (half * 2 - 1)), d.paint("7a6a5a", 0.5), lies) # a nail
	var bone := ["a08c66", "8c7a58", "7a6a4c"]
	for k in 6: # ribs, half in the earth
		for side: float in [-1.0, 1.0]:
			for part in 3:
				var out := 0.035 + part * 0.05
				d.add(Vector3(0.062, 0.02, 0.022), Vector3(0.34 + side * out, 0.1 - part * part * 0.014, -0.05 - k * 0.062 + rng.randf_range(-0.01, 0.01)), d.paint(bone[rng.randi() % 3]), Vector3(0, 0.1 * side, -side * 0.35 * part))
		d.add(Vector3(0.04, 0.04, 0.045), Vector3(0.34, 0.1, -0.05 - k * 0.062), d.paint(bone[k % 3]))
	for of: Array in [[Vector3(0.05, 0.04, 0.34), Vector3(-0.42, 0.095, -0.35), 0.5], [Vector3(0.045, 0.035, 0.3), Vector3(-0.62, 0.09, 0.2), -0.9], [Vector3(0.05, 0.04, 0.32), Vector3(0.95, 0.065, -0.75), 1.3]]: # long bones, each with two knobs
		d.add(of[0], of[1], d.paint(bone[0]), Vector3(0, of[2], 0))
		for side: float in [-1.0, 1.0]:
			d.add(Vector3(0.08, 0.055, 0.06), of[1] + Vector3(sin(of[2]), 0, cos(of[2])) * of[0].z / 2 * side, d.paint(bone[1]), Vector3(0, of[2], 0))
	for i in 9: # roots that creep over the boards, and worms
		var at := Vector3(rng.randf_range(-1.3, 1.3), 0.095 if i < 5 else 0.1, rng.randf_range(-1.3, 1.0))
		var way := rng.randf() * TAU
		for k in 7 if i < 5 else 4:
			var long := 0.12 if i < 5 else 0.03
			d.add(Vector3(0.02 if i < 5 else 0.014, 0.016, long * 1.2), at, d.paint("6a5236" if i < 5 else "b06a5a", 0.0 if i < 5 else 0.5), Vector3(0, way, 0))
			at += Vector3(sin(way), 0, cos(way)) * long
			way += rng.randf_range(-0.6, 0.6)
	return d.boxes

# The walls, with all that sticks out of the walls, but never before or behind what is written there.
func earth() -> Array:
	var rng := Arena.seeded(13)
	var d: RefCounted = arena.Dressing.new({}, 5)
	d.stuff = "worn"
	d.edge = 0.012
	var soil := ["241a12", "2c2016", "33251a", "1e1610", "3a2a1c"]
	var clay := ["4a3322", "553b26", "3f2c1d"]
	var size := 0.15
	for k: int in [4, 5, 0, 1, 2, 3]: # the last one is behind the player's head, and only seen by a player who turns around in the grave
		var wall: int = [5, 0, 1].find(k)
		var a: Vector2 = OUTLINE[k]
		var b: Vector2 = OUTLINE[(k + 1) % 6]
		var along := Vector3(b.x - a.x, 0, b.y - a.y)
		var way := along.normalized()
		var out := -way.cross(Vector3.UP) # away from you
		var turn := Vector3(0, atan2(-way.z, way.x), 0)
		var many := ceili(along.length() / size)
		for i in many + 1:
			for j in 11:
				var back := rng.randf_range(0.0, 0.07) if rng.randf() < 0.9 else 0.13 # no block sticks out, or the block would hide what's written there
				var at := Vector3(a.x, 0, a.y) + along * (i + rng.randf_range(-0.2, 0.2)) / many + out * (0.16 + back) + Vector3.UP * (j + 0.5 + rng.randf_range(-0.15, 0.15)) * DEEP / 11
				var kind: Array = clay if j in [2, 3, 6, 7] and rng.randf() < 0.55 else soil
				var bare: bool = wall < 0 or not WRITTEN[wall].grow(0.1).has_point(Vector2(along.length() * (float(i) / many - 0.5), at.y)) # behind the writing there's only dark earth, or pale letters lie on a pale stone or a bone
				d.add(Vector3(size * rng.randf_range(0.9, 1.5), DEEP / 11 * rng.randf_range(0.95, 1.5), 0.32), at, d.paint(kind[rng.randi() % kind.size()] if rng.randf() < 0.95 or not bare else "5a5850"), turn + Vector3(0, 0, rng.randf_range(-0.12, 0.12)))
				if back > 0.1 and bare and rng.randf() < 0.25: # a bone of another dead body
					d.add(Vector3(0.05, 0.05, rng.randf_range(0.2, 0.3)), at - out * 0.12, d.paint("cabd98"), turn + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0))
			if rng.randf() < 0.75: # clods and grass on the edge
				var top := Vector3(a.x, DEEP, a.y) + along * (i + rng.randf()) / many + out * rng.randf_range(0.02, 0.35)
				d.add(Vector3(rng.randf_range(0.08, 0.22), rng.randf_range(0.05, 0.16), 0.16), top, d.paint(soil[rng.randi() % 5]), Vector3(rng.randf(), rng.randf(), rng.randf()))
			for n in 2:
				var tuft := Vector3(a.x, DEEP + 0.07, a.y) + along * (i + rng.randf()) / many + out * rng.randf_range(0.05, 0.3)
				d.add(Vector3(0.022, rng.randf_range(0.12, 0.34), 0.022), tuft, d.paint(["26331c", "1c2816", "384422"][rng.randi() % 3]), Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)))
		if wall in [0, 2]: # the earth that was dug out lies along the sides, so there is earth behind the highest line, too: MOUSE stood before the sky (the user)
			for i in many + 1:
				for j in 2:
					var heaped := Vector3(a.x, 0, a.y) + along * (i + rng.randf_range(-0.2, 0.2)) / many + out * (0.24 + 0.1 * j + rng.randf_range(0.0, 0.05)) + Vector3.UP * (DEEP + 0.04 + 0.12 * j)
					d.add(Vector3(size * rng.randf_range(1.2, 1.7), 0.17, 0.34), heaped, d.paint(soil[rng.randi() % soil.size()]), turn + Vector3(0, rng.randf_range(-0.1, 0.1), rng.randf_range(-0.08, 0.08)))
		for i in 6: # roots
			var at := Vector3(a.x, 0, a.y) + along * (rng.randf_range(0.03, 0.97) if k != 0 else 0.5 + (0.5 - rng.randf_range(0, 0.09)) * (i % 2 * 2 - 1)) + Vector3.UP * rng.randf_range(1.38, 1.5) + out * 0.02
			for j in 4 if k == 0 else 2:
				d.add(Vector3(0.035 - j * 0.007, 0.13, 0.035 - j * 0.007), at, d.paint("6a5236"), Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.7, 0.7)))
				at += Vector3(rng.randf_range(-0.05, 0.05), -0.1, 0) - out * 0.012
	return d.boxes.filter(func(b: Array) -> bool: return not hides_words(b[0], b[1]))

# Whether a root, a tuft of grass or a clod stands out of a wall and, for the player's eyes, before what's written there. room: how much further around the writing must be free.
func hides_words(at: Transform3D, size: Vector3, room := 0.0) -> bool:
	for side in walls.size():
		var in_wall := walls[side].affine_inverse()
		var from_eye := in_wall * EYE
		for k in 8:
			var corner := in_wall * (at * ((Vector3(k & 1, k >> 1 & 1, k >> 2) - Vector3.ONE / 2) * size))
			var seen := from_eye + (corner - from_eye) * from_eye.z / (from_eye.z - corner.z) if corner.z < from_eye.z else Vector3.INF
			if corner.z > 0.001 and WRITTEN[side].grow(room).has_point(Vector2(seen.x, seen.y)):
				return true
	return false

# Dead trees, black against the city.
func plant() -> void:
	var rng := Arena.seeded(21)
	var d: RefCounted = arena.Dressing.new({}, 6)
	for at: Vector3 in [Vector3(-7.5, DEEP, -9), Vector3(9.5, DEEP, -12), Vector3(-15, DEEP, -17), Vector3(13.5, DEEP, 1)]:
		limb(d, rng, at, Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.1, 0.1)), rng.randf_range(1.5, 2.1), 0.34, 5)
	Arena.batch(around, d.boxes)

func limb(d: RefCounted, rng: RandomNumberGenerator, at: Vector3, way: Vector3, long: float, thick: float, left: int) -> void:
	way = way.normalized()
	var b := Basis(Quaternion(Vector3.UP, way))
	d.add(Vector3(thick, long * 1.06, thick), at + way * long / 2, d.paint("17120e"), b.get_euler())
	if left == 0:
		return
	for i in 2 if left > 1 else 3:
		limb(d, rng, at + way * long, way + Vector3(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.25, 0.4), rng.randf_range(-0.6, 0.6)), long * rng.randf_range(0.6, 0.82), thick * 0.62, left - 1)

# The name of the game: twelve letters, hanged.
func hang_title() -> void:
	add_child(title)
	for i in TITLE.length():
		var on := Node3D.new()
		var x := (i - (TITLE.length() - 1) / 2.0)
		on.position = Vector3(x * 0.69, 6.35 + sin(i * 2.3) * 0.09, -2.3 + absf(x) * 0.07)
		on.rotation.x = 0.5 # the letters lean out over the player
		title.add_child(on)
		var tilt := Node3D.new()
		on.add_child(tilt)
		var one := Letters.solid(TITLE[i] if i % 2 else TITLE[i].to_lower(), 1.0, 0.21, 0.95, 0.16)
		one.scale = Vector3.ONE * (0.98 + (i * 7 % 5) * 0.03)
		var wide: float = one.mesh.get_aabb().size.x * one.scale.x
		one.position = Vector3(-wide / 2, -1.75 - (i * 5 % 4) * 0.05, 0)
		one.get_meta("front").albedo_color = RUST.darkened(0.4) # the lamps would bleach the front
		tilt.add_child(one)
		var ropes := []
		for side: float in [-1.0, 1.0] if TITLE[i] not in "AVP" else [0.0]:
			ropes.append(gallows.ties(tilt, Vector3(side * wide * 0.3, -0.83, 0.03), x * 0.69 + side * wide * 0.3, x * 0.8 + side * 0.4))
		letters.append({home = on.position, ropes = ropes, hangs = side_of(i), snaps = INF, node = tilt, swing = randf_range(-0.05, 0.05), speed = 0.0, turn = 0.0, spin = 0.0, phase = randf() * TAU, x = x * 0.69, front = one.get_meta("front"), bad = i == 7})
	gallows.noise = noise
	title.add_child(gallows)

# Rounded at the top, block by block, with room for five lines.
func build_stone() -> void:
	stone.position = Vector3(0, DEEP, -2.35)
	var d: RefCounted = arena.Dressing.new({}, 7)
	d.stuff = "worn"
	d.edge = 0.0
	var rng := Arena.seeded(5)
	var block := 0.1
	for j in 17:
		var y := (j + 0.5) * block - 0.1
		var wide := 0.8 * (1.0 if y < 0.85 else sqrt(maxf(1 - pow((y - 0.85) / 0.76, 2), 0)))
		var many := maxi(roundi(wide / block) * 2, 2)
		for i in many:
			var worn := rng.randf_range(0, 0.012)
			var edge := absf(i - (many - 1) / 2.0) > many / 2.0 - 1.6 or y > 1.4
			var paint: Material = d.paint(["9da7a1", "a3ada7", "98a29c"][rng.randi() % 3] if not edge else ["7f8a84", "8b958f", "6f7a74"][rng.randi() % 3]) # calm in the middle, or the player can't read the stone
			if rng.randf() < (0.22 if edge else 0.0) + 0.3 * float(y < 0.3):
				paint = d.paint("4e6038") # moss
			d.add(Vector3(block * 1.01, block * 1.01, 0.22), Vector3((i - many / 2.0 + 0.5) * block, y, -worn), paint)
	Arena.batch(stone, d.boxes)

# A line on the headstone, cut into the stone. y: from the foot of the stone.
func engrave(what: String, y: float, size: float, color := Color("120f0d")) -> void:
	var on := Node3D.new()
	for shade: bool in [true, false]:
		var line := written(what, size, Color(0.86, 0.9, 0.86) if shade else color, Letters.heavy)
		line.render_priority = int(not shade) # or the light edge covers the dark letters
		if not shade: # a little fatter
			line.outline_size = 6
			line.outline_modulate = color
		line.position = Vector3(0.006, -0.008, 0.125) if shade else Vector3(0, 0, 0.128)
		on.add_child(line)
	on.position.y = y
	stone.add_child(on)
	engraved.append(on)

# size: how high the text's capitals are, in metres.
func written(what: String, size: float, color: Color, font: Font = Letters.signs) -> Label3D:
	var l := Label3D.new()
	l.text = what
	l.font = font
	l.font_size = 96 if font == Letters.heavy else 48
	l.outline_size = 0
	l.pixel_size = size / (l.font_size * 0.714)
	l.modulate = color
	l.shaded = false
	return l

# --- What's written on the walls ---

# side: 0 left, 1 at the player's feet, 2 right. at: along the wall from the middle of the wall, and up from the bottom.
func put(side: int, at: Vector2, node: Node3D, out := 0.015) -> void:
	add_child(node)
	node.transform = walls[side] * Transform3D(Basis.IDENTITY, Vector3(at.x, at.y, out))
	node.set_meta("flat", walls[side].basis)
	pages.owns(node)
	node.visible = is_read(node)
	writing.append(node)

# Shows what's on the open page, and nothing else.
func reveal() -> void:
	writing = writing.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	for n in writing:
		n.visible = is_read(n)

# A player who stands with friends sees the friends, and not the menu's letters under the player's hands.
func is_read(node: Node3D) -> bool:
	return is_written() and pages.shows(node) and not (lobby and lobby.stood) and not yew.wants and yew.up <= 0

# What's on every page, and the first page. The other pages are in pages.gd.
func write_walls() -> void:
	say("CLIMB OUT")
	under = written("", 0.056, CLAY)
	put(1, Vector2(0, 1.035), under)
	pages.writes = Pages.FIRST
	# On your left, four things to pull along a groove.
	slider(0.34, 1.32, hud.sensitivity, "MOUSE", func(v: float) -> String: return "%.1f" % v, "eye")
	slider(0.34, 1.055, hud.movement, "VIEW MOVEMENT", func(v: float) -> String: return "%d%%" % roundi(v * 100), "coffin")
	slider(0.34, 0.52, hud.volume, "VOLUME", func(v: float) -> String: return "%d%%" % roundi(v * 100), "skull")
	slider(0.34, 0.79, hud.brightness, "BRIGHTNESS", func(v: float) -> String: return "%d%%" % roundi(v * 100), "candle")
	var before := writing.size()
	for i in hud.LEGEND.size(): # three rows of four
		var k: Array = hud.LEGEND[i]
		cell(-1.14 + i % 4 * 0.6, 0.775 - i / 4 * 0.12, func() -> String: return hud.Keys.cap(k[0]), func() -> String: return k[1], Callable())
	legend = writing.slice(before)
	# On your right, what you can press.
	button(-0.36, 1.38, func() -> String: return hud.friends(), func() -> void: hud.invite.pressed.emit(), 0.066, 0.17)
	button(-0.36, 1.23, join_says, func() -> void: no_code = -INF if arena.coop or arena.join() else clock, 0.05, 0.13)
	button(-0.36, 1.065, tower_says, press_tower, 0.058, 0.2)
	button(-0.36, 0.39, new_code_says, new_code, 0.05, 0.14) # nothing lower than this is ever in view
	button(-0.36, 0.39, report_says, save_report, 0.05, 0.14) # in the same place, while there is no code to throw away
	button(-0.36, 0.87, func() -> String: return "SOUND: HEADPHONES" if hud.output.button_pressed else "SOUND: SPEAKERS",
		func() -> void: hud.output.button_pressed = not hud.output.button_pressed, 0.058)
	put(2, Vector2(-0.36, 0.805), written("BEST WITH HEADPHONES", 0.036, DIM))
	button(-0.36, 0.67, func() -> String: return "FPS COUNTER: " + ("ON" if hud.fps.visible else "OFF"), func() -> void: hud.show_fps.button_pressed = not hud.show_fps.button_pressed, 0.055, 0.14)
	button(-0.36, 0.53, func() -> String: return "FULL SCREEN: " + ("ON" if hud.is_full() else "OFF"), func() -> void: hud.settings.change("full", 0 if hud.is_full() else 1), 0.055, 0.14)
	var there := func(what: String) -> String: return what if how not in ["death", "out"] else "" # where the photographs hang after a death
	button(-0.7 if hud.trials else 0.0, 0.41, there.bind("HOW TO PLAY"), hud.moves.opens, 0.066, 0.17, 1)
	if hud.trials:
		button(0.7, 0.41, there.bind("THINGS TO TRY"), func() -> void: hud.trials.opens(-1 if hud.trials.has_key() else hud.Trials.now), 0.066, 0.17, 1)
	button(0.0 if hud.trials else 0.7, 0.41, end_says, ends_run, 0.066, 0.17, 1).about = "Back to the start. The nails so far are yours"
	pages.writes = ""
	button(0.34, 0.39, func() -> String: return "QUIT", func() -> void: arena.quit(), 0.055, 0.14, 0)
	pages.hang_tabs()

# CLIMB OUT, or whatever gets you out of here.
func say(what: String) -> void:
	if what == go_said:
		return
	go_said = what
	if go:
		go.queue_free()
	go = Letters.solid(what, 1.0, 0.2, 0.86, 0.05, 0.13)
	var wide: float = go.mesh.get_aabb().size.x
	var size := minf(0.27, 2.3 / wide)
	put(1, Vector2(-wide * size / 2, 1.14), go, 0.0)
	go.scale = Vector3(size, size, 1)

func slider(x: float, y: float, on: Range, title: String, value: Callable, knob: String) -> Dictionary:
	var long := 0.84
	var name := written("", 0.06, CLAY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	put(0, Vector2(x - long / 2, y + 0.146), name)
	put(0, Vector2(x, y), Arena.mesh_box(Vector3(long + 0.06, 0.05, 0.02), Arena.matte(Color("0a0605"))), 0.0)
	var full := Arena.mesh_box(Vector3.ONE, Arena.glow(Color("b0140c"), 0.6))
	full.scale = Vector3.ONE * 0.001 # until `react` knows how long the bar is: a player who stands in the lobby saw a red block as big as a crate
	put(0, Vector2(x, y), full, 0.008)
	var grip := make_knob(knob)
	put(0, Vector2(x, y), grip, 0.03)
	for n: Node3D in [full, grip]:
		n.set_meta("moves", true)
	spots.append({wall = 0, area = Rect2(x - long / 2 - 0.1, y - 0.12, long + 0.2, 0.3), x = x - long / 2, long = long, y = y, slider = on, name = name, title = title, value = value, full = full, grip = grip, knob = knob, warm = 0.0, page = pages.writes})
	return spots[-1]

func button(x: float, y: float, what: Callable, use: Callable, size: float, tall := 0.25, wall := 2) -> Dictionary:
	var name := written("", size, CLAY)
	put(wall, Vector2(x, y), name, 0.05) # clear of what sticks out of the wall
	var line := Arena.mesh_box(Vector3(0.86, 0.018, 0.01), Arena.glow(Color("b0140c"), 0.6))
	put(wall, Vector2(x, y - tall / 2 + 0.005), line, 0.05) # as far out as the words. Deeper in the wall, and the line stands beside the words for the player's eyes
	spots.append({wall = wall, area = Rect2(x, y - tall / 2, 0, tall), use = use, text = what, name = name, line = line, size = name.pixel_size, warm = 0.0, page = pages.writes})
	return spots[-1]

# At the player's feet: a plate of bone with what's set, and the name of the setting behind the plate. x: the left end. Without `use` there's nothing to click on.
func cell(x: float, y: float, plate: Callable, what: Callable, use: Callable, small := 1.0) -> Dictionary:
	var bone := Arena.mesh_box(Vector3(1, 0.092 * small, 0.03), Arena.glow(Color("c9bd9a"), 0.25))
	bone.material_override = bone.material_override.duplicate()
	put(1, Vector2(x, y), bone, 0.0)
	bone.set_meta("bare", true) # until there is a text on the plate
	bone.hide()
	var on := written("", 0.05 * small, INK)
	put(1, Vector2(x, y), on, 0.02)
	var name := written("", 0.048 * small, CLAY)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	put(1, Vector2(x, y), name)
	spots.append({wall = 1, area = Rect2(x - 0.02, y - 0.055 * small, 0.57, 0.11 * small), use = use, text = what, name = name, plate = plate, on = on, bone = bone, at = Vector2(x, y), warm = 0.0, page = pages.writes})
	return spots[-1]

# The plate is as wide as the text on the plate. room: how wide plate and name may be together, so a long text gets smaller letters (WHEEL DOWN on the page CONTROLS).
func fit_plate(s: Dictionary) -> void:
	var long := Letters.signs.get_string_size(s.on.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	if s.has("room") and s.on.text:
		var name_long: float = Letters.signs.get_string_size(s.name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * s.name.pixel_size
		s.on.pixel_size = minf(s.name.pixel_size * 1.04, (s.room - name_long - 0.08) / long)
	var wide := maxf(long * s.on.pixel_size + 0.05, 0.1)
	s.bone.scale.x = wide
	for part: Array in [[s.bone, wide / 2, 0.0], [s.on, wide / 2, 0.02], [s.name, wide + 0.03, 0.015]]:
		part[0].position = walls[1] * Vector3(s.at.x + part[1], s.at.y, part[2])

# What you pull: an eye that looks where you look, a coffin that rocks, a skull that screams, a candle that burns higher.
func make_knob(kind: String) -> Node3D:
	var on := Node3D.new()
	var white: Material = Arena.matte(Color("e8dfc8"))
	var black: Material = Arena.matte(Color("0c0807"))
	match kind:
		"eye":
			on.add_child(Arena.mesh_box(Vector3(0.13, 0.13, 0.12), white))
			on.add_child(Arena.mesh_box(Vector3(0.09, 0.09, 0.02), Arena.matte(Color("a8321c")), Vector3(0, 0, 0.065)))
			on.add_child(Arena.mesh_box(Vector3(0.045, 0.045, 0.02), black, Vector3(0, 0, 0.075)))
			on.add_child(Arena.mesh_box(Vector3(0.05, 0.03, 0.1), Arena.matte(Color("8a1a14")), Vector3(-0.05, -0.06, -0.06)))
		"coffin":
			on.add_child(Arena.mesh_box(Vector3(0.11, 0.09, 0.07), Arena.matte(Color("6e4526")), Vector3(0, 0.045, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.09, 0.09, 0.07), Arena.matte(Color("633d21")), Vector3(0, -0.04, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.016, 0.09, 0.01), white, Vector3(0, 0.02, 0.038)))
			on.add_child(Arena.mesh_box(Vector3(0.055, 0.016, 0.01), white, Vector3(0, 0.035, 0.038)))
		"skull":
			on.add_child(Arena.mesh_box(Vector3(0.14, 0.11, 0.11), white, Vector3(0, 0.03, 0)))
			for side: float in [-1.0, 1.0]:
				on.add_child(Arena.mesh_box(Vector3(0.036, 0.04, 0.02), black, Vector3(side * 0.034, 0.025, 0.05)))
			on.add_child(Arena.mesh_box(Vector3(0.02, 0.02, 0.02), black, Vector3(0, -0.01, 0.05)))
			var jaw := Arena.mesh_box(Vector3(0.1, 0.035, 0.1), white, Vector3(0, -0.045, 0.002))
			jaw.name = "jaw"
			on.add_child(jaw)
		"candle":
			on.add_child(Arena.mesh_box(Vector3(0.075, 0.08, 0.075), Arena.matte(Color("d8cfb4")), Vector3(0, -0.03, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.03, 0.05, 0.02), Arena.matte(Color("e8e0c8")), Vector3(0.02, -0.02, 0.04)))
			var flame := Arena.mesh_box(Vector3(0.036, 0.055, 0.036), Arena.glow(Color("ffa030"), 2.6), Vector3(0, 0.04, 0))
			flame.name = "flame"
			on.add_child(flame)
		"crosshair":
			on.add_child(Arena.mesh_box(Vector3(0.12, 0.12, 0.03), Arena.matte(Color("2a2422"))))
			for k in 4:
				on.add_child(Arena.mesh_box(Vector3(0.014, 0.04, 0.012) if k < 2 else Vector3(0.04, 0.014, 0.012), Arena.glow(Color("ff5a3a"), 1.2), Vector3(0, 0.036 * (k * 2 - 1), 0.02) if k < 2 else Vector3(0.036 * (k * 2 - 5), 0, 0.02)))
		"shell":
			on.add_child(Arena.mesh_box(Vector3(0.06, 0.1, 0.06), Arena.matte(Color("c9973a")), Vector3(0, -0.02, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.07, 0.018, 0.07), Arena.matte(Color("8a6420")), Vector3(0, -0.075, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.045, 0.045, 0.045), Arena.matte(Color("8a4a2a")), Vector3(0, 0.05, 0)))
		"bell":
			on.add_child(Arena.mesh_box(Vector3(0.06, 0.04, 0.06), Arena.matte(Color("a8823a")), Vector3(0, 0.045, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.09, 0.06, 0.08), Arena.matte(Color("b8913f")), Vector3(0, 0, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.12, 0.022, 0.1), Arena.matte(Color("8a6a2c")), Vector3(0, -0.04, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.026, 0.03, 0.026), Arena.matte(Color("3a2c14")), Vector3(0, -0.065, 0)))
		"letter":
			on.add_child(Arena.mesh_box(Vector3(0.12, 0.13, 0.04), Arena.matte(Color("d9cba0"))))
			for bar: Array in [[Vector3(0.018, 0.09, 0.01), Vector3(-0.026, 0, 0.024), 0.3], [Vector3(0.018, 0.09, 0.01), Vector3(0.026, 0, 0.024), -0.3], [Vector3(0.05, 0.016, 0.01), Vector3(0, -0.015, 0.024), 0.0]]:
				var cut := Arena.mesh_box(bar[0], Arena.matte(Color("7a100c")), bar[1])
				cut.rotation.z = -bar[2]
				on.add_child(cut)
		"stone":
			on.add_child(Arena.mesh_box(Vector3(0.12, 0.1, 0.05), Arena.matte(Color("8f9a93")), Vector3(0, -0.01, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.08, 0.035, 0.05), Arena.matte(Color("a3ada7")), Vector3(0, 0.055, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.016, 0.06, 0.008), Arena.matte(Color("241a14")), Vector3(0, 0.005, 0.028)))
			on.add_child(Arena.mesh_box(Vector3(0.05, 0.016, 0.008), Arena.matte(Color("241a14")), Vector3(0, 0.015, 0.028)))
		"knife":
			on.add_child(Arena.mesh_box(Vector3(0.045, 0.07, 0.05), Arena.matte(Color("5a3420")), Vector3(0, 0.07, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.09, 0.02, 0.06), Arena.matte(Color("8a8f92")), Vector3(0, 0.028, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.016), Arena.matte(Color("d3d8d8")), Vector3(0, -0.006, 0)))
			on.add_child(Arena.mesh_box(Vector3(0.03, 0.025, 0.014), Arena.matte(Color("eef0ee")), Vector3(-0.01, -0.043, 0)))
	on.scale = Vector3.ONE * 0.85
	return on

# While the player sets the brightness, a lid slides over the grave, and the player isn't alone under the lid. The player should only just see the walker there.
func close_lid(shut: bool, delta: float) -> void:
	if shut and not lid:
		lid = Node3D.new()
		eye.add_child(lid)
		var dark := func(k: float) -> StandardMaterial3D: # the same in any light, or there'd be nothing to go by
			var m: StandardMaterial3D = arena.moonlit.duplicate()
			m.albedo_color = Color(k, k, k)
			return m
		lid.add_child(Arena.mesh_box(Vector3(2.4, 2.2, 0.04), dark.call(0.0), Vector3(1.2, 0, -0.04)))
		for k in 7: # the lid's edge, which the player's lamp still falls on
			lid.add_child(Arena.mesh_box(Vector3(0.035, 0.3, 0.09), Arena.matte(Color(["4a3322", "3a2a1c", "553b26"][k % 3])), Vector3(0.0, -0.93 + k * 0.31, -0.02)))
		lid_walker = Node3D.new()
		var part: Dictionary = arena.Bodies.model("walker", 1, "head")
		var face := Arena.shown(part.mesh, dark.call(0.2))
		lid_walker.add_child(face)
		for side: float in [-1.0, 1.0]:
			lid_walker.add_child(Arena.mesh_box(Vector3(0.075, 0.05, 0.03), dark.call(0.17), Vector3(side * 0.088, 0.06, -0.197)))
		lid.add_child(lid_walker)
		var says := written("YOU SHOULD ONLY JUST SEE THIS FACE", 0.034, DIM)
		says.position = Vector3(0.62, -0.42, 0.02)
		lid.add_child(says)
	if not lid:
		return
	var was := lidded
	lidded = move_toward(lidded, float(shut), delta * (3.4 if shut else 5.0))
	lid.visible = lidded > 0
	if was == 0 and lidded > 0:
		noise("lid", 0.8, -5)
	elif was < 1 and lidded >= 1:
		shock = maxf(shock, 0.35)
		noise("stone_lid", 0.9, -4)
		crumble(8, 0.6)
	lid.position = Vector3(-0.26 + pow(1 - lidded, 2) * 2.4, 0, -1.1)
	leans_in = move_toward(leans_in, lidded, delta * 0.25) if shut else 0.0
	lid_walker.position = Vector3(0.62 + sin(clock * 0.31) * 0.03, 0.05 + sin(clock * 0.5) * 0.02, 0.24 + leans_in * 0.16) # and the walker comes nearer
	lid_walker.rotation = Vector3(0.12 + sin(clock * 0.7) * 0.05, PI - 0.4 + sin(clock * 0.43) * 0.08, 0.2 + sin(clock * 0.37) * 0.12 + (randfn(0, 0.2) if randf() < 0.012 else 0.0))

# What your stone says, for where you are.
func carve() -> void:
	Arena.rid_all(engraved)
	var red := Color("8c0f0a")
	match how:
		"menu":
			engrave("HERE LIES", 1.17, 0.13)
			var room: Array = lobby.room_says() if lobby else []
			engrave("YOU", 0.79 if not room else 0.86, 0.33 if not room else 0.26, red)
			if room: # the player plays with friends
				engrave(room[0], 0.6, 0.095 if room[0].length() < 16 else 0.075)
				engrave(room[1], 0.44, 0.075)
			elif arena.haunt and arena.haunt.here:
				engrave("%s IS THE TOWER" % arena.haunt.called(), 0.45, 0.085 if arena.haunt.called().length() < 7 else 0.06, red)
			elif arena.best > 0:
				engrave("BEST %s" % hud.thousands(arena.best), 0.45, 0.1)
			else:
				engrave("FOR NOW", 0.45, 0.11)
		"pause":
			engrave("FLOOR", 1.29, 0.1)
			engrave(str(maxi(arena.wave, 1)), 0.96, 0.38, red)
			engrave(hud.thousands(arena.score), 0.62, 0.15)
			engrave("BEST %s" % hud.thousands(arena.best), 0.43, 0.08)
		"out": # an unseen hand has scratched the words on the stone meanwhile
			engrave("GOT OUT", 1.2, 0.2, red)
			engrave("FROM FLOOR", 0.93, 0.09)
			engrave(str(arena.collapse.top), 0.58, 0.34, red)
			for line in engraved:
				line.hide()
		"death":
			if arena.haunt and arena.haunt.here:
				engrave("%s ATE YOU ON FLOOR" % arena.haunt.called(), 1.29, 0.085 if arena.haunt.called().length() < 7 else 0.06, red)
			else:
				engrave("FELL ON FLOOR" if not arena.collapse else "BURIED ON FLOOR", 1.29, 0.1 if not arena.collapse else 0.088)
			engrave(str(arena.wave), 0.96, 0.38, red)
			engrave("0", 0.62, 0.15)
			engrave("NEW BEST" if arena.score >= arena.best and arena.score > 0 else "BEST %s" % hud.thousands(arena.best), 0.43, 0.09, red if arena.score >= arena.best and arena.score > 0 else Color("120f0d"))
			if yew.total() > 0:
				engrave("%d COFFIN NAILS" % yew.total(), 0.28, 0.075)

# --- The code for a friend who wants to be the tower ---

func tower_says() -> String:
	var h = arena.haunt
	if h and h.here:
		return "THROW %s OUT OF THE TOWER" % h.called() if h.leads() else "%s IS THE TOWER" % h.called()
	if not INVITES_TOWER and not arena.Haunt.Phone.us:
		return ""
	if clock - no_network < 4:
		return "NO NETWORK HERE"
	return "INVITE THE TOWER" if not arena.Haunt.Phone.us else "LINK COPIED. HIDE THE CODE" if shows_code else "SHOW THE CODE AGAIN"

# With a friend's code, which the player has copied from a message.
func join_says() -> String:
	return "COPY A WHOLE CODE FIRST" if clock - no_code < 4 and not arena.coop else hud.joins()

# Only while there's one that nobody has used.
func new_code_says() -> String:
	return "NEW CODE. THE OLD ONE DIES" if shows_code and arena.Haunt.Phone.us and not (arena.haunt and arena.haunt.here) else ""

func new_code() -> void:
	if new_code_says() == "":
		return
	arena.Haunt.of(arena).throw_out()
	shows_code = false
	press_tower()

# The end of a climb whenever the player likes, back to the headstone of the start. Two clicks, because one click beside the keys is soon made. Friends climb on.
func end_says() -> String:
	return "" if how != "pause" else "SURE? CLICK AGAIN" if clock - ending < 3 else "END THE RUN" if not arena.coop else "LEAVE THE FRIENDS"

func ends_run() -> void:
	if clock - ending > 3:
		ending = clock
		return
	if arena.coop:
		arena.coop.end()
	hud.Trials.now = -1 # or the thing the player tries begins again
	hud.moves.stops()

# One file for a friend to send when something went wrong (report.gd). After a crash the button says so.
func report_says() -> String:
	if new_code_says():
		return ""
	if report_state == "writes":
		return "WRITING THE REPORT"
	if clock - reported < 15:
		return "SEND THE FILE IN " + Report.saved.get_base_dir().get_file().to_upper() if report_state == "saved" else "NO FOLDER TAKES THE FILE"
	return "PROBLEM? SAVE A REPORT" if not Report.Diary.crashed else "CRASHED? SAVE A REPORT" # one line, because nothing lower is ever in view

func save_report() -> void:
	if report_says() == "" or report_state == "writes":
		return
	report_state = "writes"
	for i in 3: # until the player has seen the button say so
		await get_tree().process_frame
	report_state = "saved" if Report.make(arena) else "failed"
	reported = clock
	if report_state == "saved":
		Report.Diary.crashed = ""

func press_tower() -> void:
	var h = arena.haunt
	if h and h.here:
		if h.leads():
			h.throw_out()
			crumble(30, 1.2)
			carve()
		return
	if shows_code:
		shows_code = false # the code stays good: the player may have sent the code to a friend who isn't here yet
	elif arena.Haunt.invite(arena): # which copies the link, each time
		shows_code = true
		cut_code(arena.Haunt.Phone.us.page())
	else:
		no_network = clock

# In rows of holes, with a red eye in three of the code's corners.
func cut_code(what: String) -> void:
	if slab:
		slab.queue_free()
	slab = Node3D.new()
	slab.position = Vector3(0, 0.73, 0.12)
	stone.add_child(slab)
	var dark: Array[PackedByteArray] = arena.Haunt.Qr.make(what)
	var border: int = arena.Haunt.Qr.BORDER
	var size := dark.size()
	var each := CODE / (size + border * 2 - 2)
	pits.clear()
	var middle := (size - 1) / 2.0
	var pale := [[], [], []] # rubbed clean around the holes, or no phone could read the code
	for y in range(-border, size + border):
		for x in range(-border, size + border):
			var deep := randf_range(0.0, 0.007)
			pale.pick_random().append([Transform3D(Basis(), Vector3((x - middle) * each, (middle - y) * each, -deep)), Vector3(each * 1.02, each * 1.02, 0.03)])
	for k in 3:
		for block: Array in pale[k]:
			block.append(Arena.glow(Color(["d9d2be", "cdc6b0", "e4decc"][k]), 0.6))
		Arena.batch(slab, pale[k])
	for y in size:
		for x in size:
			if dark[y][x]:
				pits.append(Transform3D(Basis.from_scale(Vector3(each * 1.02, each * 1.02, 0.02)), Vector3((x - middle) * each, (middle - y) * each, 0.012)))
	pits.shuffle()
	holes = Arena.many_of(Arena.box_mesh(Vector3.ONE), pits.size(), "", 0)
	for i in pits.size():
		holes.set_instance_transform(i, pits[i])
	var cuts := MultiMeshInstance3D.new()
	cuts.multimesh = holes
	cuts.material_override = Arena.matte(Color("0b0705"))
	slab.add_child(cuts)
	for corner: Vector2 in [Vector2(3, 3), Vector2(size - 4, 3), Vector2(3, size - 4)]:
		slab.add_child(Arena.mesh_box(Vector3(each * 2.7, each * 2.7, 0.022), Arena.glow(Color("5c0a06"), 0.8), Vector3((corner.x - middle) * each, (middle - corner.y) * each, 0.014)))
	for text: Array in [["BE THE TOWER", 0.72, 0.085, Color("8c0f0a")], ["POINT A PHONE IN YOUR WI-FI HERE", -0.665, 0.052, Color("120f0d")]]:
		var line := written(text[0], text[2], text[3], Letters.heavy)
		line.position = Vector3(0, text[1], 0.02)
		slab.add_child(line)
	chipped = 0.0
	shock = 0.8
	noise("code_opens")
	crumble(30, 1.2)

# The stone bends down to the player with the code, which is cut into the stone as the player looks, and goes back when a friend has come.
func lean_stone(delta: float) -> void:
	var here: bool = arena.haunt != null and arena.haunt.here
	if here != tower_was:
		tower_was = here
		if here:
			shows_code = false
			shock = 1.2
			crumble(50, 1.5)
			noise("code_stop", 0.84)
		if how != "death":
			carve()
	if how == "death" and not landed:
		return
	var before := lies_over
	lies_over = move_toward(lies_over, float(shows_code), delta * (1.5 if shows_code else 2.6))
	for line in engraved if how not in ["death", "out"] else []:
		line.visible = lies_over < 0.3
	if slab:
		slab.visible = lies_over > 0.1
	if lies_over <= 0 and before <= 0:
		return
	if before < 1 and lies_over >= 1:
		shock = maxf(shock, 0.7)
		noise("code_stop")
	var u := smoothstep(0, 1, lies_over)
	var home := Transform3D(Basis(), Vector3(0, DEEP, -2.35))
	var face_you := Basis.from_euler(Vector3(UP - 0.02, 0, 0))
	var near := Transform3D(face_you, EYE + face_you * Vector3(0, 0.06, -LEANS)) * Transform3D(Basis(), Vector3(0, -0.73, -0.12))
	stone.transform = home.interpolate_with(near, u)
	if lies_over >= 0.6 and holes and holes.visible_instance_count < pits.size():
		chipped += delta
		var many := mini(int(chipped / 1.3 * pits.size()) + 1, pits.size())
		if int(chipped * 14) != int((chipped - delta) * 14):
			noise("code_chip", randf_range(0.88, 1.39))
			crumble(3, 0.5)
			shock = maxf(shock, 0.12)
		holes.visible_instance_count = many

# --- You got out (wayout.gd) ---

# The grave down there, with the light of the player's lamp standing out of the grave, and the enemies the player threw off lying around the grave.
func waits_for_you() -> void:
	waits = true
	show()
	strewn.open("out")
	stone.transform = Transform3D(Basis(), Vector3(0, DEEP, -2.35))
	title.hide()
	for w in leaners:
		w.zombie.hide()
	lamp.position = Vector3(0, 0.9, -0.2)
	lamp.light_energy = 5.0

# The whole tower has come down over the player.
func is_over() -> void:
	strewn.open("out")
	for w in leaners:
		lean(w, 1.0)

func is_written() -> bool:
	return how != "out" or shown

# Nothing but the sky and the headstone for a while. Then an unseen hand scratches the words, and only then there's anything the player could do.
var shown := false
func come_to_light(delta: float) -> void:
	for i in engraved.size():
		if not engraved[i].visible and t > OUT.stone + i * OUT.line:
			engraved[i].show()
			noise("grave_letter", 1.1 - i * 0.1, 0 if i != 1 else -5)
			shock = maxf(shock, 0.3 if i == 2 else 0.16)
			crumble(5, 0.4)
	if t > OUT.click and wind.playing:
		wind.volume_db = move_toward(wind.volume_db, Sfx.LEVELS.wind - 12, delta * 6)
	elif t > OUT.click and "wind" in Sfx.all:
		noise("dawn_dust")
		wind.stream = Sfx.all.wind[0]
		wind.volume_db = -50
		wind.play()
	if not shown and t > OUT.walls:
		write()

func write() -> void:
	shown = true
	reveal()
	noise("carve", 0.9, -9)
	crumble(20, 0.8)

# --- In and out ---

func open(state: String) -> void:
	if how == state:
		return
	how = state
	staged = false # the player looks into the menu in the middle of the helicopter's scene (joins in arrival.gd goes on). Or the view stays on the rope, and nothing in the menu works (the user, 2026-12-31)
	t = 0.0
	rising = -1.0
	waits = false
	end_lobby() # another one begins as soon as the player lies there
	shown = false
	pages.shuts()
	pages.bars(Yew.TAB, state == "pause") # the tree is for before a climb and after a climb, never for the middle (the user)
	reveal()
	landed = state != "death"
	visible = true
	held = {}
	carve()
	stone_down = 0.0 if state == "death" else 1.0
	shows_code = false
	lies_over = 0.0
	stone.transform = Transform3D(Basis(), Vector3(0, DEEP, -2.35))
	title.visible = state == "menu"
	if not arena.arrival: # or the title has come down already, and stays there when the player looks into the menu in the middle of the scene
		gallows.hangs_again()
		for l in letters:
			l.node.get_parent().rotation = Vector3(0.5, 0, 0)
			l.node.position = Vector3.ZERO
			l.snaps = INF
	for w in leaners:
		w.near = 0.0
	if state != "death":
		eye.current = true
		shock = 1.0 if state == "pause" else 0.3
	else:
		from = arena.player.camera.global_position
		from_turn = arena.player.camera.global_basis.get_rotation_quaternion()
		plunged = arena.player.edge.how == "falls" and arena.player.last.how == "falls"
		if arena.player.last.buried: # and the player never left the grave, or died in the iron coffin down in the street
			t = FALLS[1]
		if plunged: # the player is falling already, and the fall goes on without a cut
			t = FALLS[0]
	if state == "pause":
		crumble(26, 1.0)
		noise("lid", 0.93, -6)
	face(1.0)
	strewn.open(state)
	for w in leaners:
		if state == "out": # nobody's there yet
			w.zombie.hide()
		lean(w, 1.0)

# Back to the fight, at once.
func shut() -> void:
	if how == "":
		return
	how = ""
	rising = -1.0
	hide()
	give_back()

func give_back() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	wind.stop()
	var p = arena.player
	p.camera.current = true
	eye.cull_mask = 0xFFFFF
	arena.bounce.eyed.clear() # which lamps the player sees by
	arena.city.apply()
	p.body.speed.y -= 2.2 # you were just lying down
	p.neck.speed.x += 1.4

# Out of the hole. The first time in a sitting a helicopter fetches the player (arrival.gd), and after that the player flies up along the tower.
func climb() -> void:
	if arena.arrives():
		shut()
		arena.arrival.joins(eye) # after the light of the grave is gone
		return
	if still():
		shut()
		return
	how = ""
	rising = 0.0
	visible = true
	eye.current = true
	from = eye.global_position
	noise("soil", 0.92, -3)
	noise("ascend", 1.0, -6)
	crumble(30, 1.0)

# The grave without a menu, for as long as anybody can see the grave from the helicopter's rope.
func sets_stage() -> void:
	staged = true
	how = ""
	rising = -1.0
	show()
	parted = 0.0
	fades.assign((writing + engraved).filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.is_visible_in_tree()))
	fades.shuffle()
	faded = fades.size()
	for n: Variant in writing: # on the other pages
		if is_instance_valid(n) and n not in fades:
			n.hide()
	noise("soil", 0.75, -6) # the headstone sinks in, or the player wouldn't see who comes
	if lid:
		lid.hide()
	var late := range(letters.size()) # the letters come down behind the headstone, out of the sky the helicopter comes from, each at a different moment (the user)
	late.shuffle()
	for i in letters.size():
		if title.is_visible_in_tree() and letters[i].snaps == INF:
			letters[i].snaps = 0.3 + late[i] * 0.07 + randf() * 0.06 # all of the letters and ropes lie before the helicopter comes (LETTERS)
	eye.cull_mask = 0xFFFFF

func plays(delta: float) -> void:
	clock += delta
	t += delta
	eye.global_transform = arena.player.camera.global_transform # the player looks through another camera now, but the zombies look at `eye`
	var wash: float = arena.arrival.washes() if arena.arrival else 0.0
	for l in letters:
		l.speed += (sin(clock * 9 + l.phase) + sin(clock * 5.3 + l.phase * 2)) * 11 * wash * delta
		l.spin += sin(clock * 7 + l.phase * 3) * 14 * wash * delta
	swing(delta)
	parted = move_toward(parted, 1, delta / 1.4)
	arena.air.ambient_light_energy = lerpf(GLOOM, arena.air.ambient_light_energy, parted)
	while fades and fades.size() > (1 - parted * 1.6) * faded: # one after the other goes out
		var n: Variant = fades.pop_back()
		if is_instance_valid(n):
			n.hide()
	stone.position.y = DEEP - 0.95 * smoothstep(0, 1, parted)
	if parted < 1 and randf() < delta * 14:
		crumble(3, 0.4)
	for w in leaners:
		lean(w, 1 - exp(-delta * 9))
	strewn.run(delta)
	if lobby:
		lobby.step(delta)
	lamp.light_energy = lerpf(lamp.light_energy, 2.0 + sin(clock * 13) * 0.08, 0.2)
	if randf() < delta * 9 * wash:
		crumble(4, 0.7)
	fall(delta)
	if not arena.arrival or not arena.arrival.carries() or eye.position.length() > arena.arrival.NEARBY:
		staged = false
		hide()
		end_lobby() # everybody is on the way up

# A player who doesn't want the view to move without the mouse isn't flown anywhere either.
func still() -> bool:
	return hud.movement.value < 0.15

# Whether the player lies in the grave and there's anything on the walls, so the player wants the mouse.
func is_ready() -> bool:
	return how != "" and landed and is_written()

# Whether the player lies in the grave, and not on the way down or up. Then nothing that happens up there changes what the player sees: not the tower's lamps, the tower's
# dark, the tower's fire, or whatever is wrong with the player's eyes. city.gd asks this function as well.
func is_in() -> bool:
	return eye.current and landed and rising < 0 and how in ["menu", "pause", "death"]

var looked := 0.0 # seconds until the grave looks for new lamps up there

func new_lobby() -> void:
	end_lobby()
	lobby = Lobby.new(self)
	add_child(lobby)

# The menu is only the player's own grave again.
func end_lobby() -> void:
	if lobby:
		lobby.shows_circle(false)
		pages.drop(Lobby.PAGE)
		lobby.free()
		lobby = null
		stone.position.y = DEEP

# In every frame that you see from here.
func clear_eyes(delta: float) -> void:
	var within := is_in()
	var sees := 0xFFFFF & ~LAMPS if within else 0xFFFFF
	looked -= delta
	if within and (sees != eye.cull_mask or looked <= 0 and not get_tree().paused):
		looked = 1.0
		for kind: String in ["OmniLight3D", "SpotLight3D"]:
			for l: Light3D in arena.find_children("*", kind, true, false):
				if not is_ancestor_of(l):
					l.layers = LAMPS # every other camera sees the lamps' layer too, so the lamps can stay on the layer
	if sees != eye.cull_mask:
		eye.cull_mask = sees
		arena.city.apply() # which doesn't run while the game stands still
	if within:
		arena.air.ambient_light_energy = GLOOM
		var film: ImageTexture3D = arena.city.film.stock[arena.city.Film.YOURS] # comes from another thread, sometimes after the player has lain down, and new with every other brightness
		if arena.air.adjustment_color_correction != film:
			arena.air.adjustment_color_correction = film
		for what: String in ["saturation", "contrast", "brightness"]:
			arena.air.set("adjustment_" + what, 1.0)

func noise(what: String, pitch := 1.0, louder := 0.0) -> void:
	if what not in Sfx.all:
		return
	var out := AudioStreamPlayer.new()
	out.stream = Sfx.pick(what)
	out.pitch_scale = pitch * randf_range(0.95, 1.05)
	out.volume_db = Sfx.LEVELS.get(what, 0.0) + louder
	out.finished.connect(out.queue_free)
	add_child(out)
	out.play()

func _process(delta: float) -> void:
	if waits:
		strewn.run(delta)
	if staged:
		plays(minf(delta, 0.05))
		return
	if how == "" and rising < 0:
		return
	delta = minf(delta, 0.05)
	clock += delta
	t += delta
	shock = move_toward(shock, 0, delta * 3.2)
	if rising >= 0:
		rise(delta)
	elif how == "death" and not landed:
		if t - delta < FALLS[0] and t >= FALLS[0] and not still():
			noise("plunge", 1.0, -6)
		drop()
	else:
		face(1 - exp(-delta * 5))
	swing(delta)
	for w in leaners:
		lean(w, 1 - exp(-delta * 9))
	strewn.run(delta)
	if how != "":
		react(delta)
		lean_stone(delta)
	if not lobby and arena.coop and arena.coop.net.is_in() and (how == "menu" or how in ["death", "out"] and is_ready()):
		new_lobby()
	if how == "death":
		tell(delta)
	elif how == "out":
		come_to_light(delta)
	if how in ["death", "out"]:
		arena.album.hangs(self, delta)
	if lobby: # after everything else has said where the headstone is
		lobby.step(delta)
		if not arena.coop and lobby.is_over():
			end_lobby()
	yew.step(delta)
	hear(delta)
	arena.air.ambient_light_energy = GLOOM + 0.45 * yew.up # city.gd puts the light back
	clear_eyes(delta)
	if landed and randf() < delta * (0.9 if how != "death" else 3.5):
		crumble(2 if how != "death" else 5, 0.4)
	fall(delta)

# The wind up there, a zombie over the player, and the player's own heart.
func hear(delta: float) -> void:
	if how == "out": # quiet, for the first time
		return
	if not wind.playing and "wind" in Sfx.all and get_tree().paused: # otherwise you hear the game's
		wind.stream = Sfx.all.wind[0]
		wind.volume_db = Sfx.LEVELS.wind - 5
		wind.play()
	beat -= delta
	if beat <= 0 and landed:
		beat = randf_range(1.12, 1.2) if how != "death" else 0.8
		if how == "death":
			noise("heart", 0.8, -13)
		lamp.light_energy += 0.35 # the heartbeat is in the light, too
	moan -= delta
	if moan <= 0:
		moan = randf_range(4, 9)
		noise(["overhead", "knocking", "soil"].pick_random(), randf_range(0.68, 1.04), -11)

# Where the player's eyes are and what the eyes look at. The eyes follow the mouse a little.
func face(quick: float) -> void:
	var size := get_viewport().get_visible_rect().size
	if pointer == Vector2.INF:
		pointer = get_viewport().get_mouse_position()
	var at := (pointer / size * 2 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE) if how != "death" or t > FALLS[1] else Vector2.ZERO
	look = look.lerp(at, quick)
	var narrow := clampf(1.7 / (size.x / size.y), 1, 1.5) # on a tall window you see the walls as well
	eye.fov = clampf(FOV * narrow, FOV, 100)
	var breath := sin(clock * 1.3)
	var shakes: float = shock * hud.Settings.now.shaking
	eye.position = EYE + Vector3(look.x * 0.07, breath * 0.008 + shakes * shakes * 0.32, 0)
	eye.rotation = Vector3(UP - look.y * 0.07 + breath * 0.004 + shakes * sin(clock * 60) * 0.03, -look.x * 0.13, sin(clock * 0.37) * 0.008 + shakes * sin(clock * 47) * 0.04)
	var reach := eye.position + (eye.basis * Vector3(look.x * 0.95, -look.y * 0.7, -1)).normalized() * 1.75
	reach = reach.lerp(eye.position + Vector3(look.x * 0.5, 0.35, -0.35), lies_over) # and the lamp is between the player and the stone when the stone bends down
	lamp.position = lamp.position.lerp(Vector3(clampf(reach.x, -1.25, 1.25), clampf(reach.y + 0.2, 0.55, 1.9), clampf(reach.z, -1.45, 0)), quick)
	lamp.light_energy = lerpf(lamp.light_energy, 2.0 + sin(clock * 13) * 0.08 + sin(clock * 7.1) * 0.12, 0.2)
	if lobby and lobby.body.up > 0:
		lobby.looks_out()

func rise(delta: float) -> void:
	rising += delta
	var s := clampf(rising / RISES, 0, 1)
	if s >= 1:
		rising = -1
		hide()
		end_lobby()
		give_back()
		return
	var to: Transform3D = arena.player.camera.global_transform
	var start := global_transform * Transform3D(Basis.from_euler(Vector3(UP, 0, 0)), EYE)
	var out := smoothstep(0, 0.2, s) # first your hands, then your head
	var up := smoothstep(0.12, 0.58, s) # then up along the outside of the tower, higher than the tower's walls,
	var across := smoothstep(0.5, 0.84, s) # over the edge with the roof below you,
	var down := smoothstep(0.76, 1.0, s) # and into your boots. Never through the floor (the user)
	var at := start.origin + Vector3.UP * (out * 2.2 + sin(out * PI) * 0.15)
	at.y = lerpf(lerpf(at.y, to.origin.y + ABOVE, up), to.origin.y, down)
	at.x = lerpf(at.x, to.origin.x, across) + global_basis.x.x * sin(up * PI) * 3
	at.z = lerpf(at.z, to.origin.z, across) + global_basis.x.z * sin(up * PI) * 3
	var turn := start.basis.get_rotation_quaternion()
	var there := to.origin - at
	if there.length() > 1:
		turn = turn.slerp(Basis.looking_at(there, Vector3.UP if absf(there.normalized().y) < 0.97 else -to.basis.z).get_rotation_quaternion(), smoothstep(0.36, 0.62, s))
	eye.global_transform = Transform3D(Basis(turn.slerp(to.basis.get_rotation_quaternion(), smoothstep(0.72, 0.97, s))), at)
	eye.fov = lerpf(FOV, arena.player.fov, s) + sin(up * PI) * 22 * hud.movement.value

# You go over the edge backwards and fall all the way down, with your eyes on where you were.
func drop() -> void:
	if t < FALLS[0]:
		return
	eye.current = true
	if still() or arena.collapse: # buried, you only come to down here
		t = FALLS[1]
	var s := (t - FALLS[0]) / (FALLS[1] - FALLS[0])
	if s >= 1:
		landed = true
		shock = 1.6
		crumble(50, 1.6)
		noise("buried", 0.84, -3)
		hud.eyes.wipe() # no blood on your eyes down here (the user)
		face(1.0)
		return
	var end := global_transform * EYE
	var over_edge := (end - from) * Vector3(1, 0, 1)
	if plunged:
		var turn: Basis = global_basis * Basis.from_euler(Vector3(UP + (1 - s) * 0.7, sin(s * 5) * 0.12, sin(s * 6) * 0.5 * (1 - s)))
		eye.global_transform = Transform3D(Basis(from_turn.slerp(turn.get_rotation_quaternion(), smoothstep(0, 0.45, s))), from + over_edge * smoothstep(0, 1.15, s) / smoothstep(0, 1.15, 1.0) + Vector3.UP * (end.y - from.y) * pow(s, 1.25))
		eye.fov = lerpf(FOV + 26, FOV, s)
		return
	var at := from + over_edge * (1 - pow(1 - s, 2.4)) + Vector3.UP * ((end.y - from.y) * pow(s, 2.1) + sin(minf(s * 2.4, 1) * PI) * 4)
	var up := UP + (1 - s) * 0.5
	eye.global_transform = Transform3D(global_basis * Basis.from_euler(Vector3(up, sin(s * 5) * 0.12, sin(s * 7) * 0.35 * (1 - s))), at)
	eye.fov = FOV + 16 * sin(s * PI)

# On which rope a letter hangs last: -1 left, 1 right.
static func side_of(i: int) -> float:
	return -1.0 if i * 5 % 3 else 1.0

# One rope snaps far up, the letter swings on the other rope for a moment, and then falls behind the headstone and stays there, and both ropes come down after the letter (gallows.gd).
func comes_down(l: Dictionary, delta: float) -> void:
	var before: float = l.snaps
	l.snaps -= delta
	var on: Node3D = l.node.get_parent()
	var since: float = -l.snaps
	if before > 0 and l.snaps <= 0:
		noise("sign_twine", randf_range(0.81, 1.37))
		l.fast = Vector3(randf_range(-0.3, 0.3), 0, randf_range(-1.5, -1.0))
		l.whirl = Vector3(randf_range(-2.4, -0.8), randf_range(-1.6, 1.6), -l.hangs * randf_range(1.0, 2.6))
		l.lies = false
	if l.snaps > 0 or l.lies:
		return
	var loose: float = 0.0 if l.ropes.size() < 2 else 0.32 # seconds on one rope
	for k in l.ropes.size():
		if not l.ropes[k].fast and since >= (loose if k == int(l.hangs > 0) else 0.0):
			gallows.snaps(l.ropes[k])
	if since < loose:
		l.node.rotation.z = lerpf(l.node.rotation.z, -l.hangs * 0.75, 1 - exp(-delta * 9))
		l.node.position = Vector3(0, -0.12 * since / loose, 0)
		return
	l.fast.y -= 9.8 * delta
	on.position += l.fast * delta
	l.node.rotation += l.whirl * delta
	if on.position.y + l.node.position.y - 1.0 < DEEP and l.fast.y < 0: # the letter hangs a metre and more below that point
		l.lies = true
		on.position.y = DEEP + 0.16
		on.rotation = Vector3(-1.45, randf_range(-0.6, 0.6), 0) # flat on the back
		l.node.rotation = Vector3(0, 0, randf_range(-0.8, 0.8))
		l.node.position = Vector3(0, 1.2, 0)
		l.front.emission = RUST * 0.1
		noise("sign_iron", randf_range(0.67, 1.25))

func swing(delta: float) -> void:
	if not title.is_visible_in_tree():
		return
	for l in letters:
		if l.snaps < INF:
			comes_down(l, delta)
		if l.snaps < 0: # nothing holds the letter any more
			continue
		var wind := sin(clock * 0.9 + l.phase) * 0.35 + sin(clock * 0.43 + l.x * 0.5) * 0.5
		l.speed += (wind * 0.5 - l.swing * 9 - l.speed * 0.9) * delta
		var near: float = maxf(1 - absf(look.x * 4.6 - l.x) / 0.7, 0) * smoothstep(-0.25, -0.5, look.y)
		l.speed += near * clampf((look.x - l.get("was", look.x)) * 60, -4, 4) * delta * 9 # the player brushes past the letters
		l.was = look.x
		l.spin += (sin(clock * 0.6 + l.phase * 3) * 0.3 - l.turn * 5 - l.spin * 0.8 + near * 0.6) * delta
		l.swing += l.speed * delta
		l.turn += l.spin * delta
		l.node.get_parent().position = l.home + Vector3.UP * lifted
		l.node.rotation = Vector3(sin(clock * 0.7 + l.phase) * 0.03, l.turn, l.swing)
		var dark: bool = l.bad and sin(clock * 13) + sin(clock * 5.1) > 0.75
		l.front.emission = RUST * (0.12 if dark else 0.62 + near * 0.6 + sin(clock * 2.1 + l.x) * 0.05)
	gallows.step(delta, lifted)

# A zombie on both knees at the edge, bent over the player.
func lean(w: Dictionary, quick: float) -> void:
	var e = w.zombie
	var p: float = w.phase
	var home := (w.at as Vector3) * Vector3(1, 0, 1)
	var seen := eye.position.direction_to(Vector3(home.x * 0.62, DEEP + 0.5, home.z * 0.8))
	var gaze := clampf((seen.dot((eye.basis * Vector3(look.x * 1.2, -look.y * 0.7, -1)).normalized()) - 0.93) / 0.05, 0, 1) if landed and how != "" else float(arena.arrival.tears_loose()) if staged and arena.arrival else 0.0 # the player looks at the zombie, and the zombie knows
	w.near = lerpf(w.near, gaze, quick * 0.5)
	if how == "out": # nobody wants anything from you any more
		lies(w)
		return
	var arrives := smoothstep(0.1, 0.8, t - FALLS[1] - p * 0.025) if how == "death" else smoothstep(-0.8, 0.5, t - p * 0.02) # the zombies come to see
	var much: float = (w.lean + sin(clock * 0.5 + p) * 0.12 + sin(clock * 1.7 + p * 2) * 0.03 + w.near * 0.28 + (0.18 if how == "death" else 0.0)) * arrives
	if staged: # the zombies step back and look up, until the player is on the way out
		much *= 1 - 0.75 * (1 - w.near) * smoothstep(0, 1, parted)
		home += home.normalized() * 1.1 * (1 - w.near) * smoothstep(0, 1, parted)
	if lobby: # the zombies duck while the player stands up in the grave and looks at friends
		arrives *= 1 - lobby.crowded_out()
	arrives *= 1 - smoothstep(0, 0.2, yew.up) # and while the player goes to the dead tree
	if arrives <= 0.02 and e.visible and (lobby or yew.up > 0):
		e.hide()
		w.ducks = true
	elif arrives > 0.02 and w.get("ducks", false): # only a zombie that has ducked: strewn.gd hides others, to make room for bodies
		e.show()
		w.ducks = false
	var middle := Vector3(0, 0, clampf(home.z, -1.3, 0.2))
	e.position = home + Vector3.UP * (DEEP - 0.34 - (1 - arrives) * 0.9) + (home - middle).normalized() * (0.1 + (1 - arrives) * 0.5)
	e.rotation.y = atan2(home.x - middle.x, home.z - middle.z)
	e.turn(e.HIPS, -0.35 * much, 0, 0, quick)
	e.turn(0, -1.35 * much, sin(clock * 0.63 + p) * 0.16, sin(clock * 0.41 + p) * 0.1, quick)
	# Whatever the rest of the zombie does, the zombie's eyes never leave the player.
	var head: Node3D = e.pieces[1].node
	var twitch := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * (0.3 if randf() < 0.015 + w.near * 0.12 else 0.0)
	var to_you: Vector3 = head.get_parent().global_transform.affine_inverse() * eye.global_position - head.position
	var stare := Basis.looking_at(to_you, Vector3.UP) * Basis.from_euler(Vector3(0, 0, e.tilt * 0.9 + sin(clock * 0.37 + p) * 0.4) + twitch)
	head.quaternion = head.quaternion.slerp(stare.get_rotation_quaternion(), minf(quick * 1.4, 1))
	var to_body: Transform3D = e.body.global_transform.affine_inverse()
	for k in 2:
		var side := k * 2 - 1.0
		var grabs := clampf(maxf(sin(clock * (0.6 + k * 0.17) + p * 1.7 + k * 2.4) * 1.4, w.near), 0, 1) * arrives # down at you, or holding on to the edge
		var shoulder: Vector3 = to_body * e.pieces[3 + k * 2].node.global_position
		var paws := Vector3(home.x * 0.5 + sin(clock * 1.9 + p + k * 2) * 0.22, (0.75 if w.lean < 0.5 else 1.35) + sin(clock * 2.7 + p * 2 + k) * 0.16, home.z * 0.62 + 0.3 + side * 0.16) # at the air over you, but not before what's written on the walls
		if staged and w.near > 0.5: # the player gets away
			paws = paws.lerp(eye.position + Vector3(home.x * 0.1, -0.9, -0.2 + side * 0.15), w.near)
		var way: Vector3 = to_body * (global_transform * paws) - shoulder
		var edge: Vector3 = to_body * (global_transform * (home + Vector3.UP * (DEEP + 0.03) - (home - middle).normalized() * 0.3)) + Vector3(side * 0.3, 0, 0)
		var to: Vector3 = edge.lerp(shoulder + way.normalized() * minf(way.length(), 0.67), grabs)
		e.reach(3 + k * 2, to, Vector3(side, 0.4, 0.5), quick)
		e.reach(2 + k * 2, Vector3(side * 0.13, 0.4, 0.42), Vector3(0, -0.6, -1), quick) # the shins lie on the grass behind the zombie: legs that hung into the grave hid what's written there

# A zombie who came down with the tower lies about, half over the edge.
func lies(w: Dictionary) -> void:
	var e = w.zombie
	var home := (w.at as Vector3) * Vector3(1, 0, 1)
	var out := (home - Vector3(0, 0, clampf(home.z, -1.3, 0.2))).normalized()
	e.basis = Basis(Vector3.UP, atan2(out.x, out.z) + sin(w.phase) * 0.6) * Basis(Vector3.RIGHT, -PI / 2 - 0.12)
	e.position = home + out * (1.3 if absf(out.x) < 0.7 else 1.8) + Vector3.UP * (DEEP + 0.2) # but not over what's written on the walls
	e.turn(0, -0.1, sin(w.phase * 3) * 0.3, 0, 1)
	e.turn(1, -0.7, sin(w.phase * 2) * 0.7, 0.3, 1)
	for k in 2:
		e.turn(3 + k * 2, -2.7 + sin(w.phase * 5 + k) * 0.4, 0, (k * 2 - 1) * 0.3, 1)
		e.turn(4 + k * 2, -0.2, 0, 0, 1)
		e.turn(2 + k * 2, 0.2 + sin(w.phase * 2 + k) * 0.3, 0, (k * 2 - 1) * 0.2, 1)
		e.turn(7 + k * 2, -0.3, 0, 0, 1)
	e.glare(Color("15100c"))

# A stone for each time the player got out, the higher the player had rung the bell the taller (collapse.gd). The stones stand between the player and the tower.
func remember() -> void:
	var all: Array = hud.outs.duplicate()
	all.sort()
	all.reverse()
	var rng := Arena.seeded(31)
	for i in mini(all.size(), 14):
		var tall := minf(1.9 + all[i] * 0.11, 6.0)
		var side := 1.0 if i % 2 else -1.0
		var on := Node3D.new()
		on.position = Vector3(side * (2.5 + i / 2 * 1.35), DEEP, -4.1 - i / 2 % 3 * 1.1 - tall * 0.25)
		on.rotation = Vector3(0, -side * 0.35, rng.randfn(0, 0.03))
		var d: RefCounted = arena.Dressing.new({}, 40 + i)
		d.edge = 0.0
		var block := 0.12
		for j in int(tall / block):
			var y := (j + 0.5) * block
			var wide := 0.46 * (1.0 if y < tall - 0.46 else sqrt(maxf(1 - pow((y - tall + 0.46) / 0.46, 2), 0.02)))
			var many := maxi(roundi(wide * 2 / block), 1)
			for k in many:
				d.add(Vector3(block, block, 0.24), Vector3((k - many / 2.0 + 0.5) * block, y, -rng.randf_range(0, 0.02)), d.paint(["b9b09a", "aaa28e", "c4bba6"][rng.randi() % 3]))
		Arena.batch(on, d.boxes)
		for line: Array in [["GOT OUT", tall - 0.55, 0.12], [str(all[i]), tall - 0.95, 0.3]]:
			var cut := written(line[0], line[2], Color("6e0c08"), Letters.heavy)
			cut.position = Vector3(0, line[1], 0.135)
			on.add_child(cut)
		around.add_child(on)

# --- Earth ---

func crumble(many: int, hard: float) -> void:
	for i in many:
		if falling.size() >= CRUMBS:
			return
		var a := randf() * TAU if hard > 0.4 else randf_range(0.2, PI - 0.2) # the few that always fall come down beside the player, not before what's written on the walls
		var high := randf_range(0, 0.5 + hard) if not lobby or lobby.body.up < 0.3 else randf_range(-0.5, 0.0) # or the earth would fall right before the eyes of a player who stands there, black against the sky
		falling.append({at = Vector3(cos(a) * 1.5, DEEP + high, -0.6 + sin(a) * 1.5), speed = Vector3(-cos(a), randf_range(-0.5, 0.6), -sin(a)) * randf_range(0.2, 1.4) * hard, size = randf_range(0.015, 0.06) * (1 + hard * 0.5), turn = Vector3(randf(), randf(), randf()) * 6, spin = Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5)), color = Color(["241a12", "3a2a1c", "553b26", "1e1610"].pick_random())})

func fall(delta: float) -> void:
	for c in falling:
		c.speed.y -= 9.8 * delta
		c.at += c.speed * delta
		c.turn += c.spin * delta
	falling = falling.filter(func(c: Dictionary) -> bool: return c.at.y > 0)
	crumbs.multimesh.visible_instance_count = falling.size()
	for i in falling.size():
		var c := falling[i]
		crumbs.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(c.turn).scaled_local(Vector3.ONE * c.size), c.at))
		crumbs.multimesh.set_instance_color(i, c.color)

# --- Your mouse ---

# Where the mouse is on the wall, or somewhere far off if the mouse isn't on the wall.
func on_wall(side: int) -> Vector2:
	var in_wall := (global_transform * walls[side]).affine_inverse()
	var start := in_wall * eye.project_ray_origin(pointer)
	var way := in_wall.basis * eye.project_ray_normal(pointer)
	if way.z > -0.01:
		return Vector2.ONE * 99
	var hit := start - way * start.z / way.z
	return Vector2(hit.x, hit.y)

# Whether the headstone with the code stands before that line, for the player's eyes. A click on the stone must not turn a page, or HIDE THE CODE would be gone.
func is_covered(s: Dictionary) -> bool:
	return lies_over > 0.5 and s.wall == 1 and s.area.end.y > 0.72

func react(delta: float) -> void:
	var before := over
	over = {}
	if not is_written() or hud.asks() or yew.up > 0 or yew.wants:
		return
	if lobby and lobby.wants_up:
		says_friends()
		return
	var there := [on_wall(0), on_wall(1), on_wall(2)]
	for s in spots:
		if landed and pages.has(s) and not is_covered(s) and (held == s or not held and s.area.has_point(there[s.wall]) and s.name.text and (s.has("slider") or s.use.is_valid())): # one that says nothing isn't there
			over = s
	if over and over != before:
		noise("etch", 0.94, -11)
		if arena.need_mouse: # the window may be on another screen by now
			arena.Pointer.wears()
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if over else Input.CURSOR_ARROW)
	for s in spots:
		if not pages.has(s):
			continue
		s.warm = move_toward(s.warm, float(s == over), delta * 7)
		s.name.modulate = s.get("ink", CLAY).lerp(WET, s.warm)
		if s.has("use"):
			var says: String = s.text.call()
			if says != s.name.text and s.has("size"): # not a photograph (album.gd). On one line however long the text is, or the red lines above and below run through the letters
				s.name.pixel_size = minf(s.size, WIDE / maxf(s.name.font.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, s.name.font_size).x, 1))
			s.name.text = says
			if s.has("plate"):
				if s.on.text != s.plate.call():
					s.on.text = s.plate.call()
					fit_plate(s)
				s.bone.visible = s.on.text != "" # no plate for a friend who isn't there (page SOUND)
				if s.bone.visible:
					s.bone.remove_meta("bare")
				else:
					s.bone.set_meta("bare", true)
				var red: bool = s.has("red") and s.red.call()
				s.bone.material_override.albedo_color = WET if red else Color("c9bd9a")
				s.bone.material_override.emission = WET if red else Color("c9bd9a")
				s.bone.material_override.emission_energy_multiplier = 0.25 + 0.5 * s.warm
				continue
			var long: float = s.name.font.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, s.name.font_size).x * s.name.pixel_size
			s.line.scale.x = (long + 0.03 + 0.06 * s.warm * float(not s.has("tab"))) / 0.86 # as long as the words (the user, 2026-12-31: "the red bar under quit is way too big")
			if s.has("tab"):
				s.line.visible = pages.page == s.tab
				s.name.modulate = s.name.modulate if pages.page != s.tab else WET
			else:
				if s.has("size"):
					s.area = Rect2(s.area.get_center().x - long / 2 - 0.06, s.area.position.y, long + 0.12, s.area.size.y)
				s.line.visible = s.name.text != ""
				if s.line.visible: # while a page turns over, pages.gd says what is there
					s.line.remove_meta("bare")
				else:
					s.line.set_meta("bare", true)
			continue
		if held == s:
			var share := clampf((there[0].x - s.x) / s.long, 0, 1)
			s.slider.value = lerpf(s.slider.min_value, s.slider.max_value, share)
		var share: float = s.slider.ratio
		s.name.text = "%s %s" % [s.title, s.value.call(s.slider.value)]
		s.full.scale = Vector3(maxf(share * s.long, 0.001), 0.032, 0.012)
		s.full.position = walls[0] * Vector3(s.x + share * s.long / 2, s.y, 0.012)
		s.grip.position = walls[0] * Vector3(s.x + share * s.long, s.y - 0.01, 0.03) # any further out or up, and the player sees the knob before the line over the groove
		var turn := Vector3.ZERO
		match s.knob:
			"eye": turn = Vector3(look.y * 0.5, look.x * 0.7 + 0.5, 0) * (1.0 + s.warm * 0.3)
			"coffin": turn = Vector3(0, 0, sin(clock * 3.1) * 0.35 * share)
			"crosshair", "shell", "letter", "stone": turn = Vector3(0, 0.4, 0)
			"bell": turn = Vector3(0, 0.3, sin(clock * 5) * 0.4 * share)
			"knife": turn = Vector3(0, 0.3, (1 - share) * 0.7 + s.warm * sin(clock * 16) * 0.05)
			"candle": s.grip.get_node("flame").scale = Vector3(1, 1, 1) * (0.35 + share * (0.95 + 0.12 * sin(clock * 23) * sin(clock * 9.1)))
			"skull": s.grip.get_node("jaw").position.y = -0.043 - 0.018 * share - 0.014 * share * absf(sin(clock * 9))
		s.grip.basis = walls[0].basis * Basis.from_euler(turn).scaled(Vector3.ONE * (0.85 + s.warm * 0.2))
	pages.step(delta)
	close_lid(over.get("knob", "") == "candle", delta)
	# And the way out.
	var wants: bool = not over and landed
	go.get_meta("front").emission = (WET if wants else CLAY) * (0.55 + 0.25 * sin(clock * 4)) if wants else CLAY * 0.25
	go.get_meta("front").albedo_color = WET if wants else CLAY
	var together: bool = arena.coop and arena.coop.net.others()
	var goes_on: bool = arena.coop and not get_tree().paused # for the others
	var left: int = arena.collapse.still_in_there() if arena.collapse and how in ["death", "out"] else -1
	say("%s IS STILL IN THERE" % arena.coop.name_of(left) if left >= 0 else "CLIMB OUT" if how not in ["death", "out"] else "CLIMB AGAIN" if not together else "ALL CLIMB AGAIN")
	var asks: bool = hud.Trials.now >= 0 and hud.trials and hud.trials.has_key() # T for the thing the player tries
	under.text = ("click to climb. clear each floor, don't look down" if not asks else "click to climb. T: good or bad?") if how == "menu" else "" if left >= 0 else "click to try again. T: good or bad?" if how in ["death", "out"] and asks else "click" if how == "death" else "click. there's another one" if how == "out" else "nobody hunts you in here. click or press Esc" if goes_on else "click or press Esc"
	if left < 0:
		says_friends()
	if pages.waits_for: # the line under CLIMB OUT says what the thing under the player's mouse does: a click there doesn't climb
		under.text = "Press the new key. Esc keeps the old key"
	elif over.get("about", ""):
		under.text = over.about
	under.pixel_size = minf(0.056, 0.056 * 2.45 / maxf(Letters.signs.get_string_size(under.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * 0.056 / (48 * 0.714), 0.1)) / (48 * 0.714)

# With friends the big word is about the bells.
func says_friends() -> void:
	var words: Array = lobby.words() if lobby and lobby.is_open() else []
	if words:
		say(words[0])
		under.text = hud.Keys.says(words[1])

func _input(event: InputEvent) -> void:
	if event is InputEventMouse: # not where the mouse is by now: on a slow computer the mouse has moved on
		pointer = event.position
	if how == "":
		return
	if pages.hears(event): # the player's new key for something
		get_viewport().set_input_as_handled()
		return
	if yew.takes(event):
		get_viewport().set_input_as_handled()
		return
	if not is_written():
		if event is InputEventMouseMotion and t > OUT.sooner and event.relative.length() > 3 or event is InputEventMouseButton and event.pressed and t > OUT.click:
			write()
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if lobby and not hud.console.visible and not hud.asks() and not pages.waits_for and lobby.takes(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and held:
		react(0)
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or hud.console.visible or hud.asks():
		return
	if not event.pressed:
		held = {}
		return
	react(0)
	if over:
		noise("carve", 0.87, -7)
		shock = maxf(shock, 0.12)
		if over.has("use"):
			over.use.call()
		else:
			held = over
			react(0)
	var near := func(side: int) -> bool: return absf(on_wall(side).x) < 1.2 and on_wall(side).y < DEEP + 0.2
	if not over and lobby and lobby.company() and not near.call(0) and not near.call(2):
		lobby.pulls()
		get_viewport().set_input_as_handled()
	elif over or landed and (near.call(0) or near.call(2)): # a near miss shouldn't start the game
		get_viewport().set_input_as_handled()

# --- Dead ---

# Your headstone comes down, and is cut line by line.
func tell(_delta: float) -> void:
	var since := t - FALLS[1] - 0.25
	var was := stone_down
	stone_down = clampf(since / 0.22, 0, 1)
	if lies_over <= 0:
		stone.position.y = DEEP + pow(1 - stone_down, 2) * 5 * float(landed) + 60 * float(not landed)
	if was < 1 and stone_down >= 1:
		shock = 1.0
		crumble(30, 1.2)
		noise("lid", 0.73, -3)
	for i in engraved.size():
		var due: float = 0.35 + i * 0.22
		var on: bool = since > due
		if on and not engraved[i].visible:
			shock = maxf(shock, 0.45 if i == 1 else 0.2)
			noise("chisel", 1.2 - i * 0.05, -6)
			crumble(6, 0.5)
		engraved[i].visible = on
		engraved[i].scale = Vector3.ONE * (1 + pow(maxf(1 - (since - due) / 0.12, 0), 2) * 0.8)
		if i == 2: # the score is counted out
			var n := roundi(arena.score * clampf((since - due) / 0.7, 0, 1))
			for l: Label3D in engraved[i].get_children():
				l.text = hud.thousands(n)
