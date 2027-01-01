extends RefCounted
# Standard attachments (issue 43) on the weapon in the player's hands: the parts, what the parts change, the light of the flashlight and the beam of the laser.
# Which weapon has which parts, and what the parts look like, is in sets.gd. One part goes in each place, and a special attachment (fits.gd) takes a place,
# too. The gunsmith by the stairs sells the parts for the weapon in the player's hands (shop.gd), and bench.gd puts the parts on. Parts stay on through Black Forge.

const Arena := preload("res://game/arena.gd")
const Fits := preload("res://game/fits.gd")
const Armory := preload("res://game/armory.gd")
const Sets := preload("res://game/sets.gd")
const Torch := preload("res://game/torch.gd")

static var ALL: Dictionary = Sets.ALL

var me: CharacterBody3D
var lamps: Array[Light3D] = [] # one for each gun in the player's hands: a pair of pistols has two (the user),
var rays: Array[Dictionary] = [] # and two lasers. from: where on the gun, beam, dot

func _init(player: CharacterBody3D) -> void:
	me = player

# --- What goes on what ---

static func fits_on(g: Dictionary, part: String) -> bool:
	return ALL[part].gun == g.id and not ALL[part].has("grown") and not (g.stats.has("dual") and ALL[part].has("hold"))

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
		var muzzle: float = stats.muzzle # with types, because the other thread makes guns as well
		var longer: float = part.get("longer", 0.0)
		stats.muzzle = muzzle - longer # the fire comes out at the end of the part
		stats.merge(part.get("sets", {}), true)
		var times: Dictionary = part.get("times", {})
		for key: String in times:
			var by: float = times[key]
			var was: float = stats.get(key, 1.0)
			if key == "kick":
				stats.kick = was * by
			elif stats.get(key, 0) and not (key == "mag" and stats.has("heat")): # a gun that never runs out needs no more rounds
				if stats[key] is int:
					stats[key] = roundi(was * by)
				else:
					stats[key] = was * by

# --- What a part looks like ---

static var cut := {} # the boxes: the mesh

# Cut out of the same small blocks as the gun (forge.gd) and painted with the same material, so blood, rain, heat and the rag work on a part as on the gun. Before, every part was clean in the middle of
# a bloody gun (the user, 2026-12-31). light: how the gun glows, for a box with the colour "!". on_wall: on the gunsmith's wall, which never gets bloody.
static func draw(root: Node3D, boxes: Array, from := Vector3.ZERO, light := Color("7dffc8"), on_wall := false) -> void:
	var key := hash([boxes, from, light])
	if key not in cut:
		var parts := boxes.map(func(b: Array) -> Array: return [stuff_for(b[2]), b[0], b[1] - from, "", b[4]])
		cut[key] = Armory.meshes(Armory.Forge.build(parts, {}, light, 0)).body
	root.add_child(Arena.shown(cut[key], Armory.paint() if not on_wall else Armory.spotless()))

# Which stuff of the forge a colour is. What is steel on a part is the steel of the guns (the user, 2026-12-31: the parts looked "all dulled and grayed out with no definition"): the dark colours of
# the parts are far darker than blued steel, so edges, scratches and light did not show.
static func stuff_for(color: String) -> String:
	if color[0] == "!":
		return color if color != "!" else "g"
	var c := Color(color)
	if c.v < 0.05: # a hole
		return "k:050506"
	if c.v < 0.12:
		return "k:3a3c42"
	if c.s < 0.3:
		return "d" if c.v < 0.25 else "s" if c.v < 0.5 else ("o:" if c.h > 0.05 and c.h < 0.2 and c.s > 0.08 else "s:") + color
	if c.h > 0.045 and c.h < 0.16: # brass, copper, leather
		return "h:" + c.lightened(0.15).to_html(false) if c.v < 0.5 else "b" if c.h > 0.08 else "u"
	return "r:" + c.lightened(0.08).to_html(false)

# --- On the gun in the player's hands ---

# Each part is a child of the gun, and what moves with a group of the gun (a magazine, the barrels) hangs on that group. Always in the same order, because friends'
# machines count the children of the gun (mate.gd).
static func put_on(gun: Node3D, id: String, parts: Dictionary) -> void:
	for part: String in Sets.of(id) + ([] if id != "bone" else Sets.Bones.PLACES).map(func(place: String) -> String: return parts.get(place, "")):
		if part not in parts.values():
			continue
		var one: Dictionary = ALL[part]
		if one.has("grown"):
			Sets.Bones.hang(gun, part)
			continue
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
			draw(piece, groups[group], on.position if group else Vector3.ZERO, gun.get_meta("glow", Color("7dffc8")))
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

# The gun in the player's hands is a new model. Puts the parts on, and lights the lamp.
func wear() -> void:
	for old: Light3D in lamps:
		Arena.rid(old)
	for r in rays:
		Arena.rid(r.beam)
		Arena.rid(r.dot)
	lamps.clear()
	rays.clear()
	var g: Dictionary = me.weapon()
	var parts: Dictionary = g.get("extras", {})
	if not parts:
		return
	var torch := lit(parts, "torch")
	var red_dot := lit(parts, "laser")
	for gun: Node3D in me.hands:
		put_on(gun, g.id, parts)
		if torch:
			lamps.append(Torch.light(torch, g.id, g.get("fit", ""), parts))
			gun.get_node(torch).get_meta("shines").add_child(lamps[-1])
		if red_dot:
			var red := Arena.glow(Color("ff2010"), 4)
			var r := {from = gun.get_node(red_dot).get_meta("shines"), beam = Arena.mesh_box(Vector3(0.0035, 0.0035, 1), red), dot = Arena.mesh_box(Vector3(0.03, 0.03, 0.03), red)}
			for part: MeshInstance3D in [r.beam, r.dot]:
				part.top_level = true
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				me.add_child(part)
			rays.append(r)

# Every frame: the beam goes where the barrel points, also while the player sprints, reloads or is kicked (the user). While the gun is ready that is where the
# next shot goes, and then the dot lies right there and not a hand's width beside, although the laser sits on the side of the gun.
func show() -> void:
	for i in lamps.size():
		lamps[i].visible = i == 0 or me.one.pair() # not out of the holster
		if lamps[i].visible and lamps[i].is_inside_tree():
			lamps[i].global_position = out_of_stone(lamps[i].get_parent().global_position)
	for i in rays.size():
		if is_instance_valid(rays[i].from) and is_instance_valid(rays[i].beam):
			shine(rays[i].from, rays[i].beam, rays[i].dot, i == 0 or me.one.pair())

# Near a wall the gun reaches into the stone and is drawn before the stone all the same (near.gd). Then the beam begins before the stone, on the line from the player's eyes to the laser, and
# so still on the laser. In the stone the beam had no length, and the old beam stayed in the air while the gun moved on (the user, 2026-12-31, at the top of a jump before a window).
func out_of_stone(from: Vector3) -> Vector3:
	var eyes: Vector3 = me.camera.global_position
	var stone: Dictionary = me.arena.ray(eyes, from, Arena.WORLD)
	return eyes.lerp(stone.position, 0.9) if stone else from

func shine(laser: Node3D, beam: MeshInstance3D, dot: MeshInstance3D, drawn: bool) -> void:
	var on: bool = drawn and me.gun.is_visible_in_tree() and laser.is_visible_in_tree() and me.stowed < 0.5
	beam.visible = on
	dot.visible = on
	if not on:
		return
	var from := out_of_stone(laser.global_position)
	var aims: Vector3 = me.aim_way()
	var way := -laser.global_basis.z.normalized()
	var off := rad_to_deg(way.angle_to(aims))
	var slack := 9.0 if me.weapon().stats.get("mode") == "draw" else 0.0 # a bow hangs aslant until the player draws, and the arrow still goes where the crosshair is (the user)
	way = aims.lerp(way, smoothstep(slack, slack + 3, off)).normalized()
	var eye: Vector3 = me.camera.global_position.lerp(from, smoothstep(slack + 2, slack + 10, off))
	var hit: Dictionary = me.arena.ray(eye, eye + way * 60, Arena.WORLD | Arena.ENEMY)
	var to: Vector3 = hit.position if hit else eye + way * 60
	var far := from.distance_to(to)
	dot.visible = not hit.is_empty()
	dot.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * clampf(far / 7, 0.6, 3.0)), to)
	beam.visible = far > 0.02
	if beam.visible:
		beam.global_transform = Transform3D(Basis.looking_at((to - from) / far, Vector3.UP if absf(way.y) < 0.98 else me.basis.z).scaled_local(Vector3(1, 1, far)), (from + to) / 2)
