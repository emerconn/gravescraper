extends RefCounted
# The volumes of the player: guns, enemies and surroundings, each with a slider of the player (settings.gd). Every sound of a group goes through a bus of the group,
# which leads to the bus that the sound always had (sfx.gd), so the echo, the muffling and the city stay as before.
# Whatever is in no group (the player's own body, the menu, what the game says) only follows the slider VOLUME.

const Sfx := preload("res://game/sfx.gd")
const BASES := ["World", "Rooftop", "Behind", "Across", "Contact", "Reload"]
const THUNDER := ["roof_bolt", "rod_spit", "lamp_shards", "city_crack", "city_roll", "fork_reply", "sky_tear", "cloud_roll"]
const GROUPS := {
	guns = ["gun_bone", "gun_shin", "gun_spit", "gun_teeth", "gun_humerus", "gun_flint", "gun_bladder", "gun_staff", "gristle_pull", "socket_grind", "socket_seat", "ribs_open", "teeth_pour", "teeth_seat", "ribs_shut", "tooth_grows", "knuckle_cup", "dice_stone", "joints_roll",
		"gun_hoarse", "gun_glutton", "gun_ravenous", "belly_grumble", "belly_growl", "belly_whine", "iron_teeth", "bite_snarl", "hand_chew", "brass_chew", "full_burp", "meat_gulp", "snout_snap", "pocket_meat", "pocket_bite", "floor_tear", "stomach_spray",
		"rounds_home",
		"bone_grip",
		"straw_cry",
		"straw_grip", "straw_skin", "straw_death", "straw_jerk", "straw_husk", "straw_lands", "straw_spill", "straw_teeth", "straw_pin", "doll_rattle", "straw_knock",
		"still_blast", "rounds_in",
		"floor_cannon",
		"staff_call", "staff_light", "staff_dull", "staff_burst", "staff_dark", "staff_take", "staff_drop", "staff_floor",
		"oil_wipe", "steel_wipe", "steel_clean", "hull_breach",
		"gun_hangman", "line_out", "barb_in", "hemp_bites", "hemp_holds", "hemp_parts", "hemp_torn", "knot_turn", "rope_palm", "knot_closes", "two_bodies", "fuse_spits", "charred_fibre",
		"pistol_arc", "pistol_palm", "pistol_turn", "first_slide",
		"boom", "blast", "rocket", "detonate", "missile", "launch", "barrage", "cannon", "burst_fire", "airburst", "shrapnel", "gatling", "barrel_catch", "barrel_drive", "barrel_brake", "judgement", "inferno", "repulse", "shell", "brass", "casing", "nock", "draw", "snag", "click", "spin", "rack", "clack",
		"chain_snap", "kicking", "pull_free", "purge", "split_wood", "case_bursts", "belt_crack", "belt_pass", "belt_strike", "belt_scorch", "brass_pile", "round_pops", "snatch", "wire_cut", "flare_light", "fuse_pull", "ignition", "circuit", "spool", "deploy", "ripcord", "ice_fall", "skid", "glaze", "smoked", "brass_links", "blade_hit", "catch_chain", "monument_hit",
		"fling_stone", "grind_bone", "shred", "saw_up", "wrench", "hauling", "fizzing", "wick", "impale", "pottery", "clay_launch", "urn_full", "ashes", "mains", "jar_full", "jar_step", "full_load", "install", "shaft_stick", "shaft_thrust", "cord_hand", "gun_up", "rail_tap", "thread_turn", "part_loose", "peg_free",
		"brass_feeds", "short_belt", "belt_haul", "tailspin", "lock_on", "battery", "shorted", "dive_air", "siren", "prop", "concussion", "exhaust", "blade_turn", "granite", "cable_snap", "dragon_breath", "crackle", "discharge", "damned", "quench", "die_stamp", "vise", "forge_open", "pit_burst", "snap_shut", "swallow_pit",
		"pulled_under", "uncork", "let_out", "plant_pit", "extinct", "pillar_down", "sentence", "vortex", "gun_hook", "rake_deck", "drone_brass", "belt_brass", "cannon_brass", "swallowed_load", "links_taut", "cut_through", "mill_steel", "peg_back", "gun_down", "pin", "ricochet", "mag_drop", "casing_hiss", "reload_minigun", "rotor", "quad",
		"gear_slam", "gun_lands", "stock_smack", "links_crash", "mag_bounce", "brass_skip", "shell_skip"],
	enemies = ["palm_dirt", "slip_dirt",
		"deck_cry", "deck_body",
		"throat_lock",
		"tower_exhale", "horizon_howl", "giant_rim", "giant_drag", "stone_finger", "palm_warn", "palm_inhale", "stone_clap", "fist_mash", "fist_bone", "fist_hide", "finger_rip",
		"rider_scream", "fin_pulp",
		"dead_grasp",
		"pin_meat", "straw_fall",
		"heard_words",
		"gas_swells", "gas_skin",
		"lower_knock", "book_heel", "sleeve_pull", "felt_hit", "coat_rim", "coat_slips", "coat_falls", "lamp_tick",
		"pin_tip", "hem_rip", "pin_hum", "spool_turn", "lockstitch", "stitch_taut", "dust_stride", "needle_flight", "needle_stone", "tape_out", "tape_whip", "sole_flex", "sole_clap", "glass_bell", "glass_seal", "glass_flaw", "bell_burst", "red_cord",
		"other_side", "missed_side", "pipe_nails",
		"throat_push", "held_heel",
		"cramp_drag", "last_knock",
		"rope_kick",
		"many_boots", "many_elbows", "friend_voice",
		"rush_knuckles", "ally_shot",
		"haul_roar", "haul_inhale", "haul_release",
		"fist_earth", "fist_recedes",
		"noose_gasp",
		"night_lungs",
		"hole_knuckles", "hole_pull", "hole_rake", "hole_spill",
		"wall_swarm", "wall_claws", "wall_howls", "swarm_comes", "swarm_hit", "swarm_break",
		"waker_bark", "waker_howl", "rope_latch", "rope_scrape",
		"grave_miss",
		"seat_heave", "neck_roar", "spur_crack", "fist_run", "ruck", "over_reach", "palm_close", "own_skull", "arm_flops", "rim_bellow", "rim_scream", "chest_rail", "meat_plough", "brute_skid",
		"crowd_pulp",
		"stone_air",
		"office_mass", "office_wave", "office_stamp", "office_hit",
		"worm_bore", "worm_maw", "tooth_crack", "worm_entry", "worm_dive", "worm_gulp", "worm_flank", "worm_plate", "worm_rears", "worm_split",
		"arm_wind", "palm_stone", "finger_drag", "wall_tug",
		"mast_load", "mast_coil", "mast_spit", "ground_charge", "mast_strike", "floor_arc", "short_out", "mast_ping", "mast_kink", "mast_lost",
		"groan", "snarl", "scream", "roar", "rasp", "lunge", "bellow", "defiance", "gurgle", "shriek", "scuttle", "shuffle", "squelch", "crawl", "crawls", "squirm", "hatch", "rear", "whine", "howl", "caw", "squawk", "peck", "inflate", "deflate", "stomp", "tread", "knuckle",
		"chant", "invoke", "reborn", "crowd_gasp", "many_throats", "convict_roar", "heap_chorus", "heap_groan", "grate_claws", "ceiling_walk", "crow_warn",
		"jostle", "leak", "fissure", "stone_hit", "pluck", "flop", "lip", "gulp", "gnaw", "fang", "suction", "unfold", "hook_out", "passage", "brittle", "ice_slide", "rim_blow", "tread_crush", "wing_rake", "lock_ribs", "hand_slam", "hook_blow", "hook_link", "sever_rite", "beam", "stitch",
		"join_bone", "spiral", "wall_crash", "downpour", "bladder", "raw", "plummet", "gut", "hook_in", "whirl", "hook_cast", "fury", "heart_hit", "open_chest", "entomb", "quarry", "furrow", "snort", "pluck_wing", "mill", "scorch", "wheel_cut", "inhale", "silenced", "wail", "choir",
		"sweep_hand", "abyss", "belly_slap", "restart_lung", "dirge", "procession", "acid_meat", "knee_break", "butcher_end", "rip_down", "bull_snort", "claw_stone", "disappear", "from_below", "steel_leap", "birth_pain", "windup_teeth", "choir_sheds", "limbs_rain", "last_roar", "heart_stops", "unchained", "emerge", "buried_fist", "unravel", "mill_arm",
		"rider_cry", "ride_up", "ride_back", "leg_bite", "leg_climb", "leg_latch", "brute_over", "rim_quake", "fist_arc", "fist_high", "brute_grip", "brute_reach", "rim_acid", "acid_swells", "acid_face", "blind_bite", "face_trap", "brute_through", "stone_socket", "brute_empty", "brute_cut", "brute_flat", "crow_peers", "wings_fold", "friend_unravel", "friend_hurt",
		"friend_blows", "upstairs_cry", "arm_on_steps", "reach_rip", "over_lip", "slab_dust", "body_wall", "neck_stumps", "heap_wakes", "grave_splits", "grave_buckles", "came_along", "burrow_in", "hole_swallows", "hole_wakes", "breathing_grave", "under_tiles", "heavy_knee", "crow_stone", "face_over", "wall_cry", "street_end", "wall_chain", "sill_dust", "wall_fingers", "still_alive",
		"wall_load", "gift_taken", "gift_arm", "dives_in", "limb_door", "rib_drag", "floor_teeth", "shin_flop", "shin_slip", "stub_flip", "fingernails", "limb_pull", "nerve_jolt", "heap_trample", "heap_pile", "heap_wall", "heap_leaks", "heap_winded", "heap_rush", "heap_coil", "heap_warn", "heap_air", "palm_roll", "sole_roll", "last_chest", "back_unzips",
		"heap_unwinds", "heap_fury", "last_throat", "sewn_head", "sewn_arm", "heap_folds", "thread_break", "heap_listens", "heap_slam", "heap_flung", "heap_spring", "sewn_loose", "skull_butt", "ear_bite", "sewn_grip", "stone_teeth", "heap_rakes", "teeth_clash", "heap_swipe", "draw_breath", "below", "chunk", "crop", "split", "stone_wing", "acid",
		"lob", "spit", "awaken", "four_arms", "arm_flop", "flesh_drop", "flesh_burst"],
	around = THUNDER + ["banner_slap", "tape_rustle",
		"acid_flesh",
		"hoist_horn", "hoist_plate", "hoist_start", "hoist_motor", "hoist_load", "rack_rung", "brake_slip", "storey_air", "storey_hit", "hoist_window", "iron_pass", "coat_hook", "hoist_stop", "buffer_spring", "cable_part", "cage_scrape", "cage_street",
		"sail_lift", "sail_ribs", "sail_gasp", "sails_open", "sail_beat", "beat_dust", "sail_air", "torn_flap", "sail_hole", "sails_shut", "sail_joint", "sail_away",
		"reel_glass", "box_fall", "drag_canvas", "reel_grip", "valve_start", "hose_kick", "nozzle_roar", "wet_wall", "wet_hide", "wet_pane", "valve_shut", "brass_whip", "canvas_end", "wet_arc",
		"vein_pull", "glove_spasm", "slip_grip", "glove_smack", "saw_draw", "saw_cloth", "saw_flesh", "saw_bone", "last_sinew", "sawn_gasp", "wrist_drop", "wrist_roll", "wrist_earth", "glove_skip", "ankle_jerk", "wet_pocket", "glove_drum",
		"distant_foot", "city_foot", "tower_foot", "pane_shiver", "tower_knees", "skyline_wind", "skyline_hit",
		"chain_boot", "ledge_steel", "saddle_hit", "balance_steel", "fin_catch", "seat_drop", "ride_cry", "coat_fins", "hat_slap", "fin_cough", "spur_cry", "steel_front", "glass_row", "street_howl", "bulb_pop", "warhead_stop",
		"soul_swap", "skull_air", "skull_quiet", "buried_bell", "first_air",
		"lug_grip", "lug_cast", "lug_strain", "lug_catch", "hand_bell", "pail_head", "foam_burst", "gas_whistle", "hold_bone", "tap_bone", "split_bone", "hold_china", "tap_china", "split_china", "hold_sheet", "tap_sheet", "split_sheet", "hold_bottle", "tap_bottle", "split_bottle", "hold_block", "tap_block", "split_block", "hold_timber", "tap_timber", "split_timber", "hold_rubber", "tap_rubber", "split_rubber", "hold_scalp", "tap_scalp", "split_scalp",
		"dead_palm", "dead_boo", "show_rise", "seat_wound", "row_shock", "row_feast", "show_clock", "show_light", "row_toss", "show_skid", "show_drop", "hop_clap", "cold_five", "tape_hum", "camera_arm",
		"teacher_word", "teacher_nod", "buried_laugh", "spade_earth", "lamp_match", "teacher_hat",
		"sled_ribs", "sled_cloth", "sled_spray", "sled_shins", "sled_wall",
		"heel_wave", "boot_ball",
		"muscle_beat", "valve_beat", "wall_lung", "lip_flutter", "gum_smack", "gape_hurt", "gape_yawn", "gut_chews", "wall_pulp", "knit_wall", "muscle_step", "blood_jet", "organ_cry", "last_spasm", "empty_lung",
		"old_stair", "shut_stair",
		"table_roof",
		"bedrock", "ice_line", "get_clear", "tower_rip", "break_row", "walk_apart", "close_in", "edge_grind", "chasm_air", "rift_heel", "last_swing", "wedged",
		"red_bell", "track_sings", "rail_gate", "yard_horn", "heavy_train", "car_whispers", "axle_pair", "cowcatcher", "car_scrape", "train_coat",
		"bet_hand", "stake_down", "lost_hand", "mock_coins", "bet_lost", "stone_up", "wager_split", "bet_won", "bet_slabs",
		"winch", "spent_motor", "idle_motor", "cage_dark", "cage_gives", "cage_spark",
		"well_fall", "well_strike",
		"mirror_dark", "mirror_lit", "mirror_chip", "mirror_rod", "mirror_burst", "mirror_drive",
		"release_pin", "link_cascade", "link_pile", "loose_ping", "link_drag", "yard_drum", "swing_start", "hook_brake", "link_strike",
		"wheel_cry", "valve_stop", "oil_spit", "pipe_warn", "pipe_anger", "rig_warn", "well_burst", "drill_loose", "leg_shear", "beam_fold", "mast_down", "rig_road",
		"split_run", "split_chip", "gap_air", "floor_burst", "shaft_roar", "shaft_pass", "roof_rise", "roof_burst", "roof_settle", "slab_jolt",
		"linen_return", "vinyl_return", "strip_kick", "hemp_turn",
		"water_stone", "water_grate", "water_board", "water_receiver", "runoff", "rain_returns",
		"clot_patter", "clot_drips", "loose_links", "wind_rag", "wind_tape", "air_draw", "lamp_stutter", "window_hum",
		"blood_spout", "blood_downpour",
		"saint_glass", "lamp_yanked", "lamp_bursts", "links_part", "links_heap", "fabric_sails", "fabric_lands", "linen_brush", "vinyl_brush", "hinge_strips", "hinge_twists", "hinge_snaps", "frame_bang",
		"brick_bite", "wood_bite", "blocks_drop", "wall_sinks", "crate_snaps", "floor_void",
		"transport", "blade_wash", "yard_pass", "line_uncoils", "line_heaps", "rope_taut", "earth_out", "line_wind", "brick_air", "soldier_cuff",
		"plate_lower", "plate_seat", "weight_creak", "pin_bite", "pin_tears", "lock_falls", "lock_splits", "corner_sag", "plate_scream", "chain_pays", "last_pin", "plate_air", "plate_blow", "pit_dust", "pit_step",
		"sky_fault", "jet_burst", "spire_break", "core_bend", "bent_girder", "wall_air", "facade_rips", "block_crush", "street_wave", "dust_front",
		"shaft_air", "deep_steel", "loaded_concrete",
		"office_slam", "under_footings", "tower_fault", "frame_bend", "facade_glass", "office_rush", "pipe_tap", "pipe_jet", "pipe_flash", "office_fire", "office_lock", "office_drop", "tower_below",
		"ankle_steel", "pin_shear", "slit_wind", "cab_warning", "door_boot", "door_bolts", "asphalt", "empty_hull", "bent_hull", "cab_grit", "loose_bolt",
		"wind", "rain", "thunder", "far", "lonely", "iron_wind", "knocking", "rainpipe", "lightning", "vane", "gears", "steam", "steam_line", "gas_jet", "drill_pipe", "drain_light", "cold_drip", "filament", "street", "street_quake",
		"tower_grind", "tower_swing", "tower_trip", "burning", "firefront", "ignite", "embers", "flame", "girder", "groan_steel", "bell", "toll", "broken_bell", "car_horn", "car_yelp",
		"rain_body", "floor_fire", "torch_sparks", "wood_flare", "wet_ash", "charred_wood", "door_hinge", "door_stop", "door_latch", "breaker", "lamp_sag", "corner_tally", "corner_gives", "hiss", "splinter", "intruder", "giving", "batter", "backdraft", "forewarning", "stay", "underfoot", "bridge_step", "unboxed", "nailstorm", "nail_slip",
		"lid_blow", "lid_taps", "blood_trail", "dead_air", "floor_claw", "falling_dead", "arc_fall", "flashover", "tube_out", "starter_tick", "bluebottle", "tube", "bell_scuff", "spent_bell", "stop_bell", "drop_clapper", "bell_hammer", "ship_bell", "fire_bell", "gallows_bell", "sink_bronze", "yield_iron", "answer_dead", "death_knell", "toll_reply", "wake_bronze",
		"lock_frame", "hoist_bell", "above_gives", "floor_folds", "floor_rips", "crown_break", "pipe_stop", "pipe_rack", "wall_flat", "wall_peel", "crate_blow", "crate_burst", "crate_loose", "slab_crush", "through_stone", "slab_slam", "slab_warn", "pipe_roll", "crate_slide", "last_chase", "front_tear", "lamp_return", "stall_roof", "pole_folds", "car_caves",
		"street_body", "street_glass", "long_drop", "link_tight", "brake_seats", "drum_slips", "winch_horn", "shackle_burst", "ceiling", "topple", "teeter", "masonry", "stonefall", "gale", "livewire", "gusher", "updraft", "plaster", "horn_dies", "hearse_roof", "tower_wakes", "earth_rattle", "slab_return", "aftershock", "deck"],
}

static var group_of := {} # of each sound, looked up once

static func group(sound: String) -> String:
	if sound not in group_of:
		var found := ""
		for of: String in GROUPS:
			if sound in GROUPS[of]:
				found = of
		if not found and (sound in Sfx.LATCH or Sfx.bus(sound) == "Reload" or sound.begins_with("gun_") and (sound in Sfx.REPORT or sound.trim_prefix("gun_") in ["bow", "crossbow", "slug", "choke", "switch", "pillow", "snow", "nail_gun", "freeze", "scythe", "reverse", "cleave", "reap", "gravity", "tesla"])):
			found = "guns"
		if not found and sound in Sfx.Foley.calls:
			found = "enemies"
		group_of[sound] = found
	return group_of[sound]

# Keep the original sends. The quiet guns and blows have no tower echoes.
const BLOWS := ["nuke", "fist_stop", "fist_go", "fist_floor", "bare_bone", "stone_knock", "hammer_blow", "hammer_drive", "hammer_crush",
	"pistol_whip", "buttstroke", "punt", "club_bone", "club_stone", "club_split", "jaw_club", "harvest",
	"slam", "fists", "pound", "ram", "plough", "crater", "body_wall", "wall_crash", "brute_flat", "slab_slam"]
const WARNINGS := ["worm_bore", "arm_wind", "ground_charge", "lunge", "rasp", "bellow", "defiance", "windup_teeth", "crow_warn", "heap_warn", "brute_reach", "bull_snort"]
const EXTRAS := {"Warnings": "enemies", "Thunder": "around", "Blows guns": "guns", "Blows enemies": "enemies", "Blows around": "around"}

static func through(base: String, sound: String) -> String:
	if base not in BASES or AudioServer.get_bus_index("World guns") < 0:
		return base
	var of := group(sound)
	if base == "World":
		if sound in THUNDER:
			return "Thunder"
		if sound in BLOWS or (of == "guns" and (sound.begins_with("gun_") or Sfx.bus(sound) == "Rooftop" or sound in ["blast", "burst_fire", "barrage", "missile", "shrapnel", "belt_crack"])):
			base = "Blows"
		elif of == "enemies" and (sound in WARNINGS or sound in Sfx.Foley.calls):
			return "Warnings"
	return base + " " + of if of else base

static func channel(name: String, send: String) -> void:
	Sfx.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, name)
	AudioServer.set_bus_send(index, send)

# Godot mixes from right to left. Both keys must have passed the volume
# sliders in the current block. Neither the echo nor a motor keeps the crowd down.
static func setup() -> void:
	if roll and roll.is_valid():
		roll.kill()
	normal.clear()
	dip = 0.0
	for of: String in ["enemies", "around", "guns"]:
		for base: String in BASES:
			channel(base + " " + of, base)
	channel("Blows", "World")
	for name: String in EXTRAS:
		channel(name, "Blows" if name.begins_with("Blows ") else "World")
	for base: String in ["World", "Rooftop"]:
		duck(AudioServer.get_bus_index(base + " enemies"), true)
		duck(AudioServer.get_bus_index(base + " around"), false)

static func duck(index: int, voices: bool) -> void:
	for key: String in ["Rooftop guns", "Blows"]:
		var effect := AudioEffectCompressor.new()
		effect.sidechain = key
		effect.gain = 0
		effect.threshold = -13
		effect.ratio = 2.4
		effect.attack_us = 310
		effect.release_ms = 95
		effect.mix = 0.58 if voices else 0.15
		AudioServer.add_bus_effect(index, effect)

# The crack follows the bolt by 250 ms. Hold the fight down through the
# crack, then bring the fight back under the roll. Never turn down Master.
static var roll: Tween
static var dip := 0.0
static var normal := {} # bus index to current slider level in dB

static func under_thunder(tree: SceneTree, near: float) -> void:
	var bus := AudioServer.get_bus_index("Thunder")
	if bus < 0 or AudioServer.get_bus_volume_db(bus) <= -80:
		return
	if roll and roll.is_valid():
		roll.kill()
	var depth := maxf(dip, 12.0 * near * db_to_linear(AudioServer.get_bus_volume_db(bus)))
	roll = tree.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	roll.tween_method(duck_fight, dip, depth, 0.035)
	roll.tween_method(duck_fight, depth, 0.0, 1.35).set_delay(0.37).set_trans(Tween.TRANS_SINE)

static func duck_fight(db: float) -> void:
	dip = db
	for index: int in normal:
		AudioServer.set_bus_volume_db(index, normal[index] - dip)

static func slider(name: String, db: float) -> void:
	var index := AudioServer.get_bus_index(name)
	if name not in ["Thunder", "Warnings", "Behind enemies"]:
		normal[index] = db
		db -= dip
	AudioServer.set_bus_volume_db(index, db)

static func sets(of: String, level: float) -> void:
	if AudioServer.get_bus_index("World") < 0:
		return
	if AudioServer.get_bus_index("World guns") < 0:
		setup()
	var db := linear_to_db(maxf(level * level, 0.00001))
	for base: String in BASES:
		slider(base + " " + of, db)
	for name: String in EXTRAS:
		if EXTRAS[name] == of:
			slider(name, db)
