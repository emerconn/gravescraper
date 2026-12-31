extends RefCounted
# The bone gun (idea 35 of issue #84, `me.bones`): a gun built from what the player shoots off. A bare frame of two forearm bones, and five places: a spine or a shin
# for a barrel, ribs for a magazine, a jaw for a trigger, a skull for a sight, an arm for a stock. F on a dead body takes the bone the player looks at. What the bone
# is from decides what the bone does: a brute kicks, a spitter's throat spits acid, a gargoyle's stone goes through five. Eight kinds in five places are 32,768 guns.
#
# A bone is a standard part (sets.gd) that no gunsmith sells (`grown`), so numbers, looks, Black Forge, prizes and friends need nothing more. Each part is
# named bone_<place>_<kind>.

const Arena := preload("res://game/arena.gd")
const PLACES := ["barrel", "mag", "trigger", "sight", "stock"]
const NAMES := {barrel = {runner = "SHIN", spitter = "THROAT", brute = "ARM BONE", gargoyle = "STONE TOOTH", summoner = "STAFF BONE"}, mag = {}, trigger = {}, sight = {}, stock = {}} # and for all others:
const USUAL := {barrel = "SPINE", mag = "RIBS", trigger = "JAW", sight = "SKULL", stock = "ARM"}
const KINDS := ["walker", "runner", "spitter", "host", "brute", "gargoyle", "floater", "summoner"]
const KIN := {necromancer = "summoner", crawler = "walker"} # whose bones are as good as another kind's
const OF := [["mag"], ["trigger", "sight"], ["barrel"], ["barrel"], ["stock"], ["barrel"], ["stock"], ["barrel"], ["stock"], ["barrel"], ["stock"]] # which places each piece of a body is good for
const FULL := 59049 # nine to the power of five: all guns there are, and one place in each may be empty
const PLACE_OF := {bone_torch = "rail", bone_laser = "rail", bone_tendon = "wrap", bone_fangs = "teeth", bone_grease = "joints"} # what the gunsmith has for the gun (sets.gd)
const ROLLS := 8 # kills until the KNUCKLEBONES can be rolled again
const REACH := 2.7 # metres from the eyes to the body
const FLIES := 0.3 # seconds that the bone takes to the gun
const MELTS := {secs = 2.0, every = 0.25, share = 0.16} # the acid out of a spitter's throat: share of the damage each time
# What each bone does: [what the player reads, times, sets].
const DOES := {
	barrel = {
		walker = ["30% more damage", {damage = 1.3}, {}],
		runner = ["shoots 40% faster, 15% weaker", {delay = 0.6, damage = 0.85}, {}],
		spitter = ["spits acid that eats on", {}, {melts = true}],
		host = ["five teeth with each shot", {damage = 0.38}, {pellets = 5, spread = 0.075, choke = 0.5}],
		brute = ["hits like a fist, throws enemies back", {damage = 2.6, delay = 1.6, kick = 1.7}, {knock = 24.0}],
		gargoyle = ["goes through five enemies", {damage = 1.25}, {pierce = 5}],
		floater = ["each shot bursts", {damage = 0.9}, {blast = 2.3}],
		summoner = ["jumps to two more enemies", {}, {ricochet = 2}],
	},
	mag = {
		walker = ["50% more teeth", {mag = 1.5}, {}],
		runner = ["twice as many teeth, 10% weaker", {mag = 2.0, damage = 0.9}, {}],
		spitter = ["reloads 40% faster", {reload = 0.6}, {}],
		host = ["new teeth grow while you wait", {}, {grows = 0.8}],
		brute = ["40% more damage, fewer teeth", {damage = 1.4, mag = 0.7}, {}],
		gargoyle = ["twice as many spare teeth", {reserve = 2.0}, {}],
		floater = ["light: you run 12% faster", {}, {run = 1.12}],
		summoner = ["each kill brings back three teeth", {}, {returns = 3}],
	},
	trigger = {
		walker = ["shoots 20% faster", {delay = 0.8}, {}],
		runner = ["snaps on and on while you hold", {delay = 0.5, damage = 0.8}, {auto = true}],
		spitter = ["snaps on and on, a little wild", {delay = 0.62, damage = 0.9}, {auto = true, spread = 0.02}],
		host = ["shoots 35% faster, kicks more", {delay = 0.65, kick = 1.3}, {}],
		brute = ["bites hard: 60% more damage, slower", {damage = 1.6, delay = 1.3}, {}],
		gargoyle = ["30% faster, and hardly kicks", {delay = 0.7, kick = 0.6}, {}],
		floater = ["snaps on and on, soft", {delay = 0.7, kick = 0.7}, {auto = true}],
		summoner = ["snaps on and on without a pause", {delay = 0.55, damage = 0.85}, {auto = true}],
	},
	sight = {
		walker = ["heads take 25% more", {}, {heads = 1.25}],
		runner = ["heads take 20% more, shoots 8% faster", {delay = 0.92}, {heads = 1.2}],
		spitter = ["heads take 50% more", {}, {heads = 1.5}],
		host = ["heads take 30% more, 15% more teeth", {mag = 1.15}, {heads = 1.3}],
		brute = ["heads take 80% more, kicks more", {kick = 1.2}, {heads = 1.8}],
		gargoyle = ["heads take 40% more, kicks less", {kick = 0.75}, {heads = 1.4}],
		floater = ["heads burst", {}, {pop = 2.4}],
		summoner = ["heads take 30% more, kills heal you", {}, {heads = 1.3, heals = 3}],
	},
	stock = {
		walker = ["kicks 25% less", {kick = 0.75}, {}],
		runner = ["you run 15% faster", {}, {run = 1.15}],
		spitter = ["reloads 25% faster", {reload = 0.75}, {}],
		host = ["60% more spare teeth", {reserve = 1.6}, {}],
		brute = ["pushes: enemies stagger back", {kick = 0.85}, {knock = 13.0}],
		gargoyle = ["kicks 55% less", {kick = 0.45}, {}],
		floater = ["kicks 40% less, you run 6% faster", {kick = 0.6}, {run = 1.06}],
		summoner = ["reloads 35% faster", {reload = 0.65}, {}],
	},
}
# How the bones of each kind look: the bone, what still hangs on the bone, what glows, and how thick everything is.
const LOOKS := {
	walker = {bone = "d8cba0", meat = "6a3a2a", thick = 1.0},
	runner = {bone = "f0e8cc", meat = "a02a1e", thick = 0.78},
	spitter = {bone = "b6bd8c", meat = "5a6a2c", glow = "!9ae02a", thick = 1.0},
	host = {bone = "e8dcd8", meat = "b0606c", thick = 1.08},
	brute = {bone = "c8a686", meat = "7a2418", thick = 1.42},
	gargoyle = {bone = "8c9296", meat = "4a5056", glow = "!8fd0ff", thick = 1.15},
	floater = {bone = "d6c67c", meat = "c08a34", thick = 1.0},
	summoner = {bone = "b6a8c8", meat = "4a2a5a", glow = "!b04dff", thick = 0.92},
}
const DARK := "120d0a"

var me: CharacterBody3D
var arena: Node3D
var target := {} # what F would take: on (the body), piece, place, kind, at
var flying: Array[Dictionary] = [] # {on, from, t, part}: bones on the way to the gun
var sore: Array[Dictionary] = [] # what the acid eats: {who, piece, at, left, next, hurts}
var grown := 0.0 # seconds until the next tooth of the host's ribs

func _init(player: CharacterBody3D) -> void:
	me = player

# --- The parts, for sets.gd ---

static func parts() -> Dictionary:
	var all := {}
	for place: String in PLACES:
		for kind: String in KINDS:
			var does: Array = DOES[place][kind]
			var part := {gun = "bone", place = place, name = name_of(place, kind), what = does[0], price = 0, grown = true, times = does[1], sets = does[2], boxes = boxes(place, kind)}
			if place == "barrel":
				part.longer = long(kind) - 0.12
			all["bone_%s_%s" % [place, kind]] = part
	return all

static func name_of(place: String, kind: String) -> String:
	return "%s OF A %s" % [NAMES[place].get(kind, USUAL[place]), kind.to_upper()]

# The bones on a gun as one number for friends (mate.gd), and back. In every place one of nine: none, or one of the kinds. bought: a bit for each part from the gunsmith,
# above all that.
static func as_number(extras: Dictionary, bought: Array) -> int:
	var sum := 0
	for i in bought.size():
		if bought[i] in extras.values():
			sum += FULL << i
	for i in PLACES.size():
		var part: String = extras.get(PLACES[i], "")
		sum += (KINDS.find(part.get_slice("_", 2)) + 1 if part else 0) * int(pow(KINDS.size() + 1, i))
	return sum

static func from_number(sum: int, bought: Array) -> Dictionary:
	var on := {}
	for i in bought.size():
		if floori(sum / float(FULL)) >> i & 1:
			on[PLACE_OF[bought[i]]] = bought[i]
	sum %= FULL
	for place: String in PLACES:
		var k := sum % (KINDS.size() + 1)
		sum = floori(sum / float(KINDS.size() + 1))
		if k:
			on[place] = "bone_%s_%s" % [place, KINDS[k - 1]]
	return on

# --- What a bone looks like, as the gun sees the bone ---

static func long(kind: String) -> float:
	return {walker = 0.2, runner = 0.28, spitter = 0.17, host = 0.16, brute = 0.23, gargoyle = 0.21, floater = 0.18, summoner = 0.26}[kind]

static func box(size: Vector3, at: Vector3, colour: String, group := "", turn := Vector3.ZERO) -> Array:
	return [size, at, colour, group, turn]

static func boxes(place: String, kind: String) -> Array:
	var look: Dictionary = LOOKS[kind]
	return {barrel = barrel, mag = ribs, trigger = jaw, sight = skull, stock = arm}[place].call(kind, look.bone, look.meat, look.get("glow", ""), look.thick)

# From the wrist of the frame on ahead. z -0.17 is where every barrel begins.
static func barrel(kind: String, bone: String, meat: String, glow: String, thick: float) -> Array:
	var all := []
	var far := long(kind)
	var wide := 0.036 * thick
	var end := -0.17 - far
	all.append(box(Vector3(wide, wide, far), Vector3(0, 0.012, -0.17 - far / 2), bone))
	all.append(box(Vector3(wide * 0.5, wide * 0.5, 0.006), Vector3(0, 0.012, end - 0.002), DARK))
	match kind:
		"runner", "brute", "summoner": # a long bone, thick at both ends
			for z: float in [-0.18, end + 0.018]:
				for side: float in [-1.0, 1.0]:
					all.append(box(Vector3(wide * 0.8, wide * 1.1, 0.032 * thick), Vector3(side * wide * 0.42, 0.012, z), bone))
			all.append(box(Vector3(wide * 1.08, wide * 0.5, far * 0.35), Vector3(0, 0.012 - wide * 0.3, -0.17 - far * 0.45), meat))
			if glow: # and signs cut into the bone
				for k in 4:
					all.append(box(Vector3(wide * 1.1, 0.008, 0.012), Vector3(0, 0.012 + 0.008 * (k % 2), -0.21 - k * 0.045), glow))
		"spitter": # rings of gristle, and at the end something wet
			for k in 5:
				all.append(box(Vector3(wide * 1.5, wide * 1.5, 0.014), Vector3(0, 0.012, -0.185 - k * 0.032), meat if k % 2 else bone))
			all.append(box(Vector3(wide * 0.7, wide * 0.7, 0.01), Vector3(0, 0.012, end - 0.004), glow))
			all.append(box(Vector3(0.012, 0.03, 0.012), Vector3(0.008, -0.022, end + 0.02), glow))
		"host": # a gut with five holes
			all.append(box(Vector3(wide * 2.1, wide * 1.7, 0.06), Vector3(0, 0.012, end + 0.03), meat))
			for k in 5:
				all.append(box(Vector3(0.014, 0.014, 0.006), Vector3([-0.026, 0.0, 0.026, -0.013, 0.013][k], [0.024, 0.024, 0.024, 0.0, 0.0][k], end - 0.002), DARK))
		"gargoyle": # a tooth of stone on each side, and light in the cracks
			for side: float in [-1.0, 1.0]:
				all.append(box(Vector3(0.016, 0.03, 0.1), Vector3(side * 0.032, 0.012, end + 0.03), meat, "", Vector3(0, side * 0.16, 0)))
				all.append(box(Vector3(0.012, 0.02, 0.05), Vector3(side * 0.026, 0.012, end - 0.03), bone, "", Vector3(0, side * 0.16, 0)))
			all.append(box(Vector3(wide * 1.06, 0.008, far * 0.6), Vector3(0, 0.02, -0.17 - far * 0.5), glow))
		"floater": # a bone with bubbles
			for k in 4:
				all.append(box(Vector3.ONE * [0.046, 0.034, 0.05, 0.036][k], Vector3([0.02, -0.024, -0.012, 0.022][k], [0.026, 0.02, -0.006, 0.0][k], -0.2 - k * 0.036), meat, "", Vector3(0.3 * k, 0.4, 0.2 * k)))
		_: # a spine
			for k in 5:
				all.append(box(Vector3(wide * 1.35, wide * 1.2, 0.024), Vector3(0, 0.012, -0.19 - k * 0.04), bone))
				all.append(box(Vector3(0.011, 0.026, 0.012), Vector3(0, 0.044, -0.185 - k * 0.04), bone, "", Vector3(0.5, 0, 0)))
			all.append(box(Vector3(wide * 1.1, wide * 0.4, far * 0.8), Vector3(0, -0.006, -0.17 - far / 2), meat))
	return all

# Four pairs of ribs under the frame, bent round what is left of the inside. Everything moves with the magazine.
static func ribs(kind: String, bone: String, meat: String, glow: String, thick: float) -> Array:
	var all := []
	var deep: float = {runner = 0.17, brute = 0.12, walker = 0.14}.get(kind, 0.12)
	var pairs := 5 if kind == "runner" else 3 if kind == "brute" else 4
	all.append(box(Vector3(0.03 * thick, deep * 0.8, 0.07), Vector3(0, -0.03 - deep * 0.45, -0.05), meat, "mag"))
	if glow:
		all.append(box(Vector3(0.034 * thick, deep * 0.3, 0.05), Vector3(0, -0.03 - deep * 0.5, -0.05), glow, "mag"))
	if kind == "floater":
		all.append(box(Vector3(0.062, 0.07, 0.08), Vector3(0, -0.09, -0.05), meat, "mag", Vector3(0.3, 0, 0)))
	if kind == "host": # who lives in there
		for k in 4:
			all.append(box(Vector3(0.02, 0.02, 0.032), Vector3([0.016, -0.018, 0.012, -0.01][k], -0.06 - k * 0.022, [-0.02, -0.05, -0.07, -0.04][k]), "f0d8c8", "mag", Vector3(0.4 * k, 0.7 * k, 0)))
	for k in pairs:
		var z := -0.085 + 0.07 * k / (pairs - 1.0)
		for side: float in [-1.0, 1.0]:
			all.append(box(Vector3(0.0095, deep * 0.62, 0.0125 * thick), Vector3(side * 0.036 * thick, -0.03 - deep * 0.36, z), bone, "mag", Vector3(0, 0, side * 0.12)))
			all.append(box(Vector3(0.036 * thick, 0.0095, 0.0125 * thick), Vector3(side * 0.018 * thick, -0.03 - deep * 0.72, z), bone, "mag", Vector3(0, 0, side * 0.55)))
	all.append(box(Vector3(0.016 * thick, deep * 0.3, 0.084), Vector3(0, -0.034 - deep * 0.72, -0.05), bone, "mag")) # the breastbone
	return all

# A jaw round the trigger, with the teeth up. The jaw snaps with each shot.
static func jaw(kind: String, bone: String, meat: String, glow: String, thick: float) -> Array:
	var all := []
	for side: float in [-1.0, 1.0]:
		all.append(box(Vector3(0.012 * thick, 0.02 * thick, 0.09), Vector3(side * 0.028, -0.088, 0.03), bone, "jaw"))
		all.append(box(Vector3(0.012 * thick, 0.05, 0.02), Vector3(side * 0.028, -0.068, 0.072), bone, "jaw", Vector3(-0.3, 0, 0)))
		for k in 3:
			all.append(box(Vector3(0.009, 0.014 * thick, 0.012), Vector3(side * 0.027, -0.072, -0.004 + k * 0.022), "f4ecd4", "jaw"))
	all.append(box(Vector3(0.066, 0.022 * thick, 0.018), Vector3(0, -0.088, -0.02), bone, "jaw"))
	for x: float in [-0.012, 0.012]:
		all.append(box(Vector3(0.012, 0.022 if kind != "gargoyle" else 0.04, 0.0095), Vector3(x, -0.069, -0.022), "f4ecd4" if kind != "gargoyle" else bone, "jaw"))
	all.append(box(Vector3(0.05, 0.0095, 0.05), Vector3(0, -0.084, 0.02), meat, "jaw"))
	if glow:
		all.append(box(Vector3(0.05, 0.006, 0.05), Vector3(0, -0.078, 0.02), glow, "jaw"))
	return all

# A small skull on the left, beside the line the player looks along.
static func skull(kind: String, bone: String, meat: String, glow: String, thick: float) -> Array:
	var all := []
	var big := 0.05 * lerpf(1.0, thick, 0.5)
	var at := Vector3(-0.05, 0.052, -0.05)
	all.append(box(Vector3(0.03, 0.016, 0.03), at + Vector3(0.016, -0.034, 0), meat))
	all.append(box(Vector3(big, big * 0.9, big * 1.1), at, bone))
	all.append(box(Vector3(big * 0.72, big * 0.4, big * 0.5), at + Vector3(0, -big * 0.5, -big * 0.32), bone))
	for side: float in [-1.0, 1.0]:
		all.append(box(Vector3(big * 0.26, big * 0.26, 0.006), at + Vector3(side * big * 0.24, 0.002, big * 0.55), glow if glow else "!ff4a22")) # the eyes look back at the player
		if kind in ["gargoyle", "summoner"]: # horns
			all.append(box(Vector3(0.011, 0.04, 0.011), at + Vector3(side * big * 0.5, big * 0.62, 0), bone, "", Vector3(0.3, 0, side * -0.5)))
		if kind == "host":
			all.append(box(Vector3(0.012, 0.012, 0.03), at + Vector3(side * big * 0.24, -0.006, big * 0.62), "f0d8c8", "", Vector3(0.4, side * 0.4, 0)))
	if kind == "floater":
		all.append(box(Vector3(big * 1.1, big * 0.6, big * 0.9), at + Vector3(0, big * 0.5, 0), meat, "", Vector3(0.2, 0.3, 0)))
	if kind == "runner":
		all.append(box(Vector3(big * 0.3, 0.012, big * 1.3), at + Vector3(0, big * 0.5, 0.01), meat))
	return all

# An arm for a stock: two thin bones, what still hangs on the bones, and the elbow at the player's shoulder.
static func arm(kind: String, bone: String, meat: String, glow: String, thick: float) -> Array:
	var wide := 0.017 * thick
	var down := Vector3(0.14, 0, 0)
	var all := [box(Vector3(wide * 2.6, wide * 2.3, 0.022), Vector3(0, 0.002, 0.134), bone)]
	for side: float in [-1.0, 1.0]:
		all.append(box(Vector3(wide, wide, 0.12), Vector3(side * wide * 0.72, -0.006, 0.194), bone, "", down))
		all.append(box(Vector3(wide * 1.1, wide * 1.7, 0.026), Vector3(side * wide * 0.6, -0.017, 0.25), bone))
	all.append(box(Vector3(wide * 1.5, wide * 1.6, 0.018), Vector3(0, -0.021, 0.266), bone))
	all.append(box(Vector3(wide * 2.0, wide * 0.7, 0.07), Vector3(0, -0.012, 0.182), meat, "", down))
	if glow:
		all.append(box(Vector3(wide * 0.7, wide * 1.12, 0.09), Vector3(0, -0.005, 0.19), glow, "", down))
	if kind == "floater":
		all.append(box(Vector3(0.034, 0.03, 0.04), Vector3(0.004, 0.006, 0.206), meat, "", Vector3(0.4, 0.3, 0.2)))
	if kind == "gargoyle":
		all.append(box(Vector3(0.0125, 0.04, 0.034), Vector3(0, 0.016, 0.236), bone, "", Vector3(-0.5, 0, 0)))
	if kind == "brute":
		all.append(box(Vector3(wide * 2.7, wide * 0.8, 0.03), Vector3(0, 0.004, 0.17), meat, "", down))
	return all

# Cut into the same small blocks as every gun (forge.gd), once for the whole run of the app. The other thread begins as soon as the player has the gun.
static var forged := {}
static var asked := false

static func meshes(part: String) -> Dictionary:
	if part not in forged:
		forged[part] = Arena.Guns.Armory.meshes(Arena.Gore.alone(work(part)))
	return forged[part]

static func work(part: String) -> Callable:
	var kind := part.get_slice("_", 2)
	var look: Dictionary = LOOKS[kind]
	var own := []
	for b: Array in Arena.Guns.Extras.ALL[part].boxes:
		var hex: String = b[2]
		var stuff := hex + " 1.7" if hex.begins_with("!") else "k" if hex == DARK else ("v:" if hex == look.meat else "h:" if hex == "f0d8c8" else "o:") + hex
		own.append([stuff, b[0], b[1], b[3], b[4], ["round"] if minf(b[0].x, b[0].y) > 0.02 else []])
	return Arena.Guns.Armory.Forge.build.bind(own, Arena.Guns.Armory.MODELS.bone.pivots, Color.WHITE, 0)

static func ahead() -> void:
	if asked:
		return
	asked = true
	for part: String in Arena.Guns.Extras.ALL.keys().filter(func(id: String) -> bool: return Arena.Guns.Extras.ALL[id].has("grown")):
		Arena.Gore.later(work(part), func(all: Dictionary) -> void:
			if part not in forged:
				forged[part] = Arena.Guns.Armory.meshes(all))

# The bone on the gun, each piece on the group that moves the piece (extras.gd).
static func hang(gun: Node3D, part: String) -> void:
	var made := meshes(part)
	var root := Node3D.new()
	root.name = part
	gun.add_child(root)
	for group: String in made:
		var piece := Arena.Guns.Armory.shown(made[group])
		piece.name = part if group != "body" else "bone"
		(gun.get_node(group) if group != "body" else root).add_child(piece)

# --- Taking a bone (grabs.gd) ---

func on() -> bool:
	return me.weapon().id == "bone" and not me.weapon().has("away")

# The dead body or loose limb that the player looks at, if there is a bone in there that the gun hasn't got.
func finds() -> Variant:
	target = {}
	if not on() or flying or me.reloading > 0:
		return null
	arena = me.arena
	var eye: Vector3 = me.camera.global_position
	var way: Vector3 = -me.camera.global_basis.z
	var least := REACH
	for e: Node3D in arena.get_tree().get_nodes_in_group("bodies"):
		if not e.parts or e.boss or e.giant or kin(e.kind) == "" or e.parts[0].global_position.distance_to(eye) > REACH + 1:
			continue
		var met: Dictionary = e.struck(eye, way)
		var piece: int = met.get("piece", -1)
		var at: Vector3 = met.get("position", Vector3.INF)
		if not met: # near enough to what the player looks at
			for i in mini(e.parts.size(), OF.size()):
				var there: Vector3 = e.parts[i].global_position
				if (there - eye).normalized().dot(way) > 0.95 and (at == Vector3.INF or there.distance_to(eye) < at.distance_to(eye)):
					at = there
					piece = i
		if piece < 0 or piece >= OF.size() or at.distance_to(eye) > least or piece in e.get_meta("boned", []):
			continue
		var place := good_for(piece, kin(e.kind))
		if place:
			least = at.distance_to(eye)
			target = {on = e, piece = piece, place = place, kind = kin(e.kind), at = at}
	return target.on if target else null

static func kin(kind: String) -> String:
	kind = KIN.get(kind, kind)
	return kind if kind in KINDS else ""

# In which place the piece would go. "" if the gun has the same bone there already.
func good_for(piece: int, kind: String) -> String:
	var had: Dictionary = me.weapon().get("extras", {})
	for place: String in OF[piece]:
		if had.get(place, "") != "bone_%s_%s" % [place, kind]:
			return place
	return ""

func says() -> String:
	return "[F] Take the %s" % name_of(target.place, target.kind) if target else ""

func more() -> Array[String]:
	if not target:
		return []
	var had: String = me.weapon().get("extras", {}).get(target.place, "")
	var lines: Array[String] = [DOES[target.place][target.kind][0]]
	if had:
		lines.append("in place of the %s" % name_of(target.place, had.get_slice("_", 2)))
	return lines

# The left hand rips the bone out, and the bone flies to the gun.
func takes() -> void:
	if not target:
		return
	var e: Node3D = target.on
	e.set_meta("boned", e.get_meta("boned", []) + [target.piece])
	arena.play("gristle_pull", target.at, randf_range(0.87, 1.11))
	arena.spray(target.at, (me.camera.global_position - target.at).normalized() + Vector3.UP, 1.5)
	e.wound(target.piece, Vector3.ZERO, 260)
	var part := "bone_%s_%s" % [target.place, target.kind]
	var bone := Node3D.new()
	bone.top_level = true
	arena.game.add_child(bone)
	var made := meshes(part)
	for group: String in made:
		bone.add_child(arena.Guns.Armory.shown(made[group]))
	flying.append({on = bone, from = target.at, t = 0.0, part = part})
	me.body.speed += Vector3(0, -0.9, -0.4)
	me.arms.speed += Vector3(-0.8, -0.6, 0.6)
	me.rattle(0.4)
	arena.hud.did("boned")
	target = {}

# --- Sixty times a second (smith.gd) ---

func step(delta: float) -> void:
	arena = me.arena
	arrives(delta)
	eats_on(delta)
	if not on():
		return
	ahead()
	var g: Dictionary = me.weapon()
	if g.stats.has("grows") and g.ammo < g.stats.mag and me.reloading <= 0: # the host's ribs
		grown += delta
		if grown > g.stats.grows:
			grown = 0.0
			g.ammo += 1
			arena.play("tooth_grows", null, randf_range(0.88, 1.17))

func arrives(delta: float) -> void:
	for f: Dictionary in flying.duplicate():
		f.t += delta
		var u := clampf(f.t / FLIES, 0, 1)
		f.on.global_position = (f.from as Vector3).lerp(me.hands[0].global_transform * Vector3(0, 0, -0.1), u * u) + Vector3.UP * sin(u * PI) * 0.22
		f.on.rotation += Vector3(11, 7, 0) * delta
		if u < 1:
			continue
		f.on.queue_free()
		flying.erase(f)
		if not on():
			continue
		me.loadout.add_extra(f.part)
		me.drawn = 9.0 # the gun is in the hands already
		me.kick.speed += Vector3(2.6, randfn(0, 1.2), randfn(0, 2))
		me.shove.speed += Vector3(0, -0.5, 0.9)
		me.rattle(0.55)
		arena.play("socket_grind")
		arena.play("socket_seat")
		for k in 2:
			arena.burst(me.hands[0].global_transform * Vector3(0, 0, -0.12), Color(["e8dcc0", "8a1412"][k]), [12, 8][k], 0.018)

# --- What the bones do ---

# A shot has hit an enemy (smith.gd): the acid out of a spitter's throat eats on, and heads take more from some skulls.
func hits(hit: Dictionary, s: Dictionary) -> void:
	var e: Node3D = hit.collider
	if s.has("heads") and hit.head and e.health > 0:
		e.hurt(int(s.damage * me.shots.HEADSHOT * (s.heads - 1)), true)
	if s.has("melts") and is_instance_valid(e) and hit.has("piece"):
		sore.append({who = e, piece = hit.piece, at = hit.on_piece, left = MELTS.secs, next = 0.0, hurts = maxi(int(s.damage * MELTS.share), 1)})
		if sore.size() > 24:
			sore.pop_front()

func eats_on(delta: float) -> void:
	for d: Dictionary in sore.duplicate():
		d.left -= delta
		d.next -= delta
		if d.left <= 0 or not is_instance_valid(d.who) or d.who.is_queued_for_deletion() or d.who.pieces.size() <= d.piece or d.who.pieces[d.piece].has("gone"):
			sore.erase(d)
			continue
		if d.next > 0:
			continue
		d.next = MELTS.every
		var e: Node3D = d.who
		var at: Vector3 = e.pieces[d.piece].mesh.global_transform * d.at
		if Time.get_ticks_msec() - arena.heard.get("acid_flesh", -500) > 112:
			arena.play("acid_flesh", at, randf_range(0.95, 1.14), clampf((d.left - 0.23) * 10, -9, 0))
		var fizz = arena.burst(at, Color("9ae02a"), 7, 0.03)
		fizz.direction = Vector3.UP
		fizz.spread = 40
		fizz.fastest = 2.2
		fizz.life = 0.5
		e.wound(d.piece, d.at, 14)
		if e.health > 0:
			e.hurt(d.hurts)

func killed() -> void:
	if not on():
		return
	var g: Dictionary = me.weapon()
	if g.stats.has("rolls") and g.get("rolled", 0) < ROLLS:
		g.rolled = g.get("rolled", 0) + 1
		if g.rolled == ROLLS:
			arena.play("knuckle_cup")
	if g.stats.has("returns"):
		g.ammo = mini(g.ammo + g.stats.returns, g.stats.mag)
	if g.stats.has("heals") and not me.down:
		me.mend(g.stats.heals)

# G, with the KNUCKLEBONES: the bones fly off the gun, and five others are there, by chance.
func rolls(g: Dictionary) -> void:
	if g.get("rolled", 0) < ROLLS or me.reloading > 0 or flying:
		me.smith.sound("deny")
		return
	var extras: Dictionary = g.extras.duplicate()
	for place: String in PLACES:
		extras[place] = "bone_%s_%s" % [place, KINDS.pick_random()]
	me.loadout.rebuild(me.slot, g.fit, extras)
	me.loadout.equip(me.slot)
	me.drawn = 9.0
	arena.play("dice_stone")
	arena.play("joints_roll")
	var at: Vector3 = me.hands[0].global_transform * Vector3(0, 0, -0.1)
	for k in 3:
		var chips = arena.burst(at, Color(["e8dcc0", "c9b48a", "8a1412"][k]), [70, 40, 26][k], [0.009, 0.015, 0.009][k])
		chips.fastest = 4
		chips.life = 0.9
	me.kick.speed += Vector3(3.6, randfn(0, 2), randfn(0, 4))
	me.rattle(0.9)

# The jaw snaps with each shot, and the ribs breathe.
func pose() -> void:
	var gun: Node3D = me.hands[0]
	var back: float = me.recoil[0]
	gun.get_node("jaw").rotation.x += 0.5 * back
	gun.get_node("mag").position.z += 0.012 * back
	var dice: Node3D = gun.get_node_or_null("dice") # rattle when the KNUCKLEBONES are ready
	if dice and me.weapon().get("rolled", 0) >= ROLLS:
		dice.position = arena.Guns.Fits.ALL.knuckles.pivots.dice + Vector3(randfn(0, 0.0016), absf(randfn(0, 0.003)), randfn(0, 0.0016))
