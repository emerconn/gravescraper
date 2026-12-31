extends RefCounted
# The nozzle of a fire hose (hose.gd) in both hands of the player. The trigger opens the valve, the water pushes the player back, harder without a floor under the boots, and the hose
# holds the player back when the hose ends. F lets go, and with the water on the hose thrashes about for a moment.
# A hold like any other (`hose` in holds.gd), with the gun away.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const FLAT := Vector3(1, 0, 1)
const HELD := Vector3(0.13, -0.225, -0.5) # where the grip is, as the player's eyes see the grip
const BACK := {floor = 13.0, air = 17.0, kick = 2.6} # m/s² that the water pushes the player back, and m/s in the moment when the valve opens
const COMES := 0.34 # seconds from the box into the hands
const TEACHES := 3

var me: CharacterBody3D
var arena: Node3D
var reel: RefCounted # which hose, or null
var look: Node3D
var at := Transform3D() # where the nozzle is, in the world
var from := Transform3D()
var open := false
var t := 0.0
var swing: RefCounted # the weight of nozzle and hose on the arms
var jerked := 0.0 # seconds since the hose last held the player back
var over: bool:
	get: return reel == null

func _init(player: CharacterBody3D) -> void:
	me = player
	swing = me.Spring.new(140, 12)

# F, before the box or before a nozzle on the floor.
func takes(r: RefCounted) -> void:
	arena = me.arena
	if r.who != null or not me.holds.take("hose", self):
		return
	arena.hose.breaks(r)
	reel = r
	r.who = me
	r.whips = 0.0
	from = r.end
	at = from
	t = 0.0
	open = false
	swing.at = Vector3.ZERO
	swing.speed = Vector3.ZERO
	me.reloading = 0
	me.held_for = 0
	look = arena.hose.nozzle_model()
	look.top_level = true
	arena.game.add_child(look)
	look.global_transform = from
	Armory.fists(me)
	me.body.speed += Vector3(0, -0.4, -0.8)
	me.rattle(0.3)
	arena.play("cloth_grab", null, 0.8)
	arena.hud.learn.call("hose")
	arena.hose.tell(["take", arena.hose.reels.find(r)])

# --- For holds.gd ---

func still() -> bool:
	return is_instance_valid(look) and reel != null and not me.down

func use() -> void:
	if t > 0.25:
		me.holds.drop("hose")

func let_go() -> void:
	if not reel:
		return
	var r := reel
	reel = null
	r.who = null
	r.end = at
	r.whips = arena.hose.WHIPS if r.press > 0.4 else 0.0
	open = false
	me.holds.end("hose")
	me.near.takes_off()
	Arena.rid_all(me.grabbing)
	me.grabbing.clear()
	Arena.rid(look)
	look = null
	me.drawn = 0.0 # the gun comes up again
	arena.play("clack", at.origin, 0.8)
	arena.hose.tell(["drop", arena.hose.reels.find(r), at.origin, at.basis.get_euler(), r.whips])

func says() -> String:
	if reel.tight > 0.004:
		return "The hose ends here"
	if reel.fell:
		return "No water any more: the wall is gone   [F] Let go"
	return "[CLICK] Water   [F] Let go" if arena.hud.learnt("hose") <= TEACHES else ""

# --- Every step ---

func step(delta: float) -> void:
	jerked += delta
	if not reel:
		return
	t += delta
	open = Input.is_action_pressed("shoot") and t > COMES * 0.8 and not arena.over
	var press: float = reel.press
	var out: Vector3 = -me.camera.global_basis.z
	var by: Vector3 = me.basis.inverse() * (me.velocity - me.velocity_was)
	swing.speed -= by * Vector3(0.12, 0.05, 0.12)
	if press > 0:
		var grounded := me.is_on_floor()
		if press < 0.2 and open: # the valve has just opened
			me.velocity -= out * FLAT * BACK.kick * delta * 12
			swing.speed.z += 9.0 * delta
			me.body.speed.z += 5.0 * delta
		me.velocity -= out * (FLAT if grounded else Vector3.ONE) * (BACK.floor if grounded else BACK.air) * press * delta
		me.edge.yours() # never over the edge by the player's own water
		swing.speed += Vector3(randfn(0, 0.22), randfn(0, 0.22), randf_range(0.05, 0.3)) * press
		me.rattle(0.2 * press)
		me.neck.speed += Vector3(randfn(0, 0.05), 0, randfn(0, 0.05)) * press
		me.stamina = maxf(me.stamina - delta * 0.05 * press, 0.05)
	swing.step(Vector3(0, -0.012 * sin(me.bob * 2) * me.pace, 0.03 * press), delta)
	swing.at = swing.at.limit_length(0.12)
	if reel.tight > 0:
		holds_back()

# The hose has an end, and holds the player there: first with a jerk.
func holds_back() -> void:
	var pulls: Vector3 = (reel.points[-4] - me.position) * FLAT
	if pulls.length() < 0.05:
		return
	pulls = pulls.normalized()
	var away := -me.velocity.dot(pulls)
	if away > 0:
		me.velocity += pulls * away
		if away > 2.0 and jerked > 0.8:
			jerked = 0.0
			me.body.speed += me.basis.inverse() * pulls * away * 0.5
			me.neck.speed.x -= 1.2
			me.arms.speed += me.basis.inverse() * pulls * 1.2
			arena.play("rope_scrape", null, 0.8)
	me.velocity += pulls * maxf(minf(reel.tight * 40.0, 0.8) - me.velocity.dot(pulls), 0) # slowly back, never faster: as a force the pull added up and threw the player
	me.edge.yours()

# Every frame, before the arms are drawn.
func show_at(_base: Vector3, _delta: float) -> void:
	if not is_instance_valid(look):
		return
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var out: Vector3 = HELD + swing.at + me.arms.at + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.3
	var tilt := Vector3(me.wrist.at.x * 0.5 + swing.at.z * 0.6 + 0.02, 0.05 + me.wrist.at.y * 0.5, me.wrist.at.z * 0.5)
	at = Transform3D(eyes.basis * Basis.from_euler(tilt), eyes * me.fall.wards(out))
	if t < COMES:
		at = from.interpolate_with(at, smoothstep(0, COMES, t))
	look.global_transform = at
	if me.grabbing.size() > 1:
		var here: Transform3D = me.camera.global_transform.affine_inverse() * at
		for i in 2: # the right hand behind at the grip, the left hand under the barrel
			var h: Node3D = me.grabbing[i]
			h.position = here * (Vector3(0.015, -0.015, 0.07) if i == 0 else Vector3(-0.02, -0.035, -0.15))
			h.rotation = Vector3(0.25, 0.1 - 0.35 * i, 0.2 - 0.7 * i)

# [which of LOOSE in mate.gd, which hose and whether the valve is open, where], for the player's friends.
func seen() -> Array:
	return ["nozzle", arena.hose.reels.find(reel) << 1 | int(open), look]
