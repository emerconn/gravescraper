extends MultiMeshInstance3D
# The sea of clouds around floor 12: columns of white blocks all the way to the horizon, small near the tower and bigger further off, which rise and
# sink slowly. From the lowest floors there are only single clouds between the towers, and the higher the player climbs, the fewer gaps are left. On floors
# 11 to 13 the player stands in the sea or just over the sea, and from there on the sea hides the street. The shader does all the work.

const Kaboom := preload("res://game/kaboom.gd")
const LEVEL := 64.0 # how high the middle of the waves is: floor 11 is at 60, floor 12 at 66
const RINGS := 5 # each twice as wide as the ring before, of blocks twice as big
const FINEST := 2.0 # metres: a block in the innermost ring
const ACROSS := 64 # blocks from one side of a ring to the other
const GAPS := 0.55 # how much of the noise is a gap when the player stands on floor 1
const THICK := 0.0085 # the haze in the middle of the clouds
const PALE := "4a585f" # and the colour of the haze there
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
uniform float sea = 64.0;
uniform float gaps = 0.0;
uniform float stands = 0.0; // how high the player's floor is
uniform vec4 under = vec4(0.0); // the floor from above: from x, z to x, z
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
uniform float shines = 1.0; // how much of the moon is left
uniform vec3 lamp = vec3(1.0, 0.7, 0.4); // of the player's floor
uniform float wind = 0.3;
uniform vec4 crane = vec4(0.0); // x and z of the tower, and x and z of the floor that a crane has carried off from there: no cloud on the whole way
uniform float opens = 0.0; // and how far that hole has opened
uniform vec4 wades = vec4(0.0); // x and z of the giant (colossus.gd), how wide the clouds part there, and how far
varying vec3 at;
varying flat vec3 self; // which column, and how far down the column goes
""" + Kaboom.NOISE + Kaboom.LOOK + """
float past(vec2 p) { return length(max(max(under.xy - p, p - under.zw), 0.0)); } // metres from the player's floor
void vertex() {
	vec4 middle_of = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec2 p = middle_of.xz, drift = vec2(TIME, TIME * 0.6) * (0.8 + wind);
	float n = noise((p + drift) * 0.013) * 0.55 + noise((p - drift * 0.5) * 0.034 + 7.0) * 0.3 + noise((p + drift * 1.4) * 0.09 + 3.0) * 0.15;
	float top = sea + (n - 0.5) * 18.0 + (hash(p) - 0.5) * 1.6;
	float full = clamp((n - gaps) / 0.14, 0.0, 1.0);
	vec2 way = crane.zw - crane.xy, off = p - crane.xy;
	off -= way * clamp(dot(off, way) / max(dot(way, way), 0.01), 0.0, 1.0);
	full *= 1.0 - opens * smoothstep(130.0, 95.0, length(off) + (n - 0.5) * 60.0); // or nobody sees the crane, and the chains up to the crane (the user, twice)
	vec2 to_giant = wades.xy - middle, there = p - middle;
	there -= to_giant * clamp(dot(there, to_giant) / max(dot(to_giant, to_giant), 0.01), 0.0, 1.0); // and all the way to the player's floor
	full *= 1.0 - wades.w * smoothstep(1.2, 0.7, (length(there) + (n - 0.5) * 40.0) / max(wades.z, 1.0));
	float bottom = sea - 4.0 - hash(p + 5.0) * 2.5 * full;
	top = mix(bottom + 0.5, max(top, bottom + 1.0), full);
	// Around the player's floor the sea lies lower, so nobody ever fights in a cloud. A floor far below has the whole sea overhead, and floor 10 only a gap.
	top = min(top, mix(200.0, stands - 3.5 + max(past(p) - 2.0, 0.0) * mix(1.6, 0.42, smoothstep(54.0, 60.0, stands)), smoothstep(44.0, 52.0, stands)));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y = mix(bottom, top, VERTEX.y + 0.5);
	at = full > 0.0 && top > bottom ? at : middle_of.xyz;
	self = vec3(p, bottom);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	float far = length(to);
	vec3 n = normalize(cross(dFdx(at), dFdy(at)));
	n *= -sign(dot(n, to));
	n = step(vec3(0.7), abs(n)) * sign(n);
	float deep = clamp((sea + 4.0 - at.y) / 9.0, 0.0, 1.0); // dark between the waves
	float grain = 0.88 + 0.24 * mix(hash(floor((at + n * -0.05).xz * 2.0) + floor(at.y * 2.0) * 7.0), 0.5, clamp(far / 90.0, 0.0, 1.0)); // small blocks in the big blocks
	float bright = (0.9 + 0.2 * hash(self.xy + 9.0)) * grain;
	vec3 color = mix(haze * 0.9, haze + vec3(0.23, 0.265, 0.28) * (1.0 - fire * 0.75), 1.0 - deep) * (n.y > 0.5 ? 1.0 : n.y < -0.5 ? 0.42 : 0.8);
	color += vec3(0.33, 0.39, 0.4) * max(dot(n, moon), 0.0) * shines * (1.0 - deep * 0.8) * step(-0.5, n.y);
	// Light from inside: the city's lamps down there, one block of the city warm and the next cold, and the lamps on the player's floor.
	vec2 block = floor((self.xy - middle) / 54.0 + 0.5);
	vec3 town = mix(vec3(0.62, 0.36, 0.14), vec3(0.2, 0.42, 0.46), step(0.68, hash(block + 3.0))) * lit(self.xy) * smoothstep(0.25, 0.8, noise(self.xy * 0.045 + 11.0));
	color += town * (n.y < -0.5 ? 0.42 : deep * deep * 0.55);
	color += lamp * exp(-past(self.xy) / 7.0) * smoothstep(20.0, 4.0, abs(at.y - stands)) * 0.3 * power;
	// Lightning: the clouds around the bolt are white from inside, and the rest of the sea is a little lighter.
	color += PALE * flash * (0.12 + 1.5 * exp(-distance(self.xy, struck.xz) / 60.0) * (0.55 + 0.45 * hash(self.xy + floor(flash * 6.0)))) * (1.0 - deep * 0.4);
	// The burning city, from below and from the side of the KABOOM.
	float facing = max(dot(n, normalize(vec3(zero.x - at.x, 90.0, zero.y - at.z))), 0.0);
	color += vec3(1.25, 0.48, 0.08) * fire * (facing * 0.45 + (0.2 + 0.8 * deep) * (0.35 + 0.65 * noise(self.xy * 0.03 + clock * 0.4)) * 0.8) + vec3(5.0, 3.5, 1.9) * glare * facing;
	color = mix(color * bright, haze + blaze(normalize(to)), smoothstep(500.0, 1000.0, far)); // no edge at the horizon
	ALBEDO = to_light(through_air(color, eye, to / far, far));
}
"""

var city: Node3D
var opens := 0.0 # how far the hole around a crane has opened
var torn := 0.0 # and how far the tower that falls against the player's floor has torn the sea open (bridge.gd)
var stands := 0.0 # how high the player's floor is, sliding from one floor to the next

func setup(from: Node3D, moon: Vector3) -> void:
	city = from
	var columns := []
	for ring in RINGS:
		var wide := FINEST * 2 ** ring
		for x in ACROSS:
			for z in ACROSS:
				var off := Vector2(x, z) + Vector2.ONE * (0.5 - ACROSS / 2.0)
				if ring == 0 or maxf(absf(off.x), absf(off.y)) > ACROSS / 4.0: # the rings before fill the middle
					columns.append([Vector3(wide, 1, wide), city.middle + Vector3(off.x * wide, LEVEL, off.y * wide), 0.0, Color()])
	multimesh = city.boxes(columns, block())
	material_override = city.arena.shaded(LOOK, {moon = moon, sea = LEVEL})

# A box with 8 corners instead of 24: the shader works out which way a side looks.
static func block() -> ArrayMesh:
	var corners := PackedVector3Array()
	for i in 8:
		corners.append(Vector3(i & 1, i >> 1 & 1, i >> 2) - Vector3.ONE / 2)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = corners
	all[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 3, 0, 3, 2, 5, 4, 6, 5, 6, 7, 4, 0, 2, 4, 2, 6, 1, 5, 7, 1, 7, 3, 2, 3, 7, 2, 7, 6, 4, 5, 1, 4, 1, 0])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

func stands_on(plan: Array) -> void:
	var all: Rect2 = plan.reduce(func(a: Rect2, b: Rect2) -> Rect2: return a.merge(b))
	if material_override:
		material_override.set_shader_parameter("under", Vector4(all.position.x, all.position.y, all.end.x, all.end.y))

# How deep in the clouds the player's floor is: 1 on floor 11, half on floor 12.
func depth() -> float:
	return clampf(1 - absf(stands - 60) / 12, 0, 1) if visible else 0.0

# The weather there: white air, but never thicker than on a floor with mist, and thinner in a room.
func within(weather: Dictionary) -> Dictionary:
	var deep := depth() * (0.5 if city.arena.shell else 1.0)
	return weather.merged({fog = lerpf(weather.fog, maxf(weather.fog, THICK), deep), haze = Color(weather.haze).lerp(Color(PALE), deep * 0.6).to_html(false)}, true)

func step(delta: float, lamp: Color, shines: float) -> void:
	var arena: Node3D = city.arena
	var y: float = arena.floor_y(maxi(arena.wave, 1)) + arena.lean.gone.y
	if arena.collapse:
		y = minf(y, arena.player.position.y)
	stands = lerpf(stands, y, 1 - exp(-delta * 0.9)) if absf(y - stands) < 20 else y
	visible = not arena.worm.gullet and not city.is_below() and not (arena.collapse and arena.collapse.wayout) or not arena.loaded # the player's grave has a clear sky, and the sea is drawn once behind the menu
	var s: ShaderMaterial = material_override
	s.set_shader_parameter("stands", stands)
	torn = move_toward(torn, float(arena.goal != null and arena.goal.bridge != null and arena.goal.bridge.t >= 0), delta * 0.3)
	s.set_shader_parameter("gaps", maxf(lerpf(GAPS, 0.0, clampf(stands / 54, 0, 1)), maxf(city.topple.opens, smoothstep(0, 1, torn)) * 0.95)) # a falling tower tears the sea open
	opens = move_toward(opens, float(arena.crane != null or stands < LEVEL and (arena.slab != null or arena.next != null and arena.Floors.plan_of(arena.tower_seed, arena.wave + 1) == "crane")), delta * 0.5)
	# The floor never moves: when the crane carries the floor off, the city goes the other way, clouds and all. So where the floor is over the city says `outside`. Before, the hole stayed over
	# the tower, and the chains went up into closed clouds.
	var here: Vector3 = city.outside.affine_inverse() * (arena.crane.middle if arena.crane else arena.slab.middle if arena.slab else arena.player.position)
	s.set_shader_parameter("crane", Vector4(city.middle.x, city.middle.z, here.x, here.z))
	s.set_shader_parameter("opens", opens)
	s.set_shader_parameter("wades", city.colossus.parts_clouds())
	s.set_shader_parameter("lamp", Vector3(lamp.r, lamp.g, lamp.b))
	s.set_shader_parameter("shines", shines)
	s.set_shader_parameter("wind", city.now.wind)
