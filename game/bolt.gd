extends MultiMeshInstance3D
# Lightning. The bolt comes down on one of the towers, or on the player's own roof, and for an instant the bolt is the only light there is: the bolt borrows the
# moon and puts the moon where the bolt stands, low, so every body is a black shape before the bolt and the shadows reach to the player's feet. Then the
# tower the bolt hit goes dark from the top down, and the tower's lights stagger back on half a minute later.
# city.gd says when. Never more than three flashes a second, no matter how many are asked for, and no flash all white for longer than
# HOLDS: more than that makes some people ill.

const Settings := preload("res://game/settings.gd")
const BOXES := 260 # one bolt with everything that grows on the bolt
const HOLDS := 0.05 # seconds at full brightness
const POWER := 7.0 # of the moon while the moon is a bolt
const NEAR := 26.0 # metres from the player: only a bolt that comes down so near turns the picture black, white and red (the user)
const STARK := 0.22 # brighter than that the bolt leaves only black, white and blood
const LOW := Vector2(15, 24) # degrees over the horizon that the bolt's light comes from. Any higher and nobody has a long shadow
const FAR := Vector2(70, 340) # metres to a tower worth hitting
const SOUND := 343.0 # metres a second
const MOST_DARK := 4 # towers at once
const GOES := 2.4 # seconds until all of one is dark
const STAYS := Vector2(16, 32) # and the tower stays dark for so long
const COMES := 6.0 # and this long until the tower's last floor is lit again
const PALE := Color(0.78, 0.86, 1.0)
const HOME := 0.42 # share of bolts that hit the player's own roof. With 0.14 the user never saw one (2026-12-30)
const REACH := Vector2(6, 26) # metres from the player, for bolts on the roof
const HIDDEN := 0.12 # share of the rest that stay behind the clouds,
const CRAWLS := 0.16 # that run across the whole sky over you and hit nothing,
const FORKS := 0.25 # and that hit two towers at once
const RUNS := 0.42 # seconds until the bolt is all the way across
const WAKES := 1.7 # seconds a lamp stutters until the lamp is steady again
const SPITS := 5.0 # seconds that a burst lamp goes on spitting

# What the bolt does to everything outside. Belongs into the shader code of everything outside (LOOK in kaboom.gd).
const LIGHT := """
uniform float flash = 0.0; // how bright lightning is right now
uniform vec3 struck = vec3(0.0, 100.0, -600.0); // and what the bolt stands on
const vec3 PALE = vec3(0.78, 0.86, 1.0);
// The air that way: white around the bolt, and what stands before the bolt stays dark.
vec3 lit_air(vec3 from, vec3 d, float far) {
	if (flash < 0.002) { return vec3(0.0); }
	float level = max(length(d.xz), 0.001);
	vec2 to = struck.xz - from.xz;
	float along = dot(to, d.xz) / level;
	float aside = length(to - d.xz / level * max(along, 0.0));
	float beyond = smoothstep(0.5, 1.15, far * level / max(along, 1.0));
	float near_bolt = 1.0 / (1.0 + aside * aside / 900.0);
	float blinds = smoothstep(0.82, 1.0, flash); // all white for an instant, and then the player sees the bolt in the white
	return PALE * flash * (0.12 + (near_bolt * mix(0.45, 4.0, blinds) + exp(-aside / 300.0) * mix(0.72, 1.5, blinds)) * beyond);
}
// How much of the bolt's light falls on a wall there. The bolt is a line and not a point, so the bolt is always level with the player.
vec3 struck_by(vec3 p, vec3 n) {
	if (flash < 0.002) { return vec3(0.0); }
	vec2 to = struck.xz - p.xz;
	float far = length(to);
	return PALE * flash * (max(dot(n.xz, to / max(far, 1.0)), 0.0) * 11.0 / (1.0 + far / 60.0) + 14.0 * exp(-distance(p, struck) / 13.0));
}
"""
# Which floors of a tower are out: from the top down, and then the floors come back in any order.
const DARK := """
uniform vec4 blown[4]; // towers: where, how far down the tower is dark, and how many of the tower's floors are lit again. Less than 0: every lamp in the tower burns, down to there
vec2 dark_from(vec2 p) {
	for (int i = 0; i < 4; i++) {
		if (max(abs(p.x - blown[i].x), abs(p.y - blown[i].y)) < 10.0) { return blown[i].zw; }
	}
	return vec2(1e6, 1.0);
}
"""
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
uniform float heat = 0.0;
uniform float side = 0.0; // how much of that the bolt's branches have
uniform float grown = 1.0; // how far down the bolt has come
uniform float now = 0.0; // for what's only there until a time given per block (shock.gd)
uniform float rim = 0.0; // 1: only the middle of each block is white, and the rest of the block blue
// INSTANCE_CUSTOM: how hot, or less than 0: how dark a shadow the block is. How far down. How many metres nearer to the player's eyes than the block is, so that
// bones shine through a body's skin. And until when: 0 is for good.
varying flat float hot;
varying flat float shade;
varying flat float around;
varying vec3 cube;
void vertex() {
	cube = VERTEX;
	around = step(INSTANCE_CUSTOM.z, 0.3); // bones are white all over
	float left = INSTANCE_CUSTOM.w > 0.0 ? INSTANCE_CUSTOM.w - now : 1.0;
	shade = max(-INSTANCE_CUSTOM.x, 0.0) * step(0.0, left);
	hot = heat * (INSTANCE_CUSTOM.x > 0.9 ? 1.0 : max(INSTANCE_CUSTOM.x, 0.0) * side) * clamp(left * 18.0, 0.0, 1.0);
	VERTEX *= step(INSTANCE_CUSTOM.y, grown) * step(0.004, hot + shade);
	VERTEX.xz *= shade > 0.0 ? 1.0 : 0.55 + 0.45 * min(hot, 1.0); // the bolt cools and gets thinner
	vec4 seen = VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	vec4 there = PROJECTION_MATRIX * seen;
	vec4 nearer = PROJECTION_MATRIX * vec4(seen.xyz * (1.0 - INSTANCE_CUSTOM.z / max(length(seen.xyz), 0.01)), 1.0);
	POSITION = vec4(there.xy, nearer.z / nearer.w * there.w, there.w);
}
void fragment() {
	float out_there = rim * around * step(0.17, min(abs(cube.x), abs(cube.z)));
	ALBEDO = mix(mix(vec3(0.3, 0.38, 1.0), vec3(1.0), smoothstep(0.08, 0.5, hot)) * 3.4, vec3(0.05, 0.3, 1.0) * 1.7, out_there) * hot;
	ALPHA = shade; // the bolt covers nothing behind the bolt, but for a shadow
	ALBEDO = to_light(ALBEDO);
}
"""

var city: Node3D
var arena: Node3D
var t := 99.0 # seconds since the bolt came down
var level := 0.0 # how bright the bolt is, 0-1
var after := 0.0 # how dark the night is once the bolt is over, 0-1: the moon goes home in that dark
var strokes := [] # [when, how bright, how fast the stroke fades]
var pulses := [] # when the last few were
var clock := 0.0
var way := Vector3.ZERO # towards the bolt's light, from the player's floor. Zero: the moon stays in place
var foot := Vector3(0, 100, -600) # what the bolt stands on, in the city's own places
var falls := 0.07 # seconds until the whole bolt is there
var doused := [] # the lamps up here that have gone out for a moment: [light, what the player sees of the lamp, how the lamp looks, seconds until the lamp is steady, how bright the lamp was, which stutter, and how long the stutter takes]
var sheet := false # only a flash, somewhere behind the clouds
var close := false # on your own roof
var seen := 1.0 # how much of the bolt's light gets to where the player is: hardly any deep inside a building
var dark := [] # towers the bolt has put out: {at, top, t, stays}
var lamp := OmniLight3D.new() # where the bolt hits the player's roof
var landed := Vector3.INF # where on the player's own roof
var smashed: Array[Vector3] = [] # lamps of this floor that a bolt has hit, for a friend who comes later
var hits := false # something up here, and not only near you
var stub := Vector3.ZERO # what's left of a lamp
var spits := 0.0 # seconds that the lamp still will spit

func setup(from: Node3D) -> void:
	city = from
	arena = city.arena
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = BOXES
	material_override = city.arena.shaded(LOOK)
	city.film.make(city.Film.STARK)
	custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.light_color = PALE
	lamp.omni_range = 22
	lamp.light_energy = 0
	lamp.hide()
	add_child(lamp)
	put_out(0)

# --- When the bolt comes ---

# A bolt without a cause, out of a storm.
func comes() -> void:
	var at: Variant = rod() if randf() < HOME and (not arena.coop or arena.coop.leads()) else null
	if at != null:
		if arena.coop: # the same one for all of you
			arena.coop.net.tell("sky", [at, true])
		home(at)
	else:
		var dice := randf()
		if dice < HIDDEN:
			glow(0.6)
			thunder(randf_range(1.8, 3.2), -3, "cloud_roll")
		elif dice < HIDDEN + CRAWLS and not is_inside():
			crawl()
		else:
			strike()

# Comes down on a tower, or on the player's roof if the caller says where. at: on the player's floor. The bolt never touches the lamps for anybody else (haunt.gd, smith.gd).
func strike(at: Variant = null) -> void:
	close = at != null
	hits = false
	sheet = false
	seen = 1.0
	var eye: Vector3 = city.outside.affine_inverse() * arena.player.camera.global_position
	if close:
		landed = at
		foot = city.outside.affine_inverse() * (at as Vector3)
		lamp.position = foot + Vector3.UP * 0.4
		way = (at - arena.player.position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 1 else -arena.player.basis.z
	else:
		var hit := aim(eye)
		if hit.is_empty():
			glow()
			return
		foot = hit.foot
		way = (city.outside.basis * (foot - eye) * Vector3(1, 0, 1)).normalized()
		goes_dark(hit)
	way = low(way, randf_range(LOW.x, LOW.y) if not close else 26.0)
	falls = 0.07
	build(eye)
	begin(1.0)
	var far := eye.distance_to(foot)
	if close:
		thunder(0.25, 3.0, "city_crack")
	else:
		thunder(far / SOUND, lerpf(5, -2, smoothstep(FAR.x, FAR.y, far)), "city_crack" if far < 180 else "city_roll")
		arena.only_here(knock_off.bind(city.outside * foot, clampf(far * 0.008, 0.6, 2.4)))

# What the bolt breaks off the top of a tower, burning, and that falls down the tower's side.
func knock_off(at: Vector3, big: float) -> void:
	var b = arena.burst(at, Color("ffc890"), 34, big)
	b.shine = 4.0
	b.direction = Vector3.UP
	b.spread = 100
	b.slowest = 6
	b.fastest = 34
	b.gravity = -26
	b.life = 2.6
	b.smallest = 0.4
	b.shrinks = true

# From one end of the sky to the other, under the clouds: the player sees the bolt run overhead, and then the whole bolt at once.
func crawl() -> void:
	close = false
	hits = false
	sheet = false
	seen = 1.0
	var eye: Vector3 = city.outside.affine_inverse() * arena.player.camera.global_position
	var ahead: Vector3 = city.outside.basis.inverse() * -arena.player.basis.z * Vector3(1, 0, 1)
	ahead = ahead.normalized().rotated(Vector3.UP, randf_range(-0.3, 0.3))
	var across := ahead.cross(Vector3.UP) * (1 if randf() < 0.5 else -1)
	var high: float = maxf(eye.y + 190, city.STREET + 420)
	var from := eye + ahead * randf_range(330, 420) - across * randf_range(260, 360)
	var to := eye + ahead * randf_range(40, 160) + across * randf_range(260, 360)
	from.y = high
	to.y = high
	foot = (from + to) / 2
	way = low(city.outside.basis * (foot - eye) * Vector3(1, 0, 1), 27.0)
	falls = RUNS
	var all := []
	var trunk := crooked(from, to, 5, 0.17)
	for i in trunk.size() - 1:
		all.append([trunk[i], trunk[i + 1], 3.4, 1.0, float(i) / trunk.size()])
	for k in 12: # fingers that feel the way to all sides, and some fingers down
		var i := randi_range(1, trunk.size() - 4)
		var out_there := (to - from).normalized().rotated(Vector3.UP, randf_range(0.4, 1.3) * (1 if k % 2 else -1)) + Vector3.DOWN * randf_range(0.0, 0.7)
		branch(all, trunk[i], trunk[i] + out_there * randf_range(90, 230), randf_range(1.4, 2.4), float(i) / trunk.size(), 3)
	draw(all)
	begin(0.9)
	var pass_by: Vector3 = city.outside.basis * across * 9
	var overhead: Vector3 = arena.player.camera.global_position + Vector3.UP * 6
	var tear: Node = arena.play("sky_tear", overhead - pass_by)
	if tear:
		tear.create_tween().tween_property(tear, "global_position", overhead + pass_by, RUNS)
	thunder(foot.distance_to(eye) / SOUND, 1, "city_roll", pass_by)

# A flash without a bolt: somewhere behind the clouds, or because something else is that bright. from: that, on your floor.
func glow(much := 0.8, from: Variant = null) -> void:
	sheet = true
	close = false
	hits = false
	seen = 1.0 if not is_inside() else 0.5
	var eye: Vector3 = arena.player.camera.global_position
	way = (from - eye) * Vector3(1, 0, 1) if from != null else -arena.player.basis.z.rotated(Vector3.UP, randf_range(-1.2, 1.2))
	way = low(way.normalized() if way.length() > 0.5 else Vector3.FORWARD, 30.0)
	foot = city.outside.affine_inverse() * (eye + way * Vector3(1, 0, 1) * 700)
	begin(much)

static func low(to: Vector3, degrees: float) -> Vector3:
	return (to.normalized() + Vector3.UP * tan(deg_to_rad(degrees))).normalized()

# The bolt flickers, and never the same way twice.
func begin(much: float) -> void:
	t = -falls if not sheet else 0.0 # seconds until the bolt is down
	strokes.clear()
	pulses = pulses.filter(func(when: float) -> bool: return clock - when < 1.0)
	var when := 0.0
	for k in mini(randi_range(2, 3) if not Settings.now.soft else 1, 3 - pulses.size()): # one calm stroke for a player who can't stand flashes
		strokes.append([when, much * (1.0 if k == 0 else randf_range(0.55, 1.0)), randf_range(13, 22)])
		pulses.append(clock + when)
		when += randf_range(0.11, 0.3)
	if strokes and randf() < 0.45: # the last stroke fades slowly
		strokes[-1][2] = randf_range(5, 8)

func thunder(late: float, louder: float, cue: String, across := Vector3.ZERO, direction := Vector3.ZERO) -> void:
	var there: Vector3 = (way if direction == Vector3.ZERO else direction) * Vector3(1, 0, 1)
	get_tree().create_timer(maxf(late, 0.02), false).timeout.connect(func() -> void:
		if not is_instance_valid(arena) or not arena.is_inside_tree() or arena.over:
			return
		var sky: Vector3 = arena.player.camera.global_position + there * 7 + Vector3.UP * 4
		var sound: Node = arena.play(cue, sky + across, randf_range(0.87, 1.08), louder)
		if sound is AudioStreamPlayer3D:
			sound.unit_size = 40.0
			if across != Vector3.ZERO:
				sound.create_tween().tween_property(sound, "global_position", sky - across, 1.85)) # the thunder is just as loud wherever the player goes

# --- On your own roof ---

# A tall point nearby that the bolt could hit: a lamp, the top of a derrick, the crane.
func rod() -> Variant:
	if arena.over or arena.next or arena.collapse or is_inside():
		return null
	var all: Array[Vector3] = []
	for l in arena.level.get_children():
		if l is OmniLight3D and l.has_meta("shine") and l.light_energy > 0.5 and is_instance_valid(l.get_meta("shine")):
			all.append(l.get_meta("shine").global_position + Vector3.UP * 0.2)
	if arena.rig and is_instance_valid(arena.rig.flare):
		all.append(arena.rig.flare.global_position - Vector3.UP * 2)
	if is_instance_valid(arena.mast) and arena.mast.up > 0.95:
		all.append(arena.mast.arm.global_transform * (Vector3.UP * arena.mast.Look.TOWER))
	var me: Vector3 = arena.player.position
	var ahead: Vector3 = -arena.player.basis.z
	all = all.filter(func(p: Vector3) -> bool:
		var far := Vector2(p.x - me.x, p.z - me.z).length()
		if far < REACH.x or far > REACH.y + maxf(p.y - me.y - 6, 0) or (p - me).dot(ahead) < far * 0.45:
			return false
		var eye: Vector3 = arena.player.camera.global_position
		return arena.ray(eye, p + (eye - p).normalized() * 0.9 + Vector3.UP * 0.3, arena.WORLD).is_empty())
	return all.pick_random() if all else null

# The bolt hits the player's roof. at: the top of what the bolt hits.
func home(at: Vector3) -> void:
	strike(at)
	hits = true
	arena.only_here(burst.bind(at))
	var me: CharacterBody3D = arena.player
	var far := at.distance_to(me.position)
	var hard := clampf(1.5 - far / 24, 0.35, 1.2)
	me.rattle(1.35 * hard)
	me.neck.speed += Vector3(-1.4, 0.5, 0.5) * hard * arena.hud.movement.value # you flinch, too
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.position.distance_to(at) < 34:
			e.flinch = 1.0
			e.jolt += Vector3(0.45, randf_range(-0.5, 0.5), randf_range(-0.2, 0.2))
			e.pacing = 0.0
			e.pacing_left = randf_range(0.5, 1.1)
	dip()
	if arena.play("roof_bolt", at, randf_range(0.92, 1.05)) and far < NEAR:
		arena.sounds.Mixer.under_thunder(get_tree(), 1.0 - smoothstep(REACH.x, NEAR, far))

# One lamp in three breaks for good, or a storm would put out the whole floor. The same lamps for all friends.
func breaks_for_good(at: Vector3) -> bool:
	return hash([Vector3i(at * 4), arena.wave]) % 3 == 0

# Sparks, white and then orange, what the bolt hit in pieces, and smoke.
func burst(at: Vector3) -> void:
	for k in 5:
		var b = arena.burst(at, Color(["dcecff", "9fd0ff", "ffb450", "ff7a20", "5e574c"][k]), [50, 34, 60, 34, 20][k], [0.12, 0.2, 0.08, 0.13, 0.22][k])
		b.direction = Vector3.UP
		b.spread = [170, 120, 95, 70, 80][k]
		b.slowest = [4, 1, 2, 3, 2][k]
		b.fastest = [19, 10, 10, 15, 10][k]
		b.life = [0.4, 0.25, 1.7, 1.2, 1.3][k]
		b.shine = [5.0, 5.0, 3.5, 3.0, 0.0][k]
		b.smallest = 0.4
		b.shrinks = k < 4
	for k in 2:
		var smoke = arena.burst(at + Vector3.UP * 0.2, Color(["1c1e22", "3a3c40"][k]), 11, 0.42)
		smoke.direction = Vector3.UP
		smoke.spread = 28
		smoke.slowest = 0.4
		smoke.fastest = 2.6 + k
		smoke.gravity = 0.8
		smoke.damping = 0.6
		smoke.life = 2.4
		smoke.smallest = 0.4
		smoke.shrinks = true
	var under: Dictionary = arena.ray(at + Vector3.UP, at + Vector3.DOWN * 7, arena.WORLD)
	if under:
		arena.splat(under.position, under.normal, 1.6, arena.SOOT, 1)
	for l in arena.level.get_children():
		if l is OmniLight3D and l.has_meta("shine") and is_instance_valid(l.get_meta("shine")) and l.get_meta("shine").global_position.distance_to(at) < 0.8:
			stub = at
			spits = SPITS
			if breaks_for_good(at):
				smash(l)
				arena.play("lamp_shards", at)

# The lamp is dead for good.
func smash(l: OmniLight3D) -> void:
	var shine: MeshInstance3D = l.get_meta("shine")
	shine.material_override = arena.slate
	shine.scale = Vector3(0.7, 0.45, 0.7)
	arena.rush.lamps = arena.rush.lamps.filter(func(o: Dictionary) -> bool: return o.get("light") != l)
	arena.rush.held.erase(l)
	smashed.append(l.position)
	l.queue_free()

# What bolts had smashed on this floor before the player came to the friends.
func smashed_before(all: Array) -> void:
	for at: Variant in all.slice(0, 20):
		for l in arena.level.get_children():
			if at is Vector3 and l is OmniLight3D and l.has_meta("shine") and is_instance_valid(l.get_meta("shine")) and not l.is_queued_for_deletion() and l.position.distance_to(at) < 0.1:
				smash(l)

# Every lamp up here goes out, and the lamps stagger back on. A lamp that rush.gd or haunt.gd holds stays held.
func dip() -> void:
	light_up(99.0)
	arena.play("lamp_sag")
	for l in arena.level.get_children():
		if l is OmniLight3D and l.has_meta("shine") and l.visible and is_instance_valid(l.get_meta("shine")) and not l.is_queued_for_deletion() and not arena.rush.held.has(l) and not (arena.haunt and arena.haunt.holds(l)):
			var long := WAKES * randf_range(0.7, 1.35)
			var late := randf_range(0.5, 1.9) + long
			var dice := randi()
			for shine: MeshInstance3D in [l.get_meta("shine")] + l.get_meta("and", []):
				doused.append([l, shine, shine.material_override, late, l.light_energy, dice, long])
				shine.material_override = arena.slate
			l.hide()

# How bright a lamp is so many seconds after the current is back (the user, 2026-12-30: "flicker ... realistically"): weak strikes first, then the lamp holds, with dropouts that get
# rarer, then too bright for an instant, and steady. dice: each lamp stutters in another way. For a player who can't stand flashes the lamp only gets brighter.
static func wakes(dice: int, since: float, long := WAKES) -> float:
	var u := since / long
	if u >= 1:
		return 1.0
	if u <= 0:
		return 0.0
	if Settings.now.soft:
		return smoothstep(0, 1, u)
	if u > 0.86:
		return lerpf(1.3, 1.0, (u - 0.86) / 0.14)
	var slot := int(since / 0.05)
	if hash([dice, slot]) % 1000 / 1000.0 > lerpf(0.24, 0.95, pow(u / 0.86, 0.8)):
		return 0.03 # the wire still glows
	return lerpf(0.2, 0.95, u) * (0.7 + 0.5 * (hash([slot, dice]) % 100 / 100.0))

func light_up(delta: float) -> void:
	for o: Array in doused:
		var before: float = o[3]
		o[3] -= delta
		if not is_instance_valid(o[0]) or not is_instance_valid(o[1]):
			o[3] = -1.0
			continue
		var much := wakes(o[5], o[6] - o[3], o[6])
		o[0].visible = much > 0.05
		if not arena.rush.held.has(o[0]) and not (arena.haunt and arena.haunt.holds(o[0])):
			o[0].light_energy = o[4] * much
			o[1].material_override = o[2] if much > 0.35 else arena.slate
			if delta < 1 and o[1] == o[0].get_meta("shine"):
				if o[3] < o[6] and before >= o[6] and o[1].global_position.distance_to(arena.player.position) < 14: # the first weak strike
					arena.play("lamp_stutter", o[1].global_position, randf_range(0.87, 1.18))
				if o[3] < o[6] * 0.14 and before >= o[6] * 0.14:
					arena.play("lamp_return", o[1].global_position, randf_range(0.91, 1.1))
	doused = doused.filter(func(o: Array) -> bool: return o[3] > 0)

func spit(delta: float) -> void:
	var before := spits
	spits -= delta
	if int(before * 3.1) == int(spits * 3.1) or randf() < 0.4 or stub.distance_to(arena.player.position) > 60:
		return
	arena.play("rod_spit", stub, randf_range(0.78, 1.32))
	var b = arena.burst(stub, Color("bfe0ff") if randf() < 0.5 else Color("ffc060"), randi_range(5, 16), 0.05)
	b.shine = 4.0
	b.direction = Vector3.UP
	b.spread = 110
	b.fastest = 4.5
	b.life = 0.8
	b.shrinks = true

# --- Which tower ---

# Mostly a tower that the player can see, behind the enemy the player is looking at, and from where the bolt's light gets to the enemy: with a wall behind the enemy the light
# comes in from the side instead, and the enemies' shadows run along that wall.
func aim(eye: Vector3) -> Dictionary:
	var ahead: Vector3 = city.outside.basis.inverse() * -arena.player.camera.global_basis.z * Vector3(1, 0, 1)
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	var behind := randf() < 0.15 # the player only sees what the light does, on everybody's faces
	var window: Variant = pane_in_sight() if is_inside() else null
	seen = 0.2 if is_inside() and window == null else 1.0
	if window != null:
		ahead = window
		behind = false
	var some := []
	for k in 90:
		var tower: Dictionary = city.tops.pick_random()
		var to: Vector3 = (tower.foot - eye) * Vector3(1, 0, 1)
		var far := to.length()
		if far < FAR.x or far > FAR.y or dark.any(func(d: Dictionary) -> bool: return d.at == tower.at):
			continue
		var facing := to.dot(ahead) / far
		var steep: float = (tower.foot.y - eye.y) / far # the player looks straight ahead, so the best towers end a little above that
		var score := randf() * 0.4 - far / 330 - 2.4 * minf(absf(steep - 0.3), 0.7) + (3 * facing if window != null else 0.0)
		score += float(facing < 0.0) if behind else 1.2 * smoothstep(0.1, 0.85, facing)
		some.append([score, tower, to / far])
	some.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var best := {}
	var most := -INF
	for one: Array in some.slice(0, 9): # the checks below cost time
		var score: float = one[0] + 1.6 * reaches(low(city.outside.basis * one[2], LOW.x)) + (0.0 if is_seen(eye, one[1]) else -0.5)
		if score > most:
			most = score
			best = one[1]
	return best

func is_inside() -> bool:
	return arena.shell != null and arena.shell.is_covered(arena.player.position)

# Out through one of the windows before the player, or behind the player if there's no window ahead: the bolt's light comes in there, in hard shapes across the floor.
func pane_in_sight() -> Variant:
	var eye: Vector3 = arena.player.camera.global_position
	var ahead: Vector3 = -arena.player.basis.z
	var best: Variant = null
	var most := -INF
	for p: Dictionary in arena.shell.panes:
		var at: Vector3 = arena.shell.to_global(p.at)
		var far := eye.distance_to(at)
		var score := (at - eye).normalized().dot(ahead) * 8 - far * 0.5 + randf() * 5
		if far < 24 and score > most and not arena.ray(eye, at - p.out * 0.4, arena.WORLD):
			most = score
			best = p.out.rotated(Vector3.UP, randf_range(-0.5, 0.5))
	return best

# How much of what's before the player gets light from there, 0-1: the floor, and the enemies who stand on the floor.
func reaches(to: Vector3) -> float:
	var me: Vector3 = arena.player.position + Vector3.UP * 0.9
	var ahead: Vector3 = -arena.player.basis.z
	var lit := 0
	for off: Vector2 in [Vector2(0, 3), Vector2(-2.5, 6), Vector2(2.5, 6), Vector2(0, 9), Vector2(-4, 11), Vector2(4, 11)]:
		var at := me + ahead * off.y + ahead.cross(Vector3.UP) * off.x
		lit += int(arena.ray(at, at + to * 34, arena.WORLD | arena.ROOF).is_empty())
	return lit / 6.0

# Whether nothing nearer stands before the tower's top.
func is_seen(eye: Vector3, tower: Dictionary) -> bool:
	var to: Vector3 = tower.foot - eye
	var far := Vector2(to.x, to.z).length()
	var steep := to.y / far
	for o: Dictionary in city.tops:
		var way_there: Vector3 = o.foot - eye
		var along := (way_there.x * to.x + way_there.z * to.z) / far
		if along < 10 or along > far - 15 or absf(way_there.x * to.z - way_there.z * to.x) / far > o.half:
			continue
		if way_there.y / along > steep:
			return false
	return true

# --- What the bolt looks like ---

# From the clouds down to the bolt's foot, crooked at every size, with branches that miss.
func build(eye: Vector3) -> void:
	var high := randf_range(230, 330) if not close else randf_range(150, 200)
	var top := foot + Vector3(randf_range(-0.22, 0.22) * high, high, randf_range(-0.22, 0.22) * high)
	var thick := clampf(foot.distance_to(eye) * 0.013, 0.34, 5.0)
	var all := [] # [from, to, how thick, how bright, when]
	var trunk := crooked(top, foot, 5, 0.15)
	if close: # so near the player sees every bend of the bolt's end, and what comes off the bolt there
		var low: Vector3 = foot + (trunk[-3] - foot).normalized() * 22
		trunk = trunk.slice(0, -3) + crooked(trunk[-4], low, 3, 0.16).slice(1) + crooked(low, foot, 5, 0.17).slice(1)
		for k in 7:
			var from := low.lerp(foot, randf_range(0.1, 0.9))
			branch(all, from, from + Vector3(randfn(0, 1), randf_range(-1.1, 0.1), randfn(0, 1)) * randf_range(2.5, 6), thick * 0.4, 0.95, 3)
	for i in trunk.size() - 1:
		all.append([trunk[i], trunk[i + 1], thick * lerpf(1.15, 0.8, float(i) / trunk.size()), 1.0, float(i) / trunk.size()])
	if not close and randf() < FORKS: # the bolt hits a second tower
		var tower := beside(foot)
		if tower:
			var i := randi_range(7, 14)
			var leg := crooked(trunk[i], tower.foot, 4, 0.16)
			for k in leg.size() - 1:
				all.append([leg[k], leg[k + 1], thick * 0.7, 1.0, float(i + k) / trunk.size()])
			goes_dark(tower)
			var other: Vector3 = city.outside.basis * (tower.foot - eye)
			thunder(other.length() / SOUND + 0.1, -3, "fork_reply", Vector3.ZERO, other.normalized())
	for k in randi_range(6, 9):
		var i := randi_range(2, 26)
		var from: Vector3 = trunk[i]
		var out := Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized() * randf_range(0.35, 1.1) + Vector3.DOWN
		var long := (from.y - foot.y) * randf_range(0.25, 0.6)
		branch(all, from, from + out * long, thick * randf_range(0.35, 0.6), float(i) / trunk.size(), 3)
	draw(all)

# Another tower, not far from there.
func beside(at: Vector3) -> Dictionary:
	var near: Array = city.tops.filter(func(o: Dictionary) -> bool: return absf(o.foot.distance_to(at) - 75) < 45 and o.foot.y > at.y - 90)
	return near.pick_random() if near else {}

func draw(all: Array) -> void:
	var n := mini(all.size(), BOXES)
	for i in n:
		put(multimesh, i, all[i][0], all[i][1], all[i][2] * randf_range(0.75, 1.25), Color(all[i][3], all[i][4], 0, 0), i * 0.7)
	multimesh.visible_instance_count = n

# One block of the bolt, from here to there.
static func put(into: MultiMesh, i: int, from: Vector3, to: Vector3, wide: float, how: Color, turned := 0.0) -> void:
	var long := maxf(from.distance_to(to), 0.001)
	var up := (to - from) / long
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized().rotated(up, turned)
	into.set_instance_transform(i, Transform3D(Basis(side * wide, up * (long + wide * 0.7), side.cross(up) * wide), (from + to) / 2))
	into.set_instance_custom_data(i, how)

func branch(all: Array, from: Vector3, to: Vector3, thick: float, when: float, times: int) -> void:
	var points := crooked(from, to, times, 0.2)
	for i in points.size() - 1:
		var u := float(i) / (points.size() - 1)
		all.append([points[i], points[i + 1], thick * (1 - 0.65 * u), 0.62 * (1 - 0.6 * u), when + u * 0.35])
		if times > 2 and i in [2, 4] and randf() < 0.6:
			var long: float = points[i].distance_to(to)
			branch(all, points[i], points[i] + ((to - from).normalized() + Vector3(randfn(0, 0.6), -0.2, randfn(0, 0.6))) * long * 0.7, thick * 0.6, when + u * 0.35, 2)

# Halfway there the line is somewhere else, and halfway to that point as well.
static func crooked(from: Vector3, to: Vector3, times: int, much: float) -> Array[Vector3]:
	var all: Array[Vector3] = [from, to]
	for k in times:
		var finer: Array[Vector3] = [from]
		for i in all.size() - 1:
			var long := all[i].distance_to(all[i + 1])
			finer.append((all[i] + all[i + 1]) / 2 + Vector3(randfn(0, 1), randfn(0, 0.4), randfn(0, 1)) * long * much)
			finer.append(all[i + 1])
		all = finer
	return all

# --- The tower the bolt hit ---

func goes_dark(tower: Dictionary) -> void:
	var to: Vector3 = city.outside * tower.foot - arena.player.camera.global_position
	thunder(to.length() / SOUND + 0.24, -2, "tower_trip", Vector3.ZERO, to.normalized())
	dark.append({at = tower.at, top = tower.foot.y, t = -0.1, stays = randf_range(STAYS.x, STAYS.y)})
	if dark.size() > MOST_DARK:
		dark.pop_front()

func put_out(delta: float) -> void:
	var all := PackedVector4Array()
	for d: Dictionary in dark:
		d.t += delta
		var u := clampf(d.t / GOES, 0, 1)
		var back := clampf((d.t - GOES - d.stays) / COMES, 0, 1)
		all.append(Vector4(d.at.x, d.at.z, lerpf(d.top + 4, city.STREET - 30, u * (0.45 + 0.55 * u)), back if u >= 1 else -1.0))
	dark = dark.filter(func(d: Dictionary) -> bool: return d.t < GOES + d.stays + COMES)
	while all.size() < MOST_DARK:
		all.append(Vector4(1e6, 1e6, 1e6, 1))
	for ink: GeometryInstance3D in [city.towers, city.beacons, city.shaft]: # or your own tower would be one without light
		ink.material_override.set_shader_parameter("blown", all)

# --- Every frame ---

func step(delta: float) -> void:
	clock += delta
	t += delta
	var was := level
	level = 0.0
	for s: Array in strokes:
		var ago: float = t - s[0]
		if ago >= 0:
			var fades: float = maxf(ago - HOLDS, 0) * s[2]
			level = maxf(level, s[1] * (0.68 * exp(-fades) + 0.32 * exp(-fades * 0.3)))
	level *= Settings.flashes()
	if level < 0.02:
		level = 0.0
	if was > 0 and level == 0 and t > 0:
		after = 1.0 if way else 0.0
		way = Vector3.ZERO
		strokes.clear()
	elif level == 0:
		after = move_toward(after, 0, delta * 1.6)
	if dark:
		put_out(delta)
	if spits > 0:
		arena.only_here(spit.bind(delta))
	if doused:
		light_up(delta)

# Whether the bolt came down near the player.
func is_near() -> bool:
	return close and landed.is_finite() and landed.distance_to(arena.player.global_position) < NEAR

# What city.gd has worked out for a night without the bolt, and what's left of that. shown: 0 in the player's grave.
func shine(env: Environment, moon: DirectionalLight3D, shown: float, burning: bool) -> void:
	var now := level * shown
	visible = shown > 0 and not sheet and (now > 0 or t < 0) or not arena.loaded
	global_transform = city.outside
	material_override.set_shader_parameter("heat", maxf(now, (0.16 if falls < RUNS else 0.55) * shown * float(t < 0)))
	material_override.set_shader_parameter("side", clampf(1.3 - t * 3, 0.3, 1))
	material_override.set_shader_parameter("grown", 1.0 if t >= 0 else 1 + t / falls)
	lamp.visible = close and now > 0
	lamp.light_energy = 14 * now
	if burning: # the fire has the only light there is
		return
	if not is_near(): # out in the city: a pale flicker from there, and nothing gets darker
		var pale := minf(now * 1.4, 1.0) * seen
		env.ambient_light_energy *= 1 + 0.4 * pale
		env.ambient_light_color = env.ambient_light_color.lerp(PALE, pale * 0.45)
		env.volumetric_fog_emission = env.volumetric_fog_emission.lerp(PALE * 0.5, pale * 0.35)
		moon.light_energy *= 1 + 0.7 * pale
		return
	if hits and shown > 0 and t >= 0 and t < HOLDS and not Settings.now.soft: # right here, everything is white
		env.ambient_light_energy = 3.5
		env.adjustment_contrast = 1.0
		env.adjustment_saturation = 1.0
		env.adjustment_color_correction = city.film.stock[city.Film.STARK]
		env.ambient_light_color = PALE
		moon.basis = Basis.looking_at(-way)
		moon.light_energy = POWER * level
		moon.light_color = PALE
		return
	var inside := is_inside()
	var instead := minf(now * 1.6, 1.0) * seen
	# Out there the bolt is the only light. In here the bolt's light only comes in by the windows, and the rest of the room gets some of the light.
	env.ambient_light_energy = lerpf(env.ambient_light_energy * (1 - 0.45 * after * shown * seen), 0.1 if not inside else 0.3, instead)
	env.ambient_light_color = env.ambient_light_color.lerp(PALE, instead)
	env.volumetric_fog_emission = env.volumetric_fog_emission.lerp(PALE * 0.55, now * seen * 0.6)
	if now * seen > STARK and not Settings.now.soft: # the stark film has all the contrast there is. More contrast here would turn dark brown into red first
		env.adjustment_contrast = 1.0
		env.adjustment_saturation = 1.0 # sounds.gd (drain) sets both again sixty times a second
		env.adjustment_color_correction = city.film.stock[city.Film.STARK]
	if level * shown > 0 and way:
		moon.basis = Basis.looking_at(-way)
		moon.light_energy = POWER * level * (1.0 if not inside else 1.6)
		moon.light_color = PALE
	else:
		moon.light_energy *= 1 - after * shown
