extends RefCounted
# Standard attachments (issue 43) on the weapon in the player's hands: the parts, what the parts change, the light of the flashlight and the beam of the laser.
# Which weapon has which parts, and what the parts look like, is in sets.gd. One part goes in each place, and a special attachment (fits.gd) takes a place,
# too. The gunsmith by the stairs sells the parts for the weapon in the player's hands (shop.gd), and bench.gd puts the parts on. Parts stay on through Pack-a-Punch.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Fits := preload("res://game/fits.gd")
const Armory := preload("res://game/armory.gd")
const Sets := preload("res://game/sets.gd")

static var ALL: Dictionary = Sets.ALL

var me: CharacterBody3D
var lamp: Light3D
var beam: MeshInstance3D
var dot: MeshInstance3D
var laser: Node3D

func _init(player: CharacterBody3D) -> void:
	me = player

# --- What goes on what ---

static func fits_on(id: String, part: String) -> bool:
	return ALL[part].gun == id

# The parts by place that can be on a gun beside that special attachment: never two parts in one place.
static func beside(parts: Dictionary, special: String) -> Dictionary:
	var left := parts.duplicate()
	if special:
		for place: String in Fits.ALL[special].takes:
			left.erase(place)
	return left

static func alter(stats: Dictionary, parts: Dictionary) -> void:
	for place: String in parts:
		var part: Dictionary = ALL[parts[place]]
		stats.muzzle -= part.get("longer", 0.0) # the fire comes out at the end of the part
		stats.merge(part.get("sets", {}), true)
		var times: Dictionary = part.get("times", {})
		for key: String in times:
			if key == "kick":
				stats.kick = stats.get("kick", 1.0) * times.kick
			elif stats.get(key, 0) and not (key == "mag" and stats.has("heat")): # a gun that never runs out needs no more rounds
				stats[key] = roundi(stats[key] * times[key]) if stats[key] is int else stats[key] * times[key]

# --- What a part looks like ---

static func middle_of(part: String) -> Vector3:
	return extent_of(part).get_center()

static func extent_of(part: String) -> AABB:
	var all := AABB()
	for b: Array in ALL[part].boxes:
		var one := Transform3D(Basis.from_euler(b[4]), b[1]) * AABB(-b[0] / 2, b[0])
		all = one if not all.size else all.merge(one)
	return all

static func draw(root: Node3D, boxes: Array, from := Vector3.ZERO) -> void:
	var all := []
	for b: Array in boxes:
		all.append([Transform3D(Basis.from_euler(b[4]), b[1] - from), b[0], Arena.glow(Color(b[2].substr(1)), 2.5) if b[2].begins_with("!") else Arena.matte(Color(b[2]))])
	Arena.batch(root, all)

# The part alone, for the board and for the player's hand. The part is drawn around the gun's own middle, so the place of the whole gun is the place of the part.
static func loose(part: String) -> Node3D:
	var root := Node3D.new()
	root.name = part
	draw(root, ALL[part].boxes)
	return root

# --- On the gun in the player's hands ---

# Each part is a child of the gun, and what moves with a group of the gun (a magazine, the barrels) hangs on that group. Always in the same order, because friends'
# machines count the children of the gun (mate.gd).
static func put_on(gun: Node3D, id: String, parts: Dictionary) -> void:
	for part: String in Sets.of(id):
		if part not in parts.values():
			continue
		var one: Dictionary = ALL[part]
		var root := Node3D.new()
		root.name = part
		gun.add_child(root)
		var groups := {}
		for b: Array in one.boxes:
			groups.get_or_add(b[3] if gun.has_node(b[3] if b[3] else ".") else "", []).append(b)
		for group: String in groups:
			var on: Node3D = gun.get_node(group) if group else gun
			var piece := Node3D.new() if group else root
			if group:
				piece.name = part
				on.add_child(piece)
			draw(piece, groups[group], on.position if group else Vector3.ZERO)
		if one.has("lens"):
			var group: String = one.boxes[0][3] if one.boxes[0][3] in groups else ""
			var lens := Node3D.new()
			lens.name = "shines"
			(gun.get_node(group).get_node(part) if group else root).add_child(lens)
			lens.position = one.lens - (gun.get_node(group).position if group else Vector3.ZERO)
			root.set_meta("shines", lens)
		if one.has("hold") and gun.has_node("left") and gun.get_node("left").has_node("rest"): # the player's left hand closes round the foregrip (the user), on every gun
			var left: Node3D = gun.get_node("left")
			left.set_meta("foregrip", one.hold)
			left.position = one.hold
			var usual := left.get_node("rest")
			left.remove_child(usual)
			usual.free()
			Armory.shape(left, "fist", -1, Vector2(0.024, 0))

# With a pistol in each hand no hand is left for a foregrip.
static func in_one_hand(parts: Dictionary) -> Dictionary:
	var left := parts.duplicate()
	for place: String in parts:
		if ALL[parts[place]].has("hold"):
			left.erase(place)
	return left

# The part of that kind ("torch" or "laser") on a gun, or "".
static func lit(parts: Dictionary, kind: String) -> String:
	for part: String in parts.values():
		if ALL[part].get("light", "") == kind:
			return part
	return ""

# What the flashlight throws, on the player's gun and on a friend's (mate.gd). A lantern shines all around.
static func light(part: String) -> Light3D:
	if ALL[part].gun == "scythe":
		var all_round := OmniLight3D.new()
		all_round.light_color = Color("ffd8a0")
		all_round.light_energy = 3.2
		all_round.omni_range = 15.0
		all_round.omni_attenuation = 0.9
		all_round.light_specular = 0.4
		return all_round
	var from := SpotLight3D.new()
	from.light_color = Color("fff0d2")
	from.light_energy = 7.0
	from.spot_range = 30.0
	from.spot_angle = 25.0
	from.spot_attenuation = 0.7
	from.spot_angle_attenuation = 0.8
	from.light_specular = 0.4
	return from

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
	if g.stats.has("dual"):
		parts = in_one_hand(parts)
	for gun: Node3D in me.hands:
		put_on(gun, g.id, parts)
	var torch := lit(parts, "torch")
	if torch:
		lamp = light(torch)
		me.hands[0].get_node(torch).get_meta("shines").add_child(lamp)
	var red_dot := lit(parts, "laser")
	if red_dot:
		laser = me.hands[0].get_node(red_dot).get_meta("shines")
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
	var from := laser.global_position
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
