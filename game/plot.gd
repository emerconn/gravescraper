extends Node3D
# One player's grave in the lobby (lobby.gd): the hole, the headstone with the player's name and last climb, the bell for people who were buried alive, the cord of
# the bell, the lantern, the earth that friends shovel in, and the body of the player (sitter.gd). Seen from the middle of the grave's bottom, with the feet
# at -z, like the player's own grave in grave.gd. The player's own grave has walls and a headstone already, so here that grave only gets the bell and the earth.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const Letters := preload("res://game/letters.gd")
const Sitter := preload("res://game/sitter.gd")
const DEEP := 1.5 # from the bottom to the edge, as in grave.gd
const OUTLINE := [Vector2(-1.32, -1.9), Vector2(1.32, -1.9), Vector2(2.05, -0.3), Vector2(1.4, 1.3), Vector2(-1.4, 1.3), Vector2(-2.05, -0.3)]
const NARROW := 0.62 # a friend's grave is so much narrower than the player's own, which has to have room for the menu. So the friends are nearer
const BIG := 1.35 # and a friend's body so much bigger than in the fight, or nobody would see what a friend does
const OPENS := 1.3 # seconds until a new grave has broken open,
const RISES := [0.7, 1.7] # and when the headstone comes up out of the earth
const SHUTS := 1.6 # seconds until the grave of a player who leaves has fallen in
const STONE := Vector3(0, DEEP, 1.95) # behind the head, so friends read the stone over the player's shoulder
const HIGH := 2.3 # the headstone,
const WIDE := 1.7
const HOOK := Vector3(-0.42, DEEP + 1.72, -0.32) # where the bell hangs, over the grave
const OWN_HOOK := Vector3(-0.92, DEEP + 1.42, -1.6) # the player's own bell: up on the left, where the player who looks at the middle of the circle sees the bell ring, and not before any friend's face
const FOOT := Vector3(-1.75, DEEP, -0.75) # and where the iron rod stands in the ground
const CORD := 0.5 # metres of cord under the bell of the player at this machine
const FULL := 0.55 # metres over the edge that the earth reaches when the player is buried: only the cap and one hand stick out
const GOLD := Color("ffc24a")

var lobby: Node3D
var who := 0
var mine := false
var body: Sitter
var stone := Node3D.new()
var lines: Array[Node3D] = [] # what is carved
var carved := []
var bell := Node3D.new()
var tongue: Node3D
var shine: Material # of the bell, while the bell rings
var cord := MeshInstance3D.new()
var handle: MeshInstance3D
var lantern := OmniLight3D.new()
var flame: MeshInstance3D
var mound := Node3D.new()
var ready_now := false # what the player says
var swing := 0.0
var swinging := 0.0
var glow := 0.0
var pulled_to := Vector3.INF # where the handle of the cord is, and how fast the handle swings
var pulls_away := Vector3.ZERO
var strokes := 0 # of the bell, since the cord was pulled
var is_dark := false # the friend's line is silent
var opened := 0.0 # seconds since the ground began to break open
var leaves := -1.0 # seconds since the player has gone, or below 0
var earth := 0.0 # how full of earth the grave is, 0-1
var heaped := 0.0 # and how full the grave looks, on the way there
var clock := randf() * 20

func _init(of: Node3D, number: int, own: bool) -> void:
	lobby = of
	who = number
	mine = own
	body = Sitter.new(number, own)

# The edge of a grave, seen from above.
static func edge(own: bool) -> PackedVector2Array:
	return PackedVector2Array(OUTLINE.map(func(at: Vector2) -> Vector2: return at * Vector2(1.0 if own else NARROW, 1)))

# From where the body's numbers count.
func where() -> Transform3D:
	return transform * body.transform

func look() -> Dictionary:
	return Sitter.Mate.LOOKS[who & 3]

func _ready() -> void:
	add_child(body)
	lobby.Pelt.arm(body)
	hang_bell()
	heap()
	if mine:
		stone.free() # the player's own stands in grave.gd
		opened = 99.0
		return
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * BIG), Sitter.STANDS * (1 - BIG)) # the eyes stay where the eyes are, or a throw at the head would miss on the friend's own machine
	dig()
	raise_stone()

# --- What everything is made of ---

func dig() -> void:
	var d := Dressing.new({}, 60 + who)
	d.stuff = "worn"
	d.edge = 0.012
	var soil := ["241a12", "2c2016", "33251a", "1e1610", "3a2a1c", "4a3322"]
	d.add(Vector3(3.0, 0.2, 3.6), Vector3(0, -0.12, -0.3), d.paint("1c140e"))
	for k in 6:
		var a := edge(false)[k]
		var b := edge(false)[(k + 1) % 6]
		var along := Vector3(b.x - a.x, 0, b.y - a.y)
		var way := along.normalized()
		var out := -way.cross(Vector3.UP)
		var many := ceili(along.length() / 0.3)
		for i in many:
			for j in 5:
				var at := Vector3(a.x, 0, a.y) + along * (i + 0.5) / many + out * d.some(0.1, 0.2) + Vector3.UP * (j + 0.5) * DEEP / 5
				d.add(Vector3(d.some(0.3, 0.42), 0.32, 0.3), at, d.paint(soil[d.rng.randi() % soil.size()]), Vector3(0, atan2(-way.z, way.x), d.some(-0.1, 0.1)))
			if d.rng.randf() < 0.8: # what was thrown out lies on the edge
				var clod := d.some(0.1, 0.26)
				d.add(Vector3(clod, clod * 0.7, clod), Vector3(a.x, DEEP, a.y) + along * d.rng.randf() + out * d.some(0.15, 0.5), d.paint(soil[d.rng.randi() % 5]), Vector3(d.some(0, 1), d.some(0, 3), d.some(0, 1)))
	Arena.batch(self, d.boxes)

# Taller than the player's own, because the name has to be over the head of the player who stands before the stone.
func raise_stone() -> void:
	var d := Dressing.new({}, 80 + who)
	d.stuff = "worn"
	d.edge = 0.0
	var block := 0.115
	for j in int(HIGH / block) + 1:
		var y := (j + 0.5) * block - 0.2
		var wide := WIDE / 2 * (1.0 if y < HIGH - 0.75 else sqrt(maxf(1 - pow((y - HIGH + 0.75) / 0.78, 2), 0.01)))
		var many := maxi(roundi(wide / block) * 2, 2)
		for i in many:
			var rim := absf(i - (many - 1) / 2.0) > many / 2.0 - 1.6 or y > HIGH - 0.2
			var colors := ["7f8a84", "8b958f", "6f7a74"] if rim else ["9da7a1", "a3ada7", "98a29c"]
			d.add(Vector3(block * 1.01, block * 1.01, 0.26), Vector3((i - many / 2.0 + 0.5) * block, y, d.some(0, 0.012)), d.paint(colors[d.rng.randi() % 3] if d.rng.randf() > 0.3 * float(y < 0.35) else "4e6038"))
	Arena.batch(stone, d.boxes)
	stone.position = STONE
	stone.rotation.y = PI # the front looks at the middle of the circle
	add_child(stone)

# A bent iron rod, the bell with a tongue, and the cord down into the grave.
func hang_bell() -> void:
	var iron := Arena.matte(Color("1c1f22"))
	var hook := HOOK if not mine else OWN_HOOK
	var top := hook + Vector3.UP * 0.32
	var side := signf(position.x) if not mine else -1.0 # the rod stands behind the friend, seen from the player, and not in between
	var foot := Vector3(absf(FOOT.x) * side, FOOT.y, FOOT.z) + Vector3.LEFT * (0.65 if mine else 0.0)
	var corner := Vector3(foot.x, top.y - 0.35, foot.z)
	for part: Array in [[foot + Vector3.DOWN * 0.3, corner], [corner, corner.lerp(top, 0.25) + Vector3.UP * 0.28], [corner.lerp(top, 0.25) + Vector3.UP * 0.28, top], [top, hook + Vector3.UP * 0.1]]:
		var way: Vector3 = part[1] - part[0]
		var rod := Arena.mesh_box(Vector3(0.05, way.length() + 0.04, 0.05), iron, (part[0] + part[1]) / 2)
		rod.basis = Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().y > -0.999 else Basis()
		add_child(rod)
	bell.position = hook + Vector3.UP * 0.1
	add_child(bell)
	shine = Arena.glow(GOLD, 0.0).duplicate()
	shine.albedo_color = Color("5c4220") # old bronze, until the bell rings
	for k in 5: # wider and wider towards the mouth
		var wide: float = [0.1, 0.17, 0.2, 0.23, 0.3][k]
		bell.add_child(Arena.mesh_box(Vector3(wide, 0.062, wide), shine, Vector3(0, -0.06 - k * 0.058, 0)))
	tongue = Arena.mesh_box(Vector3(0.05, 0.1, 0.05), iron, Vector3(0, -0.36, 0))
	bell.add_child(tongue)
	cord.mesh = Arena.box_mesh(Vector3(0.018, 1, 0.018) if not mine else Vector3(0.011, 1, 0.011)) # right before the eyes a cord looks like a pole
	cord.material_override = Arena.matte(Color("a8925e"))
	add_child(cord)
	handle = Arena.mesh_box(Vector3(0.15, 0.045, 0.045) * (1.0 if not mine else 0.7), Arena.matte(Color("7a4a24")))
	add_child(handle)
	var hung := corner + Vector3(0.0, -0.12, 0.16)
	for b: Array in [[Vector3(0.2, 0.03, 0.2), 0.15], [Vector3(0.2, 0.03, 0.2), -0.15]]:
		add_child(Arena.mesh_box(b[0], iron, hung + Vector3.UP * b[1]))
	for k in 4:
		add_child(Arena.mesh_box(Vector3(0.02, 0.3, 0.02), iron, hung + Vector3(0.085 * (1 if k & 1 else -1), 0, 0.085 * (1 if k & 2 else -1))))
	flame = Arena.mesh_box(Vector3(0.08, 0.13, 0.08), Arena.glow(Color("ff9a3a"), 3.0), hung)
	add_child(flame)
	lantern.position = Vector3(-0.6 * side, DEEP + 0.95, -1.0) # nearer to the player's face than the lamp, or friends stand there in the dark
	lantern.light_color = Color("ff9c48")
	lantern.omni_range = 6.5
	lantern.light_volumetric_fog_energy = 0.45 # a ringing bell made a yellow wall of the mist
	lantern.add_to_group("bare")
	add_child(lantern)

# Where the end of the cord is. A friend's bell hangs over the friend's hand. The player's own bell hangs further off, so the cord hangs straight down, comes to the hand for the pull, and swings
# back: always at the place of the hand, the handle floated in the air over the bell (the user, 2026-12-30).
func hangs(from: Vector3, delta: float) -> Vector3:
	var hand := body.transform * body.cord()
	if not mine:
		return hand
	var rests := from + Vector3.DOWN * CORD
	if pulled_to == Vector3.INF:
		pulled_to = rests
	if body.act == body.PULLS and body.t < 0.66:
		pulls_away = Vector3.ZERO
		pulled_to = pulled_to.lerp(hand, 1 - exp(-delta * 26))
	else:
		pulls_away += ((rests - pulled_to) * 9.8 / CORD - pulls_away * 1.4) * delta
		pulled_to += pulls_away * delta
	return pulled_to

# Loose earth like a hill, which rises as friends shovel. The blocks are so tall that nobody ever sees under the hill.
func heap() -> void:
	var d := Dressing.new({}, 90 + who)
	d.stuff = "worn"
	var outline := edge(mine)
	for x in range(-7, 8):
		for z in range(-7, 5):
			var at := Vector2(x, z) * 0.3
			if Geometry2D.is_point_in_polygon(at, outline):
				var out := minf(Vector2(at.x / 1.25, (at.y - 0.1) / 1.7).length(), 1)
				var high := 0.28 - (FULL + 0.2) * out * out
				d.add(Vector3(0.33, 1.4, 0.33), Vector3(at.x, high - 0.7 + d.some(-0.06, 0.06), at.y), d.paint(["33251a", "2c2016", "3f2d1d", "4a3322"][d.rng.randi() % 4]), Vector3(d.some(-0.15, 0.15), d.some(-0.3, 0.3), d.some(-0.15, 0.15)))
	Arena.batch(mound, d.boxes)
	mound.hide()
	add_child(mound)

# What the headstone says: the name, and one line each for the last climb.
func carve(says: Array) -> void:
	if says == carved:
		return
	carved = says
	Arena.rid_all(lines)
	for i in says.size():
		if says[i] == "":
			continue
		var on := Node3D.new()
		for shade: bool in [true, false]:
			var l := Label3D.new()
			l.text = says[i]
			l.font = Letters.heavy
			l.font_size = 96
			l.outline_size = 0
			var size := 0.25 if i == 0 else 0.135
			l.pixel_size = minf(size / (96 * 0.714), 1.5 / maxf(Letters.heavy.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, 1))
			l.modulate = Color(0.86, 0.9, 0.86) if shade else Color(Sitter.Mate.Settings.tell(look().color)).darkened(0.62) if i == 0 else Color("120f0d")
			l.shaded = false
			l.render_priority = int(not shade)
			l.position = Vector3(0.006, -0.008, 0.143) if shade else Vector3(0, 0, 0.147)
			on.add_child(l)
		on.position.y = HIGH - 0.45 - i * 0.25 - 0.08 * float(i > 0)
		stone.add_child(on)
		lines.append(on)

# --- What happens ---

# The bell rings: once for each stroke of the cord, or wildly.
func rings(hard := 1.0) -> void:
	swinging += (3.6 + randf()) * hard * (1 if swing <= 0 else -1)
	glow = maxf(glow, 0.6 + 0.4 * hard)
	var pitch := (0.86 + 0.1 * (who & 3)) * randf_range(0.995, 1.005)
	lobby.noise("cord_bell", bell.global_position, pitch, -13.0 if lobby.wakes >= 0 else -7.0 if hard <= 0.4 else 0.0)

func step(delta: float) -> void:
	clock += delta
	if opened < 99 or leaves >= 0: # also the grave of a friend who was here before the game built another tower: that grave never fell in, and the host waited beside an empty grave
		opens(delta)
	body.step(delta)
	var strokes_now := 0 if body.act != body.PULLS else 1 if body.t < 0.55 else 2 if body.t > 0.3 else 0
	if strokes_now > strokes and body.t > 0.27:
		rings()
	strokes = strokes_now if body.act == body.PULLS else 0
	swinging += (-swing * 42 - swinging * (0.5 if lobby.wakes >= 0 else 1.3)) * delta
	swing = clampf(swing + swinging * delta, -1.25, 1.25)
	bell.rotation = Vector3(swing * 0.35, 0, swing)
	tongue.position.x = clampf(-swinging * 0.03, -0.1, 0.1)
	glow = move_toward(glow, 0.5 if ready_now else 0.0, delta * 0.8)
	shine.emission_energy_multiplier = glow * (2.4 if not mine else 1.6)
	var from := bell.transform * (tongue.position + Vector3.DOWN * 0.05)
	var to := hangs(from, delta)
	cord.transform = Transform3D(Basis(Quaternion(Vector3.UP, (from - to).normalized())).scaled_local(Vector3(1, from.distance_to(to), 1)), (from + to) / 2)
	handle.position = to
	flame.scale = Vector3.ONE * (1 + 0.12 * sin(clock * 17) * sin(clock * 7.3)) * (1.0 + glow)
	lantern.light_color = Color("ffb270").lerp(GOLD, minf(glow * 2, 1))
	lantern.light_energy = (3.8 + 0.3 * sin(clock * 13 + who) + glow * 2.4) * (1.0 if not mine else 0.35) * clampf(opened - 0.4, 0, 1)
	flame.visible = not is_dark
	if is_dark:
		lantern.light_energy = 0.0
	heaped = move_toward(heaped, earth, delta * (0.9 if earth > heaped else 3.0))
	body.buried = heaped
	mound.visible = heaped > 0.01
	mound.position.y = heaped * (DEEP + FULL)
	if mine: # up to the chin, and the rest is right before the eyes (`covers_eyes` in lobby.gd)
		mound.position.y = minf(mound.position.y, body.eyes().origin.y - 0.66)

# The earth breaks open, and the headstone pushes up out of the ground with a thump. A player who leaves takes the stone along into the earth.
func opens(delta: float) -> void:
	var before := opened
	if leaves >= 0:
		leaves += delta
	else:
		opened += delta
	var out := smoothstep(RISES[0], RISES[1], opened) if leaves < 0 else 1 - smoothstep(0, SHUTS, leaves)
	stone.position.y = STONE.y - (1 - out) * (HIGH + 0.3)
	stone.rotation.z = sin(opened * 31) * 0.05 * float(out > 0 and out < 1)
	if before < RISES[0] and opened >= RISES[0]:
		lobby.noise("stone_rises", stone.global_position)
	if before < RISES[1] and opened >= RISES[1]:
		lobby.thumps(stone.global_position, 1.0)
	body.visible = opened > OPENS * 0.7 and leaves < 0.6
	if out > 0 and out < 1 and randf() < delta * 40:
		lobby.throws_dirt(stone.global_position * Vector3(1, 0, 1) + Vector3.UP * (lobby.global_position.y + DEEP) + stone.global_basis.x * randf_range(-0.8, 0.8), 5, 2.4)
