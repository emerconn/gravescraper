extends RefCounted
# Standard attachments (issue 43): parts that go on every ordinary gun, one part for each place on the gun, on top of the special attachment that only
# that gun has (fits.gd). The workbench by the stairs sells the parts for the gun in the player's hands (shop.gd). Parts stay on through
# Pack-a-Punch. Where a part sits is worked out from the boxes of the gun (`spots`), so a new gun needs nothing here.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Armory := preload("res://game/armory.gd")
# place: a gun has one part in each place. times: numbers of the gun that the part multiplies.
const ALL := {
	torch = {place = "rail", name = "FLASHLIGHT", what = "lights up the dark where the gun points", price = 600},
	laser = {place = "rail", name = "LASER", what = "a red dot where your shots go, straighter from the hip", price = 800, times = {spread = 0.65}},
	foregrip = {place = "grip", name = "FOREGRIP", what = "the gun kicks a third less", price = 700, times = {kick = 0.65}},
	brake = {place = "muzzle", name = "MUZZLE BRAKE", what = "long bursts stay together, less kick", price = 900, times = {bloom = 0.6, kick = 0.85}},
	choked = {place = "muzzle", name = "LONG BARREL", what = "each shot hits a fifth harder", price = 1200, times = {damage = 1.2}},
	drum = {place = "mag", name = "BIG MAGAZINE", what = "half as many rounds again, slower to change", price = 1000, times = {mag = 1.5, reload = 1.2}},
	quick = {place = "mag", name = "QUICK MAGAZINE", what = "reloading takes a third less time", price = 900, times = {reload = 0.67}},
}
const ORDINARY := ["pistol", "sawed_off", "smg", "revolver", "rifle", "nail_gun", "minigun", "crossbow"]
const DARK := "23282c"
const STEEL := "5a636a"

var me: CharacterBody3D
var lamp: SpotLight3D
var beam: MeshInstance3D
var dot: MeshInstance3D
var laser: Node3D

func _init(player: CharacterBody3D) -> void:
	me = player

# --- What goes on what ---

static func fits_on(id: String, part: String) -> bool:
	if id not in ORDINARY:
		return false
	match ALL[part].place:
		"mag": return Armory.MODELS[id].parts.any(func(p: Array) -> bool: return p.size() > 3 and p[3] == "mag") and Guns.ALL[id].mag > 1
		"muzzle": return id != "crossbow"
	return true

static func alter(stats: Dictionary, parts: Dictionary) -> void:
	for place: String in parts:
		stats.muzzle -= {brake = 0.07, choked = 0.16}.get(parts[place], 0.0) # the fire comes out at the end of the part
		var times: Dictionary = ALL[parts[place]].get("times", {})
		for key: String in times:
			if key == "kick":
				stats.kick = stats.get("kick", 1.0) * times.kick
			elif stats.get(key, 0) and not (key == "mag" and stats.has("heat")): # a gun that never runs out needs no more rounds
				stats[key] = int(stats[key] * times[key]) if stats[key] is int else stats[key] * times[key]

# --- What a part looks like ---

# Boxes of a part around the middle of the part, the gun's muzzle towards -Z: [size, middle, colour, turn]. A colour with "!" is a light.
static func boxes(part: String, id := "") -> Array:
	if id and ALL[part].place == "mag" and beside(id): # no magazine that could be bigger, so spare rounds in a holder on the gun's left side
		var red := part == "quick"
		var all := [[Vector3(0.008, 0.05, 0.1), Vector3.ZERO, "8c1d12" if red else DARK], [Vector3(0.022, 0.01, 0.104), Vector3(-0.008, -0.004, 0), STEEL]]
		for k in 3 if red else 5:
			all.append([Vector3(0.015, 0.046, 0.015), Vector3(-0.011, 0.002, (k - (1 if red else 2)) * (0.03 if red else 0.02)), "a8742c" if id == "revolver" else "8c1d12" if not red else "b8892f"])
			all.append([Vector3(0.016, 0.012, 0.016), Vector3(-0.011, -0.023, (k - (1 if red else 2)) * (0.03 if red else 0.02)), "c89a3c"])
		return all
	match part:
		"torch": return [[Vector3(0.03, 0.03, 0.1), Vector3.ZERO, DARK], [Vector3(0.038, 0.038, 0.03), Vector3(0, 0, -0.055), STEEL], [Vector3(0.028, 0.028, 0.006), Vector3(0, 0, -0.072), "!fff2d0"], [Vector3(0.012, 0.012, 0.02), Vector3(0, 0.02, 0.02), "8c1d12"], [Vector3(0.034, 0.034, 0.01), Vector3(0, 0, 0.03), STEEL]]
		"laser": return [[Vector3(0.026, 0.03, 0.07), Vector3.ZERO, DARK], [Vector3(0.03, 0.01, 0.05), Vector3(0, 0.016, 0), STEEL], [Vector3(0.012, 0.012, 0.008), Vector3(0, 0, -0.038), "!ff2a1a"], [Vector3(0.008, 0.008, 0.012), Vector3(0, 0.022, 0.012), "!ff2a1a"]]
		"foregrip": return [[Vector3(0.034, 0.018, 0.075), Vector3(0, 0.0, 0), STEEL], [Vector3(0.03, 0.095, 0.036), Vector3(0, -0.052, 0.006), DARK, Vector3(-0.22, 0, 0)], [Vector3(0.034, 0.014, 0.04), Vector3(0, -0.075, 0.011), "151719", Vector3(-0.22, 0, 0)], [Vector3(0.034, 0.014, 0.04), Vector3(0, -0.045, 0.004), "151719", Vector3(-0.22, 0, 0)], [Vector3(0.034, 0.014, 0.044), Vector3(0, -0.1, 0.017), STEEL, Vector3(-0.22, 0, 0)]]
		"brake": return [[Vector3(0.044, 0.044, 0.09), Vector3(0, 0, -0.03), STEEL], [Vector3(0.05, 0.02, 0.012), Vector3(0, 0, -0.01), "101214"], [Vector3(0.05, 0.02, 0.012), Vector3(0, 0, -0.034), "101214"], [Vector3(0.05, 0.02, 0.012), Vector3(0, 0, -0.058), "101214"], [Vector3(0.024, 0.024, 0.004), Vector3(0, 0, -0.077), "050506"]]
		"choked": return [[Vector3(0.034, 0.034, 0.17), Vector3(0, 0, -0.075), DARK], [Vector3(0.042, 0.042, 0.02), Vector3(0, 0, 0.0), STEEL], [Vector3(0.042, 0.042, 0.024), Vector3(0, 0, -0.155), STEEL], [Vector3(0.022, 0.022, 0.004), Vector3(0, 0, -0.169), "050506"]]
		"drum": return [[Vector3(0.04, 0.11, 0.062), Vector3(0, -0.05, 0), DARK], [Vector3(0.044, 0.014, 0.066), Vector3(0, -0.02, 0), STEEL], [Vector3(0.044, 0.014, 0.066), Vector3(0, -0.06, 0), STEEL], [Vector3(0.046, 0.018, 0.068), Vector3(0, -0.105, 0), "8a6a2c"]]
		"quick": return [[Vector3(0.042, 0.02, 0.06), Vector3(0, -0.006, 0), "8c1d12"], [Vector3(0.012, 0.05, 0.05), Vector3(0, -0.035, 0), "8c1d12"], [Vector3(0.036, 0.012, 0.05), Vector3(0, -0.062, 0), STEEL]]
	return []

# id: for which gun, because on some guns a part looks different.
static func model(part: String, id := "") -> Node3D:
	var root := Node3D.new()
	root.name = part
	var all := []
	for b: Array in boxes(part, id):
		var ink := Arena.glow(Color(b[2].substr(1)), 2.5) if b[2].begins_with("!") else Arena.matte(Color(b[2]))
		all.append([Transform3D(Basis.from_euler(b[3]) if b.size() > 3 else Basis.IDENTITY, b[1]), b[0], ink])
	Arena.batch(root, all)
	return root

# Where the parts of each place sit on a gun, from the boxes the gun is made of: in the middle of the barrel's end, on the barrel's left side, under
# the barrel just before the player's left hand, and under the magazine.
static func spots(id: String) -> Dictionary:
	var parts: Array = Armory.MODELS[id].parts
	var muzzle := 0.0 # the front end of the blocks. The number in guns.gd is where the fire comes out, which may be further on
	for p: Array in parts:
		if absf(p[2].x) < 0.05 and p[2].y > -0.03 and p[2].y < 0.075:
			muzzle = minf(muzzle, p[2].z - p[1].z / 2)
	var barrel := AABB()
	for p: Array in parts:
		var box := AABB(p[2] - p[1] / 2, p[1])
		if absf(p[2].x) < 0.06 and box.position.z < muzzle * 0.62 + 0.02 and box.end.z > muzzle * 0.62 - 0.02:
			barrel = box if not barrel.size else barrel.merge(box)
	var tip := AABB()
	for p: Array in parts:
		var box := AABB(p[2] - p[1] / 2, p[1])
		if absf(p[2].x) < 0.05 and box.position.z < muzzle + 0.012 and p[2].y > -0.03 and p[2].y < 0.075:
			tip = box if not tip.size else tip.merge(box)
	var middle := tip.get_center() if tip.size else Vector3(0, 0.02, muzzle)
	return {
		muzzle = Vector3(middle.x, clampf(middle.y, -0.03, 0.05), muzzle - 0.005),
		rail = Vector3(barrel.position.x - 0.017, barrel.get_center().y, muzzle * 0.62),
		grip = Vector3(0, barrel.position.y - 0.006, muzzle * 0.72),
		mag = seat_of_mag(id).origin}

# How a part sits on that gun.
static func seat(id: String, part: String) -> Transform3D:
	var place: String = ALL[part].place
	return seat_of_mag(id) if place == "mag" else Transform3D(Basis.IDENTITY, spots(id)[place])

# The lowest block of the gun's magazine, or an empty list.
static func foot_of_mag(id: String) -> Array:
	var foot := []
	for p: Array in Armory.MODELS[id].parts:
		if p.size() > 3 and p[3] == "mag" and (not foot or p[2].y - p[1].y / 2 < foot[2].y - foot[1].y / 2):
			foot = p
	return foot

# A gun with no magazine under the gun: the revolver and the sawed-off.
static func beside(id: String) -> bool:
	var foot := foot_of_mag(id)
	return not foot or foot[2].y - foot[1].y / 2 > -0.1

# A bigger magazine goes on where the gun's magazine ends, with the same slant and as thick as that magazine (the user: straight down from the slanted grip of
# the pistol looked wrong).
static func seat_of_mag(id: String) -> Transform3D:
	var foot := foot_of_mag(id)
	if beside(id):
		var side := 0.0
		for p: Array in Armory.MODELS[id].parts: # the left side of what is behind the barrel
			if absf(p[2].x) < 0.06 and p[2].z - p[1].z / 2 < -0.03 and p[2].z + p[1].z / 2 > -0.03 and absf(p[2].y) < 0.05:
				side = minf(side, p[2].x - p[1].x / 2)
		return Transform3D(Basis.IDENTITY, Vector3(side - 0.004, 0.01, -0.03))
	var turn := Basis.from_euler(foot[4]) if foot.size() > 4 else Basis.IDENTITY
	var body: Array = foot
	for p: Array in Armory.MODELS[id].parts: # the longest block with that slant
		if p.size() > 3 and p[3] == "mag" and p[1].y > body[1].y and (Basis.from_euler(p[4]) if p.size() > 4 else Basis.IDENTITY).is_equal_approx(turn):
			body = p
	return Transform3D(turn.scaled_local(Vector3((body[1].x + 0.004) / 0.04, 1, (body[1].z + 0.004) / 0.062)), foot[2] + turn * Vector3(0, 0.012 - foot[1].y / 2, 0))

# --- On the gun in the player's hands ---

static func put_on(gun: Node3D, id: String, parts: Dictionary) -> void:
	var at := spots(id)
	for place: String in parts:
		var part := model(parts[place], id)
		var on: Node3D = gun.get_node_or_null("mag") if place == "mag" and not beside(id) else null
		part.transform = seat(id, parts[place]).translated(-on.position if on else Vector3.ZERO)
		(on if on else gun).add_child(part)
		if place == "grip" and gun.has_node("left") and gun.get_node("left").has_node("rest"): # the player's left hand closes round the foregrip (the user), on every gun
			var left: Node3D = gun.get_node("left")
			left.set_meta("foregrip", at.grip + Vector3(0, -0.055, 0.008))
			left.position = left.get_meta("foregrip")
			var usual := left.get_node("rest")
			left.remove_child(usual)
			usual.free()
			Armory.shape(left, "fist", -1, Vector2(0.024, 0))

# The gun in the player's hands is a new model. Puts the parts on, and lights the lamp.
func wear() -> void:
	for old: Node in [lamp, beam, dot]:
		if is_instance_valid(old):
			old.queue_free()
	lamp = null
	beam = null
	dot = null
	laser = null
	var g: Dictionary = me.weapon()
	var parts: Dictionary = g.get("extras", {})
	if not parts:
		return
	if g.stats.has("dual"): # with a pistol in each hand no hand is left for a foregrip
		parts = parts.duplicate()
		parts.erase("grip")
	for gun: Node3D in me.hands:
		put_on(gun, g.id, parts)
	match parts.get("rail", ""):
		"torch":
			lamp = SpotLight3D.new()
			lamp.light_color = Color("fff0d2")
			lamp.light_energy = 7.0
			lamp.spot_range = 30.0
			lamp.spot_angle = 25.0
			lamp.spot_attenuation = 0.7
			lamp.spot_angle_attenuation = 0.8
			lamp.light_specular = 0.4
			me.hands[0].get_node("torch").add_child(lamp)
			lamp.position = Vector3(0, 0, -0.08)
		"laser":
			laser = me.hands[0].get_node("laser")
			var red := Arena.glow(Color("ff2010"), 4)
			beam = Arena.mesh_box(Vector3(0.0035, 0.0035, 1), red)
			dot = Arena.mesh_box(Vector3(0.03, 0.03, 0.03), red)
			for part: MeshInstance3D in [beam, dot]:
				part.top_level = true
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				me.add_child(part)

# Every frame: the beam goes where the barrel points, also while the player sprints, reloads or is kicked (the user). While the gun is ready that is where the
# next shot goes, and then the dot lies right there and not a hand's width beside, although the laser sits on the side of the gun.
func show() -> void:
	if not is_instance_valid(laser) or not is_instance_valid(beam):
		return
	var on: bool = me.gun.is_visible_in_tree() and laser.is_visible_in_tree() and me.stowed < 0.5
	beam.visible = on
	dot.visible = on
	if not on:
		return
	var from := laser.global_transform * Vector3(0, 0, -0.045)
	var aims: Vector3 = me.aim_way()
	var way := -laser.global_basis.z.normalized()
	var off := rad_to_deg(way.angle_to(aims))
	way = aims.lerp(way, smoothstep(0, 3, off)).normalized()
	var eye: Vector3 = me.camera.global_position.lerp(from, smoothstep(2, 10, off))
	var hit: Dictionary = me.arena.ray(eye, eye + way * 60, Arena.WORLD | Arena.ENEMY)
	var to: Vector3 = hit.position if hit else eye + way * 60
	var far := from.distance_to(to)
	dot.visible = not hit.is_empty()
	dot.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * clampf(far / 7, 0.6, 3.0)), to)
	if far > 0.1:
		beam.global_transform = Transform3D(Basis.looking_at((to - from) / far, Vector3.UP if absf(way.y) < 0.98 else me.basis.z).scaled_local(Vector3(1, 1, far)), (from + to) / 2)
