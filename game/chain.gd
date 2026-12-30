extends MultiMeshInstance3D
# The burial chain between two arrows of the LONG GOODBYE II. The arrows fly without the chain's help (arrow.gd). This script makes the arrows, pulls the arrows
# apart until the chain is taut, and trails behind the arrows as a rope of POINTS that the links are drawn along. The chain cuts every enemy the chain goes through,
# and once both arrows are stuck the chain stays there as a trap.

const Arena := preload("res://game/arena.gd")
const Arrow := preload("res://game/arrow.gd")
const POINTS := 15
const FEW := [0, 3, 7, 11, 14] # enough points to find out what the chain touches
const LINK := 0.24 # from one link to the next
const FAST := [24.0, 46.0] # m/s, barely drawn and all the way. The same for the next constants:
const WIDE := [1.8, 5.2] # metres
const SCRAPES := [-3.0, 16.0] # metres the chain's arrows go on along a wall before the arrows bite. None at all below zero
const CUTS := [3, 14] # how many enemies the chain goes through before the chain breaks
const APART := 18.0 # m/s the arrows move away from each other
const HANGS := 14.0 # seconds
const LEAST := 5 # as a trap the chain takes at least this many more
const CUTTING := 9.0 # m/s: a slower chain only trips enemies
const RUNS := 3.0 # and the same for enemies running into the chain
const MOST := 5 # at once

static var links := {} # one mesh for each colour

var arena: Node3D
var stats: Dictionary
var power := 1.0
var way := Vector3.FORWARD # the chain flies
var across := Vector3.RIGHT # from the first arrow to the second
var ends: Array[Node3D] = []
var ground := 0.0
var at := PackedVector3Array() # each point now, and a step ago
var was := PackedVector3Array()
var drift := Vector3.ZERO # how far the whole chain moved in the last step, while the chain flies
var longest := 0.0
var long := 0.3 # how much of the chain is out
var scrape := 0.0
var left := 0 # how many more
var spared := {} # zombie: until when, so the zombie isn't caught twice at once
var walls: Array[Plane] = [] # what the chain's arrows are stuck in
var snag := -1 # the point caught on a corner
var snag_at := Vector3.ZERO
var broken := -1 # the point where the chain broke
var yanked := false
var age := 0.0
var ends_at := INF
var hung := false
var calm := 0 # steps since the chain moved
var light: OmniLight3D
var from_friend := false # a friend's: the chain only shows here, and the friend's machine says when the chain breaks

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func launch(gun: Dictionary, from: Vector3) -> void:
	longest = lerpf(WIDE[0], WIDE[1], power)
	scrape = lerpf(SCRAPES[0], SCRAPES[1], power)
	left = roundi(lerpf(CUTS[0], CUTS[1], power))
	ground = arena.floor_y(arena.wave)
	for side: int in [-1, 1]:
		var a := Arrow.new()
		a.arena = arena
		a.gun = gun
		a.stats = stats
		a.chain = self
		a.from_friend = from_friend
		a.velocity = way * lerpf(FAST[0], FAST[1], power) + Vector3.UP * 0.9
		a.position = from + across * side * 0.12
		a.hide()
		arena.game.add_child(a)
		a.look_at(a.position + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
		ends.append(a)
	arena.game.move_child(self, -1) # so the chain moves after the chain's arrows
	at.resize(POINTS)
	for i in POINTS:
		at[i] = tip(0).lerp(tip(1), i / (POINTS - 1.0))
	was = at.duplicate()
	multimesh = copies(int(longest * 1.15 / LINK) + 2, Color(stats.glow))
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var old := get_tree().get_nodes_in_group("chains").filter(func(c) -> bool: return c.broken < 0)
	if old.size() >= MOST:
		old[0].snap(POINTS / 2)
	add_to_group("chains")
	if get_tree().get_node_count_in_group("flashes") < 4: # lights cost a lot
		light = OmniLight3D.new()
		light.light_color = Color(stats.glow)
		light.light_energy = 0.1 # until the chain is away from the player's hands
		light.omni_range = 7
		light.position = from
		light.add_to_group("flashes")
		add_child(light)
	hide()
	arena.play("unspool", from, 1.0, 3)

# One link, as long as z: glowing iron, dark at both ends.
static func link(glow: Color) -> Mesh:
	if glow not in links:
		var root := Node3D.new()
		for side: int in [-1, 1]:
			root.add_child(Arena.mesh_box(Vector3(0.055, 0.055, 0.33), Arena.glow(glow, 1.7), Vector3(side * 0.07, 0, 0)))
			root.add_child(Arena.mesh_box(Vector3(0.196, 0.066, 0.066), Arena.matte(Color("3a2a26")), Vector3(0, 0, side * 0.14)))
		links[glow] = Arena.merge(root).mesh
		root.free()
	return links[glow]

static func copies(many: int, glow: Color) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = link(glow)
	m.instance_count = many
	m.set_instance_transform(0, Transform3D()) # or the game waits for the graphics chip as soon as the links glide (notes/glide.md)
	return m

# Where the chain is tied to an arrow, or null once the arrow is gone.
func tip(i: int) -> Variant:
	return ends[i].to_global(Vector3(0, 0, 0.36)) if is_instance_valid(ends[i]) and not ends[i].is_queued_for_deletion() else null

func _physics_process(delta: float) -> void:
	age += delta
	var before := at.duplicate()
	var tips := [tip(0), tip(1)]
	if age > ends_at or tips == [null, null]:
		crumble()
		return
	var flies := [0, 1].map(func(i: int) -> bool: return tips[i] != null and not ends[i].stuck)
	var flown := drift != Vector3.ZERO or age <= delta
	if flies == [true, true] and snag < 0 and broken < 0:
		steer(tips)
	elif flown: # the chain keeps some of that speed
		for i in POINTS:
			was[i] -= drift * 0.4
		drift = Vector3.ZERO
	if broken < 0:
		for i in 2:
			if flies[i]:
				leash(i, tips)
		if null in tips: # an arrow went over the edge, or with a body
			ends_at = minf(ends_at, age + 1.2)
		elif flies == [false, false]:
			hang(tips, delta)
		elif not flown:
			ends_at = minf(ends_at, age + 2.5)
	if calm < 20:
		move(tips, delta)
		show_links()
		if age > 0.02 and not visible: # in the first step the chain would fill the view
			show()
			for end in ends:
				if is_instance_valid(end):
					end.show()
	if broken < 0 and not arena.over and not from_friend:
		var fast := 0.0
		for k: int in FEW:
			fast = maxf(fast, at[k].distance_to(before[k]) / delta)
		if fast > CUTTING:
			sweep(before, ceili(fast * delta / 0.4))
		elif hung and not null in tips:
			trap(delta)
	if light:
		light.position = at[POINTS / 2]
		light.light_energy = move_toward(light.light_energy, 6.0 if drift else 0.0, delta * (30 if drift else 10))
		if light.light_energy == 0:
			light.queue_free()
			light = null

# --- In the air ---

# Both arrows are in the air: the arrows move apart until the chain is taut, and neither arrow leaves the other behind.
func steer(tips: Array) -> void:
	var gap: float = tips[0].distance_to(tips[1])
	var ahead: float = minf(ends[0].velocity.dot(way), ends[1].velocity.dot(way))
	for i in 2:
		var out := across * (i * 2 - 1)
		var v: Vector3 = ends[i].velocity
		ends[i].velocity = v + way * (ahead - v.dot(way)) + out * ((APART if gap < longest else 0.0) - v.dot(out))
	long = clampf(gap * 1.12 + 0.1, long, longest * 1.1)
	drift = (tips[0] + tips[1]) / 2 - (at[0] + at[-1]) / 2
	for i in POINTS: # the whole rope goes with the arrows, and hangs back in the wind
		at[i] += drift
		was[i] += drift
	if gap < 0.7:
		return
	for k: int in FEW.slice(1, -1): # a corner or a column between the arrows
		var hit: Dictionary = arena.ray(at[k] - drift, at[k] + way * 0.1, Arena.WORLD)
		if hit and hit.normal.dot(way) < -0.4:
			snag = k
			snag_at = hit.position + hit.normal * 0.04
			arena.play("snag", snag_at, 0.6, 5)
			sparks(snag_at, hit.normal, 24)
			return

# An arrow meets a wall. Whether the arrow only scrapes along the wall.
func glances(arrow: Node3D, hit: Dictionary, dir: Vector3) -> bool:
	if scrape <= 0 or snag >= 0 or not drift or dir.dot(hit.normal) < -0.5:
		return false
	var on: Vector3 = way.slide(hit.normal).normalized() # straight on, or the middle wouldn't go where you aimed
	var step: float = arrow.velocity.length() * get_physics_process_delta_time()
	scrape -= step
	arrow.velocity = on * arrow.velocity.length()
	step -= arrow.position.distance_to(hit.end)
	arrow.position = hit.end + hit.normal * 0.05
	if step > 0 and not arena.ray(arrow.position, arrow.position + on * step, Arena.WORLD):
		arrow.position += on * step
	sparks(hit.end, hit.normal - dir * 0.6, 7)
	arena.play("ricochet", hit.end, 1.7, -4)
	return true

# An arrow is stuck.
func bites(hit: Dictionary) -> void:
	scrape = 0 # the other arrow won't go on without the stuck arrow
	if hit.has("normal"):
		walls.append(Plane(hit.normal, hit.position))
		sparks(hit.position, hit.normal, 18)
		arena.play("snag", hit.position, 0.7, 4)

# The other end is stuck, or the middle is: this arrow can only swing around that.
func leash(i: int, tips: Array) -> void:
	var from: Variant = snag_at if snag >= 0 else tips[1 - i] if tips[1 - i] != null and ends[1 - i].stuck else null
	if from == null:
		return
	var reach := longest * (1.0 if snag < 0 else absf(i * (POINTS - 1) - snag) / (POINTS - 1))
	var off: Vector3 = tips[i] - from
	if off.length() <= reach:
		return
	var out := off.normalized()
	ends[i].position -= out * (off.length() - reach)
	tips[i] = tip(i)
	var pull: float = ends[i].velocity.dot(out)
	if pull <= 0:
		return
	ends[i].velocity -= out * pull
	if snag < 0 and not yanked and pull > 6 and not from_friend: # the enemy the other arrow is stuck in goes along
		yanked = true
		var e = ends[1 - i].stuck_in
		if is_instance_valid(e) and e is Arena.Enemy:
			arena.play("snag", from, 0.6, 5)
			if e.parts:
				e.shove(out * 9 + Vector3.UP * 3)
			else:
				arena.later.append([e.get_instance_id(), "launch", [out, 12]])

# The rope: every point goes on as before, is pulled by the wind or the point's weight, and stays with the neighbouring points.
func move(tips: Array, delta: float) -> void:
	var pull := (Vector3.DOWN * 16 if not drift else way * -60 + Vector3.DOWN * 5) * delta * delta
	var keeps := 0.9 if drift else 0.97 if hung else 0.985
	var p := at
	var moved := 0.0
	for i in POINTS:
		var now := p[i]
		p[i] = now + (now - was[i]) * keeps + pull
		was[i] = now
	var part := long / (POINTS - 1)
	for times in 5:
		if tips[0] != null:
			p[0] = tips[0]
		if tips[1] != null:
			p[-1] = tips[1]
		if snag >= 0:
			p[snag] = snag_at
		for k in POINTS - 1:
			var i := k if times % 2 else POINTS - 2 - k # from both ends in turn
			var off := p[i + 1] - p[i]
			var far := off.length()
			if far > part and i != broken:
				off *= (1 - part / far) / 2
				p[i] += off
				p[i + 1] -= off
	if tips[0] != null:
		p[0] = tips[0]
	if tips[1] != null:
		p[-1] = tips[1]
	for i in range(1, POINTS - 1):
		if hung: # no point of the rope ends up in a wall
			for wall in walls:
				var deep := wall.distance_to(p[i]) - 0.05
				if deep < 0 and deep > -1.5:
					p[i] -= wall.normal * deep
		elif not drift and arena.map.get(arena.cell_of(p[i])) == "#" and p[i].y < ground + Arena.WALL_H:
			p[i] = Vector3(was[i].x, p[i].y, was[i].z)
		if p[i].y < ground + 0.04 and p[i].y > ground - 0.6 and arena.is_roof(p[i]):
			p[i].y = ground + 0.04
		moved = maxf(moved, p[i].distance_squared_to(was[i]))
	calm = calm + 1 if hung and moved < 4e-6 else 0
	at = p

func show_links() -> void:
	var many := clampi(int(long / LINK), 3, multimesh.instance_count)
	var had := multimesh.visible_instance_count
	multimesh.visible_instance_count = many
	for k in many:
		var along := (k + 0.5) / many * (POINTS - 1)
		var i := int(along)
		var off := at[i + 1] - at[i]
		if i == broken or off.length_squared() < 1e-8:
			multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), at[i]))
			continue
		var turned := Basis.looking_at(off, Vector3.UP if absf(off.y) < off.length() * 0.95 else Vector3.RIGHT)
		multimesh.set_instance_transform(k, Transform3D(turned * Basis(Vector3.BACK, PI / 2 * (k % 2) + 0.4), at[i] + off * (along - i)))
		if k >= had: # a link that has just come out
			multimesh.reset_instance_physics_interpolation(k)

# --- What the chain does to enemies ---

# The middle of an enemy's body as a line, and how thick the body is around that line: [from, to, radius].
static func spine(e: Node3D) -> Array:
	if e.parts:
		var b: RigidBody3D = e.parts[0]
		return [b.position - b.basis.y * 0.7, b.position + b.basis.y * 0.5, 0.35]
	var shape: Shape3D = e.hull.shape
	var up := Vector3.ZERO
	if shape is CapsuleShape3D:
		up = e.hull.global_basis.y.normalized() * (shape.height / 2 - shape.radius * 0.5)
	return [e.hull.global_position - up, e.hull.global_position + up, shape.radius * 0.85]

# Where a rope touches an enemy: [where on the rope, where on the enemy, which part of the rope, which point is near], or nothing.
func touches(rope: PackedVector3Array, e: Node3D) -> Array:
	var line := spine(e)
	for n in FEW.size() - 1:
		var a := rope[FEW[n]]
		var b := rope[FEW[n + 1]]
		var near := Geometry3D.get_closest_points_between_segments(a, b, line[0], line[1])
		if near[0].distance_squared_to(near[1]) < line[2] * line[2]:
			return [near[0], near[1], b - a, roundi(lerpf(FEW[n], FEW[n + 1], clampf(near[0].distance_to(a) / maxf(a.distance_to(b), 0.01), 0, 1)))]
	return []

# Every enemy the chain passed through in this step, in small steps, or the chain would jump over enemies.
func sweep(before: PackedVector3Array, times: int) -> void:
	var ropes := []
	for t in range(1, times + 1):
		var rope := before.duplicate()
		for k: int in FEW:
			rope[k] = before[k].lerp(at[k], float(t) / times)
		ropes.append(rope)
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies"):
		if spared.get(e, 0.0) > age or Geometry3D.get_closest_point_to_segment(e.position + Vector3.UP, at[0], at[-1]).distance_to(e.position + Vector3.UP) > 2.8:
			continue
		for rope: PackedVector3Array in ropes:
			var hit := touches(rope, e)
			if hit:
				var going := at[hit[3]] - before[hit[3]]
				cut(e, hit, going.normalized(), going.length() * 60)
				break
		if broken >= 0:
			return

func cut(e: Node3D, hit: Array, going: Vector3, fast: float) -> void:
	spared[e] = age + 1.5
	var normal: Vector3 = hit[2].cross(going).normalized()
	if normal == Vector3.ZERO:
		normal = Vector3.UP
	var where: Vector3 = hit[0].lerp(hit[1], 0.4)
	if e.health > 0:
		arena.spray(where, (going + Vector3.UP * 0.3).normalized(), 2.0)
		arena.play("wire_cut", where, randf_range(0.9, 1.1), 2)
		arena.hud.hit_marker(false)
		e.stagger(going, 6)
		drag(hit[3], going * -0.22)
		if e.kind != "crow": # a crow is too small to count
			left -= 3 if e.boss or e.kind == "brute" else 1
	# The enemy comes apart as soon as there's time: one body for each step, in the order the enemies were hit.
	arena.later.append([e.get_instance_id(), "halve", [where - e.position, normal, going, stats.damage, fast]])
	if left <= 0:
		snap(hit[3])

# Pulls at the rope around one of the rope's points.
func drag(point: int, by: Vector3) -> void:
	calm = 0
	for i in POINTS:
		was[i] -= by * maxf(1 - absf(i - point) / 4.0, 0)

# --- Stretched between two walls ---

func hang(tips: Array, delta: float) -> void:
	var gap: float = tips[0].distance_to(tips[1])
	if not hung:
		hung = true
		left = maxi(left, LEAST)
		snag = -1
		ends_at = age + HANGS
	if calm < 20: # the chain draws tight, but not all the way
		long = move_toward(long, gap * 1.06 + 0.02, delta * 5)
	for i in 2:
		var e = ends[i].stuck_in # an enemy on a chain gets no further than the chain reaches
		if not is_instance_valid(e) or not e is Arena.Enemy or from_friend:
			continue
		calm = 0
		ends_at = minf(ends_at, age + 4)
		var far := gap - longest
		if far <= 0:
			continue
		var back: Vector3 = (tips[1 - i] - tips[i]).normalized()
		if e.boss or e.kind == "brute":
			snap(i * (POINTS - 2))
			return
		if e.parts:
			e.parts[0].linear_velocity += back * minf(far * 8, 3)
		else:
			e.move_and_collide(Vector3(back.x, 0, back.z) * far)

func trap(delta: float) -> void:
	var mid := (at[0] + at[-1]) / 2
	var me = arena.player
	if me.velocity.length() > 1: # the chain rattles when the player goes through the chain
		var by := Geometry3D.get_closest_point_to_segment(me.position + Vector3.UP, at[0], at[-1])
		if by.distance_to(me.position + Vector3.UP) < 0.7:
			drag(roundi(by.distance_to(at[0]) / maxf(at[0].distance_to(at[-1]), 0.1) * (POINTS - 1)), me.velocity * delta * 0.3)
	for e in get_tree().get_nodes_in_group("enemies"):
		if spared.get(e, 0.0) > age or e.rising > 0 or e.position.distance_to(mid) > longest / 2 + 2 or e in [ends[0].stuck_in, ends[1].stuck_in]:
			continue
		var hit := touches(at, e)
		if not hit or hit[0].y < e.position.y + 0.12: # the enemy steps over a chain that low
			continue
		var pace := Vector3(e.velocity.x, 0, e.velocity.z)
		if pace.length() < 0.5 and not e.parts:
			continue
		var strong: bool = e.boss or e.kind == "brute"
		if strong or pace.length() > RUNS or e.parts or e.kind in ["crow", "leech"]:
			cut(e, hit, pace.normalized() if pace else -e.basis.z, 6.0)
			drag(hit[3], pace * delta * 0.8)
			if strong and broken < 0: # and through the chain
				snap(hit[3])
		else:
			spared[e] = age + 1.8
			left -= 1
			arena.play("snag", hit[0], 0.8, 4)
			arena.spray(hit[0], -pace.normalized(), 0.7)
			sparks(hit[0], Vector3.UP, 10)
			drag(hit[3], pace.normalized() * 0.16)
			arena.later.append([e.get_instance_id(), "trip_on", [pace.normalized(), stats.damage / 5]])
			if left <= 0:
				snap(hit[3])
		if broken >= 0:
			return

# --- The end of the chain ---

func snap(point: int) -> void:
	if arena.coop and not from_friend:
		arena.coop.net.tell("snapped", [point])
	broken = clampi(point, 1, POINTS - 3)
	calm = 0
	ends_at = age + 1.3
	drag(broken, Vector3.UP * 0.12)
	sparks(at[broken], Vector3.UP, 40)
	arena.play("chain_snap", at[broken], 0.93, 4)

func crumble() -> void:
	for i in range(0, POINTS, 2):
		sparks(at[i], Vector3.UP, 5)
		if not from_friend:
			arena.burst(at[i], Color("3a2a26"), 5, 0.07)
	queue_free()

func sparks(where: Vector3, dir: Vector3, many: int) -> void:
	if from_friend: # the sparks come over the line
		return
	var b = arena.burst(where, Color(stats.glow).lerp(Color("ffe08a"), 0.4), many)
	b.direction = dir.normalized()
	b.spread = 55
	b.slowest = 2
	b.fastest = 9
	b.life = 0.45
