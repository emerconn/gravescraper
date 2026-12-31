extends Node
# Voice chat (`arena.voices`, issue 88): friends hear each other from the place where each friend stands. The player's microphone comes in here, is packed into pieces of 40 ms and goes to
# every friend who wants to hear the player (`net.speaks`, on a lane where a lost piece holds up nothing). A friend's pieces come out at the friend's head (Speaker).
# Off means off: no microphone, nothing sent, and nothing received either, because every game says which voices the player wants (`ears`), and a voice goes to nobody else.
# The engine packs and unpacks (QOA, 3 bits for a sample), because a script would need ten times as long.
# The microphone is only open while a friend wants to hear the player, or while the player tries the microphone out, and never in a test or a picture (`feed` stands in).

const Arena := preload("res://game/arena.gd")
const Settings := preload("res://game/settings.gd")
const Keys := preload("res://game/keys.gd")
const Sfx := preload("res://game/sfx.gd")
const Mate := preload("res://game/mate.gd")
const Sounds := preload("res://game/sounds.gd")
const RATE := 16000 # samples a second of a voice. More isn't needed for words
const PIECE := 640 # samples in a piece, 40 ms
const EARLY := 20 # samples of the piece before, once more in front: the packing needs a run-up, or a tick comes with every piece
const LATE := 20 # and one block at the end, because the engine gives back two samples less than went in
const BLOCK := 8 # bytes for 20 samples
const PACKED := (PIECE + EARLY) / 20 * BLOCK # bytes of sound in a piece. In front stand the number of the piece and how loud the player speaks
const LAST := 128 # added to the number of the last piece
const HOLDS := 0.35 # seconds that an open microphone goes on after the last word
const LETS_GO := 0.16 # and after the key has gone up, or the end of the word is missing
const AHEAD := 1600 # samples that wait before a voice begins, a tenth of a second: pieces come unevenly over the internet
const BEHIND := 5600 # and when more than so many wait, a piece is left out
const CUT := 1.4 # seconds between the last word of a dying friend and the first word of the ghost
const TRIES := 12.0 # seconds the player hears the player's own voice
const USUAL := 64 # how loud a piece is when the player speaks as usual
const OFF := 0 # what the setting `voice` may be,
const KEY := 1 # talking while a key is down,
const OPEN := 2 # or always
const HEARD := 14.0 # metres away an enemy hears a player who speaks as usual without a pause (with pauses some 10), when the host wants enemies to hear voices
const LOUDER := 1.6 # seconds until a louder voice counts in full: a cough is over by then,
const QUIETER := 0.6 # and until silence does
const START := "user://start.cfg" # what the engine reads before the game begins (application/config/project_settings_override)
const SWITCH := "audio/driver/enable_input"

static var feed := Callable() # stands in for the microphone in tests: gives the samples since the last call, 48,000 a second
static var wants := {} # number: which players that friend wants to hear, a bit for each
static var muted := {} # number: true
static var loudness := {} # number: how loud, 1.0 if missing
static var raw := PackedVector2Array() # from the microphone, not yet packed
static var tail := PackedFloat32Array() # the last samples of the piece before
static var rumble := 0.0 # what the microphone hums along
static var still := 0.01 # how loud the room is when nobody speaks,
static var usual := 0.05 # and the player as usual
static var is_open := false # the microphone
static var failed := -INF # when the microphone last wouldn't open, in milliseconds
static var hears_nothing := 0.0 # seconds of perfect silence: the system keeps the microphone from the game
static var number := 0 # of the next piece
static var habit := 0.05 # how loud the player has spoken on the whole, which says what a whisper and a scream are. `usual` follows within a second, for the loudness on the line
static var spoken := 0 # pieces that count in `habit`
static var overheard := false # what the host has said: enemies hear the voices

var arena: Node3D
var speakers := {} # number: Speaker
var told := [] # what the friends know: which friends the player wants to hear, and from the host whether enemies hear the voices
var told_to := 0 # and which friends know that
var speaking := 0.0 # seconds that the player's voice still goes out
var level := 0.0 # how loud the player is right now, for the display
var tries := 0.0 # seconds left of trying the microphone out
var echo: Speaker # the player's own voice then
var signs := Control.new()
var strain := 0.0 # how loud the player has been for the last seconds, 1 as usual
var since := 0.0 # seconds until the enemies hear the player again

func _init(from: Node3D) -> void:
	arena = from
	name = "voices"
	process_mode = PROCESS_MODE_ALWAYS # friends go on talking while the player is in the menu

func _ready() -> void:
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.draw.connect(paint)
	arena.hud.add_child(signs)
	signs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ProjectSettings.get_setting(SWITCH, false) and OS.get_name() == "macOS" and AudioServer.get_driver_name() == "Dummy" and "--audio-driver" not in OS.get_cmdline_args():
		forgets() # a Mac without a microphone has no sound at all then, because the engine gives up the whole driver
		arena.hud.tells.call_deferred("NO MICROPHONE, AND SO NO SOUND\nVoices are off now. Start the game once more, and everything sounds again")
		arena.hud.settings.change.call_deferred("voice", OFF)

# --- Which friends the player hears, and who hears the player ---

func mode() -> int:
	return Settings.now.voice

func net() -> RefCounted:
	return arena.coop.net if arena.coop else null

# A bit for each friend that the player wants to hear.
func ears() -> int:
	var all := 0
	if mode() != OFF and net():
		for id: int in net().others():
			all |= int(not muted.get(id, false)) << id
	return all

# And for each friend who wants to hear the player.
func listeners() -> int:
	var all := 0
	if mode() != OFF and net():
		for id: int in net().others():
			all |= (wants.get(id, 0) >> net().me & 1) << id
	return all

func hear_ears(from: int, v: Array) -> void:
	if v.size() != 2 or not v[0] is int or not v[1] is int:
		return
	wants[from] = v[0] & 15
	if v[1] in [0, 1] and not hosts() and overheard != (v[1] == 1):
		overheard = v[1] == 1
		if mode() != OFF:
			arena.hud.tells("ENEMIES HEAR YOUR VOICE\nWhisper, or a crowd comes" if overheard else "ENEMIES DON'T HEAR YOU ANY MORE\nTalk as loud as you like")

# --- Whether enemies hear the voices, and from how far away ---

func hosts() -> bool:
	return arena.Net.Host.us != null

# The host decides for everybody in the room. A player alone sees the player's own setting.
func is_overheard() -> bool:
	return Settings.now.overheard if hosts() or not net() else overheard

# How many metres away an enemy still hears the player. A whisper reaches hardly anybody, and a scream of two seconds everybody.
func carries() -> float:
	return minf(HEARD * pow(strain, 1.5), arena.Noises.MOST)

func is_heard() -> bool:
	return is_overheard() and net() and tries <= 0 and carries() >= 2 and not arena.player.down and not (arena.hud.grave and arena.hud.grave.how) and not arena.coop.busy

# The room has changed, or the numbers in the room.
func gone(id: int) -> void:
	wants.erase(id)
	muted.erase(id)
	loudness.erase(id)
	if speakers.has(id):
		speakers[id].queue_free()
		speakers.erase(id)

func mutes(id: int) -> void:
	muted[id] = not muted.get(id, false)

# --- Every frame ---

func _process(delta: float) -> void:
	var line := net()
	if line:
		var now := [ears(), int(Settings.now.overheard) if hosts() else -1]
		if now != told or hash(line.here) != told_to:
			told = now
			told_to = hash(line.here)
			line.tell("ears", now)
	tries = maxf(tries - delta, 0.0)
	opens(listeners() != 0 or tries > 0)
	speaking = maxf(speaking - delta, 0.0)
	level = maxf(level - delta * 4, 0.0)
	if is_open:
		gathers()
	else:
		strain = 0.0
	since -= delta
	if since <= 0 and is_heard():
		since = 0.5
		arena.noise.made(arena.player.camera.global_position, carries(), net().me)
	if line:
		for word: Array in line.words:
			if ears() >> word[0] & 1 and word[1].size() == 2 + PACKED: # a changed game sends voices that nobody asked for
				if not speakers.has(word[0]):
					speakers[word[0]] = Speaker.new(self, word[0])
					add_child(speakers[word[0]])
				speakers[word[0]].hears(word[1])
		line.words.clear()
	for id: int in speakers:
		speakers[id].step(delta)
	if echo:
		echo.step(delta)
	signs.queue_redraw()

# --- The microphone ---

# Whether the engine lets the game have the microphone. On a Mac the engine only asks at the start of the game, so the wish goes into a file that the engine reads then.
# Never switch that on for everybody: on a Mac without a microphone the engine then gives up all sound of the game.
static func allowed() -> bool:
	if ProjectSettings.get_setting(SWITCH, false):
		return true
	if OS.get_name() == "macOS":
		if not FileAccess.file_exists(START):
			var file := ConfigFile.new()
			file.set_value("audio", "driver/enable_input", true)
			file.save(START)
		return false
	ProjectSettings.set_setting(SWITCH, true)
	return true

# The setting has just changed.
func turns() -> void:
	if mode() == OFF:
		forgets()
	else:
		allowed()

static func forgets() -> void:
	DirAccess.remove_absolute(START)

func opens(on: bool) -> void:
	if feed:
		is_open = on
		return
	if on == is_open or not arena.need_mouse or on and Time.get_ticks_msec() - failed < 5000: # never in a test or a picture
		return
	if on and not allowed():
		return
	if on:
		AudioServer.input_device = Settings.read("voice", "microphone", "Default")
	var err := AudioServer.set_input_device_active(on)
	is_open = on and err == OK
	failed = Time.get_ticks_msec() if on and err != OK else -INF
	hears_nothing = 0.0
	raw.clear()

static func rate() -> int:
	return 48000 if feed else maxi(int(AudioServer.get_input_mix_rate()), 8000)

func gathers() -> void:
	raw.append_array(feed.call() if feed else AudioServer.get_input_frames(AudioServer.get_input_frames_available()))
	var need := rate() / 25
	if raw.size() > need * 12: # the game stood still, and nobody wants to hear the player half a second late from now on
		raw = raw.slice(raw.size() - need)
	while raw.size() >= need:
		packs(raw.slice(0, need), need)
		raw = raw.slice(need)

# One piece: fewer samples, without rumble, louder when the microphone is weak, and only when the player speaks.
func packs(part: PackedVector2Array, many: int) -> void:
	var out := PackedVector2Array()
	out.resize(EARLY + PIECE)
	tail.resize(EARLY)
	for i in EARLY:
		out[i] = Vector2(tail[i], tail[i])
	var each := float(many) / PIECE
	var gain := clampf(0.09 / usual, 0.7, 6.0)
	var sum := 0.0
	for i in PIECE:
		var from := int(i * each)
		var to := maxi(int((i + 1) * each), from + 1)
		var x := 0.0
		for k in range(from, to): # the middle of all samples, or what is too high for the lower rate would whistle along
			x += part[k].x + part[k].y
		x *= 0.5 / (to - from)
		rumble += (x - rumble) * 0.02
		x -= rumble
		sum += x * x
		x = clampf(x * gain, -1.0, 1.0)
		out[EARLY + i] = Vector2(x, x)
	var loud := sqrt(sum / PIECE)
	hears_nothing = hears_nothing + 0.04 if sum == 0.0 else 0.0
	still = lerpf(still, loud, 0.25 if loud < still else 0.006 if speaking <= 0 else 0.001) # a fan is the room after a while, and a long scream isn't
	var was := speaking > 0
	if wants_to_speak(loud):
		speaking = HOLDS if mode() == OPEN and tries <= 0 else LETS_GO
	var voiced := loud > still * 2.5 and loud > 0.003
	if voiced:
		usual = clampf(lerpf(usual, loud, 0.03), 0.01, 0.3)
	if voiced and speaking > 0:
		spoken = mini(spoken + 1, 1500)
		arena.hud.did("talked")
		habit = clampf(lerpf(habit, loud, 1.0 / (spoken + 25)), 0.005, 0.3)
	var force := minf(loud / habit, 6.0) if voiced and speaking > 0 else 0.0
	strain = lerpf(strain, force, 0.04 / (LOUDER if force > strain else QUIETER))
	for i in EARLY:
		tail[i] = out[PIECE + i].x
	if not was and speaking <= 0:
		return
	if not was or speaking <= 0: # a voice that begins or ends in the middle of a sound would click
		for i in EARLY + PIECE:
			out[i] *= clampf((i - EARLY) / 160.0, 0.0, 1.0) if not was else 1.0 - i / float(EARLY + PIECE)
	level = maxf(level, clampf(loud / usual, 0, 4) / 4)
	number = number + 1 & 127
	var piece := PackedByteArray([number | (LAST if speaking <= 0 else 0), clampi(roundi(loud / usual * USUAL), 0, 255)]) + squeeze(out)
	if tries > 0 and echo:
		echo.hears(piece)
	elif net():
		net().speaks(piece, listeners())

func wants_to_speak(loud: float) -> bool:
	if tries > 0:
		return true
	if mode() == KEY:
		return Keys.is_down("talk") and not arena.hud.console.visible and not (arena.hud.grave and arena.hud.grave.pages.waits_for)
	var over := still * 3.0
	if not Sfx.headphones and speakers.values().any(func(s: Speaker) -> bool: return s.talks()): # the friends come out of the loudspeakers and into the microphone
		over *= 3.0
	return loud > maxf(over, 0.004)

# The player hears the player's own voice for some seconds.
func tries_out() -> void:
	tries = TRIES if tries <= 0 else 0.0
	if not echo:
		echo = Speaker.new(self, -1)
		add_child(echo)

func microphones() -> PackedStringArray:
	return AudioServer.get_input_device_list() if arena.need_mouse else PackedStringArray(["Default"])

func next_microphone() -> void:
	var all := microphones()
	var now: String = Settings.read("voice", "microphone", "Default")
	Settings.write("voice", "microphone", all[(all.find(now) + 1) % all.size()])
	opens(false)

# --- Packing ---

# A sound file in memory, for the engine to pack.
static func squeeze(samples: PackedVector2Array) -> PackedByteArray:
	var data := samples.to_byte_array()
	var file := StreamPeerBuffer.new()
	file.put_data("RIFF".to_ascii_buffer())
	file.put_u32(36 + data.size())
	file.put_data("WAVEfmt ".to_ascii_buffer())
	file.put_u32(16)
	file.put_u16(3) # numbers with a point,
	file.put_u16(2) # two channels,
	file.put_u32(RATE)
	file.put_u32(RATE * 8)
	file.put_u16(8)
	file.put_u16(32) # four bytes each
	file.put_data("data".to_ascii_buffer())
	file.put_u32(data.size())
	file.put_data(data)
	return AudioStreamWAV.load_from_buffer(file.data_array, {"force/mono": true, "compress/mode": 2, "edit/trim": false, "edit/normalize": false}).data.slice(HEAD.size())

# What stands in front of every packed piece, always the same, so nobody sends the head and no changed game can lie there: one channel, how many samples, and the state in which the packing begins.
static var HEAD := head()
static func head() -> PackedByteArray:
	var all := StreamPeerBuffer.new()
	var many := EARLY + PIECE + LATE
	all.big_endian = true
	all.put_data("qoaf".to_ascii_buffer())
	all.put_u32(many)
	all.put_u32(1 << 24 | RATE)
	all.put_u16(many)
	all.put_u16(24 + many / 20 * BLOCK)
	all.put_u64(0)
	all.put_u64(0xe0004000)
	return all.data_array

static func unpack(packed: PackedByteArray) -> PackedVector2Array:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_QOA
	sound.data = HEAD + packed + packed.slice(packed.size() - BLOCK)
	sound.mix_rate = int(AudioServer.get_mix_rate()) # so the engine gives back each sample as the sample is
	var playing := sound.instantiate_playback()
	playing.start()
	return playing.mix_audio(1.0 / AudioServer.playback_speed_scale, EARLY + PIECE + LATE).slice(EARLY + 2, EARLY + 2 + PIECE)

# --- A friend's mouth ---

class Speaker extends AudioStreamPlayer3D:
	var voices: Node
	var who: int
	var number := -1
	var pushes: AudioStreamGeneratorPlayback
	var room := 0 # samples that fit in when nothing waits
	var last := PackedVector2Array() # the last piece, to fill a gap with
	var quiet := 9.0 # seconds since the last piece
	var loud := 0.0 # for the display
	var wall := 0.0 # how much of a wall stands between the friend and the player, 0-1
	var look := 0.0 # seconds until the next look at the walls
	var far := -1.0 # metres, a moment ago
	var bend := 1.0 # a voice that falls past gets deeper, as with everything fast (Flyby in sounds.gd)
	var ghost := false
	var cut := 0.0 # seconds that a friend who has just died says nothing

	func _init(of: Node, id: int) -> void:
		voices = of
		who = id
		var sound := AudioStreamGenerator.new()
		sound.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
		sound.mix_rate = RATE
		sound.buffer_length = 0.5
		stream = sound
		unit_size = 9.0 # friends understand each other across a floor
		bus = voices.bus_of(id)
		max_db = 11.1 # leave room for the full 200 percent at close range
		attenuation_filter_cutoff_hz = 20500 # a wall makes a voice dull, not the way

	func talks() -> bool:
		return quiet < 0.25

	func waits() -> int:
		return room - pushes.get_frames_available()

	func hears(piece: PackedByteArray) -> void:
		var missing := (piece[0] & 127) - number - 1 & 127
		number = piece[0] & 127
		if cut > 0:
			return
		if not playing:
			play()
			pushes = get_stream_playback()
			room = pushes.get_frames_available()
			missing = 0
			last.clear()
		if waits() < PIECE: # the voice begins, or the pieces came too late
			pushes.push_buffer(hush(AHEAD))
		elif missing in [1, 2, 3] and last: # lost on the way: the last sound once more, quieter and quieter, is better than a hole
			for k in missing:
				for i in last.size():
					last[i] *= 0.55
				if pushes.can_push_buffer(last.size()):
					pushes.push_buffer(last)
		quiet = 0.0
		loud = maxf(loud, piece[1] / 255.0)
		last = voices.unpack(piece.slice(2))
		if waits() < BEHIND and pushes.can_push_buffer(last.size()):
			pushes.push_buffer(last)
		if piece[0] & LAST:
			last.clear()

	static func hush(many: int) -> PackedVector2Array:
		var none := PackedVector2Array()
		none.resize(many)
		return none

	func step(delta: float) -> void:
		quiet += delta
		cut -= delta
		loud = maxf(loud - delta * 3, 0.0)
		var was := ghost
		ghost = voices.is_dead(who)
		if ghost and not was: # in the middle of a word
			if who >= 0 and playing and talks() and not voices.muted.get(who, false):
				voices.arena.play("last_word", global_position, 1.0, volume_db)
			cut = CUT
			quiet = 9.0
			stop()
		if quiet > (4.0 if ghost else 1.5) and playing: # the echo of a ghost goes on for longer
			stop()
		if playing:
			stands(delta)

	# Where the voice comes from: the friend's head. Without a place (in the menu, or before the friend is here) the voice is simply there. The voice of a dead friend comes from nowhere:
	# thin and hollow, with a long echo, and slowly round the player (the user, 2026-12-30: "like ghosts or something distant").
	func stands(delta: float) -> void:
		var eyes := get_viewport().get_camera_3d()
		if not eyes:
			return
		var here := eyes.global_position
		var at: Variant = voices.place_of(who)
		if ghost:
			var t := Time.get_ticks_msec() * 0.001 + who * 2.1
			at = here + Vector3(sin(t * 0.7), 0.6 * sin(t * 0.31), cos(t * 0.43)) * 4
		var is_there: bool = at != null and here.distance_to(at) < 300
		attenuation_model = ATTENUATION_INVERSE_DISTANCE if is_there and not ghost else ATTENUATION_DISABLED
		panning_strength = 0.0 if not is_there else 0.55 if ghost else 1.0
		global_position = at if is_there else here - eyes.global_basis.z
		look -= delta
		if look <= 0:
			look = 0.2
			wall = move_toward(wall, float(is_there and not ghost and not voices.arena.ray(here, at, Arena.WORLD).is_empty()), 0.5)
		var now := here.distance_to(at) if is_there and not ghost else -1.0
		var closes := (far - now) / maxf(delta, 0.001) if far >= 0 and now >= 0 else 0.0
		far = now
		bend = lerpf(bend, Sounds.Flyby.shift(closes) if absf(closes) < 80 else 1.0, 1 - exp(-delta * 8))
		pitch_scale = bend
		volume_db = linear_to_db(maxf(voices.loudness.get(who, 1.0), 0.001)) - 5 * wall - 5 * float(ghost)
		if who >= 0 and not ghost and now >= 0:
			volume_db += 5 * (1 - smoothstep(10.0, 19.0, now))
		if who >= 0:
			sounds_like(AudioServer.get_bus_index(bus))

	# The bus of this friend: dull behind a wall, and what makes a ghost.
	func sounds_like(line: int) -> void:
		var dull: AudioEffectLowPassFilter = AudioServer.get_bus_effect(line, 0)
		dull.cutoff_hz = 2300.0 if ghost else 20500.0 * pow(1300.0 / 20500.0, wall)
		for k in range(1, 4):
			if AudioServer.is_bus_effect_enabled(line, k) != ghost:
				AudioServer.set_bus_effect_enabled(line, k, ghost)

# Each friend has a bus, which leads into the echo of the place (World in sfx.gd).
static func bus_of(id: int) -> String:
	var called := "Voice %d" % id
	if id < 0 or AudioServer.get_bus_index("World") < 0: # the player's own voice, for a try
		return "Master"
	if AudioServer.get_bus_index(called) < 0:
		var line := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(line, called)
		AudioServer.set_bus_send(line, "World")
		var thin := AudioEffectHighPassFilter.new()
		thin.cutoff_hz = 420
		var again := AudioEffectDelay.new()
		again.tap1_delay_ms = 190
		again.tap1_level_db = -7
		again.tap1_pan = -0.5
		again.tap2_delay_ms = 410
		again.tap2_level_db = -11
		again.tap2_pan = 0.6
		again.feedback_active = true
		again.feedback_delay_ms = 380
		again.feedback_level_db = -9
		again.feedback_lowpass = 1800
		var vault := AudioEffectReverb.new()
		vault.room_size = 0.95
		vault.damping = 0.2
		vault.wet = 0.55
		vault.dry = 0.45
		for effect: AudioEffect in [AudioEffectLowPassFilter.new(), thin, again, vault]:
			AudioServer.add_bus_effect(line, effect)
	return called

# --- Where friends are ---

# Down, and waiting for a friend. A friend who is being dragged away still lives, and screams.
func is_dead(id: int) -> bool:
	var mate: Node3D = arena.coop.mates.get(id) if arena.coop else null
	return mate != null and mate.down and arena.soul.gone.has(id) and not (arena.hud.grave and arena.hud.grave.lobby and arena.hud.grave.lobby.is_here())

func place_of(id: int) -> Variant:
	if id < 0 or not arena.coop:
		return null
	var grave: Node3D = arena.hud.grave
	if grave and grave.lobby and grave.lobby.is_here():
		var plot: Node3D = grave.lobby.plots.get(id)
		return grave.lobby.global_transform * (plot.where() * plot.body.eyes().origin) if plot else null
	var mate: Node3D = arena.coop.mates.get(id)
	return mate.parts[-1].global_position if mate and mate.visible and not (grave and grave.how) else null

# --- Who talks right now: the names of the friends in the friends' colours, with bars that jump, and the player as well ---

func paint() -> void:
	var rows := []
	if speaking > 0 and (listeners() or tries > 0):
		rows.append(["YOU" if not is_heard() else "YOU, HEARD %d M AWAY" % carries(), net().me if net() else 0, level])
	for id: int in speakers:
		if speakers[id].talks():
			rows.append([arena.coop.name_of(id) if arena.coop else "", id, speakers[id].loud])
	var hud = arena.hud
	var before: Control = hud.ink # given back below, as in arrival.gd
	hud.ink = signs
	var in_grave: bool = hud.grave != null and hud.grave.how != ""
	for i in rows.size():
		var color := Color(Settings.tell(Mate.LOOKS[rows[i][1]].color))
		var at := Vector2(30, (signs.size.y * 0.4 if not in_grave else 40.0) + i * 30) # in the grave above everything that is scratched on the walls
		for k in 4:
			var high := 3.0 + 17.0 * clampf(rows[i][2] * (1.2 + sin(Time.get_ticks_msec() * 0.02 * (1 + k * 0.37) + k * 2)), 0, 1)
			signs.draw_rect(Rect2(at.x + k * 7, at.y - high / 2, 4, high), color)
		hud.text(at + Vector2(38, 7), rows[i][0], 19, color, -1)
	hud.ink = before
