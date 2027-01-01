extends RefCounted
# What stands on a floor: slabs, parapets, lamps, stairs, graves, ammo and the mystery box, and the dressing. mason.gd says when, a little each frame.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Shop := preload("res://game/shop.gd")
const Dressing := preload("res://game/dressing.gd")
const Flutter := preload("res://game/flutter.gd")
const Vents := preload("res://game/vents.gd")
const Shell := preload("res://game/shell.gd")
const Rig := preload("res://game/rig.gd")
const Crane := preload("res://game/crane.gd")
const Mason := preload("res://game/mason.gd")
const Memory := preload("res://game/memory.gd")
const Clings := preload("res://game/clings.gd")
const Paint := preload("res://game/paint.gd")
const Laid := Paint.Laid

const LAMP_REACH := 13.0
const MOST_LAMPS := 18
const LAMPLIGHT := 3.7 # and what the lamps give, out in the open
const TILE := 8 # cells; decoration is drawn in squares this big

var arena: Arena
var grounds := {} # what each floor is laid out of
var moss := Paint.thing("worn", Color("33401f"))
var wax := Paint.thing("worn", Color("d8cfb4"))
var pale := Paint.wall("rock", Color("6a6d66"))
var steel := Paint.thing("steel", Color("7d8488"), 0.35, 0.6)

func _init(from: Arena) -> void:
	arena = from

func slab(root: Node3D, area: Rect2, mat: Material) -> void:
	var c := area.get_center()
	Arena.box(root, Vector3(c.x, -Arena.SLAB_H / 2, c.y), Vector3(area.size.x, Arena.SLAB_H, area.size.y), mat)

# What a floor is laid out of. What stands on the floor isn't known here: the mason tells the mason's own ground (Laid.about).
func ground_of(floor_number: int) -> Paint:
	var look := Floors.theme(arena.tower_seed, floor_number)
	var key := [floor_number, look.name] # both ways up lead to floors with the same number, and the deck of the lift has the number of the floor below: the deck was laid with garden stones once
	if key not in grounds:
		for old: Array in grounds.keys().filter(func(k: Array) -> bool: return absi(k[0] - floor_number) > 2): # or the pictures of old floors stay for good
			grounds.erase(old)
		grounds[key] = Paint.ground(Laid.OF[look.name][0], Color(look.ground), Color(look.line), float(arena.rains_on(floor_number)))
		grounds[key].sets({living = float(look.wall == "bowels")})
	return grounds[key]

static var rocks := {}
static func rock_of(look: Dictionary) -> Material:
	if look.name not in rocks:
		rocks[look.name] = Paint.wall(Laid.OF[look.name][1], Color(look.stone), Arena.PARAPET_H, {living = float(look.wall == "bowels")})
	return rocks[look.name]

# The sides of cells where the floor ends without a parapet, so that no lamp, no cloth and no stand is there either: a ramp of a rig goes down, the night train comes through, or the lift arrives.
func gates_of(root: Node3D, plan: Dictionary) -> Dictionary:
	var site := Mason.site_of(root)
	var all: Dictionary = Rig.of(arena.tower_seed, site.number).get("gates", {}).duplicate()
	if not site.how.has("holes"): # and once the tower comes down no train does
		all.merge(Arena.Train.gaps(plan))
	all.merge(site.how.get("gates", {}) if Floors.plan_of(arena.tower_seed, site.number) != "shaft" else Arena.Lift.gates())
	return all

# A parapet around the floor, a railing the player can see down through at gaps in the parapet, and a lamp on every corner that sticks out.
# Returns where the lamps are.
func add_edges(root: Node3D, plan: Dictionary, look: Dictionary, inside: Shell, frame: Rig, b: Mason.Site) -> Array[Vector3]:
	var rng := Arena.seeded(hash([look.name, plan.size()]))
	var rock := rock_of(look)
	var corners := []
	var rails := []
	var outside := func(at: Vector2i) -> bool: return Floors.WAYS.any(func(way: Vector2i) -> bool: return at + way not in plan)
	var gates := gates_of(root, plan)
	for way in Floors.WAYS:
		if b.tired(): await b.go
		var none := func(at: Vector2i) -> bool: return plan.get(at, " ") == " "
		var is_edge := func(at: Vector2i) -> bool: return not none.call(at) and none.call(at + way) and [at, way] not in gates
		var along := Vector2i(absi(way.y), absi(way.x))
		var axis := 0 if along.x else 1
		for at: Vector2i in plan:
			if not is_edge.call(at) or is_edge.call(at - along):
				continue # not at an edge, or in the middle of one
			if b.tired(): await b.go
			var end := at
			while is_edge.call(end + along):
				end += along
			var r := Rect2(at * Arena.CELL, (end - at + Vector2i.ONE) * Arena.CELL)
			if way.x + way.y > 0:
				r.position[1 - axis] = r.end[1 - axis]
			else:
				r.position[1 - axis] -= Arena.PARAPET_W
			r.size[1 - axis] = Arena.PARAPET_W
			for side: int in [-1, 1]:
				var last := at if side < 0 else end
				if none.call(last + along * side) and none.call(last + along * side + way): # the corner sticks out here
					r = r.grow_side(axis if side < 0 else axis + 2, Arena.PARAPET_W)
					if axis == 0:
						corners.append([Vector2(last.x + (side + 1) / 2, last.y + (way.y + 1) / 2) * Arena.CELL, Vector2(side, way.y)])
			var c := r.get_center()
			var tall := Arena.PARAPET_H if outside.call(at + way) else Arena.KERB_H
			Arena.box(root, Vector3(c.x, (tall - Arena.SLAB_H) / 2, c.y), Vector3(r.size.x, tall + Arena.SLAB_H, r.size.y), rock)
			if inside and tall == Arena.PARAPET_H:
				await inside.add_windows(root, r, axis, way, rng, b)
			if tall == Arena.KERB_H:
				var long := r.size[axis]
				for high: float in [0.75, 1.1]:
					rails.append([Transform3D(Basis(), Vector3(c.x, high, c.y)), Vector3(long, 0.06, 0.06) if axis == 0 else Vector3(0.06, 0.06, long), steel])
				for i in ceili(long / Arena.CELL) + 1:
					var by := minf(i * Arena.CELL, long - 0.1) - long / 2 + 0.05
					rails.append([Transform3D(Basis(), Vector3(c.x + (by if axis == 0 else 0.0), 0.72, c.y + (by if axis == 1 else 0.0))), Vector3(0.07, 0.76, 0.07), steel])
			if not frame:
				Arena.box(root, Vector3(c.x, Arena.FLOOR_H / 2, c.y), Vector3(r.size.x, Arena.FLOOR_H, r.size.y), null, Arena.FENCE)
				continue
			Arena.box(root, Vector3(c.x, 1.4, c.y), Vector3(r.size.x, 2.8, r.size.y), null, Arena.FENCE)
			for k in absi((end - at).x) + absi((end - at).y) + 1: # and above that fence, except where a walkway goes over the fence, or a ramp up to a walkway
				var here := at + along * k
				if not frame.goes_over(here, way):
					var over := arena.cell_center(here.x, here.y) + Vector3(way.x, 0, way.y) * (1 + Arena.PARAPET_W / 2)
					Arena.box(root, over + Vector3.UP * 4.4, Vector3(Arena.CELL, 3.2, Arena.PARAPET_W) if axis == 0 else Vector3(Arena.PARAPET_W, 3.2, Arena.CELL), null, Arena.FENCE) # up to the next floor and no further
	for gate: Array in gates if frame else {}: # over the ramps down, or you could jump into the shaft off a walkway
		var here: Vector2i = gate[0]
		var way: Vector2i = gate[1]
		if not frame.goes_over(here, way):
			Arena.box(root, arena.cell_center(here.x, here.y) + Vector3(way.x, 0, way.y) * (1 + Arena.PARAPET_W / 2) + Vector3.UP * 4.4, Vector3(Arena.CELL if way.y else Arena.PARAPET_W, 3.2, Arena.CELL if way.x else Arena.PARAPET_W), null, Arena.FENCE)
	if b.tired(): await b.go
	Arena.batch(root, rails)
	var lamps: Array[Vector3] = []
	for corner: Array in corners:
		# Flush with the parapet's inside, so zombies in the corner graves don't rise into the lamp post.
		var out: Vector2 = corner[1]
		var at := Vector3(corner[0].x + out.x * 0.6, 0, corner[0].y + out.y * 0.6)
		if lamps.any(func(l: Vector3) -> bool: return l.distance_to(at) < 9):
			continue
		if inside:
			inside.frame(at + Vector3.UP * (Arena.WALL_H + Shell.THICK - 0.5) / 2, Vector3(1.2, Arena.WALL_H + Shell.THICK + 0.5, 1.2), rock)
			continue
		Arena.box(root, at + Vector3.UP * 1.0, Vector3(1.2, 3.0, 1.2), rock)
		var shine := Arena.mesh_box(Vector3(0.4, 0.5, 0.4), Arena.glow(Color(look.lamp), 2.6) if not arena.unlit else arena.slate, at + Vector3.UP * 2.75)
		root.add_child(shine)
		lamps.append(at)
		add_light(root, at + Vector3(-out.x, 3.2, -out.y), look, shine)
	return lamps

# shine: what the player sees of the lamp, which goes dark with the lamp (rush.gd).
func add_light(root: Node3D, at: Vector3, look: Dictionary, shine: MeshInstance3D = null) -> Light3D:
	Mason.site_of(root).lamps.append(at)
	if arena.unlit:
		return null
	var lamp := Arena.lamp_of(Color(look.lamp), LAMP_REACH, LAMPLIGHT, at)
	if shine:
		lamp.set_meta("shine", shine)
	root.add_child(lamp)
	return lamp

# More lamps on walls and parapets further in, so big floors aren't dark in the middle.
func add_lamps(root: Node3D, plan: Dictionary, look: Dictionary, lamps: Array[Vector3], floor_number: int) -> void:
	var spots := []
	var gates := gates_of(root, plan)
	var breaks := Floors.rift(floor_number) if Floors.plan_of(arena.tower_seed, floor_number) == "rift" else Rect2i() # nothing stands on what falls later
	for at: Vector2i in plan:
		if plan[at] in ".S" and not breaks.has_point(at):
			for way in Floors.WAYS:
				if plan[at + way] in "# " and [at, way] not in gates:
					spots.append([at, way])
	for s: Array in Floors.shuffled(spots, "%d/%d/lamps" % [arena.tower_seed, floor_number]):
		var out := Vector3(s[1].x, 0, s[1].y)
		var wall: bool = plan[s[0] + s[1]] == "#"
		var at := arena.cell_center(s[0].x, s[0].y) + out * (0.86 if wall else 1.3) + Vector3.UP * (2.9 if wall else Arena.PARAPET_H)
		if lamps.size() >= MOST_LAMPS or lamps.any(func(l: Vector3) -> bool: return Vector2(l.x - at.x, l.z - at.z).length() < LAMP_REACH):
			continue
		lamps.append(at)
		var arm: MeshInstance3D
		if wall:
			arm = Arena.mesh_box(Vector3(0.12, 0.12, 0.12) + out.abs() * 0.3, arena.slate, at + out * 0.05 + Vector3.DOWN * 0.24)
			root.add_child(arm)
		else:
			root.add_child(Arena.mesh_box(Vector3(0.14, 0.9, 0.14), arena.slate, at + Vector3.UP * 0.45))
			root.set_meta("posts", root.get_meta("posts", []) + [at])
			at.y += 1.1
		var shine := Arena.mesh_box(Vector3(0.24, 0.36, 0.24), Arena.glow(Color(look.lamp), 2.6) if not arena.unlit else arena.slate, at)
		root.add_child(shine)
		var light := add_light(root, at - out * 0.5 + Vector3.UP * 0.2, look, shine)
		if wall:
			Clings.note(root, Vector3i(s[0].x + s[1].x, 0, s[0].y + s[1].y), at + out * 0.3 + Vector3.DOWN * 0.24, light, [arm, shine])

# Where the edge is out from there, how far along the edge the nearest lamp post stands: to the right of a player who looks out, or left if the number is
# less than nothing. Nobody goes over the edge, stands on the edge or is pushed off the edge with a lamp post through the chest.
func post_by(at: Vector3, out: Vector3) -> float:
	var nearest := 99.0
	for post: Vector3 in arena.level.get_meta("posts", []):
		var by := arena.level.position + post - at
		if absf(by.dot(out)) < 1.3 and absf(by.y) < 2.5 and absf(by.dot(out.cross(Vector3.UP))) < absf(nearest):
			nearest = by.dot(out.cross(Vector3.UP))
	return nearest

# Everything that makes a floor look like the floor's theme, a little each frame so the game never stops for the dressing.
func dress(root: Node3D, plan: Dictionary, look: Dictionary, floor_number: int, taken: Dictionary, inside: Shell, b: Mason.Site) -> void:
	var d := Dressing.new(look, hash([arena.tower_seed, floor_number, "dressing"]))
	if Floors.plan_of(arena.tower_seed, floor_number) == "studio":
		var at := Floors.stage_of(Floors.area(arena.tower_seed, floor_number))
		d.stage = Vector3(at[0].x, 0, at[0].y) * Arena.CELL
	if inside:
		d.saints = inside.saints
		if inside.disco:
			d.bare = inside.disco.cells
	var hangs := Flutter.Hangs.new(hash([arena.tower_seed, floor_number, "hangs"]), look)
	var gates := gates_of(root, plan)
	var rig := Rig.of(arena.tower_seed, floor_number)
	var decks: Dictionary = rig.get("decks", {})
	for at: Vector3 in root.get_meta("posts", []):
		hangs.post(at)
	if root.has_node("crane"):
		hangs.hook(root.get_node("crane"))
	var all := Floors.area(arena.tower_seed, floor_number)
	var covered := Floors.covered(arena.tower_seed, floor_number)
	var crates := {} # cell: the boxes of the crate there, for when the crate breaks
	root.set_meta("crates", crates)
	var walls := {} # and the same for each cell of the walls
	root.set_meta("walls", walls)
	root.set_meta("taken", taken)
	var litter := {} # and what lies on the floor, for when a piece of the floor goes
	root.set_meta("litter", litter)
	var marks := 0
	var heart := Floors.heart(arena.tower_seed, floor_number) # which is no wall (bowels.gd)
	for tile in all.get_area() / TILE / TILE * 2 + 99: # patch by patch, because what's out of view isn't drawn
		var across := ceili(float(all.size.x) / TILE)
		var corner := all.position + Vector2i(tile % across, tile / across) * TILE
		if corner.y >= all.end.y:
			break
		d.boxes = []
		for y in range(corner.y, mini(corner.y + TILE, all.end.y)):
			for x in range(corner.x, mini(corner.x + TILE, all.end.x)):
				if b.tired(): await b.go
				var at := Vector2i(x, y)
				var middle := arena.cell_center(x, y)
				if at in covered:
					var above := d.boxes.size()
					d.on = Vector3i(x, Clings.OVER, y)
					d.ceiling(middle, at, plan[at] != "#")
					if at not in inside.covered: # the ceiling is down already
						var was := d.boxes.slice(above)
						d.boxes.resize(above)
						if b.note and plan[at] in ".S" and not Memory.over_hole(floor_number, b.how, middle, 1.5): # a piece is up to a metre long
							d.boxes.append_array(Memory.rubble(was, middle, 5))
							litter.get_or_add(at, []).append_array(d.boxes.slice(above))
							above = d.boxes.size()
					inside.get_or_add_panels(root, at).append_array(d.boxes.slice(above))
				if not inside and plan[at] in ".SP":
					hangs.edges(at, middle, plan, gates)
				if inside and at in inside.veils and not inside.veils[at].torn:
					hangs.veil(middle + Vector3.UP * (Shell.DOOR.y - 0.02), inside.veils[at].out, Shell.DOOR.x, Shell.DOOR.y - 0.2, Flutter.VEILS[look.wall][0], inside.veils.keys().find(at))
				if plan[at] in " PHDOT" or plan[at] == "/" and look.wall == "flat" or at == heart: # there the dead audience sits (studio.gd)
					continue
				d.on = Vector3i(x, 0 if plan[at] in "#c" else Clings.UNDER, y)
				var sideways := [Vector2i.LEFT, Vector2i.RIGHT].filter(func(way: Vector2i) -> bool: return plan[at + way] == " ")
				if plan[at] == "S" and Floors.plan_of(arena.tower_seed, floor_number) in ["crane", "studio", "lift"]: # there's no earth up there, and in the studio the enemies come out of trapdoors
					d.boxes.append_array(Crane.Look.hatch(middle, hash([arena.tower_seed, floor_number, at]) % 4 * PI / 2))
				elif plan[at] == "S" and look.wall == "bowels":
					d.boxes.append_array(Dressing.Bowels.sore(middle, hash([arena.tower_seed, floor_number, at]) % 7))
				elif plan[at] == "S":
					var solid := func(way: Vector2i) -> bool: return plan[at + way] in "#c" or plan[at - way] in "#c"
					var g := grave(middle, solid.call(Vector2i.RIGHT), solid.call(Vector2i.DOWN), hash([arena.tower_seed, floor_number, at]))
					Arena.gather(g, d.boxes)
					g.free()
				elif plan[at] == "#":
					var before := d.boxes.size()
					var sides := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].map(func(way: Vector2i) -> bool:
						return plan[at + way] not in "#D" and taken.get(at + way) != -way) # nothing behind a shop, nor in a doorway: a saint once stood where the door swings
					d.wall(middle, sides)
					walls[at] = d.boxes.slice(before)
					for i in 4: # no banner through a walkway along the wall (the user)
						var beside: Vector2i = at + [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][i]
						sides[i] = sides[i] and Vector3i(beside.x, 1, beside.y) not in decks
					hangs.wall(middle, sides) # only where nothing glows (faces)
				elif plan[at] == "c":
					var first := d.boxes.size()
					d.crate(middle)
					if at in crates or b.map[at] != "c": # the crate had been broken before the player came
						var was := d.boxes.slice(first)
						d.boxes.resize(first)
						if b.note:
							d.boxes.append_array(Memory.rubble(was, middle, 9))
							litter[at] = d.boxes.slice(first)
							crates[at] = []
							continue
					crates[at] = d.boxes.slice(first)
				elif Floors.kept_clear(at, floor_number) or at in taken:
					continue
				elif sideways and marks < 12 and d.rng.randf() < 0.16 and not Rig.is_under(rig, at): # no floodlight up through a walkway (the user)
					marks += 1
					var bare := d.boxes.size()
					d.landmark(middle + Vector3(sideways[0].x * 0.75, 0, 0))
					litter[at] = d.boxes.slice(bare)
				elif d.rng.randf() < 0.3:
					var bare := d.boxes.size()
					d.clutter(middle)
					if b.map[at] == " ": # torn out before the player came
						d.boxes.resize(bare)
						d.lights = d.lights.filter(func(l: Array) -> bool: return l[6] != d.on)
						d.grates.erase(middle)
					litter.get_or_add(at, []).append_array(d.boxes.slice(bare))
				elif d.rng.randf() < 0.06: # old blood
					d.add(Vector3(d.some(0.5, 1.6), 0.02, d.some(0.5, 1.6)), middle, arena.blood)
					litter.get_or_add(at, []).append(d.boxes[-1])
		if b.how.has("dark"):
			Memory.put_out(d.boxes)
		await batch_slowly(root, d.boxes, b)
		await hangs.hang(root, b)
	if not b.how.has("dark"):
		if inside:
			lanterns(root, look, floor_number, taken, inside, litter)
		for l: Array in d.lights:
			var small := Dressing.light(l)
			root.add_child(small)
			Clings.note(root, l[6], l[0], small)
			if l[4] and Vector2i(l[6].x, l[6].z) in d.saints:
				d.saints[Vector2i(l[6].x, l[6].z)].lights.append(small)
	var glass := d.saints.values().filter(func(s: Dictionary) -> bool: return s.glass and not s.broken).map(func(s: Dictionary) -> Array: return s.glass)
	if glass:
		Arena.batch(root, glass)
	if d.lives and root.has_node("bowels"):
		await root.get_node("bowels").comes_alive(d.lives, b)
	if d.grates and not b.how.has("dark"):
		var vents := Vents.new()
		vents.name = "vents"
		vents.arena = arena
		d.grates.map(vents.add)
		root.add_child(vents)

# A lantern on the floor behind the cloth of each doorway. The light is low, so an enemy who comes from there throws a shadow on the cloth, the bigger the nearer to the lantern.
func lanterns(root: Node3D, look: Dictionary, floor_number: int, taken: Dictionary, inside: Shell, litter: Dictionary) -> void:
	for cell: Vector2i in inside.veils:
		var out: Vector3 = inside.veils[cell].out
		var way := Vector2i(roundi(out.x), roundi(out.z)) * (1 if hash([arena.tower_seed, floor_number, cell, "lantern"]) % 2 else -1)
		for side: Vector2i in [way, -way]:
			var there := cell + side * 2
			if there in taken or Floors.kept_clear(there, floor_number) or inside.veils[cell].torn:
				continue
			var to := Vector3(side.x, 0, side.y)
			var at := arena.cell_center(cell.x, cell.y) + to * 3.7 + to.cross(Vector3.UP) * 0.5
			var color := Color(Flutter.VEILS[look.wall][1])
			var turn := Basis.looking_at(to)
			var boxes := []
			for box: Array in [[Vector3(0.3, 0.06, 0.24), 0.03, 0.0, Color("2a2623")], [Vector3(0.05, 0.26, 0.05), 0.18, 0.09, Color("2a2623")], [Vector3(0.24, 0.24, 0.1), 0.2, -0.01, Color("1c1a18")], [Vector3(0.3, 0.05, 0.2), 0.34, 0.0, Color("2a2623")]]:
				boxes.append([Transform3D(turn, at + turn * Vector3(0, box[1], box[2])), box[0], Arena.matte(box[3])])
			boxes.append([Transform3D(turn, at + turn * Vector3(0, 0.2, 0.05)), Vector3(0.2, 0.2, 0.03), Arena.glow(color, 5.0)])
			Arena.batch(root, boxes)
			litter.get_or_add(there, []).append_array(boxes)
			var light := SpotLight3D.new()
			light.light_color = color
			light.light_energy = 5.2
			light.spot_range = 9.0
			light.spot_angle = 38.0
			light.spot_attenuation = 0.7
			light.shadow_enabled = true
			light.position = at + Vector3.UP * 0.32 - to * 0.12
			light.basis = Basis.looking_at(arena.cell_center(cell.x, cell.y) + Vector3.UP * 1.45 - light.position)
			root.add_child(light)
			Clings.note(root, Vector3i(there.x, Clings.UNDER, there.y), light.position, light)
			inside.veils[cell].lit = side
			break

# The same as batch, for a floor under construction (mason.gd).
func batch_slowly(root: Node3D, all: Array, site: Mason.Site) -> void:
	var kinds := Arena.by_ink(all)
	for mat: Material in kinds:
		var copies := Arena.box_copies(kinds[mat].size())
		for i in copies.instance_count:
			if i % 12 == 0 and site.tired(): await site.go
			Arena.put_box(copies, i, kinds[mat][i])
		var one := Arena.drawn(copies, mat)
		one.set_meta("boxes", kinds[mat]) # for the tests (boxes.gd)
		root.add_child(one)

# What's out on the floor during the fight: ammo, and the mystery box as far from the stairs as the box can get. The other shops come up by the
# stairs afterwards (open_market). Against walls and parapets, never in a passage. Returns the cells the shops stand in and which
# way the shops' backs are.
func add_shops(root: Node3D, plan: Dictionary, floor_number: int, saints := {}) -> Dictionary:
	var taken := {}
	if floor_number < 2:
		return taken
	var rng := Arena.seeded(hash("%d/%d/shops" % [arena.tower_seed, floor_number]))
	var stock := ["box", "ammo", "pap"] if Floors.has_press(floor_number) else ["box", "ammo"]
	var spots := []
	var gates := gates_of(root, plan) # where a ramp goes down
	for at: Vector2i in plan:
		for way in Floors.WAYS:
			var side := Vector2i(way.y, way.x)
			if plan[at] == "." and [at, way] not in gates and plan[at + way] in "# " and not Floors.kept_clear(at, floor_number) and plan[at + way + side] in "# " and plan[at + way - side] in "# " and at + way not in saints \
				and [at + side, at - side, at - way, at - way + side, at - way - side].all(func(c: Vector2i) -> bool: return plan[c] == "."):
				spots.append([at, way])
	if Floors.plan_of(arena.tower_seed, floor_number) == "rift":
		spots = spots.filter(func(spot: Array) -> bool: return not Floors.rift(floor_number).grow(1).has_point(spot[0]))
	if Arena.Goals.of(arena.tower_seed, floor_number) == "bridge": # nothing is for sale where the tower next door comes in
		var gap: Array[Vector2i] = Arena.Goals.Bridge.cells_of(Arena.Goals.Bridge.find(plan), -3, 0)
		spots = spots.filter(func(spot: Array) -> bool: return spot[0] not in gap)
	for gate: Array in Mason.site_of(root).how.get("gates", {}): # nor where the lift arrives
		spots = spots.filter(func(spot: Array) -> bool: return Vector2(spot[0] - gate[0]).length() > 3)
	for what: String in stock:
		var best_spot := []
		var most := -1.0
		for i in 20:
			var spot: Array = spots[rng.randi_range(0, spots.size() - 1)]
			var room := 99.0
			for other: Vector2i in taken.keys() + Arena.STAIRS.map(func(st: Dictionary) -> Vector2i: return st.cells.get_center()):
				room = minf(room, Vector2(other - spot[0]).length())
			if room > most:
				most = room
				best_spot = spot
		var way: Vector2i = best_spot[1]
		taken[best_spot[0]] = way
		var new_shop := Shop.new()
		new_shop.arena = arena
		new_shop.kind = what
		new_shop.position = arena.cell_center(best_spot[0].x, best_spot[0].y) + Vector3(way.x, 0, way.y) * (0.75 if what != "pap" else 0.61) # Black Forge is deeper
		new_shop.rotation.y = atan2(-way.x, -way.y)
		root.add_child(new_shop)
	return taken

func add_pickup(root: Node3D, at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at + Vector3.UP * 0.8
	var mat := Arena.glow(Color("ff3848"), 1.5)
	p.add_child(Arena.mesh_box(Vector3(0.6, 0.2, 0.2), mat))
	p.add_child(Arena.mesh_box(Vector3(0.2, 0.6, 0.2), mat))
	p.add_to_group("pickups")
	root.add_child(p)

# A pit in a mound of dug-up earth, with whatever is left of the grave around the pit. No two graves are alike.
# The floor can't really have a hole, but black among the clods looks like one.
# Next to a wall or crate the grave lies along the wall or crate, and is smaller, so nothing pokes into a wall.
func grave(at: Vector3, tight_x: bool, tight_z: bool, random_seed: int) -> Node3D:
	var rng := Arena.seeded(random_seed)
	var g := Node3D.new()
	g.position = at
	g.rotation.y = rng.randf() * TAU
	if tight_x or tight_z:
		g.rotation.y = (PI / 2 if tight_z and not tight_x else 0.0) + PI * (rng.randi() % 2) + rng.randf_range(-0.12, 0.12)
		g.scale = Vector3.ONE * 0.76
	var wide := rng.randf_range(0.82, 1.05)
	var long := rng.randf_range(1.3, 1.65)
	g.add_child(Arena.mesh_box(Vector3(wide, 0.05, long), arena.pit))
	var heap := rng.randf_range(0.8, 1.5) # some are freshly dug, some have sunk
	var most: float = rng.randf() * TAU # the side most of the earth was thrown to
	for i in 22:
		var way := TAU * i / 22
		var more := heap * (1 + 0.6 * cos(way - most))
		var size := Vector3(rng.randf_range(0.2, 0.42), rng.randf_range(0.12, 0.3) * more, rng.randf_range(0.2, 0.42))
		clod(g, size, [arena.dirt, arena.mud, arena.dirt, moss][rng.randi() % (4 if heap < 1.1 else 3)], Vector3(cos(way) * (wide / 2 + rng.randf_range(0.08, 0.2)), 0.05, sin(way) * (long / 2 + rng.randf_range(0.08, 0.2))), rng, 0.3)
	for i in rng.randi_range(2, 6): # thrown further
		clod(g, Vector3.ONE * rng.randf_range(0.08, 0.2), arena.dirt, Vector3(rng.randf_range(-1, 1), 0.04, rng.randf_range(-1.1, 1.1)), rng, 1.0)
	for i in rng.randi_range(0, 4): # what's left of the lid
		clod(g, Vector3(0.16, 0.04, rng.randf_range(0.4, 0.95)), arena.planks, Vector3([-0.75, 0.75][i % 2] + rng.randf_range(-0.1, 0.1), 0.1 + i * 0.03, rng.randf_range(-0.7, 0.7)), rng, 0.3)
	for i in rng.randi_range(0, 3): # another dead man's bones
		clod(g, Vector3(0.05, 0.05, rng.randf_range(0.2, 0.36)), arena.bone, Vector3(rng.randf_range(-0.9, 0.9), 0.07, rng.randf_range(-0.9, 0.9)), rng, 0.2)
	var head := Node3D.new()
	head.position = Vector3(rng.randf_range(-0.08, 0.08), 0, -long / 2 - 0.25)
	head.rotation = Vector3(rng.randf_range(-0.3, 0.12), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.25, 0.25))
	g.add_child(head)
	headstone(head, rng)
	if rng.randf() < 0.4: # still burning
		for i in rng.randi_range(1, 3):
			var spot := Vector3(rng.randf_range(-0.45, 0.45), 0, -long / 2 - 0.02 + rng.randf_range(-0.05, 0.08))
			var tall := rng.randf_range(0.1, 0.22)
			g.add_child(Arena.mesh_box(Vector3(0.07, tall, 0.07), wax, spot + Vector3.UP * (tall / 2 + 0.05)))
			g.add_child(Arena.mesh_box(Vector3(0.035, 0.06, 0.035), arena.amber, spot + Vector3.UP * (tall + 0.09)))
	return g

func clod(on: Node3D, size: Vector3, mat: Material, at: Vector3, rng: RandomNumberGenerator, tilt: float) -> void:
	var c := Arena.mesh_box(size.snappedf(0.04).max(Vector3.ONE * 0.04), mat, at)
	c.rotation = Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))
	on.add_child(c)

func headstone(on: Node3D, rng: RandomNumberGenerator) -> void:
	var rock: Material = [arena.stone, pale, arena.slate][rng.randi() % 3]
	var add := func(size: Vector3, at: Vector3, mat: Material = rock) -> MeshInstance3D:
		var m := Arena.mesh_box(size, mat, at)
		on.add_child(m)
		return m
	match rng.randi() % 7:
		0: # rounded
			add.call(Vector3(0.8, 0.75, 0.18), Vector3(0, 0.37, 0))
			add.call(Vector3(0.6, 0.16, 0.18), Vector3(0, 0.83, 0))
			add.call(Vector3(0.34, 0.1, 0.18), Vector3(0, 0.96, 0))
			add.call(Vector3(0.4, 0.04, 0.02), Vector3(0, 0.62, 0.095), arena.pit)
			add.call(Vector3(0.28, 0.04, 0.02), Vector3(0, 0.5, 0.095), arena.pit)
		1: # a stone cross
			add.call(Vector3(0.2, 1.25, 0.18), Vector3(0, 0.62, 0))
			add.call(Vector3(0.72, 0.2, 0.16), Vector3(0, 0.88, 0))
			add.call(Vector3(0.5, 0.14, 0.34), Vector3(0, 0.07, 0))
		2: # two planks nailed together
			add.call(Vector3(0.12, 1.05, 0.06), Vector3(0, 0.52, 0), arena.planks)
			add.call(Vector3(0.6, 0.12, 0.05), Vector3(0, 0.78, 0.05), arena.planks).rotation.z = rng.randf_range(-0.3, 0.3)
		3: # snapped off, with the rest lying in front
			add.call(Vector3(0.74, 0.34, 0.18), Vector3(0, 0.17, 0))
			add.call(Vector3(0.3, 0.2, 0.18), Vector3(-0.2, 0.42, 0))
			var top: MeshInstance3D = add.call(Vector3(0.66, 0.4, 0.16), Vector3(0.62, 0.1, 0.25))
			top.rotation = Vector3(1.4, rng.randf_range(-0.6, 0.6), 0.1)
		4: # an obelisk
			add.call(Vector3(0.56, 0.2, 0.56), Vector3(0, 0.1, 0))
			add.call(Vector3(0.36, 0.8, 0.36), Vector3(0, 0.6, 0))
			add.call(Vector3(0.26, 0.4, 0.26), Vector3(0, 1.2, 0))
			add.call(Vector3(0.14, 0.14, 0.14), Vector3(0, 1.45, 0))
		5: # a slab with a skull on top
			add.call(Vector3(0.95, 0.5, 0.22), Vector3(0, 0.25, 0))
			add.call(Vector3(1.05, 0.1, 0.3), Vector3(0, 0.55, 0))
			add.call(Vector3(0.2, 0.17, 0.2), Vector3(0.1, 0.69, 0), arena.bone)
			add.call(Vector3(0.05, 0.05, 0.02), Vector3(0.055, 0.7, 0.105), arena.pit)
			add.call(Vector3(0.05, 0.05, 0.02), Vector3(0.145, 0.7, 0.105), arena.pit)
		6: # nothing but a shovel left standing
			add.call(Vector3(0.05, 1.1, 0.05), Vector3(0.3, 0.6, 0.2), arena.planks).rotation.z = 0.15
			add.call(Vector3(0.2, 0.05, 0.05), Vector3(0.215, 1.15, 0.2), arena.planks).rotation.z = 0.15
			add.call(Vector3(0.22, 0.3, 0.03), Vector3(0.39, 0.1, 0.2), arena.slate).rotation.z = 0.15

func build_stairs() -> void:
	if arena.lift and arena.lift.is_way(): # the stairs are broken
		return
	var up: int = Arena.stairs_of(arena.wave).up
	var area := Arena.stairwell(arena.wave)
	var foot := area.position.y if up > 0 else area.end.y
	var run := area.size.y / Arena.STEPS
	var build := arena.level.create_tween()
	arena.steps.clear()
	for i in Arena.STEPS:
		var top := (i + 0.5) * Arena.FLOOR_H / Arena.STEPS
		var step := Arena.mesh_box(Vector3(area.size.x, Arena.STEP_H, run), arena.stone, Vector3(area.get_center().x, top - Arena.STEP_H / 2, foot + up * (i + 0.5) * run))
		step.add_child(Arena.mesh_box(Vector3(area.size.x + 0.006, 0.05, 0.06), arena.amber, Vector3(0, Arena.STEP_H / 2, -up * run / 2)))
		step.visible = false
		arena.level.add_child(step)
		arena.steps.append(step)
		build.tween_callback(step.show).set_delay(Arena.BUILD_TIME / Arena.STEPS)
		build.tween_callback(arena.play.bind("stone_step", step.global_position, lerpf(0.81, 1.23, float(i) / Arena.STEPS), -1))
	build.tween_callback(open_stairs)

# You walk on a smooth, thin ramp; the steps are only for show.
func open_stairs() -> void:
	var up: int = Arena.stairs_of(arena.wave).up
	var area := Arena.stairwell(arena.wave)
	var foot := area.position.y if up > 0 else area.end.y
	var head := area.end.y if up > 0 else area.position.y
	var points := PackedVector3Array()
	for x: float in [area.position.x, area.end.x]:
		for y: float in [0, -Arena.STEP_H]:
			points.append_array([Vector3(x, y, foot), Vector3(x, Arena.FLOOR_H + y, head)])
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = points
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = ramp
	body.add_child(shape)
	body.set_meta("steps", arena.steps.duplicate()) # where blood lies (clings.gd)
	arena.level.add_child(body)
	# Anyone the stairs grew through ends up on top of the stairs. Under the high end there's room to stand.
	var p := arena.player.position
	var surface := arena.level.position.y + absf(p.z - foot) / area.size.y * Arena.FLOOR_H
	if area.has_point(Vector2(p.x, p.z)) and surface < p.y + 2.3:
		arena.player.position.y = maxf(p.y, surface + 0.3)
