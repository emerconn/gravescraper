extends RefCounted
# The player's left hand goes bad (idea 5 of issue 84, `me.rot`). A bite into the hand that holds a zombie off, or into the arm in the mystery box, now and then goes deep. Black veins climb
# from the glove to the shoulder, and the hand wants to live alone: the hand waves at enemies, pulls the trigger, pulls the barrel aside, goes for the player's own throat, or takes a zombie by the throat. The
# hand always twitches first, V slaps the hand down, and nothing takes longer than two seconds.
# Two ways out: medicine (the cabinet of the stands), or F kept down, and the player saws the hand off with the knife. From then on the player has one hand and a bandaged stump. A long gun hangs from
# the right hand, and for a reload the gun lies across the stump (`props`, graft.gd). The hand crawls along as a small, nasty friend (lefty.gd), until medicine sews a hand on again.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Bodies := preload("res://game/bodies.gd")
const Stab := preload("res://game/stab.gd")
const Lefty := preload("res://game/lefty.gd")
const Throat := preload("res://game/throat.gd")
const FROM := 4 # floor
const ODDS := {fist = 0.14, box = 0.4} # that a bite goes deep
const RESTS := 3 # floors after medicine before the next bite can go deep
const CLIMBS := [0.0, 22.0, 60.0] # seconds until the veins are at the wrist, at the elbow and at the shoulder
const EVERY := [[15.0, 24.0], [12.0, 20.0], [8.0, 14.0]] # and how long the hand is quiet then
const TWITCH := 0.6 # seconds of warning
const DEEDS := {wave = 1.7, trigger = 1.3, barrel = 1.4, choke = 1.6} # and how long each deed takes
const LONG := 0.4 # seconds F is down until the player begins to saw
const SAWS := 2.6 # seconds until the hand is off
const STROKE := 0.36
const HURTS := 24 # in all, and never the last of the player's health
const BINDS := 2.5 # and until rags are round the stump
const RAW := 4 # what friends are told: 1 to 3 is how far the veins are, 4 is a raw stump,
const OFF := 5 # 5 a stump in rags, and 6 a hand that was sewn on

static var chance := 1.0 # suites about something else set 0, so that no bite goes deep there

var me: CharacterBody3D
var arena: Node3D:
	get: return me.arena
var how := "" # "", "bad" or "off"
var sewn := false # the hand has been off once, and the seam stays
var t := 0.0 # seconds since the bite
var quiet := 10.0 # until the hand does something
var deed := ""
var since := 0.0
var shots := 0
var cut := 0.0 # how far through the wrist, 0-1
var sawing := false
var pressed := 0.0 # seconds F has been down
var strokes := 0
var knife: Node3D
var wound: Node3D
var hand: Lefty
var healed := -9 # the floor of the last medicine
var stump := Stump.new()

# The hold of a player with one hand. The hold knows nothing of F and V, so whatever else has the player still gets both keys.
class Stump:
	func let_go() -> void:
		pass

func _init(player: CharacterBody3D) -> void:
	me = player

# What the player's arm looks like, as one number. Friends are told the same number (mate.gd).
func stage() -> int:
	return (RAW if t < BINDS else OFF) if how == "off" else reached() + 1 if how == "bad" else 6 if sewn else 0

# How far the veins are: 0 the wrist, 1 the elbow, 2 the shoulder.
func reached() -> int:
	return int(t > CLIMBS[1]) + int(t > CLIMBS[2])

# --- The bite ---

# Something has hurt the player. Only a bite into the left hand counts.
func bitten() -> void:
	var where := "fist" if me.limbs.on == "zombie" and me.limbs.landed else "box" if me.holds.has("jaws") else ""
	if where and how == "" and arena.wave >= FROM and arena.wave >= healed + RESTS and not me.graft.worn() and not arena.collapse and randf() < ODDS[where] * chance:
		goes_bad()

func goes_bad() -> void:
	how = "bad"
	t = 0.0
	cut = 0.0
	quiet = 9.0
	shows()
	arena.hud.announce("SOMETHING GOT INTO YOUR HAND")
	arena.play("vein_pull")
	me.wrist.speed += Vector3(2, 2.5, -3)

# Medicine. In the stump goes a new hand: the old one if the old hand is still about.
func heals() -> void:
	if how == "":
		return
	sewn = sewn or how == "off"
	arena.hud.announce("YOUR HAND IS SEWN ON" if how == "off" else "YOUR HAND IS QUIET")
	how = ""
	healed = arena.wave
	ends_deed()
	if me.holds.has("handless"):
		me.holds.end("handless")
		me.limbs.lets_go()
	if is_instance_valid(hand):
		hand.goes_home()
	hand = null
	hides(false)
	shows()

func shows() -> void:
	dress(me.limbs, stage())

# --- What the hand does ---

func step(delta: float) -> void:
	if how == "":
		return
	t += delta
	if how == "off":
		if stage() != me.limbs.get_meta("rot", 0):
			shows()
			arena.play("bandage", null, 1.24)
		if not me.holds.has("handless") and me.holds.free_for("handless"):
			me.holds.take("handless", stump)
		return
	if stage() != me.limbs.get_meta("rot", 0):
		shows()
		me.rattle(0.2)
		arena.play("vein_pull", null, 1.16)
	if me.graft.worn() or arena.over or me.down: # a dead brute's arm over the hand keeps the hand quiet
		return
	saws(delta)
	if sawing:
		return
	if deed:
		since += delta
		does_deed(delta)
		return
	quiet -= delta
	if quiet < TWITCH and me.holds.now().is_empty() and me.reloading <= 0:
		if quiet + delta >= TWITCH:
			arena.play("glove_spasm")
		me.wrist.speed += Vector3(randfn(0, 0.5), randfn(0, 0.7), randfn(0, 0.9))
		me.arms.speed += Vector3(randfn(0, 0.12), randfn(0, 0.12), 0)
	if quiet <= 0:
		begins(pick())

# What the hand feels like doing.
func pick() -> String:
	var all := ["wave"]
	if me.weapon().ammo > 0 and me.weapon().stats.mag:
		all.append_array(["trigger", "barrel"])
	if me.health > 30:
		all.append("choke")
	return all.pick_random()

func begins(what: String) -> void:
	quiet = randf_range(EVERY[reached()][0], EVERY[reached()][1])
	if not me.holds.now().is_empty() or me.reloading > 0 or me.dash > 0.3 or not me.is_on_floor(): # the hand has something else to do, and tries again soon
		quiet = 2.0
		return
	var prey: Node3D = me.grabs.find_throat()
	if prey and randf() < 0.5: # not every wish of the hand is a bad wish
		Throat.new(me, prey)
		return
	if not me.holds.take("bad", self):
		return
	deed = what
	since = 0.0
	shots = 0
	me.limbs.hold_on(place, "open" if deed == "wave" else "fist")
	arena.play("slip_grip")
	if deed == "wave":
		for e: Node3D in arena.near(me.position, 22.0).slice(0, 3): # and enemies like being waved at
			if e.kind in Arena.Enemy.COMMON:
				e.pacing = 1.7
				e.pacing_left = 4.0

func does_deed(delta: float) -> void:
	match deed:
		"trigger":
			if since > 0.45 and shots < 3 and me.cooldown <= 0 and me.weapon().ammo > 0:
				shots += 1
				me.click = me.CLICK
		"barrel":
			if since > 0.25:
				me.wrist.speed += Vector3(-6, 34, 4) * delta
				me.arms.speed += Vector3(-9, -3, 0) * delta
		"choke":
			if since > 0.35:
				me.neck.speed += Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 4)) * delta * 4
				me.stamina = maxf(me.stamina - delta * 0.35, 0)
				if int(since / 0.5) > shots:
					shots += 1
					me.health = maxi(me.health - 3, 5)
					arena.play("throat_lock")
	if since > DEEDS[deed]:
		ends_deed()

func ends_deed() -> void:
	if deed:
		deed = ""
		me.limbs.lets_go()
		me.holds.end("bad")

# For holds.gd: something stronger wants the hand.
func let_go() -> void:
	if sawing:
		stops_sawing()
	ends_deed()

func still() -> bool:
	return deed != "" or sawing

# V slaps the hand with the gun.
func hit() -> bool:
	if not deed:
		return false
	arena.hud.learn.call("slapped hand")
	arena.play("glove_smack")
	me.kick.speed += Vector3(-1.2, 2.0, 1)
	me.rattle(0.3)
	arena.burst(me.limbs.palm.global_position, Arena.BLOOD, 8, 0.03).fastest = 2
	quiet += 4.0
	ends_deed()
	return true

func says() -> String:
	return "[V] Slap the hand down" if deed and arena.hud.learnt("slapped hand") < 4 else ""

# Where the hand is meanwhile.
func place() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var e := smoothstep(0, 0.3, since)
	match deed:
		"wave":
			var swing := sin(since * 11) * 0.45
			return me.limbs.facing_point(eyes * Vector3(-0.27 + swing * 0.07, lerpf(-0.3, 0.04, e), -0.58), -eyes.basis.z, eyes.basis * Vector3(swing, 1, -0.1).normalized())
		"trigger":
			var grip: Node3D = me.hands[0].get_node("right")
			return me.limbs.clenched((eyes * Vector3(-0.2, -0.3, -0.5)).lerp(grip.global_position + eyes.basis * Vector3(-0.03, 0.02, -0.03), e), eyes.basis * Vector3(0.6, 0.1, -0.8))
		"barrel":
			return me.limbs.clenched((eyes * Vector3(-0.2, -0.3, -0.5)).lerp(me.gun.global_transform * (me.flash_mesh.position * Vector3(1, 1, 0.6)) - eyes.basis.x * 0.02, e), eyes.basis * Vector3(0.5, 0.2, -0.8))
	var shiver := Vector3(randfn(0, 0.004), randfn(0, 0.004), 0)
	return Transform3D(eyes.basis * Basis(Vector3.RIGHT, 2.2), eyes * (Vector3(-0.3, -0.35, -0.45).lerp(Vector3(-0.04, -0.125, -0.27), e) + shiver))

# --- The saw ---

# F kept down, with nothing there that F would take. Let go, and the player stops. What is cut stays cut.
func saws(delta: float) -> void:
	var f: bool = Input.is_action_pressed("use")
	if not sawing:
		pressed = pressed + delta if f and me.grabs.what == "" and me.holds.now().is_empty() else 0.0
		if pressed > LONG and me.holds.take("sawing", self):
			sawing = true
			me.reloading = 0
			Armory.fists(me)
			knife = Stab.blade()
			me.grabbing[0].get_child(0).add_child(knife)
			arena.play("saw_draw")
		return
	pressed = pressed + delta if f else 0.0
	if not f:
		stops_sawing()
		return
	if pressed < LONG + 0.35: # the knife goes to the wrist first
		return
	cut += delta / SAWS
	if not is_instance_valid(wound):
		wound = Bodies.prop("sawn", [["8a1410", Vector3(0.078, 0.078, 0.018), Vector3.ZERO], ["5a0606", Vector3(0.07, 0.084, 0.03), Vector3.ZERO]])
		wound.set_meta("rot", true)
		wound.position.z = 0.142
		me.limbs.arms[1][1].add_child(wound)
	wound.scale = Vector3(1, 1, 0.3 + cut * 1.4)
	var n := int((pressed - LONG - 0.35) / STROKE)
	if n != strokes:
		strokes = n
		var wrist: Vector3 = me.grabbing[1].global_transform * (me.limbs.grip_of(me.grabbing[1]).get_meta("wrist") as Vector3)
		wells(wrist, 24 + int(cut * 36))
		me.health = maxi(me.health - HURTS / int(SAWS / STROKE), 5)
		me.neck.speed += Vector3(randf_range(0.8, 1.8), randf_range(-1, 1), randf_range(-1.5, 1.5))
		me.rattle(0.28 + cut * 0.2)
		arena.play("saw_cloth" if cut < 0.31 else "saw_flesh" if cut < 0.68 else "saw_bone", null, 0.83 + cut * 0.39 + 0.075 * (n % 2), -2 + 5 * cut)
		if n % 3 == 0:
			arena.play("pain", null, randf_range(0.8, 1.0))
	if cut >= 1:
		comes_off()

# Right before the player's eyes an ordinary spray would fill the whole view.
func wells(at: Vector3, many: int) -> void:
	var drops = arena.burst(at, Color("7a0808"), many, 0.012)
	drops.shine = 0.4
	drops.direction = me.camera.global_basis * Vector3(0.2, 0.7, -0.6)
	drops.spread = 40
	drops.slowest = 0.4
	drops.fastest = 1.9
	arena.stains.drip(at, 0.3)

func stops_sawing() -> void:
	sawing = false
	strokes = 0
	knife = null
	Arena.rid_all(me.grabbing)
	me.holds.end("sawing")
	me.drawn = 0

# The hand falls, lies still for a moment, turns over, and walks.
func comes_off() -> void:
	var at: Transform3D = me.grabbing[1].global_transform.orthonormalized()
	stops_sawing()
	pressed = 0.0
	arena.hud.learn.call("sawn")
	arena.hud.announce("THE HAND IS OFF")
	arena.play("last_sinew")
	arena.play("sawn_gasp")
	wells(at.origin, 60)
	arena.spray(at.origin + me.camera.global_basis * Vector3(0.1, -0.1, -0.9), (me.camera.global_basis * Vector3(0.2, 0.3, -1)).normalized(), 1.6)
	me.rattle(1.0)
	me.neck.speed += Vector3(3.5, -1.5, 2)
	falls_off(at.origin, me.velocity + me.camera.global_basis * Vector3(0.5, 1.2, -1.6))

func falls_off(at: Vector3, speed: Vector3) -> void:
	how = "off"
	t = 0.0
	shows()
	hand = Lefty.new(me, at, speed)
	arena.game.add_child(hand)
	me.holds.take("handless", stump)
	me.limbs.hold_on(rests, "fist")

# --- With one hand ---

# A long gun lies across the stump for a reload, and the right hand does what both hands did.
func props() -> bool:
	return how == "off" and me.holds.has("handless")

# Where the stump is: before the chest, along with the player's steps.
func rests() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	var lies: float = smoothstep(0, 1, me.graft.braced)
	var spot := Vector3(-0.27, -0.24, -0.5).lerp(Vector3(-0.08, -0.25, -0.5), lies)
	spot += me.arms.at + me.shove.at * 0.4 + me.PUMPS * me.pumps() * 0.8 * smoothstep(0, 1, me.dash)
	return me.limbs.clenched(eyes * me.fall.wards(spot), (eyes.basis * Vector3(0.45 + lies * 0.4, 0.25, -0.8)).normalized())

# Every frame, once the arms are where the arms belong: no glove on a stump. And the pose of the two fists while the player saws.
func draws() -> void:
	if how == "off":
		if me.holds.has("handless") and not me.limbs.place.is_valid():
			me.limbs.hold_on(rests, "fist")
		hides(true)

func hides(yes: bool) -> void:
	var all: Array = [me.limbs.palm] + ([me.hands[0].get_node_or_null("left")] if me.hands else []) + me.grabbing.slice(1)
	for h: Variant in all:
		for grip: Node3D in h.get_children() if h else []:
			for glove: Node in grip.get_children():
				if glove is MeshInstance3D and not (h != me.limbs.palm and grip.name not in ["rest", "busy"]):
					glove.visible = not yes

func poses() -> void:
	if not sawing or me.grabbing.size() < 2:
		return
	var comes := smoothstep(0, 1, clampf((pressed - LONG) / 0.35, 0, 1))
	var u := sin((pressed - LONG - 0.35) / STROKE * PI) if pressed > LONG + 0.35 else 0.0
	var left: Node3D = me.grabbing[1]
	var right: Node3D = me.grabbing[0]
	left.position = Vector3(-0.3, -0.7, -0.3).lerp(Vector3(-0.07, 0.0, -0.5) + Vector3(randfn(0, 0.002), randfn(0, 0.002), 0), comes)
	left.rotation = Vector3(0.95, -0.35, 0.0) # up, so that the player sees the wrist and the blade across the wrist
	var wrist: Vector3 = left.transform * (me.limbs.grip_of(left).get_meta("wrist") as Vector3)
	var blade := Vector3(-1, 0.06, -0.25).normalized()
	right.basis = Basis.looking_at(blade, Vector3(0, 1, 0.4)) * Basis.looking_at(Stab.EDGE, Vector3.UP).inverse()
	right.position = Vector3(0.3, -0.7, -0.3).lerp(wrist - blade * (0.17 + 0.05 * u) + Vector3(0, -0.005, 0.05 - cut * 0.045), comes)

# --- What the arm looks like ---

# Black veins that break through the cloth, or a bandaged stump. For the player's own arm and for a friend's.
static func dress(limbs: Node3D, much: int) -> void:
	if limbs.get_meta("rot", 0) == much:
		return
	limbs.set_meta("rot", much)
	var fore: MeshInstance3D = limbs.arms[1][1]
	var upper: MeshInstance3D = limbs.arms[1][0]
	for old: Node in fore.get_children() + upper.get_children():
		if old.has_meta("rot"):
			old.free()
	var wears := []
	if much in [1, 2, 3]:
		wears = [[fore, "veins_low", veins(0.034, -0.02, 0.15, 1)]]
		if much > 1:
			wears.append([fore, "veins_high", veins(0.034, -0.15, -0.02, 2)])
		if much > 2:
			wears.append([upper, "veins_top", veins(0.041, -0.16, 0.165, 3)])
	elif much == RAW:
		wears = [[fore, "raw", [["8a1410", Vector3(0.07, 0.07, 0.03), Vector3(0, 0, 0.15)], ["6e0606", Vector3(0.056, 0.05, 0.03), Vector3(0.004, 0.002, 0.168)], ["d8cdb0", Vector3(0.018, 0.02, 0.06), Vector3(-0.012, 0.006, 0.18)],
			["d8cdb0", Vector3(0.013, 0.013, 0.045), Vector3(0.014, -0.004, 0.178)], ["8a1410", Vector3(0.016, 0.06, 0.012), Vector3(0.016, -0.045, 0.158), Vector3(0.3, 0, 0.2)], ["8a1410", Vector3(0.012, 0.045, 0.012), Vector3(-0.022, -0.04, 0.15), Vector3(0.2, 0, -0.2)]]]]
	elif much == OFF:
		wears = [[fore, "stump", bandage()]]
	elif much == 6:
		wears = [[fore, "seam", seam()]]
	for w: Array in wears:
		var m := Bodies.prop(w[1], w[2])
		m.set_meta("rot", true)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w[0].add_child(m)
	Arena.show_in_the_dark(fore)
	Arena.show_in_the_dark(upper)

# Lines that wind along a sleeve, with twigs. wide: how far the cloth is from the middle.
static func veins(wide: float, from: float, to: float, salt: int) -> Array:
	var all := []
	for side in 4:
		var out := Vector3.RIGHT.rotated(Vector3.BACK, side * PI / 2 + 0.3)
		var flat := Vector3(signf(out.x), 0, 0) if absf(out.x) > absf(out.y) else Vector3(0, signf(out.y), 0)
		var aside := Vector3.BACK.cross(flat)
		var many := int((to - from) / 0.024)
		for k in many:
			var z := from + (k + 0.5) * 0.024
			var off := sin(k * 0.9 + side * 2 + salt) * wide * 0.55
			var turn := cos(k * 0.9 + side * 2 + salt) * 0.6
			all.append(["0c0510" if k % 3 else "2a0a20", Vector3(0.0, 0.0, 0.03) + aside.abs() * 0.009 + flat.abs() * 0.007, flat * (wide + 0.001) + aside * off + Vector3(0, 0, z), flat * turn])
			if (k + side + salt) % 4 == 0:
				all.append(["0c0510", Vector3(0.0, 0.0, 0.006) + aside.abs() * wide * 0.8 + flat.abs() * 0.006, flat * (wide + 0.001) + aside * (off + wide * 0.35 * (1 if k % 2 else -1)) + Vector3(0, 0, z), flat * 0.5])
	return all

# Rags round and round, tied with a belt, and the blood that comes through.
static func bandage() -> Array:
	var all := []
	for k in 6:
		all.append([["cfc4a8", "b8ab8c", "a89a7a"][k % 3], Vector3(0.084 - k * 0.003, 0.084 - k * 0.003, 0.02), Vector3(0, 0, 0.085 + k * 0.0165), Vector3(0.08 * sin(k * 2.0), 0.07 * cos(k * 3.0), k * 0.25)])
	all.append(["8a1410", Vector3(0.05, 0.05, 0.012), Vector3(0.006, -0.004, 0.183), Vector3(0, 0, 0.4)])
	all.append(["6e0606", Vector3(0.03, 0.09, 0.03), Vector3(0.01, -0.002, 0.15)])
	all.append(["3a2414", Vector3(0.092, 0.092, 0.016), Vector3(0, 0, 0.07)])
	all.append(["9a8a4a", Vector3(0.024, 0.02, 0.022), Vector3(0, 0.048, 0.07)])
	all.append(["b8ab8c", Vector3(0.016, 0.07, 0.006), Vector3(0.03, -0.06, 0.12), Vector3(0, 0, 0.3)])
	return all

static func seam() -> Array:
	var all := [["6a1a18", Vector3(0.074, 0.074, 0.006), Vector3(0, 0, 0.128)]]
	for k in 12:
		var a := k * TAU / 12
		all.append(["0e0a08", Vector3(0.007, 0.007, 0.03), Vector3(clampf(cos(a) * 0.05, -0.037, 0.037), clampf(sin(a) * 0.05, -0.037, 0.037), 0.128), Vector3(0, 0, 0.2 * (k % 2))])
	return all
