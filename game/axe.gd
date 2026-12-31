extends RefCounted
# The executioner's own axe, out of the executioner's skull and in the player's left hand. V swings the axe, and everybody in front of the player comes apart in two.
# There's no clock: each body takes a piece out of the blade, until what's left of the blade breaks off in the last body's ribs. The player's right
# hand goes on shooting (onehand.gd). Whatever else needs the player's left hand gets the hand: the axe waits in the player's belt meanwhile and comes back
# without a key. V kept down puts the axe there, and kept down again takes the axe out (`v` in blows.gd). The axe chops whatever else is in the way as well (`chop`):
# doors, crates and windows, and stone takes a piece out of the blade like an enemy's bones.
# An axe of this class is `axe` in player.gd. Lying is an axe on the floor, waiting for a player.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Giants := preload("res://game/giants.gd")
const Wounds := preload("res://game/wounds.gd")
const Trail := preload("res://game/trail.gd")
const LASTS := 14 # bodies
const BLADE := [Vector3(0.066, 0.52, 0.4), Vector3i(2, 15, 12)]
const HEAD_AT := Vector3(0, 0.62, -0.2) # the middle of the blade, from your fist
const EDGE := Vector3(0, 0.64, -0.36) # where the blade's ribbon begins
const REACH := 3.0
const AGAIN := 0.6 # seconds between two swings
const COST := 0.09
const HEAVY := 420 # what the axe does to an enemy who's too big to be cut in two, times toughness
const PULL := {grips = 0.16, wrench = 0.34, out = 0.56, over = 0.95, far = 2.7} # seconds, and metres
const REST := [Vector3(-0.38, -0.46, -0.45), Vector3(-0.03, 0.78, -0.62), Vector3(0.16, -0.62, -0.77)] # the edge away from the player, as anybody holds an axe. The axe once showed the player the broad side
const BELT := [Vector3(-0.42, -0.85, 0.05), Vector3(-0.3, -0.6, -0.75), Vector3(0, -1, 0)]
# Each swing: when, where the player's fist is, which way the haft points and which way the edge does, as the player's eyes see the axe. sweep: how the
# blade goes across the picture, and lands: when.
const SWINGS := [
	{sweep = Vector3(1, -0.16, 0), lands = 0.2, keys = [[0.13, Vector3(-0.47, 0.0, -0.2), Vector3(-0.72, 0.52, 0.45), Vector3(-0.3, 0.2, -1)], [0.2, Vector3(-0.24, -0.1, -0.56), Vector3(-0.6, 0.12, -0.8), Vector3(1, 0, -0.7)],
		[0.25, Vector3(0.0, -0.15, -0.6), Vector3(0.34, -0.02, -0.94), Vector3(1, -0.1, 0.3)], [0.34, Vector3(0.17, -0.25, -0.5), Vector3(0.92, -0.22, -0.32), Vector3(0.3, -0.3, 1)]]},
	{sweep = Vector3(-1, -0.1, 0), lands = 0.21, keys = [[0.14, Vector3(0.14, -0.13, -0.44), Vector3(0.84, 0.4, -0.35), Vector3(0.2, 0.1, -1)], [0.21, Vector3(0.0, -0.11, -0.6), Vector3(0.44, 0.06, -0.9), Vector3(-1, 0, -0.5)],
		[0.26, Vector3(-0.24, -0.14, -0.58), Vector3(-0.44, -0.04, -0.9), Vector3(-1, -0.1, 0.4)], [0.36, Vector3(-0.46, -0.22, -0.36), Vector3(-0.95, -0.2, 0.05), Vector3(0, -0.3, 1)]]},
	{sweep = Vector3(0.3, -1, 0), lands = 0.24, keys = [[0.17, Vector3(-0.28, 0.14, -0.26), Vector3(-0.3, 0.82, 0.48), Vector3(0, 0.5, -1)], [0.24, Vector3(-0.14, 0.0, -0.58), Vector3(-0.12, 0.5, -0.86), Vector3(0.2, -1, -0.5)],
		[0.29, Vector3(-0.03, -0.22, -0.6), Vector3(0.12, -0.24, -0.96), Vector3(0.2, -1, 0.2)], [0.4, Vector3(0.0, -0.42, -0.46), Vector3(0.18, -0.72, -0.66), Vector3(0, -0.5, 1)]]},
]
const STEEL := Color("868e94")

var me: CharacterBody3D
var arena: Node3D
var bites := 0
var look: Node3D
var wanted := true # the player has the axe out
var loading := 0.0 # seconds the axe waits for the player to reload
var owed := false # and you haven't yet
var asked := -1.0 # seconds since the player asked whether the player was the first to get the axe out
var broken := false
var from: Node3D # whose skull the axe is still in
var t := 9.0 # seconds since the player took hold of the axe
var began := Transform3D() # and where the axe was when the axe came loose
var loose := false # out of the executioner's skull
var swing := 9.0
var which := 2
var up := 0.0 # 0 in your belt, 1 in front of you
var over: bool: # not in your hand
	get: return not out()
var lag := Arena.Player.Spring.new(95, 9.5)
var at := Transform3D() # where the axe is
var hold_at := 0.0 # and how far up the haft your fist is

# --- What the axe looks like ---

static var shapes := {}

static func blade() -> Dictionary:
	return Giants.sculpt("axe blade", BLADE[0], BLADE[1], func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var in_there := (p.z + 1) / 2 # 0 at the edge, 1 at the haft
		var high := lerpf(1.0, 0.34, pow(in_there, 0.75)) + (0.14 * in_there if p.y < 0 else 0.0)
		if absf(p.y) > high or p.z < -1 + 0.42 * p.y * p.y:
			return null
		if p.z < -0.72 + 0.42 * p.y * p.y:
			return Color("dfe7ea")
		if c.z == 6 and absf(p.y) < 0.5 and c.y % 3 == 0: # hammered into the blade
			return Color("3c4144")
		return STEEL * (0.68 if rng.randf() < 0.16 else 1.0) if rng.randf() > 0.06 else Color("6a3a1e"), {stuff = 3, root = Vector3.BACK})

# What's left of the blade after so many bodies, and what's on the blade.
static func worn(bitten: int) -> Mesh:
	if bitten not in shapes:
		var whole := blade()
		var piece := whole.duplicate()
		piece.cells = whole.solid.duplicate()
		piece.paint = whole.paint.duplicate()
		var d: Vector3i = piece.dims
		var rng := Arena.seeded(77)
		for k in bitten:
			var row := rng.randi_range(1, d.y - 2)
			var first := 0
			while first < d.z - 2 and not piece.cells[Gore.index(d, Vector3i(0, row, first))]:
				first += 1
			for y in range(maxi(row - 1, 0), mini(row + 2, d.y)):
				for z in range(0, mini(first + (4 if y == row else 2), d.z - 1)):
					for x in d.x:
						piece.cells[Gore.index(d, Vector3i(x, y, z))] = 0
		for i in piece.paint.size():
			var z: int = i / (d.x * d.y)
			if rng.randf() < minf(0.16 + bitten * 0.09, 0.8) * (1 - z / 13.0) and bitten or z > 8 and rng.randf() < 0.2:
				piece.paint[i] = Color("6e0c0a") * rng.randf_range(0.6, 1.3)
		shapes[bitten] = Gore.mesh_of(Gore.arrays(Gore.snapshot(piece, piece.cells)))
	return shapes[bitten]

static func haft() -> Mesh:
	if "haft" not in shapes:
		var root := Node3D.new()
		for k in 12:
			var wrapped := k in [2, 3, 4]
			root.add_child(Arena.mesh_box(Vector3(0.056, 0.086, 0.064) * (Vector3(1.16, 1, 1.12) if wrapped else Vector3.ONE), Arena.matte(Color(["b08650", "c49a60", "9c7443"][k % 3]) if not wrapped else Color(["4a1612", "3a100d"][k % 2])), Vector3(0.002 * (k % 2), -0.24 + k * 0.086, 0)))
		root.add_child(Arena.mesh_box(Vector3(0.07, 0.05, 0.075), Arena.matte(Color("5e6468")), Vector3(0, -0.27, 0)))
		for y: float in [0.5, 0.74]: # irons that hold the blade
			root.add_child(Arena.mesh_box(Vector3(0.076, 0.045, 0.084), Arena.matte(Color("555b5f")), Vector3(0, y, 0)))
		root.add_child(Arena.mesh_box(Vector3(0.06, 0.2, 0.05), Arena.matte(STEEL * 0.8), Vector3(0, 0.62, 0.04)))
		root.add_child(Arena.mesh_box(Vector3(0.044, 0.1, 0.09), Arena.matte(STEEL * 0.72), Vector3(0, 0.62, 0.1))) # a spike at the axe's back
		root.add_child(Arena.mesh_box(Vector3(0.028, 0.05, 0.07), Arena.matte(STEEL * 0.9), Vector3(0, 0.62, 0.17)))
		shapes.haft = Arena.merge(root).mesh
		root.free()
	return shapes.haft

static func model(bitten := 0) -> Node3D:
	var root := Node3D.new()
	var h := MeshInstance3D.new()
	h.name = "haft"
	h.mesh = haft()
	root.add_child(h)
	var b := MeshInstance3D.new()
	b.name = "blade"
	b.mesh = worn(bitten)
	b.material_override = Arena.coat
	b.position = HEAD_AT
	root.add_child(b)
	return root

# --- Getting hold of the axe ---

func _init(player: CharacterBody3D) -> void:
	me = player
	arena = me.arena

# Out of the head of an executioner who's still alive. The executioner dies of the pull.
func pull(e: Node3D) -> bool:
	if not me.holds.take("axe", self):
		return false
	if arena.coop and not arena.coop.mine(e):
		arena.coop.take(e)
	from = e
	t = 0.0
	e.gear.pulled = self
	e.strike = 9.0
	me.axe = self
	me.limbs.hold_on(fist, "fist")
	me.body.speed += Vector3(-0.2, 0.1, -0.7)
	arena.play("haft_grip")
	return true

# Up off the floor.
func pick_up(lying_axe: Node3D) -> bool:
	if not me.holds.take("axe", self):
		return false
	bites = lying_axe.bites
	loose = true
	t = PULL.out
	began = lying_axe.global_transform
	me.axe = self
	me.limbs.hold_on(fist, "fist")
	me.body.speed.y -= 1.0
	arena.play("axe_unstick")
	return true

# --- For holds.gd ---

func still() -> bool:
	return not broken and (loose or is_instance_valid(from) and from.gear != null and from.health > 0 and minf(from.position.distance_to(me.position), from.pieces[1].node.global_position.distance_to(me.position)) < PULL.far)

# Something stronger needs your hand.
func let_go() -> void:
	me.limbs.lets_go()
	swing = 9.0
	if not loose: # the axe is still in the executioner's head
		if is_instance_valid(from) and from.gear:
			from.gear.pulled = null
		gone()

func gone() -> void:
	me.axe = null
	if look:
		look.queue_free()
		look = null

# Until the player has really cut and put away the axe: first what V does, and once the floor is quiet where the axe goes.
func says() -> String:
	if not loose or t < PULL.over or swing < 1.2 or me.grabs.what not in ["", "throat"]: # what's before you comes first, and there F does something else
		return ""
	if arena.hud.learnt("cuts") < 3:
		return "[V] Cut enemies in half"
	return "[V] Keep V down: into your belt" if arena.hud.learnt("stowed") < 1 and me.grabs.what == "" and arena.near(me.position, 9.0).is_empty() else ""

func more() -> Array:
	return ["each enemy takes a piece out of the blade"] if says().begins_with("[V]") else []

func out() -> bool:
	return me.holds.has("axe")

# V kept down: into the player's belt. Returns whether the axe went there, and not in the middle of a swing.
func stows() -> bool:
	if not loose or not wanted or swing < AGAIN:
		return false
	wanted = false
	loading = 0.0
	owed = false
	if out():
		me.holds.end("axe")
		me.limbs.lets_go()
	arena.play("belt_axe")
	arena.hud.learn.call("stowed")
	return true

# V kept down again: out of the belt.
func draws() -> void:
	wanted = true
	loading = 0.0
	arena.play("belt_free")
	arena.hud.learn.call("drawn")

# Whether V would get the axe into the player's hand: not with an arm in the hand already, or with an arrow.
func can_draw() -> bool:
	return loose and not wanted and me.holds.free_for("axe") and not me.one.arrow() and not me.graft.blow

# Until you've done that once (signs.gd).
func waits() -> String:
	return "[V] Keep V down: take your axe out" if arena.hud.learnt("drawn") < 1 and me.grabs.what == "" and can_draw() else ""

# The player needs both hands to reload the gun in the right hand. Not while the player couldn't begin to reload anyway, or the axe would go in and out
# of your belt as long as you run.
func lends_a_hand() -> void:
	if out() and loose and swing > AGAIN * 0.7 and not busy():
		loading = 0.7
		owed = true
		me.holds.end("axe")
		me.limbs.lets_go()

func busy() -> bool:
	return me.sprinting or me.smith.roped()

# --- Sixty times a second ---

func step(delta: float) -> void:
	t += delta
	swing += delta
	loading -= delta
	if owed and (me.reloading > 0 or me.weapon().ammo >= me.weapon().stats.mag or not me.weapon().reserve):
		owed = false
	if arena.over or me.down:
		if loose:
			drops()
		return
	if not loose:
		if is_instance_valid(from):
			wrench()
		return
	if owed and loading <= 0:
		if busy(): # still running
			return
		loading = 0.3
	if wanted and not out() and loading <= 0 and me.reloading <= 0 and not me.one.arrow() and me.holds.free_for("axe") and not me.suit and me.blow > 0.6:
		me.holds.take("axe", self)
		me.limbs.hold_on(fist, "fist")
		arena.play("haft_catch")
	up = move_toward(up, float(out()), delta / 0.2)
	lag.step(Vector3(me.wrist.at.x, me.wrist.at.y, me.wrist.at.z) * 0.9 + Vector3(me.velocity.y * -0.01, 0, 0), delta)
	var lands: float = SWINGS[which].lands
	if swing >= lands and swing - delta < lands and out():
		arena.ropes.slashed(me.camera.global_position, -me.camera.global_basis.z, REACH)
		strike()

# The axe doesn't want to come.
func wrench() -> void:
	var e := from
	var before := t - get_step()
	if before < PULL.grips and t >= PULL.grips:
		arena.play("axe_stuck")
		me.body.speed += Vector3(0, -0.3, 0.8)
		e.trunk.speed += Vector3(-4, 0, 2)
		arena.spray(head_top(e), Vector3.UP, 0.8)
	if before < PULL.wrench and t >= PULL.wrench:
		arena.play("skull_lever")
		me.body.speed += Vector3(0.1, 0.3, 1.2)
		me.neck.speed += Vector3(-0.6, 0.6, 0.5)
		me.rattle(0.4)
		e.trunk.speed += Vector3(-6, 3, -4)
		arena.spray(head_top(e), (Vector3.UP + me.basis.z * 0.4).normalized(), 1.3)
	if t < PULL.out:
		return
	if not arena.coop:
		comes_out(e)
	elif asked < 0: # a friend may have the axe by the haft as well
		asked = 0.0
		arena.carriers.wants_skull(e.tag)
	else:
		asked += get_step()
		if asked > 0.8: # nobody answers
			comes_out(e)

# Who was first. The other one is left with a handful of skull.
func decided(yours: bool) -> void:
	if loose or not is_instance_valid(from) or not from.gear:
		return
	if yours:
		comes_out(from)
		return
	arena.play("skull_slip")
	arena.spray(head_top(from), Vector3.UP, 1.5)
	me.body.speed += Vector3(0.2, 0.3, 2.2)
	me.neck.speed += Vector3(1.6, 0.5, -0.8)
	me.velocity += me.basis.z * 3
	me.holds.drop("axe")

func get_step() -> float:
	return me.get_physics_process_delta_time()

func head_top(e: Node3D) -> Vector3:
	return e.pieces[1].mesh.global_transform * Vector3(0, 0.18, 0)

func comes_out(e: Node3D) -> void:
	loose = true
	began = e.gear.at_rest()
	from = null
	var head: Dictionary = e.pieces[1]
	var turned: Transform3D = began
	e.gear.takes_off()
	arena.play("skull_splits")
	me.body.speed += Vector3(0, 0.6, 1.8)
	me.neck.speed += Vector3(1.4, -0.4, -0.6)
	me.rattle(0.8)
	arena.spray(head_top(e), (Vector3.UP * 1.2 + me.basis.z * 0.5).normalized(), 3.0)
	arena.stains.bleed(e.pieces[0].mesh, Vector3(0, 0.24, 0), Vector3.UP, 2.5)
	e.sliced = true
	e.spared = 0
	e.doomed = true
	if not head.has("gone"): # the head opens where the blade was
		var off := Gore.cut(head, Plane(turned.basis.x.normalized(), head.mesh.global_position + turned.basis.x.normalized() * 0.03))
		if off:
			Wounds.shatter_piece(e, off, 2)
			Wounds.redraw(e, 1)
	e.hurt(maxi(e.health, 1))

# V.
func hit() -> bool:
	if swing < AGAIN or not loose or t < PULL.over:
		return true
	which = (which + 1) % SWINGS.size() if swing < 1.5 else 0
	swing = 0.0
	me.stamina -= COST
	me.rested = 0
	var way: Vector3 = SWINGS[which].sweep
	me.body.speed += Vector3(-way.x * 0.4, 0.2, 0.5)
	me.torso.speed.y += way.x * 1.6
	me.neck.speed += Vector3(0.4, way.x * 0.5, way.x * 0.5)
	arena.play("axe_arc", null, [1.08, 1.0, 0.91][which])
	return true

func swings() -> bool:
	return swing < AGAIN

# The swing gets there: everybody in front of the player, in the order the blade meets the bodies.
func strike() -> void:
	var way: Vector3 = me.camera.global_basis * SWINGS[which].sweep.normalized()
	var normal: Vector3 = (me.camera.global_basis * SWINGS[which].sweep.normalized().cross(Vector3.FORWARD)).normalized()
	me.body.speed += Vector3(SWINGS[which].sweep.x * 0.7, SWINGS[which].sweep.y * 0.5, -0.9)
	me.torso.speed.y -= SWINGS[which].sweep.x * 2.2
	me.neck.speed += Vector3(-0.7, -SWINGS[which].sweep.x * 0.7, -SWINGS[which].sweep.x * 0.9)
	var there: Array = me.blows.in_front("enemies", REACH).filter(func(e: Node3D) -> bool: return e != me.leech and (e.giant or absf(e.position.y - me.position.y) < 2.2 and reaches(e)))
	there.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.dot(way) < b.position.dot(way))
	var dead: Array = me.blows.in_front("bodies", REACH - 0.5).filter(reaches).slice(0, 2)
	if chop(way, there.is_empty()) and there.is_empty() and not dead:
		return
	for w: Node3D in arena.get_tree().get_nodes_in_group("warheads"):
		if w.position.distance_to(me.position) < 2.2 and w.flat_from(me.position).dot(-me.basis.z) > 0.6 and w.mood == "lies" and SWINGS[which].sweep.y < -0.5:
			w.shot()
	var hit := false
	for e: Node3D in there + dead:
		if hit:
			await me.get_tree().physics_frame # one each step
		if not is_instance_valid(e) or e.is_queued_for_deletion() or arena.over:
			continue
		var plane := Plane(normal, me.blows.blade_through(e) if e.pieces and not e.giant else e.position + Vector3.UP * 0.4)
		if e.health <= 0:
			if e.rising <= 0 and e.pieces.size() < e.own + 6 and e.is_in_group("bodies"):
				e.slice(plane, way)
			hit = true
			continue
		if not hit:
			arena.play("axe_bite", null, 1.14 - bites * 0.029)
			me.rattle(0.5)
		if not hit:
			arena.hud.learn.call("cuts")
		hit = true
		if me.blows.cuts_load(e, normal):
			continue
		cut(e, plane, normal, way)
		bites += 1
		if broken: # by the one before
			return
		if bites >= LASTS:
			breaks(e)
			return
		notch(e)

# Whether there's nothing between the player and the enemy that would stop the axe.
func reaches(e: Node3D) -> bool:
	var chest: Vector3 = me.position + Vector3.UP * 1.35
	var low := 0.35 if e.health <= 0 or e.crawling else 1.0
	return arena.ray(chest, e.position + Vector3.UP * low, Arena.WORLD).is_empty() or arena.ray(chest, e.position + Vector3.UP * 1.6, Arena.WORLD).is_empty() and low == 1.0

# What else is in the axe's way: a door flies off the hinges into anybody behind the door, a crate splits, a window breaks. Stone doesn't, and the player
# feels the stone. nobody: the axe met nobody. Returns whether there was anything.
func chop(way: Vector3, nobody: bool) -> bool:
	var from: Vector3 = me.position + Vector3.UP * 1.35
	var ahead: Vector3 = -me.basis.z
	var done := []
	var stone := {}
	for p: Dictionary in arena.shell.panes if arena.shell else []:
		var off: Vector3 = arena.shell.to_global(p.at) - from
		var far := off.dot(p.out) # panes are wide, so what counts is about where the player would hit a pane, not where the pane's middle is
		if p.broken or far < 0 or far > REACH - 0.3 or ahead.dot(p.out) < 0.5 or absf(off.y) > 1.8:
			continue
		var meets := ahead * far / ahead.dot(p.out)
		if absf((meets - off).dot(p.out.cross(Vector3.UP))) < p.wide / 2 and arena.ray(from, from + meets * 0.93, Arena.WORLD).is_empty():
			arena.shell.break_pane(p.i, ahead)
			done.append("glass")
	for turned: float in [0.0, -0.45, 0.45]:
		var dir := ahead.rotated(Vector3.UP, turned)
		var to := from + dir * REACH * 0.92
		var hit: Dictionary = arena.ray(from, to + Vector3.DOWN * 0.7, Arena.WORLD)
		if not hit:
			continue
		var cell: Vector2i = arena.cell_of(hit.position + dir * 0.12)
		if cell in done:
			continue
		if arena.shell and cell in arena.shell.doors and arena.shell.doors[cell].shut and not arena.shell.doors[cell].broken:
			done.append(cell)
			arena.shell.break_door(cell, dir)
			arena.play("axe_timber", hit.position, 0.88, 3)
			for e in arena.near(arena.shell.doors[cell].node.global_position + dir * 1.0, 1.7):
				if arena.is_ours(e) and e.rising <= 0 and not e.boss and not e.giant:
					arena.hurl(e, dir + Vector3.UP * 0.25, 13, 40)
		elif arena.map.get(cell) == "c":
			done.append(cell)
			arena.smash(cell, dir + way * 0.4)
			arena.play("axe_timber", hit.position, 1.13, 2)
		elif turned == 0 and hit.position.distance_to(from) < 2.1:
			stone = hit
	if stone and nobody and not done:
		rings(stone)
	if done:
		me.rattle(0.5)
		me.kick.speed += Vector3(-0.8, 0, 0.8)
	return not done.is_empty() or not stone.is_empty() and nobody

# Off stone, right up into your elbow.
func rings(hit: Dictionary) -> void:
	if arena.worm.shot(hit.collider, hit.position, 260, -me.camera.global_basis.z):
		return
	arena.wears_down(hit.collider, hit.position, 80)
	arena.play("axe_stone", hit.position, 1.16 - bites * 0.021, 3)
	var sparks = arena.burst(hit.position + hit.normal * 0.05, Color("ffd890"), 34, 0.045)
	sparks.direction = hit.normal
	sparks.spread = 60
	sparks.fastest = 11
	var dust = arena.burst(hit.position + hit.normal * 0.1, Color("8a857c"), 12, 0.13)
	dust.direction = hit.normal
	dust.fastest = 3
	dust.life = 0.8
	dust.shrinks = true
	arena.mark(hit.position + hit.normal * 0.01, hit.normal, 0.5, Arena.SOOT)
	me.rattle(0.7)
	me.body.speed += Vector3(0, 0, 1.6)
	me.wrist.speed += Vector3(2.5, 2.0, 1.5)
	lag.speed += Vector3(9, 5, 7)
	bites += 1
	if bites >= LASTS:
		breaks(null)
	else:
		notch(null)

func cut(e: Node3D, plane: Plane, normal: Vector3, way: Vector3) -> void:
	arena.hud.hit_marker(false)
	arena.play("axe_through", null, randf_range(1.0, 1.14) - bites * 0.025)
	if e.giant or e.boss or e.slams or e.kind == "gargoyle" and e.crust > 0:
		if e.giant:
			e.bash(me.position)
		e.hurt(int(HEAVY * sqrt(e.toughness(maxi(arena.wave, 1)))))
		if e.health > 0 and not e.giant:
			e.gash(plane, way)
			e.stagger(way, 14)
		return
	if e.pieces.size() < 11: # a crow, or a parasite out of a host
		e.halve(plane.project(e.position) - e.position, normal, way, 9999, 6.0)
		return
	e.sliced = true
	e.spared = 0
	e.doomed = true
	e.hurt(maxi(e.health, 1))
	if e.health > 0:
		return
	if e.rising <= 0 and e.is_in_group("bodies"):
		e.slice(plane, way)
		if e.parts:
			for b: RigidBody3D in e.parts:
				b.linear_velocity += way * randf_range(1.5, 4)
	elif e.rising > 0 and not e.pieces[1].has("gone"):
		e.sever(1, way * 4 + Vector3.UP * 5)

# A piece of the blade stays in the body.
func notch(e: Node3D) -> void:
	if look:
		look.get_node("blade").mesh = worn(bites)
	arena.play("blade_shard", null, 1.2 - bites * 0.036, 2 - bites * 0.8)
	var sparks = arena.burst(at * HEAD_AT, Color("ffd890"), 5, 0.018)
	sparks.fastest = 5
	if is_instance_valid(e):
		var bit = arena.burst(e.middle(), STEEL, 3, 0.05)
		bit.fastest = 5
		bit.life = 0.9

# What's left of the blade stays in the last body, and the player is holding a stick.
func breaks(e: Node3D) -> void:
	broken = true
	arena.play("axe_breaks")
	me.body.speed += Vector3(0.3, -0.3, -0.8)
	me.wrist.speed += Vector3(-1, 1.5, 1)
	var splinters = arena.burst(at * Vector3(0, 0.4, 0), Color("a07a4c"), 26, 0.05)
	splinters.fastest = 7
	splinters.life = 0.9
	if is_instance_valid(e) and e.pieces.size() >= 11 and not e.giant and not e.pieces[0].has("gone"):
		var stays := Arena.shown(worn(LASTS - 1), Arena.coat)
		e.pieces[0].mesh.add_child(stays)
		stays.position = Vector3(0.05, 0.02, -0.2)
		stays.rotation = Vector3(0.4, 0.6, 1.2)
	if look: # and the stick goes after the blade
		look.get_node("blade").hide()
		arena.toss(look.get_node("haft"), me.basis * Vector3(-1.5, 2.4, -2.6) + me.velocity, "haft_floor")
	me.holds.end("axe")
	me.limbs.lets_go()
	gone()

# The player is dead, and the axe lies there.
func drops() -> void:
	var was := look.global_transform if look and look.visible else Transform3D(Basis(), me.position + Vector3.UP)
	me.holds.end("axe")
	me.limbs.lets_go()
	arena.carriers.lays("axe", was, me.basis * Vector3(-1, 1.5, -1.5), bites)
	gone()

# --- Where the axe is ---

static func turned(way: Vector3, edge: Vector3) -> Basis:
	var y := way.normalized()
	var z := -(edge - y * edge.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

# From the last pose to the next: where your fist is, the haft, the edge.
func pose() -> Transform3D:
	var bob := Vector3(cos(me.bob) * 0.02, absf(sin(me.bob)) * 0.02, 0) * minf(me.pace, 1.4)
	var rest := Transform3D(turned(REST[1], REST[2]), REST[0] + bob)
	if me.dash > 0: # the head of the axe is the heaviest part, and comes a little after the fist: up to the shoulder behind, and down in front
		var goes := Basis(Vector3.BACK, me.pumps() * -0.2) * Basis(Vector3.RIGHT, me.pumps(0.8) * -0.24)
		rest = rest.interpolate_with(Transform3D(goes * turned(Vector3(-0.22, 0.66, -0.72), REST[2]), Vector3(-0.42, -0.52, -0.48) + bob + me.PUMPS * me.pumps()), smoothstep(0, 1, me.dash))
	rest.origin = me.fall.wards(rest.origin + me.arms.at * 1.2)
	rest.basis = Basis.from_euler(lag.at) * rest.basis.slerp(turned(Vector3(0.4, 0.95, -0.1), REST[2]), me.fall.warding()) # upright against the light, or the haft would end right before the player's eyes
	if swing >= AGAIN + 0.1:
		return rest
	var keys: Array = SWINGS[which].keys
	var before := rest
	var began_at := 0.0
	for i in keys.size():
		var key: Array = keys[i]
		var here := Transform3D(turned(key[2], key[3]), key[1])
		if swing < key[0]:
			var u := inverse_lerp(began_at, key[0], swing)
			return before.interpolate_with(here, smoothstep(0, 1, u) if i == 0 else u)
		before = here
		began_at = key[0]
	return before.interpolate_with(rest, smoothstep(0, 1, inverse_lerp(began_at, AGAIN + 0.1, swing)))

# Every frame, before your arms are drawn.
func draw_at() -> void:
	if not look:
		look = model(bites)
		look.top_level = true
		look.add_child(Trail.of_blade(look, EDGE, me.camera, swings))
		arena.game.add_child(look)
	if not loose: # the axe is in the executioner's head, and the player's fist is on the haft
		look.hide()
		if is_instance_valid(from) and from.gear:
			at = from.gear.at_rest()
			hold_at = clampf((at.affine_inverse() * (me.camera.global_transform * Vector3(-0.2, -0.05, -0.3))).y, -0.2, 0.42) # wherever on the haft the player gets to
		return
	hold_at = lerpf(hold_at, 0.0, 0.12)
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var there := eyes * pose()
	if up < 1 and t > PULL.over:
		there = (eyes * Transform3D(turned(BELT[1], BELT[2]), BELT[0])).interpolate_with(there, smoothstep(0, 1, up))
	if t < PULL.over: # out, up over your shoulder, and then into your hand
		var u := smoothstep(0, 1, inverse_lerp(PULL.out, PULL.over, t))
		there = Transform3D(began.basis.orthonormalized(), began.origin).interpolate_with(there, u)
		there.origin += Vector3.UP * sin(u * PI) * 0.22
	at = there
	look.visible = up > 0.02 and not me.suit
	look.global_transform = at

# The player's fist is round the haft, and the back of the fist is to the player's elbow.
func fist() -> Transform3D:
	var y := at.basis.y.normalized()
	var here := at.origin + y * hold_at
	var elbow: Vector3 = me.limbs.fold(-1, here, (me.camera.global_basis * Vector3(-0.35, -0.5, 1)).normalized())[1]
	var back := elbow - here
	back = (back - y * back.dot(y))
	back = back.normalized() if back.length() > 0.03 else me.camera.global_basis.z
	return Transform3D(Basis(y.cross(back), y, back), here)

# --- One that lies about ---

# The axe comes down turning over and over, and stands there with the blade in the floor.
class Lying extends Node3D:
	const FALLS := 14.0
	var arena: Node3D
	var id := 0
	var bites := 0
	var speed := Vector3.ZERO
	var spin := Vector3.ZERO
	var stuck := false
	var gleam := OmniLight3D.new()
	var t := 0.0

	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES

	func _ready() -> void:
		add_to_group("axes")
		var axe_look := Self.model(bites)
		axe_look.name = "look"
		add_child(axe_look)
		gleam.light_color = Color("bcdcff")
		gleam.omni_range = 3.2
		gleam.light_energy = 1.6
		gleam.position = Vector3(0, 0.2, -0.3)
		add_child(gleam)
		if not spin:
			spin = Vector3(randf_range(-11, -7), randf_range(-1, 1), randf_range(-2, 2))

	func _physics_process(delta: float) -> void:
		t += delta
		gleam.light_energy = 1.3 + 0.6 * sin(t * 2.4)
		if stuck and int(t * 60) % 6 == 0 and not holds():
			stuck = false
			speed = Vector3(randfn(0, 0.5), 0.5, randfn(0, 0.5))
			spin = Vector3(randfn(0, 1.5), randfn(0, 0.6), randfn(0, 1.5))
		if stuck:
			return
		speed.y -= FALLS * delta
		if spin.length() > 0.01:
			global_basis = Basis(spin.normalized(), spin.length() * delta) * global_basis
		var to := global_position + speed * delta
		var hit: Dictionary = arena.ray(global_position, to + speed.normalized() * 0.25, Arena.SOLID)
		if hit and hit.normal.y > 0.6:
			sticks(hit.position)
		elif hit:
			speed = speed.bounce(hit.normal) * 0.3
			arena.play("axe_stone", global_position, 1.2, -3)
		else:
			global_position = to
		if global_position.y < arena.floor_y(maxi(arena.wave, 1)) - 30:
			arena.carriers.gone(self)
			queue_free()

	# Whether what the axe stands in is still there: crates break, and bosses tear holes in the roof.
	func holds() -> bool:
		var tip := global_transform * (HEAD_AT + Vector3(0, 0.02, -0.08))
		return not arena.ray(tip + Vector3.UP * 0.35, tip + Vector3.DOWN * 0.3, Arena.SOLID).is_empty()

	# A player has the axe now. yours: the player at this machine.
	func taken(yours: bool) -> void:
		arena.carriers.gone(self)
		if yours and not Self.new(arena.player).pick_up(self): # the leader's yes took a moment, and by now an enemy has grabbed the player: the axe falls back, or nobody would have the axe
			arena.carriers.lays("axe", global_transform, Vector3(randfn(0, 0.5), 2.5, randfn(0, 0.5)), bites)
		queue_free()

	func sticks(at: Vector3) -> void:
		stuck = true
		var aside := Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized()
		var leans := (Vector3.DOWN * 1.0 + aside * 0.42).normalized()
		global_basis = Self.turned(leans, Vector3.DOWN + aside * 0.4)
		global_position = at - global_basis * (HEAD_AT + Vector3(0, 0.02, -0.08))
		speed = Vector3.ZERO
		arena.play("axe_planted", at)
		arena.only_here(func() -> void:
			var sparks = arena.burst(at, Color("ffd890"), 18, 0.04)
			sparks.fastest = 7
			var dust = arena.burst(at, Color("6f675b"), 9, 0.14)
			dust.direction = Vector3.UP
			dust.life = 0.8
			dust.shrinks = true)

const Self := preload("res://game/axe.gd")
