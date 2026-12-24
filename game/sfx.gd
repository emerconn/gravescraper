extends RefCounted
# All sounds are generated. Each note is [start Hz, end Hz, seconds, volume, noise 0-1].

const Guns := preload("res://game/guns.gd")
const RATE := 22050

static func make_all() -> Dictionary:
	var all := {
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
		buy = make([[660, 660, 0.06, 0.25, 0.0], [990, 990, 0.14, 0.25, 0.0]]),
		deny = make([[160, 150, 0.1, 0.3, 0.1], [110, 100, 0.18, 0.3, 0.1]]),
		wonder = make([[392, 392, 0.08, 0.22, 0.0], [523, 523, 0.08, 0.22, 0.0], [659, 659, 0.08, 0.22, 0.0], [1047, 1047, 0.35, 0.22, 0.0]]),
		boom = make([[120, 25, 0.5, 0.55, 0.85]]),
		freeze = make([[900, 2600, 0.2, 0.2, 0.1]]),
		shatter = make([[3000, 700, 0.2, 0.3, 0.7]]),
		crack = make([[300, 80, 0.05, 0.4, 0.9], [140, 50, 0.12, 0.35, 0.8]]),
		splat = make([[260, 60, 0.05, 0.5, 0.95], [110, 45, 0.16, 0.45, 0.75], [70, 160, 0.07, 0.2, 0.9]]),
		swing = make([[500, 150, 0.15, 0.25, 0.9]]),
		roar = make([[60, 130, 0.4, 0.5, 0.4], [130, 40, 0.9, 0.5, 0.5]]),
	}
	for id: String in Guns.ALL:
		all["gun_" + id] = make(Guns.ALL[id].sound)
	return all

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
