extends SceneTree
# Two faces that lie in exactly the same place and look different flicker as soon as the player's view moves, because the graphics chip shows now one face and now the other.
# Looks at every box of a floor in each theme, once the floor is cleared. scripts/test.sh runs all themes as the suite `flush`, and one theme goes like this:
# docker run --rm -v "$PWD":/game godot-arm --headless --fixed-fps 60 --script test/test_flush.gd -- flush "THE BOILERS"
const NEAR := 0.00002 # metres between two faces that the chip can't tell apart
const LEAST := 0.0004 # square metres, less than a tooth of the painted zombie on the target. Less than that nobody sees,
const ALIKE := 0.02 # nor that much, when both faces have the same colour and only the blocks lie differently
const THIN := 0.004 # metres. And no strip as thin as that, where two slabs of a floor meet
const NOTED := """	if not copies.has_meta("noted"):
		copies.set_meta("noted", {})
	copies.get_meta("noted")[i] = [b[0], b[1] + Vector3.ONE * 2 * hair(b, i), inks[b[2]][1]]
"""

var failed := false
var a: Node3D
var solids := {} # cell: the boxes there, as [from the world into the box, half the size]
var sides := {} # which way a face looks, how far out the face lies, and the cell: the faces there

func _initialize() -> void:
	# Without a display the engine forgets where copies are, so every copy is noted down here. Before the game loads, or the game would have the old lines already.
	var boxes: GDScript = load("res://game/boxes.gd")
	var line := "	b.append_array([copies, i])\n"
	check(line in boxes.source_code, "put_box in boxes.gd still ends as this test thinks")
	boxes.source_code = boxes.source_code.replace(line, NOTED + line)
	boxes.reload()
	var sfx = load("res://game/sfx.gd") # no sounds
	var nothing := AudioStreamWAV.new()
	nothing.format = AudioStreamWAV.FORMAT_16_BITS
	nothing.data = PackedByteArray([0, 0])
	sfx.started = true
	sfx.setup_buses()
	for n: String in sfx.recipes():
		sfx.all[n] = [nothing]
	a = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 861501
	a.Gore.at_once = true
	root.add_child(a)
	await frames(5)
	a.player.god = true
	var wanted := OS.get_cmdline_user_args().slice(1)
	var been := {}
	for tower: int in [861501, 1, 2, 3]:
		a.tower_seed = tower
		for n in range(1, 16):
			var look: Dictionary = a.Floors.theme(tower, n)
			if look.name not in been and (not wanted or look.name in wanted):
				been[look.name] = true
				await looks_at(tower, n, look.name)
	check(been.size() == (wanted.size() if wanted else a.Floors.THEMES.size()), "saw %d themes" % been.size())
	a.free()
	await frames(3)
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func looks_at(tower: int, n: int, theme: String) -> void:
	a.go_to_floor(n)
	a.timer = 1e9
	a.to_spawn = 0
	a.goal = null
	await frames(5)
	if not a.next:
		a.floor_cleared()
	await frames(400)
	var sprays := a.find_children("*", "CPUParticles3D", true, false).filter(func(m: CPUParticles3D) -> bool: return m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(sprays.is_empty(), "%s: no steam and no sparks throw a shadow, or the lamps around never rest (%s)" % [theme, sprays.map(whose)])
	var found := takes_stock()
	var many: int = found.values().reduce(func(sum: int, f: Array) -> int: return sum + f[0], 0)
	check(many == 0, "%s (tower %d, floor %d): %d pairs of faces in the same place" % [theme, tower, n, many])
	var kinds := found.keys()
	kinds.sort_custom(func(x: String, y: String) -> bool: return found[x][1] > found[y][1])
	for k: String in kinds.slice(0, 12):
		print("  %3d times, %.3f m2 in all: %s" % [found[k][0], found[k][1], k])

func takes_stock() -> Dictionary:
	solids.clear()
	sides.clear()
	for part: Node in [a.level, a.next]:
		if not part:
			continue
		for m: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
			if not m.is_visible_in_tree() or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: # the bell's shadow (shade.gd) stands where the bell stands, and nobody sees the shadow's own boxes
				continue
			if m.material_override is StandardMaterial3D or whose(m) == "crane.gd": # chains move, and nobody noted where to
				continue
			if m is MultiMeshInstance3D and m.multimesh and m.multimesh.has_meta("noted"):
				var all: Dictionary = m.multimesh.get_meta("noted")
				for i: int in all:
					note(m.global_transform * all[i][0], all[i][1], [m.material_override, all[i][2]], m)
			elif m is MeshInstance3D and m.mesh is BoxMesh:
				note(m.global_transform, m.mesh.size, [m.material_override, Color.WHITE], m)
	return meet()

func cells(from: Vector3, to: Vector3) -> Array:
	var all := []
	for x in range(floori(from.x / 2), floori(to.x / 2) + 1):
		for y in range(floori(from.y / 2), floori(to.y / 2) + 1):
			for z in range(floori(from.z / 2), floori(to.z / 2) + 1):
				all.append(Vector3i(x, y, z))
	return all

func note(at: Transform3D, size: Vector3, look: Array, whose: Node) -> void:
	size *= at.basis.get_scale().abs()
	if size.x * size.y * size.z < 1e-9:
		return
	at = Transform3D(at.basis.orthonormalized(), at.origin)
	var box := at * AABB(-size / 2, size)
	var solid := [at.affine_inverse(), size / 2]
	for c: Vector3i in cells(box.position, box.end):
		solids.get_or_add(c, []).append(solid)
	for axis in 3:
		var u := at.basis[(axis + 1) % 3] * size[(axis + 1) % 3] / 2
		var v := at.basis[(axis + 2) % 3] * size[(axis + 2) % 3] / 2
		for way: float in [-1.0, 1.0]:
			var n := at.basis[axis] * way
			var middle := at.origin + n * size[axis] / 2
			var face := {n = n, d = n.dot(middle), corners = [middle + u + v, middle - u + v, middle - u - v, middle + u - v], look = look, size = size, whose = whose}
			var key := Vector3i((n * 200).round())
			for c: Vector3i in cells(middle - u.abs() - v.abs(), middle + u.abs() + v.abs()):
				sides.get_or_add([key, roundi(face.d * 1000), c], []).append(face)

# Pairs of faces: what the two boxes are: [how often, how many square metres].
func meet() -> Dictionary:
	var found := {}
	var seen := {}
	for key: Array in sides:
		var here: Array = sides[key]
		var above: Array = sides.get([key[0], key[1] + 1, key[2]], [])
		for i in here.size():
			for g: Dictionary in here.slice(i + 1) + above:
				var f: Dictionary = here[i]
				if absf(f.d - g.d) > NEAR or same(f.look, g.look):
					continue
				var u: Vector3 = (f.corners[0] - f.corners[1]).normalized()
				var v: Vector3 = (f.corners[1] - f.corners[2]).normalized()
				var flat := func(all: Array) -> PackedVector2Array: return PackedVector2Array(all.map(func(c: Vector3) -> Vector2: return Vector2(c.dot(u), c.dot(v))))
				for both: PackedVector2Array in Geometry2D.intersect_polygons(flat.call(f.corners), flat.call(g.corners)):
					var middle := Vector2.ZERO
					var area := 0.0
					var round_ := 0.0
					for k in both.size():
						var next := both[(k + 1) % both.size()]
						middle += both[k] / both.size()
						area += both[k].cross(next) / 2
						round_ += both[k].distance_to(next)
					area = absf(area)
					var at: Vector3 = u * middle.x + v * middle.y + f.n * f.d
					var id := [at.snappedf(0.001), f.n.snappedf(0.01)]
					if area < (ALIKE if alike(f.look, g.look) else LEAST) or area * 2 < THIN * round_ or id in seen or is_inside(at + f.n * 0.004):
						continue
					seen[id] = true
					var said: Array = found.get_or_add("%s and %s" % [called(f), called(g)] + (", in %s" % whose(f.whose)) + ("" if area < 0.02 else ", at %s" % at.snappedf(0.1)), [0, 0.0])
					said[0] += 1
					said[1] += area
	return found

func called(f: Dictionary) -> String:
	var kind: Variant = f.look[0].get("kind") if f.look[0] else ""
	return "%s %s %s" % [f.size.snappedf(0.01), kind if kind else "plain", f.look[1].to_html(false)]

# The nearest thing over the copies that has a script or a name.
func whose(n: Node) -> String:
	while n.get_parent() and not n.get_script() and n.name.begins_with("@"):
		n = n.get_parent()
	return n.get_script().resource_path.get_file() if n.get_script() else String(n.name)

# Whether something solid stands right before the place, so that nobody sees the place.
func is_inside(at: Vector3) -> bool:
	for s: Array in solids.get(Vector3i((at / 2).floor()), []):
		var p: Vector3 = (s[0] * at).abs()
		if p.x < s[1].x and p.y < s[1].y and p.z < s[1].z:
			return true
	return false

func alike(one: Array, other: Array) -> bool:
	return one[1] == other[1] and one[0] and other[0] and one[0].get("kind") == other[0].get("kind")

# The same colour on blocks that lie where the world is: nobody can tell the one face from the other.
func same(one: Array, other: Array) -> bool:
	return one[1] == other[1] and one[0] == other[0] and (not one[0] or not one[0].get("kind") or one[0].how.get("still", 1.0) > 0.5)
