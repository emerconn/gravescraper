extends "res://test/test_coop.gd"
# Friends who talk with each other (voices.gd). No test ever opens a microphone: a made-up sound stands in (`Voices.feed`).

const Voices := preload("res://game/voices.gd")
const TONE := 700.0 # of the made-up voice

var made := 0 # samples so far
var from := 0
var talks_now := false
var force := 1.0 # 0.2 is a whisper and 4 a scream
var ears: AudioEffectCapture # what comes out of the friend's bus

# As much sound as a microphone would have given since the last call: a buzz in syllables with pauses for breath, or the hum of a room.
func voice() -> PackedVector2Array:
	if not from:
		from = Time.get_ticks_msec()
	var many := mini((Time.get_ticks_msec() - from) * 48 - made, 9600)
	made = (Time.get_ticks_msec() - from) * 48
	var out := PackedVector2Array()
	out.resize(maxi(many, 0))
	for i in out.size():
		var t := (made - many + i) / 48000.0
		var x := 0.12 * force * sin(TAU * TONE * t) * (0.6 + 0.4 * sin(TAU * 4 * t)) if talks_now and fmod(t, 1.6) < 1.3 else 0.0
		x += 0.0015 * sin(t * 311.0)
		out[i] = Vector2(x, x)
	return out

# How loud left and right are for so long, and how much of that is the made-up voice.
func hears(id: int, secs: float) -> Array:
	var line := AudioServer.get_bus_index(Voices.bus_of(id))
	if not ears:
		ears = AudioEffectCapture.new()
		ears.buffer_length = 4.0
		AudioServer.add_bus_effect(line, ears)
	ears.clear_buffer()
	await wait(secs)
	var all := ears.get_buffer(ears.get_frames_available())
	var sum := Vector2.ZERO
	var tone := 0.0
	var every := 0.0
	var wave := Vector2.ZERO
	var block := 0.0
	for i in all.size():
		sum += all[i] * all[i]
		var x := all[i].x + all[i].y
		block += x * x
		wave += Vector2(cos(TAU * TONE * i / 48000.0), sin(TAU * TONE * i / 48000.0)) * x
		if i % 2400 == 2399: # in pieces, because a hole in the line moves the wave
			tone += wave.length_squared() / 2400 * 2
			every += block
			wave = Vector2.ZERO
			block = 0.0
	var many := maxi(all.size(), 1)
	return [sqrt(sum.x / many), sqrt(sum.y / many), tone / maxf(every, 1e-9), all.size()]

func sets(what: String, to: Variant) -> void:
	Voices.Settings.now[what] = to # not in the file

# On a slow computer the zombies may have brought ONE down before both friends came, and then a ghost talks.
func stands_up() -> void:
	a.player.god = true
	if a.player.down:
		a.player.get_up(100)

# ONE talks, TWO hears ONE from the right side, and THREE has the voices off, and gets nothing at all.
func talks() -> void:
	Voices.feed = voice
	await in_order([0, 1, 2])
	await enter_room()
	await empty_floor()
	var p = a.player
	stands_up()
	p.position = [Vector3(24, 0, 16), Vector3(16, 0, 16), Vector3(16, 0, 24)][who]
	p.rotation.y = 0 # looks to -z, so ONE stands to the right of TWO
	sets("voice", [Voices.OPEN, Voices.OPEN, Voices.OFF][who])
	await all_at("stand")
	await wait(1.5)
	if who == 0:
		check(a.voices.wants.get(1) == 5 and a.voices.wants.get(2) == 0 and a.voices.listeners() == 2 and a.voices.is_open, "TWO wants to hear, THREE doesn't, and the microphone is open (%s)" % [a.voices.wants])
	await all_at("quiet")
	await wait(1)
	if who == 1:
		check(a.voices.speakers.is_empty() or not a.voices.speakers[0].talks(), "nobody hears the hum of a room")
	await all_at("talk")
	talks_now = who == 0
	await wait(1)
	if who == 1:
		await until(func() -> bool: return not a.voices.is_dead(0) and a.voices.place_of(0) != null and a.voices.place_of(0).distance_to(Vector3(24, 1.6, 16)) < 1, 5) # on a slow computer ONE is shown there a little later
		await wait(0.3)
		var heard: Array = await hears(0, 2.0)
		check(heard[0] > 0.004 and heard[1] > heard[0] * 1.3, "TWO hears ONE, from the right (left %.4f, right %.4f, ONE at %s, TWO at %s, turned %.2f)" % [heard[0], heard[1], a.voices.place_of(0), p.position, a.get_viewport().get_camera_3d().global_rotation.y])
		check(heard[2] > 0.5, "and that is the voice of ONE, not noise (%.2f)" % heard[2])
		check(a.voices.speakers[0].talks(), "the display says who talks")
		p.rotation.y = PI
		await wait(0.5)
		var turned: Array = await hears(0, 1.0)
		check(turned[0] > turned[1] * 1.3, "TWO turns round, and ONE is on the left (left %.4f, right %.4f)" % [turned[0], turned[1]])
	elif who == 2:
		await wait(3)
		check(a.voices.speakers.is_empty() and not a.voices.is_open and a.coop.net.line.listened == 0, "with the voices off nothing arrives, and no microphone is open (%d pieces)" % a.coop.net.line.listened)
	else:
		await wait(3.5)
		check(a.voices.speaking > 0, "ONE speaks")
	await all_at("heard")
	# TWO mutes ONE, and ONE sends nothing any more
	if who == 1:
		a.voices.mutes(0)
	await wait(1)
	await all_at("muted")
	var spoke: int = a.coop.net.line.spoke
	var listened: int = a.coop.net.line.listened
	await wait(1.5)
	if who == 0:
		check(a.coop.net.line.spoke == spoke and not a.voices.is_open, "nobody listens any more, so nothing is sent, and the microphone is shut (%d pieces)" % (a.coop.net.line.spoke - spoke))
	elif who == 1:
		check(a.coop.net.line.listened == listened, "a muted friend sends nothing")
		a.voices.mutes(0)
	await all_at("loud again")
	# THREE switches the voices on in the middle of the game
	if who == 2:
		sets("voice", Voices.KEY)
	await wait(2.0)
	if who == 2:
		check(a.voices.speakers.has(0) and a.voices.speakers[0].talks(), "THREE switches the voices on, and hears ONE at once")
		check(a.voices.is_open and a.voices.speaking <= 0, "and says nothing without the key")
	elif who == 0:
		check(a.voices.listeners() == 6, "ONE knows that both listen now")
		spoke = a.coop.net.line.spoke
		await wait(4)
		var each: float = (a.coop.net.line.spoke - spoke) / 4.0
		check(each > 20 and each < 27, "a voice is %.1f pieces of %d bytes a second, some %.1f kB/s with everything around" % [each, 2 + Voices.PACKED, each * (2 + Voices.PACKED + 7 + 8 + 48 + 40) / 1000.0])
	await all_at("both listen")
	# Nonsense from a changed game
	if who == 0:
		talks_now = false
		await wait(1)
		var junk := PackedByteArray()
		for size: int in [0, 1, 2, 40, 266, 267, 390, 900]:
			junk.resize(size)
			for k in 12:
				for i in size:
					junk[i] = randi()
				a.coop.net.speaks(junk, 15)
			await wait(0.6)
		a.coop.net.tell("ears", ["nobody"])
		a.coop.net.tell("ears", [])
		a.coop.net.tell("ears", [999])
		await wait(1)
	await all_at("junk")
	check(a.coop.mates.size() == 2 and a.coop.net.is_in(), "nonsense does nothing, and everybody is still here")
	await all_at("end")

# Over a bad line, behind a wall, falling, dead, and for a friend who comes in later.
func hollers() -> void:
	Voices.feed = voice
	if who == 0:
		loses = 0.08
	await in_order([0, 1])
	await enter_room()
	sets("voice", Voices.OPEN) # the start of a game reads the settings
	await empty_floor()
	var p = a.player
	stands_up()
	p.position = [Vector3(16, 0, 10), Vector3(16, 0, 16)][who]
	p.rotation.y = 0
	talks_now = who == 0
	await all_at("stand")
	bad_line = true
	await wait(3)
	var near: Array = [0.0, 0.0, 0.0, 0]
	if who == 1:
		check(a.voices.speakers.has(0) and a.voices.speakers[0].talks(), "a friend who comes later hears the others at once")
		near = await hears(0, 3.0)
		check(near[0] > 0.004 and near[2] > 0.5, "over a line that stops and loses packets the voice still comes through (%.4f, %.2f)" % [near[0], near[2]])
	else:
		await wait(3)
	bad_line = false
	await all_at("bad line")
	p.position = [Vector3(5, 0, 5), Vector3(30, 0, 28)][who] # far away
	await wait(1.5)
	if who == 1:
		var far: Array = await hears(0, 1.0)
		check(far[0] < near[0] * 0.5 and far[0] > near[0] * 0.03, "34 metres away the voice is quieter, but still there (%.4f instead of %.4f)" % [far[0], near[0]])
	else:
		await wait(1)
	await all_at("far")
	await all_at("dies")
	if who == 0:
		p.down = true
		await wait(1)
		p.last.dies() # off the tower: a friend who only lies there talks on as before
	if who == 1:
		check(await until(func() -> bool: return a.coop.mates[0].down, 5) and not a.voices.is_dead(0), "ONE is down, and no ghost yet")
		check(await until(func() -> bool: return a.voices.is_dead(0), 5) and a.voices.speakers.has(0), "ONE dies")
		if not a.voices.speakers.has(0):
			return
		await wait(0.2)
		check(not a.voices.speakers[0].talks() and not a.voices.speakers[0].playing, "in the middle of a word")
		check(await until(func() -> bool: return a.voices.speakers[0].talks(), 4), "and then the ghost talks")
		var line := AudioServer.get_bus_index("Voice 0")
		await wait(0.5)
		check(AudioServer.is_bus_effect_enabled(line, 3) and a.voices.speakers[0].attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED, "hollow, with a long echo, and from nowhere")
		var ghost: Array = await hears(0, 2.0)
		check(ghost[0] > 0.002, "TWO hears the ghost (%.4f)" % ghost[0])
	else:
		await wait(6)
	await all_at("ghost")
	if who == 0:
		p.down = false
		p.position = Vector3(16, 0, 12)
	if who == 1:
		check(await until(func() -> bool: return not a.voices.speakers[0].ghost and a.voices.speakers[0].talks(), 5), "ONE is up again, and sounds alive")
		await wait(0.5)
		check(not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Voice 0"), 3), "without the echo of a ghost")
	await all_at("alive")

# ONE speaks so loud for so long. How many metres away an enemy hears ONE, at most.
func speaks(how: float, secs: float) -> float:
	force = how
	talks_now = true
	var most := 0.0
	var ends := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < ends:
		await process_frame
		most = maxf(most, a.voices.carries())
	talks_now = false
	return most

# Enemies hear the voices when the host wants so: a whisper reaches nobody, a cough hardly anybody, and a scream brings a crowd.
func overheard() -> void:
	Voices.feed = voice
	await in_order([0, 1])
	await enter_room()
	sets("voice", Voices.OPEN)
	sets("overheard", false)
	await empty_floor()
	var p = a.player
	stands_up()
	p.position = [Vector3(6, 0, 6), Vector3(28, 0, 28)][who]
	await all_at("stand")
	await wait(1)
	var e: Node3D
	if who == 1:
		e = put("walker", Vector3(18, 0, 18), 1, 0.0) # 14 m from TWO, and 17 m from ONE
		e.think = INF
		e.sees = true # or the enemy goes into the ground after a while, and comes out somewhere else
	await all_at("an enemy")
	if who == 0:
		await speaks(1, 6) # the game learns how loud ONE speaks as usual
		await speaks(4, 2.5)
	else:
		await wait(8.5)
		check(a.noise.loud.is_empty() and a.coop.mine(e), "at first no enemy hears a voice (%s, %s)" % [a.noise.loud, a.coop.mine(e)])
	await all_at("deaf")
	await wait(3)
	# The host decides for everybody
	if who == 0:
		sets("overheard", true)
	check(await until(func() -> bool: return a.voices.is_overheard(), 5), "the host has said that enemies hear the voices")
	await all_at("the rule")
	if who == 0:
		Voices.habit = 0.055
		await wait(3)
		var whisper: float = await speaks(0.2, 3)
		await wait(3)
		var cough: float = await speaks(4, 0.25)
		await wait(3)
		var usual: float = await speaks(1, 4)
		check(whisper < 2.5 and cough < 14 and usual > 6 and usual < 16, "a whisper reaches %.1f m, a cough %.1f, and the usual voice %.1f" % [whisper, cough, usual])
		await wait(3)
	else:
		await wait(17)
		check(a.coop.mine(e), "all that is no reason for an enemy 17 m away to turn to ONE (%s)" % [a.noise.loud])
	await all_at("softly")
	if who == 0:
		var scream: float = await speaks(4, 3)
		check(scream > 28, "a scream reaches %.1f m" % scream)
		check(await until(func() -> bool: return a.coop.roll.size() == 1 and a.coop.mine(a.coop.roll.values()[0]), 5), "and the enemy who was after TWO comes for ONE")
	else:
		check(await until(func() -> bool: return a.noise.loud.has(0), 6) and await until(func() -> bool: return not a.coop.mine(e), 6), "TWO loses the enemy to the scream of ONE")
	await all_at("the scream")
	if who == 0: # an enemy who doesn't see anybody stops, listens and hurries on, and doesn't stop again
		e = a.coop.roll.values()[0]
		e.think = INF
		e.sees = false
		e.storms = false # an enemy of a tide never stops
		e.lost = 3.0
		e.unseen = 5.0
		a.noise.listened.clear()
		a.noise.made(p.position, 40.0, 0)
		check(e.harks > 0.3 and e.hears.distance_to(p.position) < 0.1 and e.lost == 0, "an enemy who has lost ONE stands still and turns to the voice (%.2f s, %.1f m away, storms %s)" % [e.harks, e.position.distance_to(p.position), e.storms])
		check(e.unseen >= 5.0, "but may still go into the ground when the enemy is stuck")
		e.harks = 0.0
		e.strike = 9.0
		a.noise.made(p.position, 40.0, 0)
		check(e.harks == 0 and e.pacing > 1.4, "the next word only makes the enemy hurry")
		e.sees = true
		a.noise.listened.clear()
		a.noise.made(p.position, 40.0, 0)
		check(e.harks == 0, "and an enemy who sees ONE never stops")
		# The clock: a scream brings enemies who were still to come, but not while a test, a KABOOM or a boss has stopped the clock
		a.noise.brought = 0.0
		a.noise.made(p.position, 40.0, 0)
		check(a.timer == INF, "a stopped clock stays stopped")
		a.noise.brought = 0.0
		a.timer = 2.0
		a.rush.mood = "lull"
		a.rush.left_in = 0
		var all: int = a.to_spawn
		a.noise.made(p.position, 40.0, 0)
		check(a.timer <= 0.4 and a.rush.left_in == 2 and a.to_spawn == all, "a scream brings two enemies at once, and no more than the floor has")
		a.timer = INF
		a.rush.left_in = 0
		a.noise.made(p.position, 40.0, 0)
		check(a.timer == INF and a.rush.left_in == 0, "and not again right away")
		a.coop.net.tell("loud", ["here", 9])
		a.coop.net.tell("loud", [Vector3(NAN, 0, 0), 20.0, 0])
		a.coop.net.tell("loud", [Vector3.ZERO, 9000.0, 0])
		a.coop.net.tell("loud", [Vector3.ZERO, 20.0, 1])
	await all_at("the ears")
	await wait(0.5)
	if who == 1:
		check(not a.noise.loud.has(1) and a.noise.loud[0][1] <= 45, "nonsense makes no noise")
	# A dead player talks on, and no enemy hears the ghost
	if who == 0:
		p.down = true
		await wait(0.5)
		a.noise.loud.clear()
		var ghost: float = await speaks(4, 2)
		check(ghost > 20 and a.noise.loud.is_empty(), "nobody hears a ghost")
		p.down = false
	else:
		await wait(2.5)
	await all_at("the end")
