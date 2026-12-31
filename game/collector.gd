extends Node3D
# THE COLLECTOR (issue 84, number 25). A player who stays too long on a floor hears three knocks from below. Then the stones over the old stairs open, and a tall figure in a black coat comes up, very slowly.
# Nothing kills the Collector (collector_body.gd). A touch takes half of the money, then an upgrade, then the gun in the player's hand, and at last the player. Over the edge with the Collector, and everything taken on this
# floor falls out of the coat, and the floor has two quiet minutes. Or the player goes up: the Collector never stands on the stairs, and stays behind when the stairs close.
# No floor ever waits for the Collector: the Collector is in no count and in no list of enemies.
# With friends the machine of the player who leads decides when the Collector comes and where the Collector walks. Which player the hand has touched, every machine finds out for the player at that machine.
#   ""      nobody is here, and `left` runs
#   knocks  three knocks from below
#   opens   the stones swing up, and the Collector climbs out
#   here

const Body := preload("res://game/collector_body.gd")
const Tint := preload("res://game/tint.gd")
const Wreck := preload("res://game/wreck.gd")
const FROM := 4 # the first floor that the Collector comes to
const AFTER := 120.0 # seconds that a cleared floor belongs to the player
const FIGHT := 150.0 # and a fight, and so many more for each enemy, and for a job
const EACH := 6.0
const JOB := 90.0
const KNOCKS := 9.0 # seconds from the first of three knocks to the open stones
const OPENS := 2.2 # seconds that the stones need
const QUIET := 120.0 # after the fall
const HOLE := Vector2(1.9, 2.5)
const PRINTS := 150 # shards of frost on the floor, five to a footstep
const THAWS := 14.0 # seconds
const STEPS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, shadows_disabled;
uniform float lit = 0.0;
varying vec3 at;
varying vec3 eye;
void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
void fragment() { // steep steps down between two walls, worked out from where the player's eyes are: from the front edge (z -1.25) down to the back
	vec3 d = normalize(at - eye);
	float slope = 1.16;
	float wall = (sign(d.x) * 0.95 - at.x) / (d.x + sign(d.x) * 0.0001);
	float back = d.z > 0.0001 ? (1.25 - at.z) / d.z : 1000.0;
	float run = -(at.y + slope * (at.z + 1.25)) / (d.y + slope * d.z);
	float stairs = run > 0.0 ? run : 1000.0;
	float far = min(min(wall, back), stairs);
	vec3 p = at + d * far;
	float down = max(-p.y, 0.0);
	vec3 stone = vec3(0.23, 0.215, 0.19);
	if (stairs <= far + 0.0001) {
		float n = p.z / 0.25;
		stone *= mix(0.35, 1.15, smoothstep(0.0, 0.5, fract(n))) * (0.8 + 0.4 * hash(floor(vec2(p.x * 9.0, n))));
	} else {
		vec2 brick = vec2(p.z + p.x, p.y) * vec2(2.6, 4.5);
		brick.x += floor(brick.y) * 0.5;
		vec2 seam = abs(fract(brick) - 0.5);
		stone *= (0.55 + 0.5 * hash(floor(brick))) * (max(seam.x * 1.02, seam.y) > 0.45 ? 0.35 : 0.8);
	}
	vec3 cold = vec3(0.62, 0.82, 0.55) * lit * 0.5 * smoothstep(0.4, 2.6, down);
	ALBEDO = stone * exp(-down * 1.5) * 0.55 + stone * cold;
	ALBEDO = to_light(ALBEDO);
}
"""
static var steps_look: ShaderMaterial

var arena: Node3D
var figure: Body
var stage := ""
var t := 0.0 # seconds in that stage
var left := INF # seconds until the first knock. INF: never on this floor
var cleared := false
var knocked := 0
var dusty := 0.0 # the Collector has been down in the street, and comes back grey
var hole := {} # where the Collector comes out: at, way, and what the player sees of the hole
var next_word := 0.0 # seconds until the friends hear again where the Collector is
var prey_at := Vector3.INF
var took := [] # what the Collector has of the player at this machine: ["money", how much], ["upgrade", which], ["gun", the gun]
var touches := 0
var shrugged := 0.0
var prints: MultiMeshInstance3D
var frost := [] # [where, since when]
var newest := 0
var thaws := 0.0

func _init() -> void:
	name = "collector"

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func tells(what: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("collector", [arena.wave] + what)

# --- When ---

# A floor begins (`given` in arena.gd). Never on a floor with a boss, never while the floor hangs from a crane, and never on the first floors.
func begin() -> void:
	stops()
	dusty = 0.0
	cleared = false
	if arena.wave >= FROM and arena.wave % arena.BOSS_EVERY != 0 and not arena.crane and not arena.rift and not arena.is_dark(): # on a floor that splits everybody has to wait for the wind
		left = FIGHT + EACH * arena.to_spawn + (JOB if arena.goal else 0.0)

# The player is on another floor. A Collector who is here stays behind, and is gone when the stairs have closed.
func stops() -> void:
	left = INF
	stage = ""
	took.clear() # what the Collector had is gone for good
	touches = 0
	if hole:
		closes()
	if is_instance_valid(figure):
		if is_instance_valid(arena.leaving) and figure.mode in ["walks", "reaches", "leans"]:
			figure.turns_to("stays")
			var gone := figure.create_tween()
			gone.tween_callback(figure.queue_free).set_delay(arena.SEAL_TIME + 0.4)
		else:
			figure.queue_free()
	figure = null

func _physics_process(delta: float) -> void:
	t += delta
	shrugged -= delta
	melts(delta)
	if arena.collapse or arena.freefall.how or arena.wave < 1:
		if stage or figure:
			stops()
		return
	if arena.next and not cleared: # whatever the clock said, a cleared floor belongs to the player for a while
		cleared = true
		if stage == "":
			left = AFTER if left < INF else INF
	match stage:
		"": waits(delta)
		"knocks": knocks()
		"opens": swings_open()
		"here": is_here(delta)

func waits(delta: float) -> void:
	if left == INF or arena.over or arena.player.down or arena.player.last.how or arena.arrival and arena.arrival.holds() or arena.timer > 60: # with the clock stopped (a test, `calm`) nobody comes
		return
	left -= delta
	if left > 0 or not leads() or not arena.stage.free_for("collector"):
		return
	tells(["knocks"])
	begins("knocks")

func begins(what: String) -> void:
	stage = what
	t = 0.0
	knocked = 0

# From below, slowly, and the lamps feel each of the knocks.
func knocks() -> void:
	if knocked < 3 and t > 0.4 + knocked * 2.4:
		knocked += 1
		var spot: Array = place()
		arena.play("lower_knock", spot[0] + Vector3.DOWN)
		arena.player.rattle(0.12 + knocked * 0.05)
		arena.only_here(Wreck.dust.bind(arena, spot[0] + Vector3.UP * 0.05, 0.25))
	if t > KNOCKS and leads():
		var spot: Array = place()
		tells(["opens", spot[0], spot[1], dusty])
		opens(spot[0], spot[1])

# Where the stones open, and which way the steps come up: over the stairs that the player once came up. Nothing ever stands there (`kept_clear` in floors.gd).
func place() -> Array:
	var well: Rect2 = arena.stairwell(arena.wave - 1)
	var way := Vector3(0, 0, arena.stairs_of(arena.wave - 1).up)
	var ground: float = arena.floor_y(arena.wave)
	var middle := Vector3(well.get_center().x, ground, well.get_center().y)
	var spots := [middle, middle + way * 3, middle - way * 3]
	for at: Vector3 in spots:
		if is_free(at, way):
			return [at, way]
	var cells: Array = arena.map.keys().filter(func(c: Vector2i) -> bool: return arena.map[c] == "." and not arena.stairwell(arena.wave).grow(1.5).has_point(Vector2(c) * 2 + Vector2.ONE)) # a floor where something does stand there
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y * 99 + a.x < b.y * 99 + b.x)
	for c: Vector2i in cells:
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * ground
		if at.distance_to(arena.player.position) > 7 and is_free(at, way):
			return [at, way]
	return [middle, way]

func is_free(at: Vector3, way: Vector3) -> bool:
	for off: Vector3 in [Vector3.ZERO, way * 1.2, way * -1.2, way * 2.2, Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0)]:
		var hit: Dictionary = arena.ray(at + off + Vector3.UP * 2.2, at + off + Vector3.DOWN * 0.4, arena.SOLID)
		if not hit or absf(hit.position.y - at.y) > 0.08:
			return false
	return true

# --- The stones over the old stairs ---

static func look_of_steps() -> ShaderMaterial:
	if not steps_look:
		steps_look = Body.Arena.shaded(STEPS)
	return steps_look

func opens(at: Vector3, way: Vector3) -> void:
	begins("opens")
	var root := Node3D.new()
	root.position = at
	root.rotation.y = atan2(-way.x, -way.z)
	arena.level.add_child(root)
	root.global_position = at
	var pane := MeshInstance3D.new()
	pane.mesh = PlaneMesh.new()
	pane.mesh.size = HOLE
	pane.material_override = look_of_steps()
	pane.position.y = 0.012
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)
	hole = {at = at, way = way, root = root, stones = [], open = 0.0, shut = false, solid = null, cells = []}
	for k in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3((k * 2 - 1) * HOLE.x / 2, 0.03, 0)
		hinge.add_child(arena.mesh_box(Vector3(HOLE.x / 2 - 0.01, 0.15, HOLE.y), arena.loose_stone, Vector3((1 - k * 2) * HOLE.x / 4, -0.075, 0)))
		root.add_child(hinge)
		hole.stones.append(hinge)
	for off: Vector3 in [Vector3(-0.8, 0, -0.9), Vector3(0.8, 0, -0.9), Vector3(-0.8, 0, 0.9), Vector3(0.8, 0, 0.9)]: # every enemy goes round
		var c: Vector2i = arena.cell_of(at + off)
		if c not in hole.cells and not arena.grid.is_point_solid(c):
			hole.cells.append(c)
			arena.grid.set_point_solid(c)
	arena.play("old_stair", at)
	arena.only_here(func() -> void:
		Wreck.dust(arena, at + Vector3.UP * 0.1, 1.3)
		Wreck.cracks(arena, at + Vector3.UP * 0.02, 2.4, 9))
	arena.hud.announce("THE COLLECTOR\nNothing kills the Collector. Over the edge, or go up")

# Something solid while the stones are up: the two stones, and nobody falls into a hole that is only painted. Not before the last body is out of the way.
func makes_solid() -> void:
	var here := func(p: Vector3) -> bool:
		var off: Vector3 = p - hole.at
		return absf(off.y) < 2 and absf(off.x) < HOLE.x / 2 + 0.45 and absf(off.z) < HOLE.y / 2 + 0.45
	if here.call(arena.player.position):
		var out: Vector3 = arena.player.position - hole.at
		arena.player.velocity += Vector3(signf(out.x) * 1.6, 0, 0)
		return
	for e: Node3D in arena.near(hole.at, 2.6):
		if here.call(e.position):
			if arena.is_ours(e) and Engine.get_physics_frames() % 20 == 0:
				e.stagger((e.position - hole.at) * Vector3(1, 0, 0) + Vector3(0.01, 0, 0), 9)
			return
	var both := StaticBody3D.new()
	both.collision_layer = arena.WORLD
	for k in 2:
		both.add_child(arena.box_shape(Vector3(0.16, 1.0, HOLE.y), Vector3((k * 2 - 1) * (HOLE.x / 2 + 0.05), 0.5, 0)))
	var fence := StaticBody3D.new()
	fence.collision_layer = arena.FENCE
	fence.add_child(arena.box_shape(Vector3(HOLE.x, 3, HOLE.y), Vector3(0, 1.5, 0)))
	var root := Node3D.new()
	root.add_child(both)
	root.add_child(fence)
	hole.root.add_child(root)
	hole.solid = root
	if is_instance_valid(figure):
		figure.add_collision_exception_with(fence)
		figure.add_collision_exception_with(both)

func swings_open() -> void:
	if not hole:
		return
	var u := smoothstep(0.2, OPENS, t)
	hole.open = u
	for k in 2:
		hole.stones[k].rotation.z = (1 - k * 2) * 1.72 * u
	if not hole.solid:
		makes_solid()
	if t > OPENS and not is_instance_valid(figure):
		enters(hole.at, hole.way)
	if is_instance_valid(figure):
		look_of_steps().set_shader_parameter("lit", clampf(1.4 - absf(figure.position.y + 1.2 - hole.at.y) * 0.5, 0, 1.2))

func enters(at: Vector3, way: Vector3) -> void:
	figure = Body.new()
	figure.arena = arena
	figure.collector = self
	figure.position = at + Vector3.DOWN * Body.UNDER
	figure.up_way = way
	arena.game.add_child(figure)
	figure.ground = at.y
	figure.from_here = at
	figure.mode = "rises"
	figure.coat.stains(dusty)
	if is_instance_valid(hole.solid):
		for wall: Node in hole.solid.get_children():
			figure.add_collision_exception_with(wall)

# The Collector stands on the floor, and the stones fall shut.
func is_up() -> void:
	begins("here")
	closes()

func closes() -> void:
	var was := hole
	hole = {}
	for c: Vector2i in was.cells:
		if arena.map.get(c, " ") in ".SPDH/":
			arena.grid.set_point_solid(c, arena.map[c] == "/")
	if not is_instance_valid(was.root):
		return
	arena.rid(was.solid)
	var falls: Tween = was.root.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for stone: Node3D in was.stones:
		falls.tween_property(stone, "rotation:z", 0.0, 0.55)
	falls.chain().tween_callback(func() -> void:
		arena.play("shut_stair", was.at)
		arena.player.rattle(clampf(0.7 - arena.player.position.distance_to(was.at) * 0.04, 0.05, 0.6))
		arena.only_here(Wreck.dust.bind(arena, was.at + Vector3.UP * 0.1, 0.8)))
	falls.chain().tween_property(was.root, "position:y", was.root.position.y - 0.05, 0.7).set_delay(0.3)
	falls.chain().tween_callback(was.root.queue_free)

# --- While the Collector is here ---

func is_here(delta: float) -> void:
	if not is_instance_valid(figure): # gone, in whatever way
		goes_over()
		return
	var far: float = figure.position.distance_to(arena.player.position)
	if not arena.over:
		arena.faint = maxf(arena.faint, 0.5 * (1 - smoothstep(2.0, 10.0, far))) # near the Collector all sounds go quiet, and the colours go
	if far < 10 and not arena.over and int(t * 2) != int((t - delta) * 2):
		arena.play("lamp_tick", figure.position + Vector3.UP * 1.6)
	next_word -= delta
	if arena.coop and leads() and next_word <= 0 and figure.mode in ["walks", "reaches", "lifted", "flies"]:
		next_word = 0.2
		tells(["at", figure.position, figure.rotation.y, figure.mode])

# The player the Collector wants: the nearest player who stands.
func finds_prey() -> void:
	prey_at = arena.player.position
	if not arena.coop or not is_instance_valid(figure):
		return
	var all: Array = arena.coop.standing().values()
	if all:
		prey_at = all.reduce(func(a: Vector3, b: Vector3) -> Vector3: return a if a.distance_squared_to(figure.position) <= b.distance_squared_to(figure.position) else b)

# Where the Collector walks. Never onto the stairs: when the player is up there, the Collector waits beside the first step.
func goal() -> Vector3:
	finds_prey()
	if arena.next:
		var well: Rect2 = arena.stairwell(arena.wave)
		var ground: float = arena.floor_y(arena.wave)
		if well.grow(0.7).has_point(Vector2(prey_at.x, prey_at.z)) or prey_at.y > ground + 1.4:
			return arena.by_stairs(3.4, 1.4) + Vector3.UP * ground
	return prey_at

func eyes() -> Vector3:
	return (prey_at if prey_at != Vector3.INF else arena.player.position) + Vector3.UP * 1.6

func may_reach() -> bool:
	return not arena.over and not arena.player.fall.spared() and not (arena.next and goal() != prey_at)

# The hand closes. Whether the hand has met the player at this machine.
func meets(who: Body) -> bool:
	var me: Node3D = arena.player
	var off := me.position - who.position
	var flat := off * Vector3(1, 0, 1)
	if me.down or arena.over or me.dodging > 0 or me.last.how or absf(off.y) > 2.7 or flat.length() > Body.REACH.to + 0.35 or flat.length() > 0.6 and flat.normalized().dot(-who.basis.z) < 0.75:
		return false
	if me.suit: # the hand slides off the iron
		me.suit.hit(40, who.position)
		return true
	takes(who.position)
	return true

# --- What a touch takes ---

# What the next touch takes from the player: half of the money, an upgrade, the gun in the hand, the player.
func wants() -> String:
	var me: Node3D = arena.player
	var order := ["money", "upgrade", "gun", "life"]
	for what: String in order.slice(mini(touches, 3)):
		if what == "money" and arena.cash >= 100 or what == "upgrade" and me.perks or what == "gun" and me.guns.size() > 1 and not me.weapon().has("away") or what == "life":
			return what
	return "life"

func takes(from: Vector3) -> void:
	var me: Node3D = arena.player
	var what := wants()
	touches = ["money", "upgrade", "gun", "life"].find(what) + 1
	var said := ""
	match what:
		"money":
			var half: int = arena.cash / 2
			arena.cash -= half
			took.append(["money", half])
			said = "HALF OF THE MONEY IS GONE: $%d" % half
		"upgrade":
			var id: String = me.perks.pick_random()
			me.perks.erase(id)
			if id == "skull":
				me.max_health = me.BASE_HEALTH
				me.health = mini(me.health, me.max_health)
			me.guns.map(me.loadout.stock)
			took.append(["upgrade", id])
			said = "%s IS GONE" % arena.Perks.ALL[id].name
		"gun":
			var g: Dictionary = me.weapon()
			me.guns.remove_at(me.slot)
			me.loadout.equip(0)
			took.append(["gun", g])
			said = "THE %s IS GONE" % g.stats.name
		"life":
			arena.hud.announce("THE ACCOUNT IS CLOSED", true)
			me.hurt(99999, from, true)
			return
	arena.faint = 0.85
	me.rattle(0.7)
	me.body.speed += Vector3(0, -0.8, 1.2)
	arena.play("entered_debt")
	arena.hud.hurt_flash(0.0)
	arena.only_here(arena.burst.bind(me.camera.global_position - me.camera.global_basis.z * 0.8 + Vector3.DOWN * 0.2, Color("cfe8f0"), 26, 0.05))
	arena.hud.announce("%s\nNext the Collector takes %s" % [said, {upgrade = "an upgrade", gun = "the gun in your hand", life = "you"}[wants()]], true)

# Everything falls out of the coat on the way down.
func gives_back() -> bool:
	var me: Node3D = arena.player
	for what: Array in took:
		match what[0]:
			"money": arena.cash += what[1]
			"upgrade":
				if what[1] not in me.perks:
					me.add_perk(what[1])
			"gun":
				if me.guns.size() < me.loadout.SLOTS:
					me.guns.append(what[1])
				else:
					arena.cash += 1000
	var any := not took.is_empty()
	took.clear()
	touches = 0
	return any

# Over the edge. The floor has two quiet minutes.
func goes_over() -> void:
	if stage == "":
		return
	stage = ""
	left = QUIET
	dusty = 1.0
	var any := gives_back()
	if is_instance_valid(figure):
		arena.play("coat_falls", figure.position + Vector3.UP, 1.0, 0.0, figure)
	arena.hud.announce("TWO QUIET MINUTES\n%s" % ("The Collector lets go of everything" if any else "The Collector always comes back"), true)
	if arena.coop and leads() and is_instance_valid(figure):
		tells(["falls", figure.position, figure.velocity])

# The first bullet: so the player knows.
func shrugs() -> void:
	if shrugged <= 0:
		shrugged = 20.0
		if arena.hud.learnt("collector") < 3:
			arena.hud.learn.call("collector")
			arena.hud.announce("BULLETS DO NOTHING\nPush the Collector over the edge, or go up")


# --- Footsteps and frost ---

# The same footstep every time, and frost on the stone where the foot stood.
func footstep(at: Vector3, way: Basis) -> void:
	arena.play("book_heel", at)
	if not prints:
		prints = MultiMeshInstance3D.new()
		prints.multimesh = arena.many_of(arena.box_mesh(Vector3.ONE), PRINTS, "colors")
		prints.material_override = arena.flesh
		prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prints.top_level = true
		add_child(prints)
		for k in PRINTS:
			prints.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
			frost.append([Transform3D(), -99.0])
	if stage != "here" or at.y < arena.floor_y(arena.wave) - 0.3:
		return
	for k in 5:
		var where := at + way * Vector3(randf_range(-0.07, 0.07), 0.012, (k - 2) * 0.07)
		var turned := Basis(Vector3.UP, randf() * TAU).scaled_local(Vector3(randf_range(0.03, 0.1), 0.012, randf_range(0.05, 0.16)))
		frost[newest] = [Transform3D(turned, where), thaws]
		prints.multimesh.set_instance_transform(newest, frost[newest][0])
		prints.multimesh.set_instance_color(newest, Tint.of_thing(Color("a9c4cc").lerp(Color("dfeef2"), randf())))
		newest = (newest + 1) % PRINTS

func melts(delta: float) -> void:
	var before := thaws
	thaws += delta
	if not prints or int(before * 4) == int(thaws * 4):
		return
	for k in PRINTS:
		var age: float = thaws - frost[k][1]
		if age < THAWS + 0.5:
			var much := maxf(1 - pow(age / THAWS, 2), 0.0001)
			prints.multimesh.set_instance_transform(k, frost[k][0].scaled_local(Vector3.ONE * much))

# --- Friends ---

func hear(_from: int, v: Array) -> void:
	if v.size() < 2 or not v[0] is int or v[0] != arena.wave or not v[1] is String:
		return
	var here := is_instance_valid(figure)
	var fits := func(kinds: Array) -> bool: return arena.Coop.fits(v.slice(2), kinds)
	if v[1] == "push": # a friend's boot, for the machine that moves the Collector
		if leads() and here and fits.call([TYPE_VECTOR3, TYPE_FLOAT]):
			figure.shoves(v[2], clampf(v[3], 0, 40))
		return
	if v[1] in ["grab", "thrown"] and leads() and here:
		if v[1] == "grab" and fits.call([TYPE_VECTOR3]):
			figure.grab(v[2])
		elif v[1] == "thrown" and v.size() == 3 and v[2] is PackedVector3Array and v[2].size() in range(1, 9):
			figure.throw_to(Array(v[2]), 0)
		return
	if leads():
		return
	arena.untold(shows.bind(v))

# What the friend who leads has said, shown here as well.
func shows(v: Array) -> void:
	var here := is_instance_valid(figure)
	var fits := func(kinds: Array) -> bool: return arena.Coop.fits(v.slice(2), kinds)
	match v[1]:
		"knocks": begins("knocks")
		"opens":
			if fits.call([TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT]) and absf(v[3].z) + absf(v[3].x) > 0.5 and not here:
				dusty = clampf(v[4], 0, 1)
				opens(v[2], v[3].normalized())
		"at":
			if here and fits.call([TYPE_VECTOR3, TYPE_FLOAT, TYPE_STRING]) and figure.mode not in ["rises", "tips", "falls", "sinks", "stays"]:
				figure.told_at = v[2]
				figure.told_yaw = v[3]
				if v[4] != figure.mode and v[4] in ["walks", "lifted", "flies"]:
					figure.turns_to(v[4])
					figure.body.rotation = Vector3.ZERO
		"reaches":
			if here and fits.call([TYPE_VECTOR3]) and stage == "here":
				figure.reaches_for(v[2])
		"leans":
			if here and fits.call([TYPE_VECTOR3, TYPE_VECTOR3]) and stage == "here":
				figure.leans_out({rim = v[2], out = v[3]})
		"tips":
			if here and fits.call([TYPE_VECTOR3, TYPE_VECTOR3]) and stage == "here":
				figure.over_the_edge({rim = v[2], out = v[3]})
		"falls":
			if here and fits.call([TYPE_VECTOR3, TYPE_VECTOR3]) and figure.mode not in ["tips", "falls"]:
				figure.position = v[2]
				figure.velocity = v[3].limit_length(30)
				figure.turns_to("falls")

# For a friend who comes in the middle.
func state() -> Array:
	return [left, dusty, figure.position if stage == "here" and is_instance_valid(figure) else Vector3.INF]

func hear_state(v: Variant) -> void:
	if not v is Array or v.size() != 3 or not v[0] is float or not v[1] is float or not v[2] is Vector3:
		return
	left = v[0]
	dusty = clampf(v[1], 0, 1)
	if v[2].is_finite() and v[2].length() < 1e4 and not is_instance_valid(figure):
		hole = {at = v[2], way = Vector3.FORWARD, root = null, stones = [], open = 1.0, shut = true, solid = null, cells = []}
		enters(v[2], Vector3.FORWARD)
		hole = {}
		figure.position = v[2]
		figure.ground = arena.floor_y(arena.wave)
		figure.turns_to("walks")
		stage = "here"

# --- For the console ---

func calls() -> String:
	if not leads():
		return "Only the player who leads can call the Collector"
	if stage or arena.wave < 1 or arena.collapse:
		return "The Collector is on the way already" if stage else "Not here"
	dusty = 0.0
	left = 0.0
	tells(["knocks"])
	begins("knocks")
	return "Three knocks, and then the stones over the old stairs open. Push the Collector over the edge, throw the Collector, or go up"
