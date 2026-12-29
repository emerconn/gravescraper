extends RefCounted
# What you carry on 3 and 4: not guns, but things you set off that then fight for you. This is the two pockets, and what your
# hands do for the second a throw takes. What flies has a separate script.
# The items get the player out of trouble, the items don't play the game for the player: each item is used up, and while the player throws an item nothing protects the player.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Quad := preload("res://game/quad.gd")
const Dart := preload("res://game/dart.gd")
const Gunship := preload("res://game/gunship.gd")
const Mech := preload("res://game/mech.gd")
const Soda := preload("res://game/soda.gd")
const Pit := preload("res://game/pit.gd")
const Judge := preload("res://game/judge.gd")
const Hook := preload("res://game/hook.gd")
const SLOTS := 2
# what: for the stand. price: there. go: when the item leaves the player's hands, over: when the player has the gun again, in seconds.
const ALL := {
	drone = {name = "GUN DRONE", what = "flies around you, shoots enemies", price = 1500, color = "7adfff", go = 0.86, over = 1.2},
	kamikaze = {name = "KAMIKAZE DRONE", what = "dives into the thickest crowd", price = 2000, color = "ff7a4a", go = 0.84, over = 1.2},
	hook = {name = "ZIPLINE HOOK", what = "thrown off the tower, get back up", price = 2000, color = "ffd36b", news = "tap F in a fall, when the claw glints"}, # never in a pocket: the hook has a separate place (hook.gd)
	pit = {name = "BOTTOMLESS GRAVE", what = "drags in every enemy around", price = 2500, color = "b06bff", go = 0.84, over = 1.2},
	judge = {name = "JUDGEMENT", what = "fire from the sky, where you look", price = 4000, color = "fff0b0", go = 0.86, over = 1.3},
	apache = {name = "APACHE", what = "circles the tower, shreds enemies", price = 6000, color = "ff4a3a", go = 0.92, over = 1.25},
	mech = {name = "IRON COFFIN", what = "a walking tank from the sky. Climb in", price = 7500, color = "ffb040", go = 0.86, over = 1.2},
}
# What's new after which floor. The higher the player gets, the wilder the item is, and the first item of each kind is a present.
const UNLOCKS := {1: "drone", 2: "kamikaze", 3: "pit", 4: "judge", 5: "mech", 6: "hook", 7: "apache"}
# Where the item in the player's hands is, as the player's eyes see the item: [when, where, turned]
# Pulling the cord of a generator: when the player's hand has the cord, when the player has pulled the cord all the way, when the next pull may come and when
# your gun is back.
const TUG := {has = 0.22, pulled = 0.39, again = 0.66, over = 0.82}
const FLUNG := 0.62 # seconds until the player has both hands back, once the generator has caught
const MOVES := {
	drone = [[0.0, Vector3(0, -0.75, -0.36), Vector3(0.6, 0, 0)], [0.24, Vector3(0, -0.19, -0.47), Vector3(0.25, 0.1, 0)], [0.5, Vector3(0, -0.2, -0.46), Vector3(0.2, -0.05, 0)], [0.68, Vector3(0, -0.36, -0.43), Vector3(0.3, 0, 0)], [0.88, Vector3(0, 0.1, -0.52), Vector3(-0.15, 0, 0)]],
	kamikaze = [[0.0, Vector3(0.6, -0.8, -0.3), Vector3(0.9, 0.3, -0.3)], [0.27, Vector3(0.23, -0.05, -0.58), Vector3(0.12, 0.08, 0.05)], [0.5, Vector3(0.23, -0.05, -0.57), Vector3(0.12, 0.05, 0.03)], [0.7, Vector3(0.31, 0.02, -0.4), Vector3(0.38, 0.1, -0.12)], [0.85, Vector3(0.1, 0.05, -0.85), Vector3(0.1, 0, 0)]],
	pit = [[0.0, Vector3(0.3, -0.75, -0.3), Vector3(0.6, 0.4, 0)], [0.25, Vector3(0.08, -0.17, -0.44), Vector3(0.5, 0.5, 0.1)], [0.5, Vector3(0.08, -0.16, -0.43), Vector3(0.45, 0.45, 0.1)], [0.7, Vector3(0.32, 0.08, -0.25), Vector3(0.9, 0.2, -0.3)], [0.87, Vector3(0.05, 0.02, -0.75), Vector3(0.2, 0, 0)]],
	judge = [[0.0, Vector3(0.2, -0.75, -0.3), Vector3(0.4, 0, 0)], [0.26, Vector3(0.1, -0.08, -0.46), Vector3(0.1, 0, 0.1)], [0.4, Vector3(0.12, -0.02, -0.46), Vector3(0, 0, 0.7)], [0.52, Vector3(0.08, -0.04, -0.46), Vector3(0, 0, -0.6)], [0.64, Vector3(0.12, -0.02, -0.46), Vector3(0, 0, 0.7)], [0.86, Vector3(0.1, 0.12, -0.5), Vector3(-0.3, 0, 0)]],
	mech = [[0.0, Vector3(0.25, -0.75, -0.3), Vector3(1.0, 0, 0)], [0.25, Vector3(0.06, -0.17, -0.42), Vector3(1.3, 0.3, 0.1)], [0.5, Vector3(0.06, -0.16, -0.42), Vector3(1.25, 0.3, 0.1)], [0.7, Vector3(0.24, -0.4, -0.2), Vector3(0.6, 0.1, -0.2)], [0.87, Vector3(0.05, -0.08, -0.72), Vector3(1.4, 0, 0)]], # underarm
	apache = [[0.0, Vector3(0.3, -0.75, -0.3), Vector3(1.0, 0, 0)], [0.25, Vector3(0.1, -0.16, -0.42), Vector3(1.15, 0.5, 0.2)], [0.52, Vector3(0.1, -0.15, -0.42), Vector3(1.1, 0.45, 0.2)], [0.75, Vector3(0.36, 0.12, -0.2), Vector3(1.9, 0.2, -0.4)], [0.93, Vector3(0.06, 0.04, -0.72), Vector3(0.3, 0, 0)]],
}

var me: CharacterBody3D
var arena: Node3D
var have: Array[String] = ["", ""]
var flying: Array[Node3D] = [] # what's out there, as many as you like
var how := "" # what you're setting off, or "soda", and empty when your hands are free
var soda := "" # which can the player is drinking
var t := 0.0
var pulls := INF # seconds the player's hand has been in the soda machine (soda.gd)
var stood := Transform3D() # and where the can stood
var slot := 0
var prop: Node3D
var happened := {}
var cord := [] # whose you're pulling: [goals.gd, which generator]
var rope: MeshInstance3D
var flung := 0.0 # seconds since that generator threw the player's hand off the cord, or 0

func _init(player: CharacterBody3D) -> void:
	me = player

# No room for that thing? The hook takes no pocket.
func full(id := "") -> bool:
	return me.hook.has if id == "hook" else "" not in have

func add(id: String) -> void:
	if id == "hook":
		me.hook.has = true
	else:
		have[have.find("") if "" in have else 0] = id

# What the player reads about a thing the player just got.
static func news(id: String) -> String:
	return ALL[id].name + ("\n" + ALL[id].news if ALL[id].has("news") else "")

func keys() -> void:
	for i in SLOTS:
		if Input.is_action_just_pressed("kit%d" % (i + 1)) and have[i]:
			if me.hands_full() or not me.holds.free_for("pocket") or me.arena.freefall.how == "falls":
				me.arena.play("deny")
			elif have[i] == "mech" and me.arena.is_cleared():
				me.arena.play("deny")
				me.arena.hud.announce("NOT NOW\nthere's a floor over your head", true)
			else:
				begin(i)

func begin(i: int) -> void:
	arena = me.arena
	slot = i
	take_up(have[i], Gunship.flare_model() if have[i] in ["apache", "mech"] else model(have[i]))

# A can from the machine. stood_at: where that can stands in the machine, if there is a machine.
func drink(id: String, stood_at: Variant = null) -> void:
	arena = me.arena
	soda = id
	pulls = 0.0 if stood_at is Transform3D else INF
	take_up("soda", Soda.can(id))
	if stood_at is Transform3D and how == "soda":
		stood = stood_at
		prop.global_transform = stood

func pull_cord(goal: Node3D, i: int) -> void:
	arena = me.arena
	cord = [goal, i]
	var grip := model("cord")
	flung = 0.0
	rope = Arena.mesh_box(Vector3(0.02, 0.02, 1), Arena.matte(Color("c9b98a")))
	rope.top_level = true
	grip.add_child(rope)
	take_up("cord", grip)

func take_up(what: String, thing: Node3D) -> void:
	if not me.holds.take(what if what in ["soda", "cord"] else "pocket"): # your hands are in the middle of something else
		thing.free()
		return
	how = what
	prop = thing
	t = 0.0
	happened.clear()
	me.reloading = 0
	me.held_for = 0
	me.draw = 0
	me.blow = 9.0
	me.camera.add_child(prop)
	for side: int in [1, -1]:
		var h := Node3D.new()
		Armory.shape(h, "fist", side, Vector2(0.018, 0))
		h.position = Vector3(side * 0.3, -0.8, -0.3)
		me.camera.add_child(h)
		me.grabbing.append(h)
	arena.play("unpack", null, 0.85 if how in ["pit", "drone"] else 1.08)

# Something got hold of the player, or knocked the player down. The player still has the item.
func cancel() -> void:
	if how == "":
		return
	if how == "soda":
		Soda.give(self)
		Soda.throws(self)
	if how == "cord" and is_instance_valid(cord[0]):
		var handle: Node3D = cord[0].rigs[cord[1]].get_node_or_null("handle")
		if handle:
			handle.show()
	how = ""
	if is_instance_valid(prop):
		prop.queue_free()
	prop = null
	for h in me.grabbing:
		h.queue_free()
	me.grabbing.clear()
	me.drawn = 0

func once(when: float) -> bool:
	if t < when or when in happened:
		return false
	happened[when] = true
	return true

func step(delta: float) -> void:
	if how == "":
		return
	t += delta
	if how == "soda":
		Soda.drink(self, delta)
	else:
		call("throw_" + how, delta)
	if t >= (ALL[how].over if how in ALL else TUG.over if how == "cord" else Soda.OVER):
		cancel()

# The item leaves the player's hands, where the item is right now.
func let_go(node: Node3D, speed: Vector3) -> void:
	node.arena = arena
	node.velocity = me.velocity + speed
	node.transform = prop.global_transform.orthonormalized()
	arena.game.add_child(node)
	node.name = how
	flying = flying.filter(func(d: Variant) -> bool: return is_instance_valid(d))
	flying.append(node)
	have[slot] = ""
	prop.queue_free()
	prop = null

# Folded up in both hands. The arms snap out, the rotors start, and up the drone goes.
func throw_drone(delta: float) -> void:
	var at: Array = Armory.along(MOVES.drone, minf(t, 0.88))
	if prop:
		prop.position = at[0]
		prop.rotation = at[1]
		Quad.fold(prop, smoothstep(0.27, 0.37, t))
		Quad.turn_rotors(prop, delta * 60 * smoothstep(0.38, 0.8, t))
	for i in 2:
		var side := 1.0 - i * 2
		var h: Node3D = me.grabbing[i]
		var to: Vector3 = at[0] + Vector3(side * 0.13, -0.03, 0.02) if t < ALL.drone.go else Vector3(side * 0.22, 0.14, -0.5) if t < 0.96 else Vector3(side * 0.36, -0.8, -0.3)
		h.position = h.position.lerp(to, 1 - exp(-delta * (30 if t < ALL.drone.go else 14)))
		h.rotation = Vector3(0.35, side * 0.25, side * 0.55)
	if once(0.28):
		arena.play("deploy", null, 1.04)
		me.wrist.speed.x += 0.8
		me.neck.speed += Vector3(0.3, 0.1, 0.1)
	if once(0.4):
		arena.play("spool", null, 1.34, -3)
	if once(0.66):
		me.body.speed.y -= 0.7
	if once(ALL.drone.go):
		me.body.speed.y += 1.0
		me.neck.speed.x += 0.9
		arena.play("cast", null, 1.23, -1)
		let_go(Quad.new(), Vector3.UP * 4.4 - me.basis.z * 1.3)

# Over the player's shoulder in one hand. The other hand pulls the pin out of the drone's nose, the propeller coughs and starts, and the player throws the drone
# like a paper plane, with a step.
func throw_kamikaze(delta: float) -> void:
	var at: Array = Armory.along(MOVES.kamikaze, minf(t, 0.85))
	if prop:
		prop.position = at[0]
		prop.rotation = at[1]
		Dart.turn_prop(prop, delta * (50 * smoothstep(0.52, 0.7, t) + 9 * float(t > 0.44 and t < 0.5)))
	var gone: bool = t >= ALL.kamikaze.go
	var right: Node3D = me.grabbing[0]
	right.position = right.position.lerp(at[0] + prop.basis * Vector3(0, -0.075, 0.03) if not gone else Vector3(0.06, -0.12, -0.6) if t < 0.95 else Vector3(0.36, -0.8, -0.3), 1 - exp(-delta * (34 if not gone else 13)))
	right.rotation = Vector3(1.0, 0.2, 0.25)
	var left: Node3D = me.grabbing[1] # to the pin, and away with the pin
	left.position = left.position.lerp(Vector3(-0.3, -0.75, -0.3) if t < 0.14 or t > 0.62 else at[0] + at_nose(at[1]) if t < 0.42 else Vector3(-0.2, -0.16, -0.5), 1 - exp(-delta * (18 if t < 0.42 else 24 if t < 0.62 else 8)))
	left.rotation = Vector3(0.3, -0.5, -0.5)
	if once(0.42):
		arena.play("arm", null, 1.0)
		arena.burst(me.camera.global_transform * left.position, Color("ffd890"), 4, 0.012)
		me.neck.speed += Vector3(0.2, 0.3, 0)
	if once(0.52):
		arena.play("spool", null, 0.82, 1)
	if once(0.62): # back, and then forward with the drone
		me.body.speed += Vector3(0.1, 0.1, 0.5)
		me.torso.speed.y -= 1.2
	if once(ALL.kamikaze.go):
		me.body.speed += Vector3(-0.2, -0.5, -1.6)
		me.neck.speed += Vector3(-1.1, 0.5, 0.5)
		me.velocity -= me.basis.z * 1.5
		arena.play("cast", null, 0.91, 1)
		var ahead: Vector3 = -me.camera.global_basis.z
		ahead.y = clampf(ahead.y, -0.1, 0.4)
		let_go(Dart.new(), ahead.normalized() * 11 + Vector3.UP * 1.6)

# A flare: the player holds the flare up, rips the cap off, and the flare spits red. Then overarm, out onto the roof.
func throw_apache(delta: float) -> void:
	var at: Array = Armory.along(MOVES.apache, minf(t, 0.93))
	var gone: bool = t >= ALL.apache.go
	if prop:
		prop.position = at[0]
		prop.rotation = at[1]
	var right: Node3D = me.grabbing[0]
	right.position = right.position.lerp(at[0] + Basis.from_euler(at[1]) * Vector3(0, 0, 0.09) if not gone else Vector3(-0.02, -0.2, -0.6) if t < 1.02 else Vector3(0.36, -0.8, -0.3), 1 - exp(-delta * (36 if not gone else 13)))
	right.rotation = Vector3(0.5, 0.25, 0.4)
	var left: Node3D = me.grabbing[1] # to the flare's cap, and away with the cap
	left.position = left.position.lerp(Vector3(-0.3, -0.75, -0.3) if t < 0.12 or t > 0.66 else at[0] + Basis.from_euler(at[1]) * Vector3(-0.02, 0.02, -0.15) if t < 0.44 else Vector3(-0.3, -0.02, -0.46), 1 - exp(-delta * (20 if t < 0.44 else 26 if t < 0.66 else 8)))
	left.rotation = Vector3(0.4, -0.3, -0.7)
	if once(0.44):
		arena.play("fuse_pull", null, 1.03)
		arena.play("flare_light", null, 1.06)
		if prop:
			Gunship.Flare.lit(prop, arena, "red", true)
		me.neck.speed += Vector3(0.2, 0.4, 0.2)
	if once(0.62):
		me.body.speed += Vector3(0.1, 0.1, 0.5)
	if once(ALL.apache.go):
		me.body.speed += Vector3(-0.1, -0.4, -1.3)
		me.neck.speed += Vector3(-0.9, 0.4, 0.4)
		arena.play("cast", null, 0.94)
		let_go(Gunship.new(), -me.basis.z * 8 + Vector3.UP * 3.2)

# Another flare, but underarm, a few steps ahead of the player: the iron coffin will stand where the flare lands.
func throw_mech(delta: float) -> void:
	var at: Array = Armory.along(MOVES.mech, minf(t, 0.87))
	var gone: bool = t >= ALL.mech.go
	if prop:
		prop.position = at[0]
		prop.rotation = at[1]
	var right: Node3D = me.grabbing[0]
	right.position = right.position.lerp(at[0] + Basis.from_euler(at[1]) * Vector3(0, 0, 0.09) if not gone else Vector3(0.05, 0.02, -0.62) if t < 0.98 else Vector3(0.36, -0.8, -0.3), 1 - exp(-delta * (36 if not gone else 13)))
	right.rotation = Vector3(0.5, 0.25, 0.4)
	var left: Node3D = me.grabbing[1] # strikes the flare against the cap
	left.position = left.position.lerp(Vector3(-0.3, -0.75, -0.3) if t < 0.12 or t > 0.62 else at[0] + Basis.from_euler(at[1]) * Vector3(-0.02, 0.02, -0.15) if t < 0.42 else Vector3(-0.32, -0.12, -0.4), 1 - exp(-delta * (20 if t < 0.42 else 26 if t < 0.62 else 8)))
	left.rotation = Vector3(0.4, -0.3, -0.7)
	if once(0.42):
		arena.play("fuse_pull", null, 1.03)
		arena.play("flare_light", null, 1.06)
		if prop:
			Gunship.Flare.lit(prop, arena, "orange", true)
		me.neck.speed += Vector3(0.2, 0.4, 0.2)
	if once(0.6):
		me.body.speed += Vector3(0.1, -0.5, 0.3)
	if once(ALL.mech.go):
		me.body.speed += Vector3(-0.1, 0.5, -0.7)
		me.neck.speed.x += 0.7
		arena.play("cast", null, 1.0)
		let_go(Mech.new(), -me.basis.z * 6.5 + Vector3.UP * 3.4)

# A small casket, overarm. Something inside hums.
func throw_pit(delta: float) -> void:
	var at: Array = Armory.along(MOVES.pit, minf(t, 0.87))
	var gone: bool = t >= ALL.pit.go
	if prop:
		prop.position = at[0] + Vector3(randfn(0, 0.004), randfn(0, 0.004), 0) * smoothstep(0.2, 0.6, t)
		prop.rotation = at[1]
	one_handed(at, gone, delta)
	if once(0.4):
		arena.play("small_casket")
	if once(0.62):
		me.body.speed += Vector3(0.1, 0.1, 0.5)
	if once(ALL.pit.go):
		me.body.speed += Vector3(-0.1, -0.4, -1.3)
		me.neck.speed += Vector3(-0.9, 0.4, 0.4)
		arena.play("cast", null, 0.94)
		let_go(Pit.new(), -me.camera.global_basis.z * 13 + Vector3.UP * 2.6)
		var from: Vector3 = me.camera.global_position
		var wall: Dictionary = arena.ray(from, flying[-1].position, Arena.WORLD) # you may stand right in front of one
		if wall:
			flying[-1].position = wall.position + wall.normal * 0.15

# One foot against the generator and the player's whole weight: the rope comes out, snaps back in, and the player's hand goes with the rope for the next pull.
func throw_cord(delta: float) -> void:
	if flung > 0:
		flies_off(delta)
		return
	if is_instance_valid(cord[0]) and cord[0].get("valves"):
		turns_wheel(delta)
		return
	if not is_instance_valid(cord[0]) or cord[0].done and not cord[0].old or cord[0].shares[cord[1]] >= 1 and t < TUG.pulled:
		cancel()
		return
	var engine: Node3D = cord[0].rigs[cord[1]]
	engine.get_node("handle").hide()
	var hole: Vector3 = engine.to_global(cord[0].CORD)
	var there: Vector3 = me.camera.to_local(hole)
	there = Vector3(clampf(there.x, -0.3, 0.4), clampf(there.y, -0.5, 0.0), minf(there.z, -0.4)).limit_length(0.62)
	var back := Vector3(0.27, -0.19, -0.27)
	var hand := there
	if t < TUG.has:
		hand = Vector3(0.36, -0.7, -0.3).lerp(there, smoothstep(0, TUG.has * 0.85, t))
	elif t < TUG.pulled:
		hand = there.lerp(back, 1 - pow(1 - (t - TUG.has) / (TUG.pulled - TUG.has), 2.2))
	elif t < TUG.again:
		hand = back.lerp(there, smoothstep(TUG.pulled + 0.04, TUG.again, t))
	else:
		hand = there.lerp(Vector3(0.36, -0.8, -0.3), smoothstep(TUG.again, TUG.over, t))
	prop.position = hand
	prop.rotation = Vector3(0.2, 0.1, 0.1)
	prop.visible = t >= TUG.has * 0.8 and t < TUG.again + 0.04
	Arena.stretch_out(rope, hole, prop.global_position)
	me.grabbing[0].position = hand + Vector3(0.02, -0.01, 0.03)
	me.grabbing[0].rotation = Vector3(0.6, 0.15, 0.2)
	var brace: Node3D = me.grabbing[1] # the other one holds on to the engine
	brace.position = brace.position.lerp(there + Vector3(-0.3, 0.02, 0.06) if t < TUG.again else Vector3(-0.36, -0.8, -0.3), 1 - exp(-delta * 16))
	brace.rotation = Vector3(0.5, -0.4, -0.5)
	if once(TUG.has):
		arena.play("ripcord", null, randf_range(0.91, 1.07))
		me.body.speed += Vector3(0, -0.4, -0.5)
	if once(TUG.pulled - 0.05): # back, with your whole back
		me.body.speed += Vector3(0.3, 0.3, 1.7)
		me.torso.speed.y -= 2.2
		me.neck.speed += Vector3(0.7, -0.5, 0.3)
		me.shake = maxf(me.shake, 0.22)
		cord[0].pull(cord[1])
	if t >= TUG.again and Input.is_action_pressed("use") and cord[0].shares[cord[1]] < 1: # and again
		t = TUG.has - 0.02
		happened.clear()

# Both hands on the rim of a valve's wheel: the hands go round with the wheel, let go and take hold again, for as long as the player keeps F down (valves.gd).
func turns_wheel(delta: float) -> void:
	var valves: Node3D = cord[0].valves
	var wheel: Node3D = cord[0].rigs[cord[1]].get_node("wheel")
	prop.hide()
	if (cord[0].at_cord() != cord[1] or not Input.is_action_pressed("use")) and t < TUG.again:
		t = TUG.again
	elif t >= TUG.again - 0.02 and t < TUG.again: # the next turn
		t = TUG.has
		happened.clear()
	var u := clampf((t - TUG.has) / (TUG.again - TUG.has), 0, 1)
	var grip := lerpf(0.75, -0.75, smoothstep(0, 0.68, u)) if u < 0.7 else lerpf(-0.75, 0.75, smoothstep(0.7, 1, u))
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var hand: Node3D = me.grabbing[k]
		var a := grip + (0.0 if k == 0 else PI)
		var to: Vector3 = me.camera.to_local(wheel.get_parent().to_global(valves.WHEEL + Vector3(cos(a), sin(a), 0.1 + 0.15 * smoothstep(0.7, 0.85, u) * (1 - smoothstep(0.85, 1, u))) * valves.RIM))
		to = to.normalized() * clampf(to.length(), 0.42, 0.74)
		if t >= TUG.again or cord[0].at_cord() != cord[1]:
			to = Vector3(side * 0.36, -0.85, -0.3)
		hand.position = hand.position.lerp(to, 1 - exp(-delta * 20))
		hand.rotation = Vector3(0.7, side * 0.2, side * 0.35 + grip)
	for n in 2: # two notches a turn
		if once(TUG.has + 0.05 + n * valves.NOTCH):
			me.body.speed += Vector3(0.35 - n * 0.2, -0.5, -0.4)
			me.torso.speed.y -= 0.9
			me.neck.speed += Vector3(0.2, 0, 0.35)
			me.shake = maxf(me.shake, 0.12)
			cord[0].pull(cord[1])

# The generator has caught, and the whole current goes through the player's hand as well. The current doesn't hurt the player, but the player can't hold on.
func thrown_off(goal: Node3D, i: int) -> void:
	if how != "cord" or cord[0] != goal or cord[1] != i or flung > 0:
		return
	flung = 0.001
	var much: float = arena.hud.movement.value
	me.neck.speed += Vector3(3.4, randf_range(-1.5, 1.5), 1.6) * much
	me.body.speed += Vector3(-0.3, 0.7, 2.4)
	me.torso.speed.y -= 1.5
	me.shake = maxf(me.shake, 1.1)
	arena.shock.tingles = 1.1
	arena.play("cord_hand")

func flies_off(delta: float) -> void:
	if flung == 0.001:
		cord[0].rigs[cord[1]].get_node("handle").show()
		prop.hide()
	flung += delta
	var u := flung / FLUNG
	var out := 1 - pow(1 - minf(u * 2.6, 1), 3)
	var down := smoothstep(0.5, 1, u)
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var hand: Node3D = me.grabbing[k]
		var from := Vector3(0.29, -0.2, -0.24) if k == 0 else Vector3(-0.14, -0.14, -0.42)
		var to := Vector3(0.4, 0.13, -0.42) if k == 0 else Vector3(-0.42, 0.0, -0.44)
		var trembles := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.011 * (1 - down)
		hand.position = from.lerp(to, out).lerp(Vector3(side * 0.42, -0.85, -0.3), down) + trembles
		hand.rotation = Vector3(0.6 + 0.9 * out, side * 0.3, side * (0.2 - 0.9 * out)) + trembles * 9
	if u < 0.45 and randf() < 0.5 and arena.shock.is_on(): # the current doesn't want to let go of the player
		arena.shock.strand(cord[0].rigs[cord[1]].to_global(cord[0].CORD), me.grabbing[0].global_position, 6, 0.016, 0.05, 1.0, 0.06)
	if u >= 1:
		cancel()

# A bell, held up and rung three times.
func throw_judge(delta: float) -> void:
	var at: Array = Armory.along(MOVES.judge, minf(t, 0.86))
	if prop:
		prop.position = at[0]
		prop.rotation = at[1]
	one_handed(at, t > 1.0, delta, Vector3(0, 0.17, 0))
	for k in 3:
		if once(0.36 + k * 0.13):
			arena.play_for_all("judgement", me.camera.global_position, 0.93 + k * 0.034, k - 1)
			me.neck.speed += Vector3(0.2, 0, 0.3 * (k % 2 * 2 - 1))
	if once(ALL.judge.go):
		me.body.speed.y += 0.6
		let_go(Judge.new(), Vector3.ZERO)

# The right hand has the item, the left hand stays out of the way. off: where on the item the player holds the item.
func one_handed(at: Array, gone: bool, delta: float, off := Vector3(0, -0.02, 0.1)) -> void:
	var right: Node3D = me.grabbing[0]
	right.position = right.position.lerp(at[0] + Basis.from_euler(at[1]) * off if not gone else Vector3(0.02, -0.12, -0.62) if t < 0.98 else Vector3(0.36, -0.8, -0.3), 1 - exp(-delta * (36 if not gone else 13)))
	right.rotation = Vector3(0.5, 0.25, 0.4)
	var left: Node3D = me.grabbing[1]
	left.position = left.position.lerp(Vector3(-0.3, -0.75, -0.3) if t < 0.14 or t > 0.6 or off.y > 0 else at[0] + Vector3(-0.1, 0.02, 0.04), 1 - exp(-delta * 16))
	left.rotation = Vector3(0.4, -0.3, -0.7)

static func at_nose(turn: Vector3) -> Vector3:
	return Basis.from_euler(turn) * Vector3(-0.05, -0.03, -0.36)

static func model(id: String) -> Node3D:
	if id == "cord": # the wooden grip at the cord's end
		var grip := Node3D.new()
		grip.add_child(Arena.mesh_box(Vector3(0.2, 0.045, 0.045), Arena.matte(Color("8a4a1c"))))
		return grip
	return {drone = Quad, kamikaze = Dart, apache = Gunship, pit = Pit, judge = Judge, hook = Hook}[id].model() if id != "mech" else Mech.Look.toy()

# Every frame of one that a friend flies: only what turns.
static func turn(machine: Node3D, id: String, delta: float) -> void:
	match id:
		"drone": Quad.turn_rotors(machine, delta * 64)
		"kamikaze":
			Dart.turn_prop(machine, delta * 55)
			Dart.blink(machine, delta)
		"judge": Judge.show_pillar(machine, Time.get_ticks_msec() / 1000.0, 1.0)
		"apache":
			machine.get_node("rotor").rotation.y += delta * 27
			machine.get_node("tail").rotation.x += delta * 44

# Which one the stand has after this floor.
static func for_floor(floor_number: int, rng: RandomNumberGenerator) -> String:
	if floor_number in UNLOCKS:
		return UNLOCKS[floor_number]
	var open := UNLOCKS.keys().filter(func(n: int) -> bool: return n < floor_number)
	return UNLOCKS[open[maxi(rng.randi() % open.size(), rng.randi() % open.size())]] # rather the later items
