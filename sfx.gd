extends RefCounted
# All sounds are generated. Each note is [start Hz, end Hz, seconds, volume, noise 0-1].

const RATE := 22050

static func make_all() -> Dictionary:
	return {
		shoot = make([[320, 60, 0.13, 0.3, 0.7]]),
		reload = make([[900, 700, 0.03, 0.2, 0.6], [0, 0, 0.5, 0.0, 0.0], [600, 900, 0.05, 0.25, 0.6]]),
		hit = make([[1100, 900, 0.04, 0.2, 0.0]]),
		headshot = make([[1600, 1600, 0.04, 0.22, 0.0], [2100, 2100, 0.07, 0.22, 0.0]]),
		kill = make([[500, 50, 0.3, 0.5, 0.5]]),
		orb = make([[200, 700, 0.18, 0.4, 0.0]]),
		hurt = make([[180, 80, 0.18, 0.4, 0.3]]),
		heal = make([[523, 523, 0.07, 0.2, 0.0], [784, 784, 0.07, 0.2, 0.0], [1047, 1047, 0.15, 0.2, 0.0]]),
		wave = make([[220, 220, 0.12, 0.25, 0.0], [330, 330, 0.12, 0.25, 0.0], [440, 440, 0.3, 0.25, 0.0]]),
		groan = make([[70, 105, 0.3, 0.22, 0.35], [105, 55, 0.6, 0.22, 0.45]]),
		rumble = make([[45, 70, 1.4, 0.5, 0.6]]),
		die = make([[400, 40, 0.9, 0.4, 0.2]]),
	}

static func make(notes: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	for n in notes:
		var count := int(n[2] * RATE)
		var start := data.size()
		data.resize(start + count * 2)
		for i in count:
			var t := float(i) / count
			phase = fmod(phase + lerpf(n[0], n[1], t) / RATE, 1.0)
			var tone := 1.0 if phase < 0.5 else -1.0
			var level: float = lerpf(tone, randf_range(-1, 1), n[4]) * (1.0 - t) * n[3]
			data.encode_s16(start + i * 2, int(level * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
