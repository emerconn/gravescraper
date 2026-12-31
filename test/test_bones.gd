extends "res://test/test_bosses.gd"
# "bones": the bone gun (bones.gd): every bone in every place, taking bones out of the dead with F, what the special bones do, and the number that friends get.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_bones.gd -- bones    With the name of a function at the end, only that function.

const Bones := preload("res://game/bones.gd")

func bones(a, p) -> void:
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["every_bone", "numbers", "taking", "special", "forged", "benched"]:
		await call(part, a, p)

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

func fresh(a, p, extras := {}, level := 0) -> Dictionary:
	you(a, p, Vector3(18, 0, 3), 100)
	a.wave = 1
	for b in get_nodes_in_group("bodies"):
		b.free()
	p.guns.assign([a.Guns.make("bone", level, "", extras), a.Guns.make("rifle")])
	p.slot = 1
	p.loadout.equip(0)
	dummy(a, Vector3(6, 0, 27))
	a.alive = 5
	await frames(45)
	return p.weapon()

func part_of(place: String, kind: String) -> String:
	return "bone_%s_%s" % [place, kind]

# A gun that has five bones of that kind, or other kinds in some places.
func whole(kind: String, but := {}) -> Dictionary:
	var on := {}
	for place: String in Bones.PLACES:
		on[place] = part_of(place, but.get(place, kind))
	return on

func every_bone(a, p) -> void:
	var plain: Dictionary = a.Guns.make("bone").stats
	var same := []
	var looks := {}
	for place: String in Bones.PLACES:
		for kind: String in Bones.KINDS:
			var s: Dictionary = a.Guns.make("bone", 0, "", {place: part_of(place, kind)}).stats
			var changed: Array = s.keys().filter(func(key: String) -> bool: return key != "muzzle" and s[key] != plain.get(key))
			if not changed:
				same.append([place, kind])
			looks[[place, kind]] = hash(a.Guns.Extras.ALL[part_of(place, kind)].boxes)
	check(same.is_empty() and looks.size() == 40, "each of the 40 bones changes what the gun does %s" % [same])
	check(looks.values().all(func(h: int) -> bool: return looks.values().count(h) == 1), "and no two bones look the same")
	var bad := []
	for kind: String in Bones.KINDS:
		var g := await fresh(a, p, whole(kind))
		var gun: Node3D = p.hands[0]
		var there: int = Bones.PLACES.filter(func(place: String) -> bool: return gun.find_children(part_of(place, kind) + "*", "", true, false).size() > 0).size()
		var e = dummy(a, p.position - p.basis.z * 6)
		aim(p, e.middle())
		await frames(3)
		Input.action_press("shoot")
		await frames(30)
		Input.action_release("shoot")
		var hit: bool = is_instance_valid(e) and e.health < 100000 or not is_instance_valid(e)
		g.ammo = 0
		await frames(4)
		var loads: bool = p.reloading > 0
		await frames(130)
		if there != 5 or not hit or not loads or g.ammo != g.stats.mag:
			bad.append([kind, there, hit, loads, g.ammo, g.stats.mag])
	check(bad.is_empty(), "a gun of eight kinds of bones has five bones each, shoots, and can be loaded again %s" % [bad])

func numbers(a, _p) -> void:
	var wrong := []
	for k in 200:
		var on := {}
		for place: String in Bones.PLACES:
			if randf() < 0.8:
				on[place] = part_of(place, Bones.KINDS.pick_random())
		var bought: Array = a.Guns.Extras.Sets.of("bone")
		for part: String in bought:
			if randf() < 0.4 and not on.has(Bones.PLACE_OF[part]):
				on[Bones.PLACE_OF[part]] = part
		if Bones.from_number(Bones.as_number(on, bought), bought) != on or Bones.as_number(on, bought) > 4294967295:
			wrong.append(on)
	check(wrong.is_empty(), "200 guns come out of the number for friends as the guns went in %s" % [wrong.slice(0, 2)])
	var parts: Dictionary = {rail = "rifle_torch", muzzle = "rifle_long"}
	var Mate := load("res://game/mate.gd")
	check(Mate.parts_of("rifle", Mate.parts_as("rifle", parts)) == parts, "and the parts of other guns as well")

func taking(a, p) -> void:
	var g := await fresh(a, p)
	var kinds := {brute = [0, "mag"], runner = [7, "barrel"], spitter = [1, "trigger"], walker = [3, "stock"]}
	for kind: String in kinds:
		for b in get_nodes_in_group("bodies"):
			b.free()
		var e = dummy(a, p.position - p.basis.z * 2.0, kind)
		e.health = 1
		e.hurt(20)
		await frames(110)
		if not e.parts:
			check(false, "%s: the body lies there" % kind)
			continue
		var piece: int = kinds[kind][0]
		var there: Vector3 = e.parts[piece].global_position
		p.position = Vector3(there.x, 0, there.z) + p.basis.z * 1.1
		await frames(5)
		aim(p, e.parts[piece].global_position)
		await frames(3)
		var tag: Array = p.grabs.said() if p.grabs.what == "bone" else []
		var got: String = p.bones.target.get("place", "")
		check(p.grabs.what == "bone" and got != "", "%s: the tag offers a bone (%s)" % [kind, tag])
		if not got:
			continue
		await tap("use")
		await frames(40)
		g = p.weapon()
		var came: Array = g.extras.values().filter(func(part: String) -> bool: return part.ends_with(kind)) # the body may still move a little, and then the bone beside comes along
		check(came.size() == 1 and p.bones.flying.is_empty(), "%s: F puts the bone on the gun (%s)" % [kind, came])
	var dead := {} # bodies lie as bodies fall, and a chest may cover a head
	for part: String in g.extras.values():
		dead[part.get_slice("_", 2)] = true
	check(g.extras.size() >= 2 and dead.size() >= 2 and p.grabbing.is_empty(), "a gun out of several dead (%s)" % [g.extras.values()])
	p.loadout.equip(1)
	await frames(30)
	check(p.grabs.what != "bone", "with another gun in the hands F takes no bones")

func special(a, p) -> void:
	var g := await fresh(a, p, {barrel = part_of("barrel", "spitter"), mag = part_of("mag", "host"), sight = part_of("sight", "brute")})
	var e = dummy(a, p.position - p.basis.z * 5)
	aim(p, e.middle())
	await frames(3)
	p.shots.shoot(g)
	await frames(3)
	var before: int = e.health
	check(before < 100000 and p.bones.sore.size() == 1, "the throat of a spitter spits acid")
	await frames(140)
	check(e.health < before - 20 and p.bones.sore.is_empty(), "the acid eats on for two seconds (%d more), and then stops" % (before - e.health))
	g.ammo = 2
	await frames(120)
	check(g.ammo >= 4 and g.reserve == g.stats.reserve, "in the ribs of a host new teeth grow (%d)" % g.ammo)
	var plain = dummy(a, p.position - p.basis.z * 5 + p.basis.x * 2)
	var heads := []
	for sight in [true, false]:
		if not sight:
			g = await fresh(a, p, {})
			plain = dummy(a, p.position - p.basis.z * 5)
		aim(p, plain.pieces[1].mesh.global_position)
		await frames(3)
		var had: int = plain.health
		p.shots.shoot(g)
		await frames(2)
		heads.append(had - plain.health)
	check(heads[0] > heads[1] * 1.4, "the skull of a brute makes heads worth more (%d and %d)" % heads)
	g = await fresh(a, p, {mag = part_of("mag", "summoner"), sight = part_of("sight", "summoner")})
	g.ammo = 1
	p.health = 50
	e = dummy(a, p.position - p.basis.z * 5)
	e.health = 1
	e.hurt(100)
	await frames(3)
	check(g.ammo == 4 and p.health == 53, "a summoner's bones give teeth and health back for a kill (%d, %d)" % [g.ammo, p.health])

func forged(a, _p) -> void:
	var on := whole("walker", {barrel = "gargoyle"})
	var plain: Dictionary = a.Guns.make("bone", 0, "", on)
	for level in [1, 2]:
		var g: Dictionary = a.Guns.make("bone", level, "", on)
		check(g.extras == on and g.stats.damage > plain.stats.damage * 1.8 * level and g.stats.pierce == 5, "%s keeps the bones, and does more (%d)" % [g.stats.name, g.stats.damage])

func benched(a, p) -> void:
	var sold: Array = a.Guns.Extras.Sets.of("bone")
	check(sold.size() == 5 and sold.all(func(part: String) -> bool: return Bones.PLACE_OF.get(part, "") == a.Guns.Extras.ALL[part].place and a.Guns.Extras.ALL[part].place not in Bones.PLACES), "the gunsmith sells five parts, and never a bone")
	var g := await fresh(a, p, whole("walker"))
	p.guns.assign([a.Guns.make("bone", 0, "knuckles", whole("walker", {}).merged({rail = "bone_torch"})), a.Guns.make("rifle")])
	p.slot = 1
	p.loadout.equip(0)
	await frames(40)
	g = p.weapon()
	await tap("gadget")
	check(p.weapon().extras == g.extras, "the KNUCKLEBONES want eight kills first")
	for k in 8:
		var e = dummy(a, p.position - p.basis.z * 5)
		e.health = 1
		e.hurt(100)
		await frames(2)
	await frames(200)
	var cup: Vector3 = a.Guns.Fits.ALL.knuckles.pivots.dice
	check(p.hands[0].get_node("dice").position.distance_to(cup) < 0.02, "the small bones rattle, and stay in the cup (%.3f)" % p.hands[0].get_node("dice").position.distance_to(cup))
	var ammo: int = p.weapon().ammo
	await tap("gadget")
	await frames(3)
	g = p.weapon()
	check(g.fit == "knuckles" and g.extras.rail == "bone_torch" and g.extras.size() == 6 and Bones.PLACES.any(func(place: String) -> bool: return g.extras[place] != part_of(place, "walker")) and g.ammo <= ammo and g.get("rolled", 0) == 0, "then G rolls five new bones, and the flashlight stays (%s)" % [g.extras.values()])
