extends RefCounted
# What a carrier has on the body for the player (carrier.gd): the warhead on a convict's back, a soldier's belts and
# crate, the axe in an executioner's skull. The gear is made of pieces like the pieces of the carrier's body, one or two more than other zombies have (`mine`,
# marked with `gear`), so shots find the gear, the gear goes where the carrier goes, and goes limp with the carrier. The gear is `gear` in enemy.gd, which asks the gear
# what the carrier does (`acts`), and tells the gear what hits the gear (`hit`), what blows up nearby (`blast`) and what the carrier was thrown against (`slams`).
# What friends see of the gear (`show`) every machine works out alone; how far the convict is with beating the bomb on the floor goes with the convict's pose.
# The convict dives at the player's feet from a few steps off. At the first blow the bomb splits, and from then on the bomb is no KABOOM any more, only
# a filthy bang: when the convict is done, or when a player hits the bomb. Whatever breaks the convict's stride (`spoil`) makes the convict begin again.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Warhead := preload("res://game/warhead.gd")
const Belts := preload("res://game/belts.gd")
const Axe := preload("res://game/axe.gd")
const ALL := ["bomb", "ammo", "axe"] # in the order of Bodies.GUISES
# health: times as much as usual. most: how fast the bomb gets when the convict is near.
const WHO := {
	bomb = {kind = "runner", health = 1.7, speed = 2.9, most = 5.5, throat = 0.92},
	ammo = {kind = "walker", health = 1.9, speed = 1.75, throat = 0.8},
	axe = {kind = "walker", health = 4.5, speed = 2.35, throat = 0.62, size = 1.24},
}
# The convict crouches, dives at the player's feet, and beats the bomb on the floor until the bomb cracks. near, lands: metres from the player. The rest are seconds.
const BEAT := {near = 4.8, lands = 1.7, leaps = 0.18, slams = [0.48, 0.88, 1.22], over = 1.36, again = 1.2}
const FUSE := 3.0 # seconds from when the convict has caught fire until the bomb's motor lights
const CATCHES := 0.8 # and the carrier has to burn for so long before the gear does
const LINKS := 13 # of the chain behind the convict
const LONG := 0.15

var e: Node3D
var arena: Node3D
var what := ""
var mine: Array[int] = [] # which of the carrier's pieces the gear is
var lamp: Node3D
var beat := 0.0 # of the bomb's lamp
var act := -1.0 # seconds since the convict went for the player with the bomb
var acted := false
var was_at := Transform3D() # where the bomb was when the convict had to stop, as the convict's body sees the place,
var back := 9.0 # and seconds since then
var rest := 0.0 # until the convict can try again
var leap := Vector3.ZERO
var split := false # the bomb is leaking, and only good for a dirty bang
var fuse := 0.0 # seconds until the bomb goes off alone
var lit := 0.0 # seconds the carrier has been on fire
var pulled: RefCounted # a player has the executioner's axe by the haft (axe.gd)
var links: MultiMeshInstance3D
var trail: Array[Vector3] = []
var swings: Node3D # belts from the soldier's waist
var helmet: MeshInstance3D
var glow: OmniLight3D
var clinks := 0.0
var cooks := false

# --- What the carrier wears ---

# Before the carrier's body is made.
static func prepare(e: Node3D) -> void:
	var w: Dictionary = WHO[ALL[mini(e.look - Bodies.LOOKS, ALL.size() - 1)]]
	e.max_health = int(e.max_health * w.health)
	e.health = e.max_health
	e.speed = w.speed + minf(e.arena.wave * 0.06, 0.9)
	e.throat = w.throat * randf_range(0.96, 1.04)
	e.size = w.get("size", 1.0)
	e.stiff = false
	e.broken = false
	e.jerky = false
	e.lame = -1
	e.tilt *= 0.4
	if not e.brings:
		return
	match w:
		WHO.bomb:
			e.bowed = 0.42
			e.carry = 4 # the convict's arms are back, under the bomb
		WHO.axe:
			e.carry = 5
			e.damage = e.damage * 3 / 2

static func chains() -> Array: # across the convict's chest, over both shoulders
	var all := []
	for lean: float in [1.0, -1.0]:
		for k in 9:
			var u := k / 8.0
			all.append(["6b7278" if k % 2 else "4c5257", Vector3(0.088, 0.05, 0.035) if k % 2 else Vector3(0.088, 0.03, 0.055), Vector3(lerpf(-0.24, 0.24, u) * lean, lerpf(-0.2, 0.25, u), -0.165 - 0.02 * sin(u * PI)), Vector3(0, 0, lean * 0.75)])
	all.append(["8a6a1c", Vector3(0.1, 0.11, 0.05), Vector3(0, 0.02, -0.21)]) # and a padlock
	all.append(["3a3a38", Vector3(0.07, 0.05, 0.03), Vector3(0, 0.09, -0.21)])
	return all

static func hoops() -> Array: # round the bomb
	var all := []
	for high: float in [0.27, -0.2]:
		for k in 16:
			var a := k * TAU / 16
			all.append(["6b7278" if k % 2 else "4c5257", Vector3(0.05, 0.05, 0.12) if k % 2 else Vector3(0.07, 0.03, 0.12), Vector3(cos(a) * 0.335, high + 0.03 * sin(a), sin(a) * 0.335), Vector3(0, -a, 0)])
	return all

const AT := Vector3(0.1, 0.42, 0.36)
const TILT := Vector3(-0.14, 0.0, -0.5)

static var steel: Mesh

# A link of the chain that drags behind the convict, along z.
static func link() -> Mesh:
	if not steel:
		var root := Node3D.new()
		for side: float in [-1, 1]:
			root.add_child(Arena.mesh_box(Vector3(0.022, 0.03, LONG * 1.15), Arena.matte(Color("737a80")), Vector3(side * 0.034, 0, 0)))
			root.add_child(Arena.mesh_box(Vector3(0.09, 0.03, 0.026), Arena.matte(Color("595f64")), Vector3(0, 0, side * LONG * 0.53)))
		steel = Arena.merge(root).mesh
		root.free()
	return steel

# --- What the gear is made of ---

func _init(wearer: Node3D) -> void:
	e = wearer
	arena = e.arena
	what = ALL[mini(e.look - Bodies.LOOKS, ALL.size() - 1)]
	match what:
		"bomb":
			add(Warhead.piece(), 0, AT, TILT, {hinge = Vector3(0, 0.1, -0.3), mass = 22.0, bend = 0.12}) # the bomb's nose is over the convict's shoulder, so the player sees from the front what's coming
			e.pieces[0].mesh.add_child(Bodies.prop("chains", chains()))
			var torso: Node3D = e.pieces[mine[0]].mesh
			torso.add_child(Bodies.prop("hoops", hoops()))
			lamp = Warhead.lamp()
			torso.add_child(lamp)
			links = MultiMeshInstance3D.new()
			links.multimesh = MultiMesh.new()
			links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			links.multimesh.mesh = link()
			links.multimesh.instance_count = LINKS
			links.multimesh.set_instance_transform(0, Transform3D()) # or the game waits for the graphics chip (notes/glide.md)
			links.top_level = true
			links.multimesh.visible_instance_count = 0
			e.add_child(links)
		"ammo":
			add(Belts.harness(), 0, Vector3(0, 0.25, 0), Vector3.ZERO, {fixed = true})
			add(Belts.crate(), 0, Vector3(0, 0.36, 0.37), Vector3(-0.08, 0, 0.05), {fixed = true})
			swings = Belts.trimming("loops")
			e.pieces[e.HIPS].node.add_child(swings)
			e.pieces[8].mesh.add_child(Belts.trimming("sleeve"))
			helmet = Belts.trimming("helmet")
			e.pieces[1].mesh.add_child(helmet)
			var stick := Belts.trimming("light")
			stick.position = Vector3(0.24, 0.17, -0.24)
			stick.rotation = Vector3(0.2, 0, 0.5)
			stick.name = "stick"
			e.pieces[mine[0]].mesh.add_child(stick)
			glow = OmniLight3D.new()
			glow.light_color = Belts.GREEN
			glow.omni_range = 2.2
			glow.light_energy = 0.35
			glow.position = Vector3(0.35, 0.3, -0.45)
			e.pieces[mine[0]].mesh.add_child(glow)
		"axe":
			var grip := Vector3(0.72, 0.5, -0.48).normalized() # which way the haft sticks out of the executioner's head
			var turn := Axe.turned(-grip, Vector3.DOWN)
			add(Axe.blade(), 1, Vector3.ZERO, Vector3.ZERO, {fixed = true, hinge = Vector3(0, 0, 0.2)})
			var m: MeshInstance3D = e.pieces[mine[0]].mesh
			var head: Vector3 = Bodies.shape(Bodies.guise(e.kind, e.look), "head")[0]
			m.transform = Transform3D(turn, Vector3(0.02, 0.19 + head.y / 2, -0.03) + turn.z * 0.045)
			var haft := MeshInstance3D.new()
			haft.mesh = Axe.haft()
			haft.position = -Axe.HEAD_AT
			m.add_child(haft)
			glow = OmniLight3D.new()
			glow.light_color = Color("c4dcff")
			glow.omni_range = 4.2
			glow.position = Vector3(0, -0.45, 0.45)
			m.add_child(glow)
	e.arena.carriers.worn.append(self)

# One more piece of the carrier, that hangs from another piece.
func add(made: Dictionary, on: int, at: Vector3, turn: Vector3, more := {}) -> void:
	var i: int = e.own
	e.own += 1
	e.pieces.resize(e.own)
	e.loose.resize(e.own)
	var piece := made.duplicate()
	var joint := Node3D.new()
	joint.position = at
	e.pieces[on].node.add_child(joint)
	var m := MeshInstance3D.new()
	m.mesh = piece.mesh
	m.material_override = e.skin
	m.rotation = turn
	joint.add_child(m)
	piece.merge({node = joint, mesh = m, home = e.pieces[on].node, at = at, on = on, hinge = Vector3.ZERO, mass = 5.0, bend = 0.1, gear = true}, true)
	piece.merge(more, true)
	e.pieces[i] = piece
	mine.append(i)

func still_worn() -> bool:
	return is_instance_valid(e) and mine.any(func(i: int) -> bool: return not e.pieces[i].has("gone"))

# --- What happens to the gear ---

# The gear is gone from the carrier, wherever the gear is now.
func takes_off() -> void:
	for i in mine:
		if not e.pieces[i].has("gone"):
			e.vanish(e.pieces[i])
	if links:
		links.queue_free()
		links = null
	if swings:
		swings.queue_free()
		swings = null
	e.bowed = 0.0
	e.gear = null
	arena.carriers.worn.erase(self)

# A shot, a blade or a nail met a piece of the gear. On the machine of the player who shot.
func hit(i: int, at: Vector3, _power: int) -> void:
	var where: Vector3 = e.pieces[i].mesh.global_transform * at
	if e.health <= 0 and not cooks: # the gear is in the world by now, or about to be
		pings(where, 1.2)
		return
	match what:
		"bomb":
			if split:
				cracks()
			elif arena.carriers.busy():
				pings(where, 1.4)
			else:
				goes_off()
		"ammo":
			pings(where, 1.6)
			arena.carriers.cook(e.tag, where, e)
		"axe":
			pings(where, 1.0)

func pings(where: Vector3, pitch: float) -> void:
	arena.play("ricochet", where, pitch)
	var sparks = arena.burst(where, Color("ffd890"), 12, 0.04)
	sparks.fastest = 7

# The bomb's motor lights, and the convict is still chained to the bomb.
func goes_off() -> void:
	var at := at_rest()
	var w: Warhead = arena.carriers.lays("bomb", at, e.velocity, 0, e.tag)
	if not w:
		return
	takes_off()
	w.tow = e
	e.sliced = true
	e.spared = 0
	e.doomed = true
	if e.rising > 0:
		e.unearth()
	var where := w.flat_from(arena.player.position)
	e.kick = where * 12 + Vector3.UP * 9
	if e.health > 0:
		e.hurt(maxi(e.health, 1))
	w.set_off(where)

# Something blew up near the carrier. True if the gear has dealt with the blast.
func blast(at: Vector3, amount: int) -> bool:
	if what == "bomb" and amount >= Warhead.TOUGH and still_worn() and e.health > 0 and (split or not arena.carriers.busy()):
		if split:
			cracks()
		else:
			goes_off()
		return true
	if what == "ammo" and amount >= 50 and at.distance_to(e.position + Vector3.UP) < 5:
		arena.carriers.cook(e.tag, e.middle(), e)
	return false

# The carrier was thrown against something, hard.
func slams() -> void:
	if what != "bomb" or not still_worn() or e.health <= 0:
		return
	if split:
		cracks()
	elif not arena.carriers.busy():
		goes_off()

# The bomb's shell breaks on the spot, and the bomb does nothing more.
func cracks(alone := false) -> void:
	var at: Vector3 = at_rest().origin if act < BEAT.slams[0] else e.position - e.basis.z * 0.75 + Vector3.UP * 0.4
	takes_off()
	e.sliced = false
	e.spared = 0
	e.doomed = true
	if alone: # nobody pays you for that
		e.points = 0
		arena.carriers.unpaid = 0.5
	if e.rising > 0:
		e.unearth()
	e.kick = e.basis.z * 5 + Vector3.UP * 5
	arena.carriers.tell(["crack", at])
	arena.carriers.crack(at, true)
	if e.health > 0:
		e.hurt(maxi(e.health, 1) * 3)
	if e.health <= 0 and not e.burst and e.rising <= 0:
		arena.later.append([e.get_instance_id(), "blow_apart", [1]])

# Something broke the convict's stride: a blow, a noise, a hand round the convict's throat. The bomb goes back on the shoulder, and the convict has to come again.
func spoil() -> void:
	if act >= 0:
		act = -1.0
		rest = BEAT.again

# What the gear hung on is gone.
func lost_home(piece: Dictionary) -> void:
	if piece.has("gear"): # or the gear is gone alone, as a friend who joins later is told
		if not still_worn():
			takes_off()
		return
	if what == "axe" and piece == e.pieces[1] and not e.pieces[mine[0]].has("gone"):
		var at := at_rest()
		var speed: Vector3 = e.away() * 2.0 + Vector3.UP * 5.5 + Vector3(randfn(0, 1), 0, randfn(0, 1))
		var long_dead: bool = e.health <= 0 and Engine.get_physics_frames() - e.died > 6 # the machine of the player who killed the executioner has said where the axe is
		takes_off()
		if not arena.quiet and not long_dead:
			arena.carriers.lays("axe", at, speed, 0, e.tag)

# Where the gear is, without the carrier's size.
func at_rest() -> Transform3D:
	var m: Transform3D = e.pieces[mine[0]].mesh.global_transform
	if what == "axe":
		m = m * Transform3D(Basis(), -Axe.HEAD_AT)
	return Transform3D(m.basis.orthonormalized(), m.origin)

# --- What the carrier does with the gear ---

# Instead of what any other zombie would do now, 60 times a second, on the machine that moves the carrier. True if the carrier does nothing else.
func acts(delta: float) -> bool:
	if not still_worn():
		return false
	match what:
		"bomb": return runs_at_you(delta)
		"ammo": return dances(delta)
	e.flinch = minf(e.flinch, 0.2) # the executioner takes a while to notice
	e.jolt *= 0.85
	return is_pulled(delta)

func runs_at_you(delta: float) -> bool:
	var w: Dictionary = WHO.bomb
	e.attack = maxf(e.attack, 1.0) # the convict has something better than bare hands
	e.pacing = 1.0
	e.pacing_left = 9.0
	rest -= delta
	var p = arena.player
	var to: Vector3 = (p.position - e.position)
	var far := Vector2(to.x, to.z).length()
	var ahead := (to * Vector3(1, 0, 1)).normalized()
	if act < 0:
		e.speed = lerpf(w.most, w.speed, clampf((far - 4) / 13, 0, 1)) + minf(arena.wave * 0.04, 0.7) + 1.4 * float(fuse > 0)
		if far > (BEAT.near if not e.crawling else 2.2) or rest > 0 or absf(to.y) > 1.2 or not e.sees or arena.over or p.fall.spared() or p.down:
			return false
		act = 0.0
		arena.play_for_all("convict_roar", e.position + Vector3.UP)
	var before := act
	act += delta * (0.4 if act < BEAT.leaps and p.basis.z.dot(ahead) < 0.3 else 1.0) # you're not even looking
	e.face(to, delta)
	if before < BEAT.leaps and act >= BEAT.leaps and not e.crawling: # to right before the player's feet, wherever the feet will be
		var off: Vector3 = (to + p.velocity * 0.2) * Vector3(1, 0, 1) - ahead * BEAT.lands
		leap = off.limit_length(4.5) / (BEAT.slams[0] - BEAT.leaps) if off.dot(ahead) > 0 else Vector3.ZERO
		e.velocity.y = 2.7
		arena.play_for_all("bomb_lift", lamp.global_position)
	if act < BEAT.leaps or act >= BEAT.slams[0]:
		leap = leap.lerp(Vector3.ZERO, 0.25)
	e.velocity = Vector3(leap.x, e.velocity.y - 18 * delta, leap.z)
	e.move_and_slide()
	beats()
	for when: float in BEAT.slams:
		if before < when and act >= when:
			split = true
			arena.carriers.tell(["clang", e.tag])
			clang()
	if act >= BEAT.over:
		cracks(true)
	return true

# Through the air with the bomb overhead, and then on both knees, with both hands on the bomb.
func beats() -> void:
	var first: float = BEAT.slams[0]
	var down := smoothstep(first - 0.07, first + 0.05, act)
	var crouch := smoothstep(0, BEAT.leaps * 0.8, act) * (1 - smoothstep(BEAT.leaps, BEAT.leaps + 0.08, act))
	var air := smoothstep(BEAT.leaps, BEAT.leaps + 0.1, act) * (1 - down)
	var pelvis: Node3D = e.pieces[e.HIPS].node
	var hit := heaves()
	if not e.crawling:
		pelvis.position = pelvis.position.lerp(Vector3(0, 0.66 - 0.2 * crouch + 0.12 * air - 0.26 * down, 0.08 - 0.2 * air), 0.55)
		for k in 2:
			var side := k * 2 - 1.0
			e.turn(2 + k * 2, 0.7 * crouch - (0.75 - 0.5 * k) * air + 0.35 * down, 0, side * 0.2, 0.55)
			e.turn(7 + k * 2, -1.1 * crouch - (0.7 + 0.6 * k) * air - 1.75 * down, 0, 0, 0.55)
	e.turn(e.HIPS, 0.1 - 0.35 * air - 0.2 * hit * down, 0, 0, 0.5)
	e.turn(0, lerpf(0.35, -0.75, hit) - 0.5 * crouch - 0.15 * air, 0, 0, 0.55)
	e.turn(1, lerpf(-0.3, 0.55, hit) + 0.35 * air, 0, 0, 0.4) # the convict's eyes stay on the player
	for k in 2:
		if not e.armless(3 + k * 2):
			var side := k * 2 - 1.0
			e.reach(3 + k * 2, place(act) * Vector3(side * 0.34, -0.1, 0), Vector3(side, 0.2, 0.4), 0.8)

# 0 with the bomb overhead, 1 with the bomb on the floor.
func heaves() -> float:
	var u := 0.0
	for when: float in BEAT.slams:
		u = maxf(u, smoothstep(when - 0.12, when, act) * (1 - smoothstep(when + 0.05, when + 0.22, act)))
	return u

# Where the bomb is while the convict beats the floor, as seen from the convict's feet.
func place(at: float) -> Transform3D:
	var over := Transform3D(Basis.from_euler(Vector3(0.5, 0, 0.1)), Vector3(0, 1.78, -0.1))
	var low := Transform3D(Basis.from_euler(Vector3(-2.1, 0, 0.1)), Vector3(0, 0.62, -0.82))
	return on_back().interpolate_with(over, smoothstep(0.03, 0.32, at)).interpolate_with(low, heaves())

# And where the bomb hangs otherwise.
func on_back() -> Transform3D:
	var there: Transform3D = e.in_body(e.pieces[0].node) * Transform3D(Basis.from_euler(TILT), AT)
	return there.orthonormalized()

func clang() -> void:
	var at: Vector3 = e.position - e.basis.z * 0.95 + Vector3.UP * 0.1
	var first := leaks == null
	split = true
	if first:
		show_split()
	var p = arena.player
	var off: Vector3 = (p.position - at) * Vector3(1, 0, 1)
	if first and off.length() < 2.6 and absf(p.position.y - e.position.y) < 1.2 and not p.suit and not arena.over: # the floor jumps under the player, but the player's feet stay on the floor, or the player couldn't dodge
		p.velocity += off.normalized() * 2.4
		p.body.speed += Vector3(0, 1.3, 1.2)
		p.neck.speed += Vector3(1.7, randfn(0, 0.8), [-1.4, 1.4].pick_random())
		p.wrist.speed += Vector3(4.5, randfn(0, 3.0), randfn(0, 3.0))
	arena.play("bomb_knee", at, 1.0 if first else 0.88)
	arena.play("bomb_shell", at, 0.94 if first else 1.15)
	var sparks = arena.burst(at, Color("ffc860"), 34, 0.05)
	sparks.direction = Vector3.UP
	sparks.spread = 80
	sparks.fastest = 9
	var dust = arena.burst(at, Color("6f675b"), 10, 0.2)
	dust.direction = Vector3.UP
	dust.spread = 80
	dust.life = 0.7
	dust.shrinks = true
	arena.mark(at + Vector3.DOWN * 0.08, Vector3.UP, 0.7, Arena.SOOT)
	arena.player.shake = maxf(arena.player.shake, 0.8 * clampf(1.3 - at.distance_to(arena.player.position) / 8, 0, 1))

# The ammo is going off all over the soldier.
func dances(delta: float) -> bool:
	if not cooks:
		return false
	e.velocity = Vector3(sin(e.clock * 13) * 1.6, e.velocity.y - 18 * delta, cos(e.clock * 11) * 1.6)
	e.move_and_slide()
	e.stride += delta * 9
	e.walk()
	var c: float = e.clock
	e.turn(0, sin(c * 31) * 0.35 + 0.1, sin(c * 23) * 0.5, sin(c * 19) * 0.3, 0.5)
	e.turn(1, sin(c * 37) * 0.5, sin(c * 29) * 0.5, 0, 0.5)
	for k in 2:
		e.turn(3 + k * 2, 1.5 + sin(c * 27 + k * 2) * 1.2, 0, (k * 2 - 1) * (0.7 + sin(c * 33 + k) * 0.5), 0.5)
		e.turn(8 + k * 2, 0.8 + sin(c * 35 + k) * 0.7, 0, 0, 0.5)
	return true

# The player has the haft in one hand. The executioner is looking at the player.
func is_pulled(delta: float) -> bool:
	if not pulled or not pulled.still():
		pulled = null
		return false
	var to: Vector3 = arena.player.position - e.position
	e.face(to, delta)
	e.velocity = Vector3(0, e.velocity.y - 18 * delta, 0)
	var far := Vector2(to.x, to.z).length()
	var pulls := smoothstep(0.02, 0.3, pulled.t)
	e.velocity += (to * Vector3(1, 0, 1)).normalized() * clampf((far - 1.5) * 9, -2.5, 6.0) * pulls # the player hauls the executioner in by the haft
	e.move_and_slide()
	e.close = true
	e.walk()
	var u: float = pulled.t
	var jerk := 0.18 * maxf(sin(clampf((u - 0.3) / 0.22, 0, 1) * PI), 0)
	e.pieces[e.HIPS].node.position.y -= 0.1 * pulls
	e.turn(0, -0.5 * pulls - jerk + sin(u * 30) * 0.05, 0.2, 0.1, 0.35) # and down to where the player can get at the axe
	e.turn(1, -0.12 * pulls - jerk + sin(u * 41) * 0.08, 0.15, 0.2, 0.4)
	for k in 2:
		e.turn(3 + k * 2, 1.5 + sin(u * 17 + k * 2) * 0.35, 0, (k * 2 - 1) * -0.12, 0.35)
		e.turn(8 + k * 2, 0.5 + sin(u * 23 + k) * 0.3, 0, 0, 0.35)
	return true

# --- What the player sees of the gear, on every machine ---

func prey_at() -> Vector3:
	return arena.player.position if not arena.coop or arena.coop.mine(e) else arena.coop.place_of(e.whose)

func show(delta: float) -> void:
	if not is_instance_valid(e) or not e.is_inside_tree():
		return
	match what:
		"bomb": show_bomb(delta)
		"ammo": show_belts(delta)
		"axe":
			if is_instance_valid(glow): # the glow goes with the executioner's head
				glow.light_energy = 1.7 + 0.8 * maxf(sin(e.clock * 2.2), 0)

func show_bomb(delta: float) -> void:
	var piece: Dictionary = e.pieces[mine[0]]
	if piece.has("gone"):
		return
	if e.parts or e.clutch or e.stake or e.pinned > 0 or e.frozen > 0 and e.lives_here():
		spoil()
	if split and not leaks:
		show_split()
	back += delta
	if act < 0 and acted: # the bomb swings back
		back = 0.0
		if not e.parts and e.health > 0:
			arena.play("bomb_returns", lamp.global_position)
	acted = act >= 0
	if act >= 0 and not e.parts:
		was_at = place(act)
		piece.node.global_transform = e.body.global_transform * was_at
		piece.mesh.rotation = Vector3.ZERO
	elif not e.parts:
		piece.node.transform = Transform3D(Basis(), piece.at)
		piece.mesh.rotation = TILT + Vector3(0.05 * sin(e.gait), 0, 0.06 * cos(e.gait)) # the bomb shifts with every step
		if back < 0.3:
			var u := smoothstep(0, 1, back / 0.3)
			piece.node.global_transform = e.body.global_transform * was_at.interpolate_with(on_back(), u) * Transform3D(piece.mesh.basis.inverse(), Vector3.ZERO)
	if split:
		Warhead.leak(arena, piece.mesh.global_transform, delta)
		Warhead.hiss(arena, lamp.global_position, back, delta)
	var far := prey_at().distance_to(e.position)
	var every := lerpf(0.13, 0.95, clampf((far - 2.2) / 14, 0, 1)) if act < 0 and fuse <= 0 else 0.1
	var before := beat
	beat += delta / every
	Warhead.shine(lamp, float(fposmod(beat, 1.0) < 0.42 and e.health > 0))
	var here: float = arena.player.position.distance_to(e.position)
	if int(beat) != int(before) and e.health > 0 and e.rising <= 0:
		if fuse > 0 and here < 16:
			arena.play("fuse_burn", lamp.global_position, randf_range(0.94, 1.12))
		elif fuse <= 0 and act < 0 and here < 10 and absf(e.position.y - arena.player.position.y) < 1.6:
			arena.play("bomb_catch", lamp.global_position, lerpf(1.14, 0.8, here / 10), -smoothstep(6, 10, here) * 12)
	drag_chain(delta)

var leaks: Node3D

func show_split() -> void:
	leaks = Warhead.cracks()
	e.pieces[mine[0]].mesh.add_child(leaks)

# On every machine, 60 times a second. Fire gets into what the carrier wears, and the machine that moves the carrier says so.
func ticks(delta: float) -> void:
	if not still_worn() or what == "axe":
		return
	if fuse > 0 and e.frozen <= 0:
		fuse -= delta
		if fuse <= 0 and arena.is_ours(e) and e.health > 0:
			if split:
				cracks()
			elif not arena.carriers.busy():
				goes_off()
			else: # after that one
				fuse = 1.0
		return
	if e.health <= 0 or cooks or not arena.is_ours(e):
		return
	lit = lit + delta if arena.player.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], e)) else maxf(lit - delta, 0)
	if lit < CATCHES:
		return
	if what == "ammo":
		arena.carriers.cook(e.tag, e.middle(), e)
	else:
		arena.carriers.tell(["fuse", e.tag])
		light_fuse()

# One byte of the convict's pose for friends: how far the convict is with the bomb, and whether the bomb is leaking.
func told() -> int:
	return clampi(int(act * 100) + 1, 1, 254) if act >= 0 else 255 if split else 0

func hears(b: int) -> void:
	act = (b - 1) / 100.0 if b in range(1, 255) else -1.0
	split = split or b == 255

# The convict knows what a lit fuse means as well as the player does.
func light_fuse() -> void:
	fuse = FUSE
	arena.play("fuse_flare", e.position + Vector3.UP * 1.5)
	arena.play("convict_panic", e.position + Vector3.UP, 1.05, 3)

# The chain hangs from under the bomb, and the end of the chain scrapes over the floor behind the convict.
func drag_chain(delta: float) -> void:
	var from: Vector3 = e.pieces[mine[0]].mesh.global_transform * Vector3(0.1, -0.5, 0.25)
	var jumps := not trail or trail[0].distance_to(from) > 3
	if jumps:
		trail.clear()
		for i in LINKS + 1:
			trail.append(from + e.basis.z * LONG * i)
	var ground: float = maxf(e.position.y, e.ground - 0.02) + 0.04
	var was := trail[-1]
	trail[0] = from
	for i in range(1, trail.size()):
		var p := trail[i] + Vector3.DOWN * 5 * delta
		var to := p - trail[i - 1]
		p = trail[i - 1] + to.limit_length(LONG) if to.length() > LONG else p
		p.y = maxf(p.y, ground) if e.rising <= 0 or e.vaults else p.y
		trail[i] = p
		var along := (trail[i] - trail[i - 1])
		if along.length() < 0.01:
			along = Vector3.DOWN
		along = along.normalized()
		var up := Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
		links.multimesh.set_instance_transform(i - 1, Transform3D(Basis.looking_at(along, up) * Basis(Vector3.BACK, PI / 2 * (i % 2)), (trail[i] + trail[i - 1]) / 2))
	links.multimesh.visible_instance_count = LINKS
	if jumps:
		links.multimesh.reset_instances_physics_interpolation()
	var fast := was.distance_to(trail[-1]) / maxf(delta, 0.001)
	clinks -= delta
	if fast > 1.2 and trail[-1].y < ground + 0.05 and e.rising <= 0:
		var sparks = arena.burst(trail[-1], [Color("ffb040"), Color("ffe08a")][randi() % 2], 3, 0.035)
		sparks.direction = (trail[-1] - trail[-2]).normalized() + Vector3.UP * 0.7
		sparks.spread = 28
		sparks.slowest = 1.5
		sparks.fastest = 2.0 + fast * 0.8
		sparks.life = 0.45
		if clinks <= 0:
			clinks = randf_range(0.5, 0.7)
			arena.play("convict_chain", trail[-1], randf_range(0.81, 1.21), -8 if absf(e.position.y - arena.player.position.y) > 1.6 else 0)

func show_belts(delta: float) -> void:
	var step: float = sin(e.stride)
	if swings:
		swings.rotation = Vector3(step * 0.16 - e.velocity.length() * 0.03, sin(e.stride * 0.5) * 0.08, cos(e.stride) * 0.1)
	if helmet and not helmet.visible: # shot off the soldier's head
		var hat := helmet
		helmet = null
		hat.show()
		arena.toss(hat, e.away() * 5 + Vector3.UP * 5, "helmet_stone")
		hat.hide()
		arena.play("helmet_out", e.position + Vector3.UP * 1.6)
	clinks -= delta * (0.3 + e.velocity.length())
	if clinks <= 0 and e.rising <= 0 and not e.parts:
		clinks = randf_range(0.9, 1.2)
		arena.play("brass_sway", e.position + Vector3.UP, randf_range(0.87, 1.07))
