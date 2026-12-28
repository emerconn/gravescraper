extends CharacterBody3D
# Movement, health, perks, and the guns you carry. What the trigger does is in shots.gd.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Armory := preload("res://game/armory.gd")
const Fire := preload("res://game/fire.gd")
const Grime := preload("res://game/grime.gd")
const Sfx := preload("res://game/sfx.gd")
const Limbs := preload("res://game/limbs.gd")
const Stab := preload("res://game/stab.gd")
const Kit := preload("res://game/kit.gd")
const Smith := preload("res://game/smith.gd")
const Fall := preload("res://game/fall.gd")
const Holds := preload("res://game/holds.gd")
const Onehand := preload("res://game/onehand.gd")
const Grabs := preload("res://game/grabs.gd")
const Ledge := preload("res://game/ledge.gd")
const Reach := preload("res://game/reach.gd")
const Sidestep := preload("res://game/sidestep.gd")
const Peer := preload("res://game/peer.gd")
const Edge := preload("res://game/edge.gd")
const Flight := preload("res://game/flight.gd")
const Last := preload("res://game/last.gd")
const Bulk := preload("res://game/bulk.gd")
const MEETS := Arena.SOLID | Arena.FENCE | Arena.ROOF | Kit.Mech.SUIT # what stops you
const Graft := preload("res://game/graft.gd")
const Shots := preload("res://game/shots.gd")
const SPEED := 5.0
const SPRINT := 1.5 # times as fast
const SPRINT_TIME := 4.5 # seconds until you're out of breath
const REST_TIME := 5.0 # seconds to get all the breath back
const REST_DELAY := 0.8
const WINDED := 0.35 # once the breath is gone, the player needs this much back before running again
const DODGE := {speed = 13.0, time = 0.4, lands = 0.27, cost = 0.28, safe = 0.38, again = 0.65} # nothing hits the player while the dodge is safe. lands: when the player's foot comes down
const BACK := 0.72 # as fast as forwards
const ASIDE := 0.85
const GRIP := 34.0 # how hard the player's boots can push, in m/s². Half as hard when the roof is wet
const AIR_ACCEL := 9.0
const TWIST := 0.8 # how far you turn on the spot before a foot has to follow
const JUMP := 7.1
const GRAVITY := 18.0
const SENSITIVITY := 0.0022
const BASE_HEALTH := 100
const EYES := 1.6
const GUN_POS := Vector3(0.2, -0.17, -0.42)
const HURT_DELAY := 0.35 # so a crowd can't kill you instantly
const SLOTS := 2
const CLICK := 0.2 # a click this early still counts
# The scythe: where the hands are, which way the handle points and which way the blade does, as seen by the camera.
# Each slash winds up, passes in front of the player and follows through. Slashes in a row go through the whole list.
const CARRY := [Vector3(0.44, -0.46, -0.66), Vector3(-0.2, 0.93, -0.3), Vector3(-0.9, -0.2, -0.4)]
const SLASHES := [
	[[Vector3(0.45, -0.12, -0.35), Vector3(0.85, 0.35, -0.4), Vector3(-0.4, 0, -0.9)], [Vector3(0.05, -0.22, -0.85), Vector3(0.05, 0.05, -1), Vector3(-1, 0, 0)], [Vector3(-0.45, -0.3, -0.4), Vector3(-0.9, -0.15, -0.4), Vector3(-0.4, 0, 0.9)]],
	[[Vector3(-0.45, -0.1, -0.35), Vector3(-0.85, 0.3, -0.4), Vector3(0.4, 0, -0.9)], [Vector3(0, -0.2, -0.85), Vector3(0, 0.1, -1), Vector3(1, -0.1, 0)], [Vector3(0.5, -0.25, -0.4), Vector3(0.9, -0.1, -0.4), Vector3(0.4, 0, 0.9)]],
	[[Vector3(0.15, 0.2, -0.3), Vector3(0.1, 0.85, 0.5), Vector3(0, 0.5, -0.85)], [Vector3(0.05, 0, -0.8), Vector3(0, 0.35, -0.95), Vector3(0, -0.95, -0.35)], [Vector3(-0.05, -0.4, -0.65), Vector3(-0.05, -0.55, -0.85), Vector3(0, -0.85, 0.55)]],
	[[Vector3(0.45, -0.5, -0.35), Vector3(0.7, -0.6, -0.4), Vector3(-0.3, 0.5, -0.8)], [Vector3(0.05, -0.1, -0.9), Vector3(0, 0.05, -1), Vector3(-0.75, 0.65, 0)], [Vector3(-0.35, 0.15, -0.4), Vector3(-0.7, 0.65, -0.3), Vector3(-0.1, 0.3, 0.95)]],
	[[Vector3(0.62, -0.3, -0.12), Vector3(0.9, 0.1, 0.1), Vector3(-0.1, 0.1, -1)], [Vector3(0.3, -0.12, -0.72), Vector3(0.25, 0.12, -1), Vector3(-1, 0.2, -0.2)], [Vector3(0.02, 0.1, -0.5), Vector3(-0.75, 0.55, -0.35), Vector3(-0.35, 0.1, 0.9)]],
]
const SLASH_TIMES := [0.07, 0.15, 0.24, 0.32, 0.6] # wound up, in front, followed through, let go, back to carrying
const CUT_TIME := 0.1 # when the blade is in front of you
const ONE_ARC := 4 # the slash with one hand: up from behind you, wide and clumsy
const COMBO := 1.4 # seconds before the slashes start over
const FOV := 80.0
const LAGS := {least = 0.16, most = 0.3, end = 0.1} # the share of a turn that your view is behind, with a pistol and with a minigun, and how far at most, in radians
const LEAN := Vector3(0.46, -0.09, -0.24) # how far the head goes sideways and down, and how much the head tilts
const TILT := 1.05 # and how much further the player tilts a bow with a chain between the arrows
const AIM_TIME := 0.24 # seconds to bring the sights up
const DRAW := 0.5 # seconds to bring a weapon up
const V_LONG := 0.3 # seconds V is down until the press is no tap any more
const MELEE := {damage = 60, reach = 2.5, delay = 0.62, lands = 0.13, cost = 0.12} # lands: seconds until the blow hits
# How a pistol hits, held in the right hand alone: where the pistol is and how the pistol is turned, at each moment of the blow.
const WHIP := [[0, Vector3.ZERO, Vector3.ZERO], [0.08, Vector3(0.1, 0.2, 0.1), Vector3(1.2, -0.35, -0.6)], [0.15, Vector3(-0.17, 0.05, -0.2), Vector3(-0.2, 0.55, 0.5)], [0.24, Vector3(-0.28, -0.06, -0.12), Vector3(-0.4, 0.85, 0.7)], [0.58, Vector3.ZERO, Vector3.ZERO]]
# Every longer gun hits with the butt: where the butt is as seen by the camera, where the barrel points, and which way the top of the gun faces.
const BUTT := [[0.09, Vector3(0.3, -0.34, -0.2), Vector3(-0.35, 0.8, -0.5), Vector3(0.1, 0.5, 0.85)], [0.15, Vector3(0.05, -0.07, -0.64), Vector3(-0.62, 0.12, 0.72), Vector3(-0.2, 0.95, -0.3)], [0.25, Vector3(-0.1, -0.02, -0.62), Vector3(-0.55, 0.1, 0.8), Vector3(-0.35, 0.9, -0.3)]]
const BLOW_TIME := 0.6
const WHIPS := {pistol = "right", revolver = "right", bow = "left"} # and the hand the gun stays in

const KEYS := {forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, jump = KEY_SPACE, reload = KEY_R, dodge = KEY_C, melee = KEY_V,
	sprint = KEY_SHIFT, use = KEY_F, lean_left = KEY_Q, lean_right = KEY_E, slot1 = KEY_1, slot2 = KEY_2, kit1 = KEY_3, kit2 = KEY_4, gadget = KEY_G}

var arena: Node3D
var max_health := BASE_HEALTH
var health := BASE_HEALTH
var perks: Array[String] = []
var guns: Array[Dictionary] = [Guns.make("pistol")]
var slot := 0
var click := 0.0
var held_for := 0.0 # seconds the trigger has been down
var v_down := -1.0 # and V, or below 0 if this press of V has done what V does
var v_waits := false # whether the blow comes once the player lets go of V
var heat := 0.0
var draw := 0.0 # how far a bow is drawn, 0-1
var loosed := 0.0 # and how far the bow was drawn when the player let go
var flat := 0.0 # how far a bow with a chain between the arrows is turned flat, 0-1
var caught: Array = [] # zombies in the gravity gun's grip
var cooldown := 0.0
var reloading := 0.0
var reload_time := 1.0
var recoil := [0.0, 0.0] # right hand, left hand
var posed := {} # events of this reload that have happened
var spun := 0.0 # how far a minigun's barrels or a revolver's drum have turned
var spinning := 0.0
var hands: Array[Node3D] = [] # one gun, or two for a pair
var lens: MeshInstance3D # the glass of the gun's sight, if the gun has any
var hand := 0 # which one fires
var swing := 0.0
var blow := 9.0 # seconds since you last hit with your gun
var dodging := 0.0 # seconds left of a dodge
var dodge_way := Vector3.ZERO
var dodged := 9.0 # seconds since the last one began
var slip := 0.0 # seconds in which only your head is out of the way of a blow (sidestep.gd)
var jarred: Array[int] = [] # who your shoulder has hit in this one
var peer := Peer.new(self) # your eyes, where the rest of you isn't
var slash := 9.0 # seconds since the scythe's last slash
var combo := -1
var slash_from := Transform3D() # how the scythe was held when the slash began
var blade_was := Vector3.ZERO
var swing_grip := 0.0 # the left hand slides up the handle in a slash
var leech: Node3D # what sits on your face
var bare := 99.0 # seconds since one did
var grip := 0.0 # how close the player is to ripping the parasite off, 0-1
var slid := [0.0, 0.0] # how far each hand has slipped off the parasite, 0-1
var grabbing: Array[Node3D] = [] # the player's hands, on the parasite
var stowed := 0.0 # 1 with your gun out of the way
var safe := 0.0
var bob := 0.0
var shake := 0.0 # 0-2, from explosions
var in_air := 0.0
var sprinting := false
var stamina := 1.0
var winded := false
var next_breath := 0.0
var rested := 0.0 # seconds since you last ran
var dash := 0.0 # 0 gun ready, 1 swinging along as you run
var god := false # console cheats
var endless := false
var camera := Camera3D.new()
var head := Node3D.new() # sways and dips; the camera on the head only turns where the player points the camera
var neck := Spring.new(170, 17) # tilt of the head
var body := Spring.new(210, 19) # and where the head is
var wrist := Spring.new(0, 0) # which way the weapon points, behind where the player looks. draw_gun sets how strong the spring is
var arms := Spring.new(0, 0) # and where the weapon is
var kick := Spring.new(330, 21) # recoil, turning
var shove := Spring.new(300, 24) # and pushing back
var torso := Spring.new(30, 9) # your shoulders, which follow your eyes
var heft := 0.0 # of what you're holding: 0.2 for a pistol, 1 for the minigun
var gait := Vector3.ONE # this step: how far the player sways, how high the player rises over the hip and how long the step is
var feet := 0.0 # which way the feet point
var climb := 0.0 # how fast you're going up, or down
var swayed := Vector3.ZERO # how far all of that moves your head
var lame := 0.0 # 0-1: badly hurt, you drag your left leg and sway
var strain := 0.0 # 0-1: how hard you're breathing
var heave := 0.0 # and what that does to your shoulders: 1 full of air, -1 empty
var close := 0.0 # 0-1: a wall in front of you pushes the gun back
var pace := 0.0 # 0 standing, 1 running; drops slowly in the air
var turned := Vector2.ZERO # how far the mouse moved since the last step
var velocity_was := Vector3.ZERO
var carry := Spring.new(95, 8.5) # the weight of the player's head and shoulders: the view comes after the mouse, goes past the mouse and settles
var drift := Vector3.ZERO # where the gun points from the hip, away from where the player looks: the gun is always a little late, and never still
var drift_was := Vector3.ZERO
var shown := [] # where you, your head and your gun were and are, for the frames in between: [position, head, tilt, gun]
var shown_was := []
var drawn := 0.0 # seconds since this weapon came out
var breath := 0.0
var lean := 0.0 # -1 left, 1 right
var aim := 0.0 # 0 from the hip, 1 looking down the sights
var gun := Node3D.new()
var limbs: Limbs
var flash := OmniLight3D.new()
var sheen := OmniLight3D.new() # this light only ever falls on enemies, and on what the player holds: however dark the floor is, the player sees the enemies coming, and the floor stays black
var glimmer := OmniLight3D.new() # on a dark floor you still see what you're about to walk into, a few steps around you
var flash_mesh := Node3D.new() # where the barrel ends, and the light of a shot
var fire := Fire.new() # and what comes out of the barrel
var grime: Grime # and what the gun has been through
var arc := Fire.new() # what a blade leaves in the air
var flash_time := 0.0
var fall := Fall.new(self) # thrown off your feet
var dragged := Vector3.ZERO # by the enemy that has the player's legs (holds.gd), and how fast
var holds := Holds.new(self) # who has hold of you
var one := Onehand.new(self) # your gun, while the other hand is busy
var grabs := Grabs.new(self) # what F takes hold of
var reach := Reach.new(self) # your arm, in the mystery box
var edge := Edge.new(self) # going over the edge, and hanging there
var flight := Flight.new(self) # thrown through the air, by a friend or by your own gun
var drawer := {} # standard attachments the player has paid for that are on no gun now: how many of each
var extras := Guns.Extras.new(self) # standard attachments on the gun in the player's hands
var hook := Kit.Hook.new(self) # out of a fall and back up (hook.gd)
var last := Last.new(self) # how you die: dragged, over the edge, falling
var bulk := Bulk.new(self) # nobody walks through anybody
var down := false # with no health left, on your back
var deaf := false # in the menu, while the game goes on for the others
var stab := Stab.new(self) # what sat on your face, at the end of your arm
var kit := Kit.new(self) # what you have on 3 and 4
var suit: Kit.Mech # the iron coffin you're in, or null
var girth := 0.0 # how much of the iron coffin is around the player, which enemies can't get through
var smith := Smith.new(self) # what's fitted to your guns
var shots := Shots.new(self) # what the trigger does, and where a shot goes
var ledge := Ledge.new(self) # leaning out over the edge
var axe: RefCounted # that the player pulled out of an enemy (axe.gd), in the hand or in the belt
var graft := Graft.new(self) # a dead enemy's arm, on the player's arm

# A weight on a spring: the weight lags, overshoots a little and settles.
class Spring:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var stiff: float
	var damp: float
	func _init(s: float, d: float) -> void:
		stiff = s
		damp = d
	# firm: how much harder you hold on than usual.
	func step(to: Vector3, delta: float, firm := 1.0) -> Vector3:
		for i in 2: # small steps, or the spring blows up on a slow computer
			speed += ((to - at) * stiff * firm - speed * damp * sqrt(firm)) * delta / 2
			at += speed * delta / 2
		return at

func _init() -> void:
	bind_all()

func bind_all() -> void:
	for a in KEYS:
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[a]
		bind(a, e)
	for a: Array in [["shoot", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["swap", MOUSE_BUTTON_WHEEL_UP], ["swap", MOUSE_BUTTON_WHEEL_DOWN], ["gadget", MOUSE_BUTTON_MIDDLE]]:
		var e := InputEventMouseButton.new()
		e.button_index = a[1]
		bind(a[0], e)

# While the player is in the menu or the console, and the game goes on, none of the player's keys do anything in the game.
func listen(on: bool) -> void:
	if on != deaf:
		return
	deaf = not on
	draw = 0 # or the arrow would fly off as soon as the player is back
	if on:
		bind_all()
		return
	for a: String in KEYS.keys() + ["shoot", "aim", "swap"]:
		Input.action_release(a)
		InputMap.action_erase_events(a)

func bind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event): # already there after a restart
		InputMap.action_add_event(action, event)

func _ready() -> void:
	process_priority = -1 # before what's drawn on the screen, which follows the sights
	collision_layer = Arena.PLAYER
	collision_mask = MEETS
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.4
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)
	head.position.y = EYES
	add_child(head)
	camera.fov = FOV
	camera.near = 0.03
	camera.cull_mask &= ~(1 << Kit.Mech.SEEN_BY_OTHERS)
	head.add_child(camera)
	gun.position = GUN_POS
	gun.scale = Vector3.ONE * 0.65
	flash.omni_range = 7
	flash.add_to_group("bare") # throws no shadows (arena.gd)
	flash_mesh.add_child(flash)
	glimmer.omni_range = 5.5
	glimmer.omni_attenuation = 0.35
	glimmer.light_color = Color("8fb0e0")
	glimmer.light_specular = 0
	glimmer.position.y = 0.25
	glimmer.add_to_group("bare")
	camera.add_child(glimmer)
	sheen.omni_range = 11
	sheen.omni_attenuation = 0.2
	sheen.light_color = Color("cfdcff")
	sheen.light_specular = 0
	sheen.light_cull_mask = Arena.SEEN
	sheen.position = Vector3(0, 0.6, 0.3)
	camera.add_child(sheen)
	gun.add_child(flash_mesh)
	gun.add_child(fire)
	grime = Grime.new(self)
	camera.add_child(gun)
	camera.add_child(arc)
	limbs = Limbs.new(self)
	add_child(limbs)
	draw_gun()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and arena.playing and not arena.over and holds.can_you(Holds.LOOK):
		var turn: Vector2 = event.screen_relative * SENSITIVITY * arena.hud.sensitivity.value * zoom() # slower the further you zoom
		turn = smith.ties(turn)
		turned += turn
		edge.nudged += turn.length()
		rotate_y(-turn.x)
		reach.turns()
		camera.rotation.x = clampf(camera.rotation.x - turn.y, -1.5, 1.5)
		var left := Vector3(turn.y, turn.x, turn.x * 0.25) * lerpf(LAGS.least, LAGS.most, heft) * (1 - aim * 0.5) * float(suit == null) # the iron coffin has a lag of the coffin's own
		for i in 3: # never far behind
			carry.at[i] += left[i] * clampf(1 - carry.at[i] * signf(left[i]) / LAGS.end, 0, 1)

func _physics_process(delta: float) -> void:
	holds.step()
	if suit: # the iron coffin moves the player
		suit.drive(delta)
		graft.hides()
		return
	safe = maxf(safe - delta, 0.8 if holds.has("face") or holds.has("knife") else -1.0) # and a moment after the parasite is off
	flash_time -= delta
	edge.watch(delta)
	fall.step(delta)
	reach.step(delta)
	flight.step(delta)
	last.step(delta)
	var move := Vector2.ZERO
	var speed: float = SPEED * weapon().stats.get("run", 1.0) * (1.2 if "feet" in perks else 1.0)
	if fall.helpless():
		if fall.armed() and not arena.over:
			if hands_full(): # something out of your pocket
				struggle(delta)
			else:
				shots.update_gun(delta)
	elif not arena.over:
		move = Input.get_vector("left", "right", "forward", "back") * Vector2(ASIDE, 1)
		sprint(delta, move)
		if sprinting:
			speed *= SPRINT
			move.x *= 0.45
		elif move.y > 0:
			move.y *= BACK
		dodged += delta
		bare = 0.0 if leech else bare + delta
		speed *= holds.pace()
		if not hands_full():
			if Input.is_action_just_pressed("dodge") and holds.can_you(Holds.DODGE):
				dodge(move)
			v(delta)
			kit.keys()
		else:
			v_down = -1.0
		if Input.is_action_just_pressed("jump") and is_on_floor():
			holds.drop("throat") # you don't jump with 70 kilos on your arm
		if Input.is_action_pressed("jump") and is_on_floor() and holds.can_you(Holds.JUMP) and not edge.vault():
			velocity.y = JUMP
			edge.jumped = true
			stamina -= 0.06 * float(sprinting)
			body.speed.y -= 0.9 # knees bend first
			arms.speed.y -= 1.1
			wrist.speed.x -= 1.6
		if hands_full():
			struggle(delta)
		else:
			shots.update_gun(delta)
		smith.step(delta)
		if held_for > 0:
			speed *= weapon().stats.get("walk", 1.0)
		speed *= (1 - aim * 0.4) * (0.85 if climb > 0.5 else 1.0)
		if move and Engine.get_physics_frames() % 4 == 0:
			edge.sways(basis * Vector3(move.x, 0, move.y))
	var flies := velocity
	var flat := walk(basis * Vector3(move.x, 0, move.y) * speed, delta)
	if dodging > 0:
		flat = lunge(delta)
	if fall.helpless():
		flat = fall.push()
	flat = arena.lean.takes(flat, delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if smith.haul and not fall.helpless() and not arena.over: # on the end of a rope
		velocity = smith.haul
	if dragged and not arena.over:
		velocity = dragged
	if flight.how:
		velocity = flight.moves(flies, basis * Vector3(move.x, 0, move.y), delta)
	else:
		if arena.coop:
			velocity = arena.coop.elbow(velocity)
		if not edge.how and not smith.haul and not dragged and not fall.helpless() and not down and not arena.over:
			velocity = bulk.on_foot(velocity, move != Vector2.ZERO, delta)
	var falling := velocity.y
	if edge.how:
		edge.step(delta)
	else:
		move_and_slide()
		flight.after(delta)
		edge.left_at = velocity
	climb = lerpf(climb, get_real_velocity().y if is_on_floor() and in_air == 0 else 0.0, 1 - exp(-delta * 12))
	if is_on_floor() and in_air > 0.1: # landed: the player's knees give, and the landing costs the player speed
		var hard := clampf(-falling / 9.0, 0.2, 1.6)
		body.speed.y -= 3.2 * hard
		neck.speed += Vector3(-1.3, 0, randf_range(-0.5, 0.5)) * hard
		arms.speed.y -= 2.2 * hard
		wrist.speed += Vector3(-2.8, randf_range(-0.8, 0.8), randf_range(-1.2, 1.2)) * hard
		velocity *= 1 - 0.35 * minf(hard, 1)
	jolt()
	wade()
	one.step(delta)
	if axe:
		axe.step(delta)
	graft.step(delta)
	take_aim(delta)
	lean_out(delta)
	ledge.step(delta)
	peer.step(delta)
	move_head(delta, flat.length() / SPEED * (0.5 if dodging > 0 else 1.0)) # one long stride
	reach.pose()
	move_weapon(delta)
	move_grip(delta)
	fall.pose(delta)
	arena.lean.pose(delta)
	last.pose()
	edge.pose()
	flight.pose(delta)
	shown_was = shown
	shown = [position, head.position, head.rotation - carry.at * arena.hud.movement.value, gun.transform]
	limbs.step(delta)
	flash_mesh.position.z = weapon().stats.muzzle + hands[hand].position.z
	flash_mesh.visible = flash_time > 0
	fire.position = flash_mesh.position
	shake = move_toward(shake, 0, delta * 3.5)
	var much: float = shake * shake * 0.07 * arena.hud.movement.value
	camera.h_offset = randf_range(-1, 1) * much
	camera.v_offset = randf_range(-1, 1) * much

# The player moves 60 times a second, but screens are faster. In between, the player sees through eyes that are on the way from one step to the next.
func _process(delta: float) -> void:
	if not shown_was:
		return
	carry.step(Vector3.ZERO, minf(delta, 0.05)) # with every frame, like the mouse
	var t := Engine.get_physics_interpolation_fraction()
	var behind: Vector3 = (shown_was[0] - position) * (1 - t)
	if behind.length() > 1: # you've been put somewhere else
		behind = Vector3.ZERO
	flight.show(delta)
	head.position = basis.inverse() * behind + shown_was[1].lerp(shown[1], t)
	head.rotation = shown_was[2].lerp(shown[2], t) + carry.at * arena.hud.movement.value
	glimmer.visible = arena.gloom > 0.02
	glimmer.light_energy = 0.5 * arena.gloom
	sheen.light_energy = 0.6 * (1 - arena.gloom)
	if edge.how:
		edge.show(t, delta)
	elif edge.helping:
		edge.helping.show(delta)
	elif edge.levels > 0:
		edge.looks_up(delta)
	if axe:
		axe.draw_at()
	if suit:
		suit.show_at(position + behind, t)
		return
	gun.transform = shown_was[3].interpolate_with(shown[3], t)
	grime.step(delta)
	extras.show()
	holds.show_at(position + behind, delta)
	reach.shown_at(position + behind, t)
	graft.flow(delta)
	limbs.show_at(position + behind, t)
	reach.show_held()
	if lens:
		var way := camera.global_basis.inverse() * aim_way()
		var look := Guns.Lens.look(optic(), aim > 0.02 or optic() != "acog")
		look.set_shader_parameter("aim", Vector2(way.x, way.y) / -way.z if aim > 0.02 else Vector2.ONE * 9)
		lens.material_override = look

# The player ran into a friend. The friend goes down, and the player is thrown back a little. out: away from the friend.
func bump(out: Vector3) -> void:
	var by := basis.inverse() * out
	dodging = 0
	shake = maxf(shake, 0.6)
	body.speed += by * 2.4 + Vector3.DOWN * 0.8
	neck.speed += Vector3(-by.z * 1.6, 0, by.x * 1.4)
	arms.speed += by * 1.8 + Vector3.UP * 0.6
	wrist.speed += Vector3(2.0, by.x * 2, by.x * 2)
	arena.play("air_out")

# The player needs a moment to get going, and a step to stop. Longer with a heavy gun in the hands.
func walk(want: Vector3, delta: float) -> Vector3:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if not is_on_floor():
		return flat.move_toward(want, AIR_ACCEL * delta)
	var boots: float = maxf(arena.lean.boots(), 0.12 * float(want != Vector3.ZERO)) # sliding down a floor that leans you can still steer a little
	var slippery: float = maxf(maxf(arena.city.now.rain, arena.city.now.snow) * (1 - arena.dry), 1.6 * float(smith.on_ice(position)))
	return flat.move_toward(want, minf(flat.distance_to(want) * lerpf(6, 2.3, heft) * (0.6 if sprinting else 1.0) + 3, GRIP * (1 - slippery * 0.5)) * boots * delta)

# What speeds you up or stops you leaves your head and your gun behind for a moment.
func jolt() -> void:
	var by := (basis.inverse() * (velocity - velocity_was) * Vector3(1, 0, 1)).limit_length(2)
	velocity_was = velocity
	body.speed -= by * 0.3
	neck.speed += Vector3(-by.z * 0.13, 0, by.x * 0.06)
	arms.speed -= by * lerpf(0.32, 0.22, heft)
	wrist.speed += Vector3(-by.z * 0.5, by.x * 0.3, -by.x * 0.6)

# A foot comes down. The right one lands harder than the left, and no two steps are the same.
func plant() -> void:
	var side := 1 if int(bob / PI) % 2 else -1 # the foot you now stand on: 1 is right
	var hard := randf_range(0.75, 1.25) * (1.2 if side > 0 else 0.8)
	# You stand long on the good leg, and hurry off the bad one.
	gait = Vector3(randf_range(0.75, 1.25), randf_range(0.75, 1.25) + lame * 0.6 * maxf(side, 0), randf_range(0.93, 1.07) * (1 + lame * 0.38 * side))
	if side < 0 and lame > 0:
		hard += lame * 0.9
		body.speed.x -= lame * 0.45 * minf(pace, 1)
		neck.speed.z += lame * 0.4 * minf(pace, 1)
		if randf() < 0.14 * lame and pace > 0.5 and aim == 0: # the leg gives way
			body.speed += Vector3(-0.4, -1.5, 0)
			neck.speed += Vector3(-0.8, 0, 0.6)
			arms.speed += Vector3(-0.4, -1.3, 0)
			wrist.speed += Vector3(-2.2, 0.8, 1.5)
			velocity *= 0.55
			arena.play("stumble", null, 0.95, 1)
	var much := maxf(pace, 0.3) * hard * (1.8 if climb < -0.5 else 1.4 if climb > 0.5 else 1.0) # down the stairs you drop onto each one
	if in_air > 0.25:
		arena.play("land", null, 0.94, linear_to_db(hard))
	elif pace <= 0.3:
		arena.play("scuff", null, 0.92)
	else:
		# The sole is always there. Speed brings in the weight of the heel
		# and then the load on the belt, even while slowing down.
		var fast := clampf(0.64 * smoothstep(0.83, SPRINT, pace) + 0.36 * dash, 0, 1)
		var pitch := (0.97 if side > 0 else 1.03) + fast * 0.09
		arena.play("step", null, pitch, linear_to_db(hard) - 1.7 * fast)
		var heel := lerpf(0.27, 1.0, fast)
		arena.play("run", null, pitch, linear_to_db(hard * heel))
		arena.play("gear", null, pitch, linear_to_db(heel) + 3 * heft)
	body.speed.y -= (0.4 + 0.35 * dash) * much
	neck.speed += Vector3(-0.12 - 0.2 * dash, 0, side * (0.08 + 0.25 * dash)) * much
	arms.speed.y -= (0.45 + 0.2 * dash) * much / maxf(pace, 1)
	wrist.speed += Vector3(-0.7, side * -0.3, side * -0.45) * much

# A few quick steps the way you're going, or backwards. Zombies in the way are shoved aside.
func dodge(move: Vector2) -> void:
	if dodged < DODGE.again or not is_on_floor() or winded or stamina < 0.05:
		return
	holds.drop("throat") # and the player steps out of the way of the enemy held by the throat
	holds.drop("box")
	holds.drop("sleeve")
	if move == Vector2.ZERO:
		move = Vector2(0, 1)
	move = move.normalized()
	var late := Sidestep.coming(self) # before anything here gets in the enemies' way
	move = Sidestep.step_aside(self, late, move)
	jarred.clear()
	dodge_way = basis * Vector3(move.x, 0, move.y)
	dodging = DODGE.time
	dodged = 0
	stamina -= DODGE.cost * (0.7 if "feet" in perks else 1.0)
	rested = 0
	safe = maxf(safe, DODGE.safe)
	# The player shoves off with the other foot. The rest of the body is still where the body was, and the gun even more so.
	body.speed += Vector3(-move.x * 0.35, -1.6, -move.y * 0.3)
	neck.speed += Vector3(move.y * 1.0, 0, -move.x * 1.6)
	arms.speed += Vector3(-move.x * 1.3, -0.9, -move.y * 0.7)
	wrist.speed += Vector3(-1.4, move.x * 2.4, move.x * 2.6)
	arena.play("push_off")
	scuff(-dodge_way, 12)
	for e in arena.near(position + dodge_way * 1.2, 1.6):
		if e not in late:
			e.stagger(dodge_way + (e.position - position).normalized() * 0.6, 6)
	Sidestep.past(self, late, dodge_way)

# Low and leaning into the dodge, with the gun held in, until the leading foot slams down and takes all of the player's weight.
# You're slower with something heavy, and you slide on for a bit.
func lunge(delta: float) -> Vector3:
	var before := 1 - dodging / DODGE.time
	dodging -= delta
	var t := clampf(1 - dodging / DODGE.time, 0, 1)
	var way := basis.inverse() * dodge_way
	if "dance" in perks and t < 0.85:
		for e in arena.near(position + dodge_way * 0.6, 1.3):
			if e.rising <= 0 and not e.thrown and not e.boss and not e.upset is Sidestep.Headlong:
				e.hurt(30)
				e.launch(dodge_way + basis.x * randf_range(-0.4, 0.4), 10)
				arena.play("collision", e.position, 1.1)
				shake = maxf(shake, 0.6)
	for e in arena.near(position + Vector3.UP * 1.2, 1.4): # the player's shoulder in the knees of an enemy up on the parapet
		if e.upset is Arena.Enemy.Brink and e.get_instance_id() not in jarred and e.upset.mood != "lands":
			jarred.append(e.get_instance_id())
			e.stagger(dodge_way, 8)
	Sidestep.shoulder(self)
	var lands: float = DODGE.lands / DODGE.time
	if t < lands:
		body.speed += Vector3(way.x * 9, -30, way.z * 7) * delta
		neck.speed += Vector3(way.z * 7, 0, -way.x * 13) * delta
		arms.speed += Vector3(way.x * -4, -4, 14) * delta
		wrist.speed += Vector3(6, way.x * 10, way.x * 34) * delta
	elif before < lands:
		var hard := lerpf(1.0, 1.35, heft)
		body.speed += Vector3(way.x * 0.5, -1.9 * hard, way.z * 0.5)
		neck.speed += Vector3(-1.5 + way.z * 0.6, 0, way.x * 2.4)
		arms.speed += Vector3(way.x * 1.2, -1.7, way.z * 0.7)
		wrist.speed += Vector3(-2.6, -way.x * 2.6, -way.x * 3.6)
		shake = maxf(shake, 0.4)
		arena.play("brake", null, 1.0 - heft * 0.1)
		scuff(dodge_way, 16)
	elif dodging <= 0: # the other foot catches up
		body.speed.y -= 0.8
		arms.speed.y -= 0.7
		arena.play("step", null, 0.9, 0)
	slip -= delta
	if slip > 0 and Sidestep.under: # the enemy is right above the player
		return dodge_way * SPEED * 0.35
	if slip > 0: # your feet are still coming
		return dodge_way * SPEED * 0.7
	return dodge_way * lerpf(DODGE.speed, SPEED * 0.8, smoothstep(0.3, 1, t)) * lerpf(1.04, 0.86, heft)

# Dust and grit from under your boots.
func scuff(way: Vector3, many: int) -> void:
	if not is_on_floor():
		return
	var grit = arena.burst(position + Vector3.UP * 0.06 + way * 0.25, Color("6a645a"), many, 0.05)
	grit.shine = 0
	grit.direction = way + Vector3.UP * 0.5
	grit.spread = 35
	grit.slowest = 1.0
	grit.fastest = 3.5
	grit.smallest = 0.3
	grit.life = 0.5
	grit.shrinks = true

# While the player holds the key, goes forwards and has breath left. Shooting, aiming and reloading take both hands, so all three end the sprint.
func sprint(delta: float, move: Vector2) -> void:
	var wants := Input.is_action_pressed("sprint") and move.y < -0.4 and not winded and holds.pace() == 1 and swing <= 0 and dodging <= 0 and ledge.over <= 0 \
		and not Input.is_action_pressed("shoot") and not Input.is_action_pressed("aim") and not Input.is_action_just_pressed("reload")
	if wants and reloading > 0 and heat < 1 and Input.is_action_just_pressed("sprint"): # run now, reload later
		reloading = 0
	var was := sprinting
	sprinting = wants and reloading <= 0
	if sprinting and not was: # push off
		body.speed += Vector3(0, -0.5, -0.5)
		neck.speed.x -= 0.5
		arms.speed += Vector3(-0.3, -0.7, 0.4)
	rested = 0.0 if sprinting else rested + delta
	if sprinting:
		stamina -= delta / SPRINT_TIME / (1.5 if "feet" in perks else 1.0)
	elif rested > REST_DELAY:
		stamina += delta / REST_TIME * (1.5 if velocity.length() < 1 else 1.0)
	stamina = 1.0 if god else clampf(stamina, 0, 1)
	winded = stamina <= 0 or winded and stamina < WINDED
	next_breath -= delta
	if next_breath <= 0 and (winded or stamina < 0.58):
		strain = 1.0 if winded else 1.0 - stamina / 0.58
		arena.play("pant", null, lerpf(0.86, 1.07, strain), lerpf(-12, 2, strain))
		next_breath = lerpf(1.36, 0.83, strain)
	elif next_breath < -0.3:
		strain = move_toward(strain, 0, delta)
	var t := 1 - next_breath / lerpf(1.36, 0.83, strain) # out first, as the player hears the breath, and then in
	heave = lerpf(heave, strain * (1 - 2 * smoothstep(0, 0.4, t) if t < 0.4 else 2 * smoothstep(0.45, 1, t) - 1), 1 - exp(-delta * 18))
	dash = move_toward(dash, float(sprinting), delta / (0.26 if sprinting else 0.17))

# Nobody holds a gun still. Your aim wanders with your breath, and more when you walk, you're hurt or out of breath.
func unsteady() -> Vector3:
	var much := aim * (0.55 + pace * 0.9 + (1 - float(health) / max_health) * 0.8 + (1 - stamina) * 1.1) * lerpf(1, zoom(), 0.4)
	return wander() * much

func wander() -> Vector3:
	return Vector3(sin(breath * 0.83) * 0.0062 + sin(breath * 2.1 + 1) * 0.0024, sin(breath * 0.47 + 2) * 0.0072 + sin(breath * 1.7) * 0.0022, sin(breath * 0.6) * 0.006)

# Where a shot goes: where the barrel points at that moment. Down the sights you see that in the glass, and from the hip the
# crosshair goes along with the barrel.
func aim_way() -> Vector3:
	if suit:
		return suit.aim_way(Engine.get_physics_interpolation_fraction() if not Engine.is_in_physics_frame() else 1.0)
	var off := drift if Engine.is_in_physics_frame() else drift_was.lerp(drift, Engine.get_physics_interpolation_fraction())
	var ahead := -(camera.global_basis * Basis.from_euler(off)).z
	return ahead.lerp(-gun.global_basis.z.normalized(), smoothstep(0, 1, aim)).normalized() if optic() else ahead

# The same place on the screen, from -1 to 1 across the height.
func aim_spot() -> Vector2:
	var way := camera.global_basis.inverse() * aim_way()
	return Vector2(way.x, -way.y) / -way.z / tan(deg_to_rad(camera.fov) / 2)

# Which sight you're looking through, or "" for a weapon without one.
func optic() -> String:
	return hands[0].get_meta("optic", "") if hands else ""

# How much smaller the view is than from the hip.
func zoom() -> float:
	return tan(deg_to_rad(camera.fov) / 2) / tan(deg_to_rad(FOV) / 2)

func take_aim(delta: float) -> void:
	var mode: String = weapon().stats.get("mode", "")
	var wants: bool = Input.is_action_pressed("aim") and not arena.over and reloading <= 0 and drawn > DRAW * 0.7 and swing < 0.3 and mode != "swing" and not hands_full() and not weapon().has("away") and fall.armed() \
		and (not one.alone() or one.about().has("sights") and not holds.has("throat") and not reach.clings())
	aim = move_toward(aim, float(wants), delta / AIM_TIME)
	var to: float = Guns.SIGHTS[optic()].fov if optic() else 66.0 # a pair of pistols only pulls in close
	camera.fov = lerpf(FOV + smoothstep(0, 1, dash) * 8 * arena.hud.movement.value + ledge.wider(), to, smoothstep(0, 1, aim))

# Around a corner, but never into a wall.
func lean_out(delta: float) -> void:
	var to := 0.0 if arena.over or sprinting or fall.helpless() or edge.how else Input.get_axis("lean_left", "lean_right")
	if to:
		var from := global_position + Vector3.UP * EYES
		var hit: Dictionary = arena.ray(from, from + basis.x * signf(to) * (LEAN.x + 0.25), Arena.WORLD)
		if hit:
			to *= clampf((from.distance_to(hit.position) - 0.25) / LEAN.x, 0, 1)
	lean = lerpf(lean, to, 1 - exp(-delta * 11))

# Steps, leaning, landing and breathing. The view moves less than the gun does, and hardly turns, or you'd get seasick.
func move_head(delta: float, run: float) -> void:
	pace = lerpf(pace, run if is_on_floor() else 0.25, 1 - exp(-delta * (9 if is_on_floor() else 5)))
	breath += delta * (1.4 + (1 - float(health) / max_health) * 2.2 + pace + (1 - stamina) * 3.5)
	if is_on_floor():
		var before := int(bob / PI)
		var stride := run * SPEED * lerpf(1.75, 1.35, dash) * delta / gait.z # longer when you run
		if run > 0.3:
			feet = rotation.y
		elif fmod(bob, PI) > 0.02: # you never stop with a foot in the air
			stride = clampf(ceilf(bob / PI) * PI + 0.01 - bob, 0, maxf(stride, 8 * delta))
		elif absf(angle_difference(feet, rotation.y)) > TWIST: # and the feet follow when the player turns
			body.speed.x -= signf(angle_difference(feet, rotation.y)) * 0.25
			feet = rotation.y
			stride = 0.05
		bob += stride
		if int(bob / PI) != before or in_air > 0.25:
			plant()
		in_air = 0
	else:
		bob += delta * 2.2 # legs keep moving a little
		in_air += delta
	var here := basis.inverse() * velocity
	var spin := turned / delta # radians a second
	# How you come up over the foot you stand on, and sink onto the next. On stairs all the climbing is in the push.
	var over := absf(sin(bob))
	var t := fmod(bob, PI) / PI
	var push := climb * (smoothstep(0, 1, t) - t) * PI / 9
	lame = move_toward(lame, maxf(clampf((0.45 - float(health) / max_health) / 0.3, 0, 1), fall.weak), delta)
	neck.step(Vector3(clampf(here.z * -0.0016, -0.012, 0.012), 0, clampf(-here.x * 0.004 - spin.x * 0.0035, -0.045, 0.045) + sin(breath * 0.31) * 0.022 * lame), delta)
	body.step(Vector3(sin(breath * 0.31 + 0.8) * -0.045, -0.02, 0) * lame + Vector3(clampf(spin.x * 0.006, -0.05, 0.05), 0, 0), delta) # you lean out of a turn
	var bent := smoothstep(0.3, 1.4, -camera.rotation.x) # to look down, you bend over
	swayed = body.at + Vector3(0, push + heave * 0.014, 0) + Vector3(sin(bob) * -0.028 * gait.x, over * 0.04 * gait.y - 0.024, sin(bob * 2) * 0.012) * pace + Vector3(0, sin(breath) * 0.004 * (1 + (1 - stamina) * 2.5), 0) \
		+ Vector3(sin(bob) * -0.016, -0.08 + (over - 0.6) * 0.035, -0.09) * dash # bent forwards
	var much: float = arena.hud.movement.value
	head.position = Vector3(lean * LEAN.x, EYES + absf(lean) * LEAN.y - bent * 0.05, bent * -0.17) + swayed * much
	head.rotation = carry.at * much + (neck.at + Vector3((over - 0.6) * -0.006, cos(bob) * 0.003, sin(bob) * 0.007 * gait.x) * pace + Vector3(sin(breath * 0.7) * 0.0012 + heave * 0.007, 0, 0) + kick.at * Vector3(0.22, 0.2, 0.1)) * much + unsteady() * 0.3 + Vector3(-ledge.nod() - peer.nod(), 0, lean * LEAN.z)
	head.position += basis.inverse() * (ledge.shift() + peer.shift())
	# The gun is a weight at the end of the player's arms. The gun stays behind when the player turns, swings against the hips as the player walks,
	# and floats when you fall.
	var firm := 1 + aim * 1.5 - maxf(limbs.out * 0.4, one.much * lerpf(0.4, 0.6, heft)) # one hand is weaker
	var left := Vector3(turned.y, turned.x, turned.x * 0.9) * lerpf(0.26, 0.5, heft)
	var end := Vector3(1, 1, 1.7) * lerpf(0.17, 0.32, heft) # never further than your wrists go
	for i in 3:
		wrist.at[i] += left[i] * clampf(1 - wrist.at[i] * signf(left[i]) / end[i], 0, 1)
	torso.at += Vector3(turned.y, turned.x, 0) * 0.55 * clampf(1 - torso.at.length(), 0, 1)
	torso.step(Vector3.ZERO, delta, firm)
	turned = Vector2.ZERO
	var swings := heft * 4.3 * pace * (1 - aim * 0.4) * (1 - dash * 0.6)
	var fall := velocity.y * float(in_air > 0)
	var points := swings * (0.55 + 0.35 * (1 - heft)) + 0.1 * pace * (1 - dash) # what a shot follows moves less with a heavy gun than the rest of the gun
	wrist.step(Vector3(clampf(fall * -0.012, -0.09, 0.13) + (over - 0.6) * -0.013 * points, cos(bob) * 0.026 * gait.x * points - here.x * 0.0035, cos(bob) * 0.032 * gait.x * swings - here.x * 0.011) + Vector3(-0.05 + sin(breath * 0.53) * 0.03, sin(breath * 0.31 + 2) * 0.05, 0.04) * lame * (1 - aim), delta, firm)
	arms.step(Vector3(cos(bob) * -0.017 * gait.x * swings - here.x * 0.003, clampf(fall * -0.007, -0.05, 0.075) + (over - 0.6) * -0.014 * swings - (strain * 0.02 + lame * 0.015) * (1 - aim), sin(bob * 2) * 0.005 * swings), delta, firm)
	kick.step(Vector3.ZERO, delta)
	shove.step(Vector3.ZERO, delta)

func move_weapon(delta: float) -> void:
	drawn += delta
	for i in hands.size():
		recoil[i] = move_toward(recoil[i], 0, delta * 8)
		hands[i].transform = Transform3D(Basis(Vector3.RIGHT, recoil[i] * 0.06), Vector3(-2 * i * GUN_POS.x / 0.65, 0, recoil[i] * 0.05 / 0.65))
	swing = move_toward(swing, 0, delta * 2)
	blow += delta
	var t := 1 - reloading / reload_time if reloading > 0 else -1.0
	var moved := work_parts(delta, t)
	var out := pow(1 - clampf(drawn / DRAW, 0, 1), 2) # still coming up from the hip
	var stride := Vector3(sin(breath * 0.45) * 0.004, sin(breath - 0.6) * 0.006 + heave * 0.03, heave * -0.01)
	var sway := Vector3(sin(breath * 0.8) * 0.007 + heave * 0.05, sin(breath * 0.37) * 0.01, heave * 0.02) + wander() * 0.6 * (1 - aim)
	if dash > 0: # both hands pump with your stride
		stride += Vector3(cos(bob) * 0.05, (absf(sin(bob)) - 0.2) * 0.045, sin(bob) * 0.045) * dash
		sway += Vector3(sin(bob * 2) * 0.07, sin(bob) * 0.13, cos(bob) * 0.16) * dash
	if hands.size() > 1:
		for i in 2: # one forwards, one back
			hands[i].position += Vector3(0, sin(bob + i * PI) * 0.1 * dash, cos(bob + i * PI) * 0.05 * pace)
			hands[i].rotation.x += cos(bob + i * PI) * 0.06 * pace
	# The gun turns around the player's elbows, and the shoulders are still on the way. The shoulders don't look up and down as far as the player does.
	var trails := Vector3(-wrist.at.y, wrist.at.x, 0) * 0.55 + Vector3(-torso.at.y * 0.12, torso.at.x * 0.1 - sin(camera.rotation.x) * 0.05, maxf(-camera.rotation.x, 0) * 0.04)
	var raised := smoothstep(0, 1, aim)
	# Held in one hand the gun hangs over a little. Against a wall the gun goes up and back, instead of into the wall.
	var held_by_one := smoothstep(0, 1, limbs.out) * (1 - one.much) # with nothing else for the other hand to do, or onehand.gd moves the gun
	var long: float = 0.65 - weapon().stats.muzzle * 0.65
	var wall: Dictionary = arena.ray(camera.global_position, camera.global_position - camera.global_basis.z * long, Arena.WORLD)
	close = lerpf(close, (1 - camera.global_position.distance_to(wall.position) / long) if wall and not edge.how else 0.0, 1 - exp(-delta * 12)) # while the player hangs from the edge, edge.gd moves the gun
	drift_was = drift
	drift = (wrist.at + sway + kick.at + one.arm.at) * Vector3(1, 1, 0)
	var hip := Transform3D(Basis.from_euler(drift + Vector3(0, 0, wrist.at.z + sway.z + kick.at.z) + Vector3(-out * 0.9, out * 0.3, out * 0.4) + moved[1] + Vector3(0.02, 0.05, -0.16) * held_by_one + Vector3(1.1, 0.25, 0.3) * close),
		GUN_POS + stride + trails + arms.at + shove.at + Vector3(0, -out * 0.34, 0) + moved[0] + Vector3(0.025, -0.01, 0.03) * held_by_one + Vector3(0, -0.06, 0.3) * close)
	hip = one.hold(hip)
	one.holster()
	if optic(): # the sight goes where you look, with a little of all that movement left
		var sight: Vector3 = hands[0].get_meta("sight") * 0.65
		var off := wrist.at * 0.4 + sway * 0.2 + kick.at * Vector3(1.3, 1.5, 1.0) + one.arm.at + unsteady() * (3.0 + one.much * 3)
		# The gun turns around the player's shoulder, so the sight also drifts off the eye.
		var up := Transform3D(Basis.from_euler(off),
			(stride + arms.at) * 0.25 + shove.at * 0.7 + Vector3(-off.y, off.x, 0) * 0.055 - Vector3(0, 0, Guns.SIGHTS[optic()].eye))
		up.origin -= up.basis * sight
		hip = hip.interpolate_with(up, raised)
		hip.origin.y -= sin(raised * PI) * 0.02
	else:
		hip.origin += Vector3(-0.06 if hands.size() == 1 else 0.0, 0.035, 0.05) * raised
	if dash > 0: # across your chest, muzzle up and away; a pair just hangs low
		var away := smoothstep(0, 1, dash)
		var turn := Vector3(0.3, 0.85, 0.5) if hands.size() == 1 else Vector3(-0.6, 0, 0)
		var by := Vector3(-0.07, -0.06, 0.05) if hands.size() == 1 else Vector3(0, -0.07, 0.06)
		if weapon().stats.has("bayonet"): # straight at the enemies
			turn = Vector3(-0.03, 0.16, 0.5)
			by = Vector3(-0.09, 0.02, -0.08)
		hip = Transform3D(hip.basis * Basis.from_euler(turn * away), hip.origin + by * away)
	if blow < BLOW_TIME:
		hip = strike(hip)
	hip = graft.gun_at(hip)
	if holds.has("throat"):
		hip = holds.on.throat.under_chin(hip)
	hip = reach.aims_into_box(hip)
	# Zooming in would make the gun bigger too; this cancels that.
	var small := Vector3(zoom(), zoom(), 1)
	gun.transform = Transform3D(Basis.from_scale(small) * hip.basis.scaled_local(Vector3.ONE * 0.65), hip.origin * small)
	if one.arrow():
		gun.transform = one.arrow_pose()
	camera.rotation.z = move_toward(camera.rotation.z, 0, delta * 0.6)
	if weapon().stats.get("mode") == "swing":
		hold_scythe(delta)
		# The scythe lifts off the player's shoulder when the player falls.
		var lag := Basis.from_euler((wrist.at + Vector3(-out * 0.8, 0, out * 0.7)) * Vector3(1.2, 1.1, 1.3))
		gun.transform = Transform3D(lag, arms.at * 1.3 + Vector3(0, -out * 0.5 + heave * 0.03, 0)) * gun.transform

# Slides, drums, barrels and hammers, and the left hand. Returns how the reload moves the whole gun: [position, turn].
func work_parts(delta: float, t: float) -> Array:
	var id: String = weapon().id
	var moved := [Vector3.ZERO, Vector3.ZERO]
	var firing := held_for > 0 and reloading <= 0
	spinning = move_toward(spinning, 1.0 if firing else 0.0, delta * (4.0 if firing else 0.9))
	spun += delta * spinning * 30 if id == "minigun" else 0.0
	var pair := one.pair()
	for i in hands.size():
		moved = Armory.pose(hands[i], id, t if not pair else -1.0, smith.tracks(id))
		if pair:
			if t >= 0:
				Armory.pose_pair(hands[i], i, t)
			else:
				hands[i].get_node("mag").show()
		if id == "bow" and (one.arrow() or not hands[i].get_node("limb0").visible):
			one.show_arrow(hands[i])
		if weapon().stats.has("flies") and not one.arrow():
			work_string(id, t, moved)
		var back: float = recoil[i]
		var part := func(n: String) -> Node3D: return hands[i].get_node_or_null(n)
		if id == "sawed_off" and part.call("sights"): # the front one is on the barrels, which swing down
			part.call("sights").visible = t < 0.09 or t > 0.86
		if t < 0:
			if part.call("slide"):
				part.call("slide").position.z += back * 0.07 if weapon().ammo else 0.06 # stays open when empty
			if part.call("bolt"):
				part.call("bolt").position.z += back * 0.07
			if part.call("hammer"):
				part.call("hammer").rotation.x = -0.75 * (1 - back) if id != "pistol" else back * 0.8
			if id == "minigun":
				part.call("barrels").rotation.z = spun
				part.call("belt").position.y += sin(spun * 2) * 0.006 * spinning
			elif id == "revolver":
				part.call("drum").rotation.z = (6 - weapon().ammo % 6 + 1 - smoothstep(0, 1, 1 - back)) * -PI / 3
			elif id == "tesla":
				part.call("orb").rotation.y = breath * 2 + back * 9
				part.call("orb").scale = Vector3.ONE * (1 + sin(breath * 7) * 0.08 + back * 0.6)
			elif id == "gravity":
				part.call("core").rotation = Vector3(breath, breath * 1.7, 0)
				var wide := (0.35 if caught or flight.holding >= 0 else 0.0) + back * 0.3 + sin(breath * 1.3) * 0.02
				part.call("prong0").rotation.y = wide
				part.call("prong1").rotation.y = -wide
				part.call("prong2").rotation.x = -wide
			elif id == "freeze" and back > 0:
				hands[i].position += Vector3(randfn(0, 0.0015), randfn(0, 0.0015), 0)
		if id == "scythe":
			part.call("left").position.z = -0.12 - swing_grip * 0.06
	if t >= 0:
		for e: Array in Armory.PAIR_EVENTS if pair else smith.events(id):
			if t >= e[0] and e not in posed:
				posed[e] = true
				reload_event(e, id)
	elif posed:
		posed.clear()
	smith.pose(delta, t)
	return moved

# The string of a crossbow or a bow, and the arrow that lies on the string.
func work_string(id: String, t: float, moved: Array) -> void:
	var g := hands[0]
	var loaded: bool = weapon().ammo > 0
	g.get_node("mag").visible = t >= 0 or loaded
	var much := draw
	if id == "crossbow":
		much = float(loaded) if t < 0 else Armory.along(Armory.MODELS.crossbow.reload.pull, t)[0].x
	else:
		var full := smoothstep(0, 1, draw)
		var shiver := randfn(0, 0.0012 + 0.003 * clampf((held_for - weapon().stats.draw * 1.5) / 3, 0, 1)) * float(draw >= 1) # your arms get tired
		var pulled: Vector3 = Armory.MODELS.bow.string.back - Armory.MODELS.bow.string.rest
		if t < 0:
			g.get_node("right").position += pulled * full
			g.get_node("mag").position += pulled * full
		else: # the hand is still back there, wide open
			g.get_node("right").position += pulled * loosed * (1 - smoothstep(0.02, 0.3, t))
		Armory.grasp(g.get_node("right"), t >= 0 and t < 0.27)
		# Low and slanted at rest. The bow comes up first, and then the string comes back to your cheek.
		var up := smoothstep(0, 0.6, maxf(draw, loosed * (1 - smoothstep(0.1, 0.4, t)) if t >= 0 else 0.0))
		moved[0] += Vector3(-0.09 - 0.06 * up + shiver, -0.03 + 0.085 * up + shiver, 0.05 - 0.01 * up)
		moved[1] += Vector3(0.05 - 0.05 * up, 0.12 - 0.09 * up, -0.65 + 0.35 * up)
		moved[1].z = bow_roll(moved[1].z)
		if g.has_node("links"):
			fan_out(g, t)
		much = full
	Armory.pull(g, id, much)

# With a chain between the arrows the player holds the bow flat, because the arrows fan out between the bow's limbs. usual: how the player would hold the bow otherwise.
func bow_roll(usual: float) -> float:
	flat = lerpf(flat, (0.55 + 0.45 * smoothstep(0, 0.4, draw)) * float(shots.volley() > 1 and reloading <= 0), 0.16)
	return lerpf(usual, -PI / 2 - lean * TILT, flat)

# What you see of a volley on the string.
func fan_out(g: Node3D, t: float) -> void:
	var on: int = shots.volley() if t < 0 else weapon().stats.volley
	var mag: Node3D = g.get_node("mag")
	mag.visible = on != 2 and on > 0
	for n: String in ["fan0", "fan1", "links"]:
		g.get_node(n).visible = on > 1
	var swings := clampf(wrist.at.x * 2 - arms.at.z * 6, -0.8, 0.8) + sin(bob) * 0.12 * pace
	Armory.fan_out(g, lerpf(0.07, 0.17, smoothstep(0, 1, draw)), (g.global_basis.inverse() * Vector3.UP).normalized(), swings)

# e: [when, what happens to your hands, sound, pitch, louder by]
func reload_event(e: Array, id: String) -> void:
	var what: String = e[1]
	if e.size() > 2:
		var at = null
		if what in ["fling_left", "fling_right"]:
			at = camera.global_position - basis.z * 0.6 + basis.x * (-0.65 if what == "fling_left" else 0.65)
		arena.play(e[2], at, e[3] if e.size() > 3 else 1.0, e[4] if e.size() > 4 else 0.0)
	match what:
		"teeth":
			one.racks()
		"seat": # shoved home
			kick.speed += Vector3(1.1, randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))
			shove.speed.y += 0.45
			body.speed.y += 0.1
		"strike": # one magazine against the other
			kick.speed += Vector3(1.3, 0.5, -0.8)
			shove.speed.z -= 0.6
		"knock": # and out the magazine goes, end over end
			var old: Node3D = hands[0].get_node("mag")
			throw_out(old, 0, -basis.z * 2.7 - basis.x * 0.7 + Vector3.UP * 0.5 + velocity * 0.7)
		"slap":
			kick.speed += Vector3(1.7, randf_range(-0.3, 0.3), 0.5)
			shove.speed.y += 0.6
		"rack":
			kick.speed += Vector3(-0.8, 0.4, randf_range(0.4, 1.0))
			shove.speed.z += 0.5
			body.speed.y -= 0.12
		"fling_left", "fling_right":
			var i := int(what == "fling_left")
			var side := 1.0 - i * 2
			kick.speed += Vector3(-0.5, -side * 0.7, -side * 1.3)
			body.speed.x += side * 0.12
			var old: Node3D = hands[i].get_node("mag")
			old.position = old.get_meta("rest")
			throw_out(old, i, basis * Vector3(side * 2.9, 1.5, -1.7) + velocity * 0.8) # out and ahead, or the player would never see the magazine
		"shells":
			kick.speed += Vector3(0.4, 0, -0.7)
			empty_out(id)
		"drop":
			kick.speed += Vector3(0.4, 0, -0.7)
			for i in hands.size() if one.pair() else 1:
				for n: String in ["mag", "drum"]:
					var old: Node3D = hands[i].get_node_or_null(n)
					if old and old.get_child_count() and not (id == "revolver" and n == "drum"):
						throw_out(old, i, -basis.z * 0.5 + Vector3.DOWN * 0.4 + basis.x * randf_range(-0.9, -0.2) + velocity * 0.6)

# A part of the gun in this hand flies off. Friends see the part as well.
func throw_out(part: Node3D, i: int, speed: Vector3) -> void:
	arena.toss(part.get_child(0), speed)
	if arena.coop:
		arena.coop.net.tell("falls", [String(part.name), i, speed])

# The empties fly one by one. The empties come along with the player and stay in view until the empties fall: a shotgun's pop up out of the breech and
# turn over in front of you, smoking, and a revolver's pour down.
func empty_out(id: String) -> void:
	var mag: Node3D = hands[0].get_node("mag")
	var pop := id == "sawed_off"
	if pop: # what's left in the barrels
		puff(mag.global_position, 6, 0.028)
	if arena.coop:
		arena.coop.net.tell("falls", ["shells", 0, basis * (Vector3(-0.1, 1.5, -0.2) if pop else Vector3(-0.1, 0, -0.2)) + velocity])
	for mesh: Mesh in Guns.empties(id, weapon().level):
		var one := MeshInstance3D.new()
		one.mesh = mesh
		mag.add_child(one)
		var side := signf(mesh.get_aabb().get_center().x)
		var fly := Vector3(side * 0.22 - 0.12, randf_range(1.35, 1.65), -0.2) if pop else Vector3(randf_range(-0.3, 0.1), randf_range(-0.3, 0.3), randf_range(-0.4, 0))
		var b: RigidBody3D = arena.toss(one, basis * fly + velocity, "shell" if pop else "brass")
		one.free()
		b.remove_from_group("gibs") # or the empties would take the place of arms and legs
		b.gravity_scale = 0.75
		b.angular_velocity = basis * Vector3(randf_range(7, 11), randf_range(-3, 3), side * randf_range(1, 4))
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.bounce = 0.4
		if pop:
			var trail := b.create_tween().set_loops(9)
			trail.tween_callback(func() -> void: puff(b.position, 1, 0.016)).set_delay(0.06)

func puff(at: Vector3, many: int, size: float) -> void:
	var smoke = arena.burst(at, Color("8d8a84"), many, size)
	smoke.shine = 0
	smoke.direction = Vector3.UP
	smoke.spread = 25
	smoke.slowest = 0.1
	smoke.fastest = 0.45
	smoke.gravity = 0.5
	smoke.life = 0.7
	smoke.smallest = 0.4
	smoke.shrinks = true

# From hands, handle and blade directions to where the model goes.
func held(pose: Array) -> Transform3D:
	var back: Vector3 = -pose[1].normalized()
	var right: Vector3 = (-pose[2] - back * back.dot(-pose[2])).normalized()
	return Transform3D(Basis(right, back.cross(right), back), pose[0])

func hold_scythe(delta: float) -> void:
	slash += delta / one.about().slow if one.alone() else delta
	# Carried upright at a slant, and swinging with every stride.
	var run := pace
	var carry := held(CARRY)
	carry.origin += Vector3(sin(bob) * 0.08, absf(cos(bob)) * 0.08 - 0.03, sin(bob * 2) * 0.04) * run + Vector3(0, sin(Time.get_ticks_msec() / 900.0) * 0.008, 0)
	carry.basis = Basis.from_euler(Vector3(sin(bob * 2) * 0.09 - 0.16, sin(bob) * 0.2, sin(bob) * 0.17) * run) * carry.basis
	carry = Transform3D(Basis.from_euler(Vector3(0.45, 0.3, 0.5) * dash) * carry.basis, carry.origin + Vector3(-0.06, -0.02, 0.06) * dash)
	var pose := carry
	if slash < SLASH_TIMES[-1]:
		var poses: Array = [slash_from] + SLASHES[combo].map(held)
		poses += [poses[-1], carry]
		var i := 0
		while slash > SLASH_TIMES[i]:
			i += 1
		var began: float = SLASH_TIMES[i - 1] if i else 0.0
		var t: float = (slash - began) / (SLASH_TIMES[i] - began)
		if i == 0 or i == 4: # smooth to wind up and recover; the cut is all speed
			t = smoothstep(0, 1, t)
		pose = poses[i].interpolate_with(poses[i + 1], t)
	gun.transform = Transform3D(pose.basis.scaled(Vector3.ONE * 0.65), pose.origin)
	var blade := gun.global_transform * Vector3(-0.5, 0, -0.95)
	swing_grip = lerpf(swing_grip, 1.0 if slash < SLASH_TIMES[2] else 0.0, 0.25)
	blade_was = blade

# --- Something on your face ---

const RIP := 0.17 # of the way, each time you press
const SLIPS := 0.28 # a second

func seize(by: Node3D) -> void:
	holds.take("face")
	leech = by
	grip = 0
	reloading = 0
	held_for = 0
	neck.speed += Vector3(4, randf_range(-1, 1), 2)
	body.speed += Vector3(0, 0.3, 1.2)
	shake = maxf(shake, 0.9)
	for side: int in [1, -1]:
		var h := Node3D.new()
		Armory.shape(h, "fist", side, Vector2(0.03, 0))
		h.position = Vector3(side * 0.4, -0.7, -0.3)
		camera.add_child(h)
		grabbing.append(h)
		h.visible = side > 0 or not edge.how # that one can't leave the stone

# Both hands are taken, and the gun is put away. If only the left hand is taken, the player goes on shooting (onehand.gd).
func hands_full() -> bool:
	return holds.both_hands()

# The player can't do anything else until the parasite is off, and the parasite slips back when the player rests.
func struggle(delta: float) -> void:
	held_for = 0
	if kit.how:
		return
	if stab.how:
		if Input.is_action_just_pressed("use"):
			stab.press()
		return
	grip = maxf(grip - SLIPS * delta, 0)
	if Input.is_action_just_pressed("use"):
		grip += RIP
		slid[int(slid[1] > slid[0])] = 0.0 # the hand that slipped most takes hold again
		neck.speed += Vector3(randf_range(-1.6, -0.6), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		shake = maxf(shake, 0.35)
		arena.play("squirm", null, 1.2)
	if grip >= 1:
		grip = 0
		neck.speed += Vector3(-3, 0, 1)
		body.speed.z -= 1.2
		if edge.how:
			edge.tears_off(leech)
			return
		stab.take(leech)

func move_grip(delta: float) -> void:
	stowed = move_toward(stowed, float(hands_full()), delta * (9 if hands_full() else 5))
	gun.position.y -= smoothstep(0, 1, stowed) * 0.7
	stab.step(delta)
	kit.step(delta)
	if stab.how or kit.how or holds.has("bench"):
		return
	if not leech:
		for h in grabbing: # the parasite died on the player
			h.queue_free()
		grabbing.clear()
	for i in grabbing.size():
		var side := 1.0 - i * 2
		slid[i] = minf(slid[i] + delta * 1.7, 1) # the parasite is slippery
		var to: Vector3 = leech.handle(side) + Vector3(side * 0.03, -0.08, 0.02) * slid[i] * slid[i] + Vector3(0, randfn(0, 0.007), 0) * grip
		grabbing[i].position = grabbing[i].position.lerp(to, 1 - exp(-20 * delta))
		grabbing[i].rotation = Vector3(0.5 - slid[i] * 0.4, side * (0.15 - grip * 0.3), side * (0.6 - slid[i] * 0.5))

# --- Carrying guns ---

func weapon() -> Dictionary:
	return guns[slot]

# The gun of this kind you carry, or an empty dictionary.
func owned(id: String) -> Dictionary:
	for g in guns:
		if g.id == id:
			return g
	return {}

func is_full(g: Dictionary) -> bool:
	return g.ammo >= g.stats.mag and g.reserve >= g.stats.reserve

func fill(g: Dictionary) -> void:
	g.ammo = g.stats.mag
	g.reserve = g.stats.reserve

# The gunsmith fits a part to one of the player's guns, in place of the part that was on the gun. The rounds in the gun stay in the gun.
func fit(what: String) -> void:
	for i in guns.size():
		var g := guns[i]
		if g.id == Guns.FITS[what].gun and not g.has("away"):
			guns[i] = Guns.make(g.id, g.level, what, g.get("extras", {}))
			stock(guns[i])
			guns[i].ammo = mini(g.ammo, guns[i].stats.mag)
			guns[i].reserve = g.reserve + g.ammo - guns[i].ammo
			equip(i)

# A standard attachment goes on the gun in the player's hands (extras.gd).
func add_extra(part: String) -> void:
	var parts: Dictionary = weapon().get("extras", {}).duplicate()
	parts[Guns.Extras.ALL[part].place] = part
	var special: String = weapon().get("fit", "")
	refit("" if special and Guns.Extras.ALL[part].place in Guns.FITS[special].takes else special, parts)
	equip(slot)

# From now on the gun in the player's hands has this special attachment (or none, "") and the standard parts `parts`, by place, and no others.
func refit(special: String, parts: Dictionary) -> void:
	var g := weapon()
	guns[slot] = Guns.make(g.id, g.level, special, parts)
	stock(guns[slot])
	guns[slot].ammo = mini(g.ammo, guns[slot].stats.mag)
	guns[slot].reserve = g.reserve + g.ammo - guns[slot].ammo

# Goes in an empty slot, or replaces the gun in your hands.
func take(id: String, level := 0) -> void:
	if weapon().has("away") and guns.size() == SLOTS: # the gun in the machine is still the player's
		slot = 1 - slot
	if guns.size() < SLOTS:
		guns.append(Guns.make(id, level))
		equip(guns.size() - 1)
	else:
		guns[slot] = Guns.make(id, level)
		equip(slot)
	stock(weapon())
	fill(weapon())

# Into the Pack-a-Punch machine the gun goes. Until the player takes the gun back, that hand is empty.
func hand_over() -> void:
	weapon().away = true
	if guns.size() > 1:
		equip(1 - slot)
	else:
		equip(slot)

# The gun never went in after all.
func keep_gun() -> void:
	for i in guns.size():
		if guns[i].erase("away"):
			equip(i)

func take_back() -> void:
	for i in guns.size():
		if guns[i].has("away"):
			guns[i] = Guns.make(guns[i].id, guns[i].level + 1, guns[i].get("fit", ""), guns[i].get("extras", {}))
			equip(i)
			stock(weapon())
			fill(weapon())

func equip(to: int) -> void:
	if to >= guns.size() or guns[to].has("away") and to != slot:
		return
	slot = to
	reloading = 0
	heat = 0
	draw = 0
	held_for = 0
	cooldown = 0.4
	drawn = 0
	aim = 0
	draw_gun()

func draw_gun() -> void:
	for old in gun.get_children():
		if old not in [flash_mesh, fire]:
			old.queue_free()
	var g := weapon()
	gun.visible = not g.has("away")
	heft = sqrt(g.stats.weight / 18) if gun.visible else 0.0
	wrist.stiff = 200 * pow(0.18, heft)
	wrist.damp = 0.9 * sqrt(wrist.stiff)
	arms.stiff = 190 * pow(0.2, heft)
	arms.damp = sqrt(arms.stiff)
	hands.clear()
	posed.clear()
	hand = 0
	for i in 2 if g.stats.has("dual") else 1:
		hands.append(Guns.model(g.id, g.level, true, g.get("fit", "")))
		hands[i].position.x = -2 * i * GUN_POS.x / 0.65
		gun.add_child(hands[i])
		if i: # the left one is held in the left hand
			for n: String in ["left", "right"]:
				hands[i].get_node(n).scale.x = -1
		if g.stats.has("dual"):
			hands[i].get_node("left").hide()
	extras.wear()
	Arena.show_in_the_dark(gun)
	lens = hands[0].find_child("lens", true, false)
	flash_mesh.position = Vector3(0, 0.02, g.stats.muzzle)
	flash.light_color = Color(g.stats.glow).lerp(Color("ffc060"), 0.5)
	fire.suits(g.id, g.level, Color(g.stats.glow))

# --- Health and upgrades ---

func add_perk(id: String) -> void:
	perks.append(id)
	guns.map(stock)
	if id == "skull":
		max_health = BASE_HEALTH + 75
		health = max_health

func mend(amount: int) -> void:
	if down:
		return
	if health > 0:
		health = mini(health + amount, max_health)

# What your upgrades do to a gun you carry.
func stock(g: Dictionary) -> void:
	if "deep" in perks and not g.has("deep"):
		g.deep = true
		g.stats.mag = maxi(int(g.stats.mag * 1.5), g.stats.mag + g.stats.get("volley", 1) if g.stats.mag else 0)

# Bodies and bits don't lie still when the player runs through the bodies and bits.
func wade() -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 2 or not is_on_floor():
		return
	if "boots" in perks and dash > 0.8:
		for e in arena.near(position - basis.z * 0.7, 1.3):
			if e.rising <= 0 and not e.thrown and not e.boss:
				e.hurt(40)
				e.launch(-basis.z, 15)
				stamina -= 0.08
				shake = maxf(shake, 0.6)
				shots.land("hit", 200)
	arena.carriers.wade(flat)
	var loose: Array = [] + get_tree().get_nodes_in_group("gibs")
	for e in arena.near(position, 3, "bodies"):
		loose += e.parts
	for b: RigidBody3D in loose:
		var off := b.global_position - position
		if absf(off.x) < 0.5 and absf(off.z) < 0.5 and off.y < 1 and b.linear_velocity.length() < flat.length() * 0.6:
			b.apply_central_impulse((flat * 0.35 + Vector3.UP * 0.7) * b.mass)

# Every enemy in front of the player, alive ("enemies") or not ("bodies").
func in_front(group: String, reach: float) -> Array:
	return (get_tree().get_nodes_in_group(group) + (get_tree().get_nodes_in_group("hanging") if group == "enemies" else [])).filter(func(e) -> bool:
		if holds.keeps(e):
			return false
		var to: Vector3 = (e.nearest_to(position) if group == "enemies" and (e.boss or e.giant) else e.position) - position
		return to.length() < reach + (1.1 if group == "enemies" and e.upset is Arena.Enemy.Brink else 0.0) and (Vector3(to.x, 0, to.z).normalized().dot(-basis.z) > 0.3 or to.length() < 1))

# Hits with whatever is in the player's hands. Drops a reload to do so.
# V: a tap hits with whatever is in the player's hands. V kept down puts away what the player hits with, or gets the axe out (the user). With an enemy
# in reach the blow comes at once; else the blow waits until the player lets go of V, so the player doesn't chop at nothing each time the axe is put away.
func v(delta: float) -> void:
	if Input.is_action_just_pressed("melee"):
		v_down = 0.0
		var slams: bool = graft.worn() and not (axe and axe.out()) # V kept down slams with the brute's arm (graft.gd), but with no enemy about V is for the axe
		v_waits = (holds.has("club") or holds.has("staff") or axe != null and (axe.can_draw() or axe.out())) and in_front("enemies", axe.REACH if axe and axe.out() else MELEE.reach).is_empty() and not (slams and arena.near(position, 7.0))
		if not v_waits:
			melee()
	elif v_down < 0:
		return
	elif Input.is_action_pressed("melee"):
		v_down += delta
		if v_down >= V_LONG and puts_away():
			v_down = -1.0
	else:
		v_down = -1.0
		if v_waits:
			melee()

# Whether there was anything to put away, or to get out.
func puts_away() -> bool:
	if holds.has("staff"):
		holds.on.staff.put_down()
		return true
	if holds.has("club"):
		holds.drop("club")
		arena.hud.learn.call("dropped club")
		return true
	if not axe:
		return false
	if axe.can_draw():
		axe.draws()
		return true
	return axe.out() and axe.stows()

func melee() -> void:
	if not holds.has("throat") and arena.carriers.boots() or holds.hit():
		return
	if weapon().has("away"):
		return
	if weapon().stats.get("mode") == "swing": # the scythe is one already
		click = CLICK
		return
	if blow < MELEE.delay or reloading > 0 and heat >= 1:
		return
	swing_weapon(blow_lands)

# With whatever is in the player's hands. lands: what happens when the blow gets there.
func swing_weapon(lands: Callable) -> void:
	reloading = 0
	draw = 0
	blow = 0
	swing = 1.0
	cooldown = maxf(cooldown, MELEE.delay * 0.8)
	stamina -= MELEE.cost
	rested = 0
	body.speed += Vector3(0.2, 0.2, 0.5) # back, and then along with the blow
	neck.speed += Vector3(0.5, -0.4, 0.6)
	if arena.rest.for_boots() and lands == blow_lands: # with the player's boot, if the target is on the floor
		limbs.kicked = 0.0
		limbs.stamps = arena.rest.looks_down() or arena.rest.at_grave()
		limbs.only_boot = in_front("enemies", MELEE.reach).is_empty()
	arena.play("heel_lift" if limbs.kicked == 0 and limbs.only_boot else "whip" if weapon().id in WHIPS else "butt")
	for e in in_front("enemies", MELEE.reach):
		if e.upset is Arena.Enemy.Brink: # the player steps in and puts weight behind the blow
			velocity += ((e.position - position) * Vector3(1, 0, 1)).normalized() * 8
			edge.yours()
			break
	get_tree().create_timer(MELEE.lands, false).timeout.connect(lands)

# Moves the gun, and the hands on the gun, through a blow. Takes where the gun would be and returns where the gun goes.
func strike(hip: Transform3D) -> Transform3D:
	if limbs.only_boot and limbs.kicked < BLOW_TIME:
		return hip
	var left: Node3D = hands[0].get_node("left")
	if weapon().id in WHIPS: # the other hand lets go and stays behind, or keeps the other pistol
		if WHIPS[weapon().id] == "left":
			left = hands[0].get_node("right")
		var i := 1
		while i < WHIP.size() - 1 and blow > WHIP[i][0]:
			i += 1
		var t := ease_blow(inverse_lerp(WHIP[i - 1][0], WHIP[i][0], blow), i)
		var off := smoothstep(0, 0.07, blow) * (1 - smoothstep(0.36, BLOW_TIME, blow))
		var stays := left.transform
		hands[0].transform = Transform3D(Basis.from_euler(WHIP[i - 1][2].lerp(WHIP[i][2], t)), WHIP[i - 1][1].lerp(WHIP[i][1], t) / 0.65)
		left.transform = hands[0].transform.affine_inverse() * Transform3D(Basis.from_euler(Vector3(0.3, 0.35, 0.5) * off) * stays.basis, stays.origin + Vector3(-0.24, -0.16, 0.02) * off)
		return hip
	if weapon().stats.has("bayonet"):
		return smith.thrust(hip)
	var butt: Vector3 = Armory.butt(weapon().id) * 0.65
	var poses := [hip]
	for key: Array in BUTT:
		var turned := Basis.looking_at(key[2], key[3])
		poses.append(Transform3D(turned, key[1] - turned * butt))
	poses.append(hip)
	var times: Array = [0.0] + BUTT.map(func(key: Array) -> float: return key[0]) + [BLOW_TIME]
	var n := 1
	while n < times.size() - 1 and blow > times[n]:
		n += 1
	return poses[n - 1].interpolate_with(poses[n], ease_blow(inverse_lerp(times[n - 1], times[n], blow), n))

# The blow speeds up into the hit.
func ease_blow(t: float, part: int) -> float:
	return t * t if part == 2 else smoothstep(0, 1, t)

func blow_lands() -> void:
	if arena.over:
		return
	if reach.clings():
		reach.knocked()
	var tired := 0.5 if winded else 1.0
	var found: bool = arena.rest.booted() # what crawls at your feet
	if arena.toll and is_instance_valid(arena.toll) and arena.toll.in_reach(self):
		arena.toll.struck(-basis.z)
		found = true
	body.speed.z -= 1.0
	neck.speed += Vector3(-1.2, 0.5, -0.9)
	arena.rush.swung(MELEE.reach)
	if weapon().stats.has("bayonet"):
		smith.stab(tired)
		return
	for e in in_front("enemies", MELEE.reach):
		var stomp: bool = e.crawling and e.position.distance_to(position) < 1.9
		if e.frozen > 0 and not e.boss and "curling" in perks:
			e.slide(-basis.z)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.crawling and e.rising <= 0 and not e.boss and "punt" in perks: # with your boot
			e.hurt(60)
			e.launch(-basis.z, 26)
			arena.play("punt")
			body.speed += Vector3(0, -0.6, -1.2)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.vaults and not e.clinging and e.rising > e.RISE * 0.18 and e.rising < e.RISE * 0.76 and e.kind != "brute": # the climbing zombie only holds on by the hands
			e.loses_hold(-basis.z)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.upset is Arena.Enemy.Brink: # one blow is enough, unless the zombie gets hold of the player's arm
			if not e.upset.catches(self):
				e.stagger((e.position - position).normalized(), 9 * tired)
				Arena.Enemy.Brink.learnt(e)
			arena.hud.hit_marker(false)
			found = true
			continue
		e.stagger((e.position - position).normalized(), 7.5 * tired)
		Arena.Enemy.Brink.learnt(e)
		if e.giant:
			e.bash(position)
		elif e.rising <= 0 and not e.upset and e.is_ahead(position, -basis.z): # up on the edge the zombie needs both arms
			e.wound(3 if randf() < 0.3 else 0, Vector3(randf_range(-0.1, 0.1), randf_range(0, 0.15), -0.1), 45)
		e.hurt(int(MELEE.damage * sqrt(e.toughness(arena.wave)) * tired * (3 if stomp else 1)))
		if stomp:
			body.speed.y -= 2.2
		arena.hud.hit_marker(false)
		found = true
	if found:
		arena.play("pistol_whip" if weapon().id in WHIPS else "buttstroke")
		shake = maxf(shake, 0.55)
		kick.speed += Vector3(-1.5, 0.6, 1.2)
	found = arena.lean.kicks_off() or found
	if arena.crane: # you can hammer at a chain too
		arena.crane.shock(position - basis.z * 1.0 + Vector3.UP * 1.1, 1.0, 0.12 * tired)
	for e in in_front("bodies", MELEE.reach):
		if e.rising <= 0:
			e.limp()
			e.shove(-basis.z * 5 + Vector3.UP * 2.5)
			e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.08), 40)
			arena.play("dead_hit", e.position, 0.8, 2)

# Which way the blade's tip moves across the screen in a slash.
static func sweep(cut: int) -> Vector3:
	var tips: Array = [0, 2].map(func(i: int) -> Vector3:
		var pose: Array = SLASHES[cut][i]
		return pose[0] + pose[1].normalized() * 0.6 + pose[2].normalized() * 0.35)
	var way: Vector3 = tips[1] - tips[0]
	return Vector3(way.x, way.y, 0).normalized()

# The scythe cuts everything in front of you, the way the blade goes and about where you look.
# The dead still lying there get cut again.
func reap(s: Dictionary, cut: int) -> void:
	if arena.over:
		return
	reach.cut("slice")
	var way := camera.global_basis * sweep(cut)
	var normal := (camera.global_basis * sweep(cut).cross(Vector3.FORWARD)).normalized()
	arena.rush.swung(s.reach)
	var targets := in_front("enemies", s.reach) + in_front("bodies", s.reach)
	targets.sort_custom(func(a, b) -> bool: return a.position.dot(way) < b.position.dot(way))
	for b: RigidBody3D in in_front("gibs", s.reach): # before there are new gibs
		if b.has_meta("strung"): # half a parasite
			arena.spray(b.position, way, 0.6)
			arena.Leech.cut_loose(b, way)
	arena.rest.reaped(s.reach, way)
	for w: Node3D in in_front("warheads", s.reach):
		cuts_bomb(w)
	if holds.has("sewn"): # the scythe's blade counts whichever way the player looks
		holds.on.sewn.beaten_off()
	var healed := false
	for i in targets.size():
		if i: # in the order the blade gets there, which also spreads the work out
			await get_tree().physics_frame
		if is_instance_valid(targets[i]) and not targets[i].is_queued_for_deletion():
			var before := health
			arena.gushes = "arc"
			arena.blade = way
			cut_down(targets[i], s, normal, way)
			arena.gushes = ""
			if not healed and health > before:
				arena.play("harvest")
				healed = true

# A blade meets a warhead that lies about, and the blade sets the warhead off like a shot does (the user).
func cuts_bomb(w: Node3D) -> void:
	if w.mood not in ["lies", "held", "thrown"]:
		return
	arena.play_for_all("blade_casing", w.position)
	var sparks = arena.burst(w.position + Vector3.UP * 0.2, Color("ffd890"), 40, 0.05)
	sparks.fastest = 9
	shake = maxf(shake, 0.5)
	w.shot()

# And the warhead a zombie carries: only if the blade gets to the warhead before the blade gets to the zombie, so from behind, or when the player looks right at the warhead. Cut the zombie
# down from the front and the warhead is the player's. Returns whether the blade got to the warhead.
func cuts_load(e: Node3D, normal: Vector3) -> bool:
	if e.health <= 0 or not e.gear or e.gear.what != "bomb" or not e.gear.still_worn():
		return false
	var eye := camera.global_position
	var bomb: Vector3 = e.gear.at_rest().origin - eye
	var chest: Vector3 = e.pieces[0].mesh.global_position - eye
	var ahead := -camera.global_basis.z
	var looks := ahead.angle_to(bomb) < 0.24 and ahead.angle_to(bomb) < ahead.angle_to(chest) * 0.6
	if not looks and (bomb.length() > chest.length() or absf(Plane(normal, blade_through(e)).distance_to(eye + bomb)) > 0.7):
		return false
	arena.hud.hit_marker(false)
	arena.play_for_all("blade_chain", eye + bomb)
	shake = maxf(shake, 0.5)
	e.gear.hit(e.gear.mine[0], Vector3.ZERO, 100)
	return true

func cut_down(e, s: Dictionary, normal: Vector3, way: Vector3) -> void:
	var plane := Plane(normal, blade_through(e))
	if e.health <= 0:
		if e.rising <= 0 and e.pieces.size() < e.own + 6 and e.is_in_group("bodies"):
			arena.play("slice", null, 0.85, -5)
			e.slice(plane, way)
		return
	if e == leech or cuts_load(e, normal):
		return
	arena.hud.hit_marker(false)
	arena.play("blade_tick" if flight.how in ["leaps", "flies"] else "slice", null, randf_range(0.9, 1.1))
	arena.spray(blade_through(e), way, 2.4)
	body.speed.z -= 0.12
	kick.speed += Vector3(0.5, 0, randf_range(-0.7, 0.7))
	if e.kind in ["leech", "crow"]: # right through
		e.halve(plane.project(e.position) - e.position, normal, way, s.damage, 6.0)
		health = mini(health + s.heal, max_health)
		return
	if absf(normal.y) > 0.8 and e.clings_on(s.damage, e.CLING, true, way):
		return
	e.hurt(s.damage)
	if e.health > 0:
		e.gash(plane, way)
		return
	health = mini(health + s.heal, max_health)
	if e.rising <= 0:
		e.slice(plane, way)
	else: # still in the grave
		e.sever(1, way * 3 + Vector3.UP * 5)

# Where the blade meets a body: where the player looks, a little lower, but never past the body's edges.
func blade_through(e) -> Vector3:
	var chest: Vector3 = e.pieces[0].mesh.global_position
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var off := eye + ahead * maxf((chest - eye).dot(ahead), 0.5) - chest
	var side := Vector3(off.x, 0, off.z).limit_length(0.12)
	return chest + Vector3(side.x, clampf(off.y, -0.5, 0.5) - randf_range(0, 0.45), side.z) * e.size

# bite: by the parasite on the player's face, the only enemy that can hurt the player while the parasite is there.
func hurt(damage: int, from: Vector3, bite := false) -> void:
	if suit and not arena.over and not god and not (arena.coop and arena.coop.busy): # the iron coffin takes the damage for the player
		suit.hit(damage, from)
		return
	if arena.over or god or down or arena.coop and arena.coop.busy or not bite and (safe > 0 or not holds.can_you(Holds.HURT)):
		return
	if holds.has("throat") and holds.on.throat.catches(damage, from): # the enemy the player is holding got the damage
		return
	if edge.how and not bite:
		damage = edge.takes(damage, from)
		if damage <= 0:
			return
	damage = smith.blocks(damage, from) if not bite else damage
	if arena.collapse: # down there enemies cost the player time
		damage = arena.collapse.takes(damage, from)
	safe = HURT_DELAY
	shots.trophies = 0
	health = maxi(health - damage, 0)
	var side := to_local(from)
	arena.hud.hurt_flash(atan2(side.x, -side.z))
	shake = maxf(shake, 0.75 + damage * 0.015)
	# The hit throws the player the way the hit was going: the head and the feet, and the gun even more.
	var away := -Vector3(side.x, 0, side.z).normalized() * clampf(damage / 22.0, 0.7, 1.4)
	velocity += basis * away * 1.8
	velocity_was = velocity
	body.speed += away * 1.5 + Vector3.DOWN * 0.7
	neck.speed += Vector3(away.z * 2.0 - 0.3, -away.x * 1.3, -away.x * 1.9)
	arms.speed += away * lerpf(1.7, 0.9, heft) + Vector3.DOWN * 0.6
	wrist.speed += Vector3(away.z * 2.5 - 1.2, -away.x * 3.6, -away.x * 3.4)
	if not limbs.place.is_valid(): # what the arm only touched
		limbs.out *= 0.3
	var out_there: Dictionary = ledge.edge if ledge.over > 0.55 and not bite else {}
	ledge.let_go()
	arena.play("wounded" if bite else "gut_punch", null, 1.11 - minf(damage / 100.0, 0.31))
	if health > 0:
		arena.play("pain" if damage < 22 else "winded_hit", null, randf_range(0.87, 1.12))
		if out_there: # the player had the belly on the stone, and an enemy behind
			edge.shoved(out_there.out, "push")
		return
	if edge.how and edge.how != "falls":
		edge.lets_go()
		return
	done_for(from)

# With no health left: friends can still help the player up. Alone the game is over.
func done_for(from: Vector3) -> void:
	if last.begins(from):
		return
	if arena.coop and arena.coop.net.others():
		down = true
		lose_sodas()
		fall.knock_down(position - from)
		arena.play("down")
		return
	arena.game_over()
	if edge.how: # you're falling already
		return
	var side := to_local(from)
	var drops := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN) # onto your side
	drops.tween_property(camera, "position:y", 0.3 - EYES, 0.5)
	drops.tween_property(camera, "rotation:z", 1.1 * (1.0 if side.x > 0 else -1.0), 0.5)

# Whatever you drank is gone when you die, also if you get up again (the user). What the coffins gave you stays.
func lose_sodas() -> void:
	for id: String in Kit.Soda.sold():
		perks.erase(id)
	max_health = BASE_HEALTH
	guns.map(stock)

# A friend helped you, or the fight is over.
func get_up(with: int) -> void:
	if down:
		arena.play("help_up")
	down = false
	fall.helped_up()
	health = mini(with, max_health)
	safe = maxf(safe, 2)

