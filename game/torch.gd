extends RefCounted
# The light of the flashlight on a gun (sets.gd), and the shadow that the gun's own barrel throws into that light. Lamp and barrel move together, so the shadow stands still in the
# beam: a picture that the lamp carries (light_projector), worked out once for each gun with the gun's parts. The unseen twins that throw the player's shadow (shade.gd) follow a
# beat behind, and the barrel's shadow hopped from side to side while the player aimed (the user). So a lamp leaves out the twins of the player who carries the lamp.

const Armory := preload("res://game/armory.gd")
const Fits := preload("res://game/fits.gd")
const Gore := preload("res://game/gore.gd")
const Sets := preload("res://game/sets.gd")
const MINE := 1 << 16 # the render layer of the player's own twins,
const FRIENDS := 1 << 17 # and of a friend's
const ANGLE := 25.0
const DOTS := 96 # across the picture
const LENS := 0.013 # metres from the middle of the lens to the edge. The nearer the barrel is to the lens, the softer the shadow's edge
const POINTS := 14 # of the lens, each with a separate sharp shadow. All together make the soft edge
const DARKEST := 0.06 # what the wall throws back
const NEAR := -0.004

static var pictures := {} # gun, special attachment and parts: the picture, or null while the other thread still draws
static var waiting := {} # the same: all lamps that wait for the picture. A pair of pistols has two

# A lantern shines all around.
static func light(torch: String, id: String, fit: String, parts: Dictionary, whose := MINE) -> Light3D:
	var lamp: Light3D
	if Sets.ALL[torch].gun == "scythe":
		lamp = OmniLight3D.new()
		lamp.light_color = Color("ffd8a0")
		lamp.light_energy = 3.2
		lamp.omni_range = 15.0
		lamp.omni_attenuation = 0.9
	else:
		lamp = SpotLight3D.new()
		lamp.light_color = Color("fff0d2")
		lamp.light_energy = 7.0
		lamp.spot_range = 30.0
		lamp.spot_angle = ANGLE
		lamp.spot_attenuation = 0.7
		lamp.spot_angle_attenuation = 0.8
		var key := [id, fit, parts.values()]
		if key not in pictures:
			pictures[key] = null
			waiting[key] = []
			Gore.later(shadow.bind(boxes(torch, id, fit, parts)), func(dots: PackedByteArray) -> void:
				pictures[key] = ImageTexture.create_from_image(Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_RGBA8, dots))
				for waits: WeakRef in waiting[key]:
					if waits.get_ref():
						waits.get_ref().light_projector = pictures[key]
				waiting.erase(key))
		lamp.light_projector = pictures[key]
		if not pictures[key]:
			waiting[key].append(weakref(lamp)) # the player may have another gun by then
	lamp.light_specular = 0.4
	lamp.shadow_caster_mask = 0xFFFFFFFF & ~whose
	return lamp

# Everything on the gun but the flashlight, as the lens sees the thing: [where and how turned, half the size].
static func boxes(torch: String, id: String, fit: String, parts: Dictionary) -> Array:
	var lens: Vector3 = Sets.ALL[torch].lens
	var all := []
	for b: Array in Armory.MODELS[id].parts + (Fits.ALL[fit].parts if fit else []):
		all.append([Transform3D(Basis.from_euler(b[4] if b.size() > 4 and b[4] else Vector3.ZERO), b[2] - lens), b[1] / 2])
	for part: String in parts.values():
		if part != torch:
			for b: Array in Sets.ALL[part].boxes:
				all.append([Transform3D(Basis.from_euler(b[4]), b[1] - lens), b[0] / 2])
	return all

# How bright each spot of the beam is, as seen from the lens. On the other thread.
static func shadow(all: Array) -> PackedByteArray:
	var hidden := PackedInt32Array() # for each dot: from which points of the lens the barrel hides the dot, a bit for each point
	hidden.resize(DOTS * DOTS)
	var wide: float = tan(deg_to_rad(ANGLE))
	for k: int in POINTS:
		var a: float = float(k) * 2.4
		var out: float = LENS * sqrt((float(k) + 0.5) / float(POINTS))
		var from := Vector3(cos(a) * out, sin(a) * out, 0.0)
		for b: Array in all:
			var at: Transform3D = b[0]
			var half: Vector3 = b[1]
			var seen := PackedVector2Array()
			for i: int in 8:
				var p := at * (half * Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)) - from
				if p.z < NEAR:
					seen.append(Vector2(p.x, -p.y) / (-p.z * wide))
				for bit: int in [1, 2, 4]: # where an edge comes past the lens
					if not i & bit:
						var j: int = i | bit
						var q := at * (half * Vector3(1.0 if j & 1 else -1.0, 1.0 if j & 2 else -1.0, 1.0 if j & 4 else -1.0)) - from
						if (p.z < NEAR) != (q.z < NEAR):
							var cut := p.lerp(q, (NEAR - p.z) / (q.z - p.z))
							seen.append(Vector2(cut.x, -cut.y) / (-NEAR * wide))
			if seen.size() > 2:
				fill(hidden, Geometry2D.convex_hull(seen), 1 << k)
	var dots := PackedByteArray()
	dots.resize(DOTS * DOTS * 4)
	for i: int in hidden.size():
		var many: int = 0
		var bits: int = hidden[i]
		while bits:
			many += 1
			bits &= bits - 1
		var bright: int = roundi(255.0 * lerpf(1.0, DARKEST, float(many) / float(POINTS)))
		for c: int in 3:
			dots[i * 4 + c] = bright
		dots[i * 4 + 3] = 255
	return dots

# Row by row, between the left and the right side of the shape.
static func fill(hidden: PackedInt32Array, shape: PackedVector2Array, bit: int) -> void:
	for y: int in DOTS:
		var here: float = (float(y) + 0.5) * 2.0 / float(DOTS) - 1.0
		var left := INF
		var right := -INF
		for i: int in shape.size() - 1:
			var p: Vector2 = shape[i]
			var q: Vector2 = shape[i + 1]
			if (p.y <= here) != (q.y <= here):
				var x: float = lerpf(p.x, q.x, (here - p.y) / (q.y - p.y))
				left = minf(left, x)
				right = maxf(right, x)
		for x: int in range(maxi(ceili((left + 1.0) * float(DOTS) * 0.5 - 0.5), 0), mini(floori((right + 1.0) * float(DOTS) * 0.5 - 0.5), DOTS - 1) + 1) if left < 1.0 and right > -1.0 else []:
			hidden[y * DOTS + x] |= bit
