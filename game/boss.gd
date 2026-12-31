extends RefCounted
# What all bosses share. Each boss has a `Boss` object as `chief` (enemy.gd).
# Who comes: the one that charges on floor 5, so people learn what a boss is. From floor 10 on the tower decides, and nobody comes
# twice until every boss has been. How strong the bosses are goes by the floor, and only for the hurler also by the kind of boss (EASY).
# Each boss has three phases, a third of the health each. No hit goes further than the end of a phase, so the player always sees all three phases,
# and while the boss changes (`turning`) the boss hardly feels anything. What hurts the boss faster than `THICK` a second counts for less, or a gun
# forged twice would kill the boss before the boss has done anything.
# What happens to everybody, and not only on the machine that moves the boss, goes through does() in enemy.gd: rings, boulders, the roof.

const Arena := preload("res://game/arena.gd")
const Wreck := preload("res://game/wreck.gd")
const KINDS := ["boss", "hurler", "climber", "wheel", "tailor"]
const NAMES := {boss = "THE GRAVEKEEPER", hurler = "THE BUTCHER", climber = "THE CLIMBER", wheel = "THE CHOIR", tailor = "THE TAILOR"}
const STRONG := [3800, 12500, 18500, 18000, 13000] # health on floors 5, 10, 15, 20 and from 25 on
const EASY := {hurler = 1.3} # always in the open and always near, so nearly every shot hits: without more health the fight would be over in two thirds of the time
const THICK := [0.05, 0.02] # share of the boss's health, on floor 5 and from floor 10 on
const CHANGES := 2.8 # seconds
const FINAL := 1000000 # nothing in the game hurts this much. The console uses this number, and the number always ends the boss

var me: CharacterBody3D
var arena: Node3D
var phase := 0
var turning := 0.0
var lately := 0.0 # how much the boss has been hurt lately, as a share of the boss's health
var open := 1.0 # how much more the boss feels right now: dazed, kneeling
var sure := false # this one counts in full: a KABOOM
var age := 0.0

func _init(body: CharacterBody3D) -> void:
	me = body
	arena = me.arena

# On floor 5 and every fifth floor after floor 5.
static func who(tower: int, floor_number: int) -> String:
	var n := floor_number / Arena.BOSS_EVERY - 1
	var all: Array = [KINDS[0]]
	var round_of := 0
	while all.size() <= n:
		var next: Array = Arena.Floors.shuffled(KINDS.slice(1) if round_of == 0 else KINDS.duplicate(), "%d bosses %d" % [tower, round_of])
		if next[0] == all[-1]:
			next.append(next.pop_front())
		all += next
		round_of += 1
	return all[maxi(n, 0)]

# Up to floor 20 a player's guns get better faster than the enemies get tougher (`toughness`), so bosses need more than that. Then no gun gets better, and
# `toughness` alone would make the fights longer and longer. How long each fight takes: test/duels.gd.
static func health(floor_number: int, kind := "") -> int:
	var at := clampf(floor_number / 5.0 - 1, 0, STRONG.size() - 1.001)
	return int(lerpf(STRONG[int(at)], STRONG[int(at) + 1], at - int(at)) * Arena.Enemy.toughness(floor_number) * EASY.get(kind, 1.0))

# Where the boss comes up: somewhere open in front of the player, not too near.
static func spot(arena_of: Node3D, near_to: Vector3, ahead: Vector3) -> Vector3:
	var best := Vector3.INF
	var most := -INF
	for at: Vector2i in arena_of.map:
		if not range(9).all(func(k: int) -> bool: return arena_of.map.get(at + Vector2i(k % 3 - 1, k / 3 - 1), " ") in ".SH"):
			continue
		var c: Vector3 = arena_of.cell_center(at.x, at.y) + Vector3.UP * arena_of.level.position.y
		var off: Vector3 = (c - near_to) * Vector3(1, 0, 1)
		var good: float = off.normalized().dot(ahead) * 5 - absf(off.length() - 11) - (20.0 if off.length() < 7 else 0.0)
		if good > most:
			most = good
			best = c
	return best if best != Vector3.INF else arena_of.ways.pick_grave(near_to)

# Sixty times a second, for a puppet too.
func step(delta: float) -> void:
	age += delta
	lately = maxf(lately - thick() * delta, 0)
	turning = maxf(turning - delta, 0)
	if me.health <= 0:
		return
	var now := 0 if me.health > me.max_health * 2 / 3 else 1 if me.health > me.max_health / 3 else 2
	while phase < now:
		phase += 1
		if age > 0.5:
			turning = CHANGES
		arena.only_here(me.changes.bind(phase, age < 0.5))

# A minigun out of the Black Forge was done with every boss from floor 10 on in a minute, however much health the boss had.
func thick() -> float:
	return THICK[0] if arena.wave < 10 else THICK[1]

func takes(amount: int) -> int:
	if sure or amount >= FINAL:
		return maxi(amount, me.health if amount >= FINAL else 0)
	var hurts := amount * open * (0.25 if turning > 0 else 1.0) * (1.0 if lately < thick() else 0.5 if lately < thick() * 2 else 0.25)
	lately += hurts / me.max_health
	if phase < 2:
		hurts = minf(hurts, me.health - me.max_health * (2 - phase) / 3)
	return maxi(int(hurts), 1)

# How far the player is from the blow matters less than for any other enemy: the whole roof feels the blow.
func quake(at: Vector3, much: float) -> void:
	var p = arena.player
	p.rattle(much * clampf(1.4 - at.distance_to(p.position) / 26, 0.25, 1))
	p.body.speed.y -= 0.6 * much * clampf(1.3 - at.distance_to(p.position) / 16, 0, 1)
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if not g.freeze and g.position.distance_to(at) < 9 * much:
			g.apply_central_impulse(Vector3(randfn(0, 0.4), randf_range(1.0, 2.6), randfn(0, 0.4)) * g.mass * much)

# Every lamp goes nearly out and comes back.
func dim_lamps(secs: float) -> void:
	for l in arena.level.get_children():
		if l is OmniLight3D:
			var full: float = l.get_meta("full", l.light_energy)
			l.set_meta("full", full)
			var fades: Tween = l.create_tween()
			fades.tween_property(l, "light_energy", 0.15 * full, 0.07)
			for k in 3:
				fades.tween_property(l, "light_energy", full * randf_range(0.3, 0.9), randf_range(0.05, 0.12))
				fades.tween_property(l, "light_energy", 0.12 * full, 0.05)
			fades.tween_interval(secs)
			fades.tween_property(l, "light_energy", full, 0.5)

# Whether something has the player, or the player can't move for another reason. Then no boss begins anything that the player has to walk away from.
func helpless() -> bool:
	var p = arena.player
	return p.fall.helpless() or p.down or p.edge.how != "" or p.last.how != "" or p.dragged != Vector3.ZERO \
			or p.suit == null and p.holds.now().any(func(held: String) -> bool: return p.holds.ALL[held].rank >= p.holds.STRONG)

# A boss's blow meets the player, if the player hasn't dodged the blow. flat: the blow knocks the player over.
func strikes(hurts: int, from: Vector3, way: Vector3, flat := false) -> bool:
	var p = arena.player
	if p.dodged < p.DODGE.safe or p.fall.spared() or p.down or arena.over:
		return false
	p.hurt(hurts, from)
	p.velocity += way
	if flat and p.health > 0:
		p.fall.knocked(way)
	return true

# --- A wave that runs along the floor ---

# The floor heaves in a ring that gets wider. Jump over the ring, dodge through the ring, or stand behind a wall.
class Ring extends Node3D:
	const FAST := 11.0
	const HIGH := 0.62 # as high as the ring lifts the player if the player stays
	const LUMPS := 56
	var arena: Node3D
	var reach := 14.0
	var hurts := 20
	var far := 1.0
	var met := false
	var lumps := MultiMeshInstance3D.new()
	var shades := PackedFloat32Array()

	func _ready() -> void:
		var stone := Wreck.rubble_look(arena).lightened(0.12)
		var ground := Color(arena.Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).ground).lightened(0.18)
		lumps.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), LUMPS, "colors")
		lumps.material_override = Arena.ink(Arena.matte(Color.WHITE))[0]
		lumps.custom_aabb = AABB(Vector3(-reach, -2, -reach), Vector3(reach * 2, 5, reach * 2))
		add_child(lumps)
		for i in LUMPS:
			shades.append(randf())
			lumps.multimesh.set_instance_color(i, ground.lerp(stone, shades[i]))
		show_at()

	func _physics_process(delta: float) -> void:
		var before := far
		far += FAST * delta
		if far > reach:
			queue_free()
			return
		show_at()
		if Engine.get_physics_frames() % 2 == 0:
			for i in 3:
				var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
				var at := global_position + out * far
				if arena.is_roof(at):
					var dust = arena.burst(at + Vector3.UP * 0.15, Color("6a5f50"), 6, 0.2)
					dust.direction = Vector3.UP + out * 0.6
					dust.spread = 35
					dust.fastest = 4.5
					dust.damping = 5
					dust.gravity = -2
					dust.life = 0.7
					dust.shrinks = true
		var p = arena.player
		var to: Vector3 = (p.position - global_position) * Vector3(1, 0, 1)
		if met or to.length() > far + 0.35 or to.length() < before - 0.9:
			return
		if absf(p.position.y - global_position.y) > HIGH:
			return
		var high := Vector3.UP * 0.7
		if arena.ray(global_position + high + to.normalized() * 0.4, p.position + high, Arena.WORLD):
			return # something solid took the wave
		met = true
		if p.dodged < p.DODGE.safe or p.down:
			return
		p.hurt(hurts, global_position)
		p.velocity += to.normalized() * 5 + Vector3.UP * 5.5
		p.neck.speed += Vector3(1.6, 0, randf_range(-1.5, 1.5))
		arena.play("shove", null, 0.76)

	# The ring rises, stands for a moment and sinks back behind the front.
	func show_at() -> void:
		var fades := 1 - smoothstep(0.75, 1.0, far / reach)
		for i in LUMPS:
			var a := (i + 0.6 * shades[i]) * TAU / LUMPS
			var out := Vector3(cos(a), 0, sin(a))
			var behind := i % 3 * 0.42
			var at := out * (far - behind)
			var high: float = [0.78, 0.5, 0.24][i % 3] * (0.75 + 0.5 * shades[i]) * fades
			var wide := clampf(far * TAU / LUMPS * 1.7, 0.18, 1.15)
			if high < 0.03 or not arena.is_roof(global_position + at) or arena.map.get(arena.cell_of(global_position + at), "#") == "#":
				lumps.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			var turn := Basis(Vector3.UP, -a + PI / 2) * Basis(Vector3.RIGHT, -0.5 + behind * 0.8 + shades[i] * 0.4)
			lumps.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(wide, 0.34, 0.62)), at + Vector3.UP * (high - 0.24)))

func ring(at: Vector3, reach: float, hurts := 22) -> void:
	var r := Ring.new()
	r.arena = arena
	r.reach = reach
	r.hurts = hurts
	r.position = Vector3(at.x, at.y + 0.02, at.z)
	arena.game.add_child(r)
	quake(at, 1.5)
	Wreck.cracks(arena, at + Vector3.UP * 0.01, 2.6)
	Wreck.dust(arena, at + Vector3.UP * 0.1, 1.2)
	arena.play("fault", at)

# --- Something heavy that comes flying ---

# The spot where the boulder is going to come down gets dark while the boulder is in the air. The player is safe a few steps from there.
class Boulder extends Node3D:
	const REACH := 2.3
	var arena: Node3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var takes := 1.0
	var t := 0.0
	var high := 4.0
	var hurts := 24
	var big := 0.9
	var spin := Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))
	var shade := MeshInstance3D.new()

	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES

	func _ready() -> void:
		add_to_group("boulders")
		arena.sounds.passing("stone_air", self, position, clampf(1.25 / takes, 0.88, 1.2))
		var stone := Wreck.rubble_look(arena)
		for k in 7:
			var size := Vector3(randf_range(0.5, 1), randf_range(0.4, 0.9), randf_range(0.5, 1)) * big * (1.0 if k == 0 else 0.6)
			var m := Arena.mesh_box(size, Arena.matte((stone * [0.6, 0.75, 0.9, 1.05][k % 4]).clamp()), Vector3(randfn(0, 0.3), randfn(0, 0.3), randfn(0, 0.3)) * big * float(k > 0))
			m.rotation = Vector3(randf(), randf(), randf()) * TAU
			add_child(m)
		shade.mesh = Arena.box_mesh(Vector3(1, 0.02, 1))
		shade.material_override = arena.pit
		shade.top_level = true
		shade.position = to + Vector3.UP * 0.03
		shade.rotation.y = randf()
		shade.scale = Vector3(0.01, 1, 0.01)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shade)

	func _physics_process(delta: float) -> void:
		t += delta
		var u := minf(t / takes, 1)
		position = from.lerp(to, u) + Vector3.UP * 4 * high * u * (1 - u)
		rotation += spin * delta
		shade.scale = Vector3(1, 0, 1) * lerpf(0.3, 1.9 * big, u) + Vector3.UP
		if Engine.get_physics_frames() % 3 == 0:
			var dust = arena.burst(position, Color("5d564c"), 2, 0.12)
			dust.life = 0.6
			dust.fastest = 0.8
			dust.shrinks = true
		var p = arena.player
		var walled: bool = arena.map.get(arena.cell_of(position)) == "#" and position.y < to.y + Arena.WALL_H
		if u < 1 and not walled and position.distance_to(p.position + Vector3.UP) > 1.1:
			return
		if p.position.distance_to(position + Vector3.DOWN * 0.4) < REACH * (0.6 + 0.4 * big) and p.dodged > p.DODGE.safe and not p.down:
			p.hurt(hurts, position)
			p.velocity += ((p.position - from) * Vector3(1, 0, 1)).normalized() * 7 + Vector3.UP * 3.5
		for e in arena.near(position, REACH):
			if not e.boss and (not arena.coop or arena.coop.mine(e)):
				arena.hurl(e, e.position - position, 9, 120)
		p.rattle(clampf(1.7 - position.distance_to(p.position) / 9, 0, 1.4))
		arena.play("headstone", position)
		Wreck.dust(arena, position, 1.1)
		if arena.is_roof(position):
			Wreck.cracks(arena, Vector3(position.x, to.y + 0.01, position.z), 1.6, 6)
		var stone := Wreck.rubble_look(arena)
		for k in 5:
			var lump := Vector3(randf_range(0.2, 0.5), randf_range(0.15, 0.4), randf_range(0.2, 0.5)) * big
			var look := Arena.matte((stone * [0.6, 0.75, 0.9][k % 3]).clamp())
			arena.gib_body(Arena.mesh_box(lump, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf())), position + Vector3.UP * 0.4), AABB(-lump / 2, lump), ((to - from) * Vector3(1, 0, 1)).normalized() * randf_range(2, 9) + Vector3(randfn(0, 2.2), randf_range(1.5, 5), randfn(0, 2.2)), look) # the pieces fly on
		queue_free()

func boulder(from: Vector3, to: Vector3, hurts: int, big := 0.9, takes := 0.0) -> void:
	var b := Boulder.new()
	b.arena = arena
	b.from = from
	b.position = from
	b.to = to
	b.hurts = hurts
	b.big = big
	b.takes = takes if takes else clampf(from.distance_to(to) / 13, 0.75, 1.5)
	b.high = maxf(from.distance_to(to) * 0.12, 0.8)
	for k in range(1, 20): # over the wall the player is behind. Right behind the wall the player is safe: the boss can't throw that high, and the boulder breaks on the wall
		var u := k / 20.0
		if arena.map.get(arena.cell_of(from.lerp(to, u))) == "#":
			b.high = clampf((to.y + Arena.WALL_H + big * 0.6 - lerpf(from.y, to.y, u)) / (4 * u * (1 - u)), b.high, 7.0)
	arena.game.add_child(b)
