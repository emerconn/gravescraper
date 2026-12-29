extends RefCounted
# The volumes of the player: guns, enemies and surroundings, each with a slider of the player (settings.gd). Every sound of a group goes through a bus of the group,
# which leads to the bus that the sound always had (sfx.gd), so the echo, the muffling and the city stay as before.
# Whatever is in no group (the player's own body, the menu, what the game says) only follows the slider VOLUME.

const Sfx := preload("res://game/sfx.gd")
const BASES := ["World", "Rooftop", "Behind", "Across", "Contact", "Reload"]
const GROUPS := {
	guns = ["boom", "blast", "rocket", "detonate", "missile", "launch", "barrage", "cannon", "burst_fire", "airburst", "shrapnel", "gatling", "judgement", "inferno", "repulse", "shell", "brass", "casing", "nock", "draw", "snag", "click", "spin", "rack", "clack"],
	enemies = ["groan", "snarl", "scream", "roar", "rasp", "lunge", "bellow", "defiance", "gurgle", "shriek", "scuttle", "shuffle", "squelch", "crawl", "crawls", "squirm", "hatch", "rear", "whine", "howl", "caw", "squawk", "peck", "inflate", "deflate", "stomp", "tread", "knuckle",
		"chant", "invoke", "reborn", "crowd_gasp", "many_throats", "convict_roar", "heap_chorus", "heap_groan", "grate_claws", "ceiling_walk", "crow_warn"],
	around = ["wind", "rain", "thunder", "far", "lonely", "iron_wind", "knocking", "rainpipe", "lightning", "city_crack", "city_roll", "cloud_roll", "sky_tear", "fork_reply", "vane", "gears", "steam", "steam_line", "gas_jet", "drill_pipe", "drain_light", "cold_drip", "filament", "street", "street_quake",
		"tower_grind", "tower_swing", "tower_trip", "burning", "firefront", "ignite", "embers", "flame", "girder", "groan_steel", "bell", "toll", "broken_bell", "car_horn", "car_yelp"],
}

static var levels := {} # how loud each group is, 0 to 1
static var group_of := {} # of each sound, looked up once

static func group(sound: String) -> String:
	if sound not in group_of:
		var found := ""
		for of: String in GROUPS:
			if sound in GROUPS[of]:
				found = of
		if not found and (sound in Sfx.LATCH or Sfx.bus(sound) == "Reload" or sound.begins_with("gun_") and (sound in Sfx.REPORT or sound.trim_prefix("gun_") in ["bow", "crossbow", "slug", "choke", "fan", "switch", "pillow", "snow", "nail_gun", "freeze", "scythe", "reverse", "cleave", "reap", "gravity", "tesla"])):
			found = "guns"
		if not found and sound in Sfx.Foley.calls:
			found = "enemies"
		group_of[sound] = found
	return group_of[sound]

# The bus for a sound that would go to `base`.
static func through(base: String, sound: String) -> String:
	var of := group(sound)
	if of == "" or base not in BASES:
		return base
	var name := base + " " + of
	return name if AudioServer.get_bus_index(name) >= 0 else base

# How loud a group is. The buses are made the first time, behind all others, because a bus can only lead to a bus before.
static func sets(of: String, level: float) -> void:
	levels[of] = level
	if AudioServer.get_bus_index(BASES[0]) < 0: # the sounds aren't there yet (sfx.gd)
		return
	for base: String in BASES:
		var name := base + " " + of
		var at := AudioServer.get_bus_index(name)
		if at < 0:
			Sfx.add_bus()
			at = AudioServer.bus_count - 1
			AudioServer.set_bus_name(at, name)
			AudioServer.set_bus_send(at, base)
		AudioServer.set_bus_volume_db(at, linear_to_db(maxf(level * level, 0.00001))) # squared, because ears work that way
