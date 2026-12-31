extends Node3D
# A wonder weapon the player doesn't have, sticking in a boss from the first second the player sees the boss: a promise the player looks at for the whole fight. At the boss's
# last change the boss tears the gun out and hurls the gun away, and there the gun stands in the roof, still smoking. F takes the gun, and there's only
# one gun for all players (carrier.gd decides which player was first). If the player's hands are full, the gun the player gives up stays there instead.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const LONG := 1.55 # metres, as big as the shops show guns, or the player would never see the gun on a boss so big
const FLIES := 1.25 # seconds
const SUITS := {boss = "scythe", hurler = "tesla", climber = "gravity", wheel = "freeze", tailor = "scythe"} # what looks best in each
# Where the gun sticks: in which of the boss's parts, where on the part, which way the gun goes in, as that part sees the way, and how much bigger the gun looks there,
# or the player would never make the gun out. big: the gun gets back to normal size on the way down.
const IN := {
	boss = {part = 0, at = Vector3(-0.4, 0.28, 0.14), into = Vector3(0.74, -0.66, -0.12), big = 1.5},
	hurler = {part = 0, at = Vector3(0.34, 0.3, 0.05), into = Vector3(-0.45, -0.85, 0.1), big = 1.45},
	tailor = {part = 0, at = Vector3(-0.2, 0.34, 0.12), into = Vector3(0.5, -0.8, -0.1), big = 1.4},
	climber = {part = 1, at = Vector3(0.24, 0.36, -0.14), into = Vector3(-0.84, -0.54, 0.12), big = 4.0}, # the climber's skull, over the eye, which looks at the player the whole fight
	wheel = {part = 1, at = Vector3(0.36, -0.26, -0.34), into = Vector3(-0.8, 0.42, 0.42), big = 5.5}, # the wheel's eye, for the same reason, beside the slit
}

var arena: Node3D
var weapon := ""
var gun := {} # or a player's own gun, left here in exchange for the prize
var id := 0 # the boss's tag
var on: Node3D # the boss, while the gun is in the boss
var home := 0 # which of the boss's parts
var look := Node3D.new()
var light := OmniLight3D.new()
var color := Color.WHITE
var from := Transform3D()
var to := Vector3.ZERO
var was_big := 1.0
var turned := 0.0
var t := -1.0 # seconds in the air
var lying := false
var clock := 0.0
var long := LONG
var star := Node3D.new()
var tearing := -1.0 # seconds until the gun is torn out

static func wonders() -> Array:
	return Guns.ALL.keys().filter(func(gun: String) -> bool: return Guns.ALL[gun].has("wonder"))

# The gun alone. The back end is stuck in something, and what the player knows the gun by, the muzzle or the blade, points out along z.
func build() -> void:
	var model := Guns.model(weapon, gun.get("level", 0), false, gun.get("fit", ""))
	Guns.Extras.put_on(model, weapon, gun.get("extras", {}))
	var size := Guns.extent(model)
	var big := minf(LONG / size.size.z, 2.0)
	model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * big), Vector3(0, -size.get_center().y, size.end.z) * big + Vector3.FORWARD * 0.14) # that far in
	look.add_child(model)
	add_child(look)
	long = size.size.z * big
	color = Color(Guns.ALL[weapon].glow) if not gun else Color(gun.stats.get("glow", Guns.ALL[weapon].get("glow", "ffd8a0")))
	light.light_color = color
	light.omni_range = 7.0
	light.position = Vector3(0, 0, long * 0.8)
	light.omni_attenuation = 0.8
	add_child(light)
	for r: Array in [[0.0, 1.5], [PI / 2, 1.5], [PI / 4, 0.6], [-PI / 4, 0.6]]: # the star flashes, so the player finds the gun again
		var ray := Arena.mesh_box(Vector3(r[1], 0.035, 0.035), Arena.glow(color, 3.0))
		ray.rotation.z = r[0]
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.add_child(ray)
	star.position = Vector3(0, 0, long * 0.86)
	star.hide()
	add_child(star)

func stick_in(boss: Node3D) -> void:
	on = boss
	id = boss.tag
	build()
	home = IN[boss.kind].part
	hang()

func hang() -> void:
	var where: Dictionary = IN[on.kind]
	var part: Node3D = on.pieces[home].node if on.kind not in ["hurler", "boss", "tailor"] else on.pieces[home].mesh
	if get_parent():
		get_parent().remove_child(self)
	part.add_child(self)
	var into: Vector3 = where.into.normalized()
	var b := Basis.looking_at(into, Vector3.BACK if absf(into.y) > 0.9 or on.kind in ["boss", "hurler", "tailor"] else Vector3.UP) # so the player sees the gun from the side
	transform = Transform3D(b.scaled(Vector3.ONE * where.big / maxf(part.global_basis.get_scale().x, 0.01)), where.at)

func _physics_process(delta: float) -> void:
	clock += delta
	var beat := fmod(clock, 1.5)
	light.light_energy = 2.2 + 0.8 * sin(clock * 3.1) + 4.0 * float(beat < 0.12)
	var camera := get_viewport().get_camera_3d()
	var far := star.global_position.distance_to(camera.global_position) if camera else 0.0
	star.visible = beat < (0.12 if far < 20 else 0.45)
	if star.visible and camera:
		star.global_basis = camera.global_basis.orthonormalized().scaled(Vector3.ONE * clampf(far * 0.07, 0.35, 6.0))
	if t >= 0:
		fly(delta)
	elif on != null:
		sticks(delta)
	elif lying and Engine.get_physics_frames() % 20 == 0:
		still_stands()
	if Engine.get_physics_frames() % 8 == 0:
		arena.only_here(glows)

# While the gun is in the boss.
func sticks(delta: float) -> void:
	if not is_instance_valid(on):
		return
	arena.sounds.engine(self, "prize_pulse", 1.0 + 0.34 * (1.0 - tearing / 1.1) if tearing > 0 else 1.0, 6 * cos(TAU * clock / 1.5) - 3)
	if on.pieces[home].has("gone"): # a zombie in the wheel let go of the ring
		for i: int in [0] + range(2, 13):
			if on.kind == "wheel" and not on.pieces[i].has("gone"):
				home = i
				hang()
				break
	if on.chief.phase >= 2 and tearing < 0 and arena.is_ours(on):
		tearing = 1.1
	if tearing > 0:
		tearing -= delta
		if tearing <= 0:
			tear_loose()

func glows() -> void:
	var spark = arena.burst(global_transform * Vector3(randfn(0, 0.08), randfn(0, 0.08), randf_range(0.5, 1.0) * long), color, 2, 0.05)
	spark.shine = 1.6
	spark.direction = Vector3.UP
	spark.spread = 60
	spark.fastest = 1.6
	spark.gravity = -1.0
	spark.life = 0.8
	var smoke = arena.burst(global_transform * Vector3(0.05, 0, 0.1), Color("6a6560"), 1, 0.09)
	smoke.direction = Vector3.UP
	smoke.spread = 22
	smoke.fastest = 0.9
	smoke.gravity = 0.5
	smoke.life = 1.6
	smoke.shrinks = true

# The machine that moves the boss says where the gun goes.
func tear_loose() -> void:
	if on == null or arena.quiet or not arena.is_ours(on):
		return
	var spot: Vector3 = arena.carriers.spot_near(arena.player.position)
	arena.carriers.tell(["torn", spot])
	flies_to(spot)

func flies_to(spot: Vector3) -> void:
	if t >= 0 or lying and spot.distance_to(global_position) < 0.5:
		return
	lying = false
	from = Transform3D(global_basis.orthonormalized(), global_position)
	was_big = global_basis.get_scale().x
	to = spot
	if is_instance_valid(on):
		arena.only_here(arena.spray.bind(global_position, (spot - global_position).normalized() + Vector3.UP, 4.0))
		arena.hush(get_node_or_null("motor_prize_pulse"))
		arena.play("prize_tear", global_position)
	on = null
	get_parent().remove_child(self)
	arena.game.add_child(self)
	transform = from
	arena.sounds.passing("prize_spin", self, global_position)
	t = 0.0

func fly(delta: float) -> void:
	t += delta
	var u := minf(t / FLIES, 1)
	var high := maxf(4.0, from.origin.y - to.y) * 0.5
	position = from.origin.lerp(to, u) + Vector3.UP * 4 * high * u * (1 - u)
	turned += delta * 11
	basis = (from.basis * Basis(Vector3(1, 0.3, 0.2).normalized(), turned)).scaled_local(Vector3.ONE * lerpf(was_big, 1.0, smoothstep(0.2, 1, u)))
	arena.only_here(func() -> void:
		var tail = arena.burst(position, color, 4, 0.07)
		tail.shine = 3.0
		tail.life = 0.5
		tail.fastest = 1.0)
	if u >= 1:
		t = -1.0
		lies(to)
		arena.play("prize_roof", to)
		arena.player.rattle(0.7)
		arena.only_here(func() -> void:
			arena.Enemy.Boss.Wreck.cracks(arena, to + Vector3.UP * 0.01, 1.3)
			var ring = arena.burst(to + Vector3.UP * 0.1, color, 40, 0.07)
			ring.shine = 3
			ring.fastest = 8
			var dust = arena.burst(to, Color("6f675b"), 18, 0.24)
			dust.direction = Vector3.UP
			dust.spread = 70
			dust.life = 1.0
			dust.shrinks = true)

# There the gun stands, at a slant, with the other end up where the player's hand is.
func lies(at: Vector3, turned: Variant = null) -> void:
	if not look.get_parent():
		build()
	lying = true
	var way: Vector3 = (Vector3.DOWN - arena.player.basis.x * 0.3).normalized()
	transform = Transform3D(Basis.looking_at(way, -arena.player.basis.z) if turned == null else turned.orthonormalized(), at)

func title() -> String:
	return gun.stats.name if gun else Guns.ALL[weapon].name

func prompt() -> String:
	var mine: Dictionary = arena.player.loadout.owned(weapon)
	return "[F] Take the %s" % title() if not mine else "You have the %s" % mine.stats.name

func about() -> Array[String]:
	var lines: Array[String] = []
	var old := gives_up()
	if old and not arena.player.loadout.owned(weapon):
		lines.append("and leave your %s standing here" % old.stats.name)
	lines.append_array(Guns.about(weapon, gun.get("level", 0), gun.get("fit", "")))
	return lines.slice(0, 3)

# The gun the player would leave here for the prize, or nothing while the player has room.
func gives_up() -> Dictionary:
	var p = arena.player
	if p.guns.size() < p.loadout.SLOTS:
		return {}
	return p.weapon() if not p.weapon().has("away") else p.guns[1 - p.slot]

# A player has the gun now. yours: the player on this machine.
func taken(yours: bool) -> void:
	arena.burst(global_position + Vector3.UP * 0.8, color, 40, 0.06)
	arena.carriers.prize = null
	queue_free()
	if not yours:
		return
	var p = arena.player
	var old := gives_up()
	if not gun:
		p.loadout.take(weapon)
		arena.play("prize_draw")
	else: # as the player left the gun
		if p.weapon().has("away") and old:
			p.slot = 1 - p.slot
		if old:
			p.guns[p.slot] = gun
			p.loadout.equip(p.slot)
		else:
			p.guns.append(gun)
			p.loadout.equip(p.guns.size() - 1)
		arena.play("old_gun_back")
	arena.hud.announce(title())
	if old:
		arena.carriers.stands(id, global_transform, old)
		arena.play("trade_in", global_position)

# A boss tore the roof open under the gun: the gun jumps out of there, to where there still is a roof.
func still_stands() -> void:
	if arena.is_roof(global_position) and arena.map.get(arena.cell_of(global_position), " ") != " " or arena.coop and not arena.coop.leads():
		return
	lying = false
	var spot: Vector3 = arena.carriers.spot_near(global_position, 1.5, 9.0)
	arena.carriers.tell(["torn", spot])
	flies_to(spot)
