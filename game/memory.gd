extends RefCounted
# What the tower remembers. When the player leaves a floor, `leave` writes down what the player did to the floor: what's broken, the worst of the blood,
# which dead lay there, exactly how, and what the dead had lost, the limbs the player shot off, and the coffins the player didn't take. A few
# kilobytes each, for the last floors of this run. The mason builds a floor from the note again, anywhere:
#   arena.mason.ask(7, {remembered = true, dark = true, soon = 2.0})
# and arena.come_to(site) puts the player on the floor. The dead there are zombies like any other body (site.dead), only stiff until then,
# with the eyes out. `stir` starts the fight with the dead (vigil.gd): the dead get up again, with every hole the player shot.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Gore := preload("res://game/gore.gd")
const Enemy := preload("res://game/enemy.gd")
const Bodies := preload("res://game/bodies.gd")
const Wreck := preload("res://game/wreck.gd")
const Shop := preload("res://game/shop.gd")
const Vigil := preload("res://game/vigil.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Wounds := preload("res://game/wounds.gd")
const MOST := 40 # floors. The player runs back down through all 40
const DEAD := 14 # who lay there
const LIMBS := 14
const BLOOD := 220 # stains
const KINDS := Enemy.PEOPLE + ["brute"] # who stays. The rest burst, fly away or turn to stone
const LEFT := KINDS + ["floater", "gargoyle_raw", "boss", "hurler", "tailor"] # kinds whose limbs stay. A gargoyle can only lose limbs once the stone is off
const STONE := 11 # the gravestone on the ram's arm
const FLOORS := 0.2 # how see-through a stain is that belongs to the floor (pools.gd)
const DRIED := 0.62 # how dark blood is by then
const OUT := Color("15100c") # the eyes of the dead
const NAMES := ["chest", "head", "thigh0", "arm0", "thigh1", "arm1", "hips", "shin0", "hand0", "shin1", "hand1", "arm0", "arm1", "hand0", "hand1"] # of the pieces, as in enemy.gd and hurler.gd

var arena: Node3D
var notes := {} # floor number: the floor's note, packed
var gone := [] # the dead that lay on this floor and rotted away: [where, how the body lay]
var scraps := [] # and torn-off limbs: the same
var turned_down := [] # the coffins that sank when the player took another coffin: [which, where, how the coffin is turned]

func _init(from: Node3D) -> void:
	arena = from

# --- Writing the floor down ---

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
		holes = arena.holes.about(), burnt = pack({all = arena.blaze.about(true)}), wrecks = Wreck.list(arena).duplicate(), rails = arena.crane.torn() if arena.crane else [], panes = PackedByteArray(walls[0]) if walls else PackedByteArray(), walls = walls.slice(1).map(func(all: Array) -> PackedByteArray: return cells(area, all)),
		medkit = arena.get_tree().get_nodes_in_group("pickups").any(func(p: Node3D) -> bool: return arena.level.is_ancestor_of(p) and not p.is_queued_for_deletion()),
		coffins = (site.coffins.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.gaping).map(what_stands) if site else []) + turned_down + arena.yard.coffins.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.is_in_group("shops") and arena.level.is_ancestor_of(c)).map(what_stands),
		dead = spread(gone, DEAD), limbs = (before.get("limbs", []) + scraps.map(func(s: Array) -> PackedByteArray: return s[1])).slice(-LIMBS)}.duplicate(true) # another thread reads the note
	gone.clear()
	scraps.clear()
	turned_down = []
	var stains := []
	var marks: MultiMesh = arena.stains.splats.multimesh
	for i in mini(arena.stains.splat_count, Arena.Stains.SPLATS):
		var at := marks.get_instance_transform(i)
		var wide := at.basis.x.length()
		if wide > 0.05 and absf(at.origin.y - here.y - 1.5) < 4.2 and (arena.stains.cells[i] != Vector2i.MAX or stays(at.origin, -at.basis.y.normalized() * 0.2)):
			stains.append([wide * at.basis.z.length(), at.translated(-here), marks.get_instance_color(i)])
	for s: Array in arena.pools.fell: # what the floor soaked up. See-through, so `haunt` knows the floor's blood from a stain
		stains.append([s[1] * s[1] * s[2], Transform3D(Basis(Vector3.UP, s[3] * TAU) * Basis.from_scale(Vector3(s[1], 1, s[1] * s[2])), Vector3(s[0].x, 0, s[0].y)), Color(s[4], 0, 0, FLOORS)])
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

# Every dead zombie ends up here: when the body rots away, and the bodies that still lie there when the player leaves.
func bury(e: Enemy) -> void:
	if e.kind in KINDS and e.parts and e.health <= 0 and not e.pieces[0].has("gone") and is_here(e.parts[0].position):
		gone.append([e.parts[0].position, pack_body(e, Vector3.UP * Arena.floor_y(arena.wave))])
		if gone.size() > 60:
			gone.pop_front()

func drop(g: RigidBody3D) -> void:
	if g.has_meta("of_kind") and kind_of(g) in LEFT and is_here(g.position) and stays(g.position, Vector3.DOWN * 0.6):
		scraps.append([g.position, pack_limb(g, Vector3.UP * Arena.floor_y(arena.wave))])
		if scraps.size() > 60:
			scraps.pop_front()

# Whether what holds a stain or a limb is still there on the day the player comes back: floor and walls do, but no stand, no door and no step. way: where the hold is, and how far.
func stays(at: Vector3, way: Vector3) -> bool:
	var hit: Dictionary = arena.ray(at - way * 0.3, at + way, Arena.WORLD | Arena.ROOF | Arena.GRATE)
	return not hit.is_empty() and hit.collider.get_parent() in [arena.level, arena.shell, arena.level.get_node_or_null("patches")] and not hit.collider.has_meta("steps")

static func kind_of(g: RigidBody3D) -> String:
	var kind: String = g.get_meta("of_kind")[0]
	return kind if kind != "gargoyle" else "gargoyle_raw"

static func what_stands(c: Shop) -> Array:
	return [c.item, c.position, c.rotation.y]

func is_here(at: Vector3) -> bool:
	return absf(at.y - Arena.floor_y(arena.wave) - 0.5) < 4.0 and arena.is_roof(at)

# So many of the dead, bodies that lie alone first: the player doesn't remember a floor as a heap in one corner.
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
	if n in notes and not notes[n]: # another thread is still packing the note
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

# A body: which kind, and for each part the body still had where the part lay and what the shots left of the part.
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
	var left := range(e.pieces.size()).filter(func(i: int) -> bool: return not e.pieces[i].has("gone") and not e.pieces[i].has("gear"))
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
	out.put_u8(LEFT.find(kind_of(g)))
	out.put_u8(g.get_meta("of_kind")[1])
	var all := []
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("piece"):
			all.append(m)
	out.put_u8(all.size())
	for m: MeshInstance3D in all:
		out.put_u8(m.get_meta("piece"))
		put_place(out, m.global_transform.translated(-here), 400)
	return out.data_array

# --- Building the floor again (called by the mason) ---

# Before the floor is dressed: whatever was broken is broken.
func break_again(site: Node, inside: Node3D) -> void:
	var note: Dictionary = site.note
	var area := Floors.area(site.tower, site.number)
	if inside and note.walls.size() == 6:
		inside.as_left([Array(note.panes)] + note.walls.map(func(bits: PackedByteArray) -> Array: return which(area, bits)))
	if not note.wrecks:
		return
	var was := [arena.level, arena.map, arena.grid, arena.wave, arena.area, arena.quiet, arena.bits.waiting.size()]
	arena.level = site.root # the arena only knows the floor the player is on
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
	arena.bits.waiting.resize(was[6]) # the dust settled long ago

# What lies about where a crate or a piece of the ceiling came down. from: the boxes the crate or ceiling was made of.
static func rubble(from: Array, middle: Vector3, many: int) -> Array:
	var rng := Arena.seeded(hash(middle))
	var all := []
	var big := from.filter(func(b: Array) -> bool: return not (b[2] is Arena.Paint and b[2].emission != Color.BLACK))
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[1].x * a[1].y * a[1].z > b[1].x * b[1].y * b[1].z)
	for k in mini(many, big.size() * 2):
		var b: Array = big[k % big.size()]
		var size: Vector3 = (b[1] * rng.randf_range(0.4, 0.75)).clamp(Vector3.ONE * 0.04, Vector3(rng.randf_range(0.25, 0.95), rng.randf_range(0.08, 0.2), rng.randf_range(0.25, 0.95)))
		var thin := size.min_axis_index()
		var flat := Basis.IDENTITY if thin == 1 else Basis(Vector3.BACK, PI / 2) if thin == 0 else Basis(Vector3.RIGHT, PI / 2)
		all.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) * flat, middle + Vector3(rng.randf_range(-0.95, 0.95), size[thin] / 2 + 0.01 + k * 0.004, rng.randf_range(-0.95, 0.95))), size, b[2]])
	return all

# The hole over the stairs is open again on a floor above the player, and what lay on the closed lid would hang in the air there (the user, 2026-12-31: "nothing should ever be above the stairs").
static func over_hole(number: int, how: Dictionary, at: Vector3, beside := 0.5) -> bool:
	return number > 1 and how.has("open") and Arena.stairwell(number - 1).grow(beside).has_point(Vector2(at.x, at.z))

# And once the floor is dressed: the blood, the dead and what's left of the dead, and the coffins.
func haunt(site: Node) -> void:
	var note: Dictionary = site.note
	var blood := StreamPeerBuffer.new()
	blood.data_array = note.blood
	var many := blood.get_size() / 20
	var stuck := []
	for i in many:
		var at := place(blood, 400)
		var wide := blood.get_u8() / 50.0
		var deep := blood.get_u8() / 50.0
		var color := Color.hex(blood.get_u32())
		if over_hole(site.number, site.how, at.origin, 0.0):
			continue
		if color.a < 0.4: # on the floor
			site.blood.append([Vector2(at.origin.x, at.origin.z), wide, deep / maxf(wide, 0.02), fposmod(at.basis.get_euler().y / TAU, 1.0), color.r])
		else:
			stuck.append([at, wide, deep, color])
	arena.pools.recalls(site)
	many = stuck.size()
	if many:
		var stains := MultiMeshInstance3D.new()
		stains.name = "stains"
		stains.multimesh = Arena.many_of(arena.stains.splats.multimesh.mesh, many, "colors custom")
		stains.material_override = arena.stains.splats.material_override
		stains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in many:
			if site.tired(): await site.go
			var at: Transform3D = stuck[i][0]
			var color: Color = stuck[i][3]
			stains.multimesh.set_instance_transform(i, at.scaled_local(Vector3(stuck[i][1], 1, stuck[i][2])))
			for deep: float in [0.3, 0.1]: # on a wall or a crate
				var cell: Vector2i = arena.clings.cell_near(at * (Vector3.DOWN * deep))
				if (site.map.get(cell) in ["#", "c"] or cell in site.root.get_meta("frames", {})) and at.origin.y > 0.1:
					stains.multimesh.set_instance_custom_data(i, arena.stains.on_cell(cell, at.basis.y))
			stains.multimesh.set_instance_color(i, Color(color.r * DRIED, color.g * DRIED * 0.9, color.b * DRIED * 0.9, color.a))
		site.root.add_child(stains)
	for limb: PackedByteArray in note.limbs:
		if site.tired(): await site.go
		if not over_hole(site.number, site.how, Vector3(limb.decode_s16(4), 0, limb.decode_s16(8)) / 400.0): # where pack_limb puts the first piece
			lay_limb(site, limb)
	for coffin: Array in note.coffins:
		if over_hole(site.number, site.how, coffin[1]):
			continue
		if site.tired(): await site.go
		var shop_coffin := Shop.new()
		shop_coffin.arena = arena
		shop_coffin.kind = "coffin"
		shop_coffin.item = coffin[0]
		shop_coffin.position = coffin[1]
		shop_coffin.rotation.y = coffin[2]
		shop_coffin.waits = true
		site.coffins.append(shop_coffin)
		site.root.add_child(shop_coffin)
		if site.come_back:
			arena.in_the_way(shop_coffin.position)
	for body: PackedByteArray in note.dead:
		if over_hole(site.number, site.how, Vector3(body.decode_float(11), 0, body.decode_float(19))): # where pack_body puts the middle
			continue
		while not site.solid or not site.rests: # the dead lie in the world, and not on the floor
			await site.go
		if site.tired(): await site.go
		site.dead.append(lay_body(body, Vector3.UP * site.root.position.y))
		if site.come_back:
			wake_one(site.dead[-1])
	if site.tired(): await site.go
	if site.how.has("dark"):
		light_up(site)
		if site.tired(): await site.go
		box_up(site)

# One body isn't where the player left the body any more: the body is in a coffin the player turned down, and blood leads there.
func box_up(site: Node) -> void:
	var could: Array = site.dead.filter(func(e: Variant) -> bool: return lies(e) and e.kind in ["walker", "runner", "spitter"] and not e.crawling and e.pieces.size() == e.own and [0, 1, 2, 4, Enemy.HIPS, 7, 9].all(func(i: int) -> bool: return not e.pieces[i].has("gone")))
	if not could or not site.coffins or site.dead.size() < 3: # or the player would notice too much that a body is missing
		return
	var c: Shop = site.coffins[site.coffins.size() / 2]
	var there: Vector3 = c.position + c.basis.z * 0.55
	could.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(there) < b.position.distance_squared_to(there))
	var e: Enemy = could[0]
	site.boxed = e
	site.box = c
	e.hide()
	for b in e.parts:
		b.collision_layer = 0
	var from: Vector3 = e.parts[0].position - Vector3.UP * site.root.position.y
	var way := (there - from) * Vector3(1, 0, 1)
	var many := int(way.length() / 0.42)
	var spots := range(many).map(func(k: int) -> Vector3: return Vector3(from.x, 0, from.z) + way * (k + 0.5) / many + way.normalized().cross(Vector3.UP) * (sin(k * 0.9) * 0.16)).filter(func(p: Vector3) -> bool: return site.map.get(arena.cell_of(p), " ") in ".S")
	if not spots:
		return
	var trail := MultiMeshInstance3D.new()
	trail.multimesh = Arena.many_of(arena.stains.splats.multimesh.mesh, spots.size() * 2, "colors")
	trail.material_override = arena.stains.splats.material_override
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in spots.size() * 2: # two streaks side by side, where the body's heels went
		var side := way.normalized().cross(Vector3.UP) * (0.13 * (i % 2 * 2 - 1))
		trail.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z) + randfn(0, 0.12)) * Basis.from_scale(Vector3(randf_range(0.16, 0.34), 1, randf_range(0.5, 0.85))), spots[i / 2] + side + Vector3.UP * randf_range(0.014, 0.03)))
		trail.multimesh.set_instance_color(i, Color("6e0606").darkened(randf_range(0.1, 0.5)))
	site.root.add_child(trail)

# The dead hear the player. From now on this floor is over when all the dead are down again, and not before (vigil.gd). after: seconds of nothing
# before the first pair of eyes. `stir` may be called at any time after arena.come_to(site). With friends only the leading player should call `stir`.
func stir(site: Node, after := 2.5, fell := false) -> void:
	var fight := Vigil.new(arena, site, after, fell)
	fight.boxed = site.boxed
	fight.coffin = site.box
	arena.to_spawn = 0 # zombies still to come on the floor the player fell from
	arena.waking = 0
	arena.boss_due = false
	arena.vigil = fight
	site.root.add_child(fight)

# Without power everything that ran on power is out, and the candles have burnt down. What only glowed a little still does, less.
static func put_out(boxes: Array) -> void:
	for b: Array in boxes:
		var m: Material = b[2]
		if m is Arena.Paint and m.emission != Color.BLACK and m.emission_energy_multiplier > 0.5:
			b[2] = Arena.matte(m.albedo_color.darkened(0.8)) if m.emission_energy_multiplier > 1.5 else Arena.glow(m.albedo_color.darkened(0.62), 0.22)

# The player may be there already while the building goes on, and shoot at the dead.
static func lies(e: Variant) -> bool:
	return is_instance_valid(e) and not e.parts.is_empty()

# What light there is: one lamp that won't die, over the dead, a glow by the stairs, the city through the windows you broke, and flies.
func light_up(site: Node) -> void:
	var here: Vector3 = Vector3.UP * site.root.position.y
	var dead: Array = site.dead.filter(lies).map(func(e: Enemy) -> Vector3: return e.parts[0].position - here)
	var worst: Vector3 = dead.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at / dead.size(), Vector3.ZERO) if dead else Arena.stairs_of(site.number).cells.get_center().x * Arena.CELL * Vector3.RIGHT
	dead.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(worst) < b.distance_squared_to(worst))
	if dead: # among the dead, and not between two heaps
		worst = dead[0]
	var inside: Node3D = site.root.get_node_or_null("shell")
	var spots: Array = site.lamps.duplicate() if not inside else inside.lamps.filter(func(l: Dictionary) -> bool: return l.cell in inside.covered).map(func(l: Dictionary) -> Vector3: return l.light.position)
	for cell: Vector2i in unpack(site.note.get("holes", PackedByteArray())).get("fell", []): # and a lamp whose wall fell is gone
		var fell: Vector3 = arena.cell_center(cell.x, cell.y)
		spots = spots.filter(func(at: Vector3) -> bool: return Vector2(at.x - fell.x, at.z - fell.z).length() > 1.75)
	if spots:
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(worst) < b.distance_squared_to(worst))
		var lamp := LastLamp.new()
		lamp.arena = arena
		lamp.position = spots[0]
		lamp.light_color = Color(Floors.theme(site.tower, site.number).lamp)
		lamp.omni_range = Arena.Builder.LAMP_REACH * (0.8 if inside else 1.35)
		lamp.full = 3.2 if inside else 6.5 # out there the lamp is all the light there is
		lamp.light_specular = 0.35
		lamp.inside = inside
		var glows := bulb_of(site.root, spots[0], lamp.light_color)
		lamp.bulb = glows[0]
		lamp.glass = glows[1]
		lamp.cell = glows[2]
		lamp.hangs = glows[3]
		site.root.add_child(lamp)
		var steps: Vector2 = Arena.stairwell(site.number).get_center()
		var way_up := Vector3(steps.x, 2.5, steps.y)
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(way_up) < b.distance_squared_to(way_up))
		if spots[0] != lamp.position: # and a lamp by the stairs that only glows, so the player knows where the stairs are
			var ember := Ember.new()
			ember.position = spots[0]
			ember.light_color = Color("ff5a30")
			ember.light_energy = 1.2
			ember.light_specular = 0.2
			ember.omni_range = 9.0
			site.root.add_child(ember)
			var end := bulb_of(site.root, spots[0], ember.light_color)
			ember.bulb = end[0]
			ember.hangs = end[3]
			ember.bulb.call(true)
	if inside:
		var open: Array = inside.panes.filter(func(p: Dictionary) -> bool: return p.broken)
		open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(worst) < b.at.distance_squared_to(worst))
		for p: Dictionary in open.slice(0, 5):
			var night := Arena.lamp_of(Color("7fa8d8"), 7.0, 1.3, p.at - p.out * 0.9 + Vector3.DOWN * 0.3)
			night.light_specular = 0.15 # or every stain under the light is a white square
			site.root.add_child(night)
	if dead:
		var flies := Flies.new()
		flies.arena = arena
		for at: Vector3 in dead.slice(0, 5):
			flies.over.append(at)
		site.root.add_child(flies)

# The lamp whose light comes from here: [what makes the lamp glow, called with whether the lamp does, where the lamp is, in which cell, and whether the lamp still hangs there].
static func bulb_of(root: Node3D, from: Vector3, color: Color) -> Array:
	var inside: Node3D = root.get_node_or_null("shell")
	if inside:
		for l: Dictionary in inside.lamps:
			if l.light.position.is_equal_approx(from):
				return [func(on: bool) -> void:
					l.on.visible = on
					l.off.visible = not on and l.cell in inside.covered, l.on.position, l.cell, func() -> bool: return l.cell in inside.covered]
	var glass: MeshInstance3D = null
	for m in root.get_children():
		if m is MeshInstance3D and m.mesh is BoxMesh and m.mesh.size in [Vector3(0.4, 0.5, 0.4), Vector3(0.24, 0.36, 0.24)] and m.position.distance_to(from) < 1.8 and (not glass or m.position.distance_to(from) < glass.position.distance_to(from)):
			glass = m
	var out: Material = glass.material_override if glass else null
	var hung := [glass] # in a list, because a function that keeps a lamp complains each time once the lamp has fallen with the wall
	return [func(on: bool) -> void:
		if is_instance_valid(hung[0]):
			hung[0].material_override = Arena.glow(color, 2.6) if on else out, glass.position if glass else from, Vector2i.ZERO,
		func() -> bool: return not out or is_instance_valid(hung[0]) and not hung[0].is_queued_for_deletion()]

# Mostly the lamp is out. Then the lamp catches a few times, and for a moment the player sees all the dead. The lamp dies for good when the player shoots the lamp, or when the
# ceiling above the lamp comes down.
class LastLamp extends OmniLight3D:
	signal catches # the lamp has been dark for a while, and in the next frame the lamp lights up

	var arena: Node3D
	var bulb: Callable
	var glass := Vector3.ZERO # where that is
	var cell := Vector2i.ZERO
	var inside: Node3D # the ceiling the lamp hangs from, or null
	var hangs: Callable # whether the wall or the ceiling still holds the lamp
	var full := 3.2
	var t := 0.4
	var burns := false
	var was := false
	var tries := 0 # tries left before the lamp holds or gives up
	var waking := false # the lamp is trying to come on, and not on the way out
	var dark := 0.0 # for how long
	var dead := false
	var humming: Node

	func _ready() -> void:
		light_energy = 0
		add_to_group("last_lamps")
		var body := StaticBody3D.new() # shots find the body
		body.collision_layer = Arena.ROOF
		body.set_meta("lamp", self)
		body.add_child(Arena.box_shape(Vector3(0.6, 0.45, 0.6)))
		body.position = glass - position
		add_child(body)

	func _process(delta: float) -> void:
		if dead:
			return
		if not hangs.call():
			goes_out()
			return
		t -= delta
		if t <= 0:
			if tries > 0:
				tries -= 1
				burns = not burns
				t = randf_range(0.03, 0.13)
				if tries == 0:
					burns = randf() < (0.8 if waking else 0.2)
					t = randf_range(0.8, 2.6) if burns else randf_range(1.5, 4.5)
			elif burns:
				waking = false
				tries = randi_range(2, 5)
			else:
				waking = true
				tries = randi_range(3, 9)
				if dark > 0.9:
					catches.emit()
				if arena.player.position.distance_to(global_position) < 18:
					arena.play("starter_tick", global_position, randf_range(0.9, 1.2))
		dark = dark + delta if not burns else 0.0
		light_energy = lerpf(light_energy, full if burns else 0.0, 1 - exp(-delta * (45 if burns else 22)))
		if burns != was:
			was = burns
			bulb.call(burns)
			if not burns:
				arena.hush(humming)
				if not tries or not waking:
					arena.play("tube_out", global_position)
			else:
				humming = arena.sounds.play_on("tube", global_position, 1.0, 0.0, self)

	# The last light there was. A white flash, a shower of sparks, and what's left of the light falls to the floor and dies there.
	func goes_out() -> void:
		if dead:
			return
		dead = true
		remove_from_group("last_lamps")
		get_child(0).queue_free()
		bulb.call(false)
		if not inside or cell in inside.covered: # or the ceiling has made a noise already
			arena.play("flashover", global_position)
		arena.hush(humming)
		arena.play("arc_fall", global_position, 1.0, 0.0, self)
		for k in 3:
			var sparks = arena.burst(global_position, Color(["fff4d8", "ffb040", "ff7020"][k]), [40, 60, 34][k], [0.03, 0.045, 0.04][k])
			sparks.direction = Vector3.DOWN
			sparks.spread = [180, 60, 100][k]
			sparks.slowest = 1
			sparks.fastest = [9, 5, 3][k]
			sparks.life = [0.7, 1.5, 2.2][k]
		light_color = Color("dfe8ff")
		light_energy = full * 4
		omni_range *= 1.5
		var down := create_tween()
		down.tween_property(self, "light_energy", full * 0.5, 0.12)
		down.parallel().tween_property(self, "light_color", Color("ff9a40"), 0.3)
		down.parallel().tween_property(self, "position:y", 0.35, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		down.tween_callback(func(): arena.play("filament", global_position))
		for k in 7: # the light sputters there
			down.tween_property(self, "light_energy", full * randf_range(0.05, 0.5) * (1 - k / 8.0), randf_range(0.05, 0.2))
		down.tween_property(self, "light_color", Color("ff3010"), 0.1)
		down.parallel().tween_property(self, "light_energy", 0.0, 0.9)
		if arena.vigil and is_instance_valid(arena.vigil):
			arena.vigil.noise(3)

# What still glows by the stairs, as long as there's something for the ember to hang from.
class Ember extends OmniLight3D:
	var bulb: Callable
	var hangs: Callable

	func _process(_delta: float) -> void:
		if not hangs.call():
			bulb.call(false)
			hide()
			set_process(false)

class Flies extends MultiMeshInstance3D:
	const EACH := 9
	var arena: Node3D
	var over: Array[Vector3] = []
	var clock := randf() * 99
	var buzz: AudioStreamPlayer3D

	func _ready() -> void:
		multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE * 0.022), over.size() * EACH)
		material_override = Arena.matte(Color("0a0a0c"))
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
		_process(0)

	func _process(delta: float) -> void:
		# One swarm, the nearest. Fall silent at three metres.
		var close := 3.0
		var here := Vector3.ZERO
		for at in over:
			var d: float = arena.player.global_position.distance_to(global_position + at)
			if d < close:
				close = d
				here = global_position + at
		if close < 3.0:
			if not is_instance_valid(buzz):
				buzz = arena.sounds.play_on("bluebottle", here, 1.0, 0.0, self)
			if is_instance_valid(buzz):
				buzz.global_position = here + Vector3(sin(clock * 8), 0.9, cos(clock * 6)) * 0.46
				buzz.pitch_scale = 0.97 + sin(clock * 17) * 0.06 + sin(clock * 6.2) * 0.09
				buzz.volume_db = Arena.Sfx.LEVELS.bluebottle - smoothstep(1.5, 3, close) * 32
		elif is_instance_valid(buzz):
			arena.hush(buzz)
			buzz = null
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
	var kind: String = LEFT[from.get_u8()]
	var look := from.get_u8()
	for i in from.get_u8():
		var part := MeshInstance3D.new()
		var which := from.get_u8()
		part.mesh = Bodies.model(kind, look, NAMES[which]).mesh if kind != "boss" or which != STONE else Bodies.Giants.gravestone().mesh
		part.material_override = Arena.flesh
		part.transform = place(from, 400).scaled_local(Vector3.ONE * (Enemy.BRUTE.size if kind == "brute" else 1.0))
		site.root.add_child(part)

# A zombie that died here, as the body lay.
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
	var now := {} # what number each piece had, and has now: what a carrier wore isn't here, so the halves come earlier
	var hung := {} # and what each piece hung from, by the piece's old number
	for k in from.get_u8():
		var i := from.get_u8()
		var was := i
		var on := from.get_8()
		var half_of := from.get_u8()
		var at := place(from, 4000).translated(middle)
		var blocks := bytes(from)
		var cuts := []
		for c in from.get_u8():
			cuts.append(Plane(from.get_float(), from.get_float(), from.get_float(), from.get_float()))
		if i >= e.own: # the piece had been cut in two
			i = e.pieces.size()
			var whole := e.pieces[half_of]
			var half := whole.duplicate()
			for key: String in ["cells", "cuts", "left", "box", "part", "link", "muscle"]:
				half.erase(key)
			var joint := Node3D.new()
			e.body.add_child(joint)
			var m := Arena.shown(whole.mesh.mesh, e.skin, whole.mesh.position)
			joint.add_child(m)
			half.merge({mesh = m, node = joint, home = e.body}, true)
			e.pieces.append(half)
		there[i] = at
		now[was] = i
		hung[i] = on
		var piece := e.pieces[i]
		if blocks or cuts:
			Gore.split(piece)
			if blocks:
				for b: int in piece.cells.size():
					piece.cells[b] = blocks[b / 8] >> b % 8 & 1
			piece.cuts = cuts
			Gore.measure(piece)
			Wounds.redraw(e, i)
			for extra in piece.mesh.get_children(): # what the body wore there
				if extra is MeshInstance3D and not Gore.around(piece, piece.cells, extra.position):
					extra.hide()
	for i: int in hung:
		var on: int = now.get(hung[i], hung[i] if hung[i] < e.own else -1)
		if on >= 0:
			e.pieces[i].on = on
		else:
			e.pieces[i].erase("on")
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
	shades(e, false) # nobody sees the dead from up there, and with shadows each body would be drawn twice
	e.set_physics_process(false)
	return e

# The player is on that floor now, so what the player does to the dead happens: the dead can be shot, thrown and raised like any other body.
func wake(site: Node) -> void:
	for e: Variant in site.dead:
		if is_instance_valid(e) and e.parts and not e.is_in_group("bodies"):
			wake_one(e)

# The floor over the player goes without the dead: the player has chosen the other floor. The dead stay in place until the floor has gone up past the dead, and
# then the dead come down here.
func rain(site: Node) -> void:
	for i in site.dead.size():
		var e: Variant = site.dead[i]
		if is_instance_valid(e) and e.parts:
			e.keeps = false
			e.ground = Arena.floor_y(arena.wave)
			e.create_tween().tween_callback(func() -> void:
				if not e.is_in_group("bodies"):
					wake_one(e)
				arena.play("falling_dead", e.position, randf_range(0.8, 1.28))
				Arena.Sfx.on_landing(arena, e.parts[0], "rain_body")
				e.shove(Vector3(randfn(0, 1.5), -3, randfn(0, 1.5)))).set_delay(0.42 + i * 0.05)
	site.dead.clear()
	var left := note(site.number)
	if left: # so the dead don't lie up there as well
		left.dead = []
		notes[site.number] = pack(left)

func wake_one(e: Enemy) -> void:
	e.wracked = true # long dead, and no cramp any more (muscles.gd)
	for piece in e.pieces:
		if piece.has("on") and piece.has("part") and piece.on < e.pieces.size() and e.pieces[piece.on].has("part"):
			piece.link = Ragdoll.join(e, piece.part, e.pieces[piece.on].part, piece.pivot, piece.bend)
	var lies_there: bool = not arena.ray(e.parts[0].position, e.parts[0].position + Vector3.DOWN * 0.6 * e.size, Arena.SOLID).is_empty() # or the body lay on a stand or on the steps, and comes down now
	for b in e.parts:
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.freeze = false
		b.sleeping = lies_there
	shades(e, true)
	e.add_to_group("bodies")
	e.set_physics_process(true)

static func shades(e: Enemy, on: bool) -> void:
	for piece in e.pieces:
		piece.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
