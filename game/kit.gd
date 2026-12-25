extends RefCounted
# What you carry on 3 and 4: not guns, but things you set off that then fight for you. This is the two pockets, and what your
# hands do for the second it takes. What flies has a script of its own.
# They get you out of trouble, they don't play the game for you: each is used up, and while you throw it nothing protects you.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Quad := preload("res://game/quad.gd")
const SLOTS := 2
# what: for the stand. price: there. go: when it leaves your hands, over: when you have your gun again, in seconds.
const ALL := {
	drone = {name = "GUN DRONE", what = "flies around you and shoots them", price = 1500, color = "7adfff", go = 0.86, over = 1.2},
}
# Where the thing itself is, as your eyes see it: [when, where, turned]
const MOVES := {
	drone = [[0.0, Vector3(0, -0.75, -0.36), Vector3(0.6, 0, 0)], [0.24, Vector3(0, -0.19, -0.47), Vector3(0.25, 0.1, 0)], [0.5, Vector3(0, -0.2, -0.46), Vector3(0.2, -0.05, 0)], [0.68, Vector3(0, -0.36, -0.43), Vector3(0.3, 0, 0)], [0.88, Vector3(0, 0.1, -0.52), Vector3(-0.15, 0, 0)]],
}

var me: CharacterBody3D
var arena: Node3D
var have: Array[String] = ["", ""]
var flying := {} # what of each kind is out there
var how := "" # what you're setting off, empty when your hands are free
var t := 0.0
var slot := 0
var prop: Node3D
var happened := {}

func _init(player: CharacterBody3D) -> void:
	me = player

# Room for one more?
func full() -> bool:
	return "" not in have

func add(id: String) -> void:
	have[have.find("") if "" in have else 0] = id

func is_out(id: String) -> bool:
	return is_instance_valid(flying.get(id)) and not flying[id].is_queued_for_deletion()

func keys() -> void:
	for i in SLOTS:
		if Input.is_action_just_pressed("kit%d" % (i + 1)) and have[i]:
			if me.hands_full() or is_out(have[i]):
				me.arena.play("deny")
			else:
				begin(i)

func begin(i: int) -> void:
	arena = me.arena
	slot = i
	how = have[i]
	t = 0.0
	happened.clear()
	me.reloading = 0
	me.held_for = 0
	me.draw = 0
	me.blow = 9.0
	prop = model(how)
	me.camera.add_child(prop)
	for side: int in [1, -1]:
		var h := Node3D.new()
		Armory.shape(h, "fist", side, Vector2(0.018, 0))
		h.position = Vector3(side * 0.3, -0.8, -0.3)
		me.camera.add_child(h)
		me.grabbing.append(h)
	arena.play("swing", null, 0.7, -2)

# Something got hold of you, or knocked you down. You still have it.
func cancel() -> void:
	if how == "":
		return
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
	if arena.over or me.fall.helpless():
		cancel()
		return
	t += delta
	call("throw_" + how, delta)
	if t >= ALL[how].over:
		cancel()

# It leaves your hands, where it is right now.
func let_go(node: Node3D, speed: Vector3) -> void:
	node.arena = arena
	node.velocity = me.velocity + speed
	node.transform = prop.global_transform.orthonormalized()
	arena.game.add_child(node)
	flying[how] = node
	have[slot] = ""
	prop.queue_free()
	prop = null

# Folded up in both hands. The arms snap out, the rotors start, and up it goes.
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
		arena.play("clack", null, 1.35, 2)
		me.wrist.speed.x += 0.8
		me.neck.speed += Vector3(0.3, 0.1, 0.1)
	if once(0.4):
		arena.play("spin", null, 1.7, -3)
	if once(0.66):
		me.body.speed.y -= 0.7
	if once(ALL.drone.go):
		me.body.speed.y += 1.0
		me.neck.speed.x += 0.9
		arena.play("swing", null, 1.2, 2)
		let_go(Quad.new(), Vector3.UP * 4.4 - me.basis.z * 1.3)

static func model(id: String) -> Node3D:
	return {drone = Quad}[id].model()

# Which one the stand has after this floor.
static func for_floor(_floor_number: int, _rng: RandomNumberGenerator) -> String:
	return "drone"
