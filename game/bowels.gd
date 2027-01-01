extends Node3D
# THE BOWELS: one floor of the tower is made of flesh (idea 39 of issue 84). Somewhere behind a wall beats a heart, and every beat runs from the heart through the veins of floor, walls
# and ceiling, so the player can follow the beats back. Doorways are mouths: a mouth snaps shut before the player and opens for enemies, and any shot makes a mouth do the opposite.
# Walls bleed and grow together again. When the heart dies the whole floor cramps: every mouth hangs open for good, enemies fall, and what lay on the floor when the last
# breath went by never gets up. The next floor waits for the end of the heart (beats.gd). What everything looks like is in bowels_look.gd, and the veins are in paint.gd (`living`).
# One such node hangs on the floor ("bowels"), and arena.bowels is the node of the player's floor, or null.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/bowels_look.gd")
const Life := preload("res://game/bowels_life.gd")
const RUNS := 15.0 # metres a second that a beat runs
const RATES := [0.85, 1.25, 1.9] # beats a second: calm, a player is near, and hurt
const NEAR := 11.0 # metres from the heart to a player who is near
const TOUGH := [500, 110] # what the heart stands, and how much more on each floor
const SOFT := 3.0 # how much more a bullet takes out of flesh than out of stone
const CLOSES := 7.0 # seconds without a shot until a wound in a wall begins to close,
const GROWS := 0.22 # and seconds for each block then
const DOOR := Vector3(1.9, 3.0, 0.5) # a mouth
const REACH := 3.2 # metres from a mouth at which a player wakes the mouth
const TREMBLES := 0.45 # seconds of warning
const TIRES := 5.0 # seconds that a mouth stays shut at most
const RESTS := {shot = 22.0, tired = 7.0, fed = 9.0} # seconds until the mouth shuts again
const CHEWS := {every = [6.0, 15.0], near = 17.0, lasts = 2.5, shut = 1.3} # seconds from one time that a mouth chews to the next, metres to a player who sees that, seconds of chewing, and then shut
const BITE := 14
const CRAMPS := 2.6 # seconds from the end of the heart to the last breath
const FADES := 10.0 # metres a second that death runs through the floor

var arena: Node3D
var shell: Node3D # the walls and lamps around
var number := 0
var plan := {}
var heart := Vector2i.MAX # the cell
var middle := Vector3.ZERO # and the middle of the heart, on this floor
var chambers: Array[MeshInstance3D] = []
var hull: StaticBody3D
var glow: OmniLight3D
var health := 0
var most := 1
var dead := -1.0 # seconds since the heart died
var mouths := {} # cell: {at, along, state, t, open, busy, rests, sleeps, parts, shape}
var clock := 0.0 # of the beat, 0 to 1
var runs := [999.0, 999.0] # metres that the last two beats have run
var breath := 0.0
var ticks := 0.0
var wounds := {} # cell: [how many blocks are gone, when that changed last]
var age := 0.0
var bled := Vector2i.ZERO # the step, and how many shots bled in that step
var told := false # that the floor is dead
var life: Node3D # eyes, boils, feelers and slime (bowels_life.gd)
var hungry := 5.0 # seconds until the next mouth chews

func setup(from: Node3D, floor_number: int, of: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	number = floor_number
	plan = of
	name = "bowels"
	shell = get_parent().get_node("shell")
	heart = Floors.heart(arena.tower_seed, number)
	most = TOUGH[0] + TOUGH[1] * number
	health = most
	for at: Vector2i in plan:
		if plan[at] == "D":
			if b.tired(): await b.go
			mouths[at] = mouth(at)
	if heart != Vector2i.MAX:
		middle = arena.cell_center(heart.x, heart.y) + Vector3.UP * 1.45
		chambers = Look.heart()
		for part in chambers:
			part.position = middle * Vector3(1, 0, 1)
			add_child(part)
		hull = Arena.hard(self, [[middle, Vector3(1.05, 1.7, 0.9)], [middle + Vector3.UP * 1.6, Vector3(0.5, 1.6, 0.4)]])
		hull.set_meta("organ", stabbed)
		glow = Arena.lamp_of(Color("ff8a6a"), 4.4, 1.0, middle + Vector3(0.78, 0.7, 0.78)) # no shadow, so the light comes through the flesh of the walls around
		add_child(glow)
	for l: Dictionary in shell.lamps:
		l.mood = "beats" if l.mood != "dead" else "dead"

func comes_alive(lives: Array, b: Arena.Mason.Site) -> void:
	life = Life.new()
	add_child(life)
	await life.setup(arena, self, lives, b)

func mouth(at: Vector2i) -> Dictionary:
	var along := Vector3.RIGHT if plan.get(at + Vector2i.UP, " ") == "#" else Vector3.BACK
	var node := Node3D.new()
	node.position = arena.cell_center(at.x, at.y)
	node.rotation.y = 0.0 if along == Vector3.BACK else PI / 2
	add_child(node)
	var parts: Array[MeshInstance3D] = []
	for up: bool in [true, false]:
		for teeth: bool in [false, true]:
			parts.append(Arena.shown(Look.jaw(up, teeth), null))
			node.add_child(parts[-1])
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	body.set_meta("organ", struck.bind(at))
	node.add_child(body)
	var shape := Arena.box_shape(Vector3(2, DOOR.y, DOOR.z), Vector3.UP * DOOR.y / 2)
	shape.disabled = true
	body.add_child(shape)
	var m := {at = node.position, along = along, state = "gapes", t = 0.0, open = 1.0, busy = 0.0, rests = 0.0, sleeps = hash([arena.tower_seed, number, at, "sleeps"]) % 10 < 3, parts = parts, shape = shape, rammed = 0, brief = false}
	poses(m)
	return m

# The upper gum comes down out of the lintel and the lower gum up out of the floor, and the teeth go along.
func poses(m: Dictionary) -> void:
	var up: float = lerpf(1.32, 0.2, m.open)
	var low: float = lerpf(1.02, -0.36, m.open)
	m.parts[0].transform = Transform3D(Basis.from_scale(Vector3(1, maxf(up, 0.05), 1)), Vector3.UP * (DOOR.y + 0.02))
	m.parts[1].position.y = DOOR.y + 0.02 - up
	m.parts[2].transform = Transform3D(Basis.from_scale(Vector3(1, maxf(low, 0.02), 1)), Vector3.ZERO)
	m.parts[3].position.y = low

# A floor the player comes back to, or falls through: the heart stopped long ago.
func is_over() -> void:
	dead = 99.0
	told = true
	health = 0
	for m: Dictionary in mouths.values():
		m.state = "slack"
		m.open = 0.9
		poses(m)
	rots()

func rots() -> void:
	if glow:
		glow.hide()
	for mat: Arena.Paint in Look.alight.values():
		mat.emission_energy_multiplier = 0.0
	for part in chambers:
		part.scale = Vector3(1.05, 0.72, 1.0)

func is_here() -> bool:
	return arena.level == get_parent()

# --- The beat ---

func _process(delta: float) -> void:
	if not is_instance_valid(shell) or not is_here() and arena.next != get_parent(): # the player sees the floor from the stairs already
		arena.hush(get_node_or_null("motor_wall_lung"))
		return
	var breathing: bool = dead < 0 and is_here() and not arena.over and (arena.playing or not arena.need_mouse)
	if breathing:
		arena.sounds.engine(self, "wall_lung", 1.0, 0.0, arena.player.position + Vector3.DOWN)
	else:
		arena.hush(get_node_or_null("motor_wall_lung"))
	var me: Vector3 = arena.player.position - global_position
	var hurt := 1.0 - float(health) / most
	var rate: float = lerpf(RATES[0], RATES[1], smoothstep(NEAR, NEAR * 0.4, me.distance_to(middle))) if hurt <= 0 else lerpf(RATES[1], RATES[2], hurt)
	breath += delta * (1.15 if dead < 0 else 7.0 * smoothstep(CRAMPS, 0.4, dead))
	if dead < 0:
		var was := clock
		clock += delta * rate
		if was < 0.3 and clock >= 0.3: # the chambers above, and the second half of the beat
			if breathing:
				arena.play("valve_beat", to_global(middle), 1.0 + hurt * 0.15)
			runs = [0.0, runs[0]]
		if clock >= 1:
			clock -= 1
			runs = [0.0, runs[0]]
			if breathing:
				arena.play("muscle_beat", to_global(middle), 0.93 + hurt * 0.13)
	for k in 2:
		runs[k] += RUNS * delta
	var life := 1.0 if dead < 0 else smoothstep(CRAMPS, CRAMPS * 0.7, dead)
	var at := to_global(middle)
	RenderingServer.global_shader_parameter_set("pulse_at", Vector4(at.x, at.y, at.z, life))
	RenderingServer.global_shader_parameter_set("pulse", Vector4(runs[0], runs[1], breath, maxf(dead - CRAMPS, 0.0) * FADES))
	if chambers and dead < CRAMPS:
		var low := exp(-clock * 7.0) if dead < 0 else 0.5 + 0.5 * sin(dead * 23.0) * (1 - dead / CRAMPS)
		var high := exp(-fposmod(clock - 0.3, 1.0) * 8.0)
		chambers[0].scale = Vector3.ONE * (1.0 + 0.1 * low)
		chambers[1].scale = Vector3.ONE * (1.0 + 0.08 * high)
		glow.light_energy = (0.5 + 2.2 * low + 0.9 * high) * life
		for mat: Arena.Paint in Look.alight.values():
			mat.emission_energy_multiplier = (0.17 + 0.36 * low + 0.12 * high) * life
	for l: Dictionary in shell.lamps:
		if l.mood == "beats" and not (l.get("cut", false) or l.get("doused", false) or l.get("gripped", false)):
			var far: float = middle.distance_to(l.at)
			var beat := exp(-maxf(runs[0] - far, 0) * 0.4) * float(runs[0] > far) if life > 0 else 0.0
			l.light.light_energy = Arena.Shell.LIT * (0.72 + 0.42 * beat) * (1.0 if (dead - CRAMPS) * FADES < far else 0.62)

# --- Every step ---

func _physics_process(delta: float) -> void:
	if not is_here() or arena.over:
		return
	age += delta
	for cell: Vector2i in mouths:
		works(cell, mouths[cell], delta)
	wakes()
	hungry -= delta
	if hungry <= 0 and dead < 0 and (not arena.coop or arena.coop.leads()):
		hungry = randf_range(CHEWS.every[0], CHEWS.every[1]) / maxf(mouths.size(), 1) * 2.5
		gets_hungry()
	ticks -= delta
	if ticks <= 0:
		ticks = GROWS
		if dead < 0:
			heals()
	if dead < 0:
		var me: CharacterBody3D = arena.player # the breath lifts a player who stands on the floor
		if me.is_on_floor():
			me.body.speed.y += cos(breath) * 0.5 * delta * arena.hud.movement.value
	elif dead < 60:
		dies(delta)

# Enemies who come near a mouth: the mouth lets enemies through, always.
func wakes() -> void:
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if e.rising > 0 or absf(e.position.y - global_position.y) > 2.5:
			continue
		var cell := Arena.cell_at(e.position)
		for to: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cell + to in mouths and e.position.distance_to(mouths[cell + to].at + Vector3.UP * global_position.y) < 2.1:
				var m: Dictionary = mouths[cell + to]
				m.busy = 0.8
				if m.state == "shuts" and m.t > 0.5 and arena.is_ours(e):
					tells("opens", cell + to, 0)

# A mouth that gapes with nobody between the jaws chews on nothing and snaps shut, alone and for no reason (the user, 2026-12-31: "should close like a mouth occasionally").
func gets_hungry() -> void:
	var all := mouths.keys().filter(func(c: Vector2i) -> bool:
		var far: float = to_global(mouths[c].at).distance_to(arena.player.position)
		return mouths[c].state == "gapes" and mouths[c].busy <= 0 and far < CHEWS.near and far > 1.8)
	if all:
		tells("chews", all.pick_random(), 0)

# How far the jaws are open while a mouth chews: two slow, wet bites that never quite meet, and a last wide yawn.
static func chewing(t: float) -> float:
	var u := t / CHEWS.lasts
	return lerpf(0.3, 1.0, 0.5 + 0.5 * cos(u * TAU * 2.0)) if u < 0.8 else 1.0 - 0.12 * sin((u - 0.8) * 5 * PI)

func works(cell: Vector2i, m: Dictionary, delta: float) -> void:
	m.t += delta
	m.busy -= delta
	m.rests -= delta
	var goal: float = 0.0 if m.state == "shuts" else 1.0
	match m.state:
		"gapes":
			if not m.sleeps and m.rests <= 0 and m.busy <= 0 and comes(m):
				tells("trembles", cell, 0)
		"trembles":
			goal = 0.86 + 0.09 * sin(m.t * 60.0)
			if m.t > TREMBLES:
				turns(m, "shuts")
				arena.play("gum_smack", to_global(m.at) + Vector3.UP * 1.5)
		"chews":
			goal = chewing(m.t)
			if m.busy > 0: # an enemy comes
				turns(m, "opens")
			elif m.t > CHEWS.lasts:
				turns(m, "shuts")
				m.brief = true
				arena.play("gum_smack", to_global(m.at) + Vector3.UP * 1.5)
			elif int(m.t / CHEWS.lasts * 4) != int((m.t - delta) / CHEWS.lasts * 4):
				arena.play("gut_chews", to_global(m.at) + Vector3.UP * 1.5, randf_range(0.8, 1.0), -7)
		"shuts":
			if m.t > (CHEWS.shut if m.brief else TIRES):
				m.rests = RESTS.tired if not m.brief else 0.0
				turns(m, "opens")
				arena.play("gape_yawn", to_global(m.at) + Vector3.UP * 1.5)
			elif m.shape.disabled and m.open < 0.08 and not bites(m):
				m.shape.disabled = false
			elif not m.shape.disabled:
				rams(cell, m)
		"opens":
			if m.open > 0.98:
				turns(m, "gapes")
		"slack": goal = 0.9
	if not is_equal_approx(m.open, goal):
		m.open = move_toward(m.open, goal, delta * (1.8 if m.state == "chews" else 9.0 if goal < 0.5 else 3.2 if m.state == "opens" else 6.0))
		poses(m)

func turns(m: Dictionary, state: String) -> void:
	m.state = state
	m.t = 0.0
	m.brief = false
	if state != "shuts":
		m.shape.disabled = true

# The player at this machine is on the way to the mouth.
func comes(m: Dictionary) -> bool:
	var me: CharacterBody3D = arena.player
	var off: Vector3 = me.position - global_position - m.at
	var far: float = off.dot(m.along)
	return absf(off.y) < 1.5 and absf(far) < REACH and absf(far) > 0.9 and absf(off.dot(m.along.cross(Vector3.UP))) < 1.4 and me.velocity.dot(m.along) * -signf(far) > 1.0 and not me.down

# A player or an enemy between the jaws. The mouth can't shut then, spits out what is left and gapes again, so nobody is ever shut in.
func bites(m: Dictionary) -> bool:
	var fed := false
	var side: Vector3 = m.along.cross(Vector3.UP)
	var here: Vector3 = to_global(m.at)
	for e: Node3D in arena.near(here, 2.4):
		var off: Vector3 = e.position - here
		if absf(off.dot(m.along)) > 0.7 or absf(off.dot(side)) > 1.1 or e.rising > 0:
			continue
		fed = true
		if arena.is_ours(e):
			var way: Vector3 = m.along * signf(off.dot(m.along) + 0.01)
			if e.boss or e.kind == "brute":
				e.hurt(140)
			else:
				e.halve(Vector3.UP * e.size, Vector3.UP, way, e.health, 6.0) # and once in a while only the legs are gone
	var me: CharacterBody3D = arena.player
	var off: Vector3 = me.position - here
	if absf(off.y) < 1.5 and absf(off.dot(m.along)) < 0.62 and absf(off.dot(side)) < 1.05:
		fed = true
		var on := signf(me.velocity.dot(m.along) + 0.001 * off.dot(m.along)) # out on the side the player wanted to go
		me.hurt(BITE, here)
		me.velocity = m.along * on * 7.0 + Vector3.UP * 1.5
		me.rattle(0.8)
	if fed:
		arena.play("gut_chews", here + Vector3.UP * 1.4)
		arena.only_here(func() -> void:
			for k in 3:
				arena.spray(here + Vector3.UP * (0.9 + 0.3 * k) + side * randf_range(-0.6, 0.6), m.along * (1 - k % 2 * 2) + Vector3.UP * 0.4, 1.2))
		m.rests = RESTS.fed
		turns(m, "opens")
	return fed

# A player who runs into a shut mouth: the mouth gags and opens. Walking only makes the lips wet.
func rams(cell: Vector2i, m: Dictionary) -> void:
	var me: CharacterBody3D = arena.player
	var off: Vector3 = me.position - global_position - m.at
	var far: float = off.dot(m.along)
	if (me.sprinting or me.dodging > 0) and absf(off.y) < 1.5 and absf(far) < 0.95 and absf(off.dot(m.along.cross(Vector3.UP))) < 1.1 and m.t > 0.3:
		me.velocity = m.along * signf(far) * 3.0
		me.rattle(0.5)
		tells("opens", cell, 1)

# --- What everybody hears ---

# Done here, and told to friends. much: for "opens" 1 if a shot or a player hurt the mouth, for "hurt" how much the heart lost.
func tells(what: String, cell: Vector2i, much: int) -> void:
	happens(what, cell, much)
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("bowels", [number, what, cell, much])

func hear(v: Array) -> void:
	if Arena.Coop.fits(v, [TYPE_INT, TYPE_STRING, TYPE_VECTOR2I, TYPE_INT]) and v[0] == number and is_here():
		arena.untold(happens.bind(v[1], v[2], v[3]))

func happens(what: String, cell: Vector2i, much: int) -> void:
	match what:
		"hurt": hurts(clampi(much, 0, 2000))
		"dies": ends()
	if cell not in mouths or mouths[cell].state == "slack":
		return
	var m: Dictionary = mouths[cell]
	var here: Vector3 = to_global(m.at) + Vector3.UP * 1.5
	match what:
		"trembles":
			if m.state in ["gapes", "chews"]:
				turns(m, "trembles")
				arena.play("lip_flutter", here)
		"chews":
			if m.state == "gapes":
				turns(m, "chews")
				arena.play("gape_yawn", here, 0.85, -5)
		"snaps":
			if m.state in ["gapes", "opens", "trembles", "chews"]:
				turns(m, "shuts")
				arena.play("gum_smack", here)
		"opens":
			if m.state in ["shuts", "trembles", "chews"]:
				turns(m, "opens")
				m.rests = RESTS.shot if much else 2.0
				arena.play("gape_hurt" if much else "gape_yawn", here)

func state() -> Array:
	return [health, dead >= 0, mouths.keys().filter(func(c: Vector2i) -> bool: return mouths[c].state == "slack")]

func hear_state(v: Variant) -> void:
	if not v is Array or not Arena.Coop.fits(v, [TYPE_INT, TYPE_BOOL, TYPE_ARRAY]):
		return
	health = clampi(v[0], 0, most)
	if v[1]:
		is_over()
	for c: Variant in v[2]:
		if c is Vector2i and c in mouths:
			mouths[c].state = "slack"

# --- What a shot does ---

# Something that flies meets this floor (`shot` in worm.gd asks). True if that was flesh, so that no spark flies and no stone cracks.
func shot(what: Variant, at: Vector3, damage: float, dir: Vector3) -> bool:
	if not is_instance_valid(what) or not what is StaticBody3D:
		return false
	if what.has_meta("organ"):
		what.get_meta("organ").call(at, damage, dir)
		return true
	var up: Node = what.get_parent()
	if what == shell.roof:
		shell.wear(at, damage)
	elif up != get_parent() and up != arena.holes.holder:
		return false
	else:
		arena.holes.bullet(at + dir * 0.04, arena.Holes.bite(damage) * SOFT, dir)
	bleeds(at, dir, damage)
	return true

# Not each of a shotgun's fourteen pellets.
func bleeds(at: Vector3, dir: Vector3, damage: float) -> void:
	var now := Engine.get_physics_frames()
	bled = Vector2i(now, bled.y + 1 if bled.x == now else 1)
	if bled.y > 3:
		return
	if life:
		life.flinches(at)
	arena.spray(at - dir * 0.08, (-dir + Vector3.UP * 0.25 + Vector3(randfn(0, 0.2), 0, randfn(0, 0.2))).normalized(), clampf(0.35 + damage / 180.0, 0.4, 1.5) * (1.0 if dead < 0 else 0.5))
	var lumps: Arena.Bits.Burst = arena.burst(at - dir * 0.1, Color("7a4a40"), 5, 0.07)
	lumps.direction = -dir
	lumps.spread = 45
	lumps.life = 0.9
	if bled.y == 1:
		arena.play("wall_pulp", at, randf_range(0.82, 1.14))

# A mouth does the opposite of what the mouth did.
func struck(at: Vector3, damage: float, dir: Vector3, cell: Vector2i) -> void:
	bleeds(at, dir, damage)
	if mouths[cell].state == "shuts":
		tells("opens", cell, 1)

# A shot, or a body, goes from here to there, on this floor (`pierce` in shell.gd). An open mouth feels what hits the upper gum or the teeth.
func pierced(a: Vector3, b: Vector3) -> void:
	if arena.quiet or a.distance_squared_to(b) < 1:
		return
	for cell: Vector2i in mouths:
		var m: Dictionary = mouths[cell]
		var from: float = (a - m.at).dot(m.along)
		var to: float = (b - m.at).dot(m.along)
		if m.state not in ["gapes", "opens", "chews"] or from * to > 0 or from == to:
			continue
		var at := a.lerp(b, from / (from - to)) - (m.at as Vector3)
		if absf(at.dot(m.along.cross(Vector3.UP))) < DOOR.x / 2 and (at.y > 2.3 and at.y < DOOR.y + 0.1 or at.y > -0.05 and at.y < 0.22):
			bleeds(to_global(m.at + at), (b - a).normalized(), 40)
			tells("snaps", cell, 0)

func blasted(at: Vector3, reach: float, damage: int) -> void:
	if damage < 50 or arena.quiet:
		return
	for cell: Vector2i in mouths:
		if to_global(mouths[cell].at + Vector3.UP * 1.5).distance_to(at) < reach and mouths[cell].state == "shuts":
			tells("opens", cell, 1)
	if dead < 0 and heart != Vector2i.MAX and to_global(middle).distance_to(at) < reach * 0.8 and (is_open() or to_global(middle).distance_to(at) < 1.6):
		tells("hurt", Vector2i.MAX, damage)

# A wall beside the heart has come down.
func is_open() -> bool:
	return Floors.WAYS.any(func(way: Vector2i) -> bool: return arena.map.get(heart + way) == ".")

# The door frame is gone, and with the frame the jaws (`loses` in shell.gd).
func tears_out(cell: Vector2i) -> void:
	if cell in mouths and mouths[cell].state != "slack":
		turns(mouths[cell], "slack")
		for part: Node3D in mouths[cell].parts:
			part.hide()

# --- The heart ---

func stabbed(at: Vector3, damage: float, dir: Vector3) -> void:
	bleeds(at, dir, damage * 2)
	if dead < 0:
		arena.hud.hit_marker(true)
		tells("hurt", Vector2i.MAX, roundi(damage))

func hurts(much: int) -> void:
	if dead >= 0:
		return
	var whole := health == most
	health = maxi(health - much, 0)
	arena.play("blood_jet", to_global(middle))
	if whole: # the tower defends the heart, once
		arena.player.rattle(0.7)
		arena.play("organ_cry")
		for cell: Vector2i in mouths:
			if mouths[cell].state == "gapes" and mouths[cell].busy <= 0:
				turns(mouths[cell], "trembles")
		if not arena.quiet and not arena.is_cleared():
			arena.wake(4)
	if health == 0 and not arena.quiet and (not arena.coop or arena.coop.leads()):
		tells("dies", Vector2i.MAX, 0)
	elif health == 0 and arena.coop and arena.coop.leads(): # a friend's last shot
		(func() -> void: tells("dies", Vector2i.MAX, 0)).call_deferred()

# Everything clenches, and every enemy who walks on this floor falls.
func ends() -> void:
	if dead >= 0:
		return
	dead = 0.0
	health = 0
	var here := to_global(middle)
	arena.hush(get_node_or_null("motor_wall_lung"))
	arena.play("last_spasm", here)
	arena.player.rattle(1.0)
	for m: Dictionary in mouths.values():
		if m.state != "slack":
			turns(m, "slack")
	arena.only_here(func() -> void:
		for k in 10:
			arena.spray(here + Vector3.UP * randf_range(-0.4, 0.6), Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 10) + Vector3.UP * randf_range(0.1, 0.8), 3.0, "sheet"))
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and e.rising <= 0 and not e.boss:
			arena.hurl(e, Vector3(randfn(0, 1), 0.3, randfn(0, 1)).normalized(), 5.0)

# First the cramp, with blood out of every wall near the player, then the last breath, and behind the breath everything is grey and dead.
func dies(delta: float) -> void:
	var was := dead
	dead += delta
	if dead < CRAMPS:
		if int(dead * 4) != int(was * 4):
			arena.player.rattle(0.85 * (1 - dead / CRAMPS) + 0.2)
			arena.only_here(weeps)
		return
	if not told:
		told = true
		rots()
		arena.play("empty_lung", to_global(middle))
		if arena.next: # the coffins stand there already
			arena.yard.one_more()
		elif not arena.coop or arena.coop.leads():
			arena.to_spawn /= 2 # who would have crawled out of dead flesh?
			if arena.coop:
				arena.coop.net.tell("wave", [arena.wave, arena.to_spawn])
		arena.hud.announce("THE HEART IS STILL\nTake one more coffin")
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var far: float = e.position.distance_to(to_global(middle))
		if far < (dead - CRAMPS) * FADES and not e.has_meta("stilled") and arena.is_ours(e) and e.rising <= 0:
			e.set_meta("stilled", true)
			if e.kind in Arena.Enemy.COMMON:
				e.hurt(e.health)
			else:
				e.hurt(e.max_health / 2)

# Blood comes out of the walls near the player.
func weeps() -> void:
	var me: Vector2i = arena.cell_of(arena.player.position)
	for tries in 12:
		var cell := me + Vector2i(randi_range(-4, 4), randi_range(-4, 4))
		var way: Vector2i = Floors.WAYS.pick_random()
		if arena.map.get(cell) == "#" and arena.map.get(cell + way, "#") in ".S":
			var out := Vector3(way.x, 0, way.y)
			arena.spray(to_global(arena.cell_center(cell.x, cell.y) + out * 1.06 + Vector3.UP * randf_range(1.0, 3.2)), out + Vector3.UP * 0.2, 1.4)

# --- Walls grow together again ---

func heals() -> void:
	var holes: Arena.Holes = arena.holes
	for cell: Vector2i in holes.gone:
		var lost: int = holes.gone[cell].count(1)
		var w: Array = wounds.get_or_add(cell, [0, age])
		if lost > w[0]:
			w[1] = age
		w[0] = lost
		if lost == 0 or age - w[1] < CLOSES or holes.kind(cell) != "#" or cell in holes.taken or cell in holes.through:
			continue
		var at: Vector3 = to_global(arena.cell_center(cell.x, cell.y))
		if arena.near(at, 2.0) or arena.player.position.distance_to(at) < 1.6: # nobody is walled in
			continue
		w[0] = lost - 1
		holes.mends(cell, deepest(holes.gone[cell]))
		arena.play("knit_wall", at, randf_range(0.81, 1.13))

# The lost block that touches most blocks, so a wound closes from the edges.
static func deepest(gone: PackedByteArray) -> int:
	var best := -1
	var most_by := -1
	var i := gone.find(1)
	while i >= 0:
		var by := int(i % 8 > 0 and not gone[i - 1]) + int(i % 8 < 7 and not gone[i + 1]) + int(i / 8 % 16 > 0 and not gone[i - 8]) + int(i / 8 % 16 < 15 and not gone[i + 8]) + int(i > 127 and not gone[i - 128]) + int(i < 896 and not gone[i + 128])
		if by > most_by:
			most_by = by
			best = i
		i = gone.find(1, i + 1)
	return best
