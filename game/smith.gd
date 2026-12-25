extends RefCounted
# What attachments do while you play, beyond the numbers they change (fits.gd has the list). The player calls `step` all the time,
# `pose` once the gun's own parts have moved, `loads` for each shot before it goes off, and `killed` for everyone who dies.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const EARSHOT := 16.0 # metres you hear the bell from

var me: CharacterBody3D
var arena: Node3D
var swing := Vector3.ZERO # of what hangs from the gun, and how fast
var swings := Vector3.ZERO
var fans := 0.0 # 0-1: your left hand is up at the hammer

func _init(player: CharacterBody3D) -> void:
	me = player

func has(what: String) -> bool:
	return me.weapon().stats.has(what)

# From the hip, with the trigger held.
func fanning() -> bool:
	return has("fan") and me.aim < 0.3 and me.hands.size() == 1

# Your left hand has something to do.
func busy() -> bool:
	return fans > 0

func step(delta: float) -> void:
	arena = me.arena
	var g: Dictionary = me.weapon()
	if has("cursed"):
		var had: int = g.get("had", 0)
		if g.ammo > had and (g.get("black", 0) == 0 or g.ammo - had > 1): # nobody knows where it ends up
			g.black = randi_range(1, g.ammo)
		g.had = g.ammo

# One shot, as it's about to go off, with this one already gone from the magazine. Returns what it can do.
func loads(g: Dictionary, s: Dictionary) -> Dictionary:
	swings += Vector3(randf_range(5, 9), 0, randf_range(-4, 4))
	if s.has("tolls") and g.ammo == 0 and not me.endless:
		toll.call_deferred(s.tolls)
	if s.has("switch") and s.has("blast") and g.ammo % 3: # they'd be in each other's way
		s = s.duplicate()
		s.erase("blast")
	if s.has("cursed") and g.ammo + 1 == g.get("black", 0):
		g.black = 0
		g.had = g.ammo
		s = curse(s)
	return s

# --- The bell ---

# They all stop where they are and turn their heads. Just long enough to reload.
func toll(secs: float) -> void:
	swings += Vector3(26, 0, 12)
	arena.play("hammer", null, 1.9, 5)
	arena.play("wonder", null, 0.6, 1)
	arena.play("thunder", null, 1.7, -9)
	me.shake = maxf(me.shake, 0.5)
	me.kick.speed += Vector3(1.0, 0.4, 0.6)
	for i in 72: # you see it go out over the floor, and past their heads
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 72)
		var ring = arena.burst(me.position + way * 0.9 + Vector3.UP * [0.1, 0.9, 1.7][i % 3], Color("ffc860") if i % 3 else Color("8a7a5a"), 3 if i % 3 else 5, 0.05 if i % 3 else 0.16)
		ring.shine = 1.8 if i % 3 else 0.0
		ring.direction = way
		ring.spread = 3
		ring.slowest = 15
		ring.fastest = 17
		ring.gravity = 0.0
		ring.life = 1.0
		ring.shrinks = true
	hush(me.position, secs)
	if arena.coop:
		arena.coop.net.tell("toll", [me.position, secs])

# Those who live on this machine. The others hear it there.
func hush(at: Vector3, secs: float) -> void:
	for e in arena.near(at, EARSHOT):
		if e.lives_here():
			e.hark(secs * randf_range(0.85, 1.15))

# --- The devil's chamber ---

func curse(s: Dictionary) -> Dictionary:
	s = s.duplicate()
	s.damage *= s.cursed
	s.pierce = s.get("pierce", 0) + 6
	s.knock = 26.0
	s.heavy = true
	s.wide = 0.09
	s.glow = "ff2412"
	arena.play("boom", null, 0.8, -3)
	arena.play("roar", null, 0.62, 2)
	me.shake = maxf(me.shake, 1.3)
	me.kick.speed += Vector3(4.2, randf_range(-1, 1), randf_range(-2, 2))
	me.shove.speed.z += 2.4
	me.body.speed.z += 1.1
	var at: Vector3 = me.flash_mesh.global_position
	var way: Vector3 = me.aim_way()
	for k in 3:
		var fire = arena.burst(at + way * k * 0.25, [Color("ff2412"), Color("5a0804"), Color("18100f")][k], [26, 18, 22][k], [0.07, 0.1, 0.14][k])
		fire.shine = [3.0, 0.8, 0.0][k]
		fire.direction = way
		fire.spread = 26
		fire.slowest = 2
		fire.fastest = 11 - k * 3
		fire.damping = 6
		fire.gravity = 0.6
		fire.life = 0.5 + k * 0.45
		fire.shrinks = true
	return s

# Which cartridge is the black one, counted from the last. 0 if it's gone.
func black() -> int:
	return me.weapon().get("black", 0) if has("cursed") and me.reloading <= 0 else 0

# --- What you see of them ---

# t: how far the reload is, below 0 if there's none.
func pose(delta: float, t: float) -> void:
	var s: Dictionary = me.weapon().stats
	var on: bool = fanning() and me.held_for > 0.05 and t < 0 and me.weapon().ammo > 0
	fans = move_toward(fans, float(on), delta * (11 if on else 6))
	for gun: Node3D in me.hands:
		if s.has("tolls"):
			dangle(gun.get_node("bell"), delta / me.hands.size())
		if fans > 0: # the edge of it slaps the hammer back, and goes round again
			var left: Node3D = gun.get_node("left")
			var back: float = me.recoil[0]
			left.position = left.position.lerp(Vector3(-0.012, 0.115 + 0.035 * sin(back * PI), lerpf(-0.075, 0.105, back)), fans)
			left.rotation = left.rotation.lerp(Vector3(0.5 - back * 0.7, 0.35, -0.5), fans)
			Armory.grasp(left, true)
		if s.has("cursed"):
			var black_one: Node3D = gun.get_node("black")
			var drum: Node3D = gun.get_node("drum")
			var left_to_go: int = me.weapon().ammo - me.weapon().get("black", 0)
			black_one.visible = t < 0 and me.weapon().get("black", 0) > 0 and left_to_go < 6
			black_one.position = drum.position
			black_one.rotation.z = (left_to_go + smoothstep(0, 1, me.recoil[0])) * PI / 3

# Hangs straight down, swings with your steps and turns, and rings against itself when you shoot.
func dangle(thing: Node3D, delta: float) -> void:
	var down: Vector3 = (thing.get_parent().global_basis.orthonormalized().inverse() * Vector3.DOWN).normalized()
	swings += Vector3(me.wrist.speed.x * 1.6 + me.arms.speed.z * 5, 0, me.wrist.speed.y * -1.8 + me.arms.speed.x * 5) * delta * 9
	swings += (swing * -120 - swings * 3.2) * delta
	swing = (swing + swings * delta).limit_length(1.2)
	thing.basis = Basis.from_euler(swing) * (Basis(Quaternion(Vector3.DOWN, down)) if down.y < 0.9 else Basis.IDENTITY)
