extends RefCounted
# Who hears what: where a sound comes from, how loud, how many at once, and which sounds the friends hear too. And what is heard all the time: wind, rain,
# the city, breath behind the player, and how sounds fade when the player is badly hurt. The sounds are made in sfx.gd, and SOUND.md has the reasons.

const Arena := preload("res://game/arena.gd")
const Sfx := preload("res://game/sfx.gd")
const Enemy := preload("res://game/enemy.gd")
const City := preload("res://game/city.gd")
const Coop := preload("res://game/coop.gd")
const Mason := preload("res://game/mason.gd")
const Mixer := preload("res://game/mixer.gd")

# At the height of a cookoff two flashes can come less than 30 ms apart.
const TRACERS := ["belt_crack", "belt_pass", "belt_strike"]
const CARTRIDGES := ["round_pops", "case_bursts"] + TRACERS

var arena: Arena
var ambience := AudioStreamPlayer.new() # the wind
var rain := AudioStreamPlayer.new()
var tension: AudioStreamPlayer # the tower under load
var breath := 0.0 # seconds until the next breath behind the player
var pursuer: Enemy # whose breath is heard next
var city_power: AudioStreamPlayer
var gust_due := 0.0
var answered_front := 2147483647
var shadow := 0.0
var lungs := 0.0
var wet_metal := 0.0
var wet_floor := 0.0
var rain_gap := -1.0
var rain_floor := 0
var rain_at := Vector3.ZERO
var next_splash := 0
var drip_time := 1.2
var far_time := 3.8 # until the next sound from the city

func _init(from: Arena) -> void:
	arena = from

const HARD := {gun_lands = "stock_smack", mag_drop = "mag_bounce", brass_pile = "links_crash",
	flesh_drop = "flesh_burst", brass = "brass_skip", shell = "shell_skip"}
var nearest := INF
var lump_at := Vector3.ZERO
var lump_speed := 0.0
var next_lump := 0

# A body can already be bouncing when the signal arrives.
func landing(b: RigidBody3D, cue: String) -> void:
	b.contact_monitor = true
	b.max_contacts_reported = 1
	b.body_entered.connect(contact.bind(b, cue), CONNECT_ONE_SHOT)

func contact(_surface: Node, b: RigidBody3D, cue: String) -> void:
	b.set_deferred("contact_monitor", false)
	b.set_deferred("max_contacts_reported", 0)
	var state := PhysicsServer3D.body_get_direct_state(b.get_rid())
	if not state or state.get_contact_count() == 0:
		return
	var normal := state.get_contact_local_normal(0)
	var speed := state.get_contact_local_velocity_at_position(0) - state.get_contact_collider_velocity_at_position(0)
	# Only the closing speed counts. A fast slide along stone stays quiet.
	var closing := -speed.dot(normal)
	if closing < 1.25:
		return
	var at := b.global_position
	if cue != "flesh_drop":
		impact(cue, at, closing)
		return
	if Time.get_ticks_msec() < next_lump or not is_instance_valid(arena.player):
		return
	var distance := at.distance_squared_to(arena.player.position)
	if distance < nearest and distance < 24 * 24:
		if nearest == INF:
			splat_nearest.call_deferred()
		nearest = distance
		lump_at = at
		lump_speed = closing

# The nearest lump in a shower wins one voice. Let the spray die away.
func splat_nearest() -> void:
	nearest = INF
	if not is_instance_valid(arena) or not arena.is_inside_tree():
		return
	next_lump = Time.get_ticks_msec() + 155
	if arena.get_tree().get_node_count_in_group("landing_flesh") < 2:
		var voice := impact("flesh_drop", lump_at, lump_speed)
		if voice:
			voice.add_to_group("landing_flesh")

func impact(cue: String, at: Vector3, speed: float) -> Node:
	var force := clampf((speed - 1.25) / 10, 0, 1)
	var gain := linear_to_db(0.065 + 1.18 * pow(force, 0.76))
	var pitch := lerpf(0.86, 1.12, force)
	return play(HARD.get(cue, cue) if speed >= 7.5 else cue, at, pitch, gain)

# Keep a voice in the arena. The skull can move to a ragdoll, or vanish mid-cry.
class Mouth extends AudioStreamPlayer3D:
	const ARC := 71.0
	const LOSS := -13.0
	var skull: Node3D
	var listener: CharacterBody3D

	func follows(e: Enemy, warns: bool) -> void:
		skull = e.pieces[1].mesh
		if not warns:
			listener = e.arena.player
			emission_angle_degrees = ARC
			emission_angle_filter_attenuation_db = LOSS
			attenuation_filter_db = 0.0
			attenuation_filter_cutoff_hz = 850
		_physics_process(0)

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(skull) or not skull.is_inside_tree():
			set_physics_process(false)
			return
		# Enemy.mouth and the emitter both point along local -Z.
		global_transform = Transform3D(skull.global_basis.orthonormalized(), skull.global_transform * Vector3(0, -0.12, -0.24))
		if is_instance_valid(listener):
			emission_angle_enabled = listener.global_basis.z.dot(global_position - listener.global_position) <= 0

const VOICES := ["heard_words", "groan", "snarl", "scream", "roar", "rasp", "lunge", "defiance", "friend_voice", "convict_roar",
	"last_cry", "crowd_gasp", "wall_cry", "kill"]
const CLEAR_CALLS := ["lunge", "rasp", "bellow", "defiance", "heavy_swing", "convict_roar", "last_cry"]

func speaks(e: Enemy) -> bool:
	return (e.kind in Enemy.PEOPLE or e.kind == "brute") and e.pieces.size() > 1 and not e.pieces[1].has("gone") and is_instance_valid(e.pieces[1].get("mesh"))

func spoken(sound: String) -> bool:
	return sound in VOICES or sound in Sfx.Foley.calls

# Some actions only give a place. Match the feet or mouth exactly, never a neighbour in a crowd.
func speaker(sound: String, at: Variant, source: Node3D) -> Enemy:
	if at == null or not spoken(sound):
		return null
	if source:
		return source if source is Enemy and speaks(source) else null
	for e: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if e.position.distance_squared_to(at) < 8 and speaks(e):
			var off: Vector3 = at - e.position
			if off.x * off.x + off.z * off.z < 0.0001 or e.mouth().distance_squared_to(at) < 0.0001:
				return e
	return null

func play(sound: String, at = null, pitch := 1.0, louder := 0.0, source: Node3D = null, who := "", stream: AudioStream = null, flying := false) -> Node:
	if arena.over and arena.collapse and arena.collapse.how == "out" and is_instance_valid(arena.collapse.wayout) and arena.collapse.wayout.quiet:
		return null # Nothing on the old floor can break the silence in the grave.
	if sound in ["step", "ally_step", "scuff"] and arena.bowels:
		sound = "muscle_step"
	var voice := speaker(sound, at, source)
	if voice:
		at = voice.mouth()
	if source is Enemy and spoken(sound):
		source = null # let the cry finish even after the enemy goes
	if sound not in Sfx.all: # the sound is still being made, but a friend may have the sound already
		if who == "":
			say_too(sound, at, pitch, louder, voice)
		return null
	var now := Time.get_ticks_msec()
	var key := sound if who == "" else sound + "_" + who
	var playing := "playing_" + key
	var rear := false
	var approach := at != null and (sound in Sfx.APPROACH or sound in Sfx.Foley.calls)
	var urgent := approach and arena.out_of_view(at)
	if urgent:
		var local: Vector3 = arena.player.basis.inverse() * (at - arena.player.position)
		rear = local.z > absf(local.x) * 0.5
		playing += "_back" if rear else "_left" if local.x < 0 else "_right"
		louder += 4.5 * (1 - smoothstep(1.5, 7.0, local.length()))
	elif now - arena.heard.get(key, -99) < 30 and sound not in CARTRIDGES:
		return null
	elif approach and now - arena.heard.get("rasp", -2000) < 1500:
		louder -= 2
	elif sound.begins_with("gun_"):
		var since: int = now - arena.heard.get("lunge", -1000)
		louder -= 3 * (1 - smoothstep(420, 760, since))
	var others := arena.get_tree().get_nodes_in_group(playing)
	var small_sound := not urgent and sound in Sfx.SMALL
	# Keep the closest warning on each side, even if a crowd steps on the same frame.
	if urgent and others:
		if others[0].global_position.distance_squared_to(arena.player.position) <= arena.player.position.distance_squared_to(at):
			return null
		hush(others[0])
	elif others.size() >= Sfx.MOST.get(sound, 2 if sound.begins_with("gun_") else 99):
		hush(others[0])
	elif arena.get_tree().get_node_count_in_group("playing") >= Sfx.VOICES:
		var small := arena.get_tree().get_nodes_in_group("playing_small")
		if small:
			hush(small[0])
		elif small_sound:
			return null
	if sound == "lunge":
		# Let the first cry cut through. Keep the others audible without burying the gun.
		if now - arena.heard.get(sound, -1000) < 420:
			louder -= 4
		breath = maxf(breath, 0.6)
	if sound in ["far", "thunder", "lonely", "iron_wind", "knocking", "rainpipe"]:
		louder -= arena.danger.hush_db + (2 if Sfx.headphones else -1)
	elif sound == "dig":
		louder -= 7 * arena.danger.level
	arena.heard[key] = now
	if who == "":
		say_too(sound, at, pitch, louder, voice)
	var out: Node = AudioStreamPlayer.new() if at == null else Mouth.new() if voice else Flyby.new() if flying or (source and sound in Flyby.MOTORS) else AudioStreamPlayer3D.new()
	out.stream = stream if stream else Sfx.pick(sound)
	if sound in ["book_heel", "lower_knock", "lamp_tick"]:
		out.pitch_scale = 1.0 # count the Collector by the same heel every time
	else:
		if at != null and is_instance_valid(arena.player) and arena.player.tiny.is_small():
			pitch *= lerpf(1.0, 0.74, arena.player.tiny.share())
		out.pitch_scale = pitch * randf_range(0.95, 1.05)
	out.volume_db = Sfx.LEVELS.get(sound, 0.0) + louder
	if not urgent and now - arena.heard.get("gun_pillow", -1000) < 100:
		out.volume_db -= Sfx.UNDER_PILLOW.get(sound, 0)
	out.bus = "Behind" if rear else Sfx.bus(sound)
	if arena.gloom > 0.5 and out.bus == "Rooftop":
		out.bus = "World" # the city has gone silent, even the echoes
	out.bus = Mixer.through(out.bus, sound)
	out.add_to_group(playing)
	out.add_to_group("playing")
	if small_sound:
		out.add_to_group("playing_small")
	(source if source else arena.game).add_child(out)
	if at != null:
		out.global_position = at
		if out is Flyby:
			out.follow(arena, sound)
		if approach or sound in TRACERS:
			out.panning_strength = 1.7
		out.unit_size = Sfx.RANGE.get(sound, 3.5)
		out.max_db = out.volume_db
		out.attenuation_filter_cutoff_hz = 9500 # keep nearby threats crisp
		if voice:
			out.follows(voice, urgent or sound in CLEAR_CALLS)
	out.finished.connect(out.queue_free)
	out.play()
	if arena.rig and sound in ["scuff", "step", "land", "ally_step", "shuffle", "squelch", "drag", "crawl", "scramble", "stomp", "tread", "knuckle"]:
		arena.rig.ring_deck(at, pitch, louder + (4 if sound in ["stomp", "tread", "land"] else -6 if sound == "scuff" else 0))
	if out.stream is AudioStreamWAV and out.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED: # once round, or the sound would never stop
		var ends := out.create_tween()
		ends.tween_callback(hush.bind(out)).set_delay(out.stream.get_length() / out.pitch_scale - 0.06)
		out.set_meta("ends", ends)
	return out

# What a zombie of this player's machine does unprompted, friends hear as well.
func say_too(sound: String, at: Variant, pitch: float, louder: float, voice: Enemy) -> void:
	if arena.coop and at != null and not arena.quiet and (sound in Coop.SPOKEN or sound in Sfx.Foley.calls):
		arena.coop.net.tell("heard", [sound, at, pitch, louder, voice.tag] if voice else [sound, at, pitch, louder])

# Follow range, never the player's aim. The dive already has a rising scream.
class Flyby extends AudioStreamPlayer3D:
	const STRENGTH := 3.65
	const MOTORS := ["heavy_train", "quad", "prop", "siren", "dive_air", "rotor", "transport"]
	var world: Arena
	var source_at: Vector3
	var listener_at: Vector3
	var floor_number: int
	var base: float
	var bend := 1.0
	var previous := 0.0
	var dive: bool
	var limit := 105.0

	static func shift(speed: float) -> float:
		var change := speed * smoothstep(8, 14, absf(speed)) * STRENGTH / 343.0
		return 1.0 + clampf(change, -0.29, 0.33)

	func follow(where: Arena, sound: String) -> void:
		world = where
		base = pitch_scale
		dive = sound in ["siren", "dive_air"]
		if dive or sound == "prop":
			limit = 230.0 # Dart.FALLS reaches 210 m/s.
		remember(world.player.global_position + Vector3.UP * world.player.EYES)

	func remember(ears: Vector3) -> void:
		listener_at = ears
		source_at = global_position
		floor_number = world.wave

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(world.player):
			return
		var ears: Vector3 = world.player.global_position + Vector3.UP * world.player.EYES
		if floor_number != world.wave or ears.distance_to(listener_at) > 75 * delta or global_position.distance_to(source_at) > limit * delta:
			previous = 0.0
			bend = 1.0 # A new floor or a snapshot catching up.
		else:
			var closing := (source_at.distance_to(listener_at) - global_position.distance_to(ears)) / delta
			# Ignore a single bad step, including a friend's short snap forward.
			var speed := clampf(previous, minf(0, closing), maxf(0, closing))
			previous = closing
			bend = lerpf(bend, shift(minf(0, speed) if dive else speed), 1 - exp(-delta * 24))
		pitch_scale = maxf(0.35, base * bend)
		remember(ears)

# Each floor rush lasts only a fraction of a second. The falling eyes move past
# the window while the player's body stays up on the parapet.
func room_pass(lit: bool, down: float) -> void:
	var wind := play("room_past" if lit else "sill_past", null, 0.69 + 0.018 * down)
	bend_pass(wind, down)

# The shaft moves around the player. Use the height of each passing floor.
func storey_pass(player: Node3D, down: float, number: int) -> void:
	var side := Vector3.RIGHT.rotated(Vector3.UP, number * 2.4)
	var at := player.position + side * randf_range(2.5, 5.0)
	var wind := play("shaft_pass", at + Vector3.DOWN, randf_range(0.87, 1.18), randf_range(-4, 1))
	if wind:
		wind.create_tween().tween_property(wind, "global_position", at + Vector3.UP * 5, 0.2)
	bend_pass(wind, down)

func bend_pass(wind: Node, down: float) -> void:
	if wind:
		var base: float = wind.pitch_scale
		wind.pitch_scale = base * Flyby.shift(down)
		wind.create_tween().tween_property(wind, "pitch_scale", base * Flyby.shift(-down), 0.13 / base).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# Move a short passing sound with the sound's source, including on a friend's machine.
func passing(sound: String, source: Node3D, at: Vector3, pitch := 1.0) -> void:
	play(sound, at, pitch, 0.0, source, "", null, true)

# A motor lives exactly as long as the aircraft the motor follows. Start on the
# next frame if the recording isn't ready yet. Mirrors use the same motor.
func engine(source: Node3D, sound: String, pitch: float, gain := 0.0, at = null) -> void:
	var motor: AudioStreamPlayer3D = source.get_node_or_null("motor_" + sound)
	if not motor:
		motor = play_on(sound, source.global_position if at == null else at, pitch, gain, source)
		if not motor:
			return
		motor.name = "motor_" + sound
	if at != null:
		motor.global_position = at
	if motor is Flyby:
		motor.base = pitch
		motor.pitch_scale = maxf(0.35, pitch * motor.bend)
	else:
		motor.pitch_scale = maxf(pitch, 0.21)
	motor.volume_db = Sfx.LEVELS[sound] + gain
	motor.max_db = motor.volume_db

# A sound that goes on for as long as the caller wants: keep the returned node, and `hush` the node. Otherwise the loops among the sounds end without a `hush`.
func play_on(sound: String, at = null, pitch := 1.0, louder := 0.0, source: Node3D = null, stream: AudioStream = null) -> Node:
	var channel := play(sound, at, pitch, louder, source, "", stream)
	if channel and channel.has_meta("ends"):
		channel.get_meta("ends").kill()
	return channel

# Keep a single motor turning through a short release. An empty suit can still
# have some spin left on boarding, so only a trigger pull starts the motor.
func barrels(gun: Node3D, motor: AudioStreamPlayer3D, spin: float, powered: bool) -> AudioStreamPlayer3D:
	if not is_instance_valid(motor):
		if not powered:
			return null
		motor = play_on("barrel_drive", gun.global_position, spin, 0, gun)
		if not motor:
			return null
		play_for_all("barrel_catch", gun.global_position)
	if spin <= 0:
		hush(motor)
		play_for_all("barrel_brake", gun.global_position)
		return null
	motor.pitch_scale = spin
	# Let the motor cut through the first step, then give the shots room.
	motor.volume_db = Sfx.LEVELS.barrel_drive - 9 * smoothstep(0.8, 1.0, spin)
	if not powered:
		motor.volume_db -= 1 + 7 * (1 - spin)
	motor.max_db = motor.volume_db
	return motor

# One that friends hear as well, from the same place.
func play_for_all(sound: String, at: Vector3, pitch := 1.0, louder := 0.0) -> Node:
	if arena.coop and not arena.quiet and sound not in Coop.SPOKEN and sound not in Sfx.Foley.calls:
		var voice := speaker(sound, at, null)
		arena.coop.net.tell("heard", [sound, at, pitch, louder, voice.tag] if voice else [sound, at, pitch, louder])
	return play(sound, at, pitch, louder)

func hush(playing) -> void:
	if not is_instance_valid(playing) or not playing.is_in_group("playing") or not playing.is_inside_tree():
		return
	for group in playing.get_groups():
		playing.remove_from_group(group)
	var fade: Tween = playing.create_tween()
	if playing == tension or playing == city_power:
		fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(playing, "volume_db", -50.0, 0.06)
	fade.tween_callback(playing.queue_free)

# Each machine already sees the tracer. Keep the blast at the flash. Hear the crack
# along the flight, right by the listener for a close pass, never beyond a hit.
func cartridge(from: Vector3, to: Vector3, stone: bool, heavy: bool, pitch: float) -> void:
	var punch := (1.0 - pitch) * 28.0 # deeper shots hit harder
	play("case_bursts" if heavy else "round_pops", from, pitch, punch)
	var ear := arena.player.camera.global_position
	var by := Geometry3D.get_closest_point_to_segment(ear, from, to)
	if by.distance_to(ear) < 2.5 and by.distance_to(from) > 0.65:
		var rush := play("belt_pass", by, pitch)
		if rush and by != to:
			rush.create_tween().tween_property(rush, "global_position", by.move_toward(to, 5.0), 0.095)
	elif from.distance_to(to) > 1.5:
		var toward := from.direction_to(to).dot(from.direction_to(ear))
		play("belt_crack", from.move_toward(to, 8.0), pitch, punch + 4.0 * toward - (0.0 if heavy else 3.0))
	if stone:
		play("belt_strike", to, pitch)

# One blow for the whole swing. The claw may already have taken the first enemy
# out of the list. The Wheel and Climber have ordinary scale but boss weight.
func iron_punch(first: Enemy, struck: Array) -> void:
	var target := first
	for k in mini(struck.size(), 5):
		var e: Enemy = struck[k][1]
		if (e.boss and not target.boss) or (e.boss == target.boss and e.size > target.size):
			target = e
	var at := target.position + Vector3.UP * minf(2.1, target.size * 1.1)
	var weight := 1.0 if target.boss else clampf((target.size - 1.0) * 1.6, 0.0, 1.0)
	var pitch := 1.0 - weight * 0.075
	if weight >= 0.8:
		play_for_all("hammer_crush", at, pitch)
	elif weight >= 0.2:
		play_for_all("hammer_drive", at, pitch)
	else:
		play_for_all("hammer_blow", at, pitch)

# Give each shooter's bursts a limit of the shooter's own. Two friends with the same
# gun can fire on the same frame and each friend still hears the friend's own shots.
func outside_shot(report: String, at: Vector3, pitch: float, gain: float, who: int) -> void:
	var far := smoothstep(3, 21, at.distance_to(arena.player.position))
	var shot := play(report, at, pitch, gain - 3 + far, null, str(who))
	if shot is AudioStreamPlayer3D:
		shot.unit_size = 3.0 if report == "gun_pillow" else 5.5
		shot.attenuation_filter_cutoff_hz = lerpf(6800, 1550, far)
		shot.attenuation_filter_db = -21
		if report != "gun_pillow":
			shot.bus = Mixer.through("Across" if far > 0.15 else "Rooftop", report)

func hear_breath(e: Enemy, distance: float) -> void:
	if breath > 0 or not arena.out_of_view(e.position):
		return
	if not is_instance_valid(pursuer) or distance < arena.player.position.distance_to(pursuer.position):
		pursuer = e

# The five pieces sweep past together, across the player's open side.
func wall_flies(way: Vector3, over: Vector3) -> void:
	var close := arena.player.camera.global_position + over * 4.5
	var rush := play("wall_air", close - way * 16 + Vector3.UP * 10)
	if rush:
		rush.panning_strength = 1.7
		var fall := rush.create_tween().set_parallel()
		fall.tween_property(rush, "global_position", close + way * 18 + Vector3.DOWN * 9, 2.1)
		fall.tween_property(rush, "pitch_scale", 0.69, 1.1).set_delay(0.65)

func hauling_up(before: float, now: float) -> void:
	if before == 0:
		play("cloth_grab")
	if before < 0.43 and now >= 0.43:
		play("pull_strap")
	if before < 0.82 and now >= 0.82:
		play("lift_mate")

# Room size, damping, speaker return and predelay in milliseconds.
const CHURCH := Vector4(0.91, 0.30, 0.103, 86)
const CATACOMBS := Vector4(0.40, 0.48, 0.056, 27)
const MORGUE := Vector4(0.34, 0.055, 0.0785, 22)
const BOILERS := Vector4(0.34, 0.055, 0.157, 22)
const CLOSE := Vector4(0.21, 0.86, 0.035, 24)
const SHAFT := Vector4(0.94, 0.96, 0.176, 36)
const CAB := Vector4(0.28, 0.7, 0.083, 21)

func room_at(wall: String) -> Vector4:
	match wall:
		"arch": return CHURCH
		"tile": return MORGUE
		"tank": return BOILERS
		"crypt": return CATACOMBS
	return CLOSE

func listen_room(delta: float, bridge: bool) -> void:
	var p := arena.player
	var at := p.position
	var target := Sfx.SKY
	var enclosed := 1.0
	var over_wall := false
	if p.suit:
		target = CAB
	elif bridge:
		target = CLOSE
	elif arena.worm.gullet or p.last.how == "falls" and (p.last.through or p.last.well):
		target = SHAFT
	elif arena.shell and at.y <= arena.shell.top() and at.y >= arena.level.position.y - 0.5:
		# The feet stay inside while the player hangs or leans out of a window.
		if p.edge.how or p.ledge.over > 0:
			over_wall = arena.map.get(Arena.cell_at(p.camera.global_position), " ") == " "
		var cell := Arena.cell_at(at)
		if arena.map.get(cell, " ") != " ":
			target = room_at(arena.shell.look.wall)
			# Console arrivals stand under the open stairwell, still between walls.
			var lobby: bool = Arena.stairs_of(arena.shell.number).cells.grow(1).has_point(cell)
			enclosed = lerpf(0.72 if lobby else 0.28, 1.0, arena.cover)
			if arena.holes.tunnels or arena.holes.through:
				for way: Vector2i in Arena.Floors.WAYS:
					if cell + way in arena.holes.tunnels or cell + way in arena.holes.through:
						enclosed *= 0.64
						break
			target.z *= enclosed
	if target == Sfx.SKY:
		enclosed = arena.dry * 0.14
	target.z *= 1 - shadow * 0.9
	Sfx.move_room(target, maxf(enclosed, shadow), delta, over_wall)

# The mist already knows the nearest moving bodies. Only a physical crossing
# parts the cloth audibly. Sight lines through the same opening stay silent.
func brush(body: Node3D, at: Vector3) -> void:
	var cell := arena.cell_of(at)
	var shell := arena.shell
	if cell not in shell.veils or shell.veils[cell].torn:
		return
	var here := shell.to_local(at + Vector3.UP * 0.7)
	var was: Vector3 = body.get_meta("cloth_at", here)
	body.set_meta("cloth_at", here)
	if was == here or was.distance_squared_to(here) > 0.64:
		return
	var through: Variant = shell.parts(cell, was, here)
	if through is Vector3 and Time.get_ticks_msec() - body.get_meta("cloth_when", -1000) > 360:
		body.set_meta("cloth_when", Time.get_ticks_msec())
		shell.veils[cell].slaps = 2
		shell.veils[cell].pushed = Time.get_ticks_msec()
		play("linen_brush" if shell.look.wall in ["arch", "crypt", "neon"] else "vinyl_brush", shell.to_global(through))

# Listen for the loose ends returning across the doorway, once per swing.
func cloth_return(d, shell: Node3D, delta: float) -> void:
	var veil: Dictionary = shell.veils[d.cell]
	if veil.get("slaps", 0) == 0 or delta <= 0 or arena.over:
		return
	var now := Time.get_ticks_msec()
	if now - veil.pushed > 3450:
		veil.slaps = 0
		return
	if now - veil.pushed < 245:
		return
	var step := Arena.Flutter.Drapes.POINTS
	for i in range(step - 1, d.at.size(), step):
		var before: float = (d.shown[i] - d.middle).dot(d.out)
		var after: float = (d.at[i] - d.middle).dot(d.out)
		if before * after > 0 or absf(after - before) < 0.53 * delta:
			continue
		var cloth: bool = shell.look.wall in ["arch", "crypt", "neon"]
		play("linen_return" if cloth else "vinyl_return", shell.to_global(d.at[i]), randf_range(0.86, 1.16), -4 if veil.slaps == 2 else -10)
		veil.slaps -= 1
		veil.pushed = now
		return

func cloth_kick(d, shell: Node3D, at: Vector3) -> void:
	var veil: Dictionary = shell.veils[d.cell]
	if veil.torn or arena.over or Time.get_ticks_msec() - arena.heard.get("strip_kick", -500) < 86:
		return
	play("strip_kick", shell.to_global(at), 0.91 if shell.look.wall in ["arch", "crypt", "neon"] else 1.27)

# The middle of the player's rope lags behind the helicopter in a turn.
func turn_under_load(flight: Node3D, bow: Array, pull: float, at: Vector3) -> void:
	var offset: Vector2 = bow[0]
	var tension := offset.length() + 0.025 * pull
	var pulling := offset.dot(bow[2]) > 0
	var rising: bool = flight.get_meta("hemp_rising", false)
	flight.set_meta("hemp_rising", pulling)
	if not rising or pulling or tension < 0.39 or Time.get_ticks_msec() - arena.heard.get("hemp_turn", -2000) < 1120:
		return
	var force := smoothstep(0.38, 1.1, tension)
	play("hemp_turn", at, 1.09 - 0.34 * force, force * 6 - 3)

# Use the same flight time as the falling links and strips. A peg alone
# has no length of chain to rattle. The landing goes away with the floor.
func unhooked(blocks: Array, at: Vector3, secs: float, heap: Node3D) -> void:
	var chain := blocks.any(func(b: Array) -> bool: return is_equal_approx(b[1].a, Arena.Flutter.IRON) and b[2].g > 0.0)
	play("links_part" if chain else "fabric_sails", at)
	var landing := "links_heap" if chain else "fabric_lands"
	at.y = heap.global_position.y + 0.08
	heap.create_tween().tween_callback(play.bind(landing, at)).set_delay(secs)

# Count blocks actually removed, once per shot. Loose pieces land later.
func chips(at: Vector3, blocks: int, wood: bool) -> void:
	play("wood_bite" if wood else "brick_bite", at, randf_range(0.83, 1.16), lerpf(-6, 3, smoothstep(1, 14, blocks)))

# One moving source for the whole wall. The parapet cuts the high layers until
# the listener leans over the rim or the first bodies spill onto the floor.
func swarm(h: Node3D, channel: Variant) -> AudioStreamPlayer3D:
	if h.gone >= h.FALLS or arena.over:
		hush(channel)
		return null
	var crest: Vector3 = h.crest()
	var near := smoothstep(0.0, h.RISES, h.t)
	var drop := smoothstep(0.0, h.FALLS, h.gone)
	var at: Vector3 = crest + Vector3.DOWN * (9 * (1 - near) + 40 * drop) + h.place.out * 0.74
	if not is_instance_valid(channel):
		var layers := Sfx.together(["wall_swarm", "wall_claws", "wall_howls"])
		if not layers:
			return null
		channel = play_on("wall_swarm", at, 1, 0, h, layers)
		if not channel:
			return null
	var mix: AudioStreamSynchronized = channel.stream
	var edge := 1 - smoothstep(1.2, 8, crest.distance_to(arena.player.position))
	var over := maxf(edge, smoothstep(h.RISES - 0.8, h.RISES + 1.5, h.t))
	channel.global_position = at
	channel.pitch_scale = 0.62 + 0.28 * near - 0.41 * drop
	channel.volume_db = Sfx.LEVELS.wall_swarm - 4 * (1 - near) - 22 * drop
	channel.attenuation_filter_cutoff_hz = 850 + 8500 * near * over
	mix.set_sync_stream_volume(0, -1.0 - 1 * near)
	mix.set_sync_stream_volume(1, -4.0 - 24 * (1 - near) - 8 * (1 - over) - 38 * smoothstep(0, 1.2, h.gone))
	mix.set_sync_stream_volume(2, 1.0 + 4 * smoothstep(0, 0.75, h.gone) - 31 * (1 - smoothstep(4, 10.9, h.t)) - 7 * (1 - over))
	return channel

# Wind, the city, and the sound of being hunted.
func still_city() -> void:
	hush(city_power)
	city_power = null

func still_tower() -> void:
	hush(tension)
	tension = null

func tower(delta: float) -> void:
	if arena.over or arena.is_cleared() or arena.need_mouse and not arena.playing or arena.danger.level <= 0:
		if tension:
			still_tower()
		return
	var danger: float = arena.danger.level
	if not is_instance_valid(tension):
		if danger < 0.02:
			return
		var layers := Sfx.together(["shaft_air", "deep_steel", "loaded_concrete"])
		if not layers:
			return
		tension = play_on("shaft_air", null, 1.0, -60, null, layers)
		if not tension:
			return
		tension.pitch_scale = 1.0
	var mix: AudioStreamSynchronized = tension.stream
	var hush_db: float = 0.33 * arena.danger.hush_db + 39 * arena.rush.hush + 42 * arena.gloom + 4 * arena.cover
	var still: bool = arena.lights_out or arena.debt.still > 0 or arena.player.reach and is_instance_valid(arena.player.reach.hole) and arena.player.reach.hole.hushed
	var db := -80.0 if still else -3.0 - hush_db
	tension.volume_db = move_toward(tension.volume_db, db, delta * 125)
	mix.set_sync_stream_volume(0, linear_to_db(maxf(0.0001, 0.54 * smoothstep(0, 0.48, danger))))
	mix.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, 0.62 * smoothstep(0.19, 0.83, danger))))
	mix.set_sync_stream_volume(2, linear_to_db(maxf(0.0001, 0.77 * smoothstep(0.56, 1, danger))))

# Stains already samples the spray. No need to read the positions of
# hundreds of thousands of clots back from the graphics chip.
func clots(at: Vector3, up: float, power: float) -> void:
	var now := Time.get_ticks_msec()
	if power < 0.12 or now - arena.heard.get("clot_patter", -1000) < 295:
		return
	var weight := smoothstep(0.12, 2.6, power)
	play("clot_patter", at, randf_range(0.82, 1.14), lerpf(-7, 2, weight))
	if (up < 0.55 or power >= 1.3) and now - arena.heard.get("clot_drips", -2000) > 1210:
		play("clot_drips", at, randf_range(0.76, 1.24), lerpf(-3, 2, weight))

# Pick the nearest live nail, never a detached strip or an empty peg.
# First component of rnd in dice.gdshaderinc, down to the low 16 bits.
static func gust_luck(front: int) -> float:
	var x := (front * 1664525 + 1013904223) & 0xffffffff
	var y := (((front * 747796405 + 2891336453) & 0xffffffff) * 1664525 + 1013904223) & 0xffffffff
	var z := (((front ^ 277803737) & 0xffffffff) * 1664525 + 1013904223) & 0xffffffff
	x = (x + y * z) & 0xffffffff
	y = (y + z * x) & 0xffffffff
	z = (z + x * y) & 0xffffffff
	x ^= x >> 16
	y ^= y >> 16
	z ^= z >> 16
	return float((x + y * z) & 65535) / 65535.0

# Follow the gust front in Flutter, including the pull under a rotor.
func gust(delta: float) -> void:
	gust_due -= delta
	if gust_due > 0:
		return
	var wind := arena.flutter
	var force := wind.strong + wind.pull.length() * 0.45
	gust_due = randf_range(0.58, 1.5) / clampf(force, 0.4, 1.7)
	if force < 0.15 or arena.lights_out or arena.over or arena.gloom > 0.4 or arena.rush.hush > 0.3 or arena.danger.quiet > 0:
		return
	var nearest_nail := 9.0 * 9.0
	var heavy := false
	var at := Vector3.ZERO
	var cue := ""
	for patch: MultiMeshInstance3D in arena.clings.hung():
		var on: Dictionary = patch.get_meta("on")
		for cell: Vector2i in on:
			var bits: Array = on[cell]
			if not bits:
				continue
			var part: Array = bits[0] if bits[0][3].g > 0 else bits[-1]
			if part[3].g == 0:
				continue
			var nail: Vector3 = patch.to_global(part[1].origin)
			var d := nail.distance_squared_to(arena.player.position + Vector3.UP)
			if d < nearest_nail:
				nearest_nail = d
				at = nail
				heavy = absf(part[3].a) > 1.9 or part[3].g < 0.48
				var material: float = part[2].a
				cue = "loose_links" if is_equal_approx(material, Arena.Flutter.IRON) else "wind_tape" if is_equal_approx(material, Arena.Flutter.PLASTIC) else "wind_rag"
	if cue:
		var way := Arena.Flutter.WAY.normalized()
		var pos := Vector2(at.x, at.z)
		var u := (pos.dot(way) - wind.run) / 34.0 + 0.13 * sin(pos.dot(Vector2(-way.y, way.x)) * 0.14)
		var front := floori(u)
		var since := (1.0 - fposmod(u, 1.0)) * 4.86
		var strength := lerpf(0.3, 1.0, gust_luck(front))
		var hard := force * (0.3 + 2.6 * strength * smoothstep(0, 0.24, since) * exp(-since * 0.81))
		var gain := clampf(linear_to_db(hard), -17, 4)
		if cue != "loose_links":
			# Catch the same strip at the end of the swing. Only one answer per gust.
			var peak := 0.91 if heavy else 0.48
			if front != answered_front and since >= peak and since < peak + 0.46:
				answered_front = front
				play("banner_slap" if heavy else "tape_rustle", at, randf_range(0.87, 1.1), gain)
				return
			if since < peak or since > 3.6:
				gust_due = minf(gust_due, 0.24)
				if since > 0.19:
					return
		play(cue, at, randf_range(0.8, 1.16), gain - 3 if cue != "loose_links" else gain)

func in_shadow(delta: float) -> void:
	var boss := arena.boss
	var dark := 0.0
	if arena.sight.night > 0 and is_instance_valid(boss) and not arena.over:
		var far := arena.player.camera.global_position.distance_to(boss.global_position + Vector3.UP * 1.6)
		dark = smoothstep(-0.3, 1.15, arena.sight.night - far)
	shadow = move_toward(shadow, dark, delta * 4)
	lungs = maxf(lungs - delta, 0)
	if dark > 0.5 and lungs <= 0:
		lungs = randf_range(2.1, 2.9)
		play("night_lungs", boss.global_position + Vector3.UP * 2, randf_range(0.76, 1.05))

# A blast empties the air as the front reaches the player. Overlapping
# fronts leave one gap, followed by one shower as the water comes down.
func scatter_rain(at: Vector3, radius: float, speed: float) -> void:
	if arena.wave < 1 or arena.city.pours < 0.12 or arena.over or arena.dry > 0.8 or not is_instance_valid(arena.player):
		return
	var far := at.distance_to(arena.player.position)
	if far > radius:
		return
	if rain_gap <= 0 or rain_floor != arena.wave:
		rain_gap = 0.49 + far / speed
	else:
		rain_gap = maxf(0.49, minf(rain_gap, 0.49 + far / speed))
	rain_at = at
	rain_floor = arena.wave

# The renderer already ranks the edges by distance once a second.
func runoff(edges: Array, eye: Vector3) -> void:
	if not edges or (arena.next and arena.next.visible) or arena.over or arena.wave < 1 or arena.lights_out or arena.rush.hush > 0.2 or arena.gloom > 0.3 or arena.get_tree().paused or arena.city.pours < 0.13 or rain_gap > 0:
		return
	var edge: Vector4 = edges[randi() % mini(3, edges.size())]
	var at := Vector3(edge.x, edge.y, edge.z)
	if eye.distance_squared_to(at) < 49 and not arena.is_under_next(at):
		play("runoff", at, randf_range(0.71, 1.35), linear_to_db(arena.city.pours) + randf_range(-4, 1))

func showers(delta: float) -> void:
	var amount: float = arena.city.pours
	if amount < 0.08 or arena.wave <= 0 or arena.lights_out or arena.gloom > 0.3 or arena.rush.hush > 0.2 or arena.debt.still > 0 or (arena.next and arena.next.visible):
		rain_gap = -1.0
		return
	var p := arena.player
	if rain_floor == arena.wave and rain_gap > 0:
		rain_gap -= delta
		if rain_gap <= 0 and arena.dry < 0.8:
			play("rain_returns", rain_at, randf_range(0.78, 1.11), linear_to_db(amount))
		elif rain_gap < 0.49:
			rain.volume_db -= 30 * smoothstep(0.0, 0.07, rain_gap)
			return
	else:
		rain_gap = -1.0
	wet_metal -= delta * amount
	if wet_metal <= 0:
		wet_metal = randf_range(0.31, 1.04)
		if not p.suit and arena.dry < 0.5 and p.gun.is_visible_in_tree():
			play("water_receiver", null, randf_range(0.81, 1.36), linear_to_db(amount) + randf_range(-3, 2))
	wet_floor -= delta * amount
	if wet_floor > 0:
		return
	wet_floor = randf_range(0.10, 0.23)
	var start := Arena.cell_at(p.position)
	rain_hit(start + Vector2i(randi_range(-2, 2), randi_range(-2, 2)), amount)

func rain_hit(cell: Vector2i, amount: float) -> void:
	var kind: String = arena.map.get(cell, " ")
	var spot := arena.cell_center(cell.x, cell.y) + Vector3.UP * arena.level.global_position.y
	if (arena.shell and arena.shell.is_covered(spot)) or arena.is_under_next(spot):
		return
	var deck: bool = arena.rig != null and Vector3i(cell.x, 1, cell.y) in arena.rig.rig.decks
	if not deck and kind not in [".", "c"]:
		return
	var cue := "water_grate" if deck else "water_board" if kind == "c" else "water_stone"
	spot.y += Arena.Rig.HIGH if deck else Arena.CRATE_H if kind == "c" else 0.04
	play(cue, spot, randf_range(0.72, 1.29), linear_to_db(amount) + randf_range(-2, 3))

# Only the larger drops that the floor actually receives. Skip distant
# splashes and keep the patter sparse even under the heaviest rain.
func downpour(at: Vector3, amount: float) -> void:
	var now := Time.get_ticks_msec()
	if now < next_splash or amount < 0.04 or arena.player.position.distance_squared_to(at) > 64:
		return
	next_splash = now + int(randf_range(68, 184) / amount)
	play("blood_downpour", at, randf_range(0.64, 1.23), linear_to_db(amount) + randf_range(-3.5, 1.5))

# A low front rolls away from the ribs with the ring of pale light.
func pulse() -> void:
	var sunk := arena.sight.sunk
	if sunk <= 0.02 or arena.player.health >= 36 or arena.over:
		return
	var at := arena.player.position + Vector3.UP
	var ring := play("artery_wave", at, 1, linear_to_db(sunk))
	if ring:
		var way := -arena.player.basis.z
		ring.create_tween().tween_property(ring, "global_position", at + way * Arena.Sight.FAST, 1.0)

# The friend's own copy of the sled also calls once a step. Fade both layers
# together when the ride ends, even if the body or the friend is gone.
var rides := {}

func sled(rider: Node3D, speed: float, blood: float, grounded: bool, delta: float) -> void:
	var id := rider.get_instance_id()
	var channel: Variant = rides.get(id)
	if not is_instance_valid(channel):
		var layers := Sfx.together(["sled_cloth", "sled_spray"])
		if not layers:
			return
		channel = play_on("sled_cloth", rider.global_position, 1, -50, rider, layers)
		if not channel:
			return
		rides[id] = channel
	channel.set_meta("last_slide", Engine.get_physics_frames())
	var fast := clampf(speed / 13, 0, 1)
	var mix: AudioStreamSynchronized = channel.stream
	mix.set_sync_stream_volume(0, -8 * blood)
	mix.set_sync_stream_volume(1, linear_to_db(maxf(blood, 0.001)))
	channel.pitch_scale = lerpf(channel.pitch_scale, 0.61 + 0.84 * fast, 1 - exp(-delta * 16))
	channel.volume_db = move_toward(channel.volume_db, -9 + fast * 10 if grounded else -60, delta * 720)
	channel.max_db = channel.volume_db

func listen(delta: float) -> void:
	if rides:
		for rider: Variant in rides.keys():
			var slide: Variant = rides[rider]
			if not is_instance_valid(slide) or arena.over or Engine.get_physics_frames() - slide.get_meta("last_slide") > 2:
				hush(slide)
				rides.erase(rider)
	if arena.over and arena.collapse and arena.collapse.how == "out" and is_instance_valid(arena.collapse.wayout) and arena.collapse.wayout.quiet:
		return
	breath -= delta
	if is_instance_valid(pursuer):
		play("rasp", pursuer.position + Vector3.UP, pursuer.throat, 0, pursuer)
		breath = 0.66 + 0.16 * arena.player.position.distance_to(pursuer.position)
		pursuer = null
	if not ambience.playing and "wind" in Sfx.all:
		ambience.stream = Sfx.all.wind[0]
		ambience.volume_db = Sfx.LEVELS.wind
		ambience.bus = Mixer.through("World", "wind")
		ambience.play()
	if not rain.playing and "rain" in Sfx.all:
		rain.stream = Sfx.all.rain[0]
		rain.bus = Mixer.through("World", "rain")
		rain.volume_db = -60
		rain.play()
	var injury := maxf(clampf(1 - (arena.player.health - 10) / 35.0, 0, 1), arena.player.edge.worn())
	var hurt := maxf(injury, arena.player.fall.stunned)
	var bridge: bool = arena.goal != null and arena.goal.bridge != null and arena.goal.bridge.holds(arena.player.position)
	var inside := bridge or arena.shell != null and arena.shell.is_covered(arena.player.position)
	arena.cover = move_toward(arena.cover, float(inside), delta * 1.6)
	var site := Mason.site_of(arena.level)
	arena.gloom = move_toward(arena.gloom, float(site != null and site.how.has("dark")), delta * 1.6)
	arena.dry = move_toward(arena.dry, float(inside or arena.is_under_next(arena.player.position) or arena.rig != null and arena.rig.covers(arena.player.position)), delta * 1.6)
	in_shadow(delta)
	listen_room(delta, bridge)
	var before := arena.danger.beat
	arena.danger.listen(arena, delta, hurt)
	tower(delta)
	if arena.danger.beat > before: # the player hears the beat, so the player sees the beat
		arena.hud.pulse = 1
		pulse()
	var returning := arena.city.kaboom.returns()
	var hush_db := 0.0 if arena.city.kaboom.since < City.Kaboom.LEAVES else arena.danger.hush_db * (1 - returning) + arena.rush.hush * 26
	# Leave room for the rotor between bursts. The city hum follows the wind.
	hush_db += 24 * arena.city.topple.veil + 8 * arena.cover
	rain.volume_db = linear_to_db(maxf(arena.city.pours, 0.001)) + Sfx.LEVELS.rain - hush_db - maxf(arena.cover * 9, arena.dry * 5)
	rain.volume_db -= 26 * arena.debt.still
	ambience.volume_db = Sfx.LEVELS.wind - 45 * arena.debt.still + 6 * arena.player.ledge.over + arena.city.now.wind * 5 - hush_db - arena.cover * 7 + (-2 if Sfx.headphones else 1)
	if arena.city.kaboom.since < City.Kaboom.LEAVES:
		ambience.volume_db += 8 * (1 - smoothstep(0, 1.65, absf(arena.city.kaboom.due(arena.player.position))))
	ambience.volume_db += 7 * returning + arena.player.edge.wind() + arena.player.flight.wind()
	if arena.gloom > 0 and arena.city.kaboom.since > City.Kaboom.LEAVES:
		ambience.volume_db -= 36 * arena.gloom
		rain.volume_db -= 36 * arena.gloom
		drip_time -= delta
		if drip_time <= 0:
			drip_time = randf_range(2.7, 5.8)
			var at := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(2.5, 6.0)
			play("cold_drip" if randf() < 0.72 or "cold_drip" not in arena.heard else "cloth_shift", arena.player.position + at, randf_range(0.83, 1.15))
	else:
		drip_time = 1.2
	if arena.player.reach and is_instance_valid(arena.player.reach.hole) and arena.player.reach.hole.hushed:
		ambience.volume_db -= 24
		rain.volume_db -= 24
	if arena.lights_out:
		ambience.volume_db = -80
		rain.volume_db = -80
	ambience.volume_db -= 24 * shadow
	if not is_instance_valid(city_power) and arena.wave > 0 and not (arena.need_mouse and not arena.playing):
		city_power = play_on("window_hum", null, 1.0, -50)
	if is_instance_valid(city_power):
		var dim := smoothstep(0, 1, arena.city.stares)
		var level := minf(ambience.volume_db + 2, Sfx.LEVELS.window_hum) - 39 * dim
		city_power.volume_db = move_toward(city_power.volume_db, level, delta * 85)
	gust(delta)
	showers(delta)
	far_time -= delta
	if far_time <= 0:
		far_time = randf_range(8.5, 19)
		if not arena.lights_out and arena.city.topple.veil == 0 and arena.gloom == 0 and arena.danger.level < 0.58 and arena.danger.quiet <= 0 and arena.rush.hush <= 0 and arena.city.kaboom.since > City.Kaboom.LEAVES:
			var where := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(6, 10)
			var voices := ["far", "lonely", "knocking" if arena.shell else "iron_wind"]
			if arena.city.pours > 0.21:
				voices.append("rainpipe")
			play(voices.pick_random(), arena.player.position + where + Vector3.DOWN * 3, randf_range(0.79, 1.14))
	arena.faint = move_toward(arena.faint, hurt, delta * 1.5)
	drain(injury)

# Colours and sounds go away when you're badly hurt.
func drain(injury := 0.0) -> void:
	var muffled := maxf(arena.faint * 0.75, smoothstep(0, 0.7, arena.player.fall.daze) if not arena.over else 0.0)
	# The pulse and pale colours last longer than the ringing. Let the player
	# hear again while getting up, even with the heart still pounding.
	if arena.player.knacks.hushed():
		var held := (Time.get_ticks_msec() - int(arena.heard.get("held_air", -10000))) * 0.001
		muffled = maxf(muffled, 0.55 * smoothstep(0.0, 0.12, held) * (1 - smoothstep(0.42, 0.93, held)))
	var fall = arena.player.fall
	if not arena.over and fall.stunned > 0:
		var up := smoothstep(fall.FOURS[0], fall.TIMES.down.over, fall.t) if fall.how == "down" else 1.0
		muffled = lerpf(muffled, minf(muffled, injury * 0.75), up)
	muffled = maxf(muffled, arena.sight.sunk * 0.89)
	var tailor = arena.player.tiny.by
	if is_instance_valid(tailor) and tailor.caught:
		muffled = maxf(muffled, 0.83)
	if is_instance_valid(arena.player.leech) and arena.player.leech.on:
		muffled = maxf(muffled, 0.91 * smoothstep(0.54, 0.66, arena.player.leech.bite))
	var k = arena.city.kaboom
	if not arena.over and k.since < k.met and k.since < k.LEAVES:
		Sfx.vacuum(51 * smoothstep(0.0, 0.39, k.since))
	elif not arena.over and k.since >= k.met and k.since - k.met < 1.1:
		# Keep the edge of the bang clear before your hearing goes.
		var after: float = k.since - k.met
		muffled = maxf(muffled, 1 - smoothstep(0.43, 1.1, after)) * smoothstep(0.083, 0.4, after)
	if arena.slab and arena.slab.is_down() and arena.slab.in_light(arena.player.position):
		var since := arena.slab.t
		muffled = maxf(muffled, 0.69 * smoothstep(0.055, 0.16, since) * (1 - smoothstep(0.4, 2.6, since)))
	Sfx.muffle(maxf(muffled, 0.55 * arena.city.topple.veil))
	arena.air.adjustment_saturation = 1 - maxf(arena.faint * 0.7, arena.debt.still * 0.55)
	arena.air.adjustment_contrast = 1 + arena.faint * 0.15

# One scrape and one last knock near the ground. A crowd shares the gaps.
func on_stone(e: Node3D, joint: int, last: bool) -> void:
	var cue := "last_knock" if last else "cramp_drag"
	if arena.over or Time.get_ticks_msec() - arena.heard.get(cue, -500) < 223:
		return
	if e.pieces.size() <= joint or not is_instance_valid(e.pieces[joint].get("part")):
		return
	var limb: Vector3 = e.pieces[joint].part.global_position
	if limb.distance_squared_to(arena.player.position) < 81 and absf(limb.y - e.ground) < e.size * 0.95:
		play(cue, limb, randf_range(0.79, 1.18), randf_range(-3, 1))

# Wait for the body, even if the cage slows or the enemy misses the deck.
func deck_hit(e: Node3D) -> void:
	var tree := arena.get_tree()
	var lift = arena.lift
	for frame in 100:
		await tree.physics_frame
		if not is_instance_valid(lift) or not lift.rides() or not is_instance_valid(e) or e.parts.is_empty() or not is_instance_valid(e.parts[0]):
			return
		var at: Vector3 = e.parts[0].global_position
		if at.y < lift.ground() + 0.54:
			if lift.on_deck(at):
				play_for_all("deck_body", at, randf_range(0.87, 1.11))
			return
