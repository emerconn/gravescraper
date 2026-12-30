extends Node3D
# The zombies are already up there. While the player stands at the coffins a zombie walks across the next floor over the player's head, dust comes down with
# every step, the steps stop at the hole, and a hand comes over the edge of the hole, and then a face. Then the next zombie, until two or three hang
# there and reach for the player, and one zombie reaches until an arm comes off. The zombies never come down: the player has to go up. Shoot
# the zombies from below, throw something up, or come up shooting. As the player climbs the zombies scuttle back into the dark, so no zombie has the player by the throat
# the moment the player is through, and once the player is up the zombies come. The waiting zombies are the first of the next floor, which has that many fewer.
# Real zombies that lurk (`lurks` in enemy.gd): `hold` moves the zombies instead of the zombies' own step, on the machine of the player the zombies hunt.
# The leader makes the zombies; every player hears the steps, because the seed says which zombie walks where.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Shade := preload("res://game/shade.gd")
const BEGINS := 4.5 # seconds after the floor is cleared
const PACE := 0.56 # seconds between two steps,
const GAITS := [1.0, 1.15, 0.9] # because nobody walks alike
const STRIDE := 1.05 # metres
const WALKS := 7 # steps each takes to get there
const STILL := 0.6 # seconds between the last step and the first hand
const LOOKS := 2.1 # and from there until the zombie is all the way over the edge
const OFTEN := 0.5 # share of the floors where the zombies wait, and some more where a zombie only walks about
const GOES := 7.0 # metres the zombies go back
const PLACES := [[-1, 0.2], [1, 0.34], [0, 0.0], [-1, 0.5], [1, 0.62]] # which side of the hole, and how far along the hole from the lowest step

var arena: Node3D
var rush: Node3D
var on := false
var t := 0.0 # since the floor was cleared
var many := 0 # who walk
var stay := false # and don't walk on
var total := 0 # how many were made: so many fewer come later
var walks: Array = [] # for each zombie: where the walk starts, and where the walk goes
var stepped: Array[int] = []
var there: Array[Dictionary] = [] # {it, at: the edge, inn: into the hole, how, phase, near, came, hide}
var hangs_from: Node3D # the floor the zombies are on
var left := -1 # how many were there when the other floor was chosen
var clock := 0.0
var lamp := OmniLight3D.new()

func _init() -> void:
	name = "above"
	lamp.light_color = Color("ffb050")
	lamp.omni_range = 6.5
	lamp.light_energy = 0.0
	lamp.visible = false
	add_child(lamp)

# --- When ---

# This floor is cleared, or the other floor has come down instead. so_many: how many are left of the zombies that were there.
func begin(so_many := -1, wait := BEGINS, surely := false) -> void:
	forget()
	arena = rush.arena
	if not arena.next or (arena.wave + 1) % Arena.BOSS_EVERY == 0 or arena.is_dark():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/above" % [arena.tower_seed, arena.wave])
	var roll := rng.randf()
	stay = roll < OFTEN or arena.wave == 2 or surely # the player should have seen the zombies wait once, early on
	if arena.wave == 1 and not surely or not stay and roll > OFTEN + 0.25: # nothing at all, and after the first floor you have enough to look at
		return
	many = 2 + int(rng.randf() < 0.45 + arena.wave * 0.02) if stay else 1
	if so_many >= 0:
		many = mini(so_many, many) if not surely else so_many
	if many <= 0:
		return
	on = true
	t = BEGINS - wait
	hangs_from = arena.next
	var well: Rect2 = Arena.stairwell(arena.wave)
	lamp.position = Vector3(well.get_center().x, arena.floor_y(arena.wave + 1) - 1.6, well.get_center().y - Arena.stairs_of(arena.wave).up * 2.0) # from the steps, or the zombies would only be shapes
	var places := Floors.shuffled(range(PLACES.size()), str(rng.randi())).filter(func(i: int) -> bool: return is_floor(edge(i)[0] - edge(i)[1] * 0.6))
	many = mini(many, places.size())
	for k in many:
		var e: Array = edge(places[k])
		var out: Vector3 = -e[1]
		var start: Vector3 = e[0] + out.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)) * STRIDE * WALKS
		walks.append([start, e[0], e[1]])
		stepped.append(0)

# Where the edge of the hole is there, and which way is into the hole.
func edge(i: int) -> Array:
	var well: Rect2 = Arena.stairwell(arena.wave)
	var up: int = Arena.stairs_of(arena.wave).up
	var side: int = PLACES[i][0]
	var foot := well.position.y if up > 0 else well.end.y
	var y: float = arena.floor_y(arena.wave + 1)
	if side == 0:
		return [Vector3(well.get_center().x + 0.5, y, foot), Vector3(0, 0, up)]
	return [Vector3(well.position.x if side < 0 else well.end.x, y, foot + up * PLACES[i][1] * well.size.y), Vector3(-side, 0, 0)]

# Whether you can stand there on the next floor.
func is_floor(at: Vector3) -> bool:
	return Floors.generate(arena.tower_seed, arena.wave + 1).get(Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)), " ") in ".SPHD"

# How many of the living zombies aren't on the player's floor.
func waiting() -> int:
	return there.filter(func(w: Dictionary) -> bool: return waits(w)).size()

func waits(w: Dictionary) -> bool:
	return is_instance_valid(w.zombie) and w.zombie.lurks and w.zombie.health > 0

func forget() -> void:
	on = false
	there.map(shades_alone)
	lamp.visible = false
	lamp.light_energy = 0.0
	there.clear()
	walks.clear()
	stepped.clear()
	many = 0
	total = 0

# The floor the zombies are on flies off again, and the zombies too. The same number comes with the other floor (again).
func leave_with(floor_of: Node3D) -> void:
	left = -1
	if not on:
		return
	left = many - total + waiting() if total else many
	for w in there:
		if waits(w):
			gone(w.zombie)
			w.zombie.set_physics_process(false)
			w.zombie.collision_layer = 0 # or a shot could still kill the zombie, and the zombie has been counted
			w.zombie.hull.disabled = true
			w.zombie.health = 0
			var ride: Tween = w.zombie.create_tween()
			var off: float = w.zombie.position.y - floor_of.position.y
			ride.tween_method(func(_k: float) -> void:
				if is_instance_valid(floor_of):
					w.zombie.position.y = floor_of.position.y + off, 0.0, 1.0, 1.35)
			ride.tween_callback(w.zombie.queue_free)
	forget()

func again() -> void:
	begin(left, 2.0)

# Without having died.
func gone(e: Node3D) -> void:
	e.lurks = false
	e.remove_from_group("enemies")
	if arena.coop:
		arena.coop.roll.erase(e.tag)
		arena.coop.dead[e.tag] = true
		arena.alive = arena.coop.roll.size()
	else:
		arena.alive -= 1

# The player is up there, which the zombies have been waiting for. Returns how many zombies the floor has had already.
func join() -> int:
	var had := total
	for w in there:
		if not waits(w):
			continue
		var e: Node3D = w.zombie
		wake(e)
		e.sees = true
		e.storms = true
		e.pacing = 1.45
		e.pacing_left = 5.0
		e.attack = 0.8
		if w == there[0] and e.lives_here():
			e.screamed = true
			arena.play_for_all("upstairs_cry", e.position + Vector3.UP * 1.4, e.throat, 3)
	forget()
	return had

func wake(e: Node3D) -> void:
	e.lurks = false
	e.body.show()
	e.kick = Vector3.ZERO
	e.usual_eyes()
	if e.crawling:
		e.set_hull()
		return
	e.hull.rotation = Vector3.ZERO
	e.hull.shape.radius = 0.45
	e.hull.shape.height = 1.8 * e.size
	e.hull.position = Vector3(0, 0.9 * e.size, 0)

# --- Steps over the player's head, and the zombies that make the steps ---

func _physics_process(delta: float) -> void:
	if not on:
		return
	clock += delta
	if not arena.next or arena.next != hangs_from:
		return
	t += delta
	arena.only_here(walk_about)
	if stay and total < many and rush.leads() and (t > arrives(total) or stepped[total] > 0 and comes_up()):
		make()
	lamp.visible = waiting() > 0
	lamp.light_energy = move_toward(lamp.light_energy, 3.4 * float(lamp.visible), delta)
	for w in there:
		if is_instance_valid(w.zombie):
			look_after(w)

# The first zombie comes alone, so the player can follow the steps by ear. The others come when the first zombie hangs there.
func sets_out(k: int) -> float:
	return BEGINS if k == 0 else BEGINS + WALKS * PACE + STILL + LOOKS + 0.4 + (k - 1) * 1.4

func arrives(k: int) -> float:
	return sets_out(k) + WALKS * PACE * GAITS[k] + STILL

# Where the zombie is on the way there.
func steps_at(k: int) -> Vector3:
	return walks[k][0].lerp(walks[k][1], minf(float(stepped[k]) / WALKS, 1))

# A player is on the stairs, or up there already.
func comes_up() -> bool:
	var well: Rect2 = Arena.stairwell(arena.wave)
	var p: Vector3 = arena.player.position
	var high: float = p.y - arena.floor_y(arena.wave)
	return high > 0.6 and well.grow(0.7).has_point(Vector2(p.x, p.z)) or high > Arena.FLOOR_H - 0.8 or arena.coop != null and arena.coop.anyone_up()

# Dust falls from under the next floor, or from the ceiling of the one you're in.
func walk_about() -> void:
	for k in many:
		if not stay and stepped[k] >= WALKS * 3 or stay and stepped[k] >= WALKS:
			continue
		if t < sets_out(k) + stepped[k] * PACE * GAITS[k]:
			continue
		stepped[k] += 1
		var from: Vector3 = walks[k][0]
		var to: Vector3 = walks[k][1]
		var far := float(stepped[k]) / WALKS # a zombie that doesn't stay goes past the hole, and away
		var at := steps_at(k) if stay or far < 0.9 else from.lerp(to, 0.9) + (to - from).cross(Vector3.UP) * (far - 0.9) * 0.8
		fall_of(at, 1.0)
		arena.play("slab_heel", at + Vector3.DOWN * 0.4, randf_range(0.86, 0.95) + 0.12 * (stepped[k] % 2), 4)
		if stepped[k] % 3 == 0:
			arena.play("slab_dust", at + Vector3.DOWN, randf_range(0.85, 1.05), -1)
		arena.player.shake = maxf(arena.player.shake, 0.16 * clampf(1.4 - at.distance_to(arena.player.position) / 14, 0, 1))

func fall_of(at: Vector3, much: float) -> void:
	var low: float = arena.floor_y(arena.wave) + (Arena.WALL_H - 0.05 if arena.shell and arena.shell.is_covered(at) else Arena.FLOOR_H - Arena.SLAB_H - 0.05)
	var color := Color(Floors.theme(arena.tower_seed, arena.wave + 1).ground).lightened(0.35)
	for k in 3:
		var dust = arena.burst(Vector3(at.x + randfn(0, 0.22), low, at.z + randfn(0, 0.22)), color.darkened(randf() * 0.3), int([14, 10, 5][k] * much), [0.05, 0.09, 0.26][k])
		dust.direction = Vector3.DOWN
		dust.spread = [16, 30, 70][k]
		dust.slowest = 0.2
		dust.fastest = [2.4, 1.4, 1.2][k]
		dust.gravity = [-7.0, -4.0, -0.7][k]
		dust.life = [1.2, 1.3, 1.9][k]
		dust.shrinks = k == 2

func make() -> void:
	var e: Node3D = arena.make_enemy(["walker", "runner", "walker", "spitter"].slice(0, 4 if arena.wave > 2 else 3).pick_random()) # you meet the first spitter up there, and not before
	var at := steps_at(total)
	e.position = walks[total][1] - walks[total][2] * 1.0 if stepped[total] >= WALKS or not is_floor(at) else at # the zombie was still on the way when the player came
	arena.game.add_child(e)
	e.position.y = e.ground
	e.rising = 0.0
	arena.alive += 1
	if arena.coop:
		arena.coop.born(e, arena.coop.next_prey(), -1)
	hold_back(e, total)
	total += 1
	if arena.coop:
		arena.coop.net.tell("above", [arena.wave, there.map(func(w: Dictionary) -> int: return w.zombie.tag if is_instance_valid(w.zombie) else 0), many])

# Friends hear which zombies wait, each time there's another zombie, and how many there will be: a friend who came in the middle of the walk, or a friend of a player
# who called the zombies with the console, may not have known that a zombie walks there.
func hear(tags: Array, of := many) -> void:
	of = clampi(of, 0, PLACES.size())
	if of > many or tags and not stay:
		begin(of, BEGINS, true)
		t = arrives(0)
	for k in range(there.size(), mini(tags.size(), many)):
		if tags[k] is int and arena.coop.roll.has(tags[k]):
			hold_back(arena.coop.roll[tags[k]], k)
	total = there.size()

# For a friend who comes while the zombies wait there: which zombies, and since when.
func state() -> Array:
	return [there.filter(waits).map(func(w: Dictionary) -> int: return w.zombie.tag), float(t), many, stay]

func joins(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_ARRAY, TYPE_FLOAT, TYPE_INT, TYPE_BOOL]):
		return
	if v[3]:
		begin(clampi(v[2], 0, PLACES.size()), BEGINS, true)
	t = clampf(v[1], 0, 600)
	for k in many: # the zombies have been walking about up there for a while
		stepped[k] = clampi(ceili((t - sets_out(k)) / (PACE * GAITS[k])), 0, WALKS if stay else WALKS * 3)
	hear(v[0])

func hold_back(e: Node3D, k: int) -> void:
	e.lurks = true
	e.rising = 0.0
	e.kick = walks[k][2] * 3.0 + Vector3.UP * 0.6 # dead, the zombie comes down through the hole
	e.screamed = true
	e.glare(Color("ffc030"), 1.6)
	e.body.visible = stepped[k] < WALKS # until the zombie lies down there (lean)
	var w := {zombie = e, at = walks[k][1], inn = walks[k][2], how = "hangs" if (k + arena.wave) % 2 else "kneels", phase = randf() * 20, near = 0.0, came = 0.0, hands = 0, rips = randf_range(1.5, 3.5) if k == many - 1 and randf() < 0.6 else INF, slides = 0.0, hide = hiding_place(walks[k][1], k)}
	e.set_meta("place", there.size())
	w.shade = Shade.new(e, 0.06) # the zombie sways all the time, right between the lamps of two floors
	add_child(w.shade)
	there.append(w)

# The zombie walks and falls like any other, and so does the zombie's shadow.
func shades_alone(w: Dictionary) -> void:
	if is_instance_valid(w.shade):
		w.shade.ends()
	w.shade = null

# A place in the dark in front of a player who comes up, that the zombie can scuttle to in a straight line.
func hiding_place(at: Vector3, k: int) -> Vector3:
	var well: Rect2 = Arena.stairwell(arena.wave)
	var up: int = Arena.stairs_of(arena.wave).up
	var head := Vector3(well.get_center().x, at.y, well.end.y if up > 0 else well.position.y)
	var best := at
	var most := -INF
	for i in 40:
		var to := head + Vector3(0, 0, up).rotated(Vector3.UP, randf_range(-1.15, 1.15)) * randf_range(GOES - 1.5, GOES + 1.5)
		var clear := true
		for n in 12:
			clear = clear and (is_floor(at.lerp(to, (n + 1) / 12.0)) or well.has_point(Vector2(at.lerp(to, (n + 1) / 12.0).x, at.lerp(to, (n + 1) / 12.0).z)))
		var room := 0.0
		for w in there:
			room -= maxf(3 - w.hide.distance_to(to), 0)
		var worth := room + (0.0 if clear else -20.0) - absf(at.x - to.x) * 0.2 * (1 if (at.x - head.x) * (to.x - head.x) < 0 else 0)
		if worth > most:
			most = worth
			best = to
	if most < -10: # walls everywhere
		return at - (walks[k][2] as Vector3) * 1.6
	return best

# On every machine: shots have to find the zombie where the player sees the zombie, and once down here with the player the zombie is like any other.
func look_after(w: Dictionary) -> void:
	var e: Node3D = w.zombie
	if not e.lurks:
		shades_alone(w)
		if w.slides > 0 and e.parts: # the zombie's legs still lie on the edge, and the rest of the body pulls the legs along
			w.slides -= get_physics_process_delta_time()
			for b: RigidBody3D in e.parts:
				if b.position.y > w.at.y - 0.6:
					b.sleeping = false
					b.linear_velocity += w.inn * (0.4 if b.linear_velocity.dot(w.inn) < 2.2 else 0.0) + Vector3.DOWN * 0.15 # not so fast that the body lands on the other side
					b.linear_velocity.y = minf(b.linear_velocity.y, 1.5)
		return
	if e.health <= 0 or e.parts or e.held > 0 or e.stake:
		e.ground = arena.floor_y(arena.wave) # the zombie falls, and not off the roof
		if e.health > 0:
			wake(e)
		else:
			w.slides = 2.0
		e.lurks = false
		return
	var hips: Vector3 = e.to_local(e.pieces[e.HIPS].node.global_position)
	var head: Vector3 = e.to_local(e.pieces[1].mesh.global_position) if not e.pieces[1].has("gone") else hips + Vector3.UP * 0.5
	var along := head - hips
	e.hull.shape.radius = 0.36
	e.hull.shape.height = along.length() + 0.72
	e.hull.position = (hips + head) / 2
	e.hull.quaternion = Quaternion(Vector3.UP, along.normalized()) if along.length() > 0.1 else Quaternion.IDENTITY

# --- What the zombies do up there ---

func hold(e: Node3D, delta: float) -> void:
	var place: int = e.get_meta("place", -1)
	if place < 0 or place >= there.size() or not on:
		e.lurks = false
		return
	var w := there[place]
	var p = arena.player
	var well: Rect2 = Arena.stairwell(arena.wave)
	var comes := comes_up()
	e.clock += delta
	e.groan -= delta
	if e.groan <= 0:
		e.groan = randf_range(2.5, 6)
		arena.play("mouth_water" if not comes else "pull_back", e.position, e.throat, 2)
	var off: Vector3 = (w.hide - e.position) * Vector3(1, 0, 1)
	if comes and w.how == "hangs" and w.came > 0.42: # up again first
		lean(e, w, delta, 0.0)
		return
	if comes:
		e.body.show()
		w.came = 0.0
		var way: Vector3 = off.normalized() if off.length() > 0.4 else Vector3.ZERO
		if way and well.grow(0.5).has_point(Vector2(e.position.x + way.x * 0.7, e.position.z + way.z * 0.7)): # around the hole, not across the hole
			var out: Vector3 = -w.inn
			way = (out + Vector3(0, 0, signf(off.z)) * 1.2).normalized() if absf(out.x) > 0.5 else Vector3(signf(off.x), 0, 0)
		e.velocity = way * 6.2 # as fast as the zombie can, and backwards: the player may be sprinting
		e.move_and_slide()
		e.position.y = w.at.y # the zombie can't fall in
		e.velocity.y = 0
		e.face(p.position - e.position, delta)
		e.shamble(maxf(Vector2(e.velocity.x, e.velocity.z).length(), 0.1) * delta)
		e.turn(0, -0.95, sin(e.clock * 3) * 0.1, 0, 0.3) # bent double, and the zombie's eyes never leave the player
		e.turn(1, 0.95, 0, sin(e.clock * 2.1) * 0.25, 0.3)
		return
	if e.position.distance_to(w.at) > 2.4: # you went down again
		var back: Vector3 = (w.at - w.inn * 0.6 - e.position) * Vector3(1, 0, 1)
		e.drive(back.normalized() * 2.4, delta)
		e.position.y = w.at.y
		e.velocity.y = 0
		e.face(back, delta)
		e.shamble(2.4 * delta)
		return
	lean(e, w, delta)

# Bent over the edge with both knees on the floor, or hanging from both knees, head down, like a bat. The zombie's eyes never leave the player.
func lean(e: Node3D, w: Dictionary, delta: float, to := 1.0) -> void:
	var quick := 1 - exp(-delta * 8)
	w.came = move_toward(w.came, to, delta / (LOOKS if to else 0.5))
	e.body.visible = w.came > 0.05 # the zombie has lain down by then
	var over_rim := smoothstep(0.42, 1, w.came) # first the zombie's hands, one after the other, and then the hands pull the rest of the body along
	while w.hands < 2 and w.came > [0.05, 0.27][w.hands]:
		w.hands += 1
		arena.play_for_all("lip_grab", w.at, 0.7 + w.hands * 0.16, 4)
		fall_of(w.at + w.inn * 0.12, 0.7)
		if w.hands == 2:
			arena.play_for_all("over_lip", w.at, e.throat * 0.9, 3)
	var c: float = e.clock
	var p: float = w.phase
	var you: Vector3 = arena.player.camera.global_position
	var near := 1 - smoothstep(4.0, 11.0, Vector2(you.x - e.position.x, you.z - e.position.z).length())
	w.near = lerpf(w.near, near, quick * 0.4)
	var hangs: bool = w.how == "hangs"
	var inn: Vector3 = w.inn
	var low := 1.0 if hangs else 1 - over_rim # the zombie comes face down
	var spot: Vector3 = w.at - inn * (lerpf(0.98, 0.08, over_rim) if not hangs else 0.0) + inn.cross(Vector3.UP) * sin(c * 0.4 + p) * 0.12
	e.velocity = Vector3.ZERO
	e.position = e.position.lerp(Vector3(spot.x, w.at.y, spot.z), quick)
	e.rotation.y = lerp_angle(e.rotation.y, atan2(-inn.x, -inn.z) + PI * float(hangs), quick)
	e.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * e.size), Vector3.ZERO)
	var pelvis: Node3D = e.pieces[e.HIPS].node
	var sway := sin(c * 0.6 + p) * 0.1 + sin(c * 1.9 + p * 2) * 0.04 + sin(c * 43) * 0.09 * float(w.rips < 1.0)
	if hangs: # face up, headfirst, until only the zombie's shins are still up there
		var down := smoothstep(0.35, 1, over_rim)
		pelvis.position = pelvis.position.lerp(Vector3(0, lerpf(0.15, -0.44, down), lerpf(-1.05, 0.16, smoothstep(0, 0.6, over_rim))), quick)
		e.turn(e.HIPS, lerpf(1.57, 2.95, down) + sway * 0.7, 0, sway * 0.8, quick)
		e.turn(0, 0.12 + sway + w.near * 0.25, sin(c * 0.53 + p) * 0.35, sway, quick)
	else:
		pelvis.position = pelvis.position.lerp(Vector3(0, lerpf(0.35, 0.17, low), 0.12), quick)
		e.turn(e.HIPS, lerpf(-0.55 - 0.35 * over_rim, -1.25, low), 0, sway * 0.5, quick)
		e.turn(0, -0.85 * over_rim - sway - w.near * 0.2, sin(c * 0.53 + p) * 0.2, sway, quick) # how far down the chest goes, on top of the hips
	for k in 2:
		var s := k * 2 - 1.0
		if hangs:
			e.turn(2 + k * 2, sway * -0.7, 0, s * 0.12, quick)
			e.turn(7 + k * 2, -1.45 * smoothstep(0.35, 1, over_rim), 0, 0, quick)
		elif low > 0.5: # the zombie's legs lie behind the body, and one leg kicks
			e.turn(2 + k * 2, -0.25 + maxf(sin(c * 1.3 + p + k * 2), 0) * 0.25, 0, s * 0.2, quick)
			e.turn(7 + k * 2, -0.1 - maxf(sin(c * 1.3 + p + k * 2), 0) * 0.7, 0, 0, quick)
		else: # kneeling
			e.turn(2 + k * 2, 0.62 + 0.35 * over_rim, 0, s * 0.16, quick)
			e.turn(7 + k * 2, -1.62, 0, 0, quick)
	# The zombie's head, whatever the rest of the body does
	if not e.pieces[1].has("gone"):
		var head: Node3D = e.pieces[1].node
		var to_you: Vector3 = head.get_parent().global_transform.affine_inverse() * you - head.position
		var twitch := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * (0.35 if randf() < 0.012 + w.near * 0.05 else 0.0)
		if to_you.length() > 0.1 and absf(to_you.normalized().y) < 0.995:
			var stare := Basis.looking_at(to_you, Vector3.UP) * Basis.from_euler(Vector3(0, 0, e.tilt * 0.8 + sin(c * 0.37 + p) * 0.5) + twitch)
			head.quaternion = head.quaternion.slerp(stare.get_rotation_quaternion(), minf(quick * 1.3, 1))
	var into: Transform3D = e.body.global_transform.affine_inverse()
	for k in 2: # one hand on the edge, the other down at you, and both when you're near
		var s := k * 2 - 1.0
		var grabs := clampf(maxf(sin(c * (0.7 + k * 0.19) + p * 1.7 + k * 2.6) * 1.6, w.near * 1.2 + (0.9 if hangs else 0.0)), 0, 1) * over_rim
		var shoulder: Vector3 = into * e.pieces[3 + k * 2].node.global_position
		var down: Vector3 = into.basis * ((you - e.position).normalized() * 0.9 + Vector3(sin(c * 2.7 + p + k * 2), sin(c * 3.9 + k), cos(c * 2.2 + p)) * 0.28)
		if hangs:
			s = -s # a hanging zombie is the other way round
		var hold_on: Vector3 = into * (w.at + inn.cross(Vector3.UP) * -s * 0.36 + Vector3.UP * 0.04 - inn * 0.05)
		e.reach(3 + k * 2, hold_on.lerp(shoulder + down.normalized() * 0.66, grabs), Vector3(s, 0.4, 0.5), quick)
	if w.near > 0.55 and over_rim >= 1 and w.rips < INF: # the zombie wants the player so much that an arm comes off, and falls at the player's feet
		w.rips -= delta
		var arm := 8 if not e.pieces[8].has("gone") else 10
		if w.rips <= 0 and not e.pieces[arm].has("gone"):
			w.rips = INF
			var elbow: Vector3 = e.pieces[arm].node.global_position
			e.sever(arm, inn * 1.2 + Vector3(randfn(0, 0.4), -1.5, randfn(0, 0.4)))
			arena.play_for_all("reach_rip", elbow, 1.0, 3)
			arena.play_for_all("arm_on_steps", elbow + Vector3.DOWN * 2.5)
			for i in 3:
				arena.spray(elbow, Vector3(randfn(0, 0.3), -1, randfn(0, 0.3)), 2.0)
	if e.dusted < c: # the zombie leans over, and crumbs come down
		e.dusted = c + randf_range(0.7, 2.4)
		var from: Vector3 = w.at + inn.cross(Vector3.UP) * randf_range(-0.5, 0.5) + inn * 0.05
		var crumbs = arena.burst(from, Color("4a463e"), 6, 0.05)
		crumbs.direction = inn * 0.3
		crumbs.fastest = 0.8
		crumbs.slowest = 0.1
		crumbs.life = 1.3
		if randf() < 0.6: # blood out of the zombie's mouth
			var drool = arena.burst(e.mouth(), Color("7a0606"), 3, 0.045)
			drool.direction = Vector3.DOWN
			drool.fastest = 0.6
			drool.life = 1.4
		if randf() < 0.35:
			arena.play("slab_dust", from, 1.2, -3)
