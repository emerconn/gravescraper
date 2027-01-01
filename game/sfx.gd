extends RefCounted
# Every sound is made here. Most are rebuilt from the measured shapes of real recordings (shapes.gd, written by
# test/match_sounds.mjs). Sounds that nothing real sounds like are made from layers mixed together:
#   n: noise     [start, seconds, volume, low-pass Hz from, to, high-pass Hz, attack seconds, decay per second]
#   t: tone      [start, seconds, volume, Hz from, to, attack, decay]          a sine that slides, for thumps
#   m: metal     [start, seconds, volume, Hz, decay]                           a ring of clashing tones
#   v: voice     [start, seconds, volume, Hz from, to, breath 0-1, mouth from, to]   a throat; mouth 0 is closed, 1 is open
# "drive" is how hard the sound distorts, "rate" the quality (dull sounds need less), "loud" the final peak.

const Shapes := preload("res://game/shapes.gd")
const Foley := preload("res://game/foley.gd")
const DRIVE := {gun_pistol = 1.6, gun_sawed_off = 1.8, gun_smg = 1.5, gun_revolver = 1.8, gun_rifle = 1.6, gun_minigun = 1.5, boom = 4.0,
	impact = 2.5, head = 2.5, dig = 2.5, chest = 3.0, rip = 2.5, crack = 2.5, thud = 2.5,
	hit = 2.0, headshot = 2.1, gore = 1.5, slice = 3.0, chunk = 2.0, groan = 1.45, snarl = 1.8, kill = 1.6, scream = 1.5, roar = 2.1} # recorded bangs are nearly all peak; this brings up the rest
# Centre of the pressure wave, decay per second, and when the action slams home.
const REPORT := {
	gun_pistol = [1150, 58, 0.056], gun_smg = [1850, 95, 0.029], gun_rifle = [2600, 67, 0.043],
	gun_sawed_off = [780, 32, 0.0], gun_revolver = [1450, 43, 0.0], gun_minigun = [940, 86, 0.018]}
const LATCH := ["mag_out", "mag_in", "rack", "clack", "shell_in", "lock"]
# How many large pieces come free, and how long the smaller pieces keep falling.
const BREAKS := {head = [3, 0.29], chest = [5, 0.47], rip = [2, 0.19], slice = [1, 0.15], crack = [2, 0.08]}
const RANGE := {
	palm_dirt = 11.0, slip_dirt = 10.0,
	banner_slap = 7.0, tape_rustle = 6.0,
	gun_bone = 21.0, gun_shin = 19.0, gun_spit = 20.0, gun_teeth = 20.0, gun_humerus = 27.0,
	gun_flint = 24.0, gun_bladder = 19.0, gun_staff = 23.0, gristle_pull = 9.0, acid_flesh = 11.0,
	hoist_horn = 19.0, hoist_plate = 15.0, hoist_start = 16.0, hoist_motor = 17.0, hoist_load = 17.0,
	rack_rung = 13.0, brake_slip = 17.0, storey_air = 25.0, storey_hit = 25.0, hoist_window = 16.0,
	deck_cry = 25.0, deck_body = 13.0, iron_pass = 19.0, coat_hook = 18.0, buffer_spring = 14.0,
	cable_part = 16.0, cage_scrape = 15.0, cage_street = 24.0,
	sails_open = 18.0, sail_beat = 19.0, beat_dust = 8.0, sail_air = 9.0, sails_shut = 14.0,
	sail_joint = 8.0, sail_away = 16.0,
	gun_hoarse = 20.0, gun_glutton = 28.0, gun_ravenous = 34.0, snout_snap = 9.0, pocket_meat = 9.0,
	stomach_spray = 18.0,
	reel_glass = 14.0, box_fall = 12.0, drag_canvas = 13.0, valve_start = 16.0, hose_kick = 11.0,
	nozzle_roar = 12.0, wet_wall = 13.0, wet_hide = 13.0, wet_pane = 16.0, valve_shut = 12.0,
	brass_whip = 12.0, wet_arc = 18.0,
	glove_spasm = 8.0, throat_lock = 9.0, last_sinew = 9.0, wrist_drop = 9.0, wrist_roll = 9.0,
	wrist_earth = 9.0, glove_skip = 7.0, ankle_jerk = 10.0, wet_pocket = 9.0, glove_drum = 8.0,
	distant_foot = 20.0, city_foot = 20.0, tower_foot = 20.0, pane_shiver = 18.0, tower_knees = 21.0,
	tower_exhale = 24.0, horizon_howl = 24.0, skyline_wind = 24.0, skyline_hit = 21.0, giant_rim = 19.0,
	giant_drag = 17.0, stone_finger = 17.0, palm_warn = 24.0, palm_inhale = 21.0, stone_clap = 19.0,
	fist_mash = 15.0, fist_hide = 11.0, finger_rip = 16.0,
	ledge_steel = 12.0, saddle_hit = 12.0, balance_steel = 12.0, fin_catch = 12.0, hat_slap = 9.0,
	fin_cough = 13.0, steel_front = 14.0, glass_row = 15.0, rider_scream = 19.0, fin_pulp = 13.0,
	street_howl = 18.0, bulb_pop = 18.0,
	dead_grasp = 10.0, bone_grip = 9.0,
	lug_catch = 10.0, hand_bell = 16.0, pail_head = 13.0, foam_burst = 13.0, gas_whistle = 19.0,
	hold_bone = 8.0, tap_bone = 12.0, split_bone = 15.0, hold_china = 8.0, tap_china = 12.0,
	split_china = 15.0, hold_sheet = 8.0, tap_sheet = 12.0, split_sheet = 15.0, hold_bottle = 8.0,
	tap_bottle = 12.0, split_bottle = 15.0, hold_block = 8.0, tap_block = 12.0, split_block = 15.0,
	hold_timber = 8.0, tap_timber = 12.0, split_timber = 15.0, hold_rubber = 8.0, tap_rubber = 12.0,
	split_rubber = 15.0, hold_scalp = 8.0, tap_scalp = 12.0, split_scalp = 15.0,
	dead_palm = 15.0, dead_boo = 17.0, show_rise = 22.0, seat_wound = 17.0, row_shock = 21.0,
	row_feast = 16.0, show_clock = 22.0, show_light = 21.0, row_toss = 7.0, show_skid = 9.0,
	show_drop = 9.0, hop_clap = 8.0, cold_five = 8.0, tape_hum = 11.0, camera_arm = 9.0,
	straw_lands = 6.0, straw_spill = 8.0, pin_meat = 12.0, straw_fall = 9.0,
	teacher_word = 14.0, teacher_nod = 14.0, buried_laugh = 15.0, spade_earth = 10.0, lamp_match = 21.0,
	teacher_hat = 10.0,
	sled_ribs = 8.0, sled_cloth = 8.0, sled_spray = 8.0, sled_shins = 9.0, sled_wall = 10.0,
	last_word = 10.0, heard_words = 10.0,
	heel_wave = 11.0, boot_ball = 9.0, gas_swells = 11.0, gas_skin = 10.0,
	muscle_beat = 24.0, valve_beat = 24.0, wall_lung = 8.0, lip_flutter = 8.0, gum_smack = 9.0,
	gape_hurt = 9.0, gape_yawn = 10.0, gut_chews = 10.0, wall_pulp = 7.0, knit_wall = 6.0,
	muscle_step = 5.0, blood_jet = 12.0, last_spasm = 28.0, empty_lung = 28.0,
	lower_knock = 24.0, old_stair = 19.0, book_heel = 15.0, shut_stair = 18.0, sleeve_pull = 9.0,
	felt_hit = 8.0, coat_rim = 10.0, coat_slips = 10.0, coat_falls = 11.0, lamp_tick = 4.0,
	pin_tip = 13.0, hem_rip = 21.0, pin_hum = 18.0, spool_turn = 15.0, lockstitch = 10.0,
	stitch_taut = 13.0, dust_stride = 6.0, needle_flight = 15.0, needle_stone = 13.0, tape_out = 15.0,
	tape_whip = 14.0, sole_flex = 9.0, sole_clap = 14.0, glass_bell = 13.0, glass_seal = 7.0,
	glass_flaw = 7.0, bell_burst = 12.0, red_cord = 11.0, table_roof = 8.0,
	bedrock = 29.0, ice_line = 13.0, get_clear = 20.0, tower_rip = 30.0, break_row = 10.0,
	walk_apart = 17.0, close_in = 17.0, edge_grind = 16.0, chasm_air = 9.0, rift_heel = 9.0,
	other_side = 11.0, missed_side = 10.0, pipe_nails = 9.0, last_swing = 24.0, wedged = 25.0,
	red_bell = 16.0, track_sings = 15.0, rail_gate = 14.0, yard_horn = 59.0, heavy_train = 28.0,
	car_whispers = 15.0, axle_pair = 11.0, cowcatcher = 11.0, car_scrape = 9.0, train_coat = 10.0,
	wad_catch = 8.0, bet_hand = 7.0, cold_grip = 5.0, stake_down = 8.0, lost_hand = 12.0, mock_coins = 11.0,
	bet_lost = 14.0, stone_up = 10.0, wager_split = 12.0, bet_won = 13.0, bet_slabs = 11.0,
	throat_push = 7.0, held_heel = 6.0,
	cramp_drag = 6.0, last_knock = 6.0,
	rope_kick = 9.0,
	rush_knuckles = 9.0, ally_shot = 8.0,
	haul_roar = 15.0, haul_inhale = 9.0, ankle_crush = 7.0, haul_skid = 6.0, haul_corner = 6.0,
	haul_lift = 7.0, haul_release = 11.0, nose_fold = 5.0, well_strike = 6.0,
	steel_clean = 4.0, hull_breach = 18.0, fist_earth = 10.0, fist_recedes = 8.0,
	mirror_dark = 7.0, mirror_lit = 7.0, mirror_chip = 9.0, mirror_rod = 10.0, mirror_burst = 12.0,
	mirror_drive = 5.0,
	release_pin = 18.0, link_cascade = 16.0, link_pile = 9.0, loose_ping = 11.0, link_drag = 10.0,
	yard_drum = 18.0, swing_start = 20.0, hook_brake = 18.0, link_strike = 13.0,
	wheel_cry = 7.0, valve_stop = 11.0, oil_spit = 9.0, pipe_warn = 9.0, pipe_anger = 18.0,
	rig_warn = 23.0, well_burst = 27.0, drill_loose = 24.0, leg_shear = 18.0, beam_fold = 21.0,
	mast_down = 27.0, rig_road = 15.0,
	gun_hangman = 14.0, line_out = 9.0, barb_in = 8.0, hemp_bites = 9.0, hemp_holds = 8.0,
	hemp_parts = 7.0, hemp_torn = 10.0, knot_turn = 7.0, rope_palm = 6.0, knot_closes = 8.0,
	noose_gasp = 9.0, two_bodies = 12.0, fuse_spits = 10.0, charred_fibre = 10.0,
	split_run = 7.0, split_chip = 6.0, shaft_pass = 5.0, roof_settle = 7.0,
	linen_return = 7.0, vinyl_return = 7.0, strip_kick = 8.0, hemp_turn = 6.0,
	water_stone = 5.0, water_grate = 7.0, water_board = 6.0, runoff = 6.0, rain_returns = 13.0,
	clot_patter = 6.0, clot_drips = 6.0, loose_links = 6.0, wind_rag = 6.0, wind_tape = 6.0,
	air_draw = 8.0, lamp_stutter = 8.0, night_lungs = 9.0,
	blood_spout = 14.0, blood_downpour = 6.0, artery_wave = 3.7,
	saint_glass = 13.0, lamp_yanked = 10.0, lamp_bursts = 12.0, links_part = 12.0, links_heap = 10.0,
	fabric_sails = 8.0, fabric_lands = 7.0, linen_brush = 8.0, vinyl_brush = 9.0, hinge_strips = 10.0,
	hinge_twists = 9.0, hinge_snaps = 12.0, frame_bang = 11.0,
	brick_bite = 9.0, wood_bite = 9.0, blocks_drop = 11.0, wall_sinks = 16.0, crate_snaps = 12.0,
	floor_void = 17.0, hole_knuckles = 8.0, hole_pull = 8.0, hole_rake = 7.0, hole_spill = 9.0,
	wall_swarm = 14.0, swarm_comes = 27.0, swarm_hit = 12.0, swarm_break = 15.0,
	rope_latch = 18.0, rope_scrape = 20.0,
	transport = 32.0, blade_wash = 14.0, yard_pass = 23.0, line_uncoils = 17.0, line_heaps = 7.0,
	grave_miss = 5.0, line_wind = 6.0, brick_air = 6.0, pistol_arc = 10.0, soldier_cuff = 11.0,
	seat_heave = 6.0, neck_roar = 7.0, spur_crack = 5.0, fist_run = 5.0, ruck = 6.0,
	over_reach = 6.0, palm_close = 4.0, own_skull = 6.0, arm_flops = 6.0, rim_bellow = 10.0,
	rim_scream = 7.0, chest_rail = 8.0, meat_plough = 6.0, brute_skid = 9.0,
	plate_lower = 17.0, plate_seat = 15.0, weight_creak = 16.0, pin_bite = 19.0, pin_tears = 19.0,
	lock_falls = 14.0, lock_splits = 21.0, corner_sag = 12.0, plate_scream = 11.0, chain_pays = 11.0,
	last_pin = 12.0, plate_air = 10.0, crowd_pulp = 9.0, pit_dust = 10.0, pit_step = 6.0,
	sky_fault = 12.0, jet_burst = 12.0, spire_break = 15.0, core_bend = 14.0, bent_girder = 13.0,
	wall_air = 12.0, facade_rips = 12.0, block_crush = 9.0, dust_front = 11.0,
	stone_air = 8.0,
	office_slam = 18.0, tower_fault = 19.0, frame_bend = 21.0, facade_glass = 36.0, office_rush = 16.0,
	office_mass = 19.0, office_wave = 24.0, office_stamp = 15.0, office_hit = 12.0, pipe_tap = 12.0,
	pipe_jet = 5.0, pipe_flash = 15.0, office_fire = 12.0, office_lock = 17.0, office_drop = 19.0,
	tower_below = 21.0,
	worm_bore = 13.0, worm_maw = 12.0, tooth_crack = 10.0, worm_entry = 23.0, worm_dive = 16.0,
	worm_gulp = 11.0, worm_flank = 10.0, worm_plate = 10.0, worm_rears = 24.0, worm_split = 24.0,
	arm_wind = 18.0, palm_stone = 17.0, finger_drag = 16.0, wall_tug = 19.0,
	mast_load = 23.0, mast_coil = 25.0, mast_spit = 16.0, ground_charge = 12.0, mast_strike = 26.0,
	floor_arc = 12.0, short_out = 19.0, mast_ping = 17.0, mast_kink = 18.0, mast_lost = 18.0,
	zip_bite = 24.0,
	ankle_steel = 14.0, door_bolts = 18.0, empty_hull = 24.0,
	stock_smack = 9.0, links_crash = 12.0, flesh_drop = 4.5, flesh_burst = 6.0, mag_bounce = 4.0,
	floor_fire = 5.5, wood_flare = 5.0, torch_sparks = 4.0, wet_ash = 5.0, charred_wood = 6.0,
	rib_snap = 3.0, heart_spray = 3.0, open_pulse = 3.5, emptied_lung = 3.0, uncoil = 4.0,
	half_drop = 11.0, half_chest = 11.0,
	rain_body = 10.0,
	brass_sway = 12.0, helmet_out = 15.0, helmet_stone = 12.0, brass_pile = 12.0, belt_scorch = 15.0,
	round_pops = 6.0, case_bursts = 9.0, belt_crack = 10.0, belt_pass = 4.0, belt_strike = 10.0,
	warhead_motor = 33.0, shell_whistle = 13.0, motor_split = 21.0, street_column = 34.0, floor_column = 30.0,
	floor_kick = 12.0,
	shackle_drops = 14.0, bomb_returns = 15.0, casing_hiss = 8.0, fuse_flare = 17.0, convict_panic = 20.0,
	shell_roll = 13.0, shell_falls = 18.0, shell_knock = 13.0, shell_boot = 10.0, shell_push = 10.0, shell_lift = 16.0,
	dirty_blast = 25.0, shell_scraps = 22.0,
	draw_breath = 20.0, heap_swipe = 16.0, teeth_clash = 15.0, heap_rakes = 14.0, stone_teeth = 14.0, sewn_grip = 12.0,
	ear_bite = 10.0, skull_butt = 11.0, sewn_loose = 11.0, heap_spring = 19.0, heap_flung = 21.0, heap_slam = 26.0,
	heap_listens = 24.0, thread_break = 16.0, heap_folds = 20.0, sewn_arm = 14.0, sewn_head = 16.0, last_throat = 19.0,
	heap_fury = 23.0, heap_unwinds = 25.0, back_unzips = 16.0, last_chest = 23.0,
	sole_roll = 23.0, palm_roll = 23.0, heap_chorus = 22.0, heap_groan = 22.0, heap_air = 19.0, heap_warn = 26.0,
	heap_coil = 26.0, heap_rush = 30.0, heap_winded = 18.0, heap_leaks = 18.0, heap_wall = 28.0, heap_pile = 26.0,
	heap_trample = 24.0,
	nerve_jolt = 6.0, limb_pull = 6.0, fingernails = 6.0, stub_flip = 5.0, shin_slip = 5.0, shin_flop = 6.0,
	floor_teeth = 7.0, rib_drag = 6.0, limb_door = 7.0, dives_in = 8.0, heel_pulp = 6.0, heel_flick = 6.0,
	buried_crush = 7.0, soil_caves = 10.0, gift_arm = 7.0, gift_taken = 6.0,
	tower_chest = 15.0, tower_leaves = 11.0, tower_laugh = 12.0, tower_air = 10.0, strings_in = 9.0, strings_out = 9.0,
	false_heel = 8.0, false_toe = 8.0, hollow_knock = 9.0, ceiling_walk = 11.0, trap_set = 12.0,
	arm_flop = 6.0, jaw_club = 6.0, club_peel = 5.0, club_stone = 6.0, club_bone = 6.0, club_split = 7.0,
	tip_cry = 8.0,
	wall_load = 10.0, still_alive = 9.0, wall_fingers = 9.0, sill_dust = 11.0, wall_chain = 12.0, street_end = 9.0,
	wall_cry = 10.0, glass_elbow = 6.0, face_over = 7.0, crow_stone = 9.0,
	sole_blast = 8.0, slab_knee = 10.0, brace_fist = 6.0, back_sack = 10.0, crown_stop = 6.0, back_stone = 9.0,
	heel_row = 7.0, heel_burst = 9.0, blade_flight = 10.0, blade_tick = 5.0, rib_stop = 10.0, heavy_knee = 9.0,
	lift_field = 7.0, air_hook = 8.0, air_kick = 5.0, cord_snap = 9.0, cord_slack = 6.0, air_bolt = 7.0,
	flung_cry = 12.0,
	lid_body = 15.0, lid_skull = 16.0,
	post_grip = 4.0, post_slip = 4.0, post_lost = 5.0, sliding_dead = 8.0, shoulder_post = 6.0, ankle_jolt = 4.0,
	boot_pull = 4.0, boot_clear = 5.0, slide_bump = 5.0,
	shackle_burst = 16.0,
	claw_feed = 14.0, claw_yawn = 13.0, claw_plunge = 10.0, claw_crash = 10.0, claw_shut = 7.0, claw_load = 8.0,
	claw_reel = 9.0, claw_spall = 10.0,
	chest_palm = 5.0, glove_skid = 5.0,
	gun_down = 5.0, peg_back = 4.0,
	mill_steel = 7.0, cut_through = 7.0,
	blade_casing = 6.0, blade_chain = 6.0, links_taut = 5.0,
	under_tiles = 9.0, breathing_grave = 6.0, hole_wakes = 10.0, hole_swallows = 9.0, burrow_in = 14.0,
	came_along = 16.0, grave_buckles = 17.0, grave_splits = 17.0, heap_wakes = 18.0, neck_stumps = 15.0,
	stone_step = 10.0, seal = 15.0,
	convict_chain = 5.0, bomb_catch = 4.0, fuse_burn = 5.0, convict_roar = 8.0, bomb_lift = 6.0, bomb_knee = 7.0,
	bomb_shell = 6.0,
	cage_dark = 18.0, cage_spark = 17.0,
	prize_pulse = 11.0, prize_tear = 22.0, prize_spin = 18.0, prize_roof = 19.0, trade_in = 6.0, swallowed_load = 14.0,
	body_wall = 14.0,
	axe_timber = 12.0, axe_stone = 14.0, haft_floor = 8.0, axe_planted = 11.0,
	slab_heel = 24.0, slab_dust = 17.0, lip_grab = 14.0, over_lip = 16.0, mouth_water = 13.0, pull_back = 13.0,
	reach_rip = 15.0, arm_on_steps = 14.0, upstairs_cry = 22.0,
	winch = 14.0, groan_steel = 25.0, winch_horn = 22.0, drum_slips = 16.0, brake_seats = 13.0, link_tight = 13.0,
	staff_light = 4.0, friend_voice = 6.0, staff_floor = 7.0, staff_burst = 6.0, staff_dark = 6.0, friend_blows = 6.0,
	friend_hurt = 6.0, friend_unravel = 7.0,
	grate_claws = 5.0, wings_fold = 6.0, crow_peers = 6.0,
	brute_flat = 11.0,
	hull_grind = 7.0, hull_stop = 9.0, hull_body = 7.0, hull_glance = 6.0, hull_bowl = 6.0, brute_cut = 8.0,
	brute_empty = 7.0, steel_bump = 12.0, hull_slide = 10.0,
	claw_bite = 6.0, cage_gives = 7.0, vise_gasp = 6.0, vise_cry = 6.0, vise_choke = 6.0, vise_wet = 6.0,
	vise_burst = 5.0, vise_spray = 4.0, vise_fury = 7.0, vise_pain = 7.0, vise_panic = 7.0, vise_tear = 6.0,
	pane_hand = 4.0, pane_bite = 4.0, pane_bug = 4.0, pane_lump = 4.0, pane_split = 4.0,
	cord_hum = 6.0, arc_jump = 6.0, locked_jaw = 6.0, cord_fault = 10.0, cord_burn = 7.0, arc_pod = 5.0, arc_eye = 5.0,
	arc_wound = 6.0, body_fuse = 7.0, statue_strain = 5.0, arc_grit = 4.0, locked_knee = 7.0, arc_shove = 5.0,
	stiff_knees = 5.0, board_fall = 6.0,
	fist_stop = 6.0, fist_go = 7.0, stone_knock = 6.0, bare_bone = 6.0, fist_floor = 14.0,
	throat_closes = 5.0, throat_bursts = 6.0,
	loose_hand = 6.0, stone_socket = 7.0,
	acid_past = 4.0, leech_past = 5.0,
	ear_claws = 4.0, coat_over = 6.0, diving_cry = 6.0, fast_feet = 6.0, cheek_slide = 7.0, skull_wall = 8.0,
	wrong_chest = 7.0, brute_through = 9.0, side_brush = 5.0, crowd_gasp = 6.0, face_trap = 7.0, blind_bite = 7.0,
	acid_face = 7.0, elbow_past = 5.0, meat_wall = 5.0, chest_check = 6.0, run_flat = 6.0,
	car_horn = 9.0, car_yelp = 9.0, ledge_gust = 5.0, up_on_wall = 7.0, rim_heels = 6.0, belly_rim = 7.0, rim_pebbles = 6.0,
	last_heel = 6.0, horror_back = 8.0, seam_catch = 5.0, mouth_at_wrist = 6.0, rim_leap = 6.0, shoulders_down = 5.0,
	long_drop = 23.0, street_glass = 9.0, street_body = 8.0, car_caves = 9.0, pole_folds = 8.0, stall_roof = 9.0,
	rim_knuckles = 6.0, sole_up = 5.0, raised_boot = 5.0, boot_arc = 5.0, crush_glove = 5.0, sole_stone = 5.0,
	rim_stagger = 6.0, snatch_ankle = 5.0, rim_tailbone = 5.0, past_ear = 3.1, acid_swells = 5.0, rim_acid = 5.0,
	brute_reach = 7.0, brute_grip = 6.0, fist_high = 6.0, fist_arc = 6.0, rim_quake = 7.0, brute_over = 3.0,
	leg_latch = 4.0, leg_climb = 4.0, leg_bite = 4.0, boot_face = 5.0, steel_shin = 4.0, leech_cast = 3.0,
	vault_boots = 6.0, vault_land = 9.0,
	feet_out = 8.0, rim_slap = 7.0,
	roof_bolt = 19.0, lamp_shards = 12.0, rod_spit = 9.0, lamp_return = 7.0, sky_tear = 13.0, tower_trip = 15.0,
	cannon_brass = 8.0, belt_brass = 5.0, drone_brass = 5.0,
	strangled = 5.0,
	blood_floor = 4.0,
	front_tear = 15.0, last_chase = 10.0,
	crate_slide = 7.0, pipe_roll = 7.0, slab_warn = 9.0, slab_slam = 8.0, body_fall = 4.0, trouser_skid = 4.0,
	boot_brake = 4.0, through_stone = 6.0, slab_crush = 5.0, crate_loose = 8.0, crate_burst = 7.0, crate_blow = 4.0,
	wall_peel = 9.0, wall_flat = 9.0, pipe_rack = 10.0, pipe_stop = 6.0,
	crown_break = 14.0, floor_rips = 7.0, floor_folds = 5.0, above_gives = 8.0,
	cradle_drop = 7.0, cradle_lift = 6.0, grave_mouth = 9.0,
	hoist_bell = 25.0, lock_frame = 22.0, wake_bronze = 32.0, toll_reply = 26.0, death_knell = 36.0,
	answer_dead = 22.0, yield_iron = 26.0, sink_bronze = 28.0,
	gallows_bell = 25.0, fire_bell = 24.0, ship_bell = 24.0, bell_hammer = 14.0, drop_clapper = 11.0,
	stop_bell = 20.0, spent_bell = 16.0, bell_scuff = 12.0,
	tide_in = 16.0, many_elbows = 11.0, many_boots = 17.0, false_sigh = 4.0, wrong_side = 14.0, power_cut = 10.0,
	light_eaten = 11.0, light_finds = 8.0, rush_front = 15.0, many_throats = 20.0, rush_brute = 16.0,
	rush_heel = 18.0, rush_palm = 9.0, glass_hands = 10.0, rush_hinge = 8.0, rush_grave = 8.0, rush_entry = 9.0,
	swallows_all = 16.0, last_cry = 18.0, last_burst = 12.0,
	neck_lock = 5.0, nose_teeth = 5.0, behind_fist = 6.0, shield_hit = 6.0, shield_through = 5.0, host_ribs = 7.0,
	hatch_tick = 8.0, ride_back = 5.0, ride_up = 6.0, rider_cry = 6.0, shield_spit = 6.0, acid_squeeze = 5.0,
	shield_slump = 6.0, door_fist = 6.0, yanked_away = 7.0, rack_teeth = 6.0, rake_deck = 6.0, gun_hook = 8.0,
	rim_creak = 5.0, haul_out = 6.0, haul_wet = 6.0, hot_links = 8.0, head_in_hand = 6.0, slick_escape = 6.0,
	gun_spin = 7.0, gun_lands = 8.0, gun_blunt = 7.0, gum_tear = 6.0, box_escape = 9.0,
	box_wake = 5.0, sifting = 4.0, box_holds = 6.0, rag_fold = 4.0, loose_rounds = 5.0, steel_find = 6.0,
	steel_shift = 5.0, steel_glow = 4.0, hair_tight = 4.0, wet_palm = 4.0, hand_breath = 4.0, false_light = 5.0,
	shut_empty = 7.0, box_nip = 5.0, box_maul = 9.0, chew_bone = 6.0, tooth_steel = 8.0, gun_gulp = 8.0,
	box_pain = 9.0, box_burst = 12.0,
	stone_coil = 10.0, wire_bend = 10.0, glass_fist = 12.0, bulb_back = 8.0, door_fingers = 12.0, sealed_in = 11.0,
	slam_door = 13.0, push_back = 7.0, ram_door = 8.0, stone_nails = 10.0, gravel_rain = 8.0, hair_rise = 11.0,
	streamer = 11.0, ground_strike = 17.0, steam_line = 10.0, blowoff = 10.0, scaled_pipe = 7.0, black_glass = 12.0,
	ledge_grip = 17.0, spalling = 12.0, tower_swing = 15.0, flat_palm = 18.0, slab_return = 17.0,
	finger_grooves = 10.0, hand_chips = 11.0, stone_scream = 11.0, fault_split = 10.0, fault_run = 8.0,
	heaves = 11.0, grab_ankle = 10.0, ankle_vise = 6.0, ankle_crack = 6.0,
	spent_motor = 5.0,
	rust_start = 8.0, afterfire = 11.0, starved = 9.0, fuel_cut = 10.0,
	tube = 5.0, bluebottle = 1.0,
	starter_tick = 8.0, tube_out = 7.0, flashover = 11.0, arc_fall = 9.0, filament = 9.0, cold_drip = 6.0,
	cloth_shift = 5.0, settling = 12.0, falling_dead = 10.0,
	eyes_open = 15.0, floor_claw = 7.0, dead_air = 8.0, blood_trail = 10.0, lid_taps = 14.0, lid_blow = 12.0,
	nail_slip = 11.0, nailstorm = 14.0, unboxed = 11.0,
	mill_arm = 9.0, unravel = 11.0,
	deck = 4.5, bridge_step = 6.2, underfoot = 6.5, drill_pipe = 6.7, gas_jet = 24.0, stay = 11.0,
	mate_down = 19.0, mate_up = 8.0,
	refrain = 10.0, wake_dead = 10.0,
	buried_fist = 14.0, stone_lid = 14.0, emerge = 10.0, unchained = 16.0, heart_stops = 13.0, last_roar = 14.0,
	limbs_rain = 10.0, choir_sheds = 12.0, windup_teeth = 8.0, birth_pain = 6.0,
	steel_leap = 14.0, street_quake = 15.0, from_below = 12.0, disappear = 12.0, claw_stone = 10.0,
	bull_snort = 13.0, whip_rage = 9.0, rip_down = 7.0, butcher_end = 14.0, brood_turn = 5.0, knee_break = 6.0,
	crawls = 5.0, retch = 8.0, belly_hand = 8.0, choke_back = 6.0, dig_out = 7.0, acid_meat = 6.0, wrath = 9.0,
	procession = 10.0, dirge = 10.0, unearth = 9.0, restart_lung = 8.0, pounce = 6.0, spasm = 6.0, twins = 6.0,
	hex = 6.0, curse_bite = 6.0, heavy_swing = 8.0, shoulder_charge = 10.0, belch = 6.0, grit = 6.0,
	forewarning = 5.0, backdraft = 7.0, aftershock = 7.0, slab = 7.0, duct = 7.0, rebar = 7.0,
	drop_suit = 10.0, iron_land = 14.0, hydraulic = 7.0, online = 8.0, jets = 9.0, booster = 8.0, iron_wall = 9.0,
	foot_piston = 8.0, gatling = 10.0, ejector = 10.0, core_burst = 14.0, plate_rain = 11.0,
	hammer_blow = 5.0, hammer_drive = 6.5, hammer_crush = 8.0,
	vortex = 8.0, inferno = 7.0,
	judgement = 10.0, sentence = 15.0, pillar_down = 15.0, extinct = 9.0, plant_pit = 9.0, let_out = 9.0,
	uncork = 9.0, pulled_under = 8.0, swallow_pit = 8.0, snap_shut = 10.0, pit_burst = 13.0,
	coffin_open = 5.0, coffin_shut = 5.0, forge_open = 6.0, vise = 6.0, die_stamp = 8.0,
	quench = 6.0,
	coffin_bell = 13.0, damned = 11.0, lightning = 26.0, discharge = 9.0, catch_fire = 6.0, crackle = 5.0,
	dragon_breath = 8.0, cable_snap = 7.0, granite = 8.0, blade_turn = 6.0,
	idle_motor = 2.5, sputter = 6.0, diesel = 8.0, batter = 7.0, giving = 8.0, doorburst = 9.0,
	intruder = 7.0, ceiling = 7.0, pane = 6.0, twitch = 5.0, bore = 5.0,
	knocking = 6.0, lonely = 7.0, iron_wind = 7.0, rainpipe = 5.0, answer = 6.0, settle = 7.0,
	exhaust = 12.0, concussion = 17.0, belly_slap = 6.0,
	quad = 4.0, rotor = 26.0, prop = 13.0, siren = 87.0, dive_air = 61.0, burst_fire = 6.0, shorted = 7.0, battery = 6.0,
	lock_on = 30.0, detonate = 20.0, shrapnel = 13.0, cannon = 28.0, barrage = 8.0, launch = 23.0, rocket = 11.0,
	tailspin = 26.0,
	below = 23.0, handhold = 16.0, abyss = 19.0, shade = 14.0, squash = 14.0, sweep_hand = 9.0, finger = 9.0,
	slips = 15.0, falls = 18.0, street = 17.0, jaw = 9.0, choir = 19.0, wail = 17.0, silenced = 17.0, inhale = 16.0,
	gale = 13.0, wheel_cut = 9.0, scorch = 8.0, mill = 10.0, ribs = 9.0, coil = 9.0, eye = 16.0, pluck_wing = 8.0,
	ding = 8.0, bell = 14.0, broken_bell = 14.0, toll = 16.0, snort = 11.0, furrow = 9.0, headstone = 10.0, arc = 6.0,
	uproot = 7.0, quarry = 7.0, fault = 10.0, entomb = 12.0, open_chest = 11.0, heart_hit = 8.0, haul = 11.0,
	fury = 16.0, hook_cast = 8.0, whirl = 8.0, hook_in = 7.0, four_arms = 8.0, gut = 8.0, missile = 7.0,
	caw = 7.5, dive = 7.0, scrape = 9.0, plummet = 9.0, stonefall = 8.0, raw = 6.0, stone_wing = 6.0,
	inflate = 6.0, bladder = 8.0, downpour = 6.0, bubble = 6.0,
	pin = 7.0, kicking = 6.0, snag = 5.0,
	plough = 5.0, crater = 8.0, down = 10.0, help_up = 6.0,
	tread = 7.0, fists = 8.0,
	meat = 8.0, masonry = 8.0, airburst = 10.0, scream = 6.2, groan = 4.5, bellow = 10.0, roar = 12.0, head = 6.0, chest = 6.5, rip = 5.0, kill = 5.0, kneel = 7.0, knuckle = 7.5, shoulder = 6.0, topple = 8.0, teeter = 9.0, splinter = 9.0, wreck = 9.0,
	ignite = 6.5, burning = 9.5, embers = 5.0, wall_crash = 7.0,
	pressure = 6.0, awaken = 11.0, crow_warn = 8.0, hiss = 6.0, steam = 4.0, flame = 7.0,
	gurgle = 8.0, spit = 8.0, lob = 8.0, acid = 5.0,
	spiral = 7.0, join_bone = 7.0, stitch = 7.0, skull = 7.0, reborn = 8.0,
	chant = 10.0, invoke = 10.0, beam = 9.0, sever_rite = 9.0,
	stomp = 6.0, pound = 7.0, slam = 8.0, blast = 9.0, impact = 6.0, grasp = 7.0, hoist = 9.0, hurl = 9.0, collision = 6.0}
const LEVELS := {
	palm_dirt = 1.0, slip_dirt = -1.0,
	cord_whips = -11.0, cord_grass = -10.0,
	banner_slap = -4.0, tape_rustle = -5.0,
	gun_bone = 8.0, gun_shin = 8.0, gun_spit = 8.0, gun_teeth = 8.0, gun_humerus = 10.0,
	gun_flint = 9.0, gun_bladder = 8.0, gun_staff = 8.0, gristle_pull = 2.0, socket_grind = 0.0,
	socket_seat = 1.0, ribs_open = 1.0, teeth_pour = 1.0, teeth_seat = 1.0, ribs_shut = 2.0,
	tooth_grows = -8.0, acid_flesh = -6.0, knuckle_cup = 2.0, dice_stone = 1.0, joints_roll = 2.0,
	hoist_horn = 2.0, hoist_plate = 3.0, hoist_start = 3.0, hoist_motor = -3.0, hoist_load = -1.0,
	rack_rung = -4.0, brake_slip = 2.0, storey_air = 3.0, storey_hit = 7.0, hoist_window = 2.0,
	deck_cry = 4.0, deck_body = 2.0, iron_pass = 4.0, coat_hook = 3.0, hoist_stop = 4.0,
	buffer_spring = 1.0, cable_part = 3.0, cage_scrape = 2.0, cage_street = 1.0,
	sail_lift = 1.0, sail_ribs = 3.0, sail_gasp = 0.0, sails_open = 2.0, sail_beat = 3.0,
	beat_dust = -4.0, sail_air = -9.0, torn_flap = -3.0, sail_hole = 2.0, sails_shut = 2.0,
	sail_joint = 3.0, sail_away = 1.0,
	gun_hoarse = 6.0, gun_glutton = 8.0, gun_ravenous = 10.0, belly_grumble = 0.0, belly_growl = 0.0,
	belly_whine = 0.0, iron_teeth = 1.0, bite_snarl = 3.0, hand_chew = 3.0, brass_chew = -2.0,
	full_burp = 0.0, meat_gulp = -2.0, snout_snap = -1.0, pocket_meat = -1.0, pocket_bite = 0.0,
	floor_tear = 1.0, stomach_spray = 5.0,
	reel_glass = 1.0, box_fall = 3.0, drag_canvas = -4.0, reel_grip = -2.0, valve_start = 1.0,
	hose_kick = 1.0, nozzle_roar = -5.0, wet_wall = -2.0, wet_hide = 0.0, wet_pane = 2.0,
	valve_shut = 1.0, brass_whip = 0.0, canvas_end = 1.0, wet_arc = 3.0,
	vein_pull = 0.0, glove_spasm = 3.0, slip_grip = -1.0, throat_lock = 1.0, glove_smack = 2.0,
	saw_draw = -1.0, saw_cloth = 0.0, saw_flesh = 0.0, saw_bone = 0.0, last_sinew = 3.0,
	sawn_gasp = 0.0, wrist_drop = 0.0, wrist_roll = -3.0, wrist_earth = -1.0, glove_skip = -7.0,
	ankle_jerk = 0.0, wet_pocket = -3.0, rounds_home = 0.0, glove_drum = -6.0,
	distant_foot = -12.0, city_foot = 0.0, tower_foot = 4.0, pane_shiver = 0.0, tower_knees = 0.0,
	tower_exhale = 3.0, horizon_howl = 2.0, skyline_wind = 1.0, skyline_hit = 6.0, giant_rim = 4.0,
	giant_drag = -3.0, stone_finger = 1.0, palm_warn = 5.0, palm_inhale = 2.0, stone_clap = 5.0,
	fist_mash = 2.0, fist_bone = 2.0, fist_hide = 1.0, finger_rip = 4.0,
	chain_boot = 0.0, ledge_steel = 3.0, saddle_hit = 3.0, balance_steel = 1.0, fin_catch = 1.0,
	seat_drop = 2.0, ride_cry = 3.0, coat_fins = -5.0, hat_slap = 2.0, fin_cough = 1.0,
	spur_cry = 1.0, steel_front = 2.0, glass_row = 1.0, rider_scream = 3.0, fin_pulp = 4.0,
	street_howl = 3.0, bulb_pop = 1.0, warhead_stop = 6.0,
	soul_swap = 1.0, skull_air = -12.0, skull_quiet = -3.0, dead_grasp = 2.0, buried_bell = 0.0,
	bone_grip = 1.0, first_air = 2.0,
	lug_grip = -6.0, lug_cast = 0.0, lug_strain = -3.0, lug_catch = 2.0, hand_bell = -1.0,
	pail_head = 3.0, foam_burst = 1.0, gas_whistle = 1.0, hold_bone = -4.0, tap_bone = 0.0,
	split_bone = 1.0, hold_china = -4.0, tap_china = 0.0, split_china = 1.0, hold_sheet = -4.0,
	tap_sheet = 0.0, split_sheet = 1.0, hold_bottle = -4.0, tap_bottle = 0.0, split_bottle = 1.0,
	hold_block = -4.0, tap_block = 0.0, split_block = 1.0, hold_timber = -4.0, tap_timber = 0.0,
	split_timber = 1.0, hold_rubber = -4.0, tap_rubber = 0.0, split_rubber = 1.0, hold_scalp = -4.0,
	tap_scalp = 0.0, split_scalp = 1.0,
	dead_palm = 1.0, dead_boo = 0.0, show_rise = 5.0, show_push = 4.0, seat_wound = 4.0,
	row_shock = 4.0, row_feast = 5.0, show_clock = 2.0, show_light = 4.0, row_toss = 2.0,
	show_skid = 3.0, show_drop = 2.0, hop_clap = 0.0, cold_five = 3.0, tape_hum = -10.0,
	camera_arm = -2.0,
	straw_cry = -3.0,
	straw_grip = 0.0, straw_skin = 1.0, straw_death = -1.0, straw_jerk = 0.0, straw_husk = -2.0,
	straw_lands = -1.0, straw_spill = 2.0, straw_teeth = 3.0, straw_pin = 2.0, pin_meat = 3.0,
	doll_rattle = 0.0, straw_knock = 3.0, straw_fall = 4.0,
	teacher_word = 3.0, teacher_nod = 3.0, buried_laugh = 4.0, spade_earth = 0.0, lamp_match = 4.0,
	teacher_hat = 0.0, paper_done = 3.0,
	sled_ribs = 4.0, sled_cloth = 0.0, sled_spray = 0.0, sled_shins = 3.0, sled_wall = 5.0,
	sled_leap = 1.0, sled_brake = 2.0,
	last_word = -3.0, heard_words = 2.0,
	damp_boot = -8.0, root_lift = -8.0, root_set = -7.0, nail_tin = -10.0, bough_cost = -10.0,
	nail_drive = -7.0, nail_home = -6.0, wick_yew = -10.0, taut_yew = -9.0, axe_yew = -6.0,
	bare_yew = -7.0, heel_wave = 6.0, held_air = -2.0, still_blast = 8.0, rounds_in = 0.0,
	boot_ball = 4.0, gas_swells = 4.0, gas_skin = 4.0,
	muscle_beat = 1.0, valve_beat = -1.0, wall_lung = -8.0, lip_flutter = 3.0, gum_smack = 4.0,
	gape_hurt = 3.0, gape_yawn = 1.0, gut_chews = 4.0, wall_pulp = 1.0, knit_wall = -2.0,
	muscle_step = 0.0, blood_jet = 1.0, organ_cry = 5.0, last_spasm = 6.0, empty_lung = 4.0,
	lower_knock = 4.0, old_stair = 2.0, book_heel = 3.0, shut_stair = 5.0, sleeve_pull = 4.0,
	entered_debt = 3.0, felt_hit = 1.0, coat_rim = 3.0, coat_slips = 1.0, coat_falls = 3.0,
	lamp_tick = -9.0,
	pin_tip = 4.0, hem_rip = 6.0, pin_hum = 4.0, spool_turn = 2.0, lockstitch = 0.0,
	stitch_taut = 4.0, shrink = 4.0, regrow = 4.0, dust_stride = 3.0, needle_flight = 3.0,
	needle_stone = 5.0, tape_out = 2.0, tape_whip = 4.0, sole_flex = 3.0, sole_clap = 7.0,
	glass_bell = 2.0, glass_seal = 2.0, glass_flaw = 1.0, bell_burst = 5.0, red_cord = 5.0,
	floor_cannon = 11.0, table_roof = 4.0,
	bedrock = 8.0, ice_line = 1.0, get_clear = 4.0, tower_rip = 8.0, break_row = 1.0,
	walk_apart = 1.0, close_in = 1.0, edge_grind = 4.0, chasm_air = -3.0, rift_push = 3.0,
	rift_heel = 4.0, other_side = 2.0, missed_side = 3.0, pipe_nails = 0.0, last_swing = 4.0,
	wedged = 8.0,
	red_bell = 0.0, track_sings = 3.0, rail_gate = 3.0, yard_horn = 4.0, heavy_train = 2.0,
	car_whispers = 4.0, axle_pair = -0.5, cowcatcher = 5.0, car_scrape = 4.0, train_blow = 9.0,
	train_coat = 4.0,
	bet_hand = 2.0, cold_grip = 0.0, stake_down = 4.0, bet_risk = -8.0, lost_hand = 4.0,
	mock_coins = 1.0, bet_lost = 7.0, stone_up = 3.0, wager_split = 3.0, bet_won = 6.0,
	bet_slabs = 5.0, wad_catch = 0.0,
	throat_push = 2.0, held_heel = -3.0,
	cramp_drag = -4.0, last_knock = -3.0,
	rope_kick = -4.0,
	host_gone = 0.0, coat_release = 7.0,
	print_pin = -8.0, instant_camera = -7.0, turn_page = -9.0, line_flick = -17.0, ink_key = -5.0,
	money_dust = -8.0,
	wood_glove = -2.0, back_wood = 0.0, rail_palm = 0.0, crate_palm = 0.0, sill_palm = 1.0,
	tin_fold = 1.0, tin_flat = 3.0, rush_knuckles = 2.0, ally_shot = 4.0,
	haul_roar = 5.0, haul_inhale = 4.0, ankle_crush = 6.0, haul_skid = 4.0, haul_corner = 5.0,
	haul_lift = 4.0, haul_whirl = 3.0, haul_release = 5.0, haul_buried = 8.0, nose_fold = 4.0,
	well_fall = 3.0, well_strike = 5.0,
	oil_wipe = -1.0, steel_wipe = -3.0, steel_clean = -5.0, hull_breach = 8.0, fist_earth = 3.0,
	fist_recedes = 1.0,
	mirror_dark = 0.0, mirror_lit = 0.0, mirror_chip = 3.0, mirror_rod = 4.0, mirror_burst = 6.0,
	mirror_drive = -6.0,
	release_pin = 5.0, link_cascade = 2.0, link_pile = 1.0, loose_ping = 4.0, link_drag = 1.0,
	yard_drum = -2.0, swing_start = 4.0, hook_brake = 5.0, link_strike = 4.0,
	wheel_cry = -2.0, valve_stop = 6.0, oil_spit = 1.0, pipe_warn = 1.0, pipe_anger = 1.0,
	rig_warn = 4.0, well_burst = 8.0, drill_loose = 6.0, leg_shear = 5.0, beam_fold = 7.0,
	mast_down = 2.0, rig_road = 6.0,
	gun_hangman = 8.0, line_out = 1.0, barb_in = 3.0, hemp_bites = 2.0, hemp_holds = 2.0,
	hemp_parts = 0.0, hemp_torn = 4.0, knot_turn = 0.0, rope_palm = 1.0, knot_closes = 3.0,
	noose_gasp = 4.0, two_bodies = 7.0, fuse_spits = -4.0, charred_fibre = 3.0,
	split_run = 4.0, split_chip = -1.0, gap_air = 3.0, floor_burst = 8.0, shaft_roar = -10.0,
	shaft_pass = -2.0, roof_rise = 1.0, roof_burst = 9.0, roof_settle = -2.0, slab_jolt = 8.0,
	linen_return = 2.0, vinyl_return = 3.0, strip_kick = 4.0, hemp_turn = 0.0,
	water_stone = -8.0, water_grate = -3.0, water_board = -7.0, water_receiver = -10.0, runoff = -4.0,
	rain_returns = 1.0,
	clot_patter = -3.0, clot_drips = -6.0, loose_links = -3.0, wind_rag = -4.0, wind_tape = -4.0,
	air_draw = 3.0, lamp_stutter = -2.0, window_hum = -21.0, night_lungs = -1.0,
	blood_spout = 2.0, blood_downpour = -8.0, blood_skin = -10.0, artery_wave = -12.0,
	saint_glass = 5.0, lamp_yanked = 2.0, lamp_bursts = 4.0, links_part = 2.0, links_heap = 4.0,
	fabric_sails = -4.0, fabric_lands = -4.0, linen_brush = -2.0, vinyl_brush = -1.0, hinge_strips = 4.0,
	hinge_twists = 1.0, hinge_snaps = 4.0, frame_bang = 4.0,
	brick_bite = 0.0, wood_bite = 0.0, blocks_drop = 1.0, wall_sinks = 6.0, crate_snaps = 3.0,
	floor_void = 6.0, hole_knuckles = 2.0, hole_pull = 1.0, hole_rake = 1.0, hole_spill = 1.0,
	wall_swarm = -1.0, wall_claws = -1.0, wall_howls = -1.0, swarm_comes = 6.0, swarm_hit = 4.0,
	swarm_break = 6.0,
	cord_bell = -12.0, stone_rises = -10.0, stone_seats = -11.0, sod_heaves = -16.0, soil_scatters = -19.0,
	plot_sinks = -10.0, grave_stir = -17.0, spade_bites = -11.0, spade_flings = -12.0, soil_overhead = -8.0,
	earth_claw = -14.0, surface_gasp = -9.0, bone_sails = -10.0, skull_sails = -10.0, clod_sails = -11.0,
	bone_turf = -11.0, skull_turf = -10.0, clod_pats = -13.0, cap_flips = -13.0, cap_back = -13.0,
	bonk_brow = -13.0, bonk_ribs = -13.0, crow_tumbles = -12.0, crow_flees = -13.0, sign_sways = -13.0,
	sign_digit = -8.0, grave_choir = -7.0, waker_growl = -14.0, waker_bark = -14.0, waker_howl = -15.0,
	rope_latch = 3.0, rope_scrape = 4.0, bone_chips = -12.0, skull_chips = -12.0,
	transport = -1.8, blade_wash = 2.0, yard_pass = 5.0, line_uncoils = 2.0, line_heaps = 4.0,
	line_grip = 4.0, rope_taut = 6.0, earth_out = 3.0, grave_miss = 4.0, line_wind = -3.0,
	brick_air = 3.0, line_free = 3.0, pistol_arc = 3.0, pistol_palm = 3.0, pistol_turn = -1.3,
	first_slide = 1.5, soldier_cuff = 1.9, sign_twine = -19.0, sign_iron = -16.0,
	ear_hold = 1.0, seat_heave = 1.0, neck_roar = 2.0, spur_crack = 4.5, ear_strand = -0.6,
	ear_loose = 3.0, fist_run = -0.5, boot_ribs = 1.5, ruck = 2.0, over_reach = 3.0,
	palm_close = 5.0, own_skull = 4.2, arm_flops = 2.0, ear_duck = 0.0, neck_jump = 3.0,
	rim_bellow = 4.0, rim_scream = 2.0, chest_rail = 4.0, meat_plough = 3.3, brute_skid = 3.8,
	plate_lower = 1.5, plate_seat = 3.8, weight_creak = 0.0, pin_bite = 5.0, pin_tears = 3.0,
	lock_falls = 4.5, lock_splits = 7.0, corner_sag = 3.5, plate_scream = 4.7, chain_pays = 4.0,
	last_pin = 5.0, plate_air = 4.0, plate_blow = 7.0, crowd_pulp = 5.7, pit_dust = 1.0,
	hole_ring = -1.8, pit_step = 1.0,
	sky_fault = 6.0, jet_burst = 3.6, spire_break = 7.0, core_bend = 2.7, bent_girder = 5.0,
	wall_air = 5.8, facade_rips = 3.7, block_crush = 2.0, street_wave = 5.0, dust_front = 2.0,
	stone_air = 1.0,
	shaft_air = -17.0, deep_steel = -17.0, loaded_concrete = -17.0,
	office_slam = 10.0, under_footings = 4.0, tower_fault = 5.0, frame_bend = 5.0, facade_glass = -3.0,
	office_rush = 6.0, office_mass = 2.0, office_wave = 5.0, office_stamp = 1.0, office_hit = 1.0,
	pipe_tap = 3.0, pipe_jet = -4.0, pipe_flash = 4.0, office_fire = -3.0, office_lock = 6.0,
	office_drop = 8.0, tower_below = 7.0,
	worm_bore = 6.0, worm_maw = 6.0, tooth_crack = 1.0, worm_entry = 8.0, worm_dive = 6.0,
	worm_gulp = 2.0, worm_flank = 3.0, worm_plate = 2.0, worm_rears = 7.0, worm_split = 12.0,
	whole_gulp = 8.0, inside_pulse = 6.0, throat_teeth = -8.0, throat_fist = 4.0, cut_free = 8.0,
	tunnel_slime = 4.0, slime_grip = 2.0,
	arm_wind = 6.0, palm_stone = 8.0, finger_drag = 4.0, wall_tug = 5.0,
	mast_load = 6.0, mast_coil = 3.0, mast_spit = -3.0, ground_charge = 6.0, mast_strike = 9.0,
	floor_arc = 5.0, nerve_arc = 4.0, short_out = 3.0, mast_ping = 0.0, mast_kink = 5.0,
	mast_lost = 8.0,
	zip_ready = 6.0, zip_miss = 2.0, zip_stop = -6.0, zip_up = 2.0, zip_launch = 6.0,
	zip_bite = 6.0, zip_taut = 4.0, zip_lift = 4.0,
	ankle_steel = 5.0, pin_shear = 2.0, slit_wind = 3.0, cab_warning = -4.0, door_boot = 8.0,
	door_bolts = 8.0, asphalt = 11.0, empty_hull = 10.0,
	bent_hull = -1.0, cab_grit = -5.0, loose_bolt = -5.0,
	stock_smack = 3.0, links_crash = 1.0, flesh_drop = 0.0, flesh_burst = 1.5, mag_bounce = -4.0, brass_skip = -5.0, shell_skip = -2.5,
	floor_fire = -4.0, wood_flare = -3.0, torch_sparks = -2.0, wet_ash = -4.0, charred_wood = 2.0,
	rib_snap = -5.0, heart_spray = -5.0, open_pulse = -2.0, emptied_lung = -6.0, uncoil = -3.0,
	half_drop = 2.0, half_chest = 2.0,
	rain_body = 1.0,
	brass_sway = -1.0, helmet_out = 3.0, helmet_stone = 1.0, brass_pile = 1.0, belt_scorch = 1.0, round_pops = 0.0,
	case_bursts = 4.0, belt_crack = 5.0, belt_pass = 7.0, belt_strike = 4.0, belt_haul = 3.0, short_belt = 3.0, brass_feeds = 0.0,
	warhead_motor = 6.0, shell_whistle = 2.0, motor_split = 4.0, street_column = 8.0, floor_column = 4.0,
	floor_kick = 4.0, plume_bass = 2.0,
	shackle_drops = 1.0, bomb_returns = 3.0, casing_hiss = -9.0, fuse_flare = 2.0, convict_panic = 3.0,
	shell_roll = 0.0, shell_falls = 4.0, shell_knock = 2.0, shell_boot = 3.0, shell_push = 2.0, shell_lift = 2.0,
	dirty_blast = 5.0, shell_scraps = 3.0,
	draw_breath = 3.0, heap_swipe = 3.0, teeth_clash = 3.0, heap_rakes = 3.0, stone_teeth = 1.0, sewn_grip = 2.0,
	ear_bite = 2.0, skull_butt = 3.0, sewn_loose = 2.0, heap_spring = 3.0, heap_flung = 3.0, heap_slam = 3.0,
	heap_listens = 4.0, thread_break = 2.0, heap_folds = 2.0, sewn_arm = 2.0, sewn_head = 3.0, last_throat = 3.0,
	heap_fury = 3.0, heap_unwinds = 3.0, back_unzips = 1.0, last_chest = 3.0,
	sole_roll = -2.0, palm_roll = -2.0, heap_chorus = 2.0, heap_groan = 2.0, heap_air = 0.0, heap_warn = 2.0,
	heap_coil = 2.0, heap_rush = 3.0, heap_winded = 2.0, heap_leaks = 1.0, heap_wall = 4.0, heap_pile = 3.0,
	heap_trample = 3.0,
	nerve_jolt = 0.0, limb_pull = 1.0, fingernails = 0.0, stub_flip = -1.0, shin_slip = 0.0, shin_flop = 0.0,
	floor_teeth = 1.0, rib_drag = 0.0, limb_door = 0.0, dives_in = 0.0, heel_lift = 1.0, heel_pulp = 4.0,
	heel_flick = 4.0, buried_crush = 3.0, soil_caves = 5.0, gift_arm = 2.0, gift_taken = 1.0,
	code_opens = 0.0, code_stop = -1.0, code_chip = -12.0, earth_rattle = 0.0, tower_wakes = 3.0, tower_chest = 3.0,
	tower_leaves = 2.0, tower_laugh = 5.0, tower_air = -5.0, strings_in = 3.0, strings_out = 4.0, false_heel = 3.0,
	false_toe = 3.0, hollow_knock = 2.0, ceiling_walk = 4.0, trap_set = 4.0,
	flail = 2.0, teeth_air = 2.0, arm_flop = 6.0, jaw_club = 6.0, club_peel = 2.0, club_stone = 6.0, club_bone = 6.0,
	club_split = 4.0, loose_club = 0.0, tip_cry = 4.0,
	wall_load = 6.0, still_alive = 3.0, wall_fingers = 1.0, sill_dust = 2.0, wall_chain = 5.0, street_end = 2.0,
	wall_cry = 6.0, look_over = 2.0, glass_elbow = 6.0, hands_over = 7.0, face_over = 5.0, crow_stone = 0.0,
	grave_lip = 4.0, hearse_roof = 3.0, horn_dies = -3.0,
	sole_blast = 5.0, updraft = 1.0, slab_knee = 5.0, gear_fall = 2.0, brace_fist = 2.0, knees_up = 0.0,
	back_sack = 7.0, crown_stop = 4.0, back_stone = 7.0, heel_row = 2.0, heel_burst = 6.0, blade_flight = 4.0,
	blade_tick = 4.0, rib_stop = 7.0, heavy_knee = 5.0,
	lift_field = -2.0, air_hook = 4.0, air_kick = 0.0, cord_snap = 5.0, cord_slack = -3.0, air_bolt = 3.0,
	flung_cry = 5.0,
	lid_body = 4.0, lid_skull = 5.0,
	post_grip = 3.0, post_slip = 2.0, post_lost = 3.0, soles_slide = 3.0, sliding_dead = 0.0, shoulder_post = 2.0,
	ankle_jolt = 5.0, boot_pull = 3.0, boot_clear = 5.0, slide_bump = 3.0,
	shackle_burst = 6.0, corner_gives = 5.0, corner_tally = 2.0,
	coat_fists = 0.0, knee_whirl = -2.0, jaw_heel = 6.0, spin_away = 5.0,
	claw_feed = 4.0, claw_yawn = 2.0, claw_plunge = 1.0, claw_crash = 5.0, claw_shut = 2.0, collar_hook = 4.0,
	claw_load = -2.0, collar_torn = 3.0, claw_reel = 1.0, claw_spall = 5.0,
	chest_palm = 4.0, glove_skid = -1.0,
	gun_down = 2.0, peg_free = 0.0, part_loose = 2.0, thread_turn = -2.0, rail_tap = 1.0, peg_back = 0.0, gun_up = 1.0,
	mill_steel = 2.0, cut_through = 6.0,
	blade_casing = 9.0, blade_chain = 8.0, links_taut = 5.0,
	palm_free = 3.0, shaft_draft = 2.0, ceiling_in = 4.0, grate_drop = 5.0,
	under_tiles = 3.0, breathing_grave = -9.0, hole_wakes = 2.0, hole_swallows = 1.0, burrow_in = 4.0,
	came_along = 3.0, grave_buckles = 5.0, grave_splits = 6.0, heap_wakes = 5.0, neck_stumps = 5.0,
	convict_chain = 2.0, bomb_catch = 1.0, fuse_burn = 0.0, convict_roar = 6.0, bomb_lift = 3.0, bomb_knee = 6.0,
	bomb_shell = 3.0,
	cage_dark = 1.0, cage_spark = 1.0,
	prize_pulse = -7.0, prize_tear = 6.0, prize_spin = 1.0, prize_roof = 5.0, prize_draw = 2.0, old_gun_back = 1.0,
	trade_in = -1.0, swallowed_load = 3.0,
	body_wall = 8.0,
	haft_grip = 1.0, axe_stuck = 0.0, skull_lever = 2.0, skull_splits = 3.0, skull_slip = 2.0, belt_axe = 2.0,
	belt_free = 0.0, haft_catch = 1.0, axe_arc = -1.0, axe_bite = 2.0, axe_through = 0.0, blade_shard = 2.0,
	axe_timber = 1.0, axe_stone = 2.0, axe_breaks = 3.0, haft_floor = 0.0, axe_planted = 2.0, axe_unstick = 1.0,
	slab_heel = 1.0, slab_dust = -5.0, lip_grab = 0.0, over_lip = 1.0, mouth_water = 1.0, pull_back = 1.0,
	reach_rip = 2.0, arm_on_steps = 2.0, upstairs_cry = 1.0,
	winch = -6.0, groan_steel = 6.0, winch_horn = 3.0, drum_slips = 5.0, brake_seats = 3.0, link_tight = 2.0,
	staff_light = -10.0, staff_call = 3.0, friend_voice = 0.5, staff_floor = 1.0, staff_take = 2.0, staff_drop = 0.0,
	staff_dull = 0.0, staff_burst = 4.0, staff_dark = 2.0, friend_blows = 1.0, friend_hurt = 1.0, friend_unravel = 2.0,
	grate_claws = 1.0, wings_fold = 3.0, crow_peers = 1.0,
	brute_flat = 5.0,
	hull_grind = 1.5, hull_stop = 5.5, cab_shake = 2.0, hull_body = 3.0, hull_glance = 2.0, hull_bowl = 1.0,
	brute_cut = 7.5, brute_empty = 3.0, steel_bump = 3.0, hull_slide = 2.0,
	wrist_well = -1.0, past_elbow = 5.0,
	claw_bite = -1.5, cage_gives = 0.5, vise_gasp = 0.0, vise_cry = 6.0, vise_choke = 5.0, vise_wet = 6.0,
	vise_burst = 3.0, vise_spray = 1.0, vise_fury = 5.0, vise_pain = 5.5, vise_panic = 6.0, vise_tear = 3.0,
	pane_rain = -8.0, pane_hand = 3.0, pane_bite = 2.0, pane_bug = 2.0, pane_lump = -1.0, pane_split = 2.0,
	pane_breath = 0.0,
	cord_hum = -0.5, arc_jump = -3.0, locked_jaw = 3.5, cord_fault = 7.0, cord_burn = -3.0, cord_hand = 1.0,
	arc_pod = 0.0, arc_eye = 2.0, arc_wound = 4.0, body_fuse = 3.0, statue_strain = 3.0, arc_grit = -1.5,
	locked_knee = 4.0, arc_shove = 2.0, stiff_knees = 1.0, board_fall = 3.0,
	last_meat = 4.0, bone_splits = 6.0, spent_arm = 1.0, wind_fist = 2.0, fist_away = -2.0, arm_shock = 4.0, fist_stop = 9.0,
	fist_go = 4.0, stone_knock = 5.0, bare_bone = 5.0, arm_leap = 2.0, arm_high = 3.0, fist_floor = 7.0,
	throat_closes = 3.0, throat_bursts = 5.0,
	loose_hand = 0.0, flip_arm = 2.0, catch_arm = 3.0, socket_drink = 4.0, socket_pop = 4.0,
	first_fist = 3.0, half_on = 1.0, unseal_arm = 4.0,
	own_tendon = -2.0, own_knuckles = 1.0, feels_gun = 2.0, shake_arm = 2.0, graft_wall = -4.0, graft_floor = -5.0,
	stone_socket = 4.0,
	acid_past = 2.0, leech_past = 3.0,
	ear_claws = 4.0, coat_over = 4.0, diving_cry = 2.0, fast_feet = 2.0, cheek_slide = 3.0, skull_wall = 5.0,
	wrong_chest = 4.0, brute_through = 6.0, side_brush = 2.0, crowd_gasp = 0.0, face_trap = 3.0, blind_bite = 1.0,
	acid_face = 4.0, make_room = 3.0, elbow_past = 1.0, meat_wall = 4.0, air_out = 2.0, chest_check = 3.0,
	run_flat = 4.0,
	car_horn = -1.0, car_yelp = -2.0, ledge_gust = -6.0, up_on_wall = 3.0, rim_heels = 3.0, belly_rim = 4.0, rim_pebbles = -1.0,
	last_heel = 3.0, horror_back = 3.0, seam_catch = 5.0, mouth_at_wrist = 1.0, seam_strain = 1.0, seam_fails = 3.0,
	sleeve_free = 5.0, rim_leap = 5.0, shoulders_down = 5.0, long_drop = 2.0, street_glass = 3.0, street_body = 4.0,
	car_caves = 5.0, pole_folds = 4.0, stall_roof = 4.0,
	rim_knuckles = 2.0, sole_up = 1.0, raised_boot = 6.0, boot_arc = 1.0, crush_glove = 5.0, sole_stone = 4.0,
	rim_stagger = 2.0, snatch_ankle = 4.0, rim_tailbone = 5.0, past_ear = 7.0, acid_swells = 4.0, rim_acid = 3.0,
	brute_reach = 3.0, brute_grip = 5.0, fist_high = 5.0, fist_arc = 2.0, rim_quake = 7.0, brute_over = 6.0,
	leg_latch = 4.0, leg_climb = 2.0, leg_bite = 4.0, boot_face = 5.0, steel_shin = 3.0, leech_cast = 3.0,
	vault_push = 3.0, vault_air = 2.0, vault_boots = 3.0, vault_land = 6.0, stock_arc = 1.0, vault_clear = 1.0,
	rim_grind = 0.0, ledge_wind = -7.0, drop_breath = 2.0, feet_out = 1.0, heel_check = 0.0, hip_stone = 5.0,
	rim_slap = 8.0, arm_catch = 3.0, air_punched = 1.0, hand_creep = -8.0, hand_skids = 2.0, arm_tight = -1.0,
	arm_shaking = 1.0, rim_block = 1.0, reach_wide = 0.0, next_hold = 2.0, elbow_up = 3.0, knee_over = 2.0,
	safe_boots = 3.0, wake_stone = 2.0, wrist_lock = 3.0, grip_opens = 0.0, wrist_gone = -3.0, friend_heave = 3.0,
	city_crack = 2.0, city_roll = 1.0, cloud_roll = -1.0, fork_reply = 1.0, roof_bolt = 7.0, lamp_shards = 1.0,
	rod_spit = 1.0, lamp_sag = 2.0, lamp_return = -3.0, sky_tear = 3.0, tower_trip = -3.0,
	cannon_brass = 3.0, belt_brass = -1.0, drone_brass = -3.0,
	strangled = 1.0,
	blood_floor = 0.0,
	front_tear = 6.0, last_chase = 3.0, last_hand = 3.0, window_skim = -1.0, last_air = -3.0, home_earth = 3.0,
	over_grave = 5.0, tower_lid = 6.0, dawn_dust = -31.0, grave_letter = -19.0,
	crate_slide = 3.0, pipe_roll = 0.0, slab_warn = 4.0, slab_slam = 5.0, body_fall = 3.0, trouser_skid = 1.0,
	boot_brake = 2.0, through_stone = 4.0, slab_crush = 3.0, crate_loose = 3.0, crate_burst = 4.0, crate_blow = 4.0,
	wall_peel = 4.0, wall_flat = 6.0, pipe_rack = 5.0, pipe_stop = 3.0,
	tower_grind = 1.0, crown_break = 6.0, floor_rips = 3.0, floor_folds = -1.0, above_gives = 3.0, smothers = 4.0,
	dust_cough = 1.0, tomb_weight = 6.0,
	fall_wind = 2.0, wall_glove = 1.0, air_lost = 3.0, sill_past = -4.0, room_past = -2.0, window_lunge = 2.0,
	boots_through = 6.0, skull_floor = 7.0, spine_wall = 5.0, falling_cry = 2.0, face_in_wind = 4.0,
	stairs_below = 0.0, cradle_drop = 4.0, cradle_lift = 1.0, taken_together = 3.0, grave_mouth = 4.0,
	earth_back = 4.0, eyes_full = 3.0, grave_seal = 5.0, earth_gives = 4.0,
	last_blow = 4.0, looks_down = 3.0, ankle_lock = 5.0, body_drag = 2.0, over_bones = 0.0, boot_torn = 4.0,
	empty_boot = 0.0, boot_teeth = 5.0, dig_glove = 1.0, glove_grit = 0.0, glove_off = 2.0, air_back = 2.0,
	over_shoulder = 4.0, over_rail = 2.0, deck_spill = 4.0,
	hoist_bell = 2.0, lock_frame = 2.0, wake_bronze = 7.0, toll_reply = 1.0, death_knell = 8.0, answer_dead = -4.0,
	yield_iron = 3.0, sink_bronze = 4.0,
	gallows_bell = 2.0, fire_bell = 0.0, ship_bell = 1.0, bell_hammer = 1.0, drop_clapper = 1.0, stop_bell = 2.0,
	spent_bell = -1.0, bell_scuff = -5.0,
	tide_in = 2.0, many_elbows = 0.0, many_boots = 0.0, false_sigh = 0.0, wrong_side = -3.0, power_cut = 4.0,
	light_eaten = -3.0, light_finds = -7.0, rush_front = 5.0, many_throats = 4.0, rush_brute = 4.0, rush_heel = 3.0,
	rush_out = -3.0, rush_palm = 0.0, glass_hands = 0.0, rush_hinge = -2.0, rush_grave = -1.0, rush_entry = 1.0,
	swallows_all = 3.0, last_cry = 5.0, last_burst = 6.0,
	snatch_cloth = -4.0, neck_slap = 3.0, neck_lock = 0.0, hold_air = -3.0, nose_teeth = 1.0, behind_fist = 3.0,
	shield_hit = 1.0, shield_through = 2.0, host_ribs = 1.0, hatch_tick = 0.0, ride_back = 1.0, ride_up = 0.0,
	rider_cry = 1.0, shield_spit = 1.0, acid_squeeze = -2.0, hand_slips = -3.0, shield_slump = -2.0, door_fist = 3.0,
	yanked_away = 4.0, shield_heave = 2.0, shield_boot = 3.0, chin_shot = 5.0, rack_teeth = 1.0, belt_drop = -4.0,
	belt_seat = 1.0, belt_rack = 0.0, no_hand = -4.0, wrist_kick = 0.0, rake_deck = -2.0, shaft_thrust = -1.0,
	shaft_stick = 2.0, gun_hook = 5.0,
	reach_in = -6.0, rim_creak = -6.0, haul_out = 0.0, haul_wet = 1.0, hot_links = 2.0, head_in_hand = 0.0,
	slick_escape = 0.0, gun_spin = 0.0, gun_lands = 2.0, gun_blunt = 2.0, arm_yank = -1.0, gum_tear = 2.0,
	box_escape = 5.5, climb_sleeve = -2.0, windpipe = 1.0, club_free = 1.0, collar_pull = 0.0,
	box_wake = 1.0, sifting = -9.0, box_holds = 3.0, rag_fold = -7.0, loose_rounds = -4.0, steel_find = 5.0,
	steel_shift = -3.0, steel_glow = -7.0, hair_tight = -4.0, wet_palm = -3.0, hand_breath = -5.0,
	false_light = -7.0, shut_empty = 3.0, box_nip = 3.0, box_maul = 5.0, chew_bone = 1.0, tooth_steel = 1.0,
	gun_gulp = 2.0, box_pain = 3.0, box_burst = 6.0,
	stone_coil = 0.0, wire_bend = -4.0, glass_fist = 3.0, bulb_back = 0.0, door_fingers = 2.0, sealed_in = 3.0,
	slam_door = 6.0, push_back = 0.0, ram_door = 4.0, stone_nails = 2.0, gravel_rain = -3.0, hair_rise = 1.0,
	streamer = -2.0, ground_strike = 7.0, steam_line = 1.0, blowoff = 4.0, scaled_pipe = -6.0, drain_light = 1.0,
	black_glass = 0.0, total_dark = 5.0, surge_back = 5.0, closer = 2.0,
	ledge_grip = 6.0, spalling = 2.0, tower_swing = 4.0, flat_palm = 8.0, slab_return = 3.0, finger_grooves = 5.0,
	hand_chips = 3.0, stone_scream = 3.0, fault_split = 2.0, fault_run = -2.0, heaves = 3.0, grab_ankle = 4.0,
	ankle_vise = 3.0, ankle_crack = 1.0, wriggle_free = 0.0,
	spent_motor = -15.0,
	rust_start = 1.5, afterfire = 5.0, starved = 0.0, fuel_cut = 1.0,
	tube = -24.0, bluebottle = -17.0,
	starter_tick = -9.0, tube_out = -12.0, flashover = 5.0, arc_fall = 0.0, filament = -1.0, cold_drip = -10.0,
	cloth_shift = -11.0, let_go = -4.0, settling = 0.0, falling_dead = 2.0,
	eyes_open = -4.0, rest_easy = 1.0, floor_claw = -6.0, dead_air = 1.0, blood_trail = 0.0, lid_taps = -1.0,
	lid_blow = 4.0, nail_slip = -1.0, nailstorm = 6.0, unboxed = 4.0,
	hook_link = 1.5, mill_arm = 4.0, hook_blow = 5.0, hand_slam = 6.5, unravel = 5.5, lock_ribs = 5.5,
	wing_rake = 4.0, tread_crush = 5.0, rim_blow = 5.5,
	deck = -9.0, bridge_step = -1.5, underfoot = -1.5, drill_pipe = -11.5, gas_jet = -15.0, stay = -7.0,
	lost_line = -3.0, back_in = -4.0, comes_in = -4.0, leaves_room = -4.0, all_down = 2.0, mate_down = 5.0,
	mate_up = 1.0, cloth_grab = 0.0, pull_strap = 0.0, lift_mate = 1.0, gear_slam = 3.0, floored = 1.0,
	spring_up = 0.0, barge = 2.0, out_cold = 2.0, on_back = -2.0, wounded = 2.0, gut_punch = 4.0, pain = 0.0,
	winded_hit = 1.0,
	buried_fist = 5.0, stone_lid = 7.0, emerge = 5.0, unchained = 5.0, heart_stops = 6.0, last_roar = 6.0,
	limbs_rain = 1.0, choir_sheds = 6.0, windup_teeth = 4.0, birth_pain = 1.0,
	steel_leap = 5.0, street_quake = 3.0, from_below = 5.0, disappear = 6.0, claw_stone = 4.0, bull_snort = 5.0,
	whip_rage = 4.0, rip_down = 4.0, butcher_end = 7.0, brood_turn = 0.0, knee_break = 2.0, crawls = 1.0,
	ice_slide = 1.0, brittle = 2.0, retch = 2.0, belly_hand = 2.0, choke_back = 2.0, dig_out = 3.0, acid_meat = 2.0,
	wrath = 3.0, procession = 1.0, dirge = 1.0, unearth = 3.0, restart_lung = 2.0, pounce = 2.0, spasm = 1.0,
	twins = 1.0, hex = 1.0, curse_bite = 1.0, heavy_swing = 3.0, shoulder_charge = 4.0, belch = 1.0, grit = 1.0,
	flinch = -19.0, sleeve = -32.0, forewarning = -23.0, vacancy = -22.5, backdraft = 2.0, ragged = 0.0,
	struggle_up = 2.0, collapse = 3.0, find_gun = 2.0, push_up = 0.0, cough = 5.0, cough_blood = 4.5,
	blood_drop = -3.0, stand_up = 1.0, boot_catch = 1.0, aftershock = 5.0, slab = 6.0, duct = 4.0, rebar = 5.0,
	flywheel = -17.5, barrel_catch = 0.0, barrel_drive = 5.0, barrel_brake = -1.0,
	drop_suit = 3.0, iron_land = 8.0, flatten = 3.0, hydraulic = 1.0, open_piston = 1.0, foothold = -1.0,
	hatch_shut = 4.0, confined = -2.0, bolt_lock = 1.0, crank = 2.0, shutters = 1.0, online = 2.0,
	release_seal = 1.0, jets = 3.0, jet_roar = 1.0, booster = 3.0, thrust = 0.0, bulldoze = 2.0, iron_wall = 5.0,
	gravel = 0.0, foot_piston = 3.0, heavy_round = 1.0, gatling = 4.0, vent_gun = 3.0, cock_fist = 1.0, piston = 1.0,
	hammer_blow = 8.2, hammer_drive = 10.7, hammer_crush = 12.0, claw_lock = 2.0, squeeze = 2.0, sling = 2.0, hull_hit = 1.0,
	rocked = 5.0, alarm = -3.0, meltdown = 3.0, ejector = 5.0, escape_air = 2.0, core_burst = 10.0,
	plate_rain = 4.0,
	vortex = -5.0, inferno = -2.0,
	judgement = 1.0, sentence = 4.0, pillar_down = 8.0, extinct = 1.0, small_casket = 0.0, casket_skip = -1.0,
	plant_pit = 5.0, let_out = 2.0, uncork = 4.0, pulled_under = 0.0, swallow_pit = 2.0, snap_shut = 5.0,
	pit_burst = 9.0,
	coffin_open = -5.0, coffin_shut = -4.0, blessing = 2.0, redeal = 0.0, bandolier = 2.0, bandage = 1.5,
	buy_gun = 1.0, case_latch = 1.0, install = 2.0, unpack = -5.0, lot = -6.0, prize = 2.0,
	jackpot = 4.0, claim = 1.0, can_tray = 1.0, can_tab = 2.0, drink = 0.0, rush_soda = 0.0,
	crumple = 2.0, toss_can = -5.0, can_drop = 0.0, forge_open = 0.0, vise = 3.0, die_stamp = 4.0, quench = 0.0,
	return_gun = 2.0, full_load = 3.0, recovered = 0.0,
	coffin_bell = 3.0, chime = -14.0, damned = 5.0, vane = -12.0, lightning = 11.0, jar_step = -1.0, jar_full = 1.0,
	discharge = 4.0, mains = -1.0, catch_fire = 1.0, charred = 0.0, crackle = -5.0, dragon_breath = 3.0,
	ashes = -4.0, urn_full = 2.0, clay_launch = 5.0, pottery = 3.0, impale = 4.0, boards = 1.0, wick = -1.0,
	fizzing = -7.0, payout = 0.0, cable_snap = 3.0, hauling = -4.0, rope_slam = 3.0, wrench = 2.0, saw_up = -1.0,
	shred = 1.0, grind_bone = 1.0, roots = 3.0, burden = -3.0, fling_stone = 4.0, monument_hit = 3.0, granite = 5.0,
	chain_out = 2.0, catch_chain = 2.0, blade_turn = 0.0, blade_hit = 4.0, censer = 0.0, brass_links = -10.0,
	smoked = -1.0, glaze = -2.0, skid = 1.0, ice_fall = 1.0,
	ripcord = -4.5, sputter = -1.0, diesel = 4.5, idle_motor = -20.0, breaker = -3.0, bore = -1.5, livewire = 1.0,
	current = 5.5, gusher = 6.0, unmarked = 1.5, reckoning = 5.5, pane = 3.0, bulb = -1.0, ceiling = 3.0,
	door_latch = 4.5, door_stop = 8.5,
	plaster = -0.5, door_hinge = -2.0, batter = 2.0, giving = 3.0, doorburst = 5.0, intruder = 3.0,
	twitch = -2.0, brace = -5.0, slump = -4.5, heave_up = -3.0,
	cable = -4.0, knocking = -2.0, lonely = 1.0, iron_wind = -2.0, rainpipe = -1.5, answer = -6.0, settle = 2.0,
	paving = -3.5, stone_step = 0.0, seal = 5.0, soil = -3.0, lid = -1.0, ascend = -2.0, plunge = -1.0, buried = 1.0, chisel = -4.0, etch = -4.0,
	carve = -3.0, overhead = -2.0,
	exhaust = 1.5, concussion = 4.5, belly_slap = 1.0,
	quad = -13.0, prop = -3.5, rotor = -1.0, siren = 1.0, dive_air = 0.0, deploy = -1.0, spool = -3.0, cast = -1.0, burst_fire = 2.5,
	shorted = 2.5, circuit = 0.5, battery = -6.5, arm = 1.0, ignition = 3.0, lock_on = 3.0, detonate = 10.5,
	shrapnel = 3.5, fuse_pull = -1.0, flare_light = 0.5, flare_can = -2.0, cannon = 6.5, barrage = 3.0, launch = 5.0,
	rocket = 7.0, tailspin = 5.0,
	below = 5.0, handhold = 6.0, abyss = 7.0, shade = 4.0, squash = 8.0, sweep_hand = 5.0, finger = 4.0,
	slips = 7.0, falls = 7.0, street = 6.0, jaw = 5.0, choir = 5.0, wail = 7.5, silenced = 7.0, inhale = 4.5,
	gale = 5.0, passage = 2.5, wheel_cut = 5.0, scorch = 2.0, mill = 4.0, ribs = 4.0, coil = 3.5, eye = 7.0, pluck_wing = 4.5,
	ding = 4.0, bell = 6.0, broken_bell = 6.0, toll = 4.5, snort = 4.5, furrow = 3.5, headstone = 6.5, arc = 3.5,
	uproot = 4.0, quarry = 5.0, fault = 7.0, shove = 6.0, entomb = 7.5, open_chest = 7.0, heart_hit = 4.0, haul = 4.5,
	fury = 7.5, hook_cast = 5.5, whirl = 3.0, hook_in = 5.0, hook_out = 4.0, four_arms = 5.0, gut = 5.0, missile = 4.0,
	unfold = 6.0, suction = 1.5, fang = -5.5, gnaw = 2.0, gulp = 1.0, lip = -3.0, clench = -2.0, slip = 1.5, unsheathe = -2.0,
	stab0 = 4.0, stab1 = 4.0, stab2 = 4.5, stab3 = 5.0, stab4 = 6.0,
	rear = 3.0, whine = -5.0, skewer = 6.5, twist = 4.0, extract = 3.0, fold = 0.5, toss = -3.0, flop = 3.5, split = 4.0,
	feathers = -7.0, caw = -1.0, peck = 3.0, dive = 1.0, flutter = -3.0, crop = 0.0, squawk = 1.5, pluck = 1.5,
	scrape = 2.0, plummet = 3.5, stonefall = 7.0, stone_hit = 4.5, chip = 3.0, fissure = 4.0, shed = 5.5, raw = 4.0,
	stone_wing = 0.5, perch = 1.5, inflate = -1.0, bubble = -2.0, leak = 1.0, deflate = 2.5, bladder = 7.5, downpour = 3.0,
	pin = 6.5, pierce = 2.0, nock = -2.0, draw = 1.5, snag = -2.0, wire_cut = 3.0,
	mag_drop = -5.0, mag_strike = -4.5, mag_slap = -1.5, fling_mag = -3.0, seat_pair = -1.5,
	shell = -2.5, brass = -6.0, whip = -2.0, butt = -1.5, pistol_whip = 4.5, buttstroke = 5.0, punt = 4.0,
	dead_hit = 1.5, spike = 2.5, plough = 3.5, crater = 6.5, down = 1.0, help_up = 1.0,
	scuff = -8.0, gear = -13.0, push_off = -2.5, brake = 2.5, land = 3.5, stumble = 0.5, ally_step = -1.5,
	drag = -2.5, scramble = 0.5, crawl = -1.0, jostle = -5.0, tread = 4.5, fists = 5.0,
	glove = -4.5, rail = -4.0, slide_hand = -12.0, rebuff = 2.0, struggle = -3.0,
	gun_bow = 4.0, gun_crossbow = 6.5, gun_slug = 10.0, gun_choke = 10.0, gun_switch = 7.5,
	gun_pillow = 2.0, gun_snow = 2.5, repulse = 6.5, meat = 7.0, masonry = 7.5, airburst = 8.0,
	bellow = 4.0, defiance = 3.0, heave = 2.5,
	squelch = -1.0, rasp = 0.5, lunge = 2.5,
	kneel = 5.0, knuckle = 3.0, shoulder = 2.0, ram = 6.0, topple = 5.5, teeter = 3.0, splinter = 4.0, wreck = 6.0,
	ringing = -25.0,
	backfall = 6.0, palm = 0.0, effort = -3.5, debris = 0.5, spall = 4.0, knee = 4.5,
	ignite = 1.5, burning = 1.5, embers = -4.0, wall_crash = 5.0,
	firefront = 0.0,
	pressure = 1.0,
	awaken = 3.5,
	crow_warn = 3.5,
	gears = -5.0, hammer = 4.0, flare = 5.0,
	hiss = -1.0, steam = -6.0, flame = 3.0,
	gurgle = 1.0, spit = 3.0, lob = 3.0, acid = 0.5,
	squirm = -3.0, hatch = 4.0, scuttle = -3.5, shriek = -1.5, clamp = 6.0, snap = 0.0, grind = -5.5, tear_free = 2.5,
	spiral = 0.0, join_bone = 2.0, stitch = 3.5, skull = 4.0, reborn = 4.0,
	chant = 0.0, invoke = 1.0, beam = -7.0, sever_rite = 3.0,
	stomp = 3.5, pound = 4.0, slam = 6.0,
	grasp = 3.0, hoist = 3.5, hurl = 4.0, collision = 5.0,
	run = -1.5, pant = -3.0, gasp = -2.0, exhale = -1.0, girder = -4.0,
	coins = 3.5, nuke = 16.5, mag_out = -1.5, mag_in = 3.0, slide_back = 2.5, rack = 3.5, clack = 0.0, shell_in = -1.5, lock = -2.0, click = -3.5, spin = -1.0, rain = -18.0, thunder = 0.5,
	gun_revolver = 10.0, gun_sawed_off = 10.0, gun_pistol = 9.0, step = -1.5, shuffle = 0.5, casing = -10.0, impact = 5.5, thud = 0.0, groan = -1.5, hit = 3.5, knell = 0.5,
	headshot = 5.0, snarl = -1.0, scream = 0.0, slice = 2.5, kill = 0.5, gore = -2.5, chunk = 1.0, plop = -10.5, rip = 2.5, head = 3.5, chest = 3.5, crack = -4.0,
	roar = 3.5, boom = 7.0, blast = 8.5, dig = 4.0, hurt = -6.5, gun_minigun = 5.5, gun_smg = 7.5, gun_rifle = 8.5, gun_nail_gun = 6.5, gun_freeze = 0.0,
	buy = -2.5, deny = -2.0, wind = -12.0, strain = 0.5, heart = 0.5, far = 0.5, wonder = 0.0, heal = -0.5, power = 0.5, swing = -8.0, orb = 3.0, die = -7.0, reload_minigun = -13.5,
	gun_scythe = 6.0, gun_reverse = 5.0, gun_cleave = 7.0, gun_reap = 6.0, harvest = 3.5, gun_gravity = 5.5, gun_tesla = 6.5, shatter = 3.5, freeze = 2.5, wave = -4.0, rumble = 3.0} # dB
const EASE := 0.25 # the last share of every layer slides to silence; stopping short clicks
const VOICES := 18 # sounds at once; beyond 18 the small sounds make way
# Several wounds and the walker's turn can all land on the next quiet shot.
const UNDER_PILLOW := {gore = 9, crack = 9, rip = 9, head = 9, chest = 8, chunk = 6, headshot = 4, kill = 5, knell = 8,
	rib_snap = 7, heart_spray = 7, open_pulse = 8, emptied_lung = 8, uncoil = 7, blood_floor = 7, plop = 5,
	shuffle = 6, drag = 6}
const SMALL := ["flesh_drop", "flesh_burst", "mag_bounce", "brass_skip", "shell_skip", "rib_snap", "heart_spray", "open_pulse", "emptied_lung", "uncoil", "cannon_brass", "belt_brass", "drone_brass", "blood_floor", "feathers", "flutter", "chip", "bubble", "shell", "brass", "mag_drop", "dead_hit", "drag", "scramble", "crawl", "jostle", "gear", "ally_step", "embers", "scuttle", "squirm", "shuffle", "casing", "plop", "chunk", "thud", "crack", "impact", "groan", "gore"]
const APPROACH := ["convict_chain", "bomb_catch", "fuse_burn", "convict_roar", "false_sigh", "last_cry", "rush_entry", "eyes_open", "blood_trail", "dead_air", "unboxed", "bridge_step", "underfoot", "mate_down", "windup_teeth", "from_below", "bull_snort", "batter", "giving", "intruder", "twitch", "heave_up", "scrape", "plummet", "dive", "drag", "scramble", "crawl", "tread", "shuffle", "squelch", "rasp", "lunge", "groan", "snarl", "scream", "stomp", "knuckle", "scuttle", "crow_warn", "awaken", "pressure"]
const MOST := {
	palm_dirt = 3, slip_dirt = 3,
	cord_whips = 3, cord_grass = 3,
	banner_slap = 2, tape_rustle = 2,
	gun_bone = 4, gun_shin = 4, gun_spit = 4, gun_teeth = 4, gun_humerus = 4,
	gun_flint = 4, gun_bladder = 4, gun_staff = 4, gristle_pull = 2, socket_grind = 2,
	socket_seat = 2, ribs_open = 2, teeth_pour = 2, teeth_seat = 2, ribs_shut = 2,
	tooth_grows = 1, acid_flesh = 3, knuckle_cup = 1, dice_stone = 1, joints_roll = 1,
	hoist_horn = 2, hoist_plate = 2, hoist_start = 1, hoist_motor = 1, hoist_load = 1,
	rack_rung = 3, brake_slip = 2, storey_air = 2, storey_hit = 2, hoist_window = 3,
	deck_cry = 2, deck_body = 3, iron_pass = 1, coat_hook = 1, hoist_stop = 1,
	buffer_spring = 1, cable_part = 1, cage_scrape = 1, cage_street = 1,
	sail_lift = 2, sail_ribs = 2, sail_gasp = 2, sails_open = 2, sail_beat = 3,
	beat_dust = 2, sail_air = 1, torn_flap = 2, sail_hole = 3, sails_shut = 2,
	sail_joint = 2, sail_away = 2,
	gun_hoarse = 3, gun_glutton = 4, gun_ravenous = 4, belly_grumble = 1, belly_growl = 1,
	belly_whine = 1, iron_teeth = 2, bite_snarl = 1, hand_chew = 1, brass_chew = 1,
	full_burp = 1, meat_gulp = 3, snout_snap = 3, pocket_meat = 2, pocket_bite = 2,
	floor_tear = 2, stomach_spray = 2,
	reel_glass = 1, box_fall = 2, drag_canvas = 2, reel_grip = 2, valve_start = 2,
	hose_kick = 2, nozzle_roar = 2, wet_wall = 3, wet_hide = 3, wet_pane = 2,
	valve_shut = 2, brass_whip = 3, canvas_end = 2, wet_arc = 2,
	vein_pull = 1, glove_spasm = 2, slip_grip = 1, throat_lock = 2, glove_smack = 2,
	saw_draw = 1, saw_cloth = 2, saw_flesh = 2, saw_bone = 2, last_sinew = 2,
	sawn_gasp = 1, wrist_drop = 2, wrist_roll = 2, wrist_earth = 2, glove_skip = 2,
	ankle_jerk = 2, wet_pocket = 2, rounds_home = 1, glove_drum = 2,
	distant_foot = 2, city_foot = 2, tower_foot = 2, pane_shiver = 3, tower_knees = 2,
	tower_exhale = 1, horizon_howl = 2, skyline_wind = 1, skyline_hit = 1, giant_rim = 2,
	giant_drag = 3, stone_finger = 3, palm_warn = 1, palm_inhale = 1, stone_clap = 2,
	fist_mash = 3, fist_bone = 2, fist_hide = 2, finger_rip = 2,
	chain_boot = 2, ledge_steel = 2, saddle_hit = 2, balance_steel = 1, fin_catch = 2,
	seat_drop = 1, ride_cry = 1, coat_fins = 1, hat_slap = 2, fin_cough = 2,
	spur_cry = 1, steel_front = 2, glass_row = 3, rider_scream = 3, fin_pulp = 3,
	street_howl = 1, bulb_pop = 2, warhead_stop = 1,
	soul_swap = 1, skull_air = 1, skull_quiet = 1, dead_grasp = 3, buried_bell = 2,
	bone_grip = 2, first_air = 1,
	lug_grip = 2, lug_cast = 2, lug_strain = 2, lug_catch = 2, hand_bell = 3,
	pail_head = 2, foam_burst = 2, gas_whistle = 2, hold_bone = 2, tap_bone = 3,
	split_bone = 3, hold_china = 2, tap_china = 3, split_china = 3, hold_sheet = 2,
	tap_sheet = 3, split_sheet = 3, hold_bottle = 2, tap_bottle = 3, split_bottle = 3,
	hold_block = 2, tap_block = 3, split_block = 3, hold_timber = 2, tap_timber = 3,
	split_timber = 3, hold_rubber = 2, tap_rubber = 3, split_rubber = 3, hold_scalp = 2,
	tap_scalp = 3, split_scalp = 3,
	dead_palm = 12, dead_boo = 6, show_rise = 1, show_push = 1, seat_wound = 3,
	row_shock = 1, row_feast = 2, show_clock = 2, show_light = 1, row_toss = 4,
	show_skid = 2, show_drop = 3, hop_clap = 3, cold_five = 2, tape_hum = 1,
	camera_arm = 2,
	straw_cry = 1,
	straw_grip = 1, straw_skin = 1, straw_death = 1, straw_jerk = 1, straw_husk = 1,
	straw_lands = 2, straw_spill = 1, straw_teeth = 1, straw_pin = 2, pin_meat = 3,
	doll_rattle = 2, straw_knock = 2, straw_fall = 2,
	teacher_word = 2, teacher_nod = 2, buried_laugh = 1, spade_earth = 1, lamp_match = 2,
	teacher_hat = 2, paper_done = 1,
	sled_ribs = 2, sled_cloth = 4, sled_spray = 4, sled_shins = 4, sled_wall = 2,
	sled_leap = 1, sled_brake = 1,
	last_word = 3, heard_words = 2,
	damp_boot = 2, root_lift = 1, root_set = 1, nail_tin = 5, bough_cost = 1,
	nail_drive = 3, nail_home = 2, wick_yew = 1, taut_yew = 1, axe_yew = 2,
	bare_yew = 1, heel_wave = 1, held_air = 1, still_blast = 1, rounds_in = 1,
	boot_ball = 2, gas_swells = 4, gas_skin = 4,
	muscle_beat = 2, valve_beat = 2, wall_lung = 1, lip_flutter = 2, gum_smack = 3,
	gape_hurt = 3, gape_yawn = 3, gut_chews = 2, wall_pulp = 4, knit_wall = 2,
	muscle_step = 5, blood_jet = 3, organ_cry = 1, last_spasm = 1, empty_lung = 1,
	lower_knock = 1, old_stair = 1, book_heel = 2, shut_stair = 1, sleeve_pull = 1,
	entered_debt = 1, felt_hit = 4, coat_rim = 1, coat_slips = 1, coat_falls = 1,
	lamp_tick = 1,
	pin_tip = 3, hem_rip = 1, pin_hum = 2, spool_turn = 2, lockstitch = 4,
	stitch_taut = 3, shrink = 1, regrow = 1, dust_stride = 3, needle_flight = 1,
	needle_stone = 2, tape_out = 2, tape_whip = 2, sole_flex = 1, sole_clap = 2,
	glass_bell = 2, glass_seal = 2, glass_flaw = 3, bell_burst = 2, red_cord = 2,
	floor_cannon = 1, table_roof = 2,
	bedrock = 1, ice_line = 3, get_clear = 1, tower_rip = 1, break_row = 10,
	walk_apart = 1, close_in = 1, edge_grind = 1, chasm_air = 1, rift_push = 1,
	rift_heel = 2, other_side = 4, missed_side = 3, pipe_nails = 3, last_swing = 1,
	wedged = 1,
	red_bell = 2, track_sings = 1, rail_gate = 3, yard_horn = 2, heavy_train = 1,
	car_whispers = 1, axle_pair = 3, cowcatcher = 5, car_scrape = 3, train_blow = 1,
	train_coat = 2,
	bet_hand = 2, cold_grip = 2, stake_down = 2, bet_risk = 1, lost_hand = 2,
	mock_coins = 2, bet_lost = 2, stone_up = 2, wager_split = 2, bet_won = 2,
	bet_slabs = 2, wad_catch = 1,
	throat_push = 1, held_heel = 2,
	cramp_drag = 2, last_knock = 2,
	rope_kick = 2,
	host_gone = 1, coat_release = 1,
	print_pin = 3, instant_camera = 1, turn_page = 1, line_flick = 3, ink_key = 1,
	money_dust = 2,
	wood_glove = 2, back_wood = 1, rail_palm = 2, crate_palm = 1, sill_palm = 1,
	tin_fold = 2, tin_flat = 2, rush_knuckles = 2, ally_shot = 2,
	haul_roar = 1, haul_inhale = 1, ankle_crush = 1, haul_skid = 2, haul_corner = 2,
	haul_lift = 1, haul_whirl = 2, haul_release = 1, haul_buried = 1, nose_fold = 2,
	well_fall = 1, well_strike = 2,
	oil_wipe = 1, steel_wipe = 1, steel_clean = 1, hull_breach = 2, fist_earth = 2,
	fist_recedes = 2,
	mirror_dark = 2, mirror_lit = 2, mirror_chip = 3, mirror_rod = 2, mirror_burst = 2,
	mirror_drive = 3,
	release_pin = 3, link_cascade = 3, link_pile = 2, loose_ping = 2, link_drag = 2,
	yard_drum = 1, swing_start = 1, hook_brake = 1, link_strike = 3,
	wheel_cry = 2, valve_stop = 2, oil_spit = 3, pipe_warn = 3, pipe_anger = 2,
	rig_warn = 1, well_burst = 1, drill_loose = 1, leg_shear = 3, beam_fold = 1,
	mast_down = 1, rig_road = 1,
	gun_hangman = 2, line_out = 2, barb_in = 2, hemp_bites = 2, hemp_holds = 2,
	hemp_parts = 2, hemp_torn = 2, knot_turn = 2, rope_palm = 2, knot_closes = 2,
	noose_gasp = 2, two_bodies = 2, fuse_spits = 4, charred_fibre = 2,
	split_run = 1, split_chip = 2, gap_air = 1, floor_burst = 1, shaft_roar = 1,
	shaft_pass = 2, roof_rise = 1, roof_burst = 1, roof_settle = 2, slab_jolt = 1,
	linen_return = 2, vinyl_return = 2, strip_kick = 2, hemp_turn = 1,
	water_stone = 3, water_grate = 3, water_board = 3, water_receiver = 2, runoff = 2,
	rain_returns = 1,
	clot_patter = 2, clot_drips = 2, loose_links = 2, wind_rag = 2, wind_tape = 2,
	air_draw = 1, lamp_stutter = 2, window_hum = 1, night_lungs = 1,
	blood_spout = 1, blood_downpour = 4, blood_skin = 2, artery_wave = 2,
	saint_glass = 2, lamp_yanked = 2, lamp_bursts = 2, links_part = 2, links_heap = 2,
	fabric_sails = 2, fabric_lands = 2, linen_brush = 2, vinyl_brush = 2, hinge_strips = 2,
	hinge_twists = 2, hinge_snaps = 2, frame_bang = 2,
	brick_bite = 3, wood_bite = 3, blocks_drop = 2, wall_sinks = 2, crate_snaps = 2,
	floor_void = 2, hole_knuckles = 2, hole_pull = 2, hole_rake = 2, hole_spill = 2,
	wall_swarm = 1, swarm_comes = 1, swarm_hit = 3, swarm_break = 1,
	rope_latch = 2, rope_scrape = 2,
	transport = 1, blade_wash = 2, yard_pass = 1, line_uncoils = 1, line_heaps = 1,
	line_grip = 2, rope_taut = 1, earth_out = 1, grave_miss = 2, line_wind = 1,
	brick_air = 2, line_free = 2, pistol_arc = 3, pistol_palm = 1, pistol_turn = 1,
	first_slide = 1, soldier_cuff = 1,
	ear_hold = 2, seat_heave = 2, neck_roar = 2, spur_crack = 2, ear_strand = 4,
	ear_loose = 1, fist_run = 3, boot_ribs = 2, ruck = 2, over_reach = 1,
	palm_close = 1, own_skull = 2, arm_flops = 2, ear_duck = 1, neck_jump = 1,
	rim_bellow = 1, rim_scream = 1, chest_rail = 2, meat_plough = 3, brute_skid = 2,
	plate_lower = 1, plate_seat = 1, weight_creak = 2, pin_bite = 3, pin_tears = 2,
	lock_falls = 2, lock_splits = 2, corner_sag = 2, plate_scream = 1, chain_pays = 2,
	last_pin = 1, plate_air = 1, plate_blow = 1, crowd_pulp = 1, pit_dust = 1,
	hole_ring = 1, pit_step = 3,
	sky_fault = 1, jet_burst = 2, spire_break = 1, core_bend = 1, bent_girder = 1,
	wall_air = 1, facade_rips = 1, block_crush = 3, street_wave = 1, dust_front = 1,
	stone_air = 3,
	office_slam = 1, tower_fault = 2, frame_bend = 2, facade_glass = 2, office_mass = 1,
	office_wave = 2, office_stamp = 2, office_hit = 2, pipe_jet = 3, pipe_flash = 2,
	office_fire = 1, office_lock = 2, office_drop = 1, tower_below = 1,
	worm_bore = 1, worm_maw = 1, tooth_crack = 2, worm_gulp = 2, worm_flank = 2,
	worm_plate = 2, worm_split = 1, whole_gulp = 1, inside_pulse = 1, throat_teeth = 1,
	throat_fist = 2, cut_free = 1, tunnel_slime = 1, slime_grip = 2,
	mast_coil = 1, mast_spit = 2, ground_charge = 1, mast_strike = 1, nerve_arc = 1,
	mast_ping = 2,
	zip_ready = 1, zip_miss = 1, zip_stop = 1,
	ankle_steel = 2, pin_shear = 2, slit_wind = 1, cab_warning = 1, empty_hull = 2,
	stock_smack = 2, links_crash = 2, flesh_drop = 2, flesh_burst = 2, mag_bounce = 2, brass_skip = 3, shell_skip = 2,
	floor_fire = 1, wood_flare = 1, torch_sparks = 2, wet_ash = 2, charred_wood = 2,
	rib_snap = 1, heart_spray = 1, open_pulse = 2, emptied_lung = 2, uncoil = 2,
	half_drop = 3, half_chest = 3,
	rain_body = 3,
	brass_sway = 3, helmet_out = 2, helmet_stone = 2, brass_pile = 4, belt_scorch = 2, round_pops = 3, case_bursts = 3, belt_crack = 4, belt_pass = 2, belt_strike = 3,
	belt_haul = 2, short_belt = 2, brass_feeds = 3,
	warhead_motor = 1, shell_whistle = 1, motor_split = 2, street_column = 2, floor_column = 2, floor_kick = 2,
	plume_bass = 2,
	shackle_drops = 2, bomb_returns = 2, casing_hiss = 3, fuse_flare = 2, convict_panic = 2, shell_roll = 3,
	shell_falls = 2, shell_knock = 3, shell_boot = 2, shell_push = 2, shell_lift = 2, dirty_blast = 2,
	shell_scraps = 2,
	draw_breath = 2, heap_swipe = 2, teeth_clash = 2, heap_rakes = 2, stone_teeth = 2, sewn_grip = 2, ear_bite = 2,
	skull_butt = 2, sewn_loose = 2, heap_spring = 2, heap_flung = 2, heap_slam = 2, heap_listens = 2, thread_break = 3,
	heap_folds = 2, sewn_arm = 3, sewn_head = 3, last_throat = 2, heap_fury = 2, heap_unwinds = 2, back_unzips = 4,
	last_chest = 2,
	sole_roll = 4, palm_roll = 4, heap_chorus = 2, heap_groan = 2, heap_air = 2, heap_warn = 2, heap_coil = 2,
	heap_rush = 2, heap_winded = 2, heap_leaks = 2, heap_wall = 2, heap_pile = 2, heap_trample = 2,
	nerve_jolt = 3, limb_pull = 3, fingernails = 3, stub_flip = 3, shin_slip = 2, shin_flop = 3, floor_teeth = 3,
	rib_drag = 3, limb_door = 2, dives_in = 3, heel_lift = 1, heel_pulp = 2, heel_flick = 2, buried_crush = 2,
	soil_caves = 1, gift_arm = 1, gift_taken = 1,
	code_opens = 2, code_stop = 2, code_chip = 3, earth_rattle = 2, tower_wakes = 1, tower_chest = 1, tower_leaves = 1,
	tower_laugh = 3, tower_air = 2, strings_in = 2, strings_out = 2, false_heel = 2, false_toe = 2, hollow_knock = 3,
	ceiling_walk = 3, trap_set = 2,
	flail = 2, teeth_air = 2, arm_flop = 2, jaw_club = 2, club_peel = 2, club_stone = 2, club_bone = 2, club_split = 1,
	loose_club = 1, tip_cry = 3,
	wall_load = 3, still_alive = 2, wall_fingers = 3, sill_dust = 3, wall_chain = 3, street_end = 2, wall_cry = 3,
	look_over = 1, glass_elbow = 1, hands_over = 1, face_over = 2, crow_stone = 3, grave_lip = 1, hearse_roof = 1,
	horn_dies = 1,
	sole_blast = 2, updraft = 1, slab_knee = 2, gear_fall = 2, brace_fist = 1, knees_up = 1, back_sack = 2,
	crown_stop = 2, back_stone = 2, heel_row = 4, heel_burst = 3, blade_flight = 1, blade_tick = 4, rib_stop = 2,
	heavy_knee = 2,
	lift_field = 4, air_hook = 2, air_kick = 2, cord_snap = 3, cord_slack = 2, air_bolt = 2, flung_cry = 3,
	lid_body = 3, lid_skull = 3,
	post_grip = 2, post_slip = 2, post_lost = 2, soles_slide = 1, sliding_dead = 4, shoulder_post = 3, ankle_jolt = 2,
	boot_pull = 2, boot_clear = 2, slide_bump = 3,
	shackle_burst = 3, corner_gives = 2, corner_tally = 1,
	coat_fists = 2, knee_whirl = 1, jaw_heel = 2, spin_away = 2,
	claw_feed = 2, claw_yawn = 2, claw_plunge = 2, claw_crash = 3, claw_shut = 2, collar_hook = 1, claw_load = 2,
	collar_torn = 2, claw_reel = 2, claw_spall = 3,
	chest_palm = 2, glove_skid = 2,
	gun_down = 2, peg_free = 2, part_loose = 2, thread_turn = 2, rail_tap = 2, peg_back = 2, gun_up = 2,
	mill_steel = 3, cut_through = 2,
	blade_casing = 2, blade_chain = 2, links_taut = 1,
	palm_free = 1, shaft_draft = 1, ceiling_in = 1, grate_drop = 1,
	under_tiles = 1, breathing_grave = 1, hole_wakes = 2, hole_swallows = 3, burrow_in = 1, came_along = 1,
	grave_buckles = 1, grave_splits = 1, heap_wakes = 1, neck_stumps = 1,
	stone_step = 3, paving = 2,
	convict_chain = 2, bomb_catch = 2, fuse_burn = 2, convict_roar = 1, bomb_lift = 1, bomb_knee = 2, bomb_shell = 2,
	cage_dark = 3, cage_spark = 3,
	prize_pulse = 1, prize_tear = 1, prize_spin = 1, prize_roof = 2, prize_draw = 1, old_gun_back = 1, trade_in = 1,
	swallowed_load = 2,
	body_wall = 3,
	haft_grip = 1, axe_stuck = 1, skull_lever = 1, skull_splits = 1, skull_slip = 1, belt_axe = 1, belt_free = 1,
	haft_catch = 1, axe_arc = 1, axe_bite = 1, axe_through = 3, blade_shard = 2, axe_timber = 2, axe_stone = 2,
	axe_breaks = 1, haft_floor = 2, axe_planted = 2, axe_unstick = 1,
	slab_heel = 4, slab_dust = 2, lip_grab = 3, over_lip = 2, mouth_water = 2, pull_back = 2, reach_rip = 2,
	arm_on_steps = 2, upstairs_cry = 3,
	winch = 1, groan_steel = 2, winch_horn = 1, drum_slips = 1, brake_seats = 1, link_tight = 2,
	staff_light = 5, staff_call = 1, friend_voice = 3, staff_floor = 2, staff_take = 1, staff_drop = 1, staff_dull = 1,
	staff_burst = 2, staff_dark = 1, friend_blows = 3, friend_hurt = 2, friend_unravel = 3,
	grate_claws = 3, wings_fold = 2, crow_peers = 2,
	brute_flat = 2,
	hull_grind = 1, hull_stop = 2, cab_shake = 1, hull_body = 2, hull_glance = 2, hull_bowl = 1, brute_cut = 1,
	brute_empty = 1, steel_bump = 2, hull_slide = 2,
	wrist_well = 1, past_elbow = 1,
	claw_bite = 1, cage_gives = 2, vise_gasp = 1, vise_cry = 1, vise_choke = 1, vise_wet = 1, vise_burst = 1,
	vise_spray = 1, vise_fury = 1, vise_pain = 1, vise_panic = 1, vise_tear = 1,
	pane_rain = 1, pane_hand = 2, pane_bite = 2, pane_bug = 1, pane_lump = 2, pane_split = 2, pane_breath = 1,
	cord_hum = 3, arc_jump = 2, locked_jaw = 2, cord_fault = 2, cord_burn = 1, cord_hand = 1, arc_pod = 2, arc_eye = 2,
	arc_wound = 2, body_fuse = 3, statue_strain = 2, arc_grit = 2, locked_knee = 2, arc_shove = 2, stiff_knees = 2,
	board_fall = 2,
	last_meat = 1, bone_splits = 1, spent_arm = 1, wind_fist = 1, fist_away = 1, arm_shock = 1, fist_stop = 2, fist_go = 2,
	stone_knock = 2, bare_bone = 2, arm_leap = 1, arm_high = 1, fist_floor = 1,
	throat_closes = 1, throat_bursts = 2,
	loose_hand = 3, flip_arm = 1, catch_arm = 1, socket_drink = 1, socket_pop = 1,
	first_fist = 1, half_on = 1, unseal_arm = 1, own_tendon = 1, own_knuckles = 1,
	feels_gun = 1, shake_arm = 1, graft_wall = 2, graft_floor = 2, stone_socket = 2,
	acid_past = 2, leech_past = 2,
	ear_claws = 2, coat_over = 2, diving_cry = 3, fast_feet = 3, cheek_slide = 3, skull_wall = 2, wrong_chest = 3,
	brute_through = 2, side_brush = 3, crowd_gasp = 3, face_trap = 2, blind_bite = 2, acid_face = 3, make_room = 2,
	elbow_past = 2, meat_wall = 2, air_out = 1, chest_check = 2, run_flat = 2,
	car_horn = 3, car_yelp = 3, ledge_gust = 2, up_on_wall = 3, rim_heels = 3, belly_rim = 2, rim_pebbles = 2, last_heel = 2,
	horror_back = 2, seam_catch = 1, mouth_at_wrist = 2, seam_strain = 1, seam_fails = 1, sleeve_free = 1,
	rim_leap = 2, shoulders_down = 1, long_drop = 3, street_glass = 2, street_body = 3, car_caves = 3, pole_folds = 2,
	stall_roof = 2,
	rim_knuckles = 2, sole_up = 2, raised_boot = 2, boot_arc = 2, crush_glove = 1, sole_stone = 2, rim_stagger = 2,
	snatch_ankle = 2, rim_tailbone = 2, past_ear = 3, acid_swells = 1, rim_acid = 2, brute_reach = 1, brute_grip = 1,
	fist_high = 1, fist_arc = 1, rim_quake = 1, brute_over = 1, leg_latch = 2, leg_climb = 2, leg_bite = 2,
	boot_face = 2, steel_shin = 2, leech_cast = 1, vault_push = 1, vault_air = 1, vault_boots = 2, vault_land = 1,
	stock_arc = 1, vault_clear = 1,
	rim_grind = 1, ledge_wind = 1, drop_breath = 1, feet_out = 2, heel_check = 2, hip_stone = 2, rim_slap = 2,
	arm_catch = 2, air_punched = 1, hand_creep = 2, hand_skids = 2, arm_tight = 1, arm_shaking = 1, rim_block = 1,
	reach_wide = 1, next_hold = 2, elbow_up = 1, knee_over = 1, safe_boots = 1, wake_stone = 1, wrist_lock = 1,
	grip_opens = 1, wrist_gone = 1, friend_heave = 1,
	city_crack = 2, city_roll = 2, cloud_roll = 1, fork_reply = 2, roof_bolt = 1, lamp_shards = 2, rod_spit = 3,
	lamp_sag = 1, lamp_return = 3, sky_tear = 2, tower_trip = 2,
	cannon_brass = 3, belt_brass = 3, drone_brass = 2,
	strangled = 3,
	blood_floor = 2,
	front_tear = 1, last_chase = 1, last_hand = 2, window_skim = 2, last_air = 1, home_earth = 1, over_grave = 1,
	tower_lid = 1, dawn_dust = 1, grave_letter = 1,
	crate_slide = 3, pipe_roll = 3, slab_warn = 2, slab_slam = 2, body_fall = 1, trouser_skid = 2, boot_brake = 1,
	through_stone = 2, slab_crush = 2, crate_loose = 2, crate_burst = 2, crate_blow = 2, wall_peel = 2, wall_flat = 2,
	pipe_rack = 2, pipe_stop = 3,
	tower_grind = 1, crown_break = 1, floor_rips = 2, floor_folds = 3, above_gives = 2, smothers = 1, dust_cough = 2,
	tomb_weight = 1,
	fall_wind = 1, wall_glove = 1, air_lost = 2, sill_past = 2, room_past = 2, window_lunge = 1, boots_through = 1,
	skull_floor = 1, spine_wall = 1, falling_cry = 2, face_in_wind = 1, stairs_below = 1, cradle_drop = 2,
	cradle_lift = 2, taken_together = 1, grave_mouth = 1, earth_back = 1, eyes_full = 2, grave_seal = 1,
	earth_gives = 1,
	last_blow = 1, looks_down = 2, ankle_lock = 2, body_drag = 2, over_bones = 2, boot_torn = 1, empty_boot = 2,
	boot_teeth = 2, dig_glove = 2, glove_grit = 2, glove_off = 2, air_back = 1, over_shoulder = 1, over_rail = 1,
	deck_spill = 1,
	hoist_bell = 1, lock_frame = 1, wake_bronze = 2, toll_reply = 2, death_knell = 1, answer_dead = 1,
	yield_iron = 1, sink_bronze = 2,
	gallows_bell = 2, fire_bell = 2, ship_bell = 2, bell_hammer = 2, drop_clapper = 2, stop_bell = 2, spent_bell = 2,
	bell_scuff = 2,
	tide_in = 2, many_elbows = 2, many_boots = 2, false_sigh = 1, wrong_side = 2, power_cut = 2, light_eaten = 4,
	light_finds = 3, rush_front = 2, many_throats = 2, rush_brute = 2, rush_heel = 2, rush_out = 1, rush_palm = 3,
	glass_hands = 3, rush_hinge = 3, rush_grave = 3, rush_entry = 3, swallows_all = 1, last_cry = 2, last_burst = 2,
	snatch_cloth = 2, neck_slap = 2, neck_lock = 2, hold_air = 2, nose_teeth = 2, behind_fist = 2, shield_hit = 2,
	shield_through = 2, host_ribs = 2, hatch_tick = 2, ride_back = 2, ride_up = 2, rider_cry = 2, shield_spit = 2,
	acid_squeeze = 2, hand_slips = 2, shield_slump = 2, door_fist = 2, yanked_away = 2, shield_heave = 2,
	shield_boot = 2, chin_shot = 2, rack_teeth = 2, belt_drop = 2, belt_seat = 2, belt_rack = 2, no_hand = 2,
	wrist_kick = 2, rake_deck = 3, shaft_thrust = 2, shaft_stick = 2, gun_hook = 2,
	reach_in = 1, rim_creak = 2, haul_out = 2, haul_wet = 2, hot_links = 2, head_in_hand = 1, slick_escape = 1,
	gun_spin = 2, gun_lands = 2, gun_blunt = 2, arm_yank = 2, gum_tear = 2, box_escape = 1, climb_sleeve = 2,
	windpipe = 1, club_free = 2, collar_pull = 2,
	box_wake = 1, sifting = 2, box_holds = 1, rag_fold = 2, loose_rounds = 3, steel_find = 1, steel_shift = 2,
	steel_glow = 2, hair_tight = 2, wet_palm = 2, hand_breath = 1, false_light = 1, shut_empty = 2, box_nip = 2,
	box_maul = 1, chew_bone = 2, tooth_steel = 2, gun_gulp = 1, box_pain = 2, box_burst = 2,
	stone_coil = 2, wire_bend = 2, glass_fist = 2, bulb_back = 2, door_fingers = 3, sealed_in = 2, slam_door = 2,
	push_back = 2, ram_door = 2, stone_nails = 2, gravel_rain = 4, hair_rise = 2, streamer = 3, ground_strike = 2,
	steam_line = 2, blowoff = 2, scaled_pipe = 2, drain_light = 1, black_glass = 3, total_dark = 1, surge_back = 1,
	closer = 1,
	ledge_grip = 2, spalling = 2, tower_swing = 1, flat_palm = 1, slab_return = 2, finger_grooves = 1,
	hand_chips = 3, stone_scream = 2, fault_split = 3, fault_run = 4, heaves = 2, grab_ankle = 2, ankle_vise = 1,
	ankle_crack = 1, wriggle_free = 2,
	rust_start = 3, afterfire = 3, starved = 3, fuel_cut = 3,
	starter_tick = 2, tube_out = 2, flashover = 1, arc_fall = 1, filament = 1, cold_drip = 2, cloth_shift = 1,
	let_go = 1, settling = 1, falling_dead = 4,
	eyes_open = 3, rest_easy = 2, floor_claw = 3, dead_air = 3, blood_trail = 2, lid_taps = 1, lid_blow = 3,
	nail_slip = 2, nailstorm = 2, unboxed = 2,
	hook_link = 3, mill_arm = 2, hook_blow = 2, hand_slam = 2, unravel = 2, lock_ribs = 2, wing_rake = 2,
	tread_crush = 2, rim_blow = 2,
	deck = 3, bridge_step = 3, underfoot = 3, drill_pipe = 1, gas_jet = 1, stay = 1,
	lost_line = 1, comes_in = 2, leaves_room = 2, all_down = 1, mate_down = 3, mate_up = 2,
	limbs_rain = 3, windup_teeth = 2, birth_pain = 2,
	whip_rage = 2, brood_turn = 2, knee_break = 2, crawls = 3, ice_slide = 2, brittle = 3, retch = 2, belly_hand = 2,
	choke_back = 2, dig_out = 2, acid_meat = 2, wrath = 2, procession = 2, dirge = 2, restart_lung = 2, pounce = 2,
	spasm = 2, twins = 2, hex = 2, curse_bite = 2, heavy_swing = 2, shoulder_charge = 2, belch = 2, grit = 2,
	iron_land = 2, bolt_lock = 3, bulldoze = 3, foot_piston = 2, heavy_round = 3, gatling = 3, hull_hit = 3,
	alarm = 2,
	judgement = 3, sentence = 1, pillar_down = 1, extinct = 1, let_out = 2, pulled_under = 3, swallow_pit = 3,
	coffin_open = 2, coffin_shut = 2, lot = 2,
	coffin_bell = 1, damned = 2, lightning = 1, discharge = 2, mains = 2, catch_fire = 3, charred = 2, crackle = 3,
	dragon_breath = 2, ashes = 2, pottery = 2, fizzing = 2, hauling = 2, shred = 2, grind_bone = 2, monument_hit = 2,
	granite = 2, blade_turn = 2, smoked = 2, glaze = 2, skid = 2, ice_fall = 2,
	breaker = 3, plaster = 3, ceiling = 2, pane = 3, livewire = 2, twitch = 2, brace = 3,
	chisel = 2, etch = 2, carve = 2, cable = 1,
	exhaust = 4, concussion = 1, belly_slap = 2,
	cannon = 3, rocket = 3, launch = 2, burst_fire = 3, barrage = 2, shorted = 2, shrapnel = 2,
	mill = 2, coil = 2, handhold = 2, scorch = 2, ribs = 2, wheel_cut = 2, choir = 2, wail = 2,
	ding = 3, heart_hit = 3, bell = 2, missile = 4, headstone = 2, fault = 2,
	unfold = 2, suction = 1, fang = 3, lip = 2, flop = 3, split = 2,
	chip = 2, feathers = 2, flutter = 2, leak = 2, caw = 2, squawk = 2, downpour = 2, bladder = 2,
	wire_cut = 3, ricochet = 2, snag = 2, chain_snap = 2,
	dead_hit = 2, plough = 2, crater = 3, shell = 2, brass = 4,
	scramble = 3, drag = 2, crawl = 2, jostle = 2, stumble = 2, tread = 2, ally_step = 3,
	meat = 3, masonry = 3, airburst = 3, knell = 2, knuckle = 3, shoulder = 2, topple = 2, splinter = 2,
	ignite = 3, burning = 2, embers = 2, wall_crash = 2,
	pressure = 3, awaken = 3, hammer = 3, gears = 1,
	hiss = 3, steam = 2, flame = 3,
	gurgle = 2, spit = 2, lob = 2, acid = 2,
	squirm = 2, scuttle = 3, hatch = 2, shriek = 2,
	spiral = 2, join_bone = 2, stitch = 2, skull = 2, reborn = 2,
	chant = 2, invoke = 2, beam = 2, sever_rite = 2,
	stomp = 2, pound = 2, slam = 2, groan = 3, scream = 2, snarl = 2, kill = 2, shuffle = 4, casing = 2, plop = 3, thud = 3, chunk = 2, impact = 3, crack = 2, gore = 1, rip = 2, slice = 3,
	head = 2, chest = 2, hit = 1, headshot = 1, boom = 2, blast = 2, dig = 3} # at once; one more and the oldest makes way. Guns get two.

static var all := {} # name: the sound's variants. Fills up in the background, because making the sounds takes a while.
static var pending := 0
static var headphones := false
static var width := AudioEffectStereoEnhance.new()
static var behind := AudioEffectDelay.new()
static var tone_control := AudioEffectEQ6.new()
# Cut even your own heartbeat after the thud. The tree owns the fade so
# a floor being freed can't leave the next game deaf. Leave the slider alone.
static var blackout := AudioEffectAmplify.new()
static var waking: Tween

# A cut through both chest and hips can leave both pieces joined. Listen only
# to the two free roots. Limbs can slow either fall before the torso lands.
static func halves_fall(enemy, halves: Dictionary) -> void:
	for k: int in halves:
		var lower: Dictionary = enemy.pieces[halves[k]]
		if lower.has("on"):
			lower = enemy.pieces[k]
		if not lower.has("on") and lower.has("part"):
			on_landing(enemy.arena, lower.part, "half_drop")
			on_landing(enemy.arena, enemy.parts[0], "half_chest")
			return

# A detached body can hit a ceiling, a wall or a lower floor. Only the first
# contact counts. Stop tracking contacts as soon as the mixer has the impact.
static func on_landing(arena: Node3D, part: RigidBody3D, cue: String) -> void:
	part.max_contacts_reported = 1
	part.contact_monitor = true
	part.body_entered.connect(func(_surface: Node) -> void:
		part.set_deferred("contact_monitor", false)
		part.set_deferred("max_contacts_reported", 0)
		arena.play(cue, part.global_position, randf_range(0.84, 1.09)), CONNECT_ONE_SHOT)

# A punch keeps pushing a torso for half a second, even against a wall. Listen
# before the next push and once more on landing. Only a sudden loss of forward
# speed warrants a ray. A body on the floor still gets the usual landing sound.
static func play_wall_hit(enemy, torso: RigidBody3D, speed: Vector3) -> bool:
	var flat := Vector3(speed.x, 0, speed.z)
	if flat.length_squared() < 64 or enemy.soft or enemy.dragged or enemy.follows:
		return false
	var way := flat.normalized()
	if (flat - torso.linear_velocity).dot(way) < 6.0:
		return false
	var frame := Engine.get_physics_frames()
	if frame - torso.get_meta(&"wall_sound", -99) < 32:
		return true
	var arena = enemy.arena
	var hit: Dictionary = arena.ray(torso.position - way * 0.35, torso.position + way * 0.84, arena.WORLD)
	if not hit or absf(hit.normal.y) > 0.55:
		return false
	var force := clampf(-flat.dot(hit.normal) / 23.0, 0.25, 1.0)
	torso.set_meta(&"wall_sound", frame)
	arena.play_for_all("body_wall", hit.position, 1.23 - force * 0.25 - (0.15 if enemy.slams else 0.0), (force - 1) * 9)
	return true

static func stunned(tree: SceneTree, delay := 0.135, hold := 0.48) -> void:
	if waking and waking.is_valid():
		waking.kill()
	blackout.volume_db = 0
	waking = tree.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	waking.tween_property(blackout, "volume_db", -80.0, 0.035).set_delay(delay)
	waking.tween_property(blackout, "volume_db", 0.0, 0.34).set_delay(hold).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static var started := false
static var last := {} # name: the variant played most recently

# What each sound is made of. A list has variants, so repeats don't sound the same.
static func recipes() -> Dictionary:
	var r := {
		# The ring rises out of the pressure wave and dies as the player stands.
		ringing = {rate = 16000, loud = 0.46, drive = 0.44,
			t = [[0.26, 10.3, 0.91, 4016, 4008, 0.44, 0.2], [0.32, 7.2, 0.085, 4013, 4007, 0.64, 0.34]],
			n = [[0.22, 4.7, 0.17, 6500, 3160, 3650, 0.35, 0.78]]},
		heal = {rate = 32000, drive = 1.6, loud = 0.8, # a sharp breath in, then warmth that melts away
			n = [[0, 0.32, 0.8, 1200, 5200, 700, 0.2, 3]],
			t = [[0.16, 1.9, 0.7, 330, 392, 0.03, 3.2], [0.24, 1.9, 0.6, 494, 587, 0.03, 3.2], [0.32, 1.9, 0.5, 659, 784, 0.03, 3]],
			m = [[0.32, 1.7, 0.12, 1568, 4]]},
		spin = many(3, ratchet),
		# Two knocks through a split girder. The second one comes back from further down.
		wave = {shape = Shapes.ALL.hammer[1], drive = 1.3, loud = 0.94, detail = 0.26,
			body = {drive = 1.45,
				m = [[0, 1.8, 0.39, 312, 3.1], [0.003, 2.2, 0.36, 319, 2.1], [0.01, 1.7, 0.18, 964, 2.6], [0.31, 1.8, 0.41, 149, 2.1]],
				n = [[0, 0.12, 1.05, 3400, 300, 160, 0.001, 59], [0.308, 0.27, 1.2, 1250, 230, 120, 0.005, 26]],
				echo = [[0.22, 0.17], [0.76, 0.27], [1.41, 0.11]]}},
		girder = {shape = Shapes.ALL.strain[0], drive = 1.45, loud = 0.95, detail = 0.36, onset = 0.19,
			body = {drive = 1.3, v = [[0.05, 1.6, 0.43, 52, 86, 0.12, 0.05, 0.54]],
				n = [[0.15, 1.82, 0.42, 420, 1670, 230, 1.3, 0.5], [1.38, 0.47, 1.2, 1700, 90, 110, 0.002, 14]],
				m = [[0.48, 1.11, 0.09, 867, 4], [0.83, 1.29, 0.095, 892, 3.4], [1.38, 1.29, 0.56, 150, 2.9], [1.45, 1.29, 0.48, 446, 3.4]],
				echo = [[0.34, 0.32]]}},
		# Let the gun speak first. A stone blow underneath the gun, then the same split in the steel.
		rumble = {shape = Shapes.ALL.spall[0], drive = 1.65, loud = 0.95, detail = 0.37, delay = 0.18,
			body = {drive = 2.25, n = [[0, 0.32, 1.45, 1450, 125, 90, 0.004, 19], [0.1, 1.43, 0.64, 500, 110, 46, 0.08, 2.4]],
				t = [[0, 0.49, 1.4, 174, 43, 0.001, 12]], m = [[0.075, 2.3, 0.64, 137, 1.67], [0.083, 2.2, 0.56, 139, 1.06], [0.13, 1.8, 0.23, 395, 2.5]],
				echo = [[0.19, 0.4], [0.45, 0.25]]}},
		exhale = {shape = Shapes.ALL.pant[1], drive = 1.2, loud = 0.94, detail = 0.24, onset = 0.13,
			body = {drive = 1.05, v = [[0, 0.34, 0.42, 156, 96, 0.92, 0.29, 0.68], [0.26, 0.85, 0.21, 119, 74, 0.98, 0.64, 0.18]],
				n = [[0, 1.39, 0.94, 2290, 1150, 430, 0.28, 1.45], [0.32, 0.78, 0.26, 3800, 1800, 920, 0.11, 3.4]]}},
		gasp = [], knell = many(3, knell),
		freeze = {rate = 32000, drive = 1.3, loud = 0.7, n = [[0, 0.7, 0.5, 3000, 9000, 2200, 0.15, 5], [0.12, 0.02, 0.8, 12000, 7000, 2500, 0.0005, 200], [0.21, 0.02, 0.9, 12000, 6000, 2000, 0.0005, 180], [0.33, 0.03, 1.0, 11000, 5000, 1800, 0.0005, 140]], m = [[0.2, 0.4, 0.2, 3300, 12]]},
	}
	for n: String in Shapes.ALL:
		if n in ["handgun", "knife"]:
			continue # measured at 1 ms intervals for Foley
		# Distinct recordings already give us variation. Spend the extra pass on short single takes.
		var twice: bool = Shapes.ALL[n].size() == 1 and Shapes.ALL[n][0].length() < 2000
		var takes := 2 if twice or n.begins_with("gun_") else 1
		r[n] = []
		for take in takes:
			for shape: String in Shapes.ALL[n]:
				if n == "gun_pillow":
					r[n].append(Foley.pillow(shape))
					continue
				if n in LATCH:
					r[n].append(Foley.latch(n))
					continue
				r[n].append({shape = shape, drive = DRIVE.get(n, 1.6), loud = 0.95})
				if n in ["power", "wonder"]:
					r[n][-1].body = {drive = 2.3, under = 0.8,
						n = [[0, 0.58, 0.6, 1700, 160, 80, 0.006, 7]],
						t = [[0, 0.36, 0.95, 185, 44, 0.001, 11]]}
				elif n in ["wind", "rain", "firefront", "thunder", "far"]:
					r[n][-1].rumble = true
				elif n in ["burning", "effort"]:
					r[n][-1].voicing = 0.56
				elif n in ["backfall", "knee"]:
					r[n][-1].body = {drive = 2.65, under = 1.2,
						n = [[0, 0.13, 0.95, 1680, 400, 90, 0.001, 27]],
						t = [[0, 0.24, 1.4, 159, 43, 0.002, 17]]}
				elif n == "palm":
					r[n][-1].body = {drive = 1.65, under = 1.23,
						n = [[0, 0.087, 1.0, 3100, 640, 210, 0.0004, 36]],
						t = [[0, 0.095, 0.8, 281, 110, 0.001, 36]]}
				elif n == "debris":
					r[n][-1].body = {drive = 1.8,
						n = [[0, 0.79, 1.12, 4400, 690, 230, 0.082, 3.3]]}
					r[n][-1].detail = 0.92
				elif n == "spall":
					r[n][-1].delay = 0.03
					r[n][-1].body = {drive = 2.3, under = 1.05,
						n = [[0, 0.17, 1.1, 3900, 360, 170, 0.001, 19],
							[0.18, 0.12, 0.71, 5900, 850, 460, 0.001, 31], [0.325, 0.13, 0.55, 7500, 960, 720, 0.002, 38]]}
				elif n == "ignite":
					r[n][-1].body = {drive = 2.2, under = 1.2,
						n = [[0, 0.33, 1.2, 1900, 270, 95, 0.027, 9]]}
				elif n == "wall_crash":
					r[n][-1].body = {drive = 2.7, under = 1.5,
						n = [[0, 0.19, 1.15, 2300, 310, 120, 0.001, 22], [0.027, 0.23, 0.62, 5200, 600, 450, 0.003, 17]],
						t = [[0, 0.29, 1.45, 172, 46, 0.001, 17]]}
				elif n == "pressure":
					r[n][-1].body = {drive = 1.65, under = 0.76,
						n = [[0, 0.415, 1.25, 7100, 11500, 2300, 0.072, 1.9],
							[0, 0.21, 0.58, 2000, 430, 180, 0.022, 8]]}
				elif n == "awaken":
					r[n][-1].body = {drive = 1.95, under = 0.83,
						v = [[0.16, 0.87, 0.93, 56, 137, 0.54, 0.02, 0.84]],
						n = [[0.024, 0.16, 1.2, 4200, 410, 190, 0.0006, 28],
							[0.053, 0.18, 0.56, 6100, 930, 530, 0.002, 21],
							[0.62, 0.26, 1.1, 5300, 320, 220, 0.0008, 22]],
						t = [[0.022, 0.23, 1.0, 172, 59, 0.001, 19], [0.62, 0.22, 0.82, 212, 92, 0.001, 26]]}
				elif n == "crow_warn":
					r[n][-1].rise = 0.265
				elif n in ["groan", "snarl", "scream", "roar", "rasp", "lunge"]:
					Foley.throat(n, r[n][-1], r[n].size() - 1)
				elif n in REPORT:
					r[n][-1].body = gunshot(n)
				elif n == "gun_nail_gun":
					r[n][-1].body = {drive = 2.4,
						n = [[0.012, 0.045, 1.1, 2400, 750, 160, 0.0002, 92], [0.022, 0.09, 0.35, 9000, 2800, 1500, 0.002, 41]],
						m = [[0.014, 0.075, 0.65, vary(1450), 59]], t = [[0.012, 0.068, 1.4, 355, 95, 0.0003, 59]]}
				elif n == "gun_freeze":
					r[n][-1].body = {under = 1.08, drive = 2.1,
						n = [[0, 0.19, 1.0, 850, 3100, 130, 0.025, 9], [0, 0.17, 0.6, 10000, 6300, 2600, 0.02, 9]],
						m = [[0.009, 0.15, 0.36, vary(1920), 29], [0.04, 0.12, 0.24, vary(3100), 28]],
						t = [[0, 0.128, 0.52, 108, 245, 0.037, 14]]}
				elif n == "blast":
					r[n][-1].body = detonation()
					r[n][-1].detail = 0.5
				elif n == "boom":
					r[n][-1].body = bang()
				elif n == "nuke":
					r[n][-1].body = cataclysm()
					r[n][-1].shock = true
				elif n == "impact":
					r[n][-1].body = chip()
				elif n in ["chant", "invoke"]:
					r[n][-1].body = {drive = 1.35, under = 0.47,
						v = [[0.04, 0.72, 0.76, 85, 63, 0.49, 0.18, 0.57], [0.21, 0.52, 0.44, 57, 44, 0.74, 0.5, 0.08]]}
				elif n == "sever_rite":
					r[n][-1].body = {drive = 2.25,
						n = [[0, 0.14, 0.72, 2800, 9700, 450, 0.065, 6], [0.071, 0.16, 1.3, 3200, 270, 170, 0.001, 26]],
						t = [[0.07, 0.24, 1.23, 198, 56, 0.002, 18]]}
				elif n == "hammer":
					r[n][-1].body = {drive = 2.8, under = 1.18,
						n = [[0, 0.115, 1.1, 1730, 320, 100, 0.0005, 35]],
						t = [[0, 0.16, 1.22, 174, 58, 0.001, 25]],
						m = [[0, 0.23, 0.56, vary(695), 19]]}
				elif n == "flare":
					r[n][-1].body = {drive = 2.4,
						n = [[0, 0.56, 1.2, 2900, 210, 80, 0.006, 7], [0.09, 0.7, 0.39, 7700, 1600, 940, 0.06, 5]],
						m = [[0.015, 0.73, 0.34, 1070, 4]],
						t = [[0, 0.64, 1.1, 169, 38, 0.004, 7]]}
				elif n == "hiss":
					r[n][-1].onset = 0.67
				elif n == "flame":
					r[n][-1].body = {drive = 2.22, under = 1.08,
						n = [[0, 0.28, 1.34, 1650, 340, 65, 0.008, 12],
							[0.05, 1.25, 0.68, 730, 290, 42, 0.07, 0.88]],
						t = [[0, 0.35, 1.05, 130, 42, 0.004, 13]]}
				elif n == "gurgle":
					r[n][-1].body = {drive = 1.5, under = 0.88,
						v = [[0, 0.68, 0.8, 74, 150, 0.56, 0.14, 0.85]]}
				elif n in ["spit", "lob"]:
					r[n][-1].body = {drive = 2.2, under = 1.1,
						n = [[0, 0.19, 1.13, 4200, 590, 360, 0.005, 16]] if n == "spit" else
							[[0, 0.24, 1.3, 1450, 260, 130, 0.057, 9], [0.059, 0.115, 0.73, 3200, 500, 270, 0.001, 27]]}
				elif n == "acid":
					r[n][-1].body = {drive = 1.43,
						n = [[0, 0.12, 1.0, 2150, 820, 170, 0.002, 34], [0.032, 0.79, 0.63, 8900, 3700, 2150, 0.055, 3.8]]}
					r[n][-1].detail = 0.95
				elif n == "hatch":
					r[n][-1].body = fracture("chest")
					r[n][-1].detail = 0.88
				elif n == "tear_free":
					r[n][-1].body = {drive = 2.4, under = 0.78,
						n = [[0.04, 0.29, 0.92, 4800, 470, 220, 0.095, 7]],
						v = [[0.06, 0.31, 0.37, 330, 155, 0.73, 0.85, 0.21]]}
				elif n == "scuttle":
					r[n][-1].body = {drive = 1.7, n = []}
					for leg in 5:
						r[n][-1].body.n.append([leg * 0.028, 0.023, vary(0.8), vary(5300), 800, 580, 0.0004, 130])
				elif n == "clamp":
					r[n][-1] = Foley.face_seal()
				elif n == "snap":
					r[n][-1].body = fracture("crack")
					r[n][-1].detail = 1.0
				elif n == "grind":
					r[n][-1].delay = 0.062
					r[n][-1].body = {drive = 1.65, under = 0.57, n = [[0, 0.23, 0.29, 1550, 3700, 620, 0.07, 5]]}
					for tooth in 10:
						r[n][-1].body.n.append([0.013 * tooth + 0.0007 * tooth * tooth, 0.024, vary(0.45), vary(4150), 1100, 900, 0.0006, 114])
				elif n == "spiral":
					r[n][-1].body = {drive = 1.35, under = 0.74, n = [
						[0, 0.72, 1.0, 380, 2100, 100, 0.35, 2.5],
						[0.43, 0.55, 0.96, 480, 2400, 120, 0.29, 3],
						[0.83, 0.44, 0.95, 550, 3200, 150, 0.25, 3.5]]}
				elif n in ["join_bone", "skull"]:
					r[n][-1].body = strike(n == "skull")
					r[n][-1].detail = 0.83
				elif n == "stitch":
					r[n][-1].delay = 0.066
				elif n == "reborn":
					r[n][-1].body = {drive = 2.4,
						n = [[0, 0.18, 1.16, 1250, 330, 75, 0.001, 24], [0.067, 0.16, 0.85, 820, 220, 80, 0.003, 22]],
						t = [[0, 0.33, 1.42, 141, 48, 0.003, 13]]}
				elif n == "squelch":
					r[n][-1].body = {drive = 1.6, under = 0.91,
						t = [[0, 0.15, 0.8, 184, 62, 0.004, 24]],
						n = [[0, 0.16, 0.98, 1170, 340, 100, 0.006, 21], [0.054, 0.17, 0.64, 3700, 610, 310, 0.015, 15]]}
				elif n == "teeter":
					r[n][-1].body = {drive = 1.86, under = 1.13,
						v = [[0.21, 0.89, 0.95, 63, 129, 0.61, 0.05, 0.8], [0.94, 0.47, 0.81, 121, 55, 0.76, 0.82, 0.27]]}
				elif n == "knuckle":
					r[n][-1].body = {drive = 2.05, under = 1.14,
						t = [[0, 0.14, 1.12, 212, 74, 0.001, 26]],
						n = [[0.002, 0.09, 0.88, 2300, 660, 210, 0.0004, 38]]}
				elif n == "shoulder":
					r[n][-1].body = {drive = 2.4, under = 0.92,
						n = [[0, 0.13, 0.9, 920, 180, 78, 0.002, 28]],
						t = [[0, 0.13, 1.3, 163, 72, 0.002, 25]]}
				elif n in ["kneel", "ram", "topple", "wreck", "splinter"]:
					var heavy := n in ["topple", "wreck"]
					var hit := {drive = 2.65, under = 0.86 if n == "splinter" else 1.48,
						n = [[0, 0.26, 1.2, 760 if n == "kneel" else 1920, 250, 70, 0.001, 19]],
						t = [[0, 0.41, 1.45, 172 if n == "ram" else 124, 34, 0.001, 12]]}
					if heavy:
						hit.n.append([0.13, 0.51, 0.82, 3500 if n == "wreck" else 980, 285, 100, 0.005, 9])
						hit.t.append([0.13, 0.37, 0.98, 94, 32, 0.004, 10])
					r[n][-1].body = hit
				elif n == "stomp":
					r[n][-1].body = {drive = 2.6,
						t = [[0, 0.21, 1.3, vary(133), 41, 0.002, 20]],
						n = [[0, 0.17, 1.1, 870, 280, 70, 0.003, 26], [0.052, 0.09, 0.45, 3800, 820, 330, 0.003, 35]]}
				elif n == "pound":
					r[n][-1].body = {drive = 2.2, under = 1.35,
						n = [[0, 0.09, 0.8, 900, 400, 140, 0.002, 48]],
						t = [[0, 0.14, 1.0, 210, 98, 0.001, 29]]}
				elif n == "slam":
					r[n][-1].body = {drive = 2.7,
						n = [[0, 0.23, 1.1, 1550, 350, 80, 0.001, 20],
							[0.04, 0.52, 0.82, 750, 120, 40, 0.035, 7], [0.11, 0.26, 0.25, 4600, 670, 400, 0.018, 11]],
						t = [[0, 0.43, 1.35, 126, 30, 0.002, 10]]}
				elif n == "grasp":
					r[n][-1].body = {drive = 2.0, under = 0.85,
						n = [[0, 0.09, 1.3, 1040, 300, 75, 0.002, 41]],
						m = [[0.025, 0.14, 0.29, 1650, 34], [0.076, 0.09, 0.25, 1530, 45]]}
				elif n == "hurl":
					r[n][-1].body = {drive = 1.7,
						v = [[0.02, 0.27, 0.26, 87, 50, 0.78, 0.2, 0.78]],
						n = [[0, 0.32, 1.42, 3900, 220, 100, 0.062, 9]]}
				elif n == "collision":
					r[n][-1].body = {drive = 2.8, under = 0.93,
						t = [[0, 0.22, 1.4, 161, 39, 0.001, 20]],
						n = [[0, 0.17, 1.0, 1200, 340, 80, 0.001, 25], [0.07, 0.1, 0.57, 3200, 450, 280, 0.001, 35]]}
				elif n == "heart":
					r[n][-1].detail = 0.66
					r[n][-1].body = {drive = 2.2, dull = 560,
						n = [[0.055, 0.11, 1.1, 660, 120, 90, 0.013, 32], [0.218, 0.145, 1.0, 560, 160, 60, 0.009, 35]],
						t = [[0.038, 0.16, 0.91, 105, 53, 0.023, 20], [0.21, 0.28, 0.91, 118, 48, 0.015, 15]],
						m = [[0.22, 0.14, 0.19, 260, 32]]}
				elif n == "pant":
					# Mic wind is loud in the original. Keep the mouth and the air, lose the pitched bass.
					r[n][-1].onset = 0.085
					r[n][-1].body = {drive = 1.15, under = 0.6,
						v = [[0, 0.4, 0.82, 126, 81, 0.88, 0.5, 0.14]],
						n = [[0, 0.36, 0.9, 1350, 680, 360, 0.06, 5],
							[0.38, 0.32, 0.42, 1700, 3400, 510, 0.16, 3]]}
				elif n == "run":
					r[n][-1].body = {drive = 2.25, under = 0.86,
						n = [[0, 0.11, 1.1, vary(1050), 280, 120, 0.001, 41],
							[0.055, 0.09, 0.33, 4500, 850, 370, 0.008, 29]],
						t = [[0.001, 0.12, 1.15, vary(170), 61, 0.001, 32]]}
				elif n == "step":
					r[n][-1].body = boot()
				elif n in ["hit", "headshot"]:
					r[n][-1].body = strike(n == "headshot")
					r[n][-1].detail = 0.7
					r[n][-1].body.n.append([0.018, 0.068, 0.83, 3700, 750, 390, 0.005, 59])
				elif n in BREAKS:
					r[n][-1].body = fracture(n)
					r[n][-1].detail = 1.15
					r[n][-1].delay = randf_range(0.041, 0.067) if n != "slice" else 0.0
				elif n == "kill":
					# A strangled vowel, cut off by a last involuntary gasp.
					r[n][-1].delay = 0.078
					r[n][-1].body = {drive = 1.7,
						v = [[0, 0.23, 0.68, vary(149), 49, 0.41, 0.85, 0.05],
							[0.21, 0.24, 0.29, 75, 45, 0.86, 0.22, 0.05]],
						n = [[0.15, 0.14, 0.58, 3250, 800, 680, 0.018, 21]]}
					r[n][-1].detail = 1.36
				elif n in ["gore", "plop", "thud"]:
					var heavy := n == "thud"
					r[n][-1].body = {drive = 2.0, under = 0.64,
						n = [[0, 0.057, 1.0, 1450 if heavy else 5700, 510, 210, 0.001, 56],
							[vary(0.053), 0.08, 0.48, 3100, 760, 360, 0.002, 52]],
						t = [[0, 0.19 if heavy else 0.065, 0.94, vary(217), 54, 0.001, 21 if heavy else 59]]}
	Foley.voices(r)
	Foley.spreading_fire(r)
	Foley.organs(r)
	Foley.torn_body(r)
	Foley.body_shower(r)
	Foley.soldier_belts(r)
	Foley.warhead_flight(r)
	Foley.shell_weight(r)
	Foley.heap_bones(r)
	Foley.heap_feet(r)
	Foley.stray_parts(r)
	Foley.tower_friend(r)
	Foley.loose_limbs(r)
	Foley.returning_hands(r)
	Foley.fired_player(r)
	Foley.gravity_rope(r)
	Foley.painted_lid(r)
	Foley.on_the_slope(r)
	Foley.broken_corner(r)
	Foley.face_to_face(r)
	Foley.hanging_claw(r)
	Foley.brace_for_wave(r)
	Foley.bench(r)
	Foley.saw_teeth(r)
	Foley.chain_cuts(r)
	Foley.let_go(r)
	Foley.grave_earth(r)
	Foley.dress_wound(r)
	Foley.tread_stone(r)
	Foley.convict(r)
	Foley.cage_lamps(r)
	Foley.boss_gun(r)
	Foley.against_stone(r)
	Foley.executioner(r)
	Foley.upstairs(r)
	Foley.lifting_floor(r)
	Foley.raise_friends(r)
	Foley.on_steel(r)
	Foley.on_back(r)
	Foley.steel_on_flesh(r)
	Foley.brute_glove(r)
	Foley.iron_claw(r)
	Foley.windshield(r)
	Foley.generator(r)
	Foley.borrowed_fist(r)
	Foley.grafting(r)
	Foley.missed_face(r)
	Foley.sideways(r)
	Foley.at_the_brink(r)
	Foley.above_your_hand(r)
	Foley.on_the_rim(r)
	Foley.storm(r)
	Foley.empties(r)
	Foley.current_voice(r)
	Foley.bloodfall(r)
	Foley.escape(r)
	Foley.wreckage(r)
	Foley.pursuit(r)
	Foley.four_tons(r)
	Foley.zipline(r)
	Foley.storm_mast(r)
	Foley.climbing_arm(r)
	Foley.burrowing(r)
	Foley.office_fall(r)
	Foley.pressure(r)
	Foley.flying_rock(r)
	Foley.skyline(r)
	Foley.suspended_floor(r)
	Foley.brute_ride(r)
	Foley.lift_out(r)
	Foley.cemetery(r)
	Foley.on_the_wall(r)
	Foley.broken_blocks(r)
	Foley.fixtures(r)
	Foley.red_weather(r)
	Foley.power_and_wind(r)
	Foley.water_drops(r)
	Foley.swings_back(r)
	Foley.failing_floor(r)
	Foley.hangman(r)
	Foley.oil_rig(r)
	Foley.recover_chains(r)
	Foley.mirror_balls(r)
	Foley.gun_rag(r)
	Foley.brute_drag(r)
	Foley.on_contact(r)
	Foley.paper(r)
	Foley.left_alone(r)
	Foley.fading_kicks(r)
	Foley.after_death(r)
	Foley.fights_hand(r)
	Foley.wager(r)
	Foley.the_train(r)
	Foley.breakaway(r)
	Foley.needlework(r)
	Foley.the_collector(r)
	Foley.chambers(r)
	Foley.yew_tree(r)
	Foley.speech_cues(r)
	Foley.downhill_sled(r)
	Foley.spade_lesson(r)
	Foley.doll_sounds(r)
	Foley.trapped_voice(r)
	Foley.show_sounds(r)
	Foley.loose_sounds(r)
	Foley.soul_sounds(r)
	Foley.rodeo_sounds(r)
	Foley.giant_sounds(r)
	Foley.wrist_sounds(r)
	Foley.hose_sounds(r)
	Foley.glutton_sounds(r)
	Foley.sail_sounds(r)
	Foley.hoist_sounds(r)
	Foley.teeth_sounds(r)
	Foley.flag_sounds(r)
	Foley.ropes_sounds(r)
	Foley.claw_sounds(r)
	Foley.falling(r)
	Foley.dragged(r)
	Foley.guns(r)
	Foley.deathbell(r)
	Foley.bells(r)
	Foley.rush(r)
	Foley.throat_grip(r)
	Foley.haul(r)
	Foley.box(r)
	Foley.traps(r)
	Foley.stone_hand(r)
	Foley.last_diesel(r)
	Foley.black_room(r)
	Foley.vigil(r)
	Foley.contact(r)
	Foley.company(r)
	Foley.awakening(r)
	Foley.attacks(r)
	Foley.shockwave(r)
	Foley.armor(r)
	Foley.summon(r)
	Foley.market(r)
	Foley.smith(r)
	Foley.offshore(r)
	Foley.inside(r)
	Foley.tower(r)
	Foley.flight(r)
	Foley.abyss(r)
	Foley.giants(r)
	Foley.maw(r)
	Foley.wings(r)
	Foley.strings(r)
	r.slide_back = many(4, Foley.pistol.bind(2))
	Foley.handling(r)
	Foley.movement(r)
	return r

static func many(count: int, make_one: Callable) -> Array:
	return range(count).map(func(_i: int) -> Dictionary: return make_one.call())

# Keep the measured crack and reflections out in front. Fill in what the mic missed at the low end.
static func gunshot(name: String) -> Dictionary:
	var spec: Array = REPORT[name]
	var hz := vary(spec[0])
	var decay: float = spec[1]
	var bolt: float = spec[2]
	var r := {under = 0.94, drive = 3.3, m = [],
		n = [[0, 0.009, 0.9, 12000, 3500, 1200, 0.00008, 320],
			[0.001, 0.085, 1.7, hz, 380, 160, 0.0003, decay]],
		t = [[0.001, 0.105, 1.2, 185, 72, 0.0007, decay * 0.8]]}
	if bolt > 0:
		r.n.append([bolt, 0.012, 0.42, 7200, 1400, 900, 0.0002, 270])
		r.m.append([bolt, 0.043, 0.36, vary(hz), 84])
	# Gas escaping at the cylinder gap, two barrels just out of time,
	# a travelling rifle crack, the rotating breech, a boxy little slide.
	match name:
		"gun_revolver":
			r.n.append([0.004, 0.089, 1.53, 6150, 740, 610, 0.00015, 57])
			r.t.append([0.009, 0.17, 1.6, 213, 54, 0.001, 27])
		"gun_sawed_off":
			r.n.append([vary(0.012), 0.16, 1.75, 3480, 380, 240, 0.0002, 32])
			r.t.append([0.013, 0.2, 1.64, vary(163), 43, 0.001, 19])
		"gun_rifle":
			r.n.append([0.005, 0.045, 1.2, 8600, 2500, 1640, 0.0001, 113])
			r.n.append([0.013, 0.076, 1.23, 1100, 420, 180, 0.002, 62])
		"gun_minigun":
			r.m.append([0.011, 0.065, 0.62, vary(657), 56])
			r.t.append([0, 0.057, 1.73, 230, 59, 0.001, 75])
		"gun_smg":
			r.n.append([0.009, 0.047, 1.24, 950, 360, 120, 0.0004, 90])
			r.m.append([bolt, 0.031, 0.73, 1180, 115])
		"gun_pistol":
			r.n.append([0.003, 0.076, 1.26, 3760, 510, 425, 0.00015, 69])
			r.t.append([0.005, 0.072, 1.52, 275, 88, 0.0003, 59])
			r.n.append([bolt, 0.027, 0.68, 5750, 1300, 610, 0.0002, 145])
	return r

# A hard sole on concrete: heel, then toe, and over at once. Anything that lingers sounds wet.
static func boot() -> Dictionary:
	var toe := randf_range(0.045, 0.075)
	return {under = 0.85, drive = 1.8,
		n = [[0, 0.012, 0.9, vary(6500), 2500, 500, 0.0004, 260], [0, 0.05, 0.6, vary(1400), 500, 120, 0.001, 75],
			[toe, 0.01, 0.45, vary(5000), 2000, 500, 0.0004, 280], [toe, 0.035, 0.3, vary(1100), 400, 120, 0.001, 95]],
		t = [[0, 0.08, 1.0, vary(150), 62, 0.001, 48]]}

# Air hitting the chest, followed by successive fronts of falling pressure.
static func cataclysm() -> Dictionary:
	return {drive = 5.4,
		n = [[0, 0.094, 1.63, 11100, 1410, 360, 0.0001, 57],
			[0, 0.42, 1.78, 3800, 610, 121, 0.0003, 6.9],
			[0.018, 1.54, 1.85, 1280, 255, 86, 0.014, 2.15],
			[0.16, 2.8, 1.23, 676, 123, 54, 0.083, 1.16],
			[0.07, 5.1, 1.34, 230, 48, 28, 0.16, 0.63],
			[0.83, 5.2, 0.7, 115, 47, 25, 0.55, 0.65]],
		t = [[0, 0.16, 1.68, 501, 128, 0.0002, 21], [0, 0.46, 2.58, 170, 53, 0.001, 7],
			[0.017, 0.89, 1.61, 96, 34, 0.003, 4.4], [0.087, 1.46, 0.64, 77, 39, 0.062, 2.13]],
		echo = [[0.117, 0.21], [0.36, 0.21], [0.71, 0.15], [1.39, 0.08]]}

# An explosion: slower and lower than a gun, so the explosion is heard under a gun, then debris coming down.
static func detonation() -> Dictionary:
	# The pistol has the leading edge. The expanding gas peaks between shots, then drops fast.
	return {drive = 2.5,
		n = [[0, 0.14, 1.4, vary(910), 210, 70, 0.008, 25],
			[0.012, 0.18, 0.55, 2400, 480, 390, 0.009, 21],
			[0.045, 0.24, 0.26, 880, 240, 80, 0.018, 16]],
		t = [[0, 0.15, 1.85, vary(150), 52, 0.004, 20]]}

static func bang() -> Dictionary:
	return {rate = 32000, drive = 4.0, loud = 0.95,
		n = [
			[0, 0.03, 0.7, 7000, 2500, 500, 0.0006, 80], # the crack
			[0, 0.8, 1.3, vary(2400), 240, 70, 0.003, 5], # the roar
			[0.03, 1.55, 0.6, vary(850), 150, 60, 0.03, 2.5], # rolling
			[0.06, 1.1, 0.22, 5000, 1400, 900, 0.03, 4]], # debris
		t = [[0, 0.75, 1.2, vary(115), 33, 0.001, 5], [0, 0.22, 0.55, vary(280), 85, 0.001, 15]],
		echo = [[vary(0.17), 0.2], [vary(0.36), 0.12]]}

# A drum spinning: ticks that slow down.
static func ratchet() -> Dictionary:
	var r := {rate = 44100, drive = 1.8, loud = 0.8, n = [], m = []}
	var at := 0.0
	var gap := 0.017
	for i in 16:
		r.n.append([at, 0.008, randf_range(0.6, 1.0), vary(9000), 3500, 1600, 0.0001, 380])
		r.m.append([at, 0.02, 0.16, vary(2600), 160])
		at += gap
		gap *= 1.08
	return r

# A bullet into stone: one hard crack, a knock and a few dry crumbs. Over at once, because rubble that goes on sounds wet.
static func chip() -> Dictionary:
	var r := {drive = 2.4,
		n = [[0, 0.006, 1.2, 15000, 7000, 2500, 0.0001, 500], [0, 0.022, 0.7, vary(4200), 1500, 700, 0.0003, 190]],
		t = [[0, 0.03, 0.6, vary(520), 240, 0.0002, 130]], m = [[0, 0.03, 0.12, vary(2600), 140]]}
	var at := 0.03
	for i in randi_range(2, 4):
		r.n.append([at, 0.005, randf_range(0.23, 0.38), vary(9000), 5000, 2500, 0.0001, 600])
		at += randf_range(0.02, 0.06)
	return r

# Felt in the hands. The second contact on a headshot is teeth striking each other.
static func strike(skull: bool) -> Dictionary:
	var r := {drive = 3.2,
		n = [[0, 0.016, 1.1, 9700, 1900, 920, 0.0002, 149],
			[0.003, 0.08, 1.52, vary(1810), 430, 190, 0.001, 48]],
		t = [[0, 0.09, 1.04, vary(304), 88, 0.0004, 48]]}
	if skull:
		var bite := randf_range(0.022, 0.033)
		r.n.append([bite, 0.041, 1.82, 12700, 2800, 1300, 0.0001, 93])
		r.m = [[bite, 0.082, 0.83, vary(1880), 51], [bite + 0.026, 0.09, 0.38, 3170, 47]]
		r.t.append([bite, 0.083, 0.86, 515, 137, 0.0002, 61])
	return r

# A cracked funeral bell, struck once and caught in the hand. One per killing shot,
# however many pellets or bodies, even when the target is across the roof.
static func knell() -> Dictionary:
	return {rate = 16000, loud = 0.93, drive = 2.6,
		t = [[0.093, 0.21, 1.13, 152, 43, 0.002, 19]],
		n = [[0.092, 0.115, 1.25, 2300, 380, 170, 0.001, 33], [0.117, 0.17, 0.42, 4800, 850, 450, 0.028, 16]],
		m = [[0.092, 0.49, 0.94, 317, 8], [0.098, 0.36, 0.66, 351, 11], [0.106, 0.22, 0.49, 1193, 17]]}

# Hard first break, smaller fractures spreading away, then an uneven shower.
static func fracture(n: String) -> Dictionary:
	var count: int = BREAKS[n][0]
	var length: float = BREAKS[n][1]
	var r := {drive = 2.4, m = [], n = [], t = []}
	var at := 0.0
	for i in count:
		var weight := 1.0 / sqrt(i + 1)
		r.n.append([at, 0.031, 1.5 * weight, vary(9200), 2100, 820, 0.0001, 126])
		r.t.append([at, 0.067, weight, vary(435), 114, 0.0004, 49])
		at += randf_range(0.009, 0.034)
	if n == "slice":
		r.n.append([0, 0.13, 0.78, 5300, 12300, 3800, 0.019, 22])
		r.m.append([0.008, 0.21, 0.48, vary(2380), 23])
	elif n != "crack":
		r.n.append([0.014, length, 0.91, 2790, 430, 165, 0.004, 5.4 / length])
		for i in count * 3:
			var u := randf()
			at = 0.039 + length * u
			r.n.append([at, 0.024, 0.68 - u * 0.51, vary(5200), 930, 520, 0.0002, 147])
			r.t.append([at, 0.031, 0.53 - u * 0.39, vary(780), vary(247), 0.0003, 112])
	return r

static func vary(x: float) -> float:
	return x * randf_range(0.86, 1.16)

static var workers := -1
const OPENING := ["gun_pistol", "wind", "soil", "ascend", "etch", "carve", "lid", "chisel", "step", "run", "gore", "hit", "headshot",
	"impact", "groan", "wave", "tread", "head", "casing", "rip", "kill", "rain", "nuke", "thunder"]

static func dispatch(job: Callable, count: int) -> void:
	workers = WorkerThreadPool.add_group_task(job, count, maxi(1, OS.get_processor_count() - 2), true) # low priority gets a third of the threads. Two stay free for floors, torn bodies and shaders

# Makes every sound on other threads. The first sounds made are the sounds the player hears first.
static func start() -> void:
	if started:
		return
	started = true
	setup_buses()
	bank.resize(BANDS)
	dispatch(func(b: int) -> void: add_band.call_deferred(b, make_band(b)), BANDS)

static func make_all() -> void:
	var list := recipes()
	var shared := {}
	var jobs: Array[Callable] = []
	var variants: Array[Callable] = []
	for n: String in OPENING + list.keys().filter(func(n: String) -> bool: return n not in OPENING):
		var first := true
		for one: Dictionary in (list[n] if list[n] is Array else [list[n]]):
			pending += 1
			if one.has("share") and n not in OPENING:
				shared.get_or_add([one.shape, one.drive, one.voicing], []).append([n, one])
			else:
				var job := func() -> void: add.call_deferred(n, render(n, one))
				if first:
					jobs.append(job)
				else:
					variants.append(job)
			first = false
	# Get the longest shared jobs out of the queue early so no one worker
	# spends the last half second doing all the swings and mechanical parts.
	var groups := shared.values()
	groups.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	for group: Array in groups:
		jobs.append(render_takes.bind(group))
	jobs.append_array(variants)
	dispatch(func(i: int) -> void: jobs[i].call(), jobs.size())

# Several workers enter the functions below for the first time together. Keep the
# operands typed so the VM never has to patch the same operator on two threads.
static func render(n: String, r: Dictionary) -> AudioStreamWAV:
	if r.has("alarm_sweeps"):
		return finish(Foley.car_alarm(r.alarm_sweeps, 22050), 22050, 0.9)
	if r.has("barrels"):
		return finish(Foley.barrels(22050), 22050, 0.94, true)
	if r.has("airframe"):
		var cry := Foley.airframe(22050)
		wrap_audio(cry, 22050)
		return finish(cry, 22050, 0.94, true)
	if r.has("machine"):
		return finish(Foley.machine(r.machine, 16000), 16000, 0.93, true)
	if not r.has("shape"):
		return make(r)
	var loops := n in ["wind", "rain", "firefront", "beam", "gears"]
	var stop := INF
	if r.has("body"):
		var body: Dictionary = r.body
		if not body.has("under"):
			stop = length_of(body)
	var surface := rebuild(r, loops, stop)
	return perform(r, surface[0], surface[1], loops)

# One worker rebuilds the shared surface just once, up to the longest use.
# The takes' different movements, voices and resonances are all performed separately.
static func render_takes(group: Array) -> void:
	var stop := 0.0
	for pair: Array in group:
		stop = maxf(stop, length_of(pair[1].body))
	var surface := rebuild(group[0][1], false, stop)
	for pair: Array in group:
		add.call_deferred(pair[0], perform(pair[1], surface[0], surface[1], false))

static func together(names: Array) -> AudioStreamSynchronized:
	for n: String in names:
		if n not in all:
			return null
	var mix := AudioStreamSynchronized.new()
	mix.stream_count = names.size()
	for k in names.size():
		mix.set_sync_stream(k, all[names[k]][0])
		mix.set_sync_stream_volume(k, -80.0)
	return mix

static func pick(n: String) -> AudioStreamWAV:
	var fresh: Array = all[n].filter(func(w: AudioStreamWAV) -> bool: return w != last.get(n))
	last[n] = fresh.pick_random() if fresh else all[n][0]
	return last[n]

static func add(n: String, sound: AudioStreamWAV) -> void:
	all.get_or_add(n, []).append(sound)
	pending -= 1
	if pending == 0:
		WorkerThreadPool.wait_for_group_task_completion(workers)

# World gets some echo and can be muffled; the limiter keeps big fights from distorting.
const WORLD_DB := -13.0

# Shut out new arrivals and both sets of reflections with one fader.
static func vacuum(db := 0.0) -> void:
	AudioServer.set_bus_volume_db(1, WORLD_DB - db)
	AudioServer.set_bus_volume_db(5, WORLD_DB - db)

# The mixer can already be running while we build the bus layout.
static func add_bus() -> void:
	AudioServer.lock()
	AudioServer.add_bus()
	AudioServer.unlock()

# Room size, damping, speaker return, milliseconds before the first reflection.
const SKY := Vector4(0.44, 0.73, 0.009, 113)
static var place := SKY
static var shelter := 0.0
static var reflections := 1.0

# World survives a restart, so the next arena starts from the last return.
static func move_room(target: Vector4, enclosed: float, delta: float, over_wall := false) -> void:
	var gain := 0.0 if over_wall else 1.0
	if place == target and shelter == enclosed and reflections == gain:
		return
	var blend := 1.0 - exp(-delta * 8.0)
	place = target if place.is_equal_approx(target) else place.lerp(target, blend)
	shelter = move_toward(shelter, enclosed, delta * 2.0)
	reflections = move_toward(reflections, gain, delta * 5.0)
	acoustics()

static func room_wet() -> float:
	return place.z * reflections * (1.375 if headphones else 1.0)

static func acoustics() -> void:
	var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
	room.room_size = place.x
	room.damping = place.y
	room.wet = room_wet()
	room.predelay_msec = place.w
	# Across feeds Rooftop. Fade both sets of outdoor taps before the
	# shared World return, leaving the dry sound and the rear cues alone.
	var skyline: AudioEffectDelay = AudioServer.get_bus_effect(2, 0)
	var outside: AudioEffectDelay = AudioServer.get_bus_effect(4, 0)
	var open_air := reflections * (1.0 - shelter)
	var fade := linear_to_db(maxf(open_air, 0.001))
	skyline.tap1_level_db = -19 - 18 * shelter + fade
	skyline.tap2_level_db = -23 - 18 * shelter + fade
	outside.tap1_level_db = -10 - 12 * shelter + fade
	outside.tap2_level_db = -15 - 12 * shelter + fade
	for delay: AudioEffectDelay in [skyline, outside]:
		delay.tap1_active = open_air > 0
		delay.tap2_active = open_air > 0

static func setup_buses() -> void:
	add_bus()
	AudioServer.set_bus_name(1, "World")
	AudioServer.add_bus_effect(1, AudioEffectReverb.new())
	var ears := AudioEffectLowPassFilter.new()
	ears.cutoff_hz = 20000
	AudioServer.add_bus_effect(1, ears)
	# Two different paths across the street. Short sounds in your hands stay dry.
	add_bus()
	AudioServer.set_bus_name(2, "Rooftop")
	AudioServer.set_bus_send(2, "World")
	var skyline := AudioEffectDelay.new()
	skyline.tap1_delay_ms = 117
	skyline.tap1_pan = -0.72
	skyline.tap2_delay_ms = 263
	skyline.tap2_pan = 0.6
	AudioServer.add_bus_effect(2, skyline)
	add_bus()
	AudioServer.set_bus_name(3, "Behind")
	AudioServer.set_bus_send(3, "World")
	var rear := AudioEffectLowPassFilter.new()
	rear.cutoff_hz = 2600
	AudioServer.add_bus_effect(3, rear)
	behind.tap1_delay_ms = 0.42
	behind.tap1_level_db = -17
	behind.tap1_pan = -0.85
	behind.tap2_delay_ms = 0.68
	behind.tap2_level_db = -17
	behind.tap2_pan = 0.85
	behind.feedback_active = false
	AudioServer.add_bus_effect(3, behind)
	add_bus()
	AudioServer.set_bus_name(4, "Across")
	AudioServer.set_bus_send(4, "Rooftop")
	var outside := AudioEffectDelay.new()
	outside.tap1_delay_ms = 68
	outside.tap1_pan = 0.39
	outside.tap2_delay_ms = 194
	outside.tap2_pan = -0.6
	outside.feedback_active = false
	AudioServer.add_bus_effect(4, outside)
	# The scrape against your back stays close while the crowd goes dull.
	add_bus()
	AudioServer.set_bus_name(5, "Contact")
	# Share the hearing filter with World, without room echoes on the slide.
	add_bus()
	AudioServer.set_bus_name(6, "Reload")
	AudioServer.set_bus_send(6, "Contact")
	AudioServer.add_bus_effect(6, ears)
	vacuum()
	AudioServer.add_bus_effect(1, width)
	AudioServer.add_bus_effect(0, blackout)
	AudioServer.add_bus_effect(0, tone_control)
	place = SKY
	shelter = 0.0
	reflections = 1.0
	acoustics()
	output(false)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.5
	limit.release = 0.04 # let go quickly, or one bang muffles what follows
	AudioServer.add_bus_effect(0, limit)

# Work on the buses so a change also reaches things already playing.
# Keep close, centred sounds in time. Only the indirect rear field has a
# sub-millisecond offset between ears. Mono speakers get more upper bass.
static func output(phones: bool) -> void:
	headphones = phones
	width.pan_pullout = 0.93 if phones else 1.24
	width.time_pullout_ms = 0
	behind.tap1_active = phones
	behind.tap2_active = phones
	AudioServer.get_bus_effect(3, 0).cutoff_hz = 2150 if phones else 3550
	AudioServer.get_bus_effect(1, 0).wet = room_wet()
	for i in 6:
		tone_control.set_band_gain_db(i, 0.0 if phones else [-5.0, -1.5, 2.6, 0.3, 0.0, -0.6][i])

static func bus(sound: String) -> String:
	if sound in ["first_slide", "pistol_palm", "pistol_turn", "gun_down", "peg_free", "part_loose", "thread_turn", "rail_tap", "peg_back", "install", "gun_up"]:
		return "Contact"
	if sound in LATCH or sound in ["slide_back", "belt_rack", "belt_seat", "belt_drop", "mag_strike", "mag_slap", "seat_pair", "fling_mag", "flip", "hinge", "eject", "feed", "cylinder", "drum"]:
		return "Reload"
	if sound in ["glass_flaw", "glass_seal", "bell_burst", "shrink", "regrow"]:
		return "Contact"
	if sound in ["clamp", "suction", "fang", "gnaw", "gulp", "lip"]:
		return "Contact"
	if sound in ["post_grip", "post_slip", "post_lost", "soles_slide", "ankle_jolt", "boot_pull", "boot_clear"]:
		return "Contact"
	if sound in ["coat_fists", "jaw_heel", "face_in_wind", "spine_wall", "spin_away"]:
		return "Contact"
	if sound in ["collar_hook", "collar_torn", "chest_palm", "glove_skid", "bandage", "arm_shock", "ear_claws", "coat_over"]:
		return "Contact"
	if sound in ["seam_catch", "seam_strain", "seam_fails", "sleeve_free"]:
		return "Contact"
	if sound in ["raised_boot", "fist_high", "crush_glove", "acid_swells", "leg_latch", "leg_bite"]:
		return "Contact"
	if sound in ["links_taut", "palm_free", "shaft_draft", "grate_drop", "rim_slap", "rim_grind", "arm_catch", "hand_creep", "hand_skids", "next_hold", "wrist_lock", "grip_opens", "wrist_gone"]:
		return "Contact"
	if sound in ["boots_through", "skull_floor", "wall_glove", "ankle_lock", "body_drag", "boot_torn", "boot_teeth", "dig_glove", "glove_grit", "glove_off", "air_back", "over_shoulder"]:
		return "Contact"
	if sound in ["ringing", "heart", "artery_wave", "flinch", "sleeve", "forewarning", "vacancy"]: # inside your ears, still clear while the roof sounds muffled
		return "Master"
	return "Rooftop" if sound in REPORT or sound in ["round_pops", "case_bursts", "boom", "gun_tesla", "roar", "gun_slug", "gun_choke", "gun_switch", "meat", "masonry", "airburst", "repulse", "bell", "toll", "fury", "fault", "broken_bell", "abyss", "falls", "street", "wail", "choir", "silenced", "rocket", "detonate", "cannon", "launch", "core_burst", "iron_land", "gatling", "lightning", "coffin_bell", "damned", "discharge"] else "World"

# 0 is clear, 1 is nearly passed out.
static func muffle(amount: float) -> void:
	AudioServer.get_bus_effect(1, 1).cutoff_hz = 20000 * pow(0.045, amount)

static func make(r: Dictionary) -> AudioStreamWAV:
	var out := layers(r)
	if r.has("sustain"):
		wrap_audio(out, r.rate)
	return finish(out, r.rate, r.loud, r.has("sustain"))

# Overlap the two shoulders so the sound can repeat without a click or a dip.
static func wrap_audio(out: PackedFloat32Array, rate: int) -> void:
	var over := mini(rate * 2, floori(out.size() / 3.0))
	var count := out.size() - over
	for i in over:
		var u := float(i) / over
		out[i] = out[i] * sqrt(u) + out[count + i] * sqrt(1 - u)
	out.resize(count)

static func length_of(r: Dictionary) -> float:
	var length := 0.0
	for kind: String in ["n", "t", "m", "v"]:
		for l: Array in r.get(kind, []):
			length = maxf(length, float(l[0]) + float(l[1]))
	return length

static func layers(r: Dictionary) -> PackedFloat32Array:
	var rate: int = r.rate
	var dry := int(length_of(r) * rate) + 1
	var out := PackedFloat32Array()
	var echoes: Array = r.get("echo", [])
	out.resize(dry + (int(float(echoes[-1][0]) * rate) if echoes else 0) + 1)
	for l: Array in r.get("n", []): noise(out, rate, l)
	for l: Array in r.get("t", []): tone(out, rate, l)
	for l: Array in r.get("m", []): metal(out, rate, l)
	for l: Array in r.get("v", []): voice(out, rate, l, r.get("broken", false))
	var most := 0.001
	for x in out:
		most = maxf(most, absf(x))
	var drive := float(r.drive) / most
	for i in dry:
		out[i] = tanh(out[i] * drive)
	if echoes:
		var clean := out.slice(0, dry)
		var cut := 2600.0
		for e: Array in echoes:
			var a := 1 - exp(-TAU * cut / rate)
			var from := int(float(e[0]) * rate)
			var low := 0.0
			var vol: float = e[1]
			for i in dry:
				low += a * (clean[i] - low)
				out[from + i] += low * vol
			cut *= 0.55
	if r.has("dull"): # heard from far away
		var a := 1 - exp(-TAU * float(r.dull) / rate)
		var low := 0.0
		var lower := 0.0
		for i in out.size():
			low += a * (out[i] - low)
			lower += a * (low - lower)
			out[i] = lower
	return out

static func finish(out: PackedFloat32Array, rate: int, loud: float, loops := false) -> AudioStreamWAV:
	var peak := 0.001
	for x in out:
		peak = maxf(peak, absf(x))
	var data := PackedByteArray()
	data.resize(out.size() * 2)
	var gain := loud * 32000 / peak
	var fade := 0 if loops else mini(out.size() >> 3, floori(rate / 50.0))
	var end := out.size()
	for i in end - fade:
		data.encode_s16(i * 2, int(out[i] * gain))
	for i in range(end - fade, end):
		data.encode_s16(i * 2, int(out[i] * gain * (end - 1 - i) / fade))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = out.size()
	return wav

static func noise(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(float(l[0]) * rate)
	var count := int(float(l[1]) * rate)
	var ease := count * EASE
	var vol: float = l[2]
	var attack := maxf(float(l[6]) * rate, 1)
	var fall := exp(-float(l[7]) / rate) # float, or whole numbers divide to 0 and the sound never fades
	var env := vol
	var b := 1 - exp(-TAU * float(l[5]) / rate)
	var sweep := pow(float(l[4]) / float(l[3]), 1.0 / count)
	var cut: float = l[3]
	var a := 0.0
	var one := 0.0
	var two := 0.0
	var under := 0.0
	for i in count:
		if i & 31 == 0:
			a = 1 - exp(-TAU * minf(cut, rate * 0.45) / rate)
			cut *= pow(sweep, 32)
			# Filtering makes the noise quieter; make up for the loss.
			vol = 2.2 / sqrt(maxf(a, 0.01))
		one += a * (randf() * 2 - 1 - one)
		two += a * (one - two)
		under += b * (two - under)
		env *= fall
		out[from + i] += (two - under) * env * vol * minf(1, i / attack) * minf(1, (count - i) / ease)

static func tone(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(float(l[0]) * rate)
	var count := int(float(l[1]) * rate)
	var ease := count * EASE
	var env: float = l[2]
	var attack := maxf(float(l[5]) * rate, 1)
	var fall := exp(-float(l[6]) / rate)
	var phase := 0.0
	var low: float = l[4]
	var over := float(l[3]) - low
	var drop := exp(-7.0 / count) # most of the slide happens early
	for i in count:
		phase += TAU * (low + over) / rate
		over *= drop
		env *= fall
		out[from + i] += sin(phase) * env * minf(1, i / attack) * minf(1, (count - i) / ease)

static func metal(out: PackedFloat32Array, rate: int, l: Array) -> void:
	var from := int(float(l[0]) * rate)
	var count := int(float(l[1]) * rate)
	var ease := count * EASE
	for part: Array in [[1.0, 0.4, 1.0], [1.51, 0.3, 1.3], [2.33, 0.25, 1.7], [3.07, 0.15, 2.2]]:
		var step := TAU * float(l[3]) * float(part[0]) / rate
		if step > PI * 0.9:
			continue
		var env := float(l[2]) * float(part[1])
		var fall := exp(-float(l[4]) * float(part[2]) / rate)
		var phase := randf() * TAU
		for i in count:
			phase += step
			env *= fall
			out[from + i] += sin(phase) * env * minf(1, (count - i) / ease)

# A buzzing throat through three resonances of a mouth. Shaky pitch and a rattle keep the voice from sounding like a synth.
static func voice(out: PackedFloat32Array, rate: int, l: Array, broken: bool) -> void:
	var from := int(float(l[0]) * rate)
	var count := int(float(l[1]) * rate)
	var vol: float = l[2]
	var breath: float = l[5]
	var phase := 0.0
	var wobble := 0.0
	var rattle := 0.0
	var rattle_rate := randf_range(17, 31) / rate
	var hz := 0.0
	var a1 := 0.0; var a2 := 0.0; var a3 := 0.0
	var r1 := 0.0; var r2 := 0.0; var r3 := 0.0
	var x1 := 0.0; var y1 := 0.0
	var x2 := 0.0; var y2 := 0.0
	var x3 := 0.0; var y3 := 0.0
	var air := 0.0
	var catch := randf_range(0.27, 0.73)
	var pitch := randf_range(0.8, 1.1) if broken else 1.0
	var grit := 1.0
	var vowel := 1.0
	for i in count:
		var t := float(i) / count
		if i & 63 == 0:
			wobble = wobble * 0.93 + randf_range(-0.03, 0.03)
			hz = lerpf(l[3], l[4], t) * (1 + wobble + 0.05 * sin(t * 9)) / rate
			var open: float = lerpf(l[6], l[7], sin(t * PI * 0.8))
			if broken:
				# Unstable vocal folds, opening abruptly on the way up, with a
				# stop in the air column. Don't trace the same vowel on the way down.
				var gap := smoothstep(0, 0.105, absf(t - catch))
				grit = gap * (0.68 + 0.32 * sin(t * 51 + 3 * sin(t * 22)))
				hz *= pitch * (1 + 0.11 * sin(t * 39) + 0.2 * (1 - gap))
				open = lerpf(l[6], l[7], smoothstep(catch - 0.24, catch + 0.11, t))
				vowel = 0.79 + 0.13 * gap
			a1 = 2 * cos(TAU * vowel * lerpf(290, 720, open) / rate); r1 = exp(-PI * 90 / rate)
			a2 = 2 * cos(TAU * lerpf(780, 1180, open) / rate); r2 = exp(-PI * 130 / rate)
			a3 = 2 * cos(TAU * lerpf(2150, 2550, open) / rate); r3 = exp(-PI * 220 / rate)
		phase = fmod(phase + hz, 1)
		rattle = fmod(rattle + rattle_rate, 1)
		air = randf() * 2 - 1
		var buzz := phase * phase * 3 - 1 # sharper at one end, like vocal folds closing
		var source := lerpf(buzz, air, breath) * (0.55 + 0.45 * absf(rattle * 2 - 1))
		if broken:
			source = (0.55 * source + 0.45 * air) * grit
		var o1 := source * 0.09 + a1 * r1 * x1 - r1 * r1 * y1
		y1 = x1; x1 = o1
		var o2 := source * 0.08 + a2 * r2 * x2 - r2 * r2 * y2
		y2 = x2; x2 = o2
		var o3 := source * 0.08 + a3 * r3 * x3 - r3 * r3 * y3
		y3 = x3; x3 = o3
		out[from + i] += (o1 + o2 * 0.7 + o3 * 0.3) * vol * minf(1, t * 7) * minf(1, (1 - t) * 3)

# --- Rebuilding real sounds. The same steps as in test/match_sounds.mjs ---

const RATE := 32000
const BANDS := 20
const LOW := 200.0
const HIGH := 13000.0
const ROW := BANDS + 3 # characters for each moment

static var bank: Array[PackedFloat32Array] = [] # endless noise for each pitch range

static func band_hz(b: int) -> float:
	return LOW * pow(HIGH / LOW, float(b) / (BANDS - 1))

# Filter independent noise bands in parallel too. Only the main thread publishes the bands.
static var bands_ready := 0

static func make_band(b: int) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(RATE + b * 977)
	for i in x.size():
		x[i] = randf() * 2 - 1
	return even(bandpass(x, band_hz(b), RATE))

static func add_band(b: int, x: PackedFloat32Array) -> void:
	bank[b] = x
	bands_ready += 1
	if bands_ready == BANDS:
		WorkerThreadPool.wait_for_group_task_completion(workers)
		make_all()

# Twice, for steeper sides.
static func bandpass(x: PackedFloat32Array, hz: float, rate: int) -> PackedFloat32Array:
	var w := TAU * hz / rate
	var a := sin(w) / 2 / 3.2
	var a1 := -2 * cos(w) / (1 + a)
	var a2 := (1 - a) / (1 + a)
	var b0 := a / (1 + a)
	var y := x.duplicate()
	for twice in 2:
		var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
		for i in y.size():
			var now := y[i]
			var v := b0 * (now - x2) - a1 * y1 - a2 * y2
			x2 = x1; x1 = now
			y2 = y1; y1 = v
			y[i] = v
	return y

static func even(x: PackedFloat32Array) -> PackedFloat32Array:
	var sum := 1e-9
	for v in x:
		sum += v * v
	var gain := 1 / sqrt(sum / x.size())
	for i in x.size():
		x[i] *= gain
	return x

static func level(shape: String, at: int) -> float:
	var c := shape.unicode_at(at) - 48
	return pow(10, (c - 40) * 0.075) if c > 0 else 0.0

static func rebuild(r: Dictionary, loops: bool, stop: float) -> Array:
	var shape: String = r.shape
	var moments := floori(float(shape.length()) / ROW)
	var voiced := false
	for k in moments:
		voiced = voiced or shape.unicode_at(k * ROW + ROW - 1) > 48
	var rate := RATE >> 1 if voiced else RATE
	# When each moment is, in samples. Never quite the same speed twice.
	var stretch := 1.0 if loops else randf_range(0.94, 1.07)
	var fine := r.has("fine")
	var when := PackedInt32Array()
	var t := 0.0
	for k in moments:
		when.append(int(t * stretch * rate))
		if t * stretch >= stop:
			moments = k + 1
			break
		t += 0.001 if fine or t < 0.008 else 0.003 if t < 0.04 else 0.005 if voiced else 0.007 if t < 0.2 else 0.012 if t < 1 else 0.03 if t < 4 else 0.1
	var out := PackedFloat32Array()
	out.resize(when[-1])
	# The bass, and the buzz of a voice, which share the same pitch.
	var buzz := PackedFloat32Array()
	if voiced:
		buzz.resize(out.size())
	var phase := 0.0
	var tune := randf_range(0.93, 1.08)
	# Air and rolling thunder have no steady bass note.
	var rolling := r.has("rumble")
	var body_bass := r.has("body")
	var air := 0.0
	var low := 0.0
	for k in moments - 1:
		if not voiced and body_bass:
			continue # the body supplies all bass and there is no buzz to filter
		var from := k * ROW + BANDS
		var hz := tune / rate
		var hz_step := 0.0
		if voiced:
			hz_step = (30 * pow(2, (shape.unicode_at(from + ROW + 1) - 48) / 8.0) * hz - 30 * pow(2, (shape.unicode_at(from + 1) - 48) / 8.0) * hz) / (when[k + 1] - when[k])
			hz *= 30 * pow(2, (shape.unicode_at(from + 1) - 48) / 8.0)
		else: # following the measured pitch of a bang makes the bang go "boing"; bangs only slide down
			hz *= 48 + 80 * exp(-float(when[k]) / rate * 22)
		var strength: float = 0.0 if body_bass else r.get("bass", 1.41) if voiced else 0.9
		var bass := level(shape, from) * strength
		var bass_step := (level(shape, from + ROW) * strength - bass) / (when[k + 1] - when[k])
		var voice: float = sqrt(level(shape, from + 2)) * float(r.get("voicing", 1.0))
		for i in range(when[k], when[k + 1]):
			phase += hz
			hz += hz_step
			bass += bass_step
			if rolling:
				air += 0.026 * (randf_range(-1.0, 1.0) - air)
				low += 0.026 * (air - low)
				out[i] = low * 14.0 * bass
			else:
				out[i] = sin(phase * TAU) * bass
			if voiced:
				var turn := phase - floorf(phase)
				buzz[i] = lerpf((randf() * 2 - 1) * 1.7, 2.6 * (1 - turn / 0.06) if turn < 0.12 else -0.02, voice)
	var tilt := randf_range(-0.12, 0.12) # brighter or duller
	for b in BANDS:
		if band_hz(b) > rate * 0.45:
			break
		var x := even(bandpass(buzz, band_hz(b), rate)) if voiced else bank[b]
		var size := x.size()
		var j := 0 if voiced else posmod(randi(), size)
		var gain := 1 + tilt * (b - BANDS / 2.0) / (BANDS / 2.0)
		for k in moments - 1:
			var g := level(shape, k * ROW + b) * gain
			var end := level(shape, (k + 1) * ROW + b) * gain
			var count := when[k + 1] - when[k]
			if g == 0 and end == 0:
				j = posmod(j + count, size)
				continue
			var step := (end - g) / count
			for i in range(when[k], when[k + 1]):
				out[i] += x[j] * g
				g += step
				j += 1
				if j == size:
					j = 0
	if loops:
		wrap_audio(out, rate)
	var most := 0.001
	for v in out:
		most = maxf(most, absf(v))
	var drive := float(r.drive) / most
	for i in out.size():
		out[i] = tanh(out[i] * drive)
	return [out, rate]

static func perform(r: Dictionary, out: PackedFloat32Array, rate: int, loops: bool) -> AudioStreamWAV:
	if r.has("baffles"):
		Foley.baffles(out, rate)
	if r.has("body"):
		var body := layers(r.body.merged({rate = rate}, true)) # both at one speed, or the body plays too slow or too fast
		if r.body.has("under"):
			var under: float = r.body.under
			for i in mini(out.size(), body.size()):
				out[i] += body[i] * under
		else:
			var detail: float = r.get("detail", 0.4)
			for i in mini(out.size(), body.size()):
				body[i] += out[i] * detail
			out = body
	if r.has("shaft"):
		# Whole revolutions so the two ends of the loop meet.
		var turns := maxf(1, roundf(12.0 * out.size() / rate))
		var step := TAU * turns / out.size()
		for i in out.size():
			var phase := step * i
			var mesh := sin(phase * 33 + 0.47 * sin(phase * 3))
			out[i] = out[i] * 0.57 + 0.24 * sin(phase * 7) + 0.12 * sin(phase * 14) + 0.14 * mesh * (0.63 + 0.37 * cos(phase))
	if r.has("shock"):
		# The wave has already arrived. Put the peak ahead of the thunder and reflections.
		for i in mini(out.size(), rate >> 4):
			out[i] *= 1.0 + 1.48 * exp(-260.0 * i / rate)
	if r.has("rise"):
		# Sweep from slow to fast without changing the duration of the warning.
		var rise := float(r.rise)
		for i in range(out.size() - 1, 0, -1):
			var at := i * (1.0 - rise * (1.0 - float(i) / out.size()))
			out[i] = lerpf(out[int(at)], out[int(at) + 1], at - int(at))
	if r.has("delay"):
		var lead := PackedFloat32Array()
		lead.resize(int(float(r.delay) * rate))
		out = lead + out
	if r.has("onset"):
		var fade := mini(int(float(r.onset) * rate), out.size())
		for i in fade:
			out[i] *= smoothstep(0, fade, i)
	return finish(out, rate, r.loud, loops)
