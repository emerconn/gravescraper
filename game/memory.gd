extends RefCounted
# What the tower remembers. When you leave a floor, `leave` writes down what you did to it: what's broken, the worst of the blood,
# who lay dead there, exactly how, and what they had lost, the limbs you shot off, and the coffins you didn't take. A few
# kilobytes each, for the last floors of this run. The mason builds a floor from it again, anywhere:
#   arena.mason.ask(7, {remembered = true, dark = true, soon = 2.0})
# and arena.come_to(site) puts you on it. Whoever lies there is a zombie like any other body (site.dead), only stiff until then,
# with its eyes out. `stir` gets them up again, with every hole you put in them.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Gore := preload("res://game/gore.gd")
const Enemy := preload("res://game/enemy.gd")
const Bodies := preload("res://game/bodies.gd")
const Wreck := preload("res://game/wreck.gd")
const Shop := preload("res://game/shop.gd")
const MOST := 10 # floors
const DEAD := 14 # who lay there
const LIMBS := 14
const BLOOD := 220 # stains
const KINDS := ["walker", "runner", "spitter", "host", "brute", "summoner", "necromancer"] # who stays. The rest burst, fly away or turn to stone
const DRIED := 0.62 # how dark blood is by then
const OUT := Color("15100c") # their eyes
const NAMES := ["chest", "head", "thigh0", "arm0", "thigh1", "arm1", "hips", "shin0", "hand0", "shin1", "hand1"] # of the pieces, as in enemy.gd

var arena: Node3D
var notes := {} # floor number: its note, packed
var gone := [] # who has lain on this floor and rotted away: [where, how it lay]
var scraps := [] # and torn-off limbs: the same
var turned_down := [] # the coffins that sank when you took another one: [which, where, how it's turned]

func _init(from: Node3D) -> void:
	arena = from

# --- Writing it down ---

func leave() -> void:
	var n: int = arena.wave
	if n < 1 or not is_instance_valid(arena.level) or arena.level.has_meta("noted"):
		return
	arena.level.set_meta("noted", true)
	var here := Vector3.UP * Arena.floor_y(n)
	for e: Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		bury(e)
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		drop(g)
	var whole := Floors.generate(arena.tower_seed, n)
	var area := Floors.area(arena.tower_seed, n)
	var walls: Array = arena.shell.broken() if arena.shell else []
	var site: Node = Arena.Mason.site_of(arena.level)
	var before: Dictionary = site.note if site else {} # you had been here already
	var note := {number = n, way = Floors.picked.get(n, {}), crates = cells(area, whole.keys().filter(func(at: Vector2i) -> bool: return whole[at] == "c" and arena.map.get(at) == ".")),
		wrecks = Wreck.list(arena).duplicate(), panes = PackedByteArray(walls[0]) if walls else PackedByteArray(), walls = walls.slice(1).map(func(all: Array) -> PackedByteArray: return cells(area, all)),
		medkit = arena.get_tree().get_nodes_in_group("pickups").any(func(p: Node3D) -> bool: return arena.level.is_ancestor_of(p) and not p.is_queued_for_deletion()),
		coffins = (site.coffins.filter(is_instance_valid).map(what_stands) if site else []) + turned_down + arena.coffins.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.is_in_group("shops") and arena.level.is_ancestor_of(c)).map(what_stands),
		dead = spread(gone, DEAD), limbs = (before.get("limbs", []) + scraps.map(func(s: Array) -> PackedByteArray: return s[1])).slice(-LIMBS)}
	gone.clear()
	scraps.clear()
	turned_down = []
	var stains := []
	var marks: MultiMesh = arena.splats.multimesh
	for i in mini(arena.splat_count, Arena.SPLATS):
		var at := marks.get_instance_transform(i)
		var wide := at.basis.x.length()
		if wide > 0.05 and absf(at.origin.y - here.y - 1.5) < 4.2:
			stains.append([wide * at.basis.z.length(), at.translated(-here), marks.get_instance_color(i)])
	var old: MultiMeshInstance3D = arena.level.get_node_or_null("stains")
	for i in old.multimesh.instance_count if old else 0:
		var at := old.multimesh.get_instance_transform(i)
		stains.append([at.basis.x.length() * at.basis.z.length(), at, old.multimesh.get_instance_color(i) / DRIED])
	notes.erase(n) # the newest is the last
	while notes.size() >= MOST:
		notes.erase(notes.keys()[0])
	notes[n] = PackedByteArray()
	Gore.later(func() -> PackedByteArray:
		stains.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		note.blood = pack_blood(stains.slice(0, BLOOD))
		return pack(note), func(packed: PackedByteArray) -> void:
			if n in notes:
				notes[n] = packed)

# Everybody who dies ends up here: when they rot away, and those who still lie there when you leave.
func bury(e: Enemy) -> void:
	if e.kind in KINDS and e.parts and e.health <= 0 and not e.pieces[0].has("gone") and is_here(e.parts[0].position):
		gone.append([e.parts[0].position, pack_body(e, Vector3.UP * Arena.floor_y(arena.wave))])
		if gone.size() > 60:
			gone.pop_front()

func drop(g: RigidBody3D) -> void:
	if g.has_meta("of_kind") and is_here(g.position):
		scraps.append([g.position, pack_limb(g, Vector3.UP * Arena.floor_y(arena.wave))])
		if scraps.size() > 60:
			scraps.pop_front()

static func what_stands(c: Shop) -> Array:
	return [c.item, c.position, c.rotation.y]

func is_here(at: Vector3) -> bool:
	return absf(at.y - Arena.floor_y(arena.wave) - 0.5) < 4.0 and arena.is_roof(at)

# So many of them, those who lie by themselves first: a heap in one corner isn't how you remember it.
static func spread(all: Array, most: int) -> Array:
	var chosen := []
	for near: float in [1.6, 0.0]:
		for i in range(all.size() - 1, -1, -1):
			if chosen.size() < most and all[i] not in chosen and chosen.all(func(c: Array) -> bool: return c[0].distance_to(all[i][0]) >= near):
				chosen.append(all[i])
	return chosen.map(func(c: Array) -> PackedByteArray: return c[1])

# --- Small enough to keep, and to send ---

static func pack(note: Dictionary) -> PackedByteArray:
	return var_to_bytes(note).compress(FileAccess.COMPRESSION_DEFLATE)

static func unpack(packed: PackedByteArray) -> Dictionary:
	var note: Variant = bytes_to_var(packed.decompress_dynamic(1 << 18, FileAccess.COMPRESSION_DEFLATE)) if packed else null
	return note if note is Dictionary else {}

# What you left there, or nothing if you never have been, or too long ago.
func note(n: int) -> Dictionary:
	if n in notes and not notes[n]: # another thread is still packing it
		Gore.catch_up()
	return unpack(notes.get(n, PackedByteArray()))

# A bit for each cell of the floor.
static func cells(area: Rect2i, which: Array) -> PackedByteArray:
	var bits := PackedByteArray()
	if which:
		bits.resize((area.get_area() + 7) / 8)
	for at: Vector2i in which:
		if not area.has_point(at):
			continue
		var i := (at.y - area.position.y) * area.size.x + at.x - area.position.x
		bits[i / 8] |= 1 << i % 8
	return bits

static func which(area: Rect2i, bits: PackedByteArray) -> Array:
	var all := []
	for i in mini(bits.size() * 8, area.get_area()):
		if bits[i / 8] >> i % 8 & 1:
			all.append(area.position + Vector2i(i % area.size.x, i / area.size.x))
	return all

static func put_place(to: StreamPeerBuffer, at: Transform3D, scale: float) -> void:
	for n in 3:
		to.put_16(clampi(roundi(at.origin[n] * scale), -32767, 32767))
	var turn := at.basis.orthonormalized().get_rotation_quaternion()
	for f: float in [turn.x, turn.y, turn.z, turn.w]:
		to.put_16(roundi(f * 32767))

static func place(from: StreamPeerBuffer, scale: float) -> Transform3D:
	var at := Vector3(from.get_16(), from.get_16(), from.get_16()) / scale
	return Transform3D(Basis(Quaternion(from.get_16(), from.get_16(), from.get_16(), from.get_16()).normalized()), at)

static func put_bytes(to: StreamPeerBuffer, what: PackedByteArray) -> void:
	to.put_u16(what.size())
	to.put_data(what)

static func bytes(from: StreamPeerBuffer) -> PackedByteArray:
	return from.get_data(from.get_u16())[1]

static func pack_blood(stains: Array) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for s: Array in stains:
		var at: Transform3D = s[1]
		put_place(out, at, 400)
		out.put_u8(clampi(roundi(at.basis.x.length() * 50), 1, 255))
		out.put_u8(clampi(roundi(at.basis.z.length() * 50), 1, 255))
		out.put_32((s[2] as Color).to_rgba32())
	return out.data_array

# A body: who it was, and for each part it still had where that lay and what the shots left of it.
static func pack_body(e: Enemy, here: Vector3) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_u8(KINDS.find(e.kind))
	out.put_u8(e.look)
	out.put_u32(e.tag)
	out.put_32(e.skin.albedo_color.to_rgba32())
	out.put_u8(int(e.crawling))
	var middle: Vector3 = e.pieces[0].mesh.global_position - here
	for n in 3:
		out.put_float(middle[n])
	var left := range(e.pieces.size()).filter(func(i: int) -> bool: return not e.pieces[i].has("gone"))
	out.put_u8(left.size())
	for i: int in left:
		var piece := e.pieces[i]
		out.put_u8(i)
		out.put_8(piece.get("on", -1))
		out.put_u8(i if i < e.own else 0 if piece.dims == e.pieces[0].dims else Enemy.HIPS) # what a half is a half of
		var at: Transform3D = piece.mesh.global_transform
		put_place(out, at.translated(-here - middle), 4000)
		var blocks := PackedByteArray()
		if piece.has("cells") and piece.cells != piece.solid:
			blocks.resize((piece.cells.size() + 7) / 8)
			for k: int in piece.cells.size():
				if piece.cells[k]:
					blocks[k / 8] |= 1 << k % 8
		put_bytes(out, blocks)
		var cuts: Array = piece.get("cuts", [])
		out.put_u8(cuts.size())
		for plane: Plane in cuts:
			for f: float in [plane.x, plane.y, plane.z, plane.d]:
				out.put_float(f)
	return out.data_array

static func pack_limb(g: RigidBody3D, here: Vector3) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	var what: Array = g.get_meta("of_kind")
	out.put_u8(KINDS.find(what[0]))
	out.put_u8(what[1])
	var all := []
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("piece"):
			all.append(m)
	out.put_u8(all.size())
	for m: MeshInstance3D in all:
		out.put_u8(m.get_meta("piece"))
		put_place(out, m.global_transform.translated(-here), 400)
	return out.data_array

# --- Building it again (called by the mason) ---

# Before it's dressed: whatever was broken is broken.
func break_again(site: Node, inside: Node3D) -> void:
	var note: Dictionary = site.note
	var area := Floors.area(site.tower, site.number)
	if inside and note.walls.size() == 4:
		inside.as_left([Array(note.panes)] + note.walls.map(func(bits: PackedByteArray) -> Array: return which(area, bits)))
	if not note.wrecks:
		return
	var was := [arena.level, arena.map, arena.grid, arena.wave, arena.area, arena.quiet, arena.bits.waiting.size()]
	arena.level = site.root # it only knows the floor you're on
	arena.map = site.map
	arena.grid = AStarGrid2D.new()
	arena.grid.region = area
	arena.grid.update()
	arena.wave = site.number
	arena.area = area
	arena.quiet = true
	Wreck.again(arena, note.wrecks)
	arena.level = was[0]
	arena.map = was[1]
	arena.grid = was[2]
	arena.wave = was[3]
	arena.area = was[4]
	arena.quiet = was[5]
	arena.bits.waiting.resize(was[6]) # its dust settled long ago

# What lies about where a crate or a piece of the ceiling came down. from: the boxes it was made of.
static func rubble(from: Array, middle: Vector3, many: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(middle)
	var all := []
	var big := from.filter(func(b: Array) -> bool: return not (b[2] is StandardMaterial3D and b[2].emission_enabled and b[2].emission != Color.BLACK))
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[1].x * a[1].y * a[1].z > b[1].x * b[1].y * b[1].z)
	for k in mini(many, big.size() * 2):
		var b: Array = big[k % big.size()]
		var size: Vector3 = (b[1] * rng.randf_range(0.4, 0.75)).clamp(Vector3.ONE * 0.04, Vector3(rng.randf_range(0.25, 0.95), rng.randf_range(0.08, 0.2), rng.randf_range(0.25, 0.95)))
		var thin := size.min_axis_index()
		var flat := Basis.IDENTITY if thin == 1 else Basis(Vector3.BACK, PI / 2) if thin == 0 else Basis(Vector3.RIGHT, PI / 2)
		all.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) * flat, middle + Vector3(rng.randf_range(-0.95, 0.95), size[thin] / 2 + 0.01 + k * 0.004, rng.randf_range(-0.95, 0.95))), size, b[2]])
	return all

# And once it is: the blood, the dead and what's left of them, and the coffins.
func haunt(site: Node) -> void:
	var note: Dictionary = site.note
	var blood := StreamPeerBuffer.new()
	blood.data_array = note.blood
	var many := blood.get_size() / 20
	if many:
		var stains := MultiMeshInstance3D.new()
		stains.name = "stains"
		stains.multimesh = MultiMesh.new()
		stains.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		stains.multimesh.use_colors = true
		stains.multimesh.mesh = arena.splats.multimesh.mesh
		stains.multimesh.instance_count = many
		stains.material_override = arena.splats.material_override
		stains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in many:
			if site.tired(): await site.go
			var at := place(blood, 400)
			var wide := blood.get_u8() / 50.0
			var deep := blood.get_u8() / 50.0
			var color := Color.hex(blood.get_u32())
			stains.multimesh.set_instance_transform(i, at.scaled_local(Vector3(wide, 1, deep)))
			stains.multimesh.set_instance_color(i, Color(color.r * DRIED, color.g * DRIED * 0.9, color.b * DRIED * 0.9, color.a))
		site.root.add_child(stains)
	for limb: PackedByteArray in note.limbs:
		if site.tired(): await site.go
		lay_limb(site, limb)
	for coffin: Array in note.coffins:
		if site.tired(): await site.go
		var it := Shop.new()
		it.arena = arena
		it.kind = "coffin"
		it.item = coffin[0]
		it.position = coffin[1]
		it.rotation.y = coffin[2]
		it.waits = true
		site.coffins.append(it)
		site.root.add_child(it)
	for body: PackedByteArray in note.dead:
		while not site.solid or not site.rests: # they lie in the world, and not on the floor
			await site.go
		if site.tired(): await site.go
		site.dead.append(lay_body(body, Vector3.UP * site.root.position.y))
		if site.come_back:
			wake_one(site.dead[-1])
	if site.tired(): await site.go
	if site.how.has("dark"):
		light_up(site, note.dead.size())

# They hear you. In the dark their eyes come on, one pair after another, the furthest first, and then each gets up as it lies there.
# after: seconds until the first. Only whoever's machine leads should call this with friends: it tells the others.
func stir(site: Node, after := 2.5) -> void:
	var all: Array = site.dead.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.can_rise())
	all.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(arena.player.position) > b.position.distance_squared_to(arena.player.position))
	for i in all.size():
		var e: Enemy = all[i]
		var when := e.create_tween()
		when.tween_callback(func() -> void:
			if e.can_rise():
				e.usual_eyes()
				arena.play("twitch", e.position, e.throat)).set_delay(after + i * randf_range(0.5, 0.9))
		when.tween_callback(func() -> void:
			if e.can_rise():
				arena.play("groan", e.position + Vector3.UP * 0.4, e.throat * 0.86)
				e.rise_again()).set_delay(randf_range(0.9, 1.7))

# Without power everything that ran on it is out, and the candles have burnt down. What only glowed a little still does, less.
static func put_out(boxes: Array) -> void:
	for b: Array in boxes:
		var m: Material = b[2]
		if m is StandardMaterial3D and m.emission_enabled and m.emission != Color.BLACK and m.emission_energy_multiplier > 0.5:
			b[2] = Arena.matte(m.albedo_color.darkened(0.8)) if m.emission_energy_multiplier > 1.5 else Arena.glow(m.albedo_color.darkened(0.62), 0.22)

# What light there is: one lamp that won't die, over the dead, a glow by the stairs, the city through the windows you broke, and flies.
func light_up(site: Node, many: int) -> void:
	var here: Vector3 = Vector3.UP * site.root.position.y
	var dead: Array = site.dead.map(func(e: Enemy) -> Vector3: return e.parts[0].position - here)
	var worst: Vector3 = dead.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at / many, Vector3.ZERO) if dead else Arena.stairs_of(site.number).cells.get_center().x * Arena.CELL * Vector3.RIGHT
	dead.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(worst) < b.distance_squared_to(worst))
	if dead: # among them, and not between two heaps
		worst = dead[0]
	var inside: Node3D = site.root.get_node_or_null("shell")
	var spots: Array = site.lamps.duplicate() if not inside else inside.lamps.filter(func(l: Dictionary) -> bool: return l.cell in inside.covered).map(func(l: Dictionary) -> Vector3: return l.light.position)
	if spots:
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(worst) < b.distance_squared_to(worst))
		var lamp := LastLamp.new()
		lamp.arena = arena
		lamp.position = spots[0]
		lamp.light_color = Color(Floors.theme(site.tower, site.number).lamp)
		lamp.omni_range = Arena.LAMP_REACH * 0.8
		lamp.light_specular = 0.35
		lamp.bulb = bulb_of(site.root, spots[0], lamp.light_color)
		site.root.add_child(lamp)
		var steps: Vector2 = Arena.stairwell(site.number).get_center()
		var way_up := Vector3(steps.x, 2.5, steps.y)
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(way_up) < b.distance_squared_to(way_up))
		if spots[0] != lamp.position: # and one by the stairs that only glows, so you know where they are
			var ember := OmniLight3D.new()
			ember.position = spots[0]
			ember.light_color = Color("ff5a30")
			ember.light_energy = 1.2
			ember.light_specular = 0.2
			ember.omni_range = 9.0
			site.root.add_child(ember)
			bulb_of(site.root, spots[0], ember.light_color).call(true)
	if inside:
		var open: Array = inside.panes.filter(func(p: Dictionary) -> bool: return p.broken)
		open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(worst) < b.at.distance_squared_to(worst))
		for p: Dictionary in open.slice(0, 5):
			var night := OmniLight3D.new()
			night.position = p.at - p.out * 0.9 + Vector3.DOWN * 0.3
			night.light_color = Color("7fa8d8")
			night.light_energy = 1.3
			night.omni_range = 7.0
			night.light_specular = 0.15 # or every stain under it is a white square
			site.root.add_child(night)
	if dead:
		var flies := Flies.new()
		flies.arena = arena
		for at: Vector3 in dead.slice(0, 5):
			flies.over.append(at)
		site.root.add_child(flies)

# What glows when the lamp whose light comes from here is on: called with whether it is.
static func bulb_of(root: Node3D, from: Vector3, color: Color) -> Callable:
	var inside: Node3D = root.get_node_or_null("shell")
	if inside:
		for l: Dictionary in inside.lamps:
			if l.light.position.is_equal_approx(from):
				return func(on: bool) -> void:
					l.on.visible = on
					l.off.visible = not on
	var glass: MeshInstance3D = null
	for m in root.get_children():
		if m is MeshInstance3D and m.mesh is BoxMesh and m.mesh.size in [Vector3(0.4, 0.5, 0.4), Vector3(0.24, 0.36, 0.24)] and m.position.distance_to(from) < 1.8 and (not glass or m.position.distance_to(from) < glass.position.distance_to(from)):
			glass = m
	var out: Material = glass.material_override if glass else null
	return func(on: bool) -> void:
		if is_instance_valid(glass):
			glass.material_override = Arena.glow(color, 2.6) if on else out

# Mostly it's out. Then it catches a few times, and for a moment you see them all.
class LastLamp extends OmniLight3D:
	const FULL := 3.2
	var arena: Node3D
	var bulb: Callable
	var t := 0.4
	var burns := false
	var was := false
	var tries := 0 # that are left before it holds or gives up

	func _ready() -> void:
		light_energy = 0

	func _process(delta: float) -> void:
		t -= delta
		if t <= 0:
			if tries > 0:
				tries -= 1
				burns = not burns
				t = randf_range(0.03, 0.13)
				if tries == 0:
					burns = randf() < 0.75
					t = randf_range(0.7, 2.6) if burns else randf_range(1.0, 3.0)
			elif burns:
				tries = randi_range(2, 5)
			else:
				tries = randi_range(3, 9)
				if arena.player.position.distance_to(global_position) < 18:
					arena.play("mains", global_position, randf_range(1.2, 1.5), -9)
			if tries == 0 and not burns:
				t = randf_range(1.2, 4.5)
		light_energy = lerpf(light_energy, FULL if burns else 0.0, 1 - exp(-delta * (45 if burns else 22)))
		if burns != was:
			was = burns
			bulb.call(burns)

class Flies extends MultiMeshInstance3D:
	const EACH := 9
	var arena: Node3D
	var over: Array[Vector3] = []
	var clock := randf() * 99

	func _ready() -> void:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = Arena.box_mesh(Vector3.ONE * 0.022)
		multimesh.instance_count = over.size() * EACH
		material_override = Arena.matte(Color("0a0a0c"))
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
		_process(0)

	func _process(delta: float) -> void:
		visible = arena.player.global_position.distance_to(global_position + over[0]) < 24
		if not visible:
			return
		clock += delta
		for i in multimesh.instance_count:
			var c := clock * (1.6 + i % 5 * 0.45) + i * 2.4
			var off := Vector3(sin(c * 2.1) + sin(c * 5.3) * 0.35, sin(c * 3.7) * 0.5 + 0.75, cos(c * 1.7) + cos(c * 6.1) * 0.35) * (0.28 + i % 4 * 0.07)
			multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, c), over[i / EACH] + off))

func lay_limb(site: Node, limb: PackedByteArray) -> void:
	var from := StreamPeerBuffer.new()
	from.data_array = limb
	var kind: String = KINDS[from.get_u8()]
	var look := from.get_u8()
	for i in from.get_u8():
		var part := MeshInstance3D.new()
		part.mesh = Bodies.model(kind, look, NAMES[from.get_u8()]).mesh
		part.material_override = Arena.coat
		part.transform = place(from, 400).scaled_local(Vector3.ONE * (Enemy.BRUTE.size if kind == "brute" else 1.0))
		site.root.add_child(part)

# Somebody who died here, as they lay.
func lay_body(body: PackedByteArray, here: Vector3) -> Enemy:
	var from := StreamPeerBuffer.new()
	from.data_array = body
	var e: Enemy = arena.make_enemy(KINDS[from.get_u8()])
	e.look = from.get_u8()
	e.tag = from.get_u32()
	var color := Color.hex(from.get_u32())
	e.crawling = from.get_u8() == 1
	var middle := here + Vector3(from.get_float(), from.get_float(), from.get_float())
	e.position = middle
	arena.game.add_child(e)
	for group in e.get_groups():
		e.remove_from_group(group)
	e.position = middle + Vector3.DOWN * 0.9 * e.size
	e.ground = here.y
	e.rising = 0.0
	e.health = 0
	e.told = 0
	e.keeps = true
	if e.brood:
		e.brood.queue_free()
		e.brood = null
	e.skin.albedo_color = color
	var there := {}
	for k in from.get_u8():
		var i := from.get_u8()
		var on := from.get_8()
		var half_of := from.get_u8()
		var at := place(from, 4000).translated(middle)
		var blocks := bytes(from)
		var cuts := []
		for c in from.get_u8():
			cuts.append(Plane(from.get_float(), from.get_float(), from.get_float(), from.get_float()))
		if i >= e.own: # it had been cut in two
			i = e.pieces.size()
			var whole := e.pieces[half_of]
			var half := whole.duplicate()
			for key: String in ["cells", "cuts", "left", "box", "part", "link"]:
				half.erase(key)
			var joint := Node3D.new()
			e.body.add_child(joint)
			var m := MeshInstance3D.new()
			m.mesh = whole.mesh.mesh
			m.material_override = e.skin
			m.position = whole.mesh.position
			joint.add_child(m)
			half.merge({mesh = m, node = joint, home = e.body}, true)
			e.pieces.append(half)
		there[i] = at
		var piece := e.pieces[i]
		if on >= 0:
			piece.on = on
		else:
			piece.erase("on")
		if blocks or cuts:
			Gore.split(piece)
			if blocks:
				for b: int in piece.cells.size():
					piece.cells[b] = blocks[b / 8] >> b % 8 & 1
			piece.cuts = cuts
			Gore.measure(piece)
			e.redraw(i)
			for extra in piece.mesh.get_children(): # what it wore there
				if extra is MeshInstance3D and not piece.cells[Gore.index(piece.dims, Gore.cell_at(piece, extra.position))]:
					extra.hide()
	for i in e.pieces.size():
		if i not in there:
			e.vanish(e.pieces[i])
	for i: int in [Enemy.HIPS] + range(e.pieces.size()): # what others hang from comes first
		if i in there:
			e.pieces[i].node.global_transform = there[i].scaled_local(Vector3.ONE * e.size) * e.pieces[i].mesh.transform.affine_inverse()
	e.torn = false
	e.told_gone = 0
	for eye in e.eyes:
		eye.material_override = Arena.matte(OUT)
	e.limp(false)
	for b in e.parts: # stiff
		b.freeze = true
	shades(e, false) # nobody sees them from up there, and with shadows each of them would be drawn twice
	e.set_physics_process(false)
	return e

# You're on that floor now, so what you do to them happens: they can be shot, thrown and raised like any other body.
func wake(site: Node) -> void:
	for e: Variant in site.dead:
		if is_instance_valid(e) and e.parts and not e.is_in_group("bodies"):
			wake_one(e)

func wake_one(e: Enemy) -> void:
	for piece in e.pieces:
		if piece.has("on") and piece.has("part") and e.pieces[piece.on].has("part"):
			piece.link = e.join(piece.part, e.pieces[piece.on].part, piece.pivot, piece.bend)
	for b in e.parts:
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.freeze = false
		b.sleeping = true
	shades(e, true)
	e.add_to_group("bodies")
	e.set_physics_process(true)

static func shades(e: Enemy, on: bool) -> void:
	for piece in e.pieces:
		piece.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
