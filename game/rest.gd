extends Node3D
# Nothing you shoot off is gone (issue #38). From floor 3 on arms, legs, heads and halves lie still for a moment, twitch, and then haul
# to the darkest grave on the floor, each part in a different way and with a wet trail behind. Kick the parts off the roof, stamp on
# the parts, shoot, burn or blow up the parts. Or stand on that grave: no part gets in, and the player's boot goes for the parts already inside.
# Stamp on enough parts down there and the grave caves in for good, and a hand gives the player something back.
# Parts that went in and haven't come out yet go on with the player, up the tower: on the next floor the parts are in the grave there. Once there are enough parts and
# the fight is well under way, the parts climb out as one heap (heap.gd), made of exactly the parts in the grave. So how often a heap comes, and what the heap
# looks like, is up to how you kill: only what's cut or shot off crawls. What was blown up or burst is dead for good.
#
# A loose part stays the rigid body the part was, so whatever throws rigid bodies about (blasts, boots, the bottomless grave) throws the crawling parts too:
# as long as nothing else moves the part `Stray` sets the part's speed, and when something does, the part only flies, until the part lies still.
# With friends, the leader's machine says which parts wake, where the parts are and which parts got into the grave. Every player has a copy of each part,
# with the holes that player's machine shows. The copy goes after the leader's part, and tells the other machines what the player did to the part.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const Floors := preload("res://game/floors.gd")
const FROM := 3 # floor
const MOST := 24 # that crawl at once
const LYING := 22 # and parts that wait for a turn
const LIES := [0.9, 2.0] # seconds one lies still first
const TWITCHES := 0.8
const YOURS := 14.0 # seconds that a brute's arm, which you could put on, tries to get to you instead
const PATIENCE := 16.0 # seconds until a part that never got a turn is gone
const NEEDS := 8 # parts in the grave, before a heap can come out. The first time
const ENOUGH := 14 # and from then on, with the parts from the floors below
const AGAIN := 3 # floors from one to the next, at least
const DEEP := 5 # so many parts stamped to pulp down there, and the grave caves in once the grave is empty
const UNDER := 24 # at most
const WELL := 0.55 # share of the floor that has to be dead by then
const FULL := 18 # the heap doesn't wait for more parts than this number
const BREATHER := 1.5 # seconds that nothing else has a turn before the heap comes. The next tide waits until the heap is dead (stage.gd)
const PATIENT := 9.0 # seconds, if more parts are on the way
const SILENCE := 6.5 # seconds the last parts have, once all enemies are dead. The best end of a floor was followed by the floor's emptiest stretch
const DIVES := 1.4 # and after so many seconds the parts no longer crawl: each part goes through the floor on the spot, and comes up in the grave
const SMALL := 18 # and the heap is made of no more than this number, the first time in the player's life: heavy, but the player can beat the heap with the guns of floor 3
const BONES := 34 # and of no more pieces than this number: a chest with everything on the chest counts for one, but the chest is heavy
const LEAST := 14 # nor of less
const STURDY := 1.4 # but the heap's back holds, or one good shot at the heap's neck would end the heap before the player had seen the heap run
const QUIET := 2.2 # seconds without any other enemy before the heap comes, then
const DIGS := 1.5 # seconds until the parts are where the player will see the heap come out
const LOOKS := 4.5 # and as long as that the parts wait until the player looks there
const LUCK := 0.3 # share of the floors on which the dead still give up the missing parts, once the player has met the heap in another run
const SCANT := 5 # and then so few will do, the first time
const STUCK := 5.0 # seconds without getting any nearer, and nobody waits for that one
const SPEED := {arm = 0.95, stub = 1.0, leg = 0.85, head = 1.1, trunk = 0.8, slab = 0.55}
const HOLE := 0.72 # metres from the middle of the grave where the parts go in
const NAMES := ["chest", "head", "thigh0", "arm0", "thigh1", "arm1", "hips", "shin0", "hand0", "shin1", "hand1"]
const LONG := {thigh = 0.32, arm = 0.31} # from one joint to the next
const GREEN := Color("18ff4a") # what holds the parts together, once the parts are a heap
const TELLS := 0.4 # seconds between two messages about where the parts are
const SMEARS := 700

# --- One arm or leg ---

# One bone or two, bent towards a point. The same for a limb that crawls alone and for a limb that carries the heap. The limb's hand or foot
# stays where the hand or foot was put (`spot`) until the spot is too far from where the hand or foot belongs.
class Limb:
	var bones: Array = [] # pieces as in gore.gd, from the shoulder down
	var arm := false
	var big := 1.0
	var gap := 0.0 # the length missing where the limb was torn off
	var first := 0.0 # how long both are
	var second := 0.0
	var spot := Vector3.INF
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var tip := Vector3.ZERO
	var u := 1.0 # how far into the limb's step, 1 on the ground
	var takes := 0.26
	var high := 0.2

	func _init(from_bones: Array) -> void:
		bones = from_bones
		arm = name_of(bones[0]) in ["arm", "hand"]
		big = bones[0].big
		var box := Gore.bounds(bones[0])
		gap = clampf(bones[0].hinge.y - box.end.y, 0, 0.3)
		first = maxf(bones[0].hinge.y - box.position.y - gap, 0.08)
		if bones.size() > 1:
			first = maxf(LONG.get(name_of(bones[0]), 0.31) - gap, 0.08)
			second = maxf(bones[1].hinge.y - Gore.bounds(bones[1]).position.y, 0.1)

	func long() -> float:
		return (first + second) * big

	# From here to there. bend: which way the knee or the elbow goes. deep: so much of the limb is in the earth, and `root` is where the limb leaves the earth: the limb
	# turns around that place, and goes down through that place like a rod.
	func pose(root: Vector3, end: Vector3, bend: Vector3, deep := 0.0) -> void:
		var way := end - root
		var far := way.length()
		way = way / far if far > 0.01 else Vector3.DOWN
		var out := bend - way * bend.dot(way)
		out = out.normalized() if out.length() > 0.01 else way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized()
		if bones.size() < 2:
			put(bones[0], root - way * (gap * big + deep), way, out if not arm else -out)
			return
		var a := first * big - deep
		if absf(a) < 0.01:
			a = 0.01
		var b := second * big
		far = minf(maxf(far, absf(a - b) + 0.04), a + b - 0.004)
		var c := clampf((a * a + far * far - b * b) / (2 * a * far), -1, 1)
		if deep > 0: # the elbow never bends down into the earth
			c = clampf(1 - a * 1.5, c, 1)
			far = a * c + sqrt(b * b - a * a * (1 - c * c))
		var one := way * c + out * sqrt(1 - c * c)
		var two := (way * far - one * a).normalized()
		put(bones[0], root - one * (gap * big + deep), one, out if not arm else -out)
		put(bones[1], root + one * a, two, out if not arm else -out)

	# Moves the limb on a little. home: where the limb's hand or foot belongs now, ahead: how far past home the hand or foot comes down, speed: how fast the whole body
	# goes, slack: how far off the hand or foot may be. Returns whether the hand or foot has just come down.
	func walk(arena: Node3D, home: Vector3, ahead: Vector3, speed: Vector3, slack: float, may: bool, delta: float) -> bool:
		if not spot.is_finite() or spot.distance_to(home) > long() * 2.2:
			spot = ground(arena, home)
			tip = spot
			u = 1.0
			return false
		if u >= 1:
			tip = spot
			if may and (spot - home).slide(Vector3.UP).length() > slack:
				from = spot
				to = ground(arena, home + ahead + speed * takes)
				u = 0.0
			return false
		u += delta / takes
		if u < 0.6: # the limb can still aim
			var now := home + ahead + speed * takes * (1 - u)
			to = Vector3(now.x, to.y, now.z)
		var done := smoothstep(0, 1, minf(u, 1))
		tip = from.lerp(to, done) + Vector3.UP * sin(PI * minf(u, 1)) * high * big
		if u >= 1:
			spot = ground(arena, to)
			tip = spot
			return true
		return false

	# In step with others: in the air for the first part of each round (swing), then on the ground. phase: how far into the round, secs:
	# how long one round takes, speed how fast the whole body goes, and stride how far a planted foot is left behind.
	func tread(arena: Node3D, home: Vector3, speed: Vector3, phase: float, swing: float, secs: float, stride: float, delta: float) -> bool:
		if not spot.is_finite() or spot.distance_to(home) > long() * 2.2:
			spot = ground(arena, home)
			tip = spot
			u = 1.0
			return false
		if phase < swing:
			if u >= 1:
				from = spot
				to = ground(arena, home + speed.normalized() * stride)
			u = clampf(phase / swing, 0.0, 0.99)
			var now := home + speed * (1 - u) * swing * secs + speed.normalized() * stride * 0.5
			to = Vector3(now.x, to.y, now.z)
		elif u < 1:
			u = minf(u + delta / 0.09, 1)
			if u >= 1:
				spot = ground(arena, to)
				tip = spot
				return true
		else:
			tip = spot
			return false
		tip = from.lerp(to, smoothstep(0, 1, u)) + Vector3.UP * sin(PI * u) * high * big
		return false

	# Puts a bone with the joint at `joint`, pointing along d, the bone's front towards `front`.
	static func put(bone: Dictionary, joint: Vector3, d: Vector3, front: Vector3) -> void:
		var z := front - d * front.dot(d)
		z = -z.normalized() if z.length() > 0.001 else d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized()
		var y := -d
		var b := Basis(y.cross(z), y, z) * (bone.big as float)
		bone.mesh.global_transform = Transform3D(b, joint - b * bone.hinge)

	static func name_of(bone: Dictionary) -> String:
		return bone.what[2].rstrip("01")

	static func ground(arena: Node3D, at: Vector3) -> Vector3:
		var hit: Dictionary = arena.ray(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.9, Arena.SOLID)
		return hit.position + Vector3.UP * 0.02 if hit else at

static func name_of(bone: Dictionary) -> String:
	return Limb.name_of(bone)

# What a piece needs to go on without the body the piece came from.
static func bone_of(piece: Dictionary, mesh: MeshInstance3D, big: float) -> Dictionary:
	var bone := {big = big, mesh = mesh}
	for key: String in ["size", "dims", "solid", "paint", "full", "root", "hinge", "brain", "stuff", "cells", "cuts", "left", "box", "what"]:
		if piece.has(key):
			bone[key] = piece[key].duplicate() if key in ["cells", "cuts"] else piece[key]
	return bone

# --- One that crawls ---

class Stray:
	var rest: Node3D
	var arena: Node3D
	var id := 0 # the same on everybody's machine
	var b: RigidBody3D
	var bones: Array = []
	var limbs: Array[Limb] = []
	var fixed: Array = [] # what hangs on a half besides the limbs: [bone, where, as the first bone sees the place]
	var gait := "arm"
	var mood := "lies" # twitches, crawls, flies, floats (the gravity gun), sinks into the grave, burnt
	var t := 0.0
	var lived := 0.0
	var waits := 1.5
	var phase := randf()
	var side: float = [-1.0, 1.0].pick_random()
	var way := Vector3.FORWARD
	var said := Vector3.ZERO # the speed the part was given
	var route: Array[Vector2i] = []
	var think := 0.0
	var rolled := 0.0
	var hits := 0.0
	var smeared := Vector3.INF
	var held_at := Vector3.ZERO
	var into := Vector3.ZERO # where the part goes down
	var led := Vector3.INF # where the part is on the leader's machine
	var speeds := randf_range(0.85, 1.2)
	var aside := randf_range(-0.7, 0.7) # so the parts don't go in a line
	var fast := 0.0 # when the part flew
	var nearest := INF # steps the part still had to go, at best
	var idle := 0.0 # seconds the part hasn't been any nearer than `nearest`
	var door := Vector2i(-99, -99) # the shut door the part is at
	var door_time := 0.0 # seconds
	var through := Vector3.ZERO # which way the part goes underneath
	var thread: MeshInstance3D # the thread that sews the heap together hangs on the part already

	func worth() -> int:
		return bones.filter(func(p: Dictionary) -> bool: return Limb.name_of(p) in ["chest", "hips", "head"]).size() + limbs.size() if gait in ["trunk", "slab"] else 1

	func at() -> Vector3:
		return b.position

	func speaks(sound: String, louder := 0.0, pitch := 1.0) -> void:
		if b.position.distance_squared_to(arena.player.position) < 200:
			rest.sounds(sound, b.position, pitch * randf_range(0.9, 1.15), louder)

	# Works out what kind of part the stray is, once.
	func sort_out() -> void:
		var first: String = Limb.name_of(bones[0])
		if first in ["arm", "hand", "thigh", "shin"]:
			limbs = [Limb.new(bones)]
			gait = "arm" if limbs[0].arm and bones.size() > 1 else "leg" if not limbs[0].arm and bones.size() > 1 else "stub"
			return
		if first == "head":
			gait = "head"
			return
		var into: Transform3D = bones[0].mesh.global_transform.affine_inverse()
		var uppers := {}
		for bone: Dictionary in bones.slice(1):
			match Limb.name_of(bone):
				"arm", "thigh":
					uppers[bone.what[2]] = [bone]
				"hand", "shin":
					var above: String = {hand = "arm", shin = "thigh"}[Limb.name_of(bone)] + bone.what[2].right(1)
					if uppers.has(above):
						uppers[above].append(bone)
					else:
						uppers[bone.what[2]] = [bone]
				_:
					fixed.append([bone, into * bone.mesh.global_transform])
		for each: Array in uppers.values():
			var l := Limb.new(each)
			l.set_meta("on", into * (each[0].mesh.global_transform * each[0].hinge))
			l.takes = 0.24
			limbs.append(l)
		gait = "trunk" if limbs else "slab"

	func big() -> float:
		return bones[0].big

	func step(delta: float) -> bool: # false: the part is gone
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			return false
		t += delta
		lived += delta
		if b.position.y < arena.level.position.y - 7:
			rest.spent(self, "over")
			b.queue_free()
			return false
		if b.freeze and mood not in ["sinks", "borrowed"]: # a necromancer needs the part
			be_flesh()
			mood = "borrowed"
		return call(mood, delta)

	# The part belongs to a body that is being put together. If the body comes to nothing, the part goes on.
	func borrowed(_delta: float) -> bool:
		if not b.freeze:
			mood = "crawls"
			tumble()
		return true

	# An arm the player can put on comes to the player first (graft.gd). The grave only gets the arm if the player doesn't want the arm.
	func is_yours() -> bool:
		return mood == "lies" and b.has_meta("worth") and (waits > 99 or lived < YOURS and rest.silence <= 0)

	func lies(_delta: float) -> bool:
		if is_yours() and lived < YOURS * 3:
			return true
		if b.linear_velocity.length() > 0.5:
			t = 0.0
		if t > waits and rest.may_wake(self):
			mood = "twitches"
			t = 0.0
			phase = 0.0
			speaks("nerve_jolt", -4)
			rest.tell("wake", self)
		elif lived > (PATIENCE if not b.has_meta("worth") else YOURS * 3):
			be_gone()
			return false
		return true

	# As if a current went through the part.
	func twitches(delta: float) -> bool:
		phase -= delta
		if phase <= 0:
			phase = randf_range(0.05, 0.28)
			b.sleeping = false
			b.apply_central_impulse(Vector3(randfn(0, 0.35), randf_range(0.5, 1.3), randfn(0, 0.35)) * b.mass)
			b.angular_velocity = Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5))
			if randf() < 0.4:
				arena.only_here(arena.spray.bind(b.position, Vector3.UP, 0.3))
				speaks("nerve_jolt", -9, 1.24)
		if t > TWITCHES:
			set_off()
		return true

	func set_off() -> void:
		mood = "crawls"
		t = 0.0
		phase = randf()
		think = 0.0
		said = Vector3.ZERO
		nearest = INF
		idle = 0.0
		door_time = 0.0
		way = (rest.hole - b.position).slide(Vector3.UP).normalized()
		if way == Vector3.ZERO:
			way = Vector3.FORWARD
		fray()
		var spots := bones.map(func(p: Dictionary) -> Transform3D: return p.mesh.global_transform)
		b.lock_rotation = true
		b.continuous_cd = false
		b.angular_velocity = Vector3.ZERO
		b.collision_mask = Arena.SOLID
		var under: Dictionary = arena.ray(b.position + Vector3.UP * 0.1, b.position + Vector3.DOWN * 1.2, Arena.SOLID)
		if under:
			b.position.y = under.position.y + 0.12
		b.rotation = Vector3.ZERO
		var shape: CollisionShape3D = b.get_child(0)
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.5, 0.22, 0.5) if gait != "trunk" else Vector3(0.75, 0.24, 0.75)
		if not b.physics_material_override:
			b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.friction = 0.0
		bones[0].mesh.top_level = true # or a hand that holds on would go along with the rest of the arm
		for i in bones.size(): # nothing jumps: the bones start from where the bones lay
			bones[i].mesh.global_transform = spots[i]
		for l in limbs:
			l.spot = Vector3.INF
		speaks("limb_pull", -3)

	# Green thread hangs out of where the part was torn off. The thread tells a crawling part from all the other parts that lie about.
	func fray() -> void:
		if is_instance_valid(thread):
			return
		thread = MeshInstance3D.new()
		thread.mesh = Arena.Heap.thread(0.1)
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := Gore.bounds(bones[0])
		var top := box.end.y if gait != "head" else box.position.y
		thread.position = Vector3(box.get_center().x, top, box.get_center().z)
		thread.scale = Vector3(maxf(box.size.x, 0.1) / 0.24, 1.5, maxf(box.size.z, 0.1) / 0.24)
		bones[0].mesh.add_child(thread)

	# From now on the part is one stiff piece again, the way the part lies.
	func stiffen() -> void:
		if not bones[0].mesh.top_level:
			return
		var spots := bones.map(func(p: Dictionary) -> Transform3D: return p.mesh.global_transform)
		bones[0].mesh.top_level = false
		for i in bones.size():
			bones[i].mesh.global_transform = spots[i]

	# A body like any other, that rolls and grips.
	func be_flesh() -> void:
		stiffen()
		b.lock_rotation = false
		b.continuous_cd = true # or a fast one goes through walls
		b.sleeping = false
		b.collision_mask = Arena.SOLID
		if b.physics_material_override:
			b.physics_material_override.friction = 0.8

	# Something else has hold of the part now.
	func tumble() -> void:
		if mood in ["sinks", "burnt", "borrowed"]:
			return
		be_flesh()
		mood = "flies"
		t = 0.0
		fast = 0.0

	func flies(_delta: float) -> bool:
		var now := b.linear_velocity.length()
		if fast - now > 13: # straight into a wall
			burst(b.linear_velocity.normalized())
			return false
		fast = now
		if now > 0.6:
			t = 0.0
		elif t > 0.7:
			if rest.may_go_on(self):
				set_off()
			elif not rest.is_open():
				mood = "lies"
		return true

	func floats(delta: float) -> bool:
		b.linear_velocity = b.linear_velocity.lerp(((held_at - b.position) * 5).limit_length(14), 1 - exp(-6 * delta))
		if t > 4.0:
			tumble()
		return true

	func crawls(delta: float) -> bool:
		if not rest.is_open():
			go_limp()
			return true
		var v := b.linear_velocity
		if t > 0.1 and ((v - said) * Vector3(1, 0, 1)).length() > 1.5 and v.length() > said.length() + 0.7 or v.y > 1.6 or v.y < -2.6: # the part was kicked, or there's no floor
			tumble()
			return true
		var to: Vector3 = rest.hole
		var pace := 1.0
		if led.is_finite() and rest.leads(): # the player who led is gone
			led = Vector3.INF
		if led.is_finite(): # after the one that counts
			to = led
			pace = clampf((led - b.position).slide(Vector3.UP).length() * 1.6, 0.35, 4.5)
		think -= delta
		idle += delta
		if think <= 0:
			think = randf_range(0.5, 0.9)
			route = arena.path(b.position, to)
			var far := route.size() + (b.position - to).length() * 0.1
			if far < nearest - 0.2:
				nearest = far
				idle = 0.0
		var off := (to - b.position) * Vector3(1, 0, 1)
		var there := off.length()
		var goes := off
		if (there > 2.4 or absf(to.y - b.position.y) > 1.2) and route.size() > 2:
			goes = (arena.cell_center(route[1].x, route[1].y) - b.position) * Vector3(1, 0, 1)
			if goes.length() < 0.7:
				route.remove_at(0)
			goes += goes.cross(Vector3.UP).normalized() * aside
		if there < HOLE and not led.is_finite():
			if rest.is_held_shut(): # the parts scrabble round the player's boots
				goes = goes.cross(Vector3.UP) * side + goes * -0.4
				pace = 0.8
			else:
				sink()
				return true
		if arena.shell:
			pace *= meets_door(delta)
		if goes.length() > 0.02:
			var turn := way.signed_angle_to(goes.normalized(), Vector3.UP)
			way = way.rotated(Vector3.UP, clampf(turn, -3.2 * delta, 3.2 * delta)).normalized()
			if absf(turn) > 1.2:
				pace *= 0.35
		said = way * SPEED[gait] * speeds * pace * rest.haste() * call(gait, delta)
		b.linear_velocity = Vector3(said.x, v.y, said.z)
		if smeared.distance_to(b.position) > 0.3:
			rest.smear(b.position + Vector3.DOWN * 0.1, way, 0.2 if gait in ["trunk", "slab"] else 0.12)
			smeared = b.position
		return true

	# A shut door. Arms and legs squeeze through underneath, one after the other. A part too big for the gap hammers on the door, and with
	# enough parts the door flies open.
	func meets_door(delta: float) -> float:
		var d: Dictionary = arena.shell.doors.get(door, {})
		if not d or d.broken or not d.shut or b.position.distance_to(d.node.global_position) > 1.9:
			door_time = 0.0
			door = Vector2i(-99, -99)
			for c: Vector2i in route.slice(0, 2):
				if arena.shell.doors.has(c) and arena.shell.doors[c].shut and not arena.shell.doors[c].broken:
					door = c
			return 1.0
		var off: Vector3 = b.position - d.node.global_position
		var far := off.dot(d.along)
		if absf(far) > 0.62:
			return 1.0
		door_time += delta
		idle = 0.0 if door_time < 9 else idle
		var many: int = rest.strays.filter(func(s: Stray) -> bool: return s.door == door and s.door_time > 0).size()
		if gait in ["arm", "leg", "stub"] and many < 3:
			if door_time > 1.3:
				through = d.along * -signf(far)
				mood = "squeezes"
				t = 0.0
				b.collision_mask = 0
				speaks("scrape", -8, 1.5)
			return 0.25
		if randf() < delta * 2.2: # the player hears the hammering from the other side
			d.speed -= signf(far) * randf_range(0.5, 1.3)
			var where: Vector3 = d.node.global_position + Vector3.UP * 0.3 + d.along * signf(far) * 0.1
			rest.sounds("limb_door", where, randf_range(0.91, 1.24))
			var dust = arena.burst(where, Color("6a5a44"), 6)
			dust.direction = d.along * signf(far) + Vector3.UP * 0.4
			dust.fastest = 3
		if rest.leads() and door_time * minf(many, 4) > 4.2:
			arena.shell.open_door(door, d.along * -signf(far), 5.9)
			rest.sounds("doorburst", d.node.global_position + Vector3.UP * 0.6, 1.25, -5)
		return 0.25

	# Flat on the floor, and through.
	func squeezes(_delta: float) -> bool:
		b.linear_velocity = through * 1.3 + Vector3.UP * 0.15
		var flat := Transform3D(Basis.from_scale(Vector3(1, 0.35, 1)), Vector3.ZERO)
		var low := b.position.y - 0.11
		way = through
		call(gait, 1 / 60.0)
		for bone: Dictionary in bones:
			var at_now: Transform3D = bone.mesh.global_transform
			at_now.origin.y -= low
			at_now = flat * at_now
			at_now.origin.y += low + 0.01
			bone.mesh.global_transform = at_now
		if t > 0.95:
			mood = "crawls"
			t = 1.0
			b.collision_mask = Arena.SOLID
			door_time = 0.0
			said = Vector3.ZERO
			b.linear_velocity = Vector3.ZERO
			think = 0.0
		return true

	# Whether the part can still get to the grave.
	func hopeful() -> bool:
		return waits < 99 and mood not in ["burnt", "borrowed"] and (mood != "crawls" or idle < STUCK)

	# --- How each kind of part goes. Each function poses the part, and returns how fast the part is at this moment ---

	func floor_here() -> float:
		return b.position.y - 0.11

	# The hand reaches ahead, slams down and stays, and the rest of the arm is dragged up to the hand, elbow in the air.
	func arm(delta: float) -> float:
		var l := limbs[0]
		var s := b.position + Vector3.DOWN * 0.03
		var right := way.cross(Vector3.UP)
		if not l.spot.is_finite():
			l.spot = s + way * 0.3 * big()
			l.takes = 0.24
			l.high = 0.24
		var pulls := l.u >= 1
		var ahead := (l.spot - s).dot(way)
		if l.walk(arena, s + way * 0.62 * l.long() + right * side * 0.12, Vector3.ZERO, Vector3.ZERO, 0.4 * l.long(), true, delta):
			side = -side
			speaks("fingernails", -4)
		drift(func() -> void: l.pose(s, l.tip, Vector3.UP + right * side * 0.5))
		return 2.3 * clampf(ahead / 0.3, 0.2, 1) if pulls else 0.15

	# One bone can't bend: the bone walks on both ends, like a pair of compasses.
	func stub(delta: float) -> float:
		var l := limbs[0]
		var long := l.long()
		phase += delta * 2.2 * speeds
		if phase >= 1:
			phase -= 1
			side = -side
			speaks("stub_flip", -6)
		var a := phase * PI
		var over := way * -cos(a) + (Vector3.UP * 0.72 + way.cross(Vector3.UP) * side * 0.6) * sin(a)
		var mid := Vector3(b.position.x, floor_here() + 0.06 + over.y * long / 2, b.position.z)
		var head := over * (1.0 if side > 0 else -1.0) # which end goes over
		drift(func() -> void: l.pose(mid - head * long / 2, mid + head * long / 2, Vector3.UP + way * 0.3))
		return sin(a) * PI / 2 * 0.62

	# The leg draws the knee up, and kicks forward. Then the leg lies there and quivers.
	func leg(delta: float) -> float:
		var l := limbs[0]
		var before := phase
		phase += delta / 0.8 * speeds
		var hip := b.position + way * 0.1
		var right := way.cross(Vector3.UP)
		if not l.spot.is_finite():
			l.spot = Limb.ground(arena, hip - way * 0.4 * l.long())
		var pace := 0.0
		var up := 0.03
		if phase < 0.5: # the foot comes after the knee
			var u := smoothstep(0.05, 0.5, phase)
			l.tip = Limb.ground(arena, hip - way * lerpf(0.95, 0.36, u) * l.long()) + Vector3.UP * 0.05 * sin(u * PI)
			l.spot = l.tip
			hip += Vector3(sin(t * 61), 0, cos(t * 53)) * 0.014
		elif phase < 0.72:
			var u := (phase - 0.5) / 0.22
			pace = 3.7
			up += sin(u * PI) * 0.2
			if before < 0.5:
				speaks("shin_slip", -4)
			l.tip = l.spot
		else:
			l.tip = l.spot
			if before < 0.72:
				speaks("shin_flop", -3)
				side = -side
		if phase >= 1:
			phase = 0.0
		drift(func() -> void: l.pose(hip + Vector3.UP * up, l.tip, Vector3.UP * 0.9 + right * side))
		return pace

	# The head rolls, and at every turn the head bites into the floor and hauls the rest over.
	func head(delta: float) -> float:
		var r := 0.2 * big()
		var a := fposmod(rolled, TAU)
		var bites := absf(a - PI / 2) < 0.35 # the mouth is on the floor
		var pace := 0.22 if bites else 1.5
		var before := rolled
		rolled += said.length() * delta / r
		if before < 0.01 or int((before - 1.2) / TAU) != int((rolled - 1.2) / TAU):
			speaks("floor_teeth", -3)
		var turn := Basis.looking_at(way) * Basis(Vector3.RIGHT, -rolled) * Basis(Vector3.BACK, sin(t * 2.1 + phase * 9) * 0.35)
		var shiver := Vector3(randfn(0, 0.006), 0, randfn(0, 0.006)) if bites else Vector3.ZERO
		drift(func() -> void: bones[0].mesh.global_transform = Transform3D(turn * big(), Vector3(b.position.x, floor_here() + r * 0.92, b.position.z) + shiver))
		return pace

	# Half of a body, on whatever arms or legs the half still has.
	func trunk(delta: float) -> float:
		var right := way.cross(Vector3.UP)
		phase += delta
		var down := limbs.filter(func(l: Limb) -> bool: return l.u >= 1).size()
		var heave := 0.0
		for l in limbs:
			heave += sin(PI * minf(l.u, 1)) * 0.5
		var frame := Basis(right, way, Vector3.UP) * Basis(Vector3.RIGHT, 0.24 + heave * 0.14) * Basis(Vector3.UP, sin(phase * 4) * 0.12)
		var mid := b.position + Vector3.UP * (0.04 + heave * 0.05)
		var pose := Transform3D(frame * big(), mid - frame * Gore.bounds(bones[0]).get_center() * big())
		drift(func() -> void:
			bones[0].mesh.global_transform = pose
			for f: Array in fixed:
				f[0].mesh.global_transform = pose * f[1]
			for l in limbs:
				var root: Vector3 = bones[0].mesh.global_transform * l.get_meta("on")
				var out := signf((l.get_meta("on") as Vector3).x)
				var home := root + way * (0.42 if l.arm else -0.34) * l.long() + right * out * 0.24 * l.big
				if l.walk(arena, home, Vector3.ZERO, said, (0.42 if l.arm else 0.34) * l.long(), down > limbs.size() / 2, delta):
					speaks("rib_drag", -4)
				l.pose(root, l.tip, Vector3.UP + right * out * 0.8 - way * (0.4 if l.arm else -0.2)))
		return 1.45 * down / limbs.size() + 0.1

	# Nothing left to hold on with. The slab humps along like a slug.
	func slab(delta: float) -> float:
		phase += delta * 1.5
		var hump := sin(phase * TAU)
		var right := way.cross(Vector3.UP)
		var frame := Basis(right, way, Vector3.UP) * Basis(Vector3.RIGHT, hump * 0.3)
		drift(func() -> void:
			var pose := Transform3D(frame * Basis.from_scale(Vector3(1, 1 - hump * 0.12, 1 + hump * 0.14)) * big(), b.position + Vector3.UP * maxf(hump, 0) * 0.07 - frame * Gore.bounds(bones[0]).get_center() * big())
			bones[0].mesh.global_transform = pose
			for f: Array in fixed:
				f[0].mesh.global_transform = pose * f[1])
		return maxf(cos(phase * TAU), 0) * 2.6

	# In the first moments the part comes out of however the part lay.
	func drift(posing: Callable) -> void:
		if t > 0.45:
			posing.call()
			return
		var was := bones.map(func(p: Dictionary) -> Transform3D: return p.mesh.global_transform)
		posing.call()
		for i in bones.size():
			var to: Transform3D = bones[i].mesh.global_transform
			var size := to.basis.get_scale()
			var a: Transform3D = was[i]
			bones[i].mesh.global_transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), 0.2)).scaled_local(size), a.origin.lerp(to.origin, 0.2))

	# --- The end of a part ---

	# The player's arrows stay where the part was.
	func be_gone() -> void:
		for bone: Dictionary in bones:
			for arrow: Node3D in bone.mesh.get_children().filter(func(n: Node) -> bool: return n.is_in_group("arrows")):
				arrow.reparent(arena.level)
				var under: Dictionary = arena.ray(b.position + Vector3.UP * 0.5, b.position + Vector3.DOWN * 3, Arena.SOLID)
				arrow.global_transform = Transform3D(Basis.from_euler(Vector3(-0.06, randf() * TAU, 0)), (under.position if under else b.position) + Vector3(randfn(0, 0.2), 0.05, randfn(0, 0.2)))
		b.queue_free()

	# dives: not into the grave, but into the floor right where the part is.
	func sink(dives := false) -> void:
		mood = "sinks"
		into = rest.hole if not dives else b.position
		t = 0.0
		b.freeze = true
		b.collision_layer = 0
		b.linear_velocity = Vector3.ZERO
		stiffen()
		held_at = b.position
		arena.dig(into + Vector3.UP * 0.1, 0.5 if not dives else 1.1)
		speaks("dives_in")
		if dives:
			speaks("soil", 2, 1.1)

	# Feet first, or whatever the part has, and the last the player sees of the part is a hand.
	func sinks(_delta: float) -> bool:
		var u := t / 0.75
		var down := smoothstep(0.15, 1, u)
		var here := held_at.lerp(into, smoothstep(0, 0.5, u)) + Vector3.DOWN * down * 0.8
		if limbs and gait in ["arm", "leg", "stub"]:
			limbs[0].pose(here + Vector3.UP * 0.1, here + Vector3.UP * limbs[0].long() + Vector3(sin(t * 17), 0, cos(t * 13)) * 0.16, way)
		else:
			b.position = here
		if u >= 1:
			rest.takes_in(self)
			be_gone()
			return false
		return true

	func go_limp() -> void:
		if not is_instance_valid(b) or mood == "borrowed":
			return
		be_flesh()
		Arena.rid(thread)
		b.apply_central_impulse(Vector3(randfn(0, 0.5), 1.2, randfn(0, 0.5)) * b.mass)
		mood = "lies"
		waits = INF
		lived = PATIENCE - randf_range(4, 9)
		t = 0.0

	# A shot. The shot takes a piece out of the part, and two or three shots are the end.
	func shot(from: Vector3, dir: Vector3, force: float) -> void:
		for bone: Dictionary in bones:
			var met: Variant = Gore.meet(bone, from - dir * 1.5, dir)
			if met == null:
				continue
			Gore.carve(bone, met, clampf(0.05 + force * 0.008, 0.08, 0.17))
			bone.erase("torn")
			Gore.loose(bone)
			falls_apart()
			Gore.dress(bone.mesh, bone, bone.cells)
			break
		hits += force / 10
		arena.spray(from, dir, 0.7)
		if hits >= 1.5 or randf() < 0.25 and not is_yours():
			burst(dir)
			return
		tumble()
		b.linear_velocity = dir * force * 0.55 + Vector3.UP * 2.2
		b.angular_velocity = Vector3(randfn(0, 9), randfn(0, 9), randfn(0, 9))
		speaks("dead_hit", 0, 1.2)
		rest.tell("fly", self, b.linear_velocity)

	# After a shot: what hangs on nothing any more falls alone, and lies still.
	func falls_apart() -> void:
		var first: Dictionary = bones[0]
		if gait == "head" or b.has_meta("worth"):
			return
		stiffen()
		var ons: Array = limbs.map(func(l: Limb) -> Array: return l.bones) + fixed.map(func(f: Array) -> Array: return [f[0]]) if gait in ["trunk", "slab"] else [bones.slice(1)] if bones.size() > 1 else []
		var gone := []
		for k: int in Arena.Wounds.shot_apart(first, ons.map(func(on: Array) -> Dictionary: return on[0])):
			arena.add_gib(ons[k][0], null, b.linear_velocity + Vector3(randfn(0, 1), 2, randfn(0, 1)), ons[k].slice(1))
			for bone: Dictionary in ons[k]:
				gone.append(bone.mesh)
				bone.mesh.hide()
				bone.mesh.queue_free()
		if first.has("cells"): # the shot may have met only the shin
			Gore.dress(first.mesh, first, first.cells)
		if gone:
			bones = bones.filter(func(bone: Dictionary) -> bool: return bone.mesh not in gone)
			limbs.clear()
			fixed.clear()
			sort_out()

	func kick(speed: Vector3) -> void:
		tumble()
		b.linear_velocity = speed
		b.angular_velocity = Vector3(randfn(0, 11), randfn(0, 11), randfn(0, 11))
		rest.tell("fly", self, speed)

	# There's nothing left that could crawl.
	func burst(dir: Vector3, flat := false) -> void:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			return
		for bone: Dictionary in bones:
			rest.shatter(bone, 1 if flat else 2, dir)
		arena.spray(b.position + Vector3.UP * 0.1, (dir + Vector3.UP).normalized(), 1.4)
		speaks("plop" if not flat else "squash", 2)
		b.remove_from_group("gibs")
		rest.spent(self, "burst")
		be_gone()

	func burn(push := Vector3.ZERO) -> void:
		if mood == "burnt":
			return
		tumble()
		mood = "burnt"
		t = 0.0
		for bone: Dictionary in bones:
			for m: Node in [bone.mesh] + bone.mesh.get_children():
				if m is MeshInstance3D:
					m.material_override = Arena.burnt
		b.linear_velocity += push + Vector3.UP * 1.5
		speaks("catch_fire", -3, 1.3)
		rest.spent(self, "burnt")

	func burnt(delta: float) -> bool:
		if randf() < delta * 22 and t < 2.4:
			arena.only_here(arena.city.kaboom.flame.bind(b.position + Vector3.UP * 0.1, randf_range(0.1, 0.2), 4))
		if t < 1.2 and randf() < delta * 9: # the part still tries
			b.apply_central_impulse(Vector3(randfn(0, 1), 1.6, randfn(0, 1)) * b.mass)
		if t > 6:
			be_gone()
			return false
		return true

# --- All parts ---

var arena: Node3D
var level: Node3D # the floor the parts are on
var strays: Array[Stray] = []
var hole := Vector3.INF # the grave all parts want to get to
var inside: Array = [] # the parts in the grave: {id, bones, worth}. The parts go on with the player
var bones_of := {} # id: the pieces of the part with that id, for when the heap comes out
var killed := 0 # on this floor
var risen := false # and a heap only rises once on each floor
var met := false # the player knows what comes of the parts
var rose := 0 # the floor where the heap came out, or the grave caved in
var pulped := 0 # stamped to pulp in the grave on this floor
var caved := false # the grave is shut for good
var follows := INF # seconds until the parts from below are up here too
var gift := {} # what's held out to you: {what, limb, box, at, t, taken}
var pointing := 0.0 # seconds the arrow is still there
var hushed := false # the player has been told why the floor isn't over yet
var followed := false # and that the parts come along
var named := false # and what comes of all that
var clock := 0.0
var next_tear := 0.0
var next_dive := 0.0
var eased := 0.0 # seconds that nothing big has been going on
var tearing: Array = [] # [body, which piece, seconds left]
var told := 0.0
var since := 0.0 # there was enough in there
var silence := 0.0 # seconds that everybody's dead
var pull := 1.0 # how much of a hurry the parts are in
var smears := MultiMeshInstance3D.new()
var smeared := 0
var earth: Node3D # what moves in the grave
var clods: MultiMeshInstance3D
var clod_at: Array = []
var gropes: Array = [] # arms that stick out of the grave: {limb, at, seed, up}
var stares: Array = [] # and heads
var lamp: OmniLight3D
var swell := 0.0 # how high the earth stands, 0-1
var shaken := 0.0
var beast: Node3D # the heap that came out of the grave
var digs := -1.0 # seconds since the parts left the grave for another grave, right in front of the player,
var dug := false # and only once
var waited := 0.0 # for you to look that way
var digs_from := Vector3.INF
var digs_to := Vector3.INF
var seen_for := 0.0 # and how long the player has had the parts' grave in view
var recipes := {} # what a heap that a friend's machine made consists of: tag: list

func _init(from: Node3D) -> void:
	arena = from
	name = "rest"
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2.ONE
	m.instance_count = SMEARS
	m.visible_instance_count = 0
	smears.multimesh = m
	smears.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smears.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(smears)

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# Whether anything moves on this floor. Not where a boss is, not where you have a job to do already, and not on one that hangs from a
# crane or splits in two, which has enough to do already.
func is_open() -> bool:
	return arena.wave >= FROM and arena.wave % Arena.BOSS_EVERY != 0 and not risen and not caved and not arena.next and not arena.over and not arena.is_dark() and not arena.crane and not arena.rift and (not arena.goal or arena.goal.kind == "marked" and not arena.goal.done)

# Whether the parts come out of the ground on this floor, if there are enough parts. Elsewhere the parts only go down.
func may_rise() -> bool:
	return (not met or arena.wave >= rose + AGAIN) and not arena.rush.calls() # while the bell swings the fight is a bet about the enemies on the floor

func needs() -> int:
	return NEEDS if is_hungry() else ENOUGH

# The player has never met the heap, in any run. Then the heap comes on the first floor with crawling parts, as the end of the floor: when all other
# enemies are dead, in front of the player, and small. The heap was wasted in the middle of a tide, behind the player's back.
func is_first() -> bool:
	return not met and arena.hud.learnt("heap") == 0

# The heap is out, and the heap is enough for the player: no tide on top of the heap.
func fights() -> bool:
	return is_instance_valid(beast) and beast.health > 0 and not beast.is_queued_for_deletion()

func crawling() -> int:
	return strays.filter(func(s: Stray) -> bool: return s.mood not in ["lies", "burnt", "borrowed"]).size()

func under() -> int:
	return inside.reduce(func(sum: int, remains: Dictionary) -> int: return sum + remains.worth, 0)

# The parts in the grave or on the way.
func coming() -> int:
	return under() + strays.reduce(func(sum: int, s: Stray) -> int: return sum + (s.worth() if s.hopeful() else 0), 0)

# Share of this floor's enemies that are dead.
func share() -> float:
	return float(killed) / maxi(killed + arena.alive + arena.to_spawn, 1)

func may_wake(s: Stray) -> bool:
	return leads() and is_open() and crawling() < MOST and under() + s.worth() <= UNDER and find_hole(s.at())

func may_go_on(s: Stray) -> bool:
	return is_open() and hole.is_finite() and s.lived >= 0

# The parts hurry when time is nearly up, and the more parts are in the grave the harder the grave pulls. Once all enemies are dead the parts run.
func haste() -> float:
	return pull

# All enemies are dead, and the floor is quiet. But the floor isn't over yet: the parts left over are still on the way. For so long and no longer,
# and only if there are enough parts. Stop the parts, and the floor is over.
func unfinished() -> bool:
	return leads() and is_open() and digs >= 0 or leads() and is_open() and may_rise() and arena.wave > 0 and silence < SILENCE + (DIGS + LOOKS if dug else 0.0) and coming() + tearing.size() + (givers(false).size() * 2 if is_hungry() else 0) >= needs()

# Whether everything counts and the dead give up the missing parts. Only until the player has met the heap. After that the heap is all the player's
# own doing, and in later runs the dead only help on some floors, or the heap would come on the same floor every time.
func is_hungry() -> bool:
	return not met and (arena.hud.learnt("heap") == 0 or absi(hash("%d/%d/hungry" % [arena.tower_seed, arena.wave])) % 100 < LUCK * 100)

# Bodies whole enough to lose an arm or a leg. now: bodies that have lain still for a moment.
func givers(now := true) -> Array:
	return get_tree().get_nodes_in_group("bodies").filter(func(e: Node3D) -> bool:
		if e.blown or e.stake or e.kind in ["floater", "gargoyle"] or e.own != 11 or e.pieces.size() != 11 or e.rising > 0 or [2, 3, 4, 5].all(func(i: int) -> bool: return e.pieces[i].has("gone")):
			return false
		return not now or e.parts and e.left < e.BODY_TIME - 1.8 and e.parts[0].linear_velocity.length() < 0.4 and not tearing.any(func(tear: Array) -> bool: return is_same(tear[0], e)))

# --- From a body to a stray ---

# A part has come off a body. b: the rigid body that falls. pieces: all pieces that hang together in the part. i: which piece the first of the pieces was.
# told: the leader's machine says that this part moves.
func keep(b: RigidBody3D, who: Node3D, i: int, pieces: Array, told_so := false) -> void:
	if not b or not is_open() or (who.blown or who.burst and not is_hungry()) and not told_so or who.boss or who.kind == "floater" and i in [0, 6]: # what's blown apart is gone for good
		return
	if pieces.any(func(p: Dictionary) -> bool: return not p.has("what")):
		return
	var life: Variant = b.get_meta("life") if b.has_meta("life") else null
	if life is Tween:
		life.kill()
	var s := Stray.new()
	s.rest = self
	s.arena = arena
	s.id = who.tag << 6 | (i & 63)
	s.b = b
	s.waits = randf_range(LIES[0], LIES[1])
	var m: MeshInstance3D = b.get_child(1)
	var others := m.get_children().slice(-(pieces.size() - 1)) if pieces.size() > 1 else []
	for k in pieces.size():
		s.bones.append(bone_of(pieces[k], m if k == 0 else others[k - 1], who.size))
		if is_instance_valid(pieces[k].get("mesh")): # the player's arrows go along with the part, and the player gets the arrows back when the part is done for
			for arrow: Node in pieces[k].mesh.get_children().filter(func(n: Node) -> bool: return n.is_in_group("arrows")):
				arrow.reparent(s.bones[k].mesh)
	s.sort_out()
	b.set_meta("stray", s)
	strays.append(s)
	var waiting := strays.filter(func(o: Stray) -> bool: return o.mood == "lies" and not (is_instance_valid(o.b) and o.b.has_meta("worth")))
	if waiting.size() > LYING: # the part's body may be gone already
		Arena.rid(waiting[0].b)
		strays.erase(waiting[0])

# Shot down to a chest with no more than two arms or legs on the chest: such a wreck is as good as half of a body.
static func is_wreck(e: Node3D) -> bool:
	return e.own == 11 and not e.pieces[0].has("gone") and e.pieces[0].get("left", 1.0) > 0.4 and [2, 3, 4, 5].filter(func(i: int) -> bool: return not e.pieces[i].has("gone")).size() < 3

# An enemy cut in half comes apart into the pieces that still hang together.
func part_ways(e: Node3D, told_so := false) -> void:
	for r in e.pieces.size():
		var torso: Dictionary = e.pieces[r]
		if torso.root != Vector3.ZERO or torso.has("gear") or torso.has("gone") or torso.has("on") and not e.pieces[torso.on].has("gone"):
			continue
		var on := range(1, e.pieces.size()).filter(func(j: int) -> bool: return e.pieces[j].get("on", -1) == r and not e.pieces[j].has("gone") and not e.pieces[j].has("gear"))
		for k: int in Arena.Wounds.shot_apart(torso, on.map(func(j: int) -> Dictionary: return e.pieces[j])):
			e.sever(on[k], Vector3.UP * 2)
		var all := [r]
		for k: int in all: # the list grows during the loop
			for j in range(1, e.pieces.size()):
				if e.pieces[j].get("on", -1) == k and not e.pieces[j].has("gone") and not e.pieces[j].has("gear") and j not in all:
					all.append(j)
		var with := all.slice(1).map(func(j: int) -> Dictionary: return e.pieces[j])
		var b: RigidBody3D = arena.add_gib(torso, null, torso.part.linear_velocity if torso.has("part") else Vector3.ZERO, with)
		keep(b, e, r, [torso] + with, told_so)
	e.remove_from_group("bodies")
	e.queue_free()

# --- Every step ---

func _physics_process(delta: float) -> void:
	if arena.level != level:
		settle()
	clock += delta
	for s in strays.duplicate():
		if not s.step(delta):
			strays.erase(s)
	if hole.is_finite():
		churn(delta)
	if digs >= 0:
		burrows(delta)
	if gift:
		hold_out(delta)
	sweep()
	if not arena.hud.signs.is_busy(): # the arrow is for when the player has time to look
		pointing -= delta
	var alone: bool = arena.alive == 0 and arena.to_spawn == 0 and arena.debt.phase == ""
	silence = silence + delta if alone and is_open() else 0.0
	if silence > 0.6 and not hushed and may_rise() and coming() >= needs():
		hushed = true
		pointing = SILENCE
		if not met and arena.hud.learnt("crawls") < 3:
			arena.hud.learn.call("crawls")
			arena.hud.announce("NOT EVERYTHING IS DEAD\ntorn-off limbs still crawl")
	if not leads():
		return
	if is_open():
		follows -= delta
		if follows <= 0:
			follows = INF
			come_along()
		pull = move_toward(pull, 3.3 if alone else 1 + 0.35 * minf(under() / 8.0, 1) + 0.6 * smoothstep(0.5, 0.95, share()), delta * 1.5)
		if alone:
			for s in strays:
				s.waits = minf(s.waits, 0.3) if s.waits < 99 else s.waits
		feed(delta)
		rouse(delta)
	told -= delta
	if arena.coop and told <= 0 and (strays or hole.is_finite()):
		told = TELLS
		say_where()

# On to another floor. What still lay about stays there, but what's in the grave goes up inside the tower, along with you.
func settle() -> void:
	level = arena.level
	for s in strays:
		Arena.rid(s.b)
	strays.clear()
	if risen or caved:
		inside.clear()
	tearing.clear()
	var there := {}
	for remains: Dictionary in inside:
		there[remains.id] = remains.bones
	bones_of = there
	recipes.clear()
	killed = 0
	risen = false
	caved = false
	pulped = 0
	hushed = false
	pointing = 0.0
	follows = 6.0 if inside else INF
	digs = -1.0
	dug = false
	seen_for = 0.0
	beast = null
	since = 0.0
	eased = 0.0
	silence = 0.0
	pull = 1.0
	hole = Vector3.INF
	close_up()
	smeared = 0
	smears.multimesh.visible_instance_count = 0

# All the parts that the player let get away on the floors below are here already.
func come_along() -> void:
	if inside and find_hole(arena.player.position - arena.player.basis.z * 4):
		tell_all("along", 0, hole)
		welcome()

func welcome() -> void:
	for remains: Dictionary in inside:
		show_some(remains)
	shaken = 1.0
	sounds("came_along", hole)
	arena.dig(hole + Vector3.UP * 0.2, 2.0)
	if not followed and arena.hud.learnt("came along") < 2:
		followed = true
		arena.hud.learn.call("came along")
		arena.hud.announce("THE LIMBS CAME UP WITH YOU\nwhat you let get away below is in this grave")

func died(_e: Node3D) -> void:
	killed += 1

# Bodies that lie about cut in half get going too. And when there are too few parts altogether, the dead give something up: an arm of a
# body that has lain there for a while starts to jerk, and tears loose from the shoulder.
func feed(delta: float) -> void:
	for tear: Array in tearing.duplicate():
		tear[2] -= delta
		var e: Node3D = tear[0] if is_instance_valid(tear[0]) else null
		if not e or not e.parts or e.pieces[tear[1]].has("gone") or not e.pieces[tear[1]].has("part") or not e.is_in_group("bodies"):
			tearing.erase(tear)
			continue
		var limb: RigidBody3D = e.pieces[tear[1]].part
		limb.sleeping = false
		if randf() < 0.3:
			limb.apply_central_impulse(Vector3(randfn(0, 1.2), randf_range(0.6, 2.4), randfn(0, 1.2)) * limb.mass)
			if randf() < 0.3:
				arena.play("limb_pull", limb.position, 0.77, 2)
		if tear[2] <= 0:
			tearing.erase(tear)
			var off: Vector3 = (limb.position - e.parts[0].position).normalized()
			e.touched = 2.5
			e.sever(tear[1], off * 2.2 + Vector3.UP * 2.4)
			arena.spray(limb.position, off, 1.2)
			if strays:
				strays[-1].waits = 0.35
	next_tear -= delta
	if next_tear > 0:
		return
	next_tear = 0.4 if silence <= 0 else 0.15
	for e in get_tree().get_nodes_in_group("bodies"):
		if (e.pieces.size() > e.own or is_wreck(e)) and e.parts and not e.blown and (not e.burst or is_hungry()) and not e.stake and e.left < e.BODY_TIME - 2.4 and e.parts[0].linear_velocity.length() < 0.5 and not e.is_queued_for_deletion() and e.kind != "floater":
			part_ways(e)
			return
	if not is_hungry() or share() < 0.18 or coming() + tearing.size() >= NEEDS + 6 or strays.size() > MOST or tearing.size() > (1 if silence <= 0 else 4):
		return
	var good := givers()
	if not good:
		return
	var e: Node3D = good.pick_random()
	if silence > 0 and hole.is_finite(): # the bodies nearest to the grave
		good.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(hole) < b.position.distance_squared_to(hole))
		e = good[0]
	var limbs := [3, 5, 2, 4].filter(func(i: int) -> bool: return not e.pieces[i].has("gone") and e.pieces[i].has("part"))
	if limbs:
		tearing.append([e, limbs.pick_random(), randf_range(0.7, 1.1)])
		next_tear = randf_range(0.5, 1.2) if silence <= 0 else 0.15

# Whether the time for the heap has come.
func rouse(delta: float) -> void:
	var many := under()
	if not may_rise() or digs >= 0:
		return
	if silence > DIVES and not is_held_shut() and hole.is_finite(): # one after another, all over the floor
		next_dive -= delta
		var all := strays.filter(func(s: Stray) -> bool: return s.mood in ["crawls", "twitches"] and s.hopeful())
		if next_dive <= 0 and all:
			next_dive = minf(0.12, 1.2 / all.size())
			all.pick_random().sink(true)
	if silence > 0: # the heap is waiting for the last parts alone
		var near := strays.any(func(s: Stray) -> bool: return s.hopeful() and (many < needs() + 2 or s.at().distance_to(hole) < 9))
		if many >= (SCANT if is_hungry() else ENOUGH) and not is_held_shut() and (not near and not tearing or silence > SILENCE - 1 or many >= (FULL if not is_first() else SMALL)):
			if not is_first():
				rise()
			elif is_ready(delta):
				rise(true)
		return
	eased = eased + delta if not is_first() and arena.stage.free_for("heap") else 0.0
	if eased < BREATHER: # the heap shares the stage with no other enemy
		return
	if many >= needs() - 3 and pointing < -40: # the heap won't be long
		pointing = 6.0
	if many < needs() or share() < WELL and arena.to_spawn + arena.alive > 2 or not hole.is_finite(): # the parts came along, and haven't got a grave up here yet
		return
	since += delta
	var more := strays.filter(func(s: Stray) -> bool: return s.mood == "crawls" and s.at().distance_to(hole) < 9).size()
	if many < FULL and more > 2 and since < PATIENT: # the more the better
		return
	if is_held_shut() and since < 25 and arena.to_spawn + arena.alive > 1: # the player is standing on the grave. The heap won't be long
		shaken = 1.0
		return
	rise()

# Whether the player is looking at the parts' grave, and the floor has been quiet for a moment. If the player isn't looking, the parts dig on to where the player is.
func is_ready(delta: float) -> bool:
	if silence < QUIET:
		return false
	seen_for = seen_for + delta if in_view(hole, 0.72) else 0.0
	if dug:
		waited += delta
		return seen_for > 0.4 or waited > LOOKS
	if seen_for == 0 and people().size() < 2 and not arena.player.down:
		var to := in_front()
		if to.is_finite():
			dug = true
			waited = 0.0
			tell_all("digs", 0, to)
			digs_on(to)
			return false
	return seen_for > 0.7 or silence > SILENCE - 1

# The floor is quiet, and the heap is about to come for the first time: the lamps go down.
func looms() -> bool:
	return digs >= 0 or silence > 1 and is_first() and under() >= SCANT

func in_view(at: Vector3, wide: float) -> bool:
	var p = arena.player
	var off: Vector3 = (at - p.position) * Vector3(1, 0, 1)
	return off.length() > 4.5 and off.length() < 15 and off.normalized().dot((-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized()) > wide and absf(at.y - p.position.y) < 4 \
			and arena.ray(p.camera.global_position, at + Vector3.UP * 0.9, Arena.WORLD).is_empty()

# The best place in front of you: a grave, or open floor.
func in_front() -> Vector3:
	var p = arena.player
	var view: Vector3 = (-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var ground: float = arena.floor_y(arena.wave)
	var best := -INF
	var found := Vector3.INF
	var all: Array = arena.spawns.duplicate()
	var graves := all.size()
	for c: Vector2i in arena.map:
		if arena.map[c] == "." and not Floors.near_stairs(c) and Floors.WAYS.all(func(way: Vector2i) -> bool: return arena.map.get(c + way, " ") in ".S"):
			all.append(arena.cell_center(c.x, c.y) + Vector3.UP * ground)
	for i in all.size():
		var off: Vector3 = (all[i] - p.position) * Vector3(1, 0, 1)
		var good: float = 7 * view.dot(off.normalized()) - absf(off.length() - 7.5) * 0.5 + (1.5 if i < graves else 0.0)
		if off.length() > 5.5 and off.length() < 14 and good > best and arena.ray(p.camera.global_position, all[i] + Vector3.UP * 0.9, Arena.WORLD).is_empty():
			best = good
			found = all[i]
	return found

func digs_on(to: Vector3) -> void:
	if not hole.is_finite():
		return
	digs = 0.0
	digs_from = hole
	digs_to = to
	shaken = 1.0
	sounds("burrow_in", hole)

# All parts at once, under the floor: the earth breaks open along the way to the player.
func burrows(delta: float) -> void:
	var before := digs
	digs += delta
	var k := clampf(digs / DIGS, 0, 1)
	if int(digs / 0.07) != int(before / 0.07) and digs < DIGS:
		var at := digs_from.lerp(digs_to, k * k * (3 - 2 * k)) + Vector3(randfn(0, 0.25), 0.1, randfn(0, 0.25))
		arena.only_here(arena.dig.bind(at, 1.5))
		arena.only_here(arena.mark.bind(at + Vector3.UP * 0.02, Vector3.UP, randf_range(0.8, 1.5), Color("2f2015", 0.5)))
		if is_instance_valid(earth):
			arena.sounds.engine(earth, "under_tiles", 0.75 + 0.48 * k, k * 4, at)
		arena.player.rattle(0.25 + 0.35 * k)
	if digs < DIGS:
		return
	if is_instance_valid(earth):
		arena.hush(earth.get_node_or_null("motor_under_tiles"))
	digs = -1.0
	if risen or caved or arena.next:
		return
	open_up(digs_to)
	for remains: Dictionary in inside:
		if remains.bones:
			show_some(remains)
	shaken = 1.0

# What a small one is made of: some of everything, and bodies first.
func some_of(all: Array) -> Array:
	var kinds := {chest = [], leg = [], arm = [], head = []}
	for remains: Dictionary in all:
		var first := name_of(remains.bones[0])
		kinds["chest" if first in ["chest", "hips"] else "head" if first == "head" else "arm" if first in ["arm", "hand"] else "leg"].append(remains)
	for missing in LEAST - all.size():
		kinds.leg.append(scraps(1, 0)[0].merged({id = -100 - missing}, true))
	var chosen := []
	var many := 0
	while chosen.size() < mini(SMALL, maxi(all.size(), LEAST)) and (many < BONES or chosen.size() < 5):
		for kind: String in ["chest", "leg", "arm", "leg", "head", "arm", "leg"]:
			if kinds[kind] and chosen.size() < SMALL and many < BONES:
				chosen.append(kinds[kind].pop_front())
				many += chosen[-1].bones.size()
	return chosen

# small: with no more parts than SMALL.
func rise(small := false) -> Node3D:
	if not hole.is_finite(): # out of nowhere, the heap would take the whole world along
		return null
	risen = true
	met = true
	rose = arena.wave
	for remains: Dictionary in inside: # another player led until now, and this machine never saw some of the parts
		if not remains.bones:
			remains.bones = bones_of.get(remains.id, [])
		if not remains.bones:
			remains.bones = scraps(1)[0].bones
	if small:
		inside = some_of(inside)
	if inside.size() < 3:
		return null
	var plan := arrange(inside)
	var e: Node3D = arena.make_enemy("heap")
	e.plan = plan
	if small and not arena.coop: # friends only know what the heap is made of
		e.sturdy = STURDY
	e.position = hole
	if arena.coop:
		arena.coop.net.tell("rest", ["rises", e.tag, hole, recipe(plan)])
	arena.game.add_child(e)
	beast = e
	arena.alive += 1
	if arena.coop:
		arena.coop.born(e, arena.coop.net.me, -1)
	comes_out()
	return e

# For the console and tests: a heap of so many pieces that no player shot off. chests: how many of the pieces are chests.
func out_of_nothing(many: int, chests := -1) -> Node3D:
	inside = scraps(many, chests)
	if not hole.is_finite():
		var near: Array = arena.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(arena.player.position) > 5)
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(arena.player.position) < b.distance_to(arena.player.position))
		hole = near[0] if near else arena.ways.pick_grave()
	return rise()

# The earth gives way, and whatever still crawls has come too late.
func comes_out() -> void:
	risen = true
	met = true
	rose = arena.wave
	inside.clear()
	tearing.clear()
	for s in strays:
		if s.mood not in ["burnt", "lies"]:
			s.go_limp()
	get_tree().create_timer(0.95, false).timeout.connect(let_out)

# The arms and heads that stuck out of the grave are part of the heap now, and the earth falls in and lies still.
func let_out() -> void:
	for g: Dictionary in gropes:
		for bone: Dictionary in g.limb.bones:
			bone.mesh.queue_free()
	for g: Dictionary in stares:
		g.bone.mesh.queue_free()
	gropes.clear()
	stares.clear()
	shaken = 1.0
	if is_instance_valid(lamp):
		var out := lamp.create_tween()
		out.tween_interval(2.2)
		out.tween_callback(func() -> void: hole = Vector3.INF) # the grave doesn't move any more
		out.tween_property(lamp, "light_energy", 0.0, 0.8)

# --- The grave ---

# The darkest place there is, not too far from where the parts lie, and not right at the player's feet.
func find_hole(near_to: Vector3) -> bool:
	if hole.is_finite():
		return true
	var lamps: Array = arena.level.find_children("*", "OmniLight3D", true, false).filter(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0.1)
	var best := -INF
	var found := Vector3.INF
	for at: Vector3 in arena.spawns:
		var dark := 14.0
		for l: Light3D in lamps:
			dark = minf(dark, l.global_position.distance_to(at))
		var good: float = dark - absf(at.distance_to(near_to) - 7) * 0.9 - (6.0 if at.distance_to(arena.player.position) < 5 else 0.0)
		if good > best:
			best = good
			found = at
	if not found.is_finite():
		return false
	open_up(found)
	tell_all("opens", 0, hole)
	return true

func open_up(at: Vector3) -> void:
	hole = at
	if arena.spawns.size() > 3: # nobody else comes out of that one
		arena.spawns = arena.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(at) > 0.5)
	close_up()
	hole = at
	earth = Node3D.new()
	earth.position = at
	add_child(earth)
	clods = MultiMeshInstance3D.new()
	clods.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), 54, "colors")
	clods.material_override = Arena.ink(arena.dirt)[0]
	clod_at.clear()
	for i in clods.multimesh.instance_count:
		var a := i * 2.399
		var far := sqrt((i + 0.5) / clods.multimesh.instance_count)
		clod_at.append([Vector3(cos(a) * far * 0.72, 0, sin(a) * far * 0.92), randf_range(0.14, 0.3), randf() * TAU, 1 - far])
		clods.multimesh.set_instance_color(i, ([Color("3a2818"), Color("261a10"), Color("4a3420"), Color("33251a")][i % 4] as Color).darkened(randf() * 0.3))
	earth.add_child(clods)
	lamp = Arena.lamp_of(GREEN, 7.5, 0)
	lamp.position.y = 0.9
	earth.add_child(lamp)
	sounds("hole_wakes", at)
	pointing = 7.0
	arena.hud.teach("grave", "NOTHING IS GONE\nstop the limbs before the limbs reach the grave", func() -> bool: return is_open() and hole.is_finite() and (arena.alive + arena.still_to_come() > 0 or unfinished())) # not in the step between the last enemy and the end of the floor

func close_up() -> void:
	Arena.rid(earth)
	earth = null
	gropes.clear()
	stares.clear()
	swell = 0.0
	hole = Vector3.INF

# A player stands on the grave.
func is_held_shut() -> bool:
	return hole.is_finite() and people().any(func(p: Vector3) -> bool: return absf(p.y - hole.y) < 1 and ((p - hole) * Vector3(1, 0, 1)).length() < 0.95)

func people() -> Array:
	var all := [arena.player.position] if not arena.player.down else []
	if arena.coop:
		all.append_array(arena.coop.standing().values())
	return all

# The earth heaves like something breathing, more the more parts are underneath, and the parts in the grave stick out and feel about for the player.
func churn(delta: float) -> void:
	if not is_instance_valid(earth):
		return
	var many := under()
	swell = lerpf(swell, -0.9 if caved else 0.06 if arena.next else clampf(many / 11.0, 0.06, 1.7), 1 - exp(-delta * (2 if not caved else 5)))
	shaken = move_toward(shaken, 0, delta * 1.6)
	var hard := 0.35 + minf(many / 10.0, 1) + shaken * 2
	var breath := sin(clock * (1.6 + hard)) * 0.5 + 0.5
	if arena.player.position.distance_squared_to(hole) < 900:
		for i in clod_at.size():
			var c: Array = clod_at[i]
			var moves := sin(clock * (2.3 + i % 5 * 0.7) * (0.7 + hard * 0.5) + c[2])
			var up: float = 0.05 + c[3] * swell * (0.5 + 0.16 * breath) + maxf(moves, 0) * 0.09 * hard
			clods.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(moves * 0.4 * hard, c[2], moves * 0.3)).scaled_local(Vector3(1, 0.8, 1) * c[1] * (1 + shaken * 0.2)), c[0] * (1 + swell * 0.18) + Vector3.UP * up))
	lamp.light_energy = (0.25 + 1.5 * swell + shaken * 0.8) * (0.45 + 0.55 * breath) if not caved else lerpf(lamp.light_energy, 0.8, 1 - exp(-delta * 2))
	lamp.light_color = GREEN if not caved else Color("ffd9a0")
	var me: Vector3 = arena.player.position + Vector3.UP * 0.9
	for g: Dictionary in gropes:
		g.up = move_toward(g.up, 0.0 if arena.next else 1.0 if shaken < 0.6 else 0.3, delta * 1.5) # once the floor is over the arms go down, and up inside the tower
		g.root = hole + g.at + Vector3.UP * (swell * 0.32 + 0.06) # where the arm leaves the earth
		var root: Vector3 = g.root
		var l: Limb = g.limb
		var deep := lerpf(l.long() + 0.15, minf(0.16, l.long() * 0.3), g.up)
		var feel := Vector3(sin(clock * 2.1 + g.seed) * 0.45, 1.0, cos(clock * 1.7 + g.seed * 3) * 0.45)
		var to := me - root
		if to.length() < 3.4: # the arm knows where the player is
			feel = feel.normalized().lerp(to.normalized() * Vector3(1, 0, 1) + Vector3.UP * 0.75, 0.6)
		g.tip = (g.tip as Vector3).lerp(root + feel.normalized() * maxf(l.long() - deep, 0.05) * (0.88 + 0.12 * sin(clock * 5 + g.seed)), 1 - exp(-delta * 7))
		l.pose(root, g.tip, g.at.normalized() * 0.3 + Vector3.UP, deep)
	for g: Dictionary in stares:
		var here: Vector3 = hole + g.at + Vector3.UP * (swell * 0.5 + 0.02 + 0.05 * sin(clock * 1.3 + g.seed))
		var look := (me + Vector3.UP * 0.6 - here).normalized()
		if absf(look.y) < 0.95:
			var turn := Basis.looking_at(look) * Basis(Vector3.BACK, 0.4 * sin(g.seed) + 0.1 * sin(clock * 5 + g.seed))
			var m: MeshInstance3D = g.bone.mesh
			m.global_transform = Transform3D(Basis(m.global_basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), 1 - exp(-delta * 4))) * (g.bone.big as float), here)
	if many and not arena.next and digs < 0 and not risen and not caved:
		arena.sounds.engine(earth, "breathing_grave", 0.83 + hard * 0.08, minf(many, 10) * 0.6 + breath * 3)
	else:
		arena.hush(earth.get_node_or_null("motor_breathing_grave"))

func takes_in(s: Stray) -> void:
	var led := s.led.is_finite()
	var remains := {id = s.id, worth = s.worth(), bones = s.bones.map(func(p: Dictionary) -> Dictionary:
		var kept := p.duplicate()
		kept.shape = p.mesh.mesh
		kept.erase("mesh")
		return kept)}
	bones_of[s.id] = remains.bones
	if not led: # the leader's machine says what's in the grave
		inside.append(remains)
		tell_all("in", s.id, hole)
	shaken = maxf(shaken, 0.7)
	arena.dig(hole + Vector3.UP * 0.25, 1.7)
	sounds("hole_swallows", hole, randf_range(0.9, 1.2))
	show_some(remains)

# A few of the parts stay in sight.
func show_some(remains: Dictionary) -> void:
	if not is_instance_valid(earth):
		return
	var first := name_of(remains.bones[0])
	var limb := []
	for bone: Dictionary in remains.bones:
		if name_of(bone) in ["arm", "hand"] and (not limb or name_of(limb[0]) == "arm" and name_of(bone) == "hand" and limb.size() < 2 and limb[0].what[2].right(1) == bone.what[2].right(1)):
			limb.append(bone)
	if limb and gropes.size() < 8:
		var a := gropes.size() * 2.4 + 0.6
		var bones := limb.map(seen)
		for bone: Dictionary in bones: # or only the fists would stick out of the clods
			bone.big *= 1.3
		gropes.append({id = remains.id, limb = Limb.new(bones), at = Vector3(cos(a) * 0.36, 0, sin(a) * 0.5), seed = randf() * 9, up = 0.0, tip = hole + Vector3.UP * 0.1})
	elif first == "head" and stares.size() < 3:
		var a := stares.size() * 2.1 + 2.0
		stares.append({id = remains.id, bone = seen(remains.bones[0]), at = Vector3(cos(a) * 0.42, 0, sin(a) * 0.52), seed = randf() * 9})

# A copy of a bone, that you can see.
func seen(bone: Dictionary) -> Dictionary:
	var copy := bone.duplicate()
	copy.mesh = Arena.shown(bone.shape, Arena.flesh)
	if name_of(bone) == "head":
		light_eyes(copy.mesh, bone, Color("ffd23a"))
	earth.add_child(copy.mesh)
	copy.mesh.position = Vector3.DOWN * 2
	return copy

# Eyes for a head that lost the old eyes when the head was put away.
static func light_eyes(m: MeshInstance3D, bone: Dictionary, color: Color) -> Array:
	var all := []
	var skull: float = bone.size.x / 0.4
	var cells: PackedByteArray = bone.get("cells", bone.solid)
	for k in 2:
		var at: Vector3 = bone.eyes[k] * skull if bone.has("eyes") else Vector3((k * 2 - 1) * 0.088, 0.06, -0.197) * skull
		if not Gore.around(bone, cells, at) or Gore.is_cut(bone, at) or bone.get("blind", -1) == k: # shot out
			continue
		var eye := Arena.mesh_box((Arena.Bodies.Faces.EYE if bone.has("eyes") else Vector3(0.075, 0.05, 0.03)) * skull, Arena.glow(color, 1.7 if color.r > 0.5 else 1.1), at)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(eye)
		all.append(eye)
	return all

# Your boot, on the grave: something down there breaks.
func stamp() -> void:
	shaken = 1.0
	arena.dig(hole + Vector3.UP * 0.2, 1.3)
	sounds("heel_pulp", hole, 1.14 - 0.05 * mini(pulped, DEEP))
	arena.player.rattle(0.5)
	lose_some(1)

# So many of the parts in the grave are done for.
func lose_some(many: int) -> void:
	for k in mini(many, inside.size()):
		var id: int = inside.pick_random().id
		lose_one(id)
		tell_all("stamped", id, hole)
	give_in()

func lose_one(id: int) -> void:
	for remains: Dictionary in inside:
		if remains.id == id:
			inside.erase(remains)
			break
	for all: Array in [gropes, stares]:
		for g: Dictionary in all.duplicate():
			if g.id != id:
				continue
			for bone: Dictionary in (g.limb.bones if g.has("limb") else [g.bone]):
				shatter(bone, 2, Vector3.UP)
				bone.mesh.queue_free()
			all.erase(g)
	pulped += 1
	arena.spray(hole + Vector3.UP * 0.3, Vector3.UP, 1.8)
	sounds("buried_crush", hole, randf_range(0.85, 1.1))

# --- When the player has stamped all parts to pulp ---

# With nothing left inside to hold the grave up, the grave falls in, and the crawling is over on this floor: every part that still crawls
# drops on the spot. The body that was buried there first is grateful. The leader's machine decides all this.
func give_in() -> void:
	if not leads() or inside or pulped < DEEP or not is_open():
		return
	var what := int(arena.player.health < arena.player.max_health * 0.6)
	tell_all("caves", what, hole)
	cave_in(what)

func cave_in(what: int) -> void:
	caved = true
	met = true
	rose = arena.wave
	inside.clear()
	tearing.clear()
	for s in strays:
		if s.mood not in ["burnt", "lies"]:
			s.go_limp()
	for k in 3:
		arena.dig(hole + Vector3(randfn(0, 0.3), 0.1, randfn(0, 0.4)), 2.2)
	sounds("soil_caves", hole)
	arena.player.rattle(clampf(1.1 - hole.distance_to(arena.player.position) / 12, 0, 0.9))
	arena.hud.announce("THE DEAD STAY DOWN")
	get_tree().create_timer(0.35, false).timeout.connect(bring_up.bind(what)) # that was enough for one frame

func bring_up(what: int) -> void:
	if not caved or not is_instance_valid(earth):
		return
	var limb := Limb.new([seen(scrap("walker", 1, "arm0", 1.3)), seen(scrap("walker", 1, "hand0", 1.3))])
	var box := Node3D.new()
	if what == 1:
		box.add_child(Arena.mesh_box(Vector3(0.34, 0.24, 0.16), Arena.matte(Color("d8d2c0"))))
		for size: Vector3 in [Vector3(0.18, 0.06, 0.17), Vector3(0.06, 0.18, 0.17)]:
			box.add_child(Arena.mesh_box(size, Arena.glow(Color("ff3848"), 1.5)))
	else:
		box.add_child(Arena.mesh_box(Vector3(0.36, 0.22, 0.2), Arena.matte(Color("4a5a30"))))
		box.add_child(Arena.mesh_box(Vector3(0.37, 0.05, 0.21), Arena.glow(Color("ffcf3a"), 0.8), Vector3(0, 0.02, 0)))
		for k in 5:
			box.add_child(Arena.mesh_box(Vector3(0.035, 0.09, 0.035), Arena.glow(Color("ffb648"), 0.7), Vector3(-0.12 + k * 0.06, 0.14, 0)))
	earth.add_child(box)
	gift = {what = what, limb = limb, box = box, t = 0.0, taken = -1.0, way = Vector3.UP}

# A dead arm, straight up out of the earth, with something in the hand.
func hold_out(delta: float) -> void:
	if not is_instance_valid(earth) or not is_instance_valid(gift.box):
		gift = {}
		return
	gift.t += delta
	if gift.t >= 1.1 and gift.t - delta < 1.1:
		sounds("gift_arm", hole)
	var up := smoothstep(1.1, 2.1, gift.t)
	if gift.taken >= 0:
		gift.taken += delta
		up *= 1 - smoothstep(0.5, 1.6, gift.taken)
		if up <= 0:
			for bone: Dictionary in gift.limb.bones:
				bone.mesh.queue_free()
			gift.box.queue_free()
			gift = {}
			return
	var l: Limb = gift.limb
	var deep := lerpf(l.long() + 0.4, 0.14, up)
	var root := hole + Vector3.UP * 0.03
	var sways := Vector3(sin(clock * 1.1) * 0.05, 0, cos(clock * 0.9) * 0.05)
	var gropes_about := Vector3(sin(clock * 9), 0, cos(clock * 8)) * 0.3 * float(gift.taken > 0) # the hand is empty. The hand feels for the gift
	gift.way = (gift.way as Vector3).lerp((Vector3.UP + sways + gropes_about).normalized(), 1 - exp(-delta * 9)) # only the way is late: with a hand that was late too the elbow folded halfway up
	l.pose(root, root + gift.way * maxf(l.long() - deep, 0.05) * 0.97, Vector3.RIGHT, deep)
	gift.box.visible = gift.taken < 0 and up > 0.02
	gift.box.global_position = l.bones[1].mesh.global_transform * Vector3(0, -0.27, 0) # on the hand
	gift.box.rotation.y = sin(clock * 0.7) * 0.3
	if int((gift.t - delta) / 0.2) != int(gift.t / 0.2) and gift.t > 1.0 and gift.t < 2.0:
		arena.only_here(arena.dig.bind(hole + Vector3.UP * 0.05, 0.6))

func can_take() -> bool:
	return gift and gift.taken < 0 and gift.t > 1.7 and arena.player.position.distance_to(hole) < 1.9 and ((hole - arena.player.position) * Vector3(1, 0, 1)).normalized().dot(-arena.player.basis.z) > 0.6 and not arena.player.hands_full() and not arena.player.down

func take() -> void:
	tell_all("taken", 0, hole)
	gift.taken = 0.0
	if gift.what == 1:
		arena.player.mend(Arena.HEAL)
		arena.play("heal")
	else:
		for g: Dictionary in arena.player.guns:
			g.reserve = mini(g.reserve + ceili(g.stats.reserve * 0.5), g.stats.reserve)
		arena.play("bandolier")
	sounds("gift_taken", hole + Vector3.UP)

# --- What the player does to the parts ---

# V. Look down and the player stamps on the parts, look ahead and the player kicks the parts away. On the grave the player stamps on the grave.
func booted() -> bool:
	var p = arena.player
	var ahead: Vector3 = -p.basis.z
	if at_grave():
		stamp()
		return true
	var down := looks_down()
	var near := at_boots(down)
	for s: Stray in near.slice(0, 2 if down else 3):
		if down:
			s.burst(ahead * 0.3, true)
			for k in 4:
				arena.mark(s.at() + Vector3(randfn(0, 0.16), -0.08, randfn(0, 0.16)), Vector3.UP, randf_range(0.2, 0.5))
		else:
			s.kick(ahead * randf_range(9, 12) + p.basis.x * randfn(0, 0.9) + Vector3.UP * randf_range(5, 6.4) if "penalty" not in p.perks else p.knacks.shoots(s.at()))
			p.knacks.kicked.append([s.b, 0.0])
	if near:
		arena.hud.learn.call("stamp")
		arena.play("heel_pulp" if down else "heel_flick")
		p.body.speed += Vector3(0, -0.5, -1.0) if not down else Vector3(0, -2.0, 0)
	return not near.is_empty()

# Whether there's something for your boot.
func for_boots() -> bool:
	return at_grave() or not at_boots(looks_down()).is_empty()

func looks_down() -> bool:
	return arena.player.camera.rotation.x < -0.6

# The parts the player's boot can reach, the nearest first.
func at_boots(down: bool) -> Array:
	var p = arena.player
	var near: Array = strays.filter(func(s: Stray) -> bool:
		if s.mood in ["sinks", "burnt"] or not is_instance_valid(s.b) or s.is_yours(): # that one isn't for your boots
			return false
		var off: Vector3 = s.at() - p.position
		var flat := off * Vector3(1, 0, 1)
		return absf(off.y) < 1.1 and flat.length() < (1.35 if down else 2.1) and (flat.length() < 0.5 or flat.normalized().dot(-p.basis.z) > 0.35))
	near.sort_custom(func(a: Stray, b: Stray) -> bool: return a.at().distance_squared_to(p.position) < b.at().distance_squared_to(p.position))
	return near

# Whether your boot would go for what's in the grave.
func at_grave() -> bool:
	return hole.is_finite() and inside.size() > 0 and not risen and not arena.next and absf(arena.player.position.y - hole.y) < 1 and ((arena.player.position - hole) * Vector3(1, 0, 1)).length() < 1.5

# What the paper tag says about the player's boot. The tag says that the boot can kick parts only until the player has kicked a few times.
func prompt() -> String:
	if risen or arena.player.hands_full():
		return ""
	if at_grave():
		return "[V] Stamp the limbs back down"
	if arena.hud.learnt("stamp") < 3 and strays and at_boots(looks_down()).any(func(s: Stray) -> bool: return s.mood == "crawls"):
		return "[V] Stamp on the limb" if looks_down() else "[V] Kick the limb away"
	return ""

# Where all the parts go, for the arrow: for a moment when the crawling begins, when there are nearly enough parts, and when no other enemy is left.
# The rest of the time the parts' trails show the player. Never when there's another place the player should go to.
func next_place() -> Variant:
	if not is_open() or not hole.is_finite() or pointing <= 0 or arena.goal and arena.goal.next_place():
		return null
	return [hole + Vector3.UP * 1.5, "THE LIMBS GATHER", 3.0]

func blasted(at: Vector3, reach: float, damage: int) -> void:
	if damage < 40:
		return
	for s in strays.duplicate():
		if is_instance_valid(s.b) and s.at().distance_to(at) < reach * 0.7:
			s.burst((s.at() - at).normalized() + Vector3.UP * 0.4)
	if hole.is_finite() and inside and hole.distance_to(at) < reach * 0.6 + 0.4:
		lose_some(ceili(inside.size() * clampf(damage / 260.0, 0.2, 0.8)))
		shaken = 1.0

func scorched(at: Vector3, reach: float, odds := 0.12) -> void: # odds: that the fire also lights a coffin, or whatever else burns there
	arena.blaze.heat(at, reach, odds)
	for s in strays:
		if is_instance_valid(s.b) and s.mood != "sinks" and s.at().distance_to(at) < reach:
			s.burn()

# A flying foot of steel, or whatever else comes down on the parts.
func crushed(at: Vector3, reach: float) -> void:
	for s in strays.duplicate():
		if is_instance_valid(s.b) and ((s.at() - at) * Vector3(1, 0.5, 1)).length() < reach:
			s.burst(Vector3.UP, true)

# A blade goes through all parts in front of the player.
func reaped(reach: float, way: Vector3) -> void:
	var p = arena.player
	if at_grave():
		stamp()
	for s in strays.duplicate():
		if not is_instance_valid(s.b) or s.is_yours(): # the player may have just cut the arm off to wear the arm
			continue
		var off: Vector3 = s.at() - p.position
		if off.length() < reach * 0.85 and (off * Vector3(1, 0, 1)).normalized().dot(-p.basis.z) > 0.4:
			s.burst(way)

# The gravity gun lifts the parts along with the enemies, and hurls the parts.
func pulled(at: Vector3, reach: float) -> void:
	for s in strays:
		if is_instance_valid(s.b) and s.mood not in ["sinks", "burnt"] and s.at().distance_to(at) < reach:
			s.tumble()
			s.mood = "floats"
			s.held_at = at + Vector3(randfn(0, 0.8), randfn(0, 0.5), randfn(0, 0.8))
			s.b.angular_velocity = Vector3(randfn(0, 4), randfn(0, 4), randfn(0, 4))

func holds_some() -> bool:
	return strays.any(func(s: Stray) -> bool: return s.mood == "floats")

func hurled(to: Vector3) -> void:
	for s in strays:
		if s.mood == "floats" and is_instance_valid(s.b):
			s.kick((to - s.at()).normalized() * 30)

# A KABOOM goes over the parts.
func sweep() -> void:
	var fire = arena.city.kaboom
	if not strays or not fire.sweeping():
		return
	for s in strays:
		if is_instance_valid(s.b) and s.mood != "burnt" and s.mood != "sinks" and fire.due(s.at()) <= 0:
			s.burn(fire.way * -12 + Vector3.UP * 4)

# The part won't come back from that end. For the other players too.
func spent(s: Stray, how: String) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("rest", ["spent", s.id, s.b.position if is_instance_valid(s.b) else Vector3.ZERO, how])

func shatter(bone: Dictionary, lumps: int, dir: Vector3) -> void:
	var from: Transform3D = bone.mesh.global_transform
	var turned := from.basis.orthonormalized()
	var here := arena.get_instance_id()
	Gore.later(Gore.shatter.bind(Gore.snapshot(bone, bone.get("cells", bone.solid)), lumps), func(all: Array) -> void:
		var place := instance_from_id(here)
		for lump: Array in all if place else []:
			var m := MeshInstance3D.new()
			m.mesh = Gore.mesh_of(lump[0])
			place.gib_body(m, from, lump[1], turned * lump[2] * randf_range(3, 9) + dir * randf_range(1, 5) + Vector3.UP * randf_range(1.5, 4)))

# Every machine plays the sounds alone: every player has the same parts crawling about.
func sounds(sound: String, at: Vector3, pitch := 1.0, louder := 0.0) -> void:
	arena.untold(arena.play.bind(sound, at, pitch, louder))

# --- The trail ---

# Wet, and drawn out along the way the part went, so the trail shows the player where the part went.
func smear(at: Vector3, way: Vector3, wide: float) -> void:
	if arena.pools.drags(at, way, 0.5, wide * 1.3):
		return
	var i := smeared % SMEARS
	var b := Basis(way.cross(Vector3.UP) * wide * randf_range(0.7, 1.4), Vector3.UP, -way * randf_range(0.36, 0.56))
	smears.multimesh.set_instance_transform(i, Transform3D(b, at + Vector3.UP * randf_range(0.002, 0.014)))
	smears.multimesh.set_instance_color(i, Color("8a0a08").darkened(randf() * 0.45))
	smeared += 1
	smears.multimesh.visible_instance_count = mini(smeared, SMEARS)

# --- What the heap will be made of ---

# All parts in the grave, sorted into what the parts will be: chests and halves first, the widest in front, then legs, arms and heads.
# With too few chests, the most common kind of part lies down in a row and becomes the heap's back.
static func arrange(all: Array) -> Array:
	var back := []
	var legs := []
	var arms := []
	var heads := []
	for remains: Dictionary in all:
		var uppers := {}
		for k in remains.bones.size():
			var bone: Dictionary = remains.bones[k]
			bone.from = [remains.id, k]
			match name_of(bone):
				"chest", "hips": back.append([bone])
				"head": heads.append([bone])
				"arm", "thigh": uppers[bone.what[2]] = [bone]
				"hand", "shin":
					var above: String = {hand = "arm", shin = "thigh"}[name_of(bone)] + bone.what[2].right(1)
					if uppers.has(above):
						uppers[above].append(bone)
					else:
						uppers[bone.what[2]] = [bone]
		for each: Array in uppers.values():
			(arms if name_of(each[0]) in ["arm", "hand"] else legs).append(each)
	var wide := func(one: Array) -> float: return one[0].size.x * one[0].big * (1.0 if name_of(one[0]) == "chest" else 0.6)
	back.sort_custom(func(a: Array, b: Array) -> bool: return wide.call(a) > wide.call(b))
	var whole := func(a: Array, b: Array) -> bool: return a.size() > b.size()
	arms.sort_custom(whole)
	legs.sort_custom(whole)
	var need := clampi(roundi((legs.size() + arms.size()) / 2.3), 3, 9)
	while back.size() < need and legs.size() + arms.size() > 3: # the shortest first, short limbs are no use for anything else
		var from: Array = legs if legs.size() > arms.size() + 1 else arms
		for bone: Dictionary in from.pop_back():
			back.append([bone])
	while back.size() < 2 and legs.size() + arms.size() + heads.size() > 1: # and if there's nothing else, on whatever there is
		for bone: Dictionary in (legs if legs else arms if arms else heads).pop_back():
			back.append([bone])
	return [["back", back.slice(0, 10)], ["leg", legs.slice(0, 11)], ["arm", arms.slice(0, 10)], ["head", heads.slice(0, 5)]] # no more than 60 pieces: friends are told which are gone in one number

# The plan, in a form that goes over the line: [what the part is, [[whose, which, kind, look, part, how big], ...]] for each.
static func recipe(plan: Array) -> Array:
	return plan.map(func(kind: Array) -> Array: return [kind[0], kind[1].map(func(one: Array) -> Array:
		return one.map(func(bone: Dictionary) -> Array: return [bone.get("from", [0, 0])[0], bone.get("from", [0, 0])[1], bone.what[0], bone.what[1], bone.what[2], bone.big]))])

# And back: with the pieces as the pieces look here, or similar pieces.
func cooked(said: Array) -> Array:
	var plan := []
	for kind: Variant in said.slice(0, 4):
		if kind is not Array or kind.size() != 2 or kind[0] not in ["back", "leg", "arm", "head"] or kind[1] is not Array:
			return []
		var all := []
		for one: Variant in kind[1].slice(0, 14):
			if one is not Array or not one.size() in [1, 2]:
				return []
			var bones := []
			for v: Variant in one:
				if v is not Array or not arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_FLOAT]) or v[4] not in NAMES or not Bodies.SKINS.has(v[2]) or v[2] == "boss" or not v[3] in range(Bodies.LOOKS + Bodies.GUISES.size()):
					return []
				var mine: Array = bones_of.get(v[0], [])
				if v[1] in range(mine.size()) and mine[v[1]].what[2] == v[4]:
					mine[v[1]].from = [v[0], v[1]]
					bones.append(mine[v[1]])
				else:
					bones.append(scrap(v[2], v[3], v[4], clampf(v[5], 0.5, 1.6)))
					bones[-1].from = [v[0], v[1]]
			all.append(bones)
		plan.append([kind[0], all])
	return plan if plan.size() == 4 else []

# A piece of no enemy in particular, with holes in the piece.
static func scrap(kind: String, look: int, part: String, big := 1.0) -> Dictionary:
	var model: Dictionary = Bodies.model(kind, look, part)
	var name := part.rstrip("01")
	var hinge: Vector3 = {chest = Vector3(0, 0.01 - model.size.y / 2, 0), head = Vector3(0, -0.2, 0), hips = Vector3(0, 0.12, 0), thigh = Vector3(0, 0.15, 0), shin = Vector3(0, 0.15, 0.064), arm = Vector3(0, 0.14, 0), hand = Vector3(0, 0.19, 0)}[name]
	var bone := model.duplicate()
	bone.merge({hinge = hinge, what = [kind, look, part], big = big, shape = model.mesh}, true)
	bone.erase("mesh")
	Gore.split(bone)
	bone.cells = bone.solid.duplicate()
	bone.mesh = Node3D.new() # carving asks the mesh for the eyes
	for k in randi_range(0, 2):
		Gore.carve(bone, Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.1), randf_range(-0.5, 0.2)) * bone.size, randf_range(0.07, 0.13))
	bone.mesh.free()
	bone.erase("mesh")
	bone.erase("torn")
	Gore.loose(bone)
	bone.undrawn = true
	return bone

# For the console and tests: so many parts, as if the player had shot the parts off. chests: how many of the parts are chests.
static func scraps(many: int, chests := -1) -> Array:
	var all := []
	var kinds := ["walker", "runner", "spitter", "host", "walker"]
	for k in many:
		var kind: String = kinds.pick_random()
		var look := randi() % Bodies.LOOKS
		var side := str(randi() % 2)
		var roll := (k + randf()) / many
		var parts: Array = ["chest"] if (k < chests if chests >= 0 else roll < 0.24) else ["thigh" + side, "shin" + side] if roll < 0.58 else ["arm" + side, "hand" + side] if roll < 0.88 else ["head"]
		all.append({id = -1 - k, worth = 1, bones = parts.map(func(p: String) -> Dictionary: return scrap(kind, look, p))})
	return all

# --- With friends ---

func tell_all(what: String, id: int, at: Vector3) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("rest", [what, id, at, inside.map(func(remains: Dictionary) -> int: return remains.id) if what in ["in", "stamped", "along"] else 0])

func tell(what: String, s: Stray, extra: Variant = 0) -> void:
	if not arena.coop or arena.quiet:
		return
	if what == "wake":
		extra = s.bones.map(said_of)
	arena.coop.net.tell("rest", [what, s.id, s.at(), extra])

# Where all parts are, now and then, so that no machine's copies go astray.
func say_where() -> void:
	var out := PackedByteArray()
	for s in strays:
		if s.mood in ["crawls", "flies"] and is_instance_valid(s.b):
			var i := out.size()
			out.resize(i + 14)
			out.encode_s64(i, s.id)
			arena.Coop.Mate.put_place(out, i + 8, s.at() - Vector3.UP * arena.floor_y(arena.wave))
	arena.coop.net.tell("rest", ["where", arena.wave, hole if hole.is_finite() else Vector3.ZERO, out])

func hear(from: int, v: Array) -> void:
	if v.size() != 4 or not arena.Coop.fits(v.slice(0, 3), [TYPE_STRING, TYPE_INT, TYPE_VECTOR3]):
		return
	var id: int = v[1]
	var s := find(id)
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	match v[0]:
		"opens":
			if not hole.is_finite() and arena.spawns:
				open_up(v[2])
		"digs":
			if not leads() and hole.is_finite():
				digs_on(v[2])
		"wake":
			var e: Node3D = arena.coop.body_of(id >> 6) if not s else null
			if e and is_open(): # here the part is still on the body, or the body is still whole
				var i := id & 63
				if i == 0 or i >= e.own:
					part_ways(e, true)
				elif i < e.pieces.size() and not e.pieces[i].has("gone"):
					e.sever(i, Vector3.UP * 2)
				s = find(id)
			if not s and v[3] is Array and strays.size() < MOST * 2:
				s = born(id, v[2], v[3])
			if s and s.mood == "lies":
				s.mood = "twitches"
				s.t = 0.0
				s.phase = 0.0
				s.led = v[2]
		"where":
			if v[1] == arena.wave and v[3] is PackedByteArray and not leads():
				if not hole.is_finite() and v[2] != Vector3.ZERO and not risen and arena.spawns:
					open_up(v[2])
				for i in range(0, v[3].size() - 13, 14):
					var one := find(v[3].decode_s64(i))
					if one:
						one.led = arena.Coop.Mate.place(v[3], i + 8) + Vector3.UP * arena.floor_y(arena.wave)
		"in":
			if s:
				s.led = hole
				if s.mood != "sinks" and hole.is_finite():
					s.sink(s.at().distance_to(hole) > 2)
			set_inside(v[3])
		"along":
			if not leads():
				if not hole.is_finite() and arena.spawns:
					open_up(v[2])
				set_inside(v[3])
				if hole.is_finite():
					welcome()
		"stamped":
			if leads():
				lose_one(id)
			else:
				set_inside(v[3])
			shaken = 1.0
		"caves":
			if hole.is_finite() and not caved and not leads():
				cave_in(int(id == 1))
		"taken":
			if gift and gift.taken < 0:
				gift.taken = 0.0
		"fly":
			if s and v[3] is Vector3 and v[3].length() < 60:
				s.tumble()
				s.b.position = s.b.position.lerp(v[2], 0.5) if s.b.position.distance_to(v[2]) < 3 else v[2]
				s.b.reset_physics_interpolation()
				s.b.linear_velocity = v[3]
				s.b.angular_velocity = Vector3(randfn(0, 9), randfn(0, 9), randfn(0, 9))
		"spent":
			if s:
				if v[3] is String and v[3] == "burnt":
					s.burn()
				elif v[3] is String and v[3] == "burst":
					s.burst(Vector3.UP)
					strays.erase(s)
				elif is_instance_valid(s.b):
					s.b.queue_free()
		"rises":
			if v[3] is Array and from != arena.coop.net.me:
				var plan := cooked(v[3])
				if plan:
					recipes[id] = plan
					comes_out()
	arena.quiet = was_quiet
	if v[0] == "stamped":
		give_in()

func find(id: int) -> Stray:
	for s in strays:
		if s.id == id and is_instance_valid(s.b) and not s.b.is_queued_for_deletion():
			return s
	return null

func set_inside(ids: Variant) -> void:
	if ids is not Array or leads():
		return
	for remains: Dictionary in inside.duplicate():
		if remains.id not in ids:
			lose_one(remains.id)
	for id: Variant in ids.slice(0, UNDER):
		if id is int and not inside.any(func(remains: Dictionary) -> bool: return remains.id == id):
			inside.append({id = id, worth = 1, bones = bones_of.get(id, [])})
			if inside[-1].bones:
				show_some(inside[-1])

# One that a friend sees and you don't.
func born(id: int, at: Vector3, said: Array) -> Stray:
	var pieces := []
	for p: Variant in said.slice(0, 11):
		if not is_bone(p):
			return null
		pieces.append(scrap(p[0], p[1], p[2], clampf(p[3], 0.5, 1.6)))
	if not pieces:
		return null
	var m := MeshInstance3D.new()
	m.mesh = pieces[0].shape
	for k in range(1, pieces.size()):
		var o := Arena.shown(pieces[k].shape, Arena.flesh)
		m.add_child(o)
		o.position = Vector3(randfn(0, 0.1), -0.25, 0)
	var b: RigidBody3D = arena.gib_body(m, Transform3D(Basis() * (pieces[0].big as float), at), AABB(-pieces[0].size / 2, pieces[0].size), Vector3.UP)
	b.get_meta("life").kill()
	var s := Stray.new()
	s.rest = self
	s.arena = arena
	s.id = id
	s.b = b
	for k in pieces.size():
		s.bones.append(bone_of(pieces[k], m if k == 0 else m.get_child(k - 1), pieces[k].big))
	s.sort_out()
	b.set_meta("stray", s)
	strays.append(s)
	return s

# For a friend who joins during the crawling: also what's in the grave, or the friend's machine would have no pieces for a heap once the friend leads.
func state() -> Dictionary:
	var there := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.kind == "heap":
			there[e.tag] = recipe(e.plan)
	return {risen = risen, caved = caved, met = met, rose = rose, killed = killed, there = there, hole = hole if hole.is_finite() and not risen else Vector3.ZERO,
		inside = inside.map(func(remains: Dictionary) -> Array: return [remains.id, remains.worth, remains.bones.map(said_of)]),
		crawl = strays.filter(func(s: Stray) -> bool: return s.mood in ["crawls", "squeezes", "twitches", "flies"] and is_instance_valid(s.b)).map(func(s: Stray) -> Array: return [s.id, s.at(), s.bones.map(said_of)])}

func said_of(bone: Dictionary) -> Array:
	return [bone.what[0], bone.what[1], bone.what[2], bone.big]

func catch_up(s: Dictionary) -> void:
	if s.get("there") is not Dictionary or s.get("risen") is not bool or s.get("killed") is not int or s.get("caved") is not bool or s.get("met") is not bool or s.get("rose") is not int or s.get("inside") is not Array or s.get("hole") is not Vector3 or s.get("crawl") is not Array:
		return
	if arena.level != level: # or the grave of the floor you were on would stay open
		settle()
	killed = maxi(s.killed, 0)
	for tag: Variant in s.there:
		if tag is int and s.there[tag] is Array:
			var plan := cooked(s.there[tag])
			if plan:
				recipes[tag] = plan
	risen = s.risen
	caved = s.caved
	met = s.met
	rose = s.rose
	inside.clear()
	for remains: Variant in s.inside.slice(0, UNDER):
		if remains is Array and arena.Coop.fits(remains, [TYPE_INT, TYPE_INT, TYPE_ARRAY]):
			var bones: Array = remains[2].slice(0, 11).filter(is_bone).map(func(p: Array) -> Dictionary: return scrap(p[0], p[1], p[2], clampf(p[3], 0.5, 1.6)))
			if bones:
				inside.append({id = remains[0], worth = clampi(remains[1], 1, 9), bones = bones})
				bones_of[remains[0]] = bones
	if s.hole != Vector3.ZERO and not risen and not caved and arena.spawns:
		open_up(s.hole)
		for remains: Dictionary in inside:
			show_some(remains)
		for crawler: Variant in s.crawl.slice(0, MOST):
			if crawler is Array and arena.Coop.fits(crawler, [TYPE_INT, TYPE_VECTOR3, TYPE_ARRAY]) and not find(crawler[0]):
				var one := born(crawler[0], crawler[1], crawler[2])
				if one:
					one.mood = "twitches"
					one.led = crawler[1]

# Whether p is a piece as a piece comes over the line: kind, look, part, how big.
func is_bone(p: Variant) -> bool:
	return p is Array and arena.Coop.fits(p, [TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_FLOAT]) and p[2] in NAMES and Bodies.SKINS.has(p[0]) and p[0] != "boss" and p[1] in range(Bodies.LOOKS + Bodies.GUISES.size())
