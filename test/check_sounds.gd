extends "res://test/test_fps.gd"
# Run by check_sounds.mjs. Share only the rendered sounds between encounters.

const CRATE := Vector2i(10, 13)
var second_output := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scenes := PackedStringArray([""])
	var wanted := PackedStringArray()
	for arg in args:
		if arg.begins_with("--fight="):
			scenes = arg.trim_prefix("--fight=").split(",")
		elif not arg.begins_with("--"):
			wanted.append(arg)
	var sfx = load("res://game/sfx.gd")
	if not sfx or not sfx.can_instantiate():
		push_error("Cannot compile game/sfx.gd, no sound bank for recording")
		quit(1)
		return
	var layout := AudioServer.generate_bus_layout()
	var began := Time.get_ticks_msec()
	sfx.start()
	while not sfx.all or sfx.pending:
		await create_timer(0.05).timeout
	print("SOUND %d sounds ready after %d ms" % [sfx.all.size(), Time.get_ticks_msec() - began])
	print("BANK ", JSON.stringify(sfx.all.keys()))
	for n: String in sfx.all:
		for i in sfx.all[n].size():
			var wave: AudioStreamWAV = sfx.all[n][i]
			if n == "nuke":
				check_shockwave(wave, i)
			if scenes[0] == "" or n in wanted or (n == "gun_pistol" and i == 0):
				save_wave(wave, ".game/%s.%d" % [n, i])
	var first_count := scenes.size()
	if "--both" in args:
		scenes.append_array(scenes.duplicate())
	for i in scenes.size():
		second_output = i >= first_count
		print("BEGIN ", i)
		began = Time.get_ticks_msec()
		randomize() # roof and vigil seed the global generator
		var a: Node3D = load("res://game/arena.tscn").instantiate()
		a.need_mouse = false
		a.tower_seed = 552994 if scenes[i] in ["fallout", "quench"] else 1
		if scenes[i] in ["room_tile", "room_worm", "plastic"]:
			a.tower_seed = 861501
		if scenes[i] == "fixtures":
			a.tower_seed = 126785
		if scenes[i] == "room_club":
			a.tower_seed = 311
		if scenes[i] == "room_morgue":
			a.tower_seed = 11
		if scenes[i] == "room_crypt":
			a.tower_seed = 264315
		if scenes[i] in ["dentures", "leather", "feeding", "hydrant", "wrist", "borrowed", "sundries", "straw", "sled_run", "spoken", "ride_grip", "ride_duck", "innards", "pillow_hits", "miss", "duck", "plough", "spat", "ridden", "barge", "haymaker", "arm_slam", "strangle", "bare_arm", "pane", "iron_fist", "vise", "ram_brute", "staff", "staff_drop", "mill", "mill_crowd", "braced", "hull_slope", "below", "tip_over", "strays", "heel_grave", "stray_kick", "stray_stamp", "heap_run", "heap_blind", "heap_heads", "heap_arms", "heap_throw"]:
			strip(a) # the same clear lane as slips in test_fps.gd
		if scenes[i] in ["blocks", "burrow", "breach"]:
			for tower_seed in range(1, 200): # same long way round as the holes suite
				var first: Dictionary = a.Floors.generate(tower_seed, 1)
				if first.keys().filter(func(c: Vector2i) -> bool: return first[c] == "#" and first.get(c + Vector2i.LEFT) == "." and first.get(c + Vector2i.RIGHT) == ".").size() >= 8 and a.Floors.generate(tower_seed, 3).values().count("c") >= 4:
					a.tower_seed = tower_seed
					break
		if scenes[i] in ["brute_rush", "rain_blast"]:
			a.Floors.generate(a.tower_seed, 1)[CRATE] = "c" # this floor has no crates
		root.add_child(a)
		a.timer = 1e9
		await create_timer(1).timeout
		var phones := second_output or "--headphones" in args
		sfx.output(phones)
		var tape := AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, tape)
		await record_scene(a, tape, scenes[i].replace("_I", " I"), phones, "--stress" in args)
		tape.set_recording_active(false)
		await clear_scene(a, sfx, layout)
		print("END %d %.2f" % [i, (Time.get_ticks_msec() - began) / 1000.0])
		if i + 1 < scenes.size():
			sfx.setup_buses()
	quit(1 if failed else 0)

func clear_scene(a, sfx, layout: AudioBusLayout) -> void:
	paused = false
	for key in InputMap.get_actions():
		if Input.is_action_pressed(key):
			Input.action_release(key)
	for type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for player in a.find_children("*", type, true, false):
			player.stop()
	# A fight can change the cached map (the crate in brute_rush), or leave a floor being made.
	a.Floors.finish()
	a.best = 0
	a.Floors.courses.clear()
	a.Floors.made.clear()
	a.Floors.roofed.clear()
	a.Floors.picked.clear()
	a.Rig.laid.clear()
	a.free()
	for tween in get_processed_tweens():
		tween.kill()
	sfx.waking = null
	sfx.blackout.volume_db = 0.0
	sfx.last.clear()
	# Discard the recorder, limiter history and both sets of echoes. Let the mixer
	# finish the last block before another arena can make a sound.
	AudioServer.set_bus_layout(layout)
	await create_timer(0.15).timeout
	for i in 20:
		if maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)) <= -70:
			return
		await create_timer(0.05).timeout
	push_error("Master still playing after freeing the arena")
	failed = true

func save_wave(wave: AudioStreamWAV, name: String) -> void:
	if second_output and not name.ends_with("_phones"):
		name += "_phones"
	var err := wave.save_to_wav("res://reference/" + name + ".wav")
	if err != OK:
		push_error("Could not save %s.wav (%s)" % [name, error_string(err)])
		failed = true

# Check every 16-bit take even when no files were requested. The arriving
# wave must peak in the first ten milliseconds, before the echoes.
func check_shockwave(wave: AudioStreamWAV, variant: int) -> void:
	var data := wave.data
	var peak := 0
	var best := -1
	for i in range(0, data.size(), 2):
		var level := absi(data.decode_s16(i))
		if level > best:
			peak = i >> 1
			best = level
	if peak >= wave.mix_rate * 0.01:
		push_error("Late shockwave in nuke.%d at %f s" % [variant, float(peak) / wave.mix_rate])
		failed = true

func record_scene(a: Node3D, tape: AudioEffectRecord, only: String, phones: bool, stress: bool) -> void:
	a.alive = 1000
	var p = a.player
	p.god = true
	assert(a.Sfx.headphones == phones)
	# Compare the cue and the masking sound through the same output as the fight.
	if only.begins_with("solo_"):
		var sound := only.trim_prefix("solo_")
		a.set_physics_process(false)
		a.sounds.ambience.stop()
		a.sounds.still_city()
		await create_timer(0.3).timeout
		tape.set_recording_active(true)
		var voice = a.play(sound, null)
		assert(voice, "Missing sound " + sound)
		await create_timer(1.2).timeout
		tape.set_recording_active(false)
		save_wave(tape.get_recording(), only)
		return
	var captured := false
	var reloads := ["pistol", "sawed_off", "revolver", "rifle", "pair"]
	if only in ["reload_belt", "reload_tape", "reload_smg", "reload_minigun", "reload_nail_gun", "reload_tesla", "reload_gravity", "reload_freeze"]:
		reloads.append(only.trim_prefix("reload_"))
	for gun: String in reloads:
		if only and only != "reload_" + gun:
			continue
		var id: String = "pistol" if gun in ["pair", "belt"] else "smg" if gun == "tape" else gun
		p.guns.assign([a.Guns.make(id, int(gun == "pair"), "tape" if gun == "tape" else "")])
		if gun == "belt":
			p.holds.take("club", p)
		p.loadout.equip(0)
		p.weapon().ammo = 1
		await create_timer(0.5).timeout
		tape.set_recording_active(true)
		p.click = 0.08
		await create_timer(p.weapon().stats.reload * (p.one.LONGER if gun == "belt" else 1.0) + 0.7).timeout
		tape.set_recording_active(false)
		save_wave(tape.get_recording(), "reload_" + gun)
		captured = true
		assert(p.weapon().ammo == p.weapon().stats.mag)
		if gun == "belt":
			assert(a.heard.slide_back < a.heard.belt_rack)
		if gun == "tape":
			assert("flip" in a.heard)
		if gun in ["pistol", "smg", "rifle", "tape"]:
			assert("slide_back" in a.heard and "rack" in a.heard and a.heard.slide_back < a.heard.rack, str(a.heard.keys()))
	p.endless = true
	for g: String in ["nail_gun", "freeze", "pistol", "pistol I", "pistol II", "minigun", "sawed_off", "revolver", "rifle", "smg", "tesla", "gravity", "scythe"]:
		if only and only != g:
			continue
		if g == "scythe":
			a.go_to_floor(1)
			a.timer = 1e9
			a.alive = 1000
			p.health = 50
			await create_timer(0.4).timeout
		p.guns.assign([a.Guns.make(g.get_slice(" ", 0), 2 if "II" in g else 1 if " I" in g else 0)])
		p.loadout.equip(0)
		var peaks: Array[float] = []
		var most := 0
		tape.set_recording_active(true)
		Input.action_press("shoot")
		for k in 50:
			if k == 29:
				if g == "smg":
					a.power_up("double")
				elif g == "rifle":
					a.play("heal")
			if get_node_count_in_group("enemies") < 6:
				a.spawn_enemy("walker")
				var e = get_nodes_in_group("enemies")[-1]
				e.rising = 0.0
				e.position = p.position + Vector3(randf_range(-1.5, 1.5), 0, -2.3 if g == "scythe" else -4)
			var to: Vector3 = get_first_node_in_group("enemies").position + Vector3.UP * [0.9, 1.45][k % 2] - p.camera.global_position
			p.rotation.y = atan2(-to.x, -to.z)
			p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			if not p.weapon().stats.has("auto") and not stress:
				p.click = 0.08
			elif stress and k % (2 if " I" in g else 6) == 0 and not p.weapon().stats.has("auto"):
				p.reloading = 0
				p.shots.shoot(p.weapon())
			await create_timer(0.05).timeout
			most = maxi(most, a.game.find_children("*", "AudioStreamPlayer", false, false).size() + a.game.find_children("*", "AudioStreamPlayer3D", false, false).size())
			peaks.append(maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0)))
		Input.action_release("shoot")
		p.click = 0
		if g == "scythe":
			assert("harvest" in a.heard and "slice" in a.heard and "gun_reap" in a.heard)
		await create_timer(0.7).timeout
		tape.set_recording_active(false)
		save_wave(tape.get_recording(), "fight_" + g.replace(" ", "_"))
		captured = true
		peaks.sort()
		var squashed := 0.0
		for v in peaks:
			squashed += maxf(v + 0.5, 0) / peaks.size()
		print("SOUND fight with %-9s usually %3.0f dB, at most %3.0f dB, estimated reduction %.1f dB on average, %d sounds at once" % [g, peaks[25], peaks[-1], squashed, most])
		await create_timer(0.3).timeout
	if only and not captured and only != "stairs":
		tape.set_recording_active(true)
		captured = await encounter(a, only)
		tape.set_recording_active(false)
		if captured:
			var recording := tape.get_recording()
			if only.begins_with("room_"):
				assert(recording.get_length() >= 24)
				recording.data = recording.data.slice(0, recording.mix_rate * 24 * 4)
			if only.begins_with("crowd_"):
				assert(recording.get_length() >= 30)
				recording.data = recording.data.slice(0, recording.mix_rate * 30 * 4)
			if only in ["roof", "roof_pillow", "ammo_roof"]: # the headless mixer runs a little behind the physics clock
				assert(recording.get_length() >= 60)
				recording.data = recording.data.slice(0, recording.mix_rate * 60 * 4) # stereo, 16-bit
			save_wave(recording, "fight_%s%s" % [only, "_phones" if phones else ""])
	if only and only != "stairs":
		if not captured:
			failed = true
		return
	a.go_to_floor(1)
	a.timer = 1e9
	await create_timer(2.8).timeout
	tape.set_recording_active(true)
	a.floor_cleared()
	await create_timer(3.2).timeout
	Input.action_press("forward")
	await create_timer(1.2).timeout
	Input.action_release("forward")
	await create_timer(1.0).timeout
	tape.set_recording_active(false)
	save_wave(tape.get_recording(), "stairs")


# Short, repeatable scenes with the same game and mixer as a fight. Use --fight=sprint etc.
func encounter(a, which: String) -> bool:
	var p = a.player
	var put := func(kind: String, x: float, z: float):
		var e = a.make_enemy(kind)
		e.position = p.position + Vector3(x, 0, -z)
		a.game.add_child(e)
		e.unearth()
		e.speed = 0
		e.attack = 99.0
		return e
	p.rotation.y = 0
	await create_timer(0.2).timeout
	match which:
		"self_kick", "flight_dead", "ceiling_hit", "flight_wall", "boot_row", "blade_row", "brute_stop":
			stand_at(a, p, Vector3(18, 0, 20))
			a.alive = 50
			p.guns.assign([a.Guns.make("scythe" if which == "blade_row" else "gravity")])
			p.loadout.equip(0)
			await frames(50)
			if which in ["self_kick", "flight_dead", "ceiling_hit"]:
				if which == "ceiling_hit":
					a.box(a.game, p.position + Vector3.UP * 3.7, Vector3(9, 0.4, 9), null)
				p.camera.rotation.x = -1.45
				await frames(8)
				p.shots.shoot(p.weapon())
				assert(p.flight.how == "leaps")
				await frames(12)
				if which == "flight_dead":
					a.over = true
			else:
				assert(p.flight.lifted(-1, p.position + Vector3.UP * 2.2))
				await frames(60)
				if which == "brute_stop":
					dummy(a, Vector3(18, 0, 28), "brute")
				elif which == "flight_wall":
					a.box(a.game, Vector3(18, 2, 26), Vector3(10, 4, 0.4), null)
				else:
					for n in 4:
						dummy(a, Vector3(18, 0, 23 + n * 1.6)).health = 300
				p.flight.thrown([Vector3(18, 0.95, 30)], true, Vector3(18, 1.6, 16))
			await frames(174)
			assert(p.flight.how == "")
			var expected: Dictionary = {
				"self_kick": ["sole_blast", "updraft", "slab_knee", "brace_fist", "gear_fall", "knees_up"],
				"flight_dead": ["back_sack"], "ceiling_hit": ["crown_stop"], "flight_wall": ["back_stone", "air_lost"],
				"boot_row": ["heel_row", "heel_burst"], "blade_row": ["blade_flight", "blade_tick"],
				"brute_stop": ["rib_stop", "heavy_knee"]}
			for cue: String in expected[which]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
			if which == "flight_dead":
				assert("gear_fall" not in a.heard and "knees_up" not in a.heard)
			if which == "blade_row":
				assert("heel_burst" not in a.heard)
		"rope", "rope_fails", "rope_drop", "hurled":
			stand_at(a, p, Vector3(18, 0, 20))
			a.alive = 50
			await frames(23)
			assert(p.flight.lifted(-1, p.position + Vector3(0, 3.2, -2)))
			await frames(61)
			assert("air_hook" in a.heard and p.flight.field_sound.playing)
			var rest_pitch: float = p.flight.field_sound.pitch_scale
			match which:
				"rope":
					Input.action_press("left")
					await frames(40)
					assert(p.flight.field_sound.pitch_scale > rest_pitch + 0.25)
					Input.action_release("left")
					await frames(44)
					Input.action_press("jump")
					await frames(70)
					Input.action_release("jump")
				"rope_fails":
					await frames(390)
					p.flight.shakes_loose()
				"rope_drop":
					p.flight.dropped()
				"hurled":
					p.flight.thrown([Vector3(18, 0.95, 30)], true, Vector3(18, 1.6, 13))
			await frames(141)
			assert(p.flight.how == "" and not get_node_count_in_group("playing_lift_field"))
			assert(("cord_slack" in a.heard) == (which == "rope_drop"))
			assert(("cord_snap" in a.heard) == (which in ["rope", "rope_fails"]))
			assert(("air_bolt" in a.heard and "flung_cry" in a.heard) == (which == "hurled"))
		"fist_wall", "gravity_wall", "chain_wall", "late_wall", "gravity_floor":
			stand_at(a, p, Vector3(18, 0, 16))
			a.alive = 100
			var distance: float = {"late_wall": 13.8, "chain_wall": 6.0}.get(which, 7.5)
			var at: Vector3 = p.position - p.basis.z * distance
			a.box(a.game, at + Vector3.UP * 3, Vector3(8, 6, 1), null)
			if which == "fist_wall":
				p.graft.puts_on_at_once("brute")
			var e = dummy(a, p.position - p.basis.z * 1.8)
			e.health = 100
			e.max_health = 100
			await frames(16)
			if which == "gravity_floor":
				e.throw_to([p.position - p.basis.z * 3.2], 240)
			elif which == "chain_wall":
				e.halve(Vector3.UP, Vector3.RIGHT, -p.basis.z, 200, 45.0)
			elif which == "late_wall":
				e.launch(-p.basis.z, 20)
			elif which == "fist_wall":
				Input.action_press("melee")
				await frames(2)
				Input.action_release("melee")
			else:
				e.throw_to([at + p.basis.z * 0.5 + Vector3.UP * 1.4], 240)
			var strikes := 0
			var last := -1
			for frame in 146:
				await physics_frame
				var stamp: int = a.heard.get("body_wall", -1)
				if stamp != last:
					last = stamp
					strikes += 1
					if which == "fist_wall":
						assert("fist_go" in a.heard and e.toss_time > 0 and e.health <= 0)
					elif which == "late_wall":
						assert(e.toss_time <= 0)
			if which == "gravity_floor":
				assert(strikes == 0 and "crater" in a.heard)
			else:
				assert(strikes == 1, str([strikes, a.heard.keys()]))
		"haymaker", "arm_slam", "strangle", "bare_arm":
			stand_at(a, p, Vector3(18, 0, 16))
			p.graft.puts_on_at_once("brute")
			await frames(6)
			if which == "bare_arm":
				p.graft.wear(Vector3.UP, 50.0)
				await create_timer(0.93).timeout
			for k in (2 if which == "bare_arm" else 1):
				clear(a)
				a.alive = 100
				var e = dummy(a, p.position - p.basis.z * (1.4 if which == "strangle" else 1.8))
				e.health = 100
				e.max_health = e.health
				p.stamina = 1.0
				await frames(3)
				if which == "strangle":
					Input.action_press("use")
					await frames(2)
					Input.action_release("use")
					await frames(30)
				Input.action_press("melee")
				await frames(40 if which == "arm_slam" else 2)
				Input.action_release("melee")
				await create_timer(1.4).timeout
			var checks := {haymaker = ["wind_fist", "arm_shock", "fist_stop", "fist_go"], arm_slam = ["arm_leap", "fist_floor"],
				strangle = ["throat_closes", "throat_bursts"],
				bare_arm = ["last_meat", "arm_shock", "bare_bone", "bone_splits"]}
			for cue in checks[which]:
				assert(cue in a.heard and cue not in a.Sfx.APPROACH, cue)
		"staff", "staff_drop":
			var staff = load("res://game/staff.gd")
			stand_at(a, p, Vector3(18, 0, 16))
			a.alive = 100
			a.to_spawn = 0
			staff.out_of_nothing(a, p.position - p.basis.z * 1.3 + Vector3.UP * 0.4)
			await frames(58)
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
			await frames(56)
			assert(p.holds.has("staff"))
			assert("staff_floor" in a.heard and "staff_take" in a.heard and get_first_node_in_group("playing_staff_light"))
			if which == "staff_drop":
				a.alive = 0
				p.holds.on.staff.hit()
				a.alive = 100
				await frames(28)
				Input.action_press("melee")
				await frames(33)
				Input.action_release("melee")
				await frames(68)
				assert(not p.holds.has("staff") and get_node_count_in_group("staffs") == 1)
				assert("staff_dull" in a.heard and "staff_drop" in a.heard and "staff_call" not in a.heard)
				assert(get_node_count_in_group("playing_staff_light") == 1)
				return true
			var foe = dummy(a, p.position - p.basis.z * 3.1)
			foe.health = 50000
			Input.action_press("melee")
			await frames(3)
			Input.action_release("melee")
			await frames(73)
			assert(get_first_node_in_group("playing_staff_call"))
			assert(not get_first_node_in_group("playing_staff_light"))
			await frames(98)
			assert("staff_burst" in a.heard and "staff_dark" in a.heard and not get_first_node_in_group("playing_staff_call"))
			assert(get_node_count_in_group("allies") == 3 and not p.holds.has("staff"))
			for i in 3:
				var ally = get_nodes_in_group("allies")[i]
				ally.position = foe.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.1)
				ally.attack = i * 0.21
			await frames(151)
			assert("friend_voice" in a.heard and "friend_blows" in a.heard)
			var shot = get_nodes_in_group("allies")[0]
			for i in 24:
				shot.feud.shot(1)
				if "ally_shot" in a.heard:
					break
			assert("ally_shot" in a.heard)
			await frames(55)
			for ally in get_nodes_in_group("allies"):
				ally.feud.falls()
				await frames(11)
			await frames(53)
			assert("friend_unravel" in a.heard and "friend_voice" not in a.Sfx.APPROACH)
		"graft", "wrist_free", "half_on":
			var arm = a.Graft.out_of_nothing(a, "brute", p.position - p.basis.z * 1.4 + Vector3.UP * 0.5)
			await create_timer(0.66).timeout
			p.graft.takes(arm)
			if which == "half_on":
				await frames(29)
				p.health -= 1
				await frames(46)
				assert("half_on" in a.heard and "past_elbow" not in a.heard and "first_fist" not in a.heard and not p.graft.worn())
				return true
			await create_timer(1.5).timeout
			assert(p.graft.worn())
			for cue in ["flip_arm", "catch_arm", "socket_drink", "wrist_well", "past_elbow", "socket_pop", "own_tendon", "first_fist"]:
				assert(cue in a.heard and cue not in a.Sfx.APPROACH, cue)
			if which == "wrist_free":
				Input.action_press("use")
				await frames(23)
				assert(get_first_node_in_group("playing_unseal_arm"))
				Input.action_release("use")
				await frames(15)
				assert(not get_first_node_in_group("playing_unseal_arm") and p.graft.worn())
			if which == "graft":
				p.graft.wakes = 0
				p.graft.next_twitch = 0.1
				p.graft.next_mood = 0.73
				await create_timer(4.3).timeout
				assert("own_tendon" in a.heard and "feels_gun" in a.heard and "shake_arm" in a.heard)
			Input.action_press("use")
			await create_timer(1.23).timeout
			Input.action_release("use")
			await create_timer(0.78).timeout
			assert("unseal_arm" in a.heard and not p.graft.worn())
		"miss", "duck", "plough":
			var kind: String = {"miss": "walker", "duck": "runner", "plough": "brute"}[which]
			var place := Vector3(18, 0, 14 if which == "duck" else 10 if which == "plough" else 8)
			await dodge_blow(a, p, kind, 0.15 if which == "plough" else 0.12, Vector2.UP if which == "duck" else Vector2.RIGHT, place)
			if which != "duck":
				var victim = dummy(a, place + Vector3.FORWARD * (2.8 if which == "plough" else 2.4))
				victim.health = 100
				victim.max_health = 100
			await create_timer(2.4).timeout
			var expected: Array = {"miss": ["ear_claws", "fast_feet", "wrong_chest"], "duck": ["coat_over", "diving_cry"],
				"plough": ["brute_through"]}[which]
			for cue in expected:
				assert(cue in a.heard, cue)
		"spat", "ridden":
			stand_at(a, p, Vector3(18, 0, 8))
			p.stamina = 1.0
			p.bare = 99.0
			var victim = dummy(a, Vector3(18, 0, 5.4))
			victim.max_health = 100
			victim.health = 100
			if which == "spat":
				var orb = a.Orb.new()
				orb.arena = a
				orb.position = p.position + Vector3(0, 1.25, 1.3)
				orb.aim(p.position + Vector3.UP * 1.25, 6.5)
				a.game.add_child(orb)
				await frames(2)
			else:
				var bug = a.Leech.new()
				bug.arena = a
				bug.position = Vector3(18, 0, 10.6)
				a.game.add_child(bug)
				a.alive += 1
				bug.rising = 0
				bug.attack = 0.0
				for i in 200:
					await physics_frame
					if bug.flying and bug.leaping:
						break
				await frames(4)
			p.dodge(Vector2.RIGHT)
			await create_timer(3.24).timeout
			if which == "spat":
				assert("acid_past" in a.heard and "acid_face" in a.heard)
			else:
				assert("leech_past" in a.heard and "face_trap" in a.heard and "blind_bite" in a.heard)
		"barge":
			stand_at(a, p, Vector3(18, 0, 8))
			for kind in ["walker", "brute"]:
				var e = dummy(a, p.position + Vector3.BACK, kind)
				p.bulk.runs_into(e, Vector3.FORWARD, 8)
				await create_timer(1.4).timeout
			assert("run_flat" in a.heard and "air_out" in a.heard and "meat_wall" in a.heard)
		"sleeve", "leap_back":
			var found: Array = []
			for rim: Array in rims(a):
				var test = dummy(a, rim[0])
				var good: bool = not Brink.edge(test, rim[1]).is_empty()
				test.free()
				if good:
					found = rim
					break
			var e = await on_rim(a, p, "runner", found)
			p.position = found[0] - found[1] * 0.5
			e.stagger(found[1], 6)
			assert(e.upset is Brink)
			e.upset.time = 20.0
			await create_timer(1.25).timeout
			assert("rim_heels" in a.heard)
			e.upset.grabs(p)
			await create_timer(3.86).timeout
			assert("seam_catch" in a.heard and "seam_strain" in a.heard and "seam_fails" in a.heard)
			if which == "sleeve":
				e.upset.drops_off()
				await create_timer(6.7).timeout
				assert("sleeve_free" in a.heard and "long_drop" in a.heard)
			else:
				await create_timer(2.25).timeout
				assert("rim_leap" in a.heard)
		"car_alarm":
			a.tower_seed = 541946
			a.go_to_floor(3)
			a.timer = INF
			await frames(12)
			var road = a.city.street
			var rim: Array = rims(a)[0]
			stand_at(a, p, rim[0])
			var near: Vector3 = p.position + rim[1] * 8
			var cars: Array = road.spots.filter(func(s): return s.kind == "car" and not s.hidden)
			cars.sort_custom(func(x, y): return x.at.origin.distance_squared_to(near) < y.at.origin.distance_squared_to(near))
			var car: Dictionary = cars[0]
			aim(p, car.at.origin)
			await frames(15)
			road.lands({node = null, i = car.i, to = car.at.origin, kind = "walker"})
			var calls := 0
			var heard := -1
			for i in 396:
				await physics_frame
				if i == 206:
					p.rotation.y += PI / 2
				var last := maxi(a.heard.get("car_horn", -1), a.heard.get("car_yelp", -1))
				if last != heard:
					heard = last
					calls += 1
			var at: Vector3 = road.from_below(car.at.origin)
			assert(road.at_edge(at) > road.at_edge(2 * p.position - at))
			assert("car_caves" in a.heard and "car_horn" in a.heard and "car_yelp" in a.heard)
			assert(calls == int(car.alarm * (1.2 + car.blink * 0.5)))
			car.alarm = road.RINGS + 6
			await frames(5)
			assert(car.alarm < 0 and heard == maxi(a.heard.car_horn, a.heard.car_yelp))
		"street":
			var road = a.city.street
			for kind in ["lamp", "stall", "car"]:
				var target = road.spots.filter(func(s) -> bool: return s.kind == kind and not s.hidden)[0]
				road.hits(target)
				await create_timer(1.6).timeout
			await create_timer(2).timeout
			for cue in ["pole_folds", "stall_roof", "car_caves", "car_horn"]:
				assert(cue in a.heard, cue)
		"stamp", "missed_boot", "ankle", "hammer", "drip", "vault":
			var edge = p.edge
			var rim: Array = edge.nearest()
			p.position = rim[0]
			edge.goes(rim[1], "blow")
			await create_timer(0.93).timeout
			var kind: String = {"hammer": "brute", "drip": "spitter"}.get(which, "walker")
			var e = dummy(a, edge.inside(0.21) - edge.off * 0.65, kind)
			var w = edge.Tread.new(edge, e, 0.21, kind == "walker")
			edge.above.append(w)
			for i in 460:
				await physics_frame
				if which == "drip" and w.mood == "runs":
					break
				if which == "hammer" and w.mood == "raises" and w.t > 0.53:
					edge.shuffle(1.0 if edge.holds_at(edge.HEAVE) else -1.0)
					break
				if w.mood == "lifts" and w.t > 0.31:
					if which == "missed_boot":
						edge.shuffle(1.0 if edge.holds_at(edge.HEAVE) else -1.0)
					if which == "ankle":
						edge.use()
						w.hangs_on = true
					elif which == "vault":
						edge.swings_up()
					break
			await create_timer(1.1).timeout
			match which:
				"missed_boot":
					assert("sole_stone" in a.heard and "crush_glove" not in a.heard)
				"stamp":
					assert("raised_boot" in a.heard and "crush_glove" in a.heard and "sole_stone" not in a.heard)
				"ankle":
					assert("snatch_ankle" in a.heard and "past_ear" in a.heard and "leg_latch" in a.heard)
					await create_timer(5.7).timeout
					edge.hit()
					await create_timer(0.95).timeout
					assert("leg_climb" in a.heard and "leg_bite" in a.heard and "boot_face" in a.heard)
				"hammer":
					assert("fist_high" in a.heard and "rim_quake" in a.heard and "crush_glove" not in a.heard)
					edge.use()
					await create_timer(2.1).timeout
					assert("brute_over" in a.heard)
				"drip":
					assert("acid_swells" in a.heard and "rim_acid" in a.heard)
				"vault":
					await create_timer(1.56).timeout
					assert("vault_air" in a.heard and "vault_land" in a.heard)
		"mill", "mill_crowd":
			await with(a, p, "teeth")
			a.alive = 50
			var bomb = a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.4, 9)), Vector3.ZERO)
			await frames(24)
			aim(p, bomb.position)
			p.shots.shoot(p.weapon())
			var low := INF
			var high := 0.0
			for i in 39:
				await physics_frame
				var cut = get_first_node_in_group("playing_mill_steel")
				if cut:
					low = minf(low, cut.pitch_scale)
			assert(p.caught.has(bomb) and bomb.mood == "held", str(p.caught, bomb.mood, p.position, bomb.position, a.heard.keys()))
			if which == "mill_crowd":
				for i in 10:
					put.call("walker", (i % 2 * 2 - 1) * (2.2 + i * 0.14), -3 - i * 0.51)
			for i in 167:
				await physics_frame
				assert(get_node_count_in_group("playing_mill_steel") <= 3)
				var cut = get_first_node_in_group("playing_mill_steel")
				if cut:
					high = maxf(high, cut.pitch_scale)
			assert(low < 0.89 and high > 1.32, str([low, high]))
			assert("cut_through" in a.heard and "warhead_motor" in a.heard)
			assert(not get_first_node_in_group("playing_mill_steel"))
		"blade_bomb", "blade_load", "chain_bomb", "tight_chain":
			await with(a, p, "tether")
			a.alive = 50
			p.blows.slash = 9.0
			if which == "blade_load":
				a.carriers.asked = "bomb"
				a.spawn_enemy()
				var carrier = get_nodes_in_group("enemies").back()
				carrier.rising = 0.0
				carrier.frozen = 0
				carrier.position = Vector3(18, 0, 4.9)
				carrier.ground = 0.0
				carrier.velocity = Vector3.ZERO
				carrier.set_physics_process(false)
				carrier.rotation.y = PI
				await frames(2)
				aim(p, carrier.gear.at_rest().origin)
				await frames(2)
				carrier.set_physics_process(true)
			elif which != "tight_chain":
				a.carriers.lays("bomb", Transform3D(Basis(), Vector3(18, 0.5, 5 if which == "blade_bomb" else 10)), Vector3.ZERO)
				await frames(30)
			if which in ["tight_chain", "chain_bomb"]:
				p.drawn = 9.0
				Input.action_press("aim")
				await frames(2)
				Input.action_release("aim")
				assert(p.smith.sickle != null)
				if which == "tight_chain":
					a.playing = true
					for k in 20:
						var motion := InputEventMouseMotion.new()
						motion.screen_relative = Vector2(128, 27)
						p._unhandled_input(motion)
						await physics_frame
			else:
				p.shots.shoot(p.weapon())
			await frames(103)
			if which == "tight_chain":
				assert("links_taut" in a.heard and a.heard.links_taut < a.heard.catch_chain)
			else:
				assert(("blade_chain" if which == "blade_load" else "blade_casing") in a.heard)
				assert("warhead_motor" in a.heard and "blade_hit" not in a.heard)
				assert("links_taut" not in a.heard)
		"shaft", "deck_drop":
			a.go_to_floor(3)
			a.timer = INF
			a.to_spawn = 0
			clear(a)
			await frames(8)
			a.alive = 50
			var want := "floor" if which == "shaft" else "deck"
			for spot: Vector3i in a.rig.rig.decks:
				if spot.y != 1:
					continue
				for way: Vector2i in a.Floors.WAYS:
					var out := Vector3(way.x, 0, way.y)
					var at: Vector3 = a.cell_center(spot.x, spot.z) + out * 0.5 + Vector3.UP * (a.floor_y(3) + a.Rig.HIGH)
					var ledge: Dictionary = p.edge.find(at, out)
					if not ledge or not p.edge.in_shaft(Vector2i(spot.x, spot.z) + way):
						continue
					p.position = at
					p.edge.goes(ledge, "jump")
					if p.edge.below_hand() == want:
						break
					p.edge.ends()
				if p.edge.how:
					break
			assert(p.edge.how != "", want)
			await frames(80)
			Input.action_press("dodge")
			await frames(2)
			Input.action_release("dodge")
			var shaft_wet := 0.0
			for frame in 201:
				await physics_frame
				if a.wave == 3:
					shaft_wet = maxf(shaft_wet, a.Sfx.place.z)
			if which == "shaft":
				assert(shaft_wet > 0.09, str(shaft_wet))
			assert(a.wave == (2 if which == "shaft" else 3) and "knee" in a.heard, str(a.heard.keys()))
			assert("palm_free" in a.heard and "glove_off" not in a.heard)
			assert(("ceiling_in" if which == "shaft" else "grate_drop") in a.heard, str(a.heard.keys()))
		"ledge":
			var rim: Array = p.edge.nearest()
			p.position = rim[0]
			p.edge.goes(rim[1], "blow")
			await create_timer(2.3).timeout
			assert("rim_slap" in a.heard and "rim_grind" in a.heard and "arm_catch" in a.heard)
			assert("ledge_wind" in a.heard)
			var way := 1.0 if p.edge.holds_at(p.edge.HEAVE) else -1.0
			p.edge.shuffle(way)
			await create_timer(1.2).timeout
			p.edge.grip = 0.31
			p.edge.grunt = 0.9
			await create_timer(2.45).timeout
			assert("next_hold" in a.heard and "hand_skids" in a.heard and "arm_shaking" in a.heard)
			p.edge.pull_up()
			await create_timer(2.15).timeout
			assert("knee_over" in a.heard and "safe_boots" in a.heard)
			assert(not get_first_node_in_group("playing_ledge_wind"))
		"pair_kick", "pair_wall":
			a.go_to_floor(3)
			a.timer = INF
			a.to_spawn = 0
			a.alive = 100
			await frames(15)
			var rim: Array = p.edge.nearest()
			p.position = rim[0]
			p.edge.goes(rim[1], "blow")
			await frames(51)
			var e = dummy(a, rim[0] - p.edge.off * 1.2)
			e.speed = 1.6
			for i in 480:
				if p.edge.above:
					break
				await physics_frame
			assert(p.edge.above)
			p.edge.grip = 0.0
			await frames(3)
			assert(p.last.partner != null)
			Input.action_press("forward")
			Input.action_press("use")
			for i in 180:
				if p.last.partner and p.last.partner.mood == "clings":
					break
				await physics_frame
			assert("falling_cry" in a.heard and "face_in_wind" in a.heard)
			p.rotation.y = atan2(p.last.off.x, p.last.off.z)
			p.edge.turned = 1.0
			if which == "pair_kick":
				Input.action_press("melee")
				await frames(3)
				Input.action_release("melee")
			for i in 375:
				if a.wave == 2 or a.over:
					break
				await physics_frame
			Input.action_release("forward")
			Input.action_release("use")
			assert(a.wave == 2 and not a.over)
			assert(("spine_wall" in a.heard) == (which == "pair_wall"))
			assert(("jaw_heel" in a.heard) == (which == "pair_kick"))
			assert(a.heard.falling_cry < a.heard.coat_fists and a.heard.coat_fists < a.heard.spin_away)
			assert(a.heard.spin_away < a.heard.boots_through)
			await frames(75)
			assert(not get_first_node_in_group("playing_wall_glove") and not get_first_node_in_group("playing_fall_wind"))
		"window", "plummet":
			a.go_to_floor(2)
			a.timer = INF
			a.to_spawn = 0
			a.alive = 100
			await create_timer(0.25).timeout
			var rim: Array = p.edge.nearest()
			p.position = rim[0]
			p.edge.goes(rim[1], "blow")
			await create_timer(0.87).timeout
			p.edge.grip = 0.0
			await create_timer(1.17).timeout
			if which == "window":
				p.rotation.y = atan2(p.last.off.x, p.last.off.z)
				p.edge.turned = 1.0
				Input.action_press("forward")
				Input.action_press("use")
			await create_timer(6.0).timeout
			Input.action_release("forward")
			Input.action_release("use")
			assert("fall_wind" in a.heard)
			assert(not get_first_node_in_group("playing_wall_glove") and not get_first_node_in_group("playing_fall_wind"))
			if which == "window":
				assert("boots_through" in a.heard and "skull_floor" in a.heard)
				assert(is_zero_approx(a.Sfx.blackout.volume_db))
		"dragged", "boot", "pull_free":
			a.go_to_floor(2)
			a.timer = INF
			a.to_spawn = 0
			a.alive = 100
			p.last.in_a_grave = 0.0
			p.position = a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(2)
			await create_timer(0.3).timeout
			for i in 4:
				var walker = put.call("walker", 0 if i == 0 else i - 2, 1.2 + i * 0.8)
				walker.speed = 1.6
			p.god = false
			p.safe = -1.0
			p.health = 5
			p.hurt(30, p.position - p.basis.z * 1.2)
			var struck := false
			for frame in 900:
				await physics_frame
				if which == "pull_free" and not struck and "body_drag" in a.heard and p.last.t > 2.7:
					for e in get_nodes_in_group("enemies"):
						a.slay(e)
					struck = true
				if which == "boot" and not struck and p.last.lead() and p.last.t > 2.7:
					p.last.kick()
					struck = true
				if p.edge.how or not p.down:
					break
			await create_timer(0.7).timeout
			assert("ankle_lock" in a.heard and "body_drag" in a.heard, str(a.heard.keys()))
			if which == "dragged":
				assert("coat_release" in a.heard and "glove_off" not in a.heard and "air_lost" in a.heard)
			if which == "pull_free":
				assert(not p.down and "air_back" in a.heard and "rush_out" in a.heard, str(a.heard.keys()))
		"roof", "roof_pillow", "ammo_roof":
			var quiet := which == "roof_pillow"
			# A minute on floor four. Stage the entrances in the open stairwell, let the zombies hunt and fight.
			seed(4)
			a.go_to_floor(4)
			if a.goal: # End the blackout before staging the entrances.
				a.goal.finish(true)
				a.goal.set_physics_process(false)
			a.timer = 1e9
			p.position = a.stairs_foot() + Vector3(0, -1.6, 5)
			p.guns.assign([a.Guns.make("smg", 0, "pillow") if quiet else a.Guns.make("revolver")])
			p.loadout.equip(0)
			p.endless = false
			var bells: Array[float] = []
			a.game.child_entered_tree.connect(func(child):
				if child.is_in_group("playing_knell"):
					bells.append(child.volume_db))
			var entrances := [6, 11, 13, 14, 17, 18, 18, 20, 24, 27, 28, 29, 30, 32, 35, 44]
			# Keep this take comparable when Rush changes the size of a real wave.
			a.to_spawn = entrances.size()
			var cleared := false
			# Leave extra time for a busy headless mixer. Keep exactly
			# the first 60 seconds of real audio, with no padding.
			for frame in 78 * 60:
				await physics_frame
				var second := frame / 60
				p.god = p.health <= 40
				while a.to_spawn and entrances[-a.to_spawn] == second:
					a.to_spawn -= 1
					var e = a.make_enemy("runner" if a.to_spawn in [3, 5, 7, 10] else "walker")
					e.position = a.stairs_foot() + Vector3(1.6 * (a.to_spawn % 3 - 1), -1.6, 11 if a.to_spawn % 2 else -1)
					a.game.add_child(e)
					a.alive += 1
					if second == entrances[0]:
						e.unearth()
				if which == "ammo_roof" and frame in [13 * 60, 22 * 60, 37 * 60]:
					var at: Vector3 = p.position + p.basis * Vector3(-3 if second == 13 else 2, 0.6, 4 if second == 37 else -3)
					a.carriers.lays("ammo", Transform3D(Basis(), at), Vector3.ZERO).burns()
				if frame == 42 * 60: # a fresh injury. A good run may never have needed the heart.
					p.health = mini(30, p.health)
				if frame == 5 * 60:
					assert(a.danger.level == 0 and "wave" in a.heard and "heart" not in a.heard)
				if frame == 9 * 60:
					assert(a.danger.level > 0.5 and "girder" in a.heard and "shaft_air" in a.heard)
					var behind: float = a.danger.read(a)
					p.rotation.y = PI
					var facing: float = a.danger.read(a)
					var rounds: int = p.weapon().ammo
					p.weapon().ammo = 0
					assert(behind > facing and a.danger.read(a) > facing)
					p.weapon().ammo = rounds
					p.rotation.y = 0
				if a.next and not cleared:
					print("SOUND last kill at %.2f s, health %d" % [frame / 60.0, p.health])
					cleared = true
				if frame % (5 if quiet else 9) or second < 10 or (second >= 43 and second < 49):
					continue
				var target = null
				for e in get_nodes_in_group("enemies"):
					if e.rising <= 0 and (target == null or e.position.distance_to(p.position) < target.position.distance_to(p.position)):
						target = e
				if target:
					var to: Vector3 = target.position + Vector3.UP * (0.4 if target.crawling else 1.3) - p.camera.global_position
					p.rotation.y = atan2(-to.x, -to.z)
					p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
					p.click = 0.08
			if which == "ammo_roof":
				assert("belt_crack" in a.heard)
			assert(bells and (bells.min() < a.Sfx.LEVELS.knell) == quiet, str(bells))
			assert(cleared and "rasp" in a.heard and ("gun_pillow" if quiet else "gun_revolver") in a.heard, str([a.to_spawn, a.alive, a.heard.keys()]))
			assert(not a.sounds.tension)
			assert(a.danger.level == 0 and a.heard.heart < a.heard.exhale and a.heard.exhale < a.heard.answer)
		"iron_drop", "iron_escape", "iron_tip":
			seed(812)
			a.hud.console.run("floor 4")
			a.timer = INF
			a.alive = 100
			a.hud.console.run("ride")
			await frames(390)
			assert(p.suit and p.suit.worn())
			var coffin = p.suit
			p.hook.has = which == "iron_escape"
			if which == "iron_tip":
				assert(coffin.over.to_edge())
				coffin.over.teeters(p.edge.nearest()[1], 0.0)
				await frames(65)
			else:
				a.hud.console.run("fall")
			await frames(45)
			assert(coffin.over.falls())
			if which == "iron_escape":
				Input.action_press("use")
				await frames(2)
				Input.action_release("use")
				for k in 240:
					await physics_frame
					if p.hook.mood == "opens":
						break
				Input.action_press("use")
				await frames(2)
				Input.action_release("use")
			await frames(490)
			assert(not p.suit and not a.over)
			if which == "iron_escape":
				assert("door_boot" in a.heard and "door_bolts" in a.heard and "asphalt" not in a.heard)
			else:
				assert("asphalt" in a.heard and a.heard.loose_bolt - a.heard.asphalt > 1800)
		"zip_wait", "zip_fire":
			seed(811)
			for command: String in ["floor 4", "calm", "give hook", "edge"]:
				a.hud.console.run(command)
			await frames(120)
			a.hud.console.run("fall")
			if which == "zip_fire":
				await frames(18)
				Input.action_press("use")
				await frames(2)
				Input.action_release("use")
				assert(p.hook.has and "zip_stop" in a.heard and "zip_ready" not in a.heard)
			for k in 280:
				await physics_frame
				if p.hook.can():
					break
			assert(p.hook.can() and "zip_ready" in a.heard and "zip_miss" not in a.heard)
			var glint: int = a.heard.zip_ready
			if which == "zip_wait":
				await frames(40)
				assert("zip_miss" in a.heard and a.heard.zip_miss > glint)
				for k in 90:
					await physics_frame
					if p.hook.can():
						break
				assert(p.hook.can() and a.heard.zip_ready > a.heard.zip_miss)
			await frames(9)
			Input.action_press("use")
			await frames(2)
			Input.action_release("use")
			await frames(170)
			for cue in ["zip_launch", "zip_bite", "zip_taut", "zip_lift"]:
				assert(cue in a.heard, str(a.heard.keys()))
		"mast", "mast_off":
			seed(188)
			a.hud.console.run("floor 10")
			a.timer = INF
			a.hud.console.run("bolt climber")
			var giant = a.boss
			var mast = giant.antenna
			for k in 600:
				await physics_frame
				if "ground_charge" in a.heard:
					break
			assert("ground_charge" in a.heard and is_instance_valid(mast.hum), str(a.heard.keys()))
			var start: int = a.heard.ground_charge
			if which == "mast":
				await frames(75)
				assert("mast_strike" in a.heard and "floor_arc" in a.heard and "nerve_arc" in a.heard)
				assert(a.heard.mast_strike - start > 750 and a.heard.ground_charge == start)
			else:
				await frames(12)
				giant.begin("hangs")
				giant.rest = INF
				await frames(63)
				assert("short_out" in a.heard and "mast_strike" not in a.heard)
				mast.rings(mast.tip())
				await frames(18)
				mast.wears(1.0)
				await frames(38)
				mast.rounds = mast.ROUNDS
				mast.wears(1.0)
				assert("mast_kink" in a.heard and "mast_lost" in a.heard)
			assert(not mast.hum and not mast.warning)
			await frames(110)
		"cliff_hand":
			var giant = put.call("climber", 0, 7)
			giant.hide_below()
			giant.begin("hangs")
			giant.rest = INF
			giant.here_for = -INF
			p.position = giant.spot(5, 0, 0.02)
			await frames(30)
			giant.begin("slap")
			await frames(165)
			assert("arm_wind" in a.heard and "palm_stone" in a.heard and "finger_drag" in a.heard, str(a.heard.keys()))
			assert(a.heard.arm_wind < a.heard.palm_stone and a.heard.palm_stone < a.heard.finger_drag)
			giant.begin("toss")
			await frames(24)
			var first: int = a.heard.get("wall_tug", -1)
			await frames(172)
			assert(first >= 0 and a.heard.wall_tug > first)
		"worm_pass", "worm_meal", "worm_spills":
			seed(913)
			a.tower_seed = 861501
			a.hud.console.run("worm floor")
			a.timer = INF
			a.alive = 1000
			var w = a.worm
			if which != "worm_meal":
				w.spares = 30
			a.hud.console.run("worm")
			for k in 870:
				await physics_frame
				if w.mood == "goes":
					if which == "worm_spills" and w.is_out():
						w.hurts(w.full * 2)
					if which == "worm_meal" and not w.gullet:
						var at: Vector3 = w.way.at(w.s + 1.2).origin
						if at.y > a.level.position.y:
							p.position = Vector3(at.x, a.level.position.y + 0.05, at.z)
							p.velocity = Vector3.ZERO
				if which == "worm_meal" and w.gullet and w.gullet.how == "swallowed":
					break
				if k > 60 and not w.mood and not w.asked:
					break
			assert("worm_bore" in a.heard and "worm_maw" in a.heard, str(a.heard.keys()))
			if which == "worm_meal":
				assert("whole_gulp" in a.heard)
				await frames(98)
				for k in 6:
					p.holds.hit()
					await frames(20)
				assert("inside_pulse" in a.heard and "cut_free" in a.heard)
			elif which == "worm_spills":
				assert("worm_split_worm" in a.heard)
			await frames(95)
			assert(not w.body or not w.body.get_node_or_null("motor_worm_bore") and not w.body.get_node_or_null("motor_worm_maw"))
		"bridge_hit", "bridge_fight":
			seed(71)
			a.hud.console.run("bridge")
			var span = a.goal.bridge
			await frames(744)
			assert("office_slam" in a.heard and "facade_glass" in a.heard and "office_mass" in a.heard, str(a.heard.keys()))
			if which == "bridge_fight":
				p.position = span.deep_in(5, 0, 0.3)
				await frames(180)
				span.strain(0, 0.25, span.look.pipe_at(0))
				await frames(80)
				span.strain(0, 0.53, span.look.pipe_at(0))
				await frames(95)
				span.strain(0, 0.25, span.look.pipe_at(0))
				await frames(84)
				assert("pipe_jet" in a.heard and "pipe_flash" in a.heard)
				p.position = span.middle() - span.out * 5 + Vector3.UP * 0.15
				a.hud.console.run("bridge")
				await frames(843)
				assert("office_drop" in a.heard and "tower_below" in a.heard, str(a.heard.keys()))
				assert(a.heard.tower_below - a.heard.office_drop > 4700)
				assert(not span.get_node_or_null("motor_office_mass"))
			else:
				await frames(94)
		"tower_quiet":
			seed(336)
			var s = a.sounds
			assert(not s.tension)
			put.call("walker", 0, 10)
			await frames(90)
			var drone: AudioStreamPlayer = s.tension
			assert(drone and drone.playing and drone.bus == "World around")
			var mix: AudioStreamSynchronized = drone.stream
			assert(mix.stream_count == 3 and "gasp" not in a.heard and "heart" not in a.heard)
			var base: AudioStreamWAV = mix.get_sync_stream(0)
			for k in mix.stream_count:
				var wave: AudioStreamWAV = mix.get_sync_stream(k)
				assert(wave.mix_rate == base.mix_rate and wave.loop_end == base.loop_end and wave.loop_mode == AudioStreamWAV.LOOP_FORWARD)
			var quiet := mix.get_sync_stream_volume(2)
			var bus := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(bus, "Tower check")
			AudioServer.set_bus_send(bus, "World around")
			drone.bus = "Tower check"
			var meter := AudioEffectRecord.new()
			AudioServer.add_bus_effect(bus, meter)
			meter.set_recording_active(true)
			await frames(65)
			meter.set_recording_active(false)
			var low := energy(meter.get_recording())
			for k in 6:
				put.call("walker", k * 0.4, -3)
			await frames(210)
			assert(drone == s.tension and drone.playing and mix.get_sync_stream_volume(2) > quiet + 8)
			meter.set_recording_active(true)
			await frames(70)
			meter.set_recording_active(false)
			var rise := linear_to_db(sqrt(energy(meter.get_recording()) / low))
			print("SOUND tower rise %.2f dB" % rise)
			assert(rise > 4)
			drone.bus = "World around"
			AudioServer.remove_bus(bus)
			assert("gasp" not in a.heard and "heart" not in a.heard)
			var full := drone.volume_db
			a.gloom = 1
			s.tower(1.0)
			assert(drone.volume_db < full - 40)
			a.gloom = 0
			a.rush.hush = 1
			s.tower(1.0)
			assert(drone.volume_db < full - 35)
			a.rush.hush = 0
			s.tower(1.0)
			drone.stream_paused = true
			await frames(150)
			drone.stream_paused = false
			await frames(145)
			p.health = 20
			await frames(80)
			assert("gasp" in a.heard and "heart" in a.heard)
			a.game_over()
			await frames(22)
			assert(not is_instance_valid(drone) and not s.tension)
		"pressure", "pressure_tide", "voice_pack":
			seed(114)
			var tide := which == "pressure_tide"
			a.hud.console.run("give rifle 1")
			a.hud.console.run("floor 2" if tide else "floor 8")
			p.endless = true
			if not tide:
				a.timer = INF
				a.hud.console.run("spawn walker 15" if which == "voice_pack" else "spawn walker 25")
			var peak_danger := 0.0
			var peak_hush := 0.0
			var reduction := 0.0
			for frame in 39 * 60:
				await physics_frame
				peak_danger = maxf(peak_danger, a.danger.level)
				peak_hush = maxf(peak_hush, a.rush.hush)
				var peak := maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0))
				reduction += maxf(peak + 0.5, 0) / (39 * 60)
				if frame == 240 and tide:
					a.hud.console.run("tide")
				if frame == 1620:
					a.hud.console.run("kill")
				if frame > 1619 or frame < 360 or frame % 8:
					continue
				var target = null
				for e in get_nodes_in_group("enemies"):
					if e.health > 0 and e.rising <= 0 and (not target or e.position.distance_squared_to(p.position) < target.position.distance_squared_to(p.position)):
						target = e
				if target and frame % 330 < 128:
					aim(p, target.position + Vector3.UP * 1.32)
					p.click = 0.07
			print("SOUND %s danger %.2f hush %.2f reduction %.2f dB" % [which, peak_danger, peak_hush, reduction])
			assert(peak_danger > 0.4 and "shaft_air" in a.heard and "gun_rifle" in a.heard)
			assert(peak_hush > 0.5 if tide else not a.sounds.tension or a.sounds.tension.volume_db < -55)
		"turn_voice":
			seed(113)
			var walker = put.call("walker", 0, 3)
			await frames(75)
			walker.set_physics_process(false)
			walker.position = p.position + Vector3.FORWARD * 3
			walker.rotation.y = PI
			var head: Node3D = walker.pieces[1].mesh
			var toward: Vector3 = (p.camera.global_position - head.global_position).normalized()
			assert(-head.global_basis.z.normalized().dot(toward) > 0.5, str([walker.rotation, head.global_basis, toward]))
			var same: AudioStreamWAV = a.Sfx.all.groan[0]
			var bus := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(bus, "Mouth check")
			AudioServer.set_bus_send(bus, "World enemies")
			var tape := AudioEffectRecord.new()
			AudioServer.add_bus_effect(bus, tape)
			var bright := []
			for turn in [PI, 0.0]:
				walker.rotation.y = turn
				walker.position += p.camera.global_position + Vector3.FORWARD * 3 - walker.mouth()
				await frames(12)
				tape.set_recording_active(true)
				var voice = a.sounds.play("groan", walker.mouth(), 1, 0, walker, "", same)
				assert(voice and voice.emission_angle_enabled)
				voice.bus = "Mouth check"
				voice.pitch_scale = 1
				await frames(90)
				tape.set_recording_active(false)
				var data := tape.get_recording().data
				var top := 0.0
				for i in range(4, data.size(), 4):
					top += pow(data.decode_s16(i) - data.decode_s16(i - 4), 2)
				bright.append(top)
			AudioServer.remove_bus(bus)
			var change := linear_to_db(sqrt(bright[0] / bright[1]))
			print("SOUND voice turn %.2f dB" % change)
			assert(change > 4 and change < 16, str(change))
			var other = put.call("walker", 1, 3)
			var remote = a.Coop.new(a, a.Net.new())
			remote.roll[walker.tag] = walker
			remote.hear_heard(["friend_voice", other.position, 0.7, 0.0, walker.tag])
			var sent = get_first_node_in_group("playing_friend_voice")
			assert(sent and sent.global_position.distance_to(walker.mouth()) < 0.01)
			var moving = a.play("snarl", walker.mouth(), 0.62)
			walker.rotation.y = PI
			await frames(3)
			assert(moving.global_position.distance_to(walker.mouth()) < 0.02 and -moving.global_basis.z.dot(toward) > 0.5)
			var warning = a.play("lunge", walker.mouth(), 1, 0, walker)
			assert(warning and not warning.emission_angle_enabled)
			walker.position = p.position + Vector3.BACK * 2
			await frames(2)
			assert(not moving.emission_angle_enabled)
			walker.queue_free()
			await frames(3)
			assert(is_instance_valid(moving) and moving.playing)
			await frames(45)
		"face_voice":
			seed(113)
			a.hud.console.run("floor 2")
			a.timer = INF
			a.alive = 100
			var walker = put.call("walker", 0, 3)
			await frames(110)
			var start: Vector3 = p.position
			for frame in 37 * 60:
				await physics_frame
				var angle := TAU * frame / 660.0
				if frame < 660:
					walker.rotation.y = angle
				elif frame < 1320:
					walker.rotation.y = PI - angle
				else:
					walker.rotation.y = PI if frame % 200 < 100 else 0.0
				walker.turning = 0
				aim(p, walker.mouth())
				if frame % 131 == 0:
					a.play("groan" if frame % 262 else "snarl", walker.mouth(), 0.78, 0, walker)
				if frame % 220 == 175:
					p.click = 0.07
					aim(p, start + Vector3(4, 1, -1))
			assert("groan" in a.heard and "snarl" in a.heard)
		"flyby":
			var source := Node3D.new()
			a.game.add_child(source)
			var ears: Vector3 = p.position + Vector3.UP * p.EYES
			for cue in ["quad", "rotor", "exhaust", "siren"]:
				source.position = ears + Vector3(-9, 0.3, -1.1)
				if cue == "exhaust":
					a.sounds.passing(cue, source, source.position)
				else:
					a.sounds.engine(source, cue, 1.0)
				var motor = get_first_node_in_group("playing_" + cue)
				var before := 1.0
				var after := 1.0
				for k in 42:
					source.position.x += 0.45
					if cue != "exhaust":
						a.sounds.engine(source, cue, 1.0)
					await physics_frame
					if k == 13:
						before = motor.bend
					if k == 28:
						after = motor.bend
				print("PASS ", cue, " ", before, " -> ", after)
				assert((before == 1.0 if cue == "siren" else before > 1.06) and after < 0.94)
				if cue == "rotor":
					source.position.x -= 32
					await frames(2)
					assert(is_equal_approx(motor.pitch_scale, 1.0))
					source.position.x += 1.1 # one bad snapshot
					for k in 24:
						p.rotation.y += 0.16
						source.position.x += 0.11
						await physics_frame
						assert(is_equal_approx(motor.pitch_scale, 1.0))
					p.rotation.y = 0
				if is_instance_valid(motor):
					a.hush(motor)
				await frames(24)
			source.queue_free()
			var rock = a.Boss.Boulder.new()
			rock.arena = a
			rock.from = ears + Vector3(-11, 0, -2)
			rock.position = rock.from
			rock.to = ears + Vector3(11, 0, -2)
			rock.high = 1.0
			a.game.add_child(rock)
			await frames(88)
			assert("stone_air" in a.heard and not get_first_node_in_group("playing_stone_air"))
		"airlift_skip":
			a.hud.console.run("arrive")
			await frames(17 * 60)
			assert(get_first_node_in_group("playing_line_wind"))
			a.arrival.skip()
			await frames(15)
			assert(not get_first_node_in_group("playing_line_wind"))
		"airlift":
			a.hud.console.run("arrive")
			await frames(ceili((a.Arrival.LETTERS + a.Arrival.GONE) * 60) + 12)
			for cue in ["transport", "line_grip", "line_wind", "hemp_turn", "grave_miss", "brick_air", "pistol_palm", "soldier_cuff", "first_slide"]:
				assert(cue in a.heard, cue)
			assert(not get_first_node_in_group("playing_transport") and not get_first_node_in_group("playing_line_wind"))
		"skyline":
			var fall = a.city.topple
			assert(fall.goes())
			await frames(60 * 6 + 6)
			assert("sky_fault" in a.heard and "jet_burst" in a.heard and "core_bend" in a.heard)
			p.rotation.y = atan2(fall.over.x, fall.over.z) + PI
			await frames(ceili((fall.loose - fall.t + 0.3) * 60))
			var rush = get_first_node_in_group("playing_wall_air")
			assert(rush and (rush.global_position - p.position).dot(fall.way) < 0)
			await frames(79)
			assert(is_instance_valid(rush) and (rush.global_position - p.position).dot(fall.way) > 0)
			await frames(ceili((fall.swallows - fall.t + 3) * 60))
			assert("street_wave" in a.heard and "block_crush" in a.heard and "dust_front" in a.heard)
			assert(fall.veil > 0.95 and not get_first_node_in_group("playing_wall_air"))
			assert(AudioServer.get_bus_effect(1, 1).cutoff_hz < 4700)
			await frames(60 * 3)
		"locks", "drop_slab":
			a.Floors.picked.clear()
			a.tower_seed = range(1, 99).filter(func(t: int) -> bool: return a.Floors.has_slab(t))[0]
			a.go_to_floor(8)
			a.timer = INF
			a.alive = 100
			var slab = a.slab
			if which == "locks":
				await frames(545)
				assert(slab.mood == "hangs" and "plate_lower" in a.heard and "plate_seat" in a.heard)
				for k in 2:
					for j in 3:
						slab.strain(k, 0.36, slab.chains[k].lock.global_position)
						await frames(22)
					await frames(118)
				for cue in ["pin_bite", "pin_tears", "lock_splits", "weight_creak", "lock_falls"]:
					assert(cue in a.heard, cue)
			else:
				slab.cheat(0)
				p.position = slab.safe_place() - Vector3.UP * 1.1
				for k in 8:
					put.call("walker", k - 4, 7)
				await frames(63)
				slab.cheat(3)
				var lowest := 1.0
				for k in 320:
					await physics_frame
					lowest = minf(lowest, AudioServer.playback_speed_scale)
					if slab.is_down():
						break
				assert(slab.is_down() and lowest < 0.65 and AudioServer.playback_speed_scale == 1.0)
				assert(not get_first_node_in_group("playing_plate_scream"))
				for cue in ["chain_pays", "last_pin", "plate_air", "plate_blow", "crowd_pulp", "pit_dust", "hole_ring"]:
					assert(cue in a.heard, cue)
				await frames(18)
				assert(AudioServer.get_bus_effect(1, 1).cutoff_hz < 4000)
				await frames(197)
				assert(AudioServer.get_bus_effect(1, 1).cutoff_hz > 12500)
		"ride_grip", "ride_duck", "ride_rim":
			stand_at(a, p, Vector3(18, 0, 22))
			p.rotation.y = 0
			await frames(12)
			var brute = dummy(a, p.position - Vector3.BACK * 1.7, "brute")
			brute.rotation.y = 0
			brute.speed = 1.35
			await physics_frame
			var ride = p.grabs.Ride.new(p, brute)
			ride.next_fist = 99.0
			ride.next_buck = 99.0
			await frames(45)
			if which == "ride_rim":
				var rim: Array = p.edge.nearest()
				brute.position = rim[0]
				ride.tips_over(rim[1])
				await frames(9)
				Input.action_press("jump")
				await frames(5)
				Input.action_release("jump")
				await frames(114)
				assert("rim_bellow" in a.heard and "neck_jump" in a.heard and "rim_scream" in a.heard)
			else:
				ride.next_fist = 0.0
				for i in 114:
					await physics_frame
					ride.veer_for = 1.0
					ride.veer = 1.0
					if which == "ride_duck":
						if ride.fist > 0.78:
							Input.action_press("dodge")
						else:
							Input.action_release("dodge")
				Input.action_release("dodge")
				assert("over_reach" in a.heard and ("own_skull" if which == "ride_duck" else "palm_close") in a.heard)
				ride.spurs()
				Input.action_press("forward")
				for i in 155:
					await physics_frame
					ride.veer_for = 1.0
					ride.veer = 1.0
				Input.action_release("forward")
				assert("ear_strand" in a.heard and "fist_run" in a.heard and "spur_crack" in a.heard, str(a.heard.keys()))
				if p.holds.has("ride"):
					ride.thrown()
				await frames(94)
		"bell_pull", "grave_play":
			a.wave = 0
			a.need_mouse = true # keep the grave menu open in the headless game
			a.hud.console.run("lobby 3")
			var yard = a.hud.grave.lobby
			yard.stands(true)
			await frames(168)
			assert(yard.plots.size() == 4 and yard.body.up > 0.8)
			if which == "bell_pull":
				for plot in yard.plots.values():
					plot.rings()
					await frames(57)
				yard.pulls()
				await frames(96)
				assert(yard.is_ready)
				yard.goes(true)
				await frames(80)
			else:
				var friend = yard.pretends.front()
				for kind in 3:
					yard.body.holds = kind
					yard.pelt.throws(yard.me)
					await frames(46)
				yard.pelt.flings(yard.me)
				await frames(54)
				yard.pelt.struck(friend, Vector3.FORWARD, 1, true, false)
				await frames(48)
				yard.fills(yard.me, 1.0)
				assert(yard.is_buried())
				await frames(44)
				for i in 10:
					if yard.is_buried():
						yard.digs()
					await frames(16)
				assert(not yard.is_buried())
				yard.pretends.erase(friend)
				for id in yard.pretends:
					yard.people[id].looks_at = yard.me
					yard.people[id].next = 9.0
				await frames(110)
		"swarm", "swarm_fall":
			var h = a.horde
			h.prepare()
			while not h.is_ready():
				await process_frame
			a.go_to_floor(16)
			await frames(90)
			clear(a)
			a.goal = null
			a.to_spawn = 14
			a.rush.tides = 3
			a.rush.tide = 2
			a.rush.cheat("horde")
			assert(h.is_there())
			if which == "swarm_fall":
				a.timer = 99.0 # hear the wall without the first arrivals
			var crest: Vector3 = h.crest()
			p.position = crest - h.place.out * 6 + Vector3.UP
			p.velocity = Vector3.ZERO
			p.rotation.y = atan2(-h.place.out.x, -h.place.out.z)
			await frames(400)
			assert(is_instance_valid(h.swarm))
			var mix: AudioStreamSynchronized = h.swarm.stream
			for i in [1, 2]:
				assert(mix.get_sync_stream(0).get_length() == mix.get_sync_stream(i).get_length())
			p.position = crest - h.place.out * 1.35 + Vector3.UP
			if which == "swarm_fall":
				h.swarm.queue_free() # a floor can drop playing sounds before the next update
			await frames(401)
			assert(h.ramp and is_instance_valid(h.swarm))
			for i in 3:
				h.shot(p.camera.global_position, crest, h.ramp)
				await frames(21)
			assert("swarm_hit" in a.heard)
			if which == "swarm_fall":
				h.lets_go()
			else:
				for i in 3:
					a.explode(crest + Vector3.DOWN * 1.5 + h.place.out, 4)
					await frames(33)
			assert(h.gone >= 0 and "swarm_break" in a.heard)
			await frames(430)
			assert(not h.swarm and not has_group("playing_wall_swarm"))
		"blocks", "burrow", "breach":
			await frames(90)
			var h = a.holes
			var best := []
			for cell: Vector2i in a.map:
				for to: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					if a.map[cell] == "#" and a.map.get(cell + to) == "." and a.map.get(cell - to) == "." and h.may_fall(cell):
						var path: int = a.path(a.cell_center(cell.x + to.x, cell.y + to.y), a.cell_center(cell.x - to.x, cell.y - to.y)).size()
						if not best or path > best[0]:
							best = [path, cell, to]
			assert(best and best[0] >= 7)
			var c: Vector2i = best[1]
			var way := Vector3(best[2].x, 0, best[2].y)
			var middle: Vector3 = a.cell_center(c.x, c.y) + a.level.position
			stand_at(a, p, middle + way * 2.1)
			p.rotation.y = atan2(way.x, way.z)
			p.god = true
			if which == "breach":
				a.hud.console.run("ride")
				await frames(390)
				assert(p.suit and p.suit.worn())
				p.position = middle + way * (p.suit.WIDE + 0.5)
				p.suit.ram_way = -way
				p.suit.bursts()
				await frames(180)
				assert("hull_breach" in a.heard and p.suit.through > 0)
				return true
			if which == "burrow":
				for k in 9:
					for y in [0.25, 0.75]:
						for z in [-0.25, 0.25]:
							h.hits(middle + way * (k * 0.25 - 1) + Vector3(way.z, 0, way.x) * z + Vector3.UP * y, 0.2, way)
				for k in 9:
					h.hits(middle + way * (k * 0.25 - 1) + Vector3.UP * 0.5, 0.56, way)
				await frames(54)
				assert(c in h.tunnels)
				var e = dummy(a, middle - way * 2.6)
				e.speed = e.KINDS.walker.speed
				await frames(630)
				assert("hole_knuckles" in a.heard and "hole_pull" in a.heard and "hole_spill" in a.heard)
			else:
				for i in 3:
					h.bullet(middle + way * 0.94 + Vector3.UP * 1.4, 1 << i, -way)
					await frames(43)
				assert("brick_bite" in a.heard)
				a.heard.erase("brick_bite")
				h.hits(middle + Vector3.UP * 2, 0.5)
				assert("brick_bite" in a.heard)
				await frames(48)
				h.falls(c, -way)
				await frames(135)
				assert("wall_sinks" in a.heard)
				a.go_to_floor(3)
				await frames(130)
				var crate: Vector2i = a.map.find_key("c")
				var at: Vector3 = a.cell_center(crate.x, crate.y) + a.level.position
				for d: Vector2i in a.Floors.WAYS:
					if a.map.get(crate + d) == ".":
						way = Vector3(d.x, 0, d.y)
						break
				stand_at(a, p, at + way * 2.1)
				p.rotation.y = atan2(way.x, way.z)
				a.holes.bullet(at + way * 0.65 + Vector3.UP * 0.6, 3, -way)
				await frames(42)
				a.breaks.break_crate(crate, -way)
				await frames(94)
				assert("wood_bite" in a.heard and "crate_snaps" in a.heard)
				a.holes.pit(at)
				await frames(133)
				assert("floor_void" in a.heard)
		"hinges", "plastic", "fixtures":
			a.go_to_floor(4 if which == "fixtures" else 2)
			a.timer = INF
			await frames(159)
			var s = a.shell
			assert(s)
			if which == "fixtures":
				var cell: Vector2i = s.saints.keys().front()
				var middle: Vector3 = a.cell_center(cell.x, cell.y)
				var out: Vector3 = s.saints[cell].out
				stand_at(a, p, a.level.to_global(middle + out * 2.1))
				p.rotation.y = atan2(out.x, out.z)
				s.break_saint(cell, out)
				await frames(119)
				assert("saint_glass" in a.heard)
				var hangs = a.Flutter.Hangs.new(1)
				hangs.chain(middle + Vector3.UP * 3, out, 1.6)
				a.flutter.falls(hangs.all)
				await frames(103)
				assert("links_part" in a.heard and "links_heap" in a.heard)
				var lamp := OmniLight3D.new()
				a.level.add_child(lamp)
				lamp.position = middle + Vector3.UP * 2.5
				var bulb = a.mesh_box(Vector3.ONE * 0.18, a.amber)
				lamp.add_child(bulb)
				a.clings.lamp_falls(lamp, [bulb], out)
				await frames(116)
				assert("lamp_bursts" in a.heard)
			else:
				var cell: Vector2i = s.veils.keys().front()
				var middle: Vector3 = a.level.to_global(a.cell_center(cell.x, cell.y))
				var out: Vector3 = s.veils[cell].out
				stand_at(a, p, middle - out * 1.45)
				p.rotation.y = atan2(-out.x, -out.z)
				var cue := "linen_brush" if which == "hinges" else "vinyl_brush"
				assert(s.hides(p.position, middle + out * 1.45) and cue not in a.heard)
				Input.action_press("forward")
				await frames(44)
				Input.action_release("forward")
				assert(cue in a.heard)
				await frames(158)
				assert(cue.replace("brush", "return") in a.heard)
				var point := middle + Vector3.UP * 1.5
				a.pierce(point - out, point + out)
				assert("strip_kick" in a.heard)
				await frames(38)
				s.tears_veil(cell, out)
				await frames(135)
				assert("fabric_lands" in a.heard)
				if which == "hinges":
					var door: Vector2i = s.doors.keys().filter(func(c: Vector2i) -> bool: return s.left_hanging(c) >= 0).front()
					var d: Dictionary = s.doors[door]
					stand_at(a, p, d.node.global_position - d.along * 2)
					p.rotation.y = atan2(-d.along.x, -d.along.z)
					s.sags(door, d.along)
					await frames(72)
					s.break_door(door, d.along)
					await frames(258)
					assert("hinge_strips" in a.heard and "hinge_twists" in a.heard)
					s.tears_off(d, d.along)
					await frames(86)
					assert("hinge_snaps" in a.heard)
		"blood_rain":
			var storm = a.RedRain.new()
			storm.arena = a
			storm.from = p.position + Vector3.UP * 2 - p.basis.z * 4
			a.game.add_child(storm)
			await frames(48)
			assert("blood_spout" in a.heard and "blood_skin" not in a.heard)
			await frames(170)
			assert("blood_skin" in a.heard and "blood_downpour" in a.heard)
			p.click = 0.08
			await frames(622)
			assert(not is_instance_valid(storm) and not has_group("playing_blood_downpour"))
		"light_ring":
			var ears := AudioServer.get_bus_effect(1, 1) as AudioEffectLowPassFilter
			p.health = 38
			await frames(112)
			assert("artery_wave" not in a.heard)
			p.health = 10
			await frames(98)
			assert(a.sight.sunk > 0.95 and ears.cutoff_hz < 1510)
			for i in 3:
				await frames(62)
				assert("artery_wave" in a.heard and abs(a.heard.artery_wave - a.heard.heart) < 20)
			p.click = 0.08
			await frames(64)
			p.health = p.max_health
			await frames(115)
			assert(not has_group("playing_artery_wave") and ears.cutoff_hz >= 19990)
			p.click = 0.08
			await frames(57)
		"blackout":
			a.go_to_floor(1)
			a.timer = 1e9
			a.alive = 1000
			await frames(50)
			var power = a.sounds.city_power
			assert(power and power.playing)
			var before: float = power.volume_db
			p.health = 25
			await frames(326)
			assert(a.city.stares > 0.9 and power.volume_db < before - 27)
			p.health = p.max_health
			await frames(567)
			assert(a.city.stares < 0.1 and power.volume_db > before - 6)
			a.game_over()
			await frames(23)
			assert(not is_instance_valid(power) and not a.sounds.city_power)
		"dark_breath":
			var giant = put.call("boss", 0, 4)
			a.boss = giant
			giant.set_physics_process(false)
			giant.chief.phase = 1
			await frames(123)
			var wind: float = a.sounds.ambience.volume_db
			assert(a.sounds.shadow > 0.9 and "night_lungs" in a.heard)
			p.click = 0.08
			await frames(110)
			giant.position.z -= 8
			await frames(105)
			assert(a.sounds.shadow < 0.1 and a.sounds.ambience.volume_db > wind + 15)
		"gusts":
			var at: Vector3 = a.level.to_local(p.position) + Vector3.UP * 3.2
			for material in ["loose_links", "wind_tape", "wind_rag"]:
				var hangs = a.Flutter.Hangs.new(171)
				var start: Vector3 = at - p.basis.z * 0.5
				match material:
					"loose_links": hangs.chain(start, Vector3.RIGHT, 1.3)
					"wind_tape": hangs.tape(start, Vector3.RIGHT, 1.3)
					"wind_rag": hangs.strip(start, Vector3.RIGHT, 0.34, 1.3, ["957458"])
				await hangs.hang(a.level)
				var fixture = a.level.get_child(-1)
				a.danger.quiet = 0
				a.flutter.strong = 1.3
				var nail = a.level.to_global(start)
				var pos = Vector2(nail.x, nail.z)
				var way = a.Flutter.WAY.normalized()
				a.flutter.run = pos.dot(way) + 0.73 + 4.42 * sin(pos.dot(Vector2(-way.y, way.x)) * 0.14)
				a.sounds.gust_due = 0
				a.sounds.gust(0.1)
				assert(material in a.heard)
				fixture.queue_free()
				await frames(82)
			a.stains.blood_lands(p.position + Vector3.RIGHT * 2, Vector3.LEFT, 2.1)
			await frames(133)
			assert("clot_patter" in a.heard and "clot_drips" in a.heard)
		"rain_blast", "rain_deck":
			if which == "rain_deck":
				a.go_to_floor(3)
				a.timer = INF
			else:
				a.wave = 1
			a.city.want = a.city.WEATHER.storm
			a.city.now.rain = 1.0
			await frames(115)
			var s = a.sounds
			if which == "rain_blast":
				var at: Vector3 = a.cell_center(CRATE.x, CRATE.y)
				stand_at(a, p, at - Vector3.RIGHT * 2)
				p.god = true
				assert("water_receiver" in a.heard)
				s.rain_hit(CRATE, 1.0)
				s.rain_hit(a.map.find_key("."), 1.0)
				await frames(81)
				assert("water_board" in a.heard and "water_stone" in a.heard)
				var before: float = s.rain.volume_db
				a.city.rain.blast(p.position, 4)
				await frames(14)
				assert(s.rain.volume_db < before - 19 and "rain_returns" not in a.heard)
				await frames(26)
				assert("rain_returns" in a.heard)
				await frames(89)
				a.heard.erase("rain_returns")
				a.explode(p.position + Vector3.FORWARD * 3, 4)
				await frames(133)
				assert("rain_returns" in a.heard)
			else:
				var deck: Vector3i = a.rig.rig.decks.keys().filter(func(c: Vector3i) -> bool: return c.y == 1 and a.map.get(Vector2i(c.x, c.z)) == ".").front()
				var base: Vector3 = a.cell_center(deck.x, deck.z) + a.level.position
				stand_at(a, p, base + Vector3.UP * a.Rig.HIGH)
				await frames(103)
				s.rain_hit(Vector2i(deck.x, deck.z), 1.0)
				assert("water_grate" in a.heard)
				p.position = base
				await frames(75)
				assert(a.dry > 0.95)
				a.heard.erase("water_receiver")
				await frames(160)
				assert("water_receiver" not in a.heard and "runoff" in a.heard)
		"freefall":
			a.go_to_floor(13)
			a.timer = INF
			a.alive = 100
			await frames(32)
			p.god = true
			for i in 10:
				put.call("walker", (i % 5) * 1.2 - 2.4, 2 + floorf(i / 5.0) * 1.7)
			var fall = a.freefall
			assert(fall.goes())
			await frames(120)
			var crack = get_first_node_in_group("playing_split_run")
			assert(crack and crack.global_position.distance_to(fall.struck) > 2)
			await frames(110)
			assert("slab_jolt" in a.heard and "gap_air" not in a.heard)
			await frames(119)
			assert(fall.how == "falls" and "gap_air" in a.heard and "floor_burst" in a.heard)
			assert(get_first_node_in_group("playing_shaft_roar"))
			var passes := 0
			var stamp := -1
			for frame in 60 * 21:
				if fall.how != "falls":
					break
				await physics_frame
				if a.heard.get("shaft_pass", -1) != stamp:
					passes += 1
					stamp = a.heard.shaft_pass
			await frames(185)
			assert(passes > 60 and "roof_rise" in a.heard and "roof_burst" in a.heard and "roof_settle" in a.heard)
			assert(not get_first_node_in_group("playing_shaft_roar"))
		"harpoons", "noose", "gallows":
			stand_at(a, p, Vector3(18, 0, 20))
			p.guns.assign([a.Guns.make("hangman", 0, "fuse" if which == "harpoons" else "")])
			p.loadout.equip(0)
			await frames(33)
			if which == "harpoons":
				var pair := [dummy(a, p.position + Vector3(-2.5, 0, -8)), dummy(a, p.position + Vector3(2.5, 0, -8))]
				await frames(3)
				for e in pair:
					aim(p, e.pieces[0].mesh.global_position)
					await frames(24)
					aim(p, e.pieces[0].mesh.global_position)
					Input.action_press("shoot")
					await frames(3)
					Input.action_release("shoot")
					await frames(22)
				await frames(237)
				for cue in ["gun_hangman", "line_out", "hemp_bites", "knot_turn", "two_bodies", "fuse_spits", "charred_fibre"]:
					assert(cue in a.heard, cue + str(a.heard.keys()))
			else:
				var e = dummy(a, p.position + Vector3(0, 0, -7))
				e.health = 300
				e.max_health = 300
				await frames(3)
				var post := {collider = a.level, position = p.position + Vector3(0, 3.8, -7.5), normal = Vector3.BACK}
				a.box(a.level, post.position - Vector3(0, 0, 0.12), Vector3(0.2, 0.3, 0.2), a.stone)
				var rope = a.ropes.strings([e, 1], post, 0.0)
				await frames(255)
				assert("knot_closes" in a.heard and "noose_gasp" in a.heard, str(a.heard.keys(), rope.hung, rope.going))
				if which == "gallows":
					assert("rope_kick" in a.heard)
					await frames(465)
					assert(not is_instance_valid(e) or e.health <= 0)
					var heard := [a.heard.rope_kick, a.heard.noose_gasp]
					await frames(101)
					assert(heard == [a.heard.rope_kick, a.heard.noose_gasp])
					return true
				rope.snaps()
				await frames(100)
				assert("hemp_torn" in a.heard)
		"blowout":
			a.Floors.picked.clear()
			a.tower_seed = 5
			a.go_to_floor(3)
			a.timer = INF
			a.alive = 100
			p.god = true
			await frames(65)
			var g = a.goal
			var d = a.rig.derrick
			for i in 3:
				var front: Vector3 = g.valves.fronts[i]
				stand_at(a, p, g.to_global(g.spots[i]) + front * 1.2 + Vector3.UP * 0.05)
				p.rotation.y = atan2(front.x, front.z)
				for k in g.Valves.NOTCHES:
					g.pull(i)
					await frames(roundi(180.0 / g.Valves.NOTCHES))
				await frames(26)
				assert(g.valves.shut() == i + 1)
			await frames(60 * 9)
			assert("pipe_warn" in a.heard and "oil_spit" in a.heard and "rig_warn" in a.heard)
			assert("drill_loose" in a.heard and "wheel_cry" in a.heard and "valve_stop" in a.heard)
			await frames(60 * 3)
			assert(get_first_node_in_group("playing_mast_down"))
			await frames(60 * 16)
			assert(d.gone and "beam_fold" in a.heard and "leg_shear" in a.heard)
			assert("rig_road" in a.heard and not get_first_node_in_group("playing_mast_down"))
		"take_chains":
			await hang(a)
			var c = a.crane
			var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
			stand_at(a, p, c.middle + a.level.position + Vector3(8, 0, 7))
			p.god = true
			c.strain(c.chains.find(mine), 0.2, mine.at + a.level.position + Vector3.UP)
			assert("link_strike" in a.heard)
			await frames(60)
			mine.state = "gone"
			c.breaks_off(mine)
			await frames(60 * 5)
			var link: Vector3 = c.links.at[-4] + a.level.position
			c.rattles(link + p.camera.global_position.direction_to(link) * 2, 100)
			assert("loose_ping" in a.heard)
			await frames(60)
			a.alive = 0
			a.timer = 0
			a.floor_cleared()
			await frames(60 * 10)
			assert("release_pin" in a.heard and "link_pile" in a.heard)
			await frames(60 * 24)
			for cue in ["link_cascade", "yard_drum", "swing_start", "hook_brake"]:
				assert(cue in a.heard, cue)
			assert(not get_first_node_in_group("playing_yard_drum"))
		"mirrors":
			a.Floors.picked.clear()
			a.tower_seed = 349161
			a.go_to_floor(6)
			a.alive = 100
			a.timer = INF
			await frames(60)
			a.hud.console.run("go ball")
			var club = a.shell.disco
			var b: Dictionary = club.balls[0]
			var at: Vector3 = b.ball.global_position
			stand_at(a, p, Vector3(at.x, a.level.position.y + 0.05, at.z + 1.7))
			await frames(100)
			var motor = b.ball.get_node("motor_mirror_drive")
			assert(motor.pitch_scale > 0.95)
			a.shell.cut_power(true)
			await frames(181)
			assert("mirror_dark" in a.heard and motor.pitch_scale < 0.79)
			await frames(211)
			assert(not is_instance_valid(motor))
			a.shell.cut_power(false)
			await frames(173)
			assert("mirror_lit" in a.heard and b.ball.has_node("motor_mirror_drive"))
			for k in club.HOLDS:
				a.play("gun_rifle")
				a.pierce(at - Vector3.RIGHT * 3, at + Vector3.RIGHT * 3)
				await frames(15)
			await frames(165)
			assert("mirror_chip" in a.heard and "mirror_rod" in a.heard and "mirror_burst" in a.heard)
			assert(b.ball == null)
		"rag":
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			p.position = Vector3(18, 0, 3)
			p.rotation.y = PI
			var bench = a.yard.stand("bench", "", Vector3(18, 0, 4.55), PI, 0.0)
			await frames(60)
			p.grime.blood = 0.8
			bench.use()
			await frames(40)
			for i in 50:
				aim(p, bench.to_global(Vector3(-0.1, 0.8, bench.BOARDS)))
				await physics_frame
				if bench.item == "rag":
					break
			assert(bench.item == "rag", p.holds.on.bench.says())
			p.holds.on.bench.use()
			var count := 0
			var last := -1
			for i in 240:
				await physics_frame
				if last != a.heard.get("oil_wipe", -1):
					last = a.heard.oil_wipe
					count += 1
			assert(count == 4 and p.weapon().clean == 1.0 and a.heard.steel_wipe < a.heard.steel_clean, str(count, a.heard, p.weapon().clean))
		"grave_fists":
			stand_at(a, p, Vector3(18, 0, 20))
			var r = a.rush
			r.inhale(p.position, Vector3.LEFT, Vector3.ZERO, 3.0, "crawlers", [["grave", p.position + Vector3(-1, 0, -3), Vector3.UP], ["edge", p.position + Vector3(2, 0, -4), Vector3.FORWARD]])
			await frames(167)
			r.relent()
			await frames(123)
			assert("fist_earth" in a.heard and "fist_recedes" in a.heard and "rush_knuckles" in a.heard)
		"brute_drag":
			a.go_to_floor(2)
			a.timer = INF
			a.to_spawn = 0
			clear(a)
			a.alive = 100
			p.last.in_a_grave = 0.0
			p.position = a.by_stairs(0, 6.5) + Vector3.UP * a.floor_y(2)
			await frames(45)
			p.god = false
			a.hud.console.run("die brute")
			for i in 900:
				await physics_frame
				if "haul_release" in a.heard:
					break
			await frames(120)
			for cue in ["ankle_crush", "haul_skid", "haul_lift", "haul_release"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"well_drop":
			a.Floors.picked.clear()
			a.tower_seed = 5
			a.go_to_floor(3)
			a.timer = INF
			a.to_spawn = 0
			clear(a)
			a.alive = 50
			await frames(12)
			for cell: Vector2i in a.map:
				if not p.edge.stands(cell, 0):
					continue
				for way: Vector2i in a.Floors.WAYS:
					if not a.rig.is_well(cell + way):
						continue
					var out := Vector3(way.x, 0, way.y)
					var at: Vector3 = a.cell_center(cell.x, cell.y) + out * 0.5 + Vector3.UP * a.floor_y(3)
					var ledge: Dictionary = p.edge.find(at, out)
					if ledge:
						p.position = at
						p.edge.goes(ledge, "jump")
						if p.edge.below_hand() == "well":
							break
						p.edge.ends()
				if p.edge.how:
					break
			await frames(82)
			assert(p.edge.below_hand() == "well")
			p.edge.drops()
			await frames(310)
			assert("well_fall" in a.heard and "shaft_draft" not in a.heard)
		"door_hands":
			a.go_to_floor(2)
			a.timer = INF
			a.alive = 100
			await frames(90)
			var doors: Array = a.shell.doors.values()
			for i in 2:
				var d: Dictionary = doors[i]
				p.position = d.node.global_position - d.along * 3.0 + Vector3.UP * 0.05
				p.rotation.y = atan2(-d.along.x, -d.along.z)
				p.camera.rotation = Vector3.ZERO
				p.velocity = Vector3.ZERO
				p.stamina = 1.0
				await frames(50)
				Input.action_press("forward")
				if i:
					Input.action_press("sprint")
				await frames(86)
				Input.action_release("forward")
				Input.action_release("sprint")
				await frames(58)
				assert(not d.shut)
			assert(a.heard.wood_glove < a.heard.barge)
		"crate_hand":
			a.Floors.picked.clear()
			a.tower_seed = 126785
			a.go_to_floor(4)
			a.timer = INF
			a.alive = 100
			await frames(90)
			var crates: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "c" and [-2, -1, 1, 2].all(func(k: int) -> bool: return a.map.get(c + Vector2i(k, 0)) == "."))
			p.position = a.cell_center(crates[0].x, crates[0].y) + a.level.position + Vector3(-1.5, 0.05, 0)
			p.rotation.y = -PI / 2
			p.velocity = Vector3.ZERO
			await frames(10)
			Input.action_press("forward")
			await frames(3)
			Input.action_press("jump")
			await frames(1)
			Input.action_release("jump")
			await frames(68)
			Input.action_release("forward")
			await frames(60)
			assert("crate_palm" in a.heard)
		"dust_pay":
			a.hud.earned_for = 0.0
			a.hud.crumbles(70)
			await frames(96)
			assert("money_dust" not in a.heard)
			for i in 4:
				a.play("gun_rifle")
				a.hud.crumbles(30)
				a.hud.crumbles(45)
				await frames(4)
				assert(i > 0 or "money_dust" not in a.heard)
				await frames(25)
				assert("money_dust" in a.heard)
		"paper":
			var album = a.album
			for k in 5:
				album.clock += 3
				album.take({what = "moment %d" % k, worth = 20 + k, line = "FLOOR %d" % k})
			a.game_over()
			a.hud.lie_down()
			var g = a.hud.grave
			a.need_mouse = true
			a.playing = false
			g.open("death")
			g.t = g.FALLS[1]
			await frames(301)
			assert(album.photos.size() == 6 and album.photos.all(func(photo: Dictionary) -> bool: return photo.has("spot")))
			assert(album.folder.begins_with("user://"))
			var print_at: Dictionary = album.photos[2]
			print_at.picture = ImageTexture.create_from_image(Image.create_empty(64, 40, false, Image.FORMAT_RGBA8))
			print_at.spot.use.call()
			await frames(93)
			assert(print_at.has("file"))
			for page in ["GRAPHICS", "CONTROLS"]:
				g.pages.opens(page)
				await frames(90)
			assert(g.pages.page == "CONTROLS")
			var key := InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_E
			key.physical_keycode = KEY_E
			g.pages.waits_for = "use"
			var keys = g.pages.Keys
			var previous: int = keys.now.use[0]
			assert(g.pages.hears(key))
			keys.change("use", previous)
			keys.bind_all()
			await frames(56)
		"host_gone":
			var remote = a.Coop.new(a, a.Net.new())
			a.coop = remote
			remote.net.refused = "gone"
			remote.run(0.016, false)
			assert(not a.coop and "host_gone" in a.heard and "lost_line" not in a.heard)
			await frames(127)
			remote.note(["lost"])
			assert("lost_line" in a.heard)
			await frames(124)
		"last_motion":
			stand_at(a, p, Vector3(18, 0, 12))
			for i in 6:
				var e = dummy(a, Vector3(16 + i * 0.79, 0, 7))
				e.health = 80
				e.max_health = 80
				e.launch(Vector3.RIGHT, 4)
				await frames(20 if i == 0 else 4)
				e.hurt(90)
				e.sliced = true
			await frames(300)
			assert("cramp_drag" in a.heard and "last_knock" in a.heard and a.heard.last_knock > a.heard.cramp_drag)
		"fist_push":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 12))
			p.rotation.y = 0
			p.god = true
			var e = put.call("walker", 0, 1.4)
			e.crawling = false
			e.health = 10000
			e.max_health = 10000
			await frames(30)
			p.grabs.take_throat(e)
			await frames(64)
			var arm = p.holds.on.throat
			arm.next_claw = 4.0
			arm.next_heave = 0.3
			Input.action_press("back")
			await frames(119)
			Input.action_release("back")
			await frames(15)
			assert("throat_push" in a.heard and "held_heel" in a.heard, str(a.heard.keys()))
			var last: int = a.heard.held_heel
			await frames(69)
			assert(a.heard.held_heel == last)
		"wager":
			a.tower_seed = no_derrick(a, 3)
			a.Floors.picked.clear()
			a.go_to_floor(3)
			a.to_spawn = 0
			a.timer = INF
			over_at_once(a)
			await frames(200)
			var st = get_nodes_in_group("shops").filter(func(s): return s.kind == "bet" and s.get_parent() == a.level).front()
			p.position = st.to_global(Vector3(0, 0.05, 1.5))
			p.velocity = Vector3.ZERO
			p.look_at(Vector3(st.global_position.x, p.position.y, st.global_position.z))
			a.cash = 3000
			await frames(7)
			st.use()
			var stamp := -1
			var grips := 0
			for i in 134:
				await physics_frame
				if stamp != a.heard.get("cold_grip", -1):
					stamp = a.heard.cold_grip
					grips += 1
			assert(grips == 3 and a.heard.bet_hand < stamp and a.heard.stake_down > stamp)
		"wager_clock":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 12))
			a.bets.begins("clock", a.wave)
			a.bets.on.t = a.bets.BREATH
			a.bets.on.done = 1
			a.bets.on.left = 15.5
			a.bets.hear(["won", Vector3(21, 0, 9), 0.0])
			for i in 220:
				await physics_frame
				if "wad_catch" in a.heard:
					break
			assert(a.heard.bet_risk < a.heard.wad_catch)
			assert(get_nodes_in_group("playing_wad_catch").any(func(n): return n is AudioStreamPlayer3D))
			await frames(55)
		"wager_loss", "wager_win":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 12))
			a.cash = 1000
			a.bets.begins("still", a.wave)
			a.bets.on.t = a.bets.BREATH
			await frames(99)
			assert("bet_risk" in a.heard)
			if which == "wager_win":
				a.bets.ends("won")
				await frames(236)
				assert(a.heard.wager_split < a.heard.bet_won and a.heard.bet_slabs < a.heard.wad_catch)
			else:
				await frames(280)
				assert(a.heard.lost_hand < a.heard.mock_coins and a.heard.mock_coins < a.heard.bet_lost)
		"revolver_hip":
			stand_at(a, p, Vector3(18, 0, 12))
			p.endless = false
			for fit: String in ["", "fanning"]:
				p.guns.assign([a.Guns.make("revolver", 0, fit)])
				p.loadout.equip(0)
				await frames(44)
				for aimed: bool in [false, true, false, true]:
					p.aim = float(aimed)
					assert(p.smith.fanning() == (not aimed and fit != ""))
					var since: int = a.heard.get("gun_revolver", -1)
					p.shots.shoot(p.weapon())
					assert(a.heard.get("gun_revolver", -1) > since)
					var shot = get_nodes_in_group("playing_gun_revolver").back()
					assert(is_equal_approx(shot.volume_db, a.Sfx.LEVELS.gun_revolver))
					await frames(60)
			p.weapon().ammo = 6
			Input.action_press("shoot")
			await frames(42)
			Input.action_release("shoot")
			assert(p.weapon().ammo <= 1)
			await frames(80)
		"crossing", "train_hit":
			p.god = true
			a.hud.console.run("train")
			await frames(12)
			a.timer = INF
			a.train.ends()
			a.slay_all()
			await frames(15)
			var line = a.train
			var mid: float = (line.from + line.to) * 0.5
			var z: float = line.global_position.z
			var beside := Vector3(mid, line.global_position.y + 0.05, z + 7 * signf(16 - z))
			p.position = beside
			p.rotation.y = 0 if beside.z > z else PI
			var passing := which == "crossing"
			line.comes(1 if passing else -1, -10.4 if passing else -2.15)
			if passing:
				await frames(245)
				assert("red_bell" in a.heard and "track_sings" in a.heard and "rail_gate" in a.heard)
				await frames(270)
				var call_at: int = a.heard.yard_horn
				for i in 5:
					var e = dummy(a, Vector3(mid + i * 1.5 - 3, beside.y, z))
					e.speed = 0
				await frames(85)
				assert(a.heard.yard_horn > call_at)
			else:
				p.position.z = z
			await frames(188)
			assert("heavy_train" in a.heard and "axle_pair" in a.heard and "car_whispers" in a.heard)
			assert(("cowcatcher" if passing else "train_blow") in a.heard)
			assert(not line.has_node("motor_track_sings"))
			await frames(212)
			line.ends()
			await frames(20)
			assert(not line.train.has_node("motor_heavy_train"))
		"divide":
			p.god = true
			var n := 1
			while not a.Floors.splits(a.tower_seed, n):
				n += 1
			a.go_to_floor(n)
			await frames(20)
			a.timer = INF
			a.rest.met = true
			a.rest.rose = 99
			a.slay_all()
			var r = a.rift
			for i in 600:
				if a.level.has_meta("dressed"):
					break
				await physics_frame
			var beside := Vector3(r.x0 - 0.8, 0.05, (r.from_z + r.to_z) * 0.5)
			p.position = a.level.position + beside
			p.rotation.y = -PI / 2
			await frames(10)
			r.goes()
			await frames(60 * 17)
			assert("get_clear" in a.heard and "tower_rip" in a.heard and "chasm_air" in a.heard)
			for i in 60 * 20:
				if r.gap() < 2.9:
					break
				await physics_frame
			p.position = a.level.position + beside
			await frames(3)
			p.velocity = Vector3(5, 0, 0)
			p.edge.yours()
			r.leaps()
			await frames(88)
			assert("rift_heel" in a.heard)
			r.comes_together()
			await frames(60 * 6)
			assert("wedged" in a.heard and not r.has_node("motor_chasm_air"))
		"sewing":
			a.go_to_floor(10)
			a.timer = INF
			a.to_spawn = 0
			a.boss_due = false
			a.carriers.came = true
			await frames(8)
			clear(a)
			var mid: Vector3 = a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(10)
			stand_at(a, p, mid)
			p.god = true
			var b = dummy(a, mid + Vector3.FORWARD * 7, "tailor")
			b.charge = INF
			b.attack = INF
			b.ground = mid.y
			b.chief.age = 1.0
			b.curse_in = INF
			await frames(5)
			b.does("bows")
			await frames(65)
			b.begin("curse")
			await frames(182)
			assert(p.tiny.on() and "lockstitch" in a.heard)
			p.position = b.tables[0].node.global_position + Vector3.UP * 0.02
			p.velocity = Vector3.ZERO
			b.position = p.position + Vector3.FORWARD * 1.8
			await frames(5)
			b.begin("stomp")
			await frames(143)
			assert("table_roof" in a.heard)
			p.velocity = Vector3.ZERO
			b.position = p.position + Vector3.FORWARD * 1.8
			b.begin("jar")
			for i in 180:
				if b.caught:
					break
				await physics_frame
			assert(b.caught)
			await frames(48)
			for i in 5:
				b.hit()
				await frames(12)
			assert("bell_burst" in a.heard and not b.caught)
			await frames(76)
			b.fires(b.pistols[0])
			await frames(62)
			b.tears_thread()
			await frames(87)
			assert("regrow" in a.heard and "floor_cannon" in a.heard)
		"ledger":
			a.go_to_floor(6)
			a.timer = INF
			a.to_spawn = 0
			await frames(5)
			a.cash = 2000
			p.god = true
			var debt = a.collector
			debt.calls()
			var spot: Array = debt.place()
			p.position = spot[0] + spot[1] * 4.5 + Vector3.UP * 0.05
			var knocks := 0
			var knock := -1
			for i in 60 * 21:
				await physics_frame
				if a.heard.get("lower_knock", -1) != knock:
					knock = a.heard.lower_knock
					knocks += 1
			assert(knocks == 3 and "book_heel" in a.heard)
			var c = debt.figure
			c.hurt(20)
			c.reaches_for(p.position)
			await frames(88)
			if not "entered_debt" in a.heard:
				debt.takes(c.position)
			await frames(94)
			c.turns_to("falls")
			await frames(167)
			assert("coat_falls" in a.heard)
		"chambers":
			p.god = true
			a.hud.console.run("bowels")
			await frames(20)
			a.timer = INF
			a.rest.met = true
			a.rest.rose = 99
			a.slay_all()
			var b = a.bowels
			await frames(180)
			var cell: Vector2i = b.mouths.keys().filter(func(c: Vector2i) -> bool: return not b.mouths[c].sleeps)[0]
			var m: Dictionary = b.mouths[cell]
			p.position = a.level.position + m.at + m.along * 3 + Vector3.UP * 0.05
			p.rotation.y = atan2(m.along.x, m.along.z)
			b.tells("trembles", cell, 0)
			await frames(63)
			b.tells("opens", cell, 1)
			await frames(78)
			assert("gum_smack" in a.heard and "gape_hurt" in a.heard)
			a.hud.console.run("bowels heart")
			await frames(136)
			b.stabbed(b.to_global(b.middle), 100, Vector3.LEFT)
			await frames(163)
			assert("valve_beat" in a.heard and "muscle_beat" in a.heard)
			b.stabbed(b.to_global(b.middle), b.most, Vector3.LEFT)
			await frames(60 * 9)
			assert("empty_lung" in a.heard and not b.has_node("motor_wall_lung"))
		"yew":
			var nails = a.Nails
			assert(not nails.real)
			nails.nails = 9
			nails.gain = [["FLOORS", 9]]
			nails.stones = [[6, 120, 4, "", 9, false]]
			a.need_mouse = true
			a.playing = false
			a.hud.lie_down()
			var g = a.hud.grave
			g.open("menu")
			await frames(8)
			var tree = g.yew
			tree.opens()
			await frames(216)
			tree.uses("slam")
			await frames(94)
			tree.uses("chute")
			await frames(108)
			assert(nails.has("chute") and tree.hammers.is_empty())
			tree.uses("missile")
			await frames(47)
			for i in 3:
				tree.hits()
				await frames(48)
			assert(nails.open.is_empty())
			tree.closes()
			await frames(98)
		"knacks":
			stand_at(a, p, Vector3(18, 0, 20))
			p.god = true
			p.add_perk("slam")
			p.add_perk("silence")
			p.knacks.still = 0.0
			await frames(144)
			p.shots.shoot(p.weapon())
			await frames(50)
			assert("still_blast" in a.heard)
			p.perks.erase("silence")
			p.knacks.loads()
			await frames(31)
			p.knacks.lands(12.0)
			await frames(78)
			for i in 6:
				put.call("walker", i - 2.5, 3.4)
			await frames(74)
			p.knacks.swells(put.call("walker", 0, 2.6), true)
			await frames(29)
			p.shots.shoot(p.weapon())
			await frames(135)
			assert("gas_skin" in a.heard and "heel_wave" in a.heard)
		"spoken":
			stand_at(a, p, Vector3(18, 0, 20))
			p.rotation.y = 0
			var v = TestTalk.new(a)
			v.signs.free()
			var friend = v.Speaker.new(v, 1)
			a.game.add_child(friend)
			var e = dummy(a, p.position + Vector3(0, 0, -8))
			e.sees = false
			e.storms = false
			e.strike = 10
			a.noise.heeds(e, p.position)
			assert("heard_words" in a.heard)
			var piece := PackedVector2Array()
			piece.resize(v.EARLY + v.PIECE)
			for i in 164:
				if i in [31, 44, 55]:
					p.shots.shoot(p.weapon())
				if i == 73:
					assert(friend.wall == 0 and friend.volume_db > 4.9)
					v.departed = true
				for j in piece.size():
					var t: float = (i * v.PIECE + j - v.EARLY) / float(v.RATE)
					var x := sin(754 * t) + 0.68 * sin(2262 * t) + 0.51 * sin(6786 * t)
					piece[j] = Vector2.ONE * 0.135 * x * (0.66 - 0.34 * cos(t * 26))
				friend.hears(PackedByteArray([i & 127, v.USUAL]) + v.squeeze(piece))
				friend.step(0.04)
				if i == 90:
					assert(not friend.playing and friend.cut > 0 and "last_word" in a.heard)
				await frames(3 if i % 5 in [1, 3] else 2)
			assert(friend.playing and friend.ghost)
			friend.free()
			v.free()
			await frames(86)
		"sled_run":
			for run in 3:
				stand_at(a, p, Vector3(18, 0, 27))
				a.alive = 50
				p.rotation.y = 0
				p.fall.how = ""
				var body = dummy(a, p.position + Vector3.FORWARD * 0.6)
				body.limp()
				body.health = 100
				body.hurt(100)
				body.shove(Vector3.FORWARD)
				await frames(70)
				p.velocity = Vector3.FORWARD * (9.0 / p.sled.KICK)
				p.sled.ran = p.velocity.length()
				p.sled.mounts(body)
				if run == 0:
					for z in range(5, 22):
						a.splat(Vector3(18, 0, z), Vector3.UP, 2.4, a.BLOOD)
					for i in 4:
						dummy(a, Vector3(18, 0, 23 - i))
				await frames(45)
				if run == 1:
					a.sounds.rides[p.get_instance_id()].queue_free()
				await frames(11)
				assert(is_instance_valid(a.sounds.rides.get(p.get_instance_id())))
				match run:
					0: p.sled.crash(Vector3.BACK, 7.1)
					1: p.velocity = p.sled.jumps()
					2: p.sled.steps_off()
				await frames(68)
				assert(a.sounds.rides.is_empty())
			assert("sled_shins" in a.heard and "sled_wall" in a.heard)
		"teacher":
			a.hud.console.run("school")
			await frames(120)
			var d = a.digger
			p.position = d.global_position + Vector3.BACK * 2.4 + Vector3.UP * 0.05
			await frames(158)
			assert("teacher_nod" in a.heard and "lamp_match" in a.heard)
			p.position = d.target - Vector3.UP
			a.hud.did("sprint")
			await frames(110)
			a.play("paper_done")
			await frames(42)
			d.ends(true)
			await frames(162)
			assert("buried_laugh" in a.heard)
		"straw":
			stand_at(a, p, Vector3(18, 0, 18))
			const Puppet := preload("res://game/doll.gd")
			Puppet.takes(p, Puppet.lies(a, 3, p.position - p.basis.z * 1.2 + Vector3.UP * 0.6, Vector3.ZERO))
			await frames(31)
			var d = p.holds.on.doll
			d.hit()
			await frames(32)
			var e = dummy(a, Vector3(16, 0, 10))
			d.meets(e)
			await frames(52)
			d.hit()
			await frames(54)
			if is_instance_valid(e):
				e.hurt(100000)
			await frames(23)
			d.meets(dummy(a, Vector3(18, 0, 9)))
			await frames(37)
			Input.action_press("melee")
			await frames(28)
			d.stabs()
			await frames(26)
			for k in 5:
				for j in 19:
					d.shakes(Vector2(0.054 if k % 2 else -0.054, 0))
					await physics_frame
			Input.action_release("melee")
			await frames(56)
			for cue in ["straw_teeth", "pin_meat", "doll_rattle", "straw_cry"]:
				assert(cue in a.heard, cue)
			d.bursts()
			await frames(73)
		"broadcast":
			a.Horde.prepare()
			a.hud.console.run("show")
			a.timer = INF
			a.to_spawn = 0
			await frames(120)
			var s = a.studio
			p.position = s.to_global(s.middle) + Vector3.UP * 0.1
			p.velocity = Vector3.ZERO
			await frames(305)
			assert("dead_palm" in a.heard and "show_light" in a.heard)
			for call in ["roar", "gun", "hands", "bone"]:
				a.hud.console.run("show " + call)
				await frames(99)
			s.live.hits(0, true, false)
			await frames(170)
			assert("row_shock" in a.heard and "dead_boo" in a.heard)
		"sundries":
			stand_at(a, p, Vector3(18, 0, 20))
			var at = p.position + Vector3(0, 1, 1.5)
			for kind in ["mug", "brick", "stool", "bottle", "bell", "sink", "propane"]:
				var num = randi_range(1000, 1 << 30)
				var b = a.loose.throws(num, kind, 0, Transform3D(Basis(), at), Vector3.DOWN * 5, Vector3.ZERO, true)
				if kind == "propane":
					a.loose.shot(b, at, Vector3.RIGHT, 1)
					await frames(120)
					break
				p.lug.takes(b)
				await frames(28)
				p.lug.throws()
				await frames(30)
				var drop = a.loose.throws(num + 1, kind, 0, Transform3D(Basis(), at), Vector3.ZERO, Vector3.ZERO, true)
				if kind == "bell":
					a.loose.does_rings(drop, at, true)
				else:
					a.loose.breaks(num + 1, at, Vector3.UP)
				await frames(65)
			for cue in ["lug_catch", "lug_strain", "split_china", "split_bottle", "hand_bell", "gas_whistle"]:
				assert(cue in a.heard)
		"borrowed":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 18))
			var e = dummy(a, Vector3(18, 0, 12))
			await frames(5)
			var entry = a.hud.console.run("soul")
			await frames(188)
			assert(a.soul.rides() and is_instance_valid(a.soul.skull_air), str([entry, p.down, a.soul.waits, a.heard.keys()]))
			var air = a.soul.skull_air
			await frames(227)
			a.soul.takes_gun(e)
			await frames(45)
			a.soul.fires(e)
			await frames(54)
			a.soul.saves_one(dummy(a, p.position + Vector3.RIGHT * 2))
			await frames(115)
			a.soul.climbs_out()
			await frames(136)
			assert(not is_instance_valid(air) and "buried_bell" in a.heard and "first_air" in a.heard)
		"bomb_run":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 3))
			await frames(4)
			assert(p.grabs.Rodeo.brings(p))
			await frames(30)
			Input.action_press("use")
			await frames(2)
			Input.action_release("use")
			await frames(160)
			var ride = p.holds.on.rodeo
			var wind = ride.wind
			ride.slaps()
			for i in 1800:
				if not is_instance_valid(ride) or ride.how == "white":
					break
				await physics_frame
			await frames(108)
			assert("fin_cough" in a.heard and "warhead_stop" in a.heard and not is_instance_valid(wind))
		"horizon":
			a.tower_seed = 25
			var c = a.city.colossus
			c.calls(3)
			a.timer = INF
			clear(a)
			c.t = c.BLOCKS * c.PACE + 3.0
			c.gaze = 1.0
			for i in 640:
				if is_instance_valid(c.hand) and c.hand.act == "feels":
					break
				await physics_frame
			var hand = c.hand
			p.position = hand.spot(12, 12, 0.1)
			await frames(56)
			hand.picks("hears", hand.within(hand.spot(7, 0, 0)))
			await frames(147)
			for n in 3:
				hand.hurts(n, 1.0)
				await frames(20)
			for i in 1500:
				if "skyline_hit" in a.heard:
					break
				await physics_frame
			await frames(187)
			assert("palm_warn" in a.heard and "skyline_hit" in a.heard)
		"wrist":
			stand_at(a, p, Vector3(18, 0, 18))
			p.rot.goes_bad()
			p.rot.quiet = 1.45
			await frames(96)
			p.rot.hit()
			p.rot.quiet = 1000
			await frames(35)
			Input.action_press("use")
			await frames(300)
			Input.action_release("use")
			await frames(146)
			for cue in ["glove_spasm", "glove_smack", "saw_cloth", "saw_flesh", "saw_bone", "last_sinew", "wrist_drop"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"hydrant":
			stand_at(a, p, Vector3(18, 0, 14))
			p.rotation.y = 0
			var r = a.hose.Reel.new()
			r.at = p.position + Vector3(0, 1.3, 3)
			r.out = Vector3.FORWARD
			var parts = a.hose.hang(a.level, r.at, r.out, "")
			r.box = parts[0]
			r.pane = parts[1]
			r.coil = parts[2]
			a.hose.reels.append(r)
			p.nozzle.takes(r)
			await frames(65)
			dummy(a, Vector3(18, 0, 10))
			Input.action_press("shoot")
			await frames(150)
			var jet = r.rush
			assert(is_instance_valid(jet))
			a.hose.wets(p.position, 1.1)
			a.hose.conducts(null, p.position)
			await frames(47)
			p.nozzle.use()
			Input.action_release("shoot")
			await frames(163)
			assert(not is_instance_valid(jet))
			for cue in ["reel_glass", "valve_start", "wet_hide", "wet_arc", "brass_whip", "valve_shut"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"feeding":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 14))
			p.guns.assign([a.Guns.make("glutton", 0, "stomach"), a.Guns.make("rifle")])
			p.slot = 1
			p.loadout.equip(0)
			await frames(50)
			var g = p.weapon()
			for fill in [0.07, 0.49, 1.0]:
				g.fed = fill
				p.shots.shoot(g)
				await frames(67)
			p.glutton.throws_up(g)
			await frames(80)
			g.ammo = 2
			Input.action_press("reload")
			await frames(2)
			Input.action_release("reload")
			await frames(148)
			for secs in [9.5, 15.0, 19.7]:
				g.since = secs
				p.glutton.grumble = 0
				await frames(71)
			await frames(57)
			for cue in ["gun_hoarse", "gun_glutton", "gun_ravenous", "stomach_spray", "pocket_bite", "meat_gulp"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"leather":
			const Sails := preload("res://game/wings.gd")
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 18))
			await frames(10)
			p.wings.takes(Sails.lies(a, Transform3D(p.basis, p.position - p.basis.z * 1.5 + Vector3.UP * 0.5), Vector3.ZERO, 0, 1.0))
			await frames(int(Sails.DONS * 60) + 8)
			for wait in [14, 39, 43, 41, 37, 33]:
				Input.action_press("jump")
				await frames(2)
				Input.action_release("jump")
				await frames(wait)
				if wait == 43:
					p.wings.life = 0.46
					p.wings.hit()
			var gliding = p.wings.air
			p.wings.tears_off()
			await frames(99)
			assert(not is_instance_valid(gliding))
			for cue in ["sails_open", "sail_beat", "torn_flap", "sail_hole", "sails_shut", "sail_joint"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"hoist":
			a.hud.console.run("lift")
			for i in 1800:
				if a.lift and a.lift.mood == "waits" and not a.lift.asked:
					break
				await physics_frame
			var cage = a.lift
			p.position = cage.at(cage.middle) + Vector3.UP * 0.08
			await frames(9)
			cage.pulls()
			await frames(49)
			var motor = cage.gear.get_node_or_null("motor_hoist_motor")
			var strain = cage.gear.get_node_or_null("motor_hoist_load")
			assert(is_instance_valid(motor) and is_instance_valid(strain))
			for i in 5100:
				if cage.mood != "rides":
					break
				if i % 216 == 215:
					a.slay_all()
				await physics_frame
			await frames(34)
			assert(cage.mood == "top" and not is_instance_valid(motor) and not is_instance_valid(strain))
			assert("storey_hit" in a.heard and "iron_pass" in a.heard)
			p.position = cage.at(cage.MOUTH - cage.out * 1.2) + Vector3.UP * 0.05
			await frames(522)
		"dentures":
			a.wave = 1
			stand_at(a, p, Vector3(18, 0, 14))
			p.guns.assign([a.Guns.make("bone", 0, "knuckles", {mag = "bone_mag_host"}), a.Guns.make("rifle")])
			p.slot = 1
			p.loadout.equip(0)
			await frames(48)
			var g = p.weapon()
			var e = dummy(a, p.position - p.basis.z * 5)
			for kind in p.bones.KINDS:
				g.extras.barrel = "bone_barrel_" + kind
				if kind == "spitter":
					p.bones.hits({collider = e, piece = 0, on_piece = Vector3.ZERO}, {damage = 62, melts = true})
				p.shots.shoot(g)
				await frames(53)
			g.ammo = 1
			Input.action_press("reload")
			await frames(2)
			Input.action_release("reload")
			await frames(142)
			for k in 8:
				p.bones.killed()
			await frames(43)
			p.bones.rolls(g)
			await frames(78)
			for cue in ["gun_bone", "gun_shin", "gun_spit", "gun_teeth", "gun_humerus", "gun_flint", "gun_bladder", "gun_staff", "acid_flesh", "teeth_pour", "knuckle_cup", "joints_roll"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
		"flag":
			assert(is_equal_approx(a.sounds.gust_luck(-5), 10062.0 / 65535.0))
			assert(is_equal_approx(a.sounds.gust_luck(1), 59970.0 / 65535.0))
			var at = a.level.to_local(p.position) + Vector3.UP * 2.7
			var way = a.Flutter.WAY.normalized()
			for heavy in [false, true]:
				var hangs = a.Flutter.Hangs.new(171)
				hangs.strip(at, Vector3.RIGHT, 0.43, 2.4 if heavy else 1.3, ["957458"], 0.32 if heavy else 1.0)
				await hangs.hang(a.level)
				var fixture = a.level.get_child(-1)
				var pos = Vector2(p.position.x, p.position.z)
				a.flutter.run = pos.dot(way) + 34.0 * (2.97 if heavy else 0.97) + 4.42 * sin(pos.dot(Vector2(-way.y, way.x)) * 0.14)
				a.danger.quiet = 0
				a.sounds.gust_due = 0
				a.flutter.strong = 1.1
				await frames(208)
				assert(("banner_slap" if heavy else "tape_rustle") in a.heard, str(a.heard.keys()))
				fixture.queue_free()
				await frames(6)
		"title_drop":
			var old = a.Arrival.off
			a.hud.lie_down()
			a.need_mouse = true
			a.playing = false
			await frames(5)
			a.Arrival.off = false
			a.loaded = true
			a.playing = true
			await frames(230)
			a.Arrival.off = old
			var ropes = a.hud.grave.gallows
			assert(ropes.whipped > 0 and ropes.piled > ropes.whipped)
			await frames(57)
		"grip_dirt":
			stand_at(a, p, Vector3(18, 0, 20))
			var r = a.rush
			r.inhale(p.position, Vector3.LEFT, Vector3.ZERO, 6.1, "crawlers", [["grave", p.position + Vector3(-2, 0, -2), Vector3.UP]])
			await frames(245)
			assert("palm_dirt" in a.heard and "slip_dirt" in a.heard)
			var first = a.heard.palm_dirt
			await frames(116)
			assert(a.heard.palm_dirt > first)
			r.relent()
			await frames(130)
			assert("fist_earth" in a.heard)
		"acoustics":
			a.go_to_floor(2)
			a.timer = 1e9
			var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
			for cell: Vector2i in a.shell.covered:
				if a.map.get(cell) == ".":
					p.position = a.cell_center(cell.x, cell.y) + a.level.position
					break
			await frames(120)
			var full := room.wet
			assert(a.cover > 0.99)
			var phones: bool = a.Sfx.headphones
			a.Sfx.output(not phones)
			assert(absf(room.wet / full - (1.0 / 1.375 if phones else 1.375)) < 0.001)
			a.Sfx.output(phones)
			a.play("gun_rifle")
			var here: Vector2i = a.cell_of(p.position)
			a.holes.tunnels[here + Vector2i.RIGHT] = [0, 1, 1]
			await frames(28)
			assert(room.wet < full * 0.75)
			a.holes.tunnels.erase(here + Vector2i.RIGHT)
			a.shell.open_roof(p.position, 0.5)
			await frames(73)
			assert(a.cover < 0.01 and room.wet < full * 0.32)
			a.play("gun_rifle")
			await frames(60)
		"room_roof", "room_church", "room_tile", "room_club", "room_worm", "room_morgue", "room_crypt":
			seed(91)
			var tunnel := which == "room_worm"
			var room: AudioEffectReverb = AudioServer.get_bus_effect(1, 0)
			var skyline: AudioEffectDelay = AudioServer.get_bus_effect(2, 0)
			var outside: AudioEffectDelay = AudioServer.get_bus_effect(4, 0)
			a.hud.console.run("give rifle")
			a.hud.console.run("worm floor" if tunnel else "floor 1" if which == "room_roof" else "floor 6" if which == "room_club" else "floor 2")
			a.timer = 1e9
			a.alive = 1000
			var expected: Vector4 = {"room_roof": a.Sfx.SKY, "room_church": a.sounds.CHURCH, "room_tile": a.sounds.BOILERS,
				"room_morgue": a.sounds.MORGUE, "room_crypt": a.sounds.CATACOMBS, "room_club": a.sounds.CLOSE, "room_worm": a.sounds.SHAFT}[which]
			var reduction := 0.0
			var peak_wet := 0.0
			var jumped := false
			for frame in 30 * 60:
				var before := room.wet
				await physics_frame
				assert(absf(room.wet - before) < 0.066)
				peak_wet = maxf(peak_wet, room.wet)
				var peak := maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0))
				reduction += maxf(peak + 0.5, 0) / (30 * 60)
				if frame == 85:
					print("SOUND %s tower %d floor %d %s cover %.2f room %s" % [which, a.tower_seed, a.wave, a.Floors.theme(a.tower_seed, a.wave).name, a.cover, a.Sfx.place])
					if not tunnel:
						assert(absf(room.room_size - expected.x) < 0.005 and absf(room.predelay_msec - expected.w) < 0.5, str([a.wave, p.position, a.shell.look.wall if a.shell else "outside", a.cover, a.Sfx.place, room.room_size, room.predelay_msec]))
						assert(absf(room.damping - expected.y) < 0.005)
						assert(absf(room.wet - expected.z * (1.0 if which == "room_roof" else 0.72) * (1.375 if a.Sfx.headphones else 1.0)) < 0.003)
						assert((skyline.tap1_level_db < -29 and outside.tap1_level_db < -16) == (which != "room_roof"))
					p.click = 0.05
				if frame == 168 and a.shell and not tunnel:
					var near: Vector3 = Vector3.INF
					for cell: Vector2i in a.shell.covered:
						if a.map.get(cell) != ".":
							continue
						var spot: Vector3 = a.cell_center(cell.x, cell.y) + a.level.position
						if spot.distance_squared_to(p.position) < near.distance_squared_to(p.position):
							near = spot
					p.position = near
				if frame == 209:
					a.play("scream", p.position - p.basis.z * 3 + Vector3.UP)
				if frame == 315:
					if tunnel:
						a.Worm.Tunnel.goes_on(a, p.position)
						var hole: Vector3 = a.Worm.Tunnel.mouths(a)[0]
						p.position = hole + Vector3.UP * (a.level.position.y + 0.3)
						p.velocity = Vector3.ZERO
					else:
						assert(absf(room.wet - expected.z * (1.375 if a.Sfx.headphones else 1.0)) < 0.003)
						assert(skyline.tap1_active == (which == "room_roof") and outside.tap1_active == skyline.tap1_active)
						a.play("heavy_swing", p.position + p.basis.z * 1.5 + Vector3.UP)
				if frame == 330 and which == "room_crypt":
					p.kit.add("drone")
					p.kit.begin(0)
				if frame == 450 and which == "room_crypt":
					var motor = get_first_node_in_group("playing_quad")
					assert(motor and motor.bus == "World guns")
					motor.get_parent().fire(-p.basis.z)
					assert(get_first_node_in_group("playing_burst_fire").bus == "Blows guns")
				if tunnel and a.worm.gullet and not jumped and absf(room.room_size - expected.x) < 0.025 and room.damping > 0.93:
					jumped = true
					# The player slides with both hands full. A second rifle fires down the hole.
					a.play("gun_rifle", p.position + Vector3.UP * 2)
				if frame == 465:
					a.hud.console.run("spawn walker 5")
				if frame in [510, 565, 601]:
					p.click = 0.06
				if frame == 660:
					a.hud.console.run("drop nuke")
					get_nodes_in_group("warheads").back().shot()
			assert(not tunnel or jumped)
			assert("gun_rifle" in a.heard and "scream" in a.heard and "nuke" in a.heard, str(a.heard.keys()))
			assert(AudioServer.get_bus_effect(1, 0) == room)
			print("SOUND %s wet %.3f estimated reduction %.2f dB" % [which, peak_wet, reduction])
		"landings":
			stand_at(a, p, Vector3(18, 0, 20))
			var part := MeshInstance3D.new()
			part.mesh = BoxMesh.new()
			part.mesh.size = Vector3(0.22, 0.09, 0.14)
			a.game.add_child(part)
			for cue in ["gun_lands", "mag_drop", "brass_pile", "flesh_drop", "brass", "shell"]:
				var first := 0.0
				var first_pitch := 0.0
				var hard: String = a.sounds.HARD[cue]
				for speed in [0.0, 1.9, 5.3, 14.0]:
					a.heard.erase(cue)
					a.heard.erase(hard)
					part.position = p.position + Vector3(0, 0.055 if not speed else 0.16, -1.1)
					var b: RigidBody3D = a.toss(part, Vector3.DOWN * speed if speed else Vector3.RIGHT * 8, cue)
					b.angular_velocity = Vector3.ZERO
					await frames(7)
					assert(not b.contact_monitor and not b.max_contacts_reported)
					assert((cue in a.heard) == (speed > 0 and speed < 7.5) and (hard in a.heard) == (speed > 7.5), str([cue, speed, a.heard.keys()]))
					if speed:
						var voice = get_first_node_in_group("playing_" + (hard if speed > 7.5 else cue))
						assert(voice)
						if speed == 1.9:
							first = voice.volume_db
							first_pitch = voice.pitch_scale
						elif speed > 7.5:
							assert(voice.volume_db > first + 8 and voice.pitch_scale > first_pitch)
					await frames(19)
					b.queue_free()
			part.queue_free()
			a.box(a.game, p.position + Vector3(0, 1.2, -3.6), Vector3(4, 2.4, 0.2), null)
			var prop := Node3D.new()
			prop.add_child(Node3D.new())
			a.game.add_child(prop)
			prop.position = p.position + Vector3(0, 1.4, -1)
			a.heard.erase("stock_smack")
			p.reach.gun_flies(a, prop, Vector3.FORWARD * 15)
			await frames(34)
			assert("stock_smack" in a.heard)
			var lumps := []
			for i in range(12, 0, -1):
				var size := Vector3.ONE * 0.18
				var at: Vector3 = p.position + Vector3(i * 0.2, 0.5, -1)
				var b = a.gib_body(a.mesh_box(size, null), Transform3D(Basis(), at), AABB(-size / 2, size), Vector3.DOWN * 14)
				b.angular_velocity = Vector3.ZERO
				lumps.append(b)
			await frames(7)
			for b in lumps:
				assert(not b.contact_monitor and not b.max_contacts_reported)
			var voices := get_nodes_in_group("landing_flesh")
			assert(voices.size() == 1 and absf(voices[0].position.x - p.position.x - 0.2) < 0.02)
			await frames(38)
		"ducking":
			var mixer = a.sounds.Mixer
			var bus := AudioServer.get_bus_index("World enemies")
			assert(bus > 0 and AudioServer.get_bus_effect_count(bus) == 2)
			for index in 2:
				var comp := AudioServer.get_bus_effect(bus, index) as AudioEffectCompressor
				assert(comp and AudioServer.get_bus_index(comp.sidechain) > bus and comp.gain == 0)
			assert(mixer.through("World", "heavy_swing") == "Warnings")
			assert(mixer.through("Behind", "lunge") == "Behind enemies")
			assert(mixer.through("World", "mate_down") == "World")
			for cue in ["many_boots", "many_elbows", "friend_voice", "friend_blows"]:
				assert(mixer.group(cue) == "enemies", cue)
			for cue in ["idle_motor", "spent_motor", "winch", "cage_spark"]:
				assert(mixer.group(cue) == "around", cue)
			assert(mixer.group("staff_light") == "guns" and mixer.group("staff_call") == "guns")
			var crowd = a.sounds.play_on("gears", null, 1.0, -10)
			crowd.bus = "World enemies"
			var dry := AudioEffectRecord.new()
			var wet := AudioEffectRecord.new()
			AudioServer.add_bus_effect(bus, dry, 0)
			AudioServer.add_bus_effect(bus, wet)
			for trial in ["gun_rifle", "fist_stop", "gun_pillow", "muted"]:
				await create_timer(0.75).timeout
				if trial == "muted":
					mixer.sets("guns", 0.0)
				dry.set_recording_active(true)
				wet.set_recording_active(true)
				a.play("gun_rifle" if trial == "muted" else trial)
				await create_timer(0.165).timeout
				dry.set_recording_active(false)
				wet.set_recording_active(false)
				var before := energy(dry.get_recording())
				var after := energy(wet.get_recording())
				var change := linear_to_db(sqrt(after / before))
				print("SOUND %s crowd change %.2f dB" % [trial, change])
				assert(absf(change) < 0.45 if trial == "muted" else change < -0.1)
			mixer.sets("guns", 1.0)
			a.hush(crowd)
			AudioServer.remove_bus_effect(bus, 3)
			AudioServer.remove_bus_effect(bus, 0)
		"crowd_rifle", "crowd_smg", "crowd_sawed", "crowd_nuke", "crowd_chunks":
			seed(112)
			var chunks := which == "crowd_chunks"
			var weapon := "sawed" if chunks else which.trim_prefix("crowd_")
			a.hud.console.run("give " + ("rifle" if weapon == "nuke" else weapon) + " 1")
			a.hud.console.run("floor 2" if chunks else "floor 8")
			a.timer = 1e9
			a.hud.console.run("spawn walker 12" if chunks else "spawn walker 25")
			var reduction := 0.0
			for frame in 38 * 60:
				await physics_frame
				var peak := maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0))
				reduction += maxf(peak + 0.5, 0) / (38 * 60)
				if frame == 12 * 60 and weapon == "nuke":
					a.hud.console.run("drop nuke")
					get_nodes_in_group("warheads").back().shot()
				if frame == 9 * 60:
					a.play("mate_down", p.position + p.basis.z * 2)
				if frame == 15 * 60 and weapon != "nuke":
					a.hud.console.run("spawn brute")
				if frame < 180 or frame % 6 or weapon == "nuke" and frame > 660:
					continue
				var crowd := get_nodes_in_group("enemies")
				if crowd.size() < 12:
					a.hud.console.run("spawn walker 12")
				var target = null
				for e in crowd:
					if e.health > 0 and e.rising <= 0 and (not target or e.position.distance_squared_to(p.position) < target.position.distance_squared_to(p.position)):
						target = e
				if target:
					aim(p, target.position + Vector3.UP * 1.32)
				if frame % 240 < 120:
					Input.action_press("shoot")
				else:
					Input.action_release("shoot")
					if frame % 60 == 0:
						p.click = 0.08
			Input.action_release("shoot")
			if chunks:
				assert("flesh_drop" in a.heard or "flesh_burst" in a.heard, str(a.heard.keys()))
			var report := "gun_" + ("sawed_off" if weapon == "sawed" else "rifle" if weapon == "nuke" else weapon)
			assert(report in a.heard and (weapon != "nuke" or "nuke" in a.heard), str(a.heard.keys()))
			print("SOUND %s estimated reduction %.2f dB" % [which, reduction])
		"behind", "surrounded":
			p.position = a.cell_center(9, 14)
			p.rotation.y = PI
			if which == "surrounded":
				p.guns.assign([a.Guns.make("minigun")])
				p.loadout.equip(0)
				Input.action_press("shoot")
			var walker = put.call("walker", 0, 5)
			walker.speed = 1.55
			walker.attack = 0
			if which == "surrounded":
				for i in 9:
					var other = put.call("walker", (1 if i % 2 else -1) * (2 + i % 3), 1 + i / 3)
					other.speed = 1.5
					other.attack = 0
			var warned := -1.0
			var lead := -1.0
			var reduction := 0.0
			for frame in 255:
				await physics_frame
				if warned < 0 and "lunge" in a.heard:
					warned = frame
				if lead < 0 and warned >= 0 and walker.strike >= walker.wind_up + 0.06 and walker.strike < 1:
					lead = (frame - warned) / 60.0
				var peak := maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0))
				reduction += maxf(peak + 0.5, 0) / 255
			Input.action_release("shoot")
			print("SOUND %s, estimated reduction %.2f dB, first warning %.2f s" % [which, reduction, warned / 60])
			assert("squelch" in a.heard and warned >= 0)
			if which == "behind":
				assert("rasp" in a.heard)
				print("SOUND warning %.2f s before hit" % lead)
				assert(lead > 0.55 and lead < 1.1)
		"drone", "kamikaze", "apache":
			for i in 6:
				var foe = put.call("walker", (i % 3 - 1) * 1.4, 6 + i / 3)
				foe.health = 1500
			p.kit.add(which)
			p.kit.begin(0)
			if which == "kamikaze":
				var quietest := 0.0
				var lowest := INF
				var highest := 0.0
				var roar := -INF
				var split := false
				for i in 13 * 60:
					await physics_frame
					var motor = get_first_node_in_group("playing_prop")
					var siren = get_first_node_in_group("playing_siren")
					var air = get_first_node_in_group("playing_dive_air")
					if air:
						assert(siren and air.get_parent() == siren.get_parent())
						roar = maxf(roar, air.volume_db)
						if siren.pitch_scale > 1.79 and air.pitch_scale < 1:
							split = true
					if motor and not siren:
						quietest = minf(quietest, motor.volume_db)
					if siren:
						lowest = minf(lowest, siren.pitch_scale)
						highest = maxf(highest, siren.pitch_scale)
				assert(split and roar > 6 and "detonate" in a.heard and not get_first_node_in_group("playing_dive_air"))
				assert(quietest < -18 and lowest < 0.56 and highest > 1.79, str([quietest, lowest, highest]))
			else:
				await create_timer(5.0 if which == "drone" else 13.5).timeout
				assert("siren" not in a.heard and "dive_air" not in a.heard)
			if which == "drone":
				p.kit.flying[0].left = 1.1
				await create_timer(2.6).timeout
			var motor: String = {drone = "quad", apache = "rotor", kamikaze = "prop"}[which]
			assert(motor in a.heard, str(a.heard.keys()))
			if which == "apache":
				assert("air_draw" in a.heard)
			if which == "apache" and "launch" in a.heard:
				assert("exhaust" in a.heard and "prop" not in a.heard)
			if which == "kamikaze" and "detonate" in a.heard:
				assert("concussion" in a.heard)
			for d in p.kit.flying:
				if is_instance_valid(d):
					d.queue_free()
			await create_timer(0.22).timeout
			assert(not get_node_count_in_group("playing_" + motor) and not get_node_count_in_group("playing_siren"))
		"power":
			a.go_to_floor(4)
			a.timer = 1e9
			var goal = a.goal
			p.position = goal.rigs[0].to_global(Vector3(0, 0, 1.4))
			await create_timer(0.4).timeout
			p.kit.pull_cord(goal, 0)
			Input.action_press("use")
			await create_timer(3.3).timeout
			Input.action_release("use")
			assert(goal.shares[0] >= 1 and "ripcord" in a.heard and "sputter" in a.heard and "idle_motor" in a.heard, str(a.heard.keys()))
			for i in [1, 2]:
				for j in goal.PULLS:
					goal.pull(i)
			await create_timer(1.5).timeout
			assert("current" in a.heard)
		"innards":
			stand_at(a, p, Vector3(18, 0, 16))
			var walker = dummy(a, p.position - p.basis.z * 2.8)
			await frames(10)
			# Death restarts the heart. Open the chest after death to count a single run.
			walker.hurt(walker.health)
			await frames(44)
			a.heard.clear()
			var beats: Array[float] = []
			a.game.child_entered_tree.connect(func(child):
				if child.is_in_group("playing_open_pulse"):
					beats.append(child.volume_db))
			walker.wound(0, Vector3(0, 0.06, -0.17), 60)
			await frames(24)
			var chest = walker.pieces[0].mesh.get_node("innards")
			walker.wound(0, Vector3(0.14, 0.05, -0.08), 160)
			await frames(30)
			chest.torn([Vector4(-0.015, 0.03, -0.04, 0.09)])
			await frames(104)
			chest.spill(Vector3(0, -0.13, -0.15), Vector3.FORWARD)
			await frames(320)
			for cue in ["rib_snap", "open_pulse", "emptied_lung", "heart_spray", "uncoil"]:
				assert(cue in a.heard, cue + str(a.heard.keys()))
			assert(chest.beats == 0 and "heart_hit" not in a.heard and "air_lost" not in a.heard)
			assert(beats.size() == chest.BEATS and beats.front() - beats.back() > 10, str(beats))
			for take in a.Sfx.all.emptied_lung:
				assert(absf(take.get_length() - chest.SINKS) < 0.03)
		"pillow_hits":
			stand_at(a, p, Vector3(18, 0, 16))
			a.alive = 100
			var wall: Vector3 = p.position - p.basis.z * 6
			a.box(a.game, wall + Vector3.UP * 3, Vector3(8, 6, 1), null)
			p.guns.assign([a.Guns.make("smg", 0, "pillow")])
			p.loadout.equip(0)
			await frames(40)
			for target in ["impact", "hit"]:
				if target == "hit":
					var walker = dummy(a, p.position - p.basis.z * 3)
					await frames(10)
					aim(p, walker.position + Vector3.UP * 0.96)
				a.heard.clear()
				p.click = 0.05
				await frames(23)
				Input.action_press("shoot")
				await frames(40)
				Input.action_release("shoot")
				await frames(51)
				assert("gun_pillow" in a.heard and "gun_smg" not in a.heard and target in a.heard, str(a.heard.keys()))
		"pillow":
			# Same trigger and ammunition, then the fitted SMG at every level.
			p.camera.rotation.x = 0.87
			for level in [-1, 0, 1, 2]:
				var fit := "pillow" if level >= 0 else ""
				p.guns.assign([a.Guns.make("smg", maxi(level, 0), fit)])
				p.loadout.equip(0)
				await create_timer(0.62).timeout
				a.heard.erase("gun_pillow")
				a.heard.erase("gun_smg")
				p.click = 0.05
				await create_timer(0.28).timeout
				Input.action_press("shoot")
				await create_timer(0.74).timeout
				Input.action_release("shoot")
				assert(("gun_pillow" in a.heard) == (level >= 0))
				assert(("gun_smg" in a.heard) == (level < 0))
				await create_timer(0.87).timeout
			assert(a.Sfx.bus("gun_pillow") == "World" and a.Sfx.all.gun_pillow.size() >= 8)
			for take in a.Sfx.all.gun_pillow:
				assert(take.get_length() < a.Guns.ALL.smg.delay * 0.86 * 0.95)
			a.sounds.outside_shot("gun_pillow", p.position + Vector3(4, 1.3, -9), 1.0, 0.0, 42)
			var friend = get_first_node_in_group("playing_gun_pillow_42")
			assert(friend and friend.bus == "Blows guns" and friend.unit_size == 3.0)
			await create_timer(0.5).timeout
		"fits":
			p.endless = false
			p.guns.assign([a.Guns.make("pistol", 0, "bell")])
			p.loadout.equip(0)
			p.weapon().ammo = 1
			await create_timer(0.62).timeout
			p.click = 0.12
			await create_timer(3.12).timeout
			assert("coffin_bell" in a.heard, str(a.heard.keys()))
			p.guns.assign([a.Guns.make("tesla", 0, "jar")])
			p.loadout.equip(0)
			await create_timer(0.6).timeout
			Input.action_press("shoot")
			await create_timer(1.65).timeout
			Input.action_release("shoot")
			await create_timer(0.71).timeout
			assert("jar_full" in a.heard and "discharge" in a.heard, str(a.heard.keys()))
			p.smith.strike_down(p.position + Vector3.FORWARD * 5, p.weapon().stats)
			await create_timer(2.6).timeout
		"prize":
			a.go_to_floor(5)
			a.timer = INF
			a.to_spawn = 0
			a.boss_due = false
			await frames(6)
			var mid: Vector3 = a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(5)
			stand_at(a, p, mid + Vector3.FORWARD * 5)
			p.god = true
			p.guns.assign([a.Guns.make("rifle"), a.Guns.make("pistol")])
			p.loadout.equip(0)
			var boss = dummy(a, mid, "boss")
			boss.max_health = 12000
			boss.health = boss.max_health
			boss.charge = INF
			boss.attack = INF
			boss.ground = mid.y
			boss.chief.age = 1.0
			a.boss = boss
			a.carriers.arm(boss)
			var prize = a.carriers.prize
			await frames(119)
			assert(get_first_node_in_group("playing_prize_pulse"))
			boss.health = 3000
			boss.chief.sure = false
			for frame in 360:
				if prize.lying:
					break
				await physics_frame
			assert(prize.lying)
			await frames(57)
			assert(not get_first_node_in_group("playing_prize_pulse") and not get_first_node_in_group("playing_prize_spin"))
			p.position = prize.global_position + Vector3.FORWARD * 1.5
			prize.taken(true)
			await frames(86)
			a.carriers.prize.taken(true)
			await frames(71)
			assert(p.weapon().id == "rifle")
			a.slay(boss)
			await frames(152)
			for cue in ["prize_tear", "prize_spin", "prize_roof", "prize_draw", "old_gun_back", "trade_in", "swallowed_load"]:
				assert(cue in a.heard, cue)
		"door_run", "door_walk", "door_charge":
			a.go_to_floor(2)
			a.timer = INF
			await frames(12)
			var door: Dictionary = a.shell.doors.values()[0]
			stand_at(a, p, door.node.global_position - door.along * 2.5 + Vector3.UP * 0.05)
			p.rotation.y = atan2(-door.along.x, -door.along.z)
			await frames(85)
			assert(door.shut)
			Input.action_press("forward")
			if which != "door_walk":
				Input.action_press("sprint")
				if which == "door_charge":
					p.velocity = door.along * p.SPEED * p.SPRINT
			await frames(35)
			Input.action_release("sprint")
			Input.action_release("forward")
			await frames(85)
			assert(not door.shut and not door.broken)
			var opening := "door_latch" if which != "door_walk" else "door_hinge"
			assert(opening in a.heard and "door_stop" in a.heard, str(a.heard.keys()))
			assert(a.heard[opening] < a.heard.door_stop and "doorburst" not in a.heard)
		"axe_door":
			a.go_to_floor(2)
			a.timer = INF
			await frames(12)
			for cell: Vector2i in a.shell.doors:
				var door: Dictionary = a.shell.doors[cell]
				var step := Vector2i(roundi(door.along.x), roundi(door.along.z))
				if door.shut and a.map.get(cell + step) == "." and a.map.get(cell - step) == ".":
					stand_at(a, p, door.node.global_position - door.along * 1.15)
					p.rotation.y = atan2(-door.along.x, -door.along.z)
					break
			var axe = a.carriers.lays("axe", Transform3D(Basis(), p.position), Vector3.ZERO)
			axe.taken(true)
			await frames(51)
			p.axe.hit()
			await frames(86)
			assert("axe_timber" in a.heard and p.axe.bites == 0)
			for cell: Vector2i in a.map:
				if a.map[cell] == "#" and a.map.get(cell + Vector2i.DOWN) == "." and a.map.get(cell + Vector2i.DOWN * 2) == ".":
					p.position = a.cell_center(cell.x, cell.y + 1) + Vector3.UP * a.floor_y(2)
					p.rotation.y = 0
					break
			await frames(18)
			p.axe.hit()
			await frames(67)
			assert("axe_stone" in a.heard and p.axe.bites == 1)
		"halves":
			for way in [Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0).normalized()]:
				var cut = put.call("walker", randf_range(-1, 1), 3)
				await frames(10)
				cut.position.y += 1.8
				cut.hurt(cut.health)
				a.heard.erase("half_drop")
				a.heard.erase("half_chest")
				cut.slice(Plane(way, cut.pieces[0].mesh.global_position), Vector3.RIGHT)
				assert("half_drop" not in a.heard)
				await frames(104)
				assert("half_drop" in a.heard, str([way, a.heard.keys()]))
				assert("half_chest" in a.heard, str([way, a.heard.keys()]))
		"leave_fire":
			a.city.kaboom.over_you = true
			var e = put.call("walker", 0.7, 2.5)
			e.torch = true
			e.hurt(e.health)
			await frames(31)
			assert(get_first_node_in_group("playing_burning"))
			a.go_to_floor(2)
			a.timer = INF
			await frames(7)
			assert(not get_first_node_in_group("playing_burning"), "a fire went upstairs")
			await frames(90)
		"leave_stairs", "leave_coffin":
			a.go_to_floor(1)
			a.timer = INF
			p.position = a.by_stairs(0, 3)
			if which == "leave_stairs":
				a.builder.build_stairs()
				await frames(27)
				assert("stone_step" in a.heard)
			else:
				a.yard.deal_coffins()
				await frames(105)
				assert("coffin_open" in a.heard)
				a.yard.coffins.front().sink()
			var step: int = a.heard.get("stone_step", -1)
			var lid: int = a.heard.get("coffin_open", -1)
			a.go_to_floor(2)
			a.timer = INF
			await frames(113)
			assert(a.heard.get("stone_step", -1) == step and a.heard.get("coffin_open", -1) == lid)
			assert("coffin_shut" not in a.heard and "seal" not in a.heard)
		"stair_seal":
			a.go_to_floor(1)
			await frames(9)
			a.timer = 1e9
			p.position = a.stairs_foot() + Vector3(0, -1.5, 2)
			p.rotation.y = 0
			await frames(16)
			a.floor_cleared()
			await frames(118)
			assert("stone_step" in a.heard and "seal" not in a.heard)
			var built: int = a.heard.stone_step
			assert("paving" in a.heard)
			Input.action_press("forward")
			for frame in 323:
				await physics_frame
				if a.wave == 2:
					break
			Input.action_release("forward")
			a.timer = 1e9
			await frames(154)
			assert(a.wave == 2 and "seal" in a.heard, str(p.position, a.heard.keys()))
			assert(built < a.heard.stone_step and a.heard.stone_step < a.heard.seal)
		"floor_beep":
			a.tower_seed = 541946
			a.go_to_floor(3)
			a.carriers.gentle = false
			await frames(9)
			p.god = true
			assert(a.carriers.who(a.tower_seed, 3) == "bomb")
			for frame in 1140:
				await physics_frame
				if frame % 35 == 0:
					for e in get_nodes_in_group("enemies"):
						if not e.gear and e.rising <= 0 and e.health > 0:
							a.slay(e)
			assert("lock_on" not in a.heard)
			assert("convict_chain" in a.heard or "bomb_catch" in a.heard, str(a.heard.keys()))
		"loose_bomb":
			stand_at(a, p, Vector3(18, 0, 16))
			var bomb = a.carriers.lays("bomb", Transform3D(Basis(), p.position + Vector3(-2, 0.6, -3)), Vector3.ZERO)
			await frames(155)
			assert("lock_on" not in a.heard and "fuse_burn" not in a.heard and "bomb_catch" not in a.heard)
			bomb.fuse = 2.0
			await frames(83)
			assert("fuse_burn" in a.heard)
		"ammo_cross":
			stand_at(a, p, Vector3(18, 0, 16))
			p.rotation.y = 0
			await frames(20)
			var ear: Vector3 = p.camera.global_position
			var flash := ear + Vector3.FORWARD * 6
			for side: float in [-1, 1]:
				var by := ear + Vector3.RIGHT * side
				var end := by + (by - flash)
				a.sounds.cartridge(flash, end, false, false, 1.0)
				var rush = get_first_node_in_group("playing_belt_pass")
				assert(rush and rush.global_position.distance_to(by) < 0.2 and rush.panning_strength > 1)
				assert(not get_first_node_in_group("playing_belt_strike"))
				await frames(32)
				var wall := ear + Vector3.RIGHT * side * 7
				a.sounds.cartridge(flash, wall, true, true, 1.0)
				var strike = get_first_node_in_group("playing_belt_strike")
				assert(strike and strike.global_position.is_equal_approx(wall))
				var crack = get_first_node_in_group("playing_belt_crack")
				assert(crack and crack.global_position.is_equal_approx(flash.move_toward(wall, 8)))
				await frames(38)
			a.sounds.cartridge(flash, flash + Vector3.RIGHT * 0.5, false, false, 1.0)
			assert(not get_first_node_in_group("playing_belt_crack"))
			assert(not get_first_node_in_group("playing_belt_pass"))
			assert(not get_first_node_in_group("playing_belt_strike"))
			assert(get_first_node_in_group("playing_round_pops").global_position.is_equal_approx(flash))
			# Two neighbouring flashes can fall inside the usual 30 ms limit.
			a.sounds.cartridge(flash, flash + Vector3.LEFT * 0.5, false, false, 1.0)
			assert(get_node_count_in_group("playing_round_pops") == 2)
			for cue in ["round_pops", "case_bursts", "belt_crack", "belt_pass", "belt_strike"]:
				assert(a.sounds.Mixer.group(cue) == "guns")
			await frames(34)
		"ammo_full", "ammo_half", "ammo_floor":
			stand_at(a, p, Vector3(18, 0, 16))
			p.rotation.y = 0
			a.alive = 100
			p.loadout.fill(p.weapon()) # wait until every belt has landed before walking over
			if which == "ammo_floor":
				var dropped = a.carriers.lays("ammo", Transform3D(Basis(), p.position + Vector3(0, 0.6, -5)), Vector3.ZERO)
				await frames(63)
				dropped.burns()
			else:
				a.carriers.asked = "ammo"
				a.spawn_enemy()
				var soldier = get_nodes_in_group("enemies").back()
				soldier.rising = 0.0
				soldier.position = p.position + Vector3(0, 0, -7)
				soldier.ground = 0.0
				soldier.velocity = Vector3.ZERO
				soldier.frozen = 0
				await frames(85)
				assert("brass_sway" in a.heard)
				if which == "ammo_full":
					soldier.wound(1, Vector3(0, 0.1, -0.15), 35)
					await frames(51)
					soldier.hurt(soldier.health, true)
				else:
					soldier.wound(11, Vector3(0, 0, -0.2), 35)
			if which == "ammo_full":
				await frames(98)
			else:
				var reduction := 0.0
				for frame in 126:
					await physics_frame
					var peak := maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0))
					reduction += maxf(peak + 0.5, 0) / 126
				print("SOUND %s, estimated reduction %.2f dB" % [which, reduction])
				assert("belt_crack" in a.heard)
				await frames(92)
			var pile = get_first_node_in_group("piles")
			assert(pile and not pile.taken, str(a.heard.keys()))
			p.weapon().ammo = 1
			p.weapon().reserve = 0
			p.position = pile.things[0].position * Vector3(1, 0, 1)
			await frames(81)
			assert("brass_pile" in a.heard or "links_crash" in a.heard, str(a.heard.keys()))
			for cue in ["belt_haul", "brass_feeds", "full_load" if which == "ammo_full" else "short_belt"]:
				assert(cue in a.heard, str([cue, a.heard.keys()]))
			if which == "ammo_full":
				assert("helmet_out" in a.heard and "helmet_stone" in a.heard)
			else:
				assert("belt_scorch" in a.heard and "case_bursts" in a.heard and "round_pops" in a.heard)
				assert("gun_pistol" not in a.heard and a.carriers.cooking.is_empty())
		"bomb_up", "bomb_over", "bomb_below":
			stand_at(a, p, Vector3(18, 0, 16))
			if which == "bomb_below":
				a.carriers.below()
				await frames(171)
				assert("floor_kick" in a.heard and "floor_column" in a.heard and "street_column" not in a.heard)
			else:
				var bomb = a.carriers.lays("bomb", Transform3D(Basis(), p.position + Vector3(-2, 0.6, -3)), Vector3.ZERO)
				await frames(60)
				if which == "bomb_up":
					bomb.shot()
				else:
					bomb.over_the_edge()
				var group := "playing_warhead_motor" if which == "bomb_up" else "playing_shell_whistle"
				await frames(17)
				assert(get_first_node_in_group(group).get_parent() == bomb)
				await frames(36 if which == "bomb_up" else 94)
				assert(not get_first_node_in_group(group) and not is_instance_valid(bomb))
				if which == "bomb_over":
					assert("street_column" in a.heard and "plume_bass" in a.heard)
				await frames(142)
		"bomb_boot", "split_bomb":
			stand_at(a, p, Vector3(18, 0, 16))
			var bomb = a.carriers.lays("bomb", Transform3D(Basis(Vector3.BACK, PI / 2), p.position + Vector3(0, 2.7, -1.3)), Vector3.ZERO, int(which == "split_bomb"))
			# A flat drop gives one hard blow. A tumbling shell can land in several softer knocks.
			bomb.knocks = 0.8 # the impact must sound even during a roll
			bomb.shove(Vector3.DOWN * 4.0)
			await frames(87)
			if which == "split_bomb":
				await frames(75)
				assert("casing_hiss" in a.heard)
				bomb.shot()
				await frames(110)
				assert("dirty_blast" in a.heard and not get_first_node_in_group("playing_casing_hiss"))
			else:
				a.carriers.kick_bomb(bomb, false)
				await frames(59)
				a.carriers.kick_bomb(bomb, true)
				await frames(110)
				for cue in ["shackle_drops", "shell_push", "shell_boot", "shell_knock", "shell_falls", "shell_roll"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
				assert("casing_hiss" not in a.heard)
		"convict", "bomb_fire", "bomb_stop":
			stand_at(a, p, Vector3(18, 0, 16))
			a.alive = 100
			a.carriers.asked = "bomb"
			a.spawn_enemy()
			var carrier = get_nodes_in_group("enemies").back()
			carrier.rising = 0.0
			carrier.position = p.position + Vector3(7, 0, -4)
			carrier.ground = 0.0
			carrier.velocity = Vector3.ZERO
			carrier.frozen = 0
			if which == "bomb_fire":
				carrier.gear.light_fuse()
				await frames(148)
				for cue in ["convict_panic", "fuse_flare", "fuse_burn"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
				return true
			if which == "bomb_stop":
				for k in 300:
					if carrier.gear.split:
						break
					await physics_frame
				carrier.gear.spoil()
				await frames(58)
				assert("bomb_returns" in a.heard and "casing_hiss" in a.heard)
				return true
			await frames(327)
			assert("lock_on" not in a.heard)
			for cue in ["bomb_catch", "convict_roar", "bomb_lift", "bomb_knee", "bomb_shell", "dirty_blast", "shell_scraps"]:
				assert(cue in a.heard, str(cue, a.heard.keys()))
		"axe":
			stand_at(a, p, Vector3(18, 0, 16))
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			a.alive = 100
			a.carriers.asked = "axe"
			a.spawn_enemy()
			var carrier = get_nodes_in_group("enemies").back()
			carrier.rising = 0.0
			carrier.position = p.position + Vector3.BACK * 1.8
			carrier.ground = 0.0
			carrier.velocity = Vector3.ZERO
			carrier.frozen = 0
			carrier.speed = 0
			carrier.attack = INF
			await frames(6)
			var took: bool = a.carriers.Axe.new(p).pull(carrier)
			assert(took, str(p.holds.now()))
			await frames(84)
			assert(p.axe and p.axe.loose, str([p.position, p.holds.now(), a.heard.keys()]))
			p.axe.stows()
			await frames(55)
			p.axe.draws()
			await frames(53)
			p.axe.hit()
			await frames(50)
			for wear in [0, 9, 13]:
				p.axe.bites = wear
				dummy(a, p.position + Vector3.BACK * 2.0)
				await frames(4)
				p.axe.hit()
				await frames(65)
			assert(p.axe == null)
			var fallen = a.carriers.lays("axe", Transform3D(Basis(), p.position + Vector3(0, 2, 1.5)), Vector3.ZERO)
			await frames(78)
			assert(fallen.stuck)
			fallen.taken(true)
			await frames(51)
			for cue in ["haft_grip", "axe_stuck", "skull_lever", "skull_splits", "belt_axe", "belt_free", "haft_catch",
					"axe_arc", "axe_bite", "axe_through", "blade_shard", "axe_breaks", "axe_planted", "axe_unstick"]:
				assert(cue in a.heard, cue)
		"above":
			a.go_to_floor(2)
			await frames(3)
			clear(a)
			a.timer = INF
			a.to_spawn = 0
			a.alive = 0
			a.floor_cleared()
			await frames(156)
			p.position = a.by_stairs(0, 3)
			p.position.y = a.floor_y(2) + 0.05
			a.rush.above.begin(1, 0.46, true)
			await frames(446)
			var w: Dictionary = a.rush.above.there.front()
			w.rips = 0.7
			p.position = Vector3(w.at.x, p.position.y, w.at.z) - w.inn * 1.1
			await frames(243)
			for cue in ["slab_heel", "slab_dust", "lip_grab", "over_lip", "reach_rip", "arm_on_steps"]:
				assert(cue in a.heard, cue)
			assert("overhead" not in a.heard)
			a.rush.above.join()
			await frames(70)
			assert("upstairs_cry" in a.heard)

		"first_gun":
			a.go_to_floor(1)
			await frames(3)
			clear(a)
			a.timer = INF
			a.to_spawn = 0
			a.alive = 0
			a.floor_cleared()
			await frames(156)
			var racks := get_nodes_in_group("shops").filter(func(s): return s.kind == "gun" and s.get_parent() == a.level and not s.is_queued_for_deletion())
			assert(racks.size() == 1 and racks[0].gunrack)
			var rack = racks[0]
			p.position = rack.to_global(Vector3(0, 0, 1)) * Vector3(1, 0, 1) + Vector3.UP * 0.05
			p.rotation.y = rack.rotation.y
			p.head.rotation.x = 0
			a.cash = 0
			await frames(42)
			assert(a.shop == rack and rack.shown.visible)
			rack.use()
			await frames(73)
			assert("lot" in a.heard and "buy_gun" not in a.heard and p.guns.size() == 1)
			a.cash = rack.price()
			rack.use()
			await frames(131)
			assert(a.heard.lot < a.heard.buy_gun and p.guns.size() == 2 and p.weapon().id == rack.item)
			assert(a.cash == 0 and not rack.shown.visible)
		"target":
			a.go_to_floor(3)
			a.timer = INF
			a.to_spawn = 0
			await frames(5)
			a.yard.open_market()
			await frames(187)
			var lid = a.level.get_node("target")
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			p.position = lid.global_position + lid.global_basis.z * 4
			p.velocity = Vector3.ZERO
			await frames(50)
			for height: float in [0.9, 1.68]:
				p.kick.at = Vector3.ZERO
				aim(p, lid.global_position + Vector3.UP * height)
				p.shots.shoot(p.weapon())
				await frames(96)
				assert(lid.sum == (40 if height < 1 else 80))
				assert(("lid_body" if height < 1 else "lid_skull") in a.heard)
			assert("impact" not in a.heard)
			for n in 5:
				aim(p, lid.global_position + Vector3.UP * 1.05)
				p.shots.shoot(p.weapon())
				await frames(9)
			await frames(54)
		"bench":
			p.guns.assign([a.Guns.make("rifle", 0, "urn")])
			p.loadout.equip(0)
			var shop = a.yard.stand("bench", "", p.position + Vector3(0, 0, -1.55), 0.0, 0.0)
			a.cash = 90000
			await frames(45)
			shop.use()
			await frames(40)
			var work = p.holds.on.bench
			for part: String in ["rifle_laser", "rifle_comp", "rifle_long", "bayonet", "bayonet", "rifle_laser"]:
				var rack: Dictionary = shop.racks.filter(func(r): return r.id == part)[0]
				aim(p, shop.to_global(Vector3(rack.at.x, rack.at.y - 0.08, 0.42)))
				await frames(5)
				assert(shop.item == part)
				var removing: bool = work.is_on(part)
				work.use()
				var pegs := 0
				var last: int = a.heard.get("peg_back", -1)
				for frame in 215:
					await physics_frame
					if a.heard.get("peg_back", -1) != last:
						last = a.heard.peg_back
						pegs += 1
					if not work.job:
						break
				await frames(12)
				assert(work.job.is_empty() and work.is_on(part) != removing)
				if part == "bayonet" and not removing:
					assert(pegs == 2 and a.heard.peg_back < a.heard.peg_free)
					assert(a.heard.peg_free < a.heard.rail_tap and a.heard.rail_tap < a.heard.install)
				if part == "rifle_long":
					assert(a.heard.part_loose < a.heard.peg_back and a.heard.peg_back < a.heard.peg_free)
					assert(a.heard.peg_free < a.heard.thread_turn and a.heard.thread_turn < a.heard.install)
			assert(a.heard.gun_down < a.heard.rail_tap and a.heard.rail_tap < a.heard.peg_back)
			assert("rack" not in a.heard and "mag_in" not in a.heard)
			work.leaves()
			await frames(45)
			assert("gun_up" in a.heard and not p.holds.has("bench") and not p.weapon().extras and not p.weapon().fit)
		"patch_up":
			var cabinet = a.yard.stand("heal", "", p.position + Vector3(0, 0, -1.6), 0.0, 0.0)
			await frames(82)
			p.health = p.max_health - 58
			a.cash = cabinet.price()
			cabinet.use()
			await frames(121)
			assert(p.health == p.max_health and a.cash == 0 and "bandage" in a.heard)
			var patched: int = a.heard.bandage
			a.cash = cabinet.price()
			cabinet.use()
			await frames(21)
			assert(a.heard.bandage == patched and "lot" in a.heard)
		"shelf":
			var machine = a.yard.stand("soda", "", p.position + Vector3(0, 0, -1.7), 0.0, 0.0)
			p.rotation.y = 0.4
			await frames(60)
			a.cash = 90000
			assert(machine.item == "skull")
			machine.use()
			await frames(14)
			assert("can_tray" not in a.heard and not machine.cans[0].visible)
			await frames(12)
			assert("can_tray" in a.heard and "can_tab" not in a.heard)
			await frames(212)
			assert("skull" in p.perks and a.heard.can_tray < a.heard.can_tab and a.heard.can_tab < a.heard.drink)
			assert(a.heard.last_drop < a.heard.tin_fold and a.heard.tin_fold < a.heard.crumple)
			assert(a.heard.crumple < a.heard.tin_flat and a.heard.tin_flat < a.heard.toss_can)
		"market":
			a.cash = 99999
			p.kit.drink(a.Shop.Soda.sold()[0])
			await create_timer(3.8).timeout
			assert("can_tray" not in a.heard and "can_tab" in a.heard and "drink" in a.heard and "crumple" in a.heard, str(a.heard.keys()))
			a.wave = 6
			p.position = Vector3(18.1, 0, 17.5)
			a.yard.stand("box", "", Vector3(18, 0, 16), 0.0, 0.0)
			await create_timer(1.1).timeout
			Input.action_press("use")
			await create_timer(0.12).timeout
			assert(p.reach.dark)
			p.reach.dark.wakes = 1e6
			p.reach.dark.wait = 1e6
			await create_timer(0.88).timeout
			p.reach.dark.brings("wonder")
			await create_timer(0.3).timeout
			Input.action_release("use")
			await create_timer(1.7).timeout
			assert("steel_find" in a.heard and "jackpot" in a.heard and "claim" in a.heard, str(a.heard.keys()))
		"pit", "judge":
			for i in 4:
				var target = put.call("walker", (i - 2) * 1.4, 6)
				target.health = 240
			p.kit.add(which)
			p.kit.begin(0)
			var pit: bool = which == "pit"
			var loop := "vortex" if pit else "inferno"
			await create_timer(3.4).timeout
			assert(get_node_count_in_group("playing_" + loop) == 1, str(a.heard.keys()))
			await create_timer(5.2 if pit else 7.5).timeout
			assert(get_node_count_in_group("playing_" + loop) == 0)
			assert(("pit_burst" if pit else "extinct") in a.heard)
		"mech", "spinup", "pane", "iron_fist", "vise", "ram_brute":
			p.kit.add("mech")
			p.kit.begin(0)
			await create_timer(3.6).timeout
			var suit = p.kit.flying[0]
			assert(suit.mood == "open" and "iron_land" in a.heard)
			suit.board()
			await create_timer(2.6).timeout
			assert(suit.worn() and "bolt_lock" in a.heard)
			assert(absf(a.Sfx.place.z - a.sounds.CAB.z) < 0.005)
			if which != "mech":
				p.position = Vector3(18, 0, 26)
				p.rotation.y = 0
				p.camera.rotation.x = 0
				await frames(15)
			if which == "iron_fist":
				var strikes := {miss = "", walker = "hammer_blow", brute = "hammer_drive", crowd = "hammer_drive", boss = "hammer_crush"}
				for kind: String in strikes:
					clear(a)
					a.alive = 50
					var ahead := Vector3(18, 0, 23.6)
					if kind == "crowd":
						dummy(a, ahead)
						dummy(a, ahead + Vector3(1.2, 0, -0.35), "brute")
					elif kind != "miss":
						dummy(a, ahead, kind)
					await frames(4)
					for cue in ["piston", "hammer_blow", "hammer_drive", "hammer_crush"]:
						a.heard.erase(cue)
					Input.action_press("aim")
					await frames(2)
					Input.action_release("aim")
					await frames(14)
					assert("piston" in a.heard, kind)
					for cue in ["hammer_blow", "hammer_drive", "hammer_crush"]:
						assert((cue in a.heard) == (cue == strikes[kind]), kind + " " + cue)
					await frames(72)
				return true
			if which == "spinup":
				await frames(54) # let both feet settle
				assert(not get_first_node_in_group("playing_barrel_drive"))
				Input.action_press("shoot")
				await frames(4)
				var motor = get_first_node_in_group("playing_barrel_drive")
				assert(motor and motor.get_parent() == suit.look.gun and "barrel_catch" in a.heard)
				assert(motor.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
				for cue in ["barrel_drive", "barrel_catch", "barrel_brake"]:
					assert(a.sounds.Mixer.group(cue) == "guns")
				var low: float = motor.pitch_scale
				await frames(4)
				assert(motor.pitch_scale > low and is_equal_approx(motor.pitch_scale, suit.spin))
				Input.action_release("shoot")
				await frames(45)
				assert("gatling" not in a.heard and "barrel_brake" in a.heard)
				assert(not get_first_node_in_group("playing_barrel_drive"))
				Input.action_press("shoot")
				await frames(9)
				motor = get_first_node_in_group("playing_barrel_drive")
				var peak: float = motor.pitch_scale
				var start: int = a.heard.barrel_catch
				Input.action_release("shoot")
				await frames(16)
				assert(motor.pitch_scale > 0 and motor.pitch_scale < peak)
				Input.action_press("shoot")
				await frames(4)
				assert(is_equal_approx(motor.pitch_scale, suit.spin) and a.heard.barrel_catch == start)
				await frames(71)
				assert("gatling" in a.heard and motor.pitch_scale == 1.0)
				assert(get_nodes_in_group("playing_barrel_drive") == [motor])
				Input.action_release("shoot")
				await frames(68)
				assert(not get_first_node_in_group("playing_barrel_drive"))
				# Hold through a full burst, the vent and the automatic restart.
				var target = dummy(a, p.position - p.basis.z * 7)
				aim(p, target.position + Vector3.UP * 1.3)
				Input.action_press("shoot")
				for frame in 480:
					await physics_frame
					if suit.jammed > 0:
						break
				assert("vent_gun" in a.heard)
				await frames(70)
				assert(suit.jammed > 0 and suit.spin == 0 and not get_first_node_in_group("playing_barrel_drive"))
				await frames(78)
				assert(suit.spin == 1 and get_node_count_in_group("playing_barrel_drive") == 1)
				Input.action_release("shoot")
				suit.leave()
				await frames(20)
				assert(not get_first_node_in_group("playing_barrel_drive"))
				return true
			if which == "ram_brute":
				var e = dummy(a, p.position - p.basis.z * 1.8, "brute")
				e.health = 5000
				e.max_health = 5000
				await frames(3)
				suit.clang(e, p.basis.z, 4.0)
				for i in 78:
					suit.grinds(e, p.basis.z)
					await physics_frame
				assert(get_first_node_in_group("playing_hull_grind"))
				suit.ram_way = -p.basis.z
				suit.bowls_over(e)
				await frames(156)
				assert(not get_first_node_in_group("playing_hull_grind"))
				for cue in ["hull_stop", "cab_shake", "hull_bowl", "brute_cut", "brute_flat"]:
					assert(cue in a.heard, cue)
				var walker = dummy(a, p.position - p.basis.z * 1.5)
				suit.tramples(walker, -p.basis.z, 3.0)
				await frames(47)
				assert("hull_body" in a.heard)
				return true
			if which == "vise":
				for kind in ["walker", "brute"]:
					var e = dummy(a, p.position - p.basis.z * 2.4, kind)
					e.health = 5000
					e.max_health = 5000
					await frames(4)
					Input.action_press("aim")
					await frames(125)
					Input.action_release("aim")
					await frames(38)
				for cue in ["pane_hand", "claw_bite", "cage_gives", "vise_cry", "vise_choke", "vise_wet",
						"vise_burst", "vise_spray", "vise_fury", "vise_pain", "vise_panic", "vise_tear"]:
					assert(cue in a.heard, cue)
				return true
			if which == "pane":
				a.city.want = a.city.WEATHER.rain
				a.city.now.rain = 1.0
				await frames(68)
				suit.hit(25, p.position - p.basis.z * 1.8)
				await frames(48)
				suit.burnt(p.position - p.basis.z * 2.5 + Vector3.UP)
				await frames(49)
				for k in 4:
					suit.crack(Vector2(0.31, -0.12))
					await frames(37)
				for cue in ["pane_rain", "pane_hand", "pane_bite", "pane_split", "pane_breath"]:
					assert(cue in a.heard, cue)
				suit.leave()
				await frames(32)
				for cue in ["pane_rain", "pane_breath"]:
					assert(not get_first_node_in_group("playing_" + cue))
				return true
			Input.action_press("forward")
			await create_timer(1.4).timeout
			Input.action_release("forward")
			Input.action_press("shoot")
			await create_timer(0.94).timeout
			suit.heat = 0.99
			await create_timer(0.3).timeout
			Input.action_release("shoot")
			await create_timer(0.46).timeout
			assert("gatling" in a.heard and "vent_gun" in a.heard, str(a.heard.keys()))
			suit.go_critical()
			await create_timer(3.7).timeout
			assert("ejector" in a.heard and "core_burst" in a.heard)
			assert("flywheel" in a.heard and get_node_count_in_group("playing_flywheel") == 0)
			assert("barrel_brake" in a.heard and not get_first_node_in_group("playing_barrel_drive"))
		"ram":
			var giant = put.call("boss", 1.5, 7)
			giant.set_physics_process(false)
			for act in ["knock", "knock", "burst", "grip", "draws"]:
				giant.deed(act, giant.position, Vector3.FORWARD, 0.82)
				await create_timer(0.85).timeout
			assert("buried_fist" in a.heard and "stone_lid" in a.heard and "unchained" in a.heard)
		"company":
			var start: Vector3 = p.position
			for x: int in [-20, 10, -3]:
				a.sounds.outside_shot("gun_pistol", start + Vector3(x, 1.3, -2), 1.0, 0.0, 8)
				await create_timer(0.56).timeout
			a.sounds.outside_shot("gun_pistol", start + Vector3(8, 1.3, -1), 1.0, 0.0, 8)
			assert(a.play("gun_pistol") and "gun_pistol_8" in a.heard)
			await create_timer(0.49).timeout
			a.play("mate_down", start + Vector3(9, 1.0, 3))
			await create_timer(0.9).timeout
			p.god = false
			p.health = 80
			p.hurt(30, start + Vector3.LEFT)
			await create_timer(0.72).timeout
			p.health = 0
			p.down = true
			p.fall.knock_down(Vector3.BACK)
			a.play("down")
			await create_timer(2.1).timeout
			for i in 180:
				a.sounds.hauling_up(i / 180.0, (i + 1) / 180.0)
				await physics_frame
			p.get_up(40)
			await create_timer(1.5).timeout
			for cue in ["winded_hit", "on_back", "out_cold", "heart", "cloth_grab", "pull_strap", "lift_mate", "help_up"]:
				assert(cue in a.heard, cue)
		"archery":
			p.endless = false
			for weapon: String in ["bow", "crossbow"]:
				p.guns.assign([a.Guns.make(weapon, 2 if weapon == "bow" else 0)])
				p.loadout.equip(0)
				p.camera.rotation.x = -0.21
				await create_timer(0.45).timeout
				Input.action_press("shoot")
				await create_timer(1.78 if weapon == "bow" else 0.14).timeout
				Input.action_release("shoot")
				await create_timer(2.4).timeout
			assert("taut" in a.heard and "unspool" in a.heard and "bolt" in a.heard, str(a.heard.keys()))
		"corner_paid":
			await hang(a)
			var c = a.crane
			var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
			var mid: Vector3 = c.middle + a.level.position
			var cash: int = a.cash
			var posts: Array = c.posts.filter(func(q): return (q - c.middle).dot(mine.way) < 2)
			posts.sort_custom(func(x, y): return x.distance_to(c.middle) < y.distance_to(c.middle))
			stand_at(a, p, a.level.position + posts[0] - Vector3.UP * 1.12 - mine.way * 0.6)
			a.lean.clutched = a.lean.CLUTCHES
			c.gives(c.chains.find(mine))
			for k in 12:
				zombie_at(a, "walker", mid + mine.way * (6 + floorf(k / 4.0) * 2) + mine.way.cross(Vector3.UP) * (k % 4 * 2 - 3))
			await frames(3)
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
			await frames(180)
			assert(a.lean.grip != null and c.falling and a.cash == cash and "corner_tally" not in a.heard)
			await frames(460)
			assert(c.gone_down > 0 and c.owed == 0 and a.cash > cash)
			assert(a.heard.winch_horn < a.heard.corner_tally and a.heard.corner_tally < a.heard.brake_seats)
			assert(not get_first_node_in_group("playing_winch"))
		"hull_slope":
			stand_at(a, p, Vector3(18, 0, 17))
			p.kit.add("mech")
			p.kit.begin(0)
			await frames(235)
			var suit = p.kit.flying[0]
			assert(suit.mood == "open")
			a.box(a.game, suit.position + Vector3(0, 2, -5.5), Vector3(9, 4, 0.5), null)
			a.lean.to(Vector3.FORWARD, 22.0, 13.0, 3.3)
			for frame in 240:
				await physics_frame
				if "steel_bump" in a.heard:
					break
			assert("steel_bump" in a.heard and a.heard.hull_slide < a.heard.steel_bump)
			a.lean.to(Vector3.ZERO, 0, 13.0, 5.0)
			await frames(145)
			assert(not get_first_node_in_group("playing_hull_slide"))
		"chain", "heel_free", "heel_lost":
			await hang(a)
			var c = a.crane
			var mine: Dictionary = c.chains.filter(func(x): return x.yours)[0]
			var near: Array = c.posts.filter(func(q): return ((q - mine.at) * Vector3(1, 0, 1)).length() < 11)
			p.position = a.level.position + near[0] - Vector3.UP * 1.12 - mine.way * 1.6
			p.rotation.y = atan2(-mine.way.x, -mine.way.z)
			Input.action_press("forward")
			c.gives(c.chains.find(mine))
			await frames(6)
			Input.action_press("use")
			await frames(3)
			Input.action_release("use")
			await frames(114)
			assert(a.lean.grip != null and c.falling and "shackle_burst" in a.heard and "corner_gives" in a.heard)
			Input.action_release("forward")
			assert("post_grip" in a.heard)
			if which in ["heel_free", "heel_lost"]:
				var e = dummy(a, p.position + mine.way)
				a.lean.has_your_leg(e)
				await frames(62)
				assert(a.heard.ankle_jolt < a.heard.boot_pull and "post_slip" in a.heard)
				if which == "heel_free":
					p.blows.melee()
					await frames(30)
					assert(a.lean.clutch == null and a.lean.grip != null and "boot_clear" in a.heard)
				else:
					await frames(141)
					assert("post_lost" in a.heard and "boot_clear" not in a.heard)
					await frames(30)
					assert("soles_slide" in a.heard)
			await frames(524)
			assert(not c.falling and not get_node_count_in_group("playing_winch"))
			for cue in ["groan_steel", "drum_slips", "winch_horn", "winch", "brake_seats"]:
				assert(cue in a.heard, cue)
			assert("siren" not in a.heard and "gears" not in a.heard)
			if which == "chain":
				assert("corner_tally" not in a.heard)
		"rig":
			for floor_number in range(1, 101):
				if a.Floors.shell(a.tower_seed, floor_number) == "rig" and a.Rig.of(a.tower_seed, floor_number).kind != "stacks":
					a.go_to_floor(floor_number)
					break
			a.timer = 1e9
			var rig = a.rig
			assert(rig and rig.flare)
			var high: Vector3 = Vector3.ZERO
			var low: Vector3 = Vector3.ZERO
			for d: Vector3i in rig.rig.decks:
				var at: Vector3 = rig.to_global(rig.nav.get_point_position(rig.ids[d]))
				if d.y < 0:
					low = at
			for d: Vector3i in rig.rig.decks:
				var at: Vector3 = rig.to_global(rig.nav.get_point_position(rig.ids[d]))
				if d.y > 0 and (high == Vector3.ZERO or at.distance_to(low) < high.distance_to(low)):
					high = at
			assert(rig.on_grating(high) and rig.on_grating(low))
			assert(not rig.on_grating(low + Vector3.UP * rig.HIGH))
			p.position = high
			await create_timer(0.6).timeout
			for i in 4:
				p.pace = 1.0
				p.plant()
				await create_timer(0.35).timeout
			for i in 3:
				a.play("shuffle", low)
				await create_timer(0.49).timeout
			p.position = low
			for i in 4:
				a.play("scramble", high)
				await create_timer(0.32).timeout
			await create_timer(1.7).timeout
			for cue: String in ["deck", "bridge_step", "underfoot", "drill_pipe", "gas_jet", "stay"]:
				assert(cue in a.heard, cue)
			a.go_to_floor(1)
			await create_timer(0.4).timeout
			assert(not get_node_count_in_group("playing_drill_pipe") and not get_node_count_in_group("playing_gas_jet"))
		"dead_rain", "bluebottles":
			seed(812)
			var rain := which == "dead_rain"
			a.go_to_floor(2 if rain else 1)
			a.timer = INF
			a.alive = 100
			for k in 6:
				var e = put.call("walker", 0, 4)
				e.crawling = false
				e.position = a.by_stairs(k % 3 - 1.0, 3.0 + k / 3 * 1.3) + Vector3.UP * a.floor_y(a.wave)
				a.slay(e)
			await frames(144)
			if rain:
				a.go_to_floor(1)
				a.timer = INF
				var site = a.mason.ask(2, {remembered = true})
				site.finish()
				assert(site.dead.size() >= 3, str(site.dead.size()))
				var first: Vector3 = site.dead[0].parts[0].position
				p.position = first * Vector3(1, 0, 1) + Vector3.RIGHT * 1.4
				a.next = site.root
				a.next.show()
				a.choose_way(a.Floors.other_way(a.tower_seed, 2))
				assert(site.dead.is_empty())
				await frames(28)
				assert(get_first_node_in_group("playing_falling_dead"))
				await frames(130)
				assert("rain_body" in a.heard and a.heard.rain_body > a.heard.falling_dead, str(a.heard.keys()))
				assert(not get_first_node_in_group("playing_falling_dead"))
			else:
				a.go_back(1)
				for frame in 600:
					if a.vigil:
						break
					await physics_frame
				a.vigil.after = 30
				var swarms = a.level.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n): return n.get_script() == a.Memory.Flies)
				assert(swarms.size() == 1)
				var flies = swarms.front()
				var at: Vector3 = flies.global_position + flies.over.front()
				p.position = at + Vector3.RIGHT * 8
				await frames(23)
				assert(not get_first_node_in_group("playing_bluebottle"))
				p.position = at + Vector3.RIGHT * 0.6
				await frames(78)
				assert(get_node_count_in_group("playing_bluebottle") == 1)
				p.position = at + Vector3.RIGHT * 8
				await frames(50)
				assert(not get_first_node_in_group("playing_bluebottle"))
				p.position = at + Vector3.RIGHT * 0.6
				await frames(66)
				assert(get_node_count_in_group("playing_bluebottle") == 1)
			a.go_to_floor(3)
			a.timer = INF
			await frames(78)
			for cue in ["bluebottle", "tube", "falling_dead", "rain_body"]:
				assert(not get_first_node_in_group("playing_" + cue), cue)
		"vigil":
			# Leave several bodies in the open and one coffin by the stairs, then use the console's back command.
			seed(812)
			a.go_to_floor(1)
			a.timer = 1e9
			a.alive = 1000
			for i in 6:
				var e = put.call("walker", 0, 4)
				e.crawling = false
				e.position = a.by_stairs((i % 3 - 1) * 2.0, 1.0 + i / 3 * 2.0)
				a.slay(e)
			a.memory.turned_down.append([a.Shop.PERKS.keys()[0], a.by_stairs(2.6, 4.9), 0.0])
			await create_timer(2.6).timeout
			a.go_back(1)
			for i in 600:
				if a.vigil and a.vigil.begun:
					break
				await physics_frame
			var v = a.vigil
			assert(v and v.begun and v.boxed and v.awake and v.asleep)
			v.knocks = 0.5
			v.strikes = 30.0
			await create_timer(2.1).timeout
			assert("eyes_open" in a.heard)
			v.awake[0].e.sever(1, Vector3.UP)
			await create_timer(0.6).timeout
			assert("rest_easy" in a.heard)
			p.position = a.by_stairs(0, 10) + Vector3.UP * 0.05
			v.lots = 1
			for i in 6:
				v.steal()
				if v.moved:
					break
			p.position = a.by_stairs(0, 7) + Vector3.UP * 0.05
			await create_timer(6.9).timeout
			for cue: String in ["blood_trail", "lid_taps", "lid_blow", "nail_slip", "nailstorm", "unboxed", "dead_air"]:
				assert(cue in a.heard, cue)
		"black_room":
			a.go_to_floor(3)
			a.timer = 1e9
			a.go_back(3)
			for i in 600:
				if a.vigil and get_node_count_in_group("last_lamps"):
					break
				await physics_frame
			var lamp = get_first_node_in_group("last_lamps")
			assert(lamp)
			a.vigil.after = 30
			p.position = lamp.global_position + Vector3.RIGHT - Vector3.UP * (lamp.position.y - 0.05)
			await create_timer(2.3).timeout
			assert(a.gloom == 1 and "starter_tick" in a.heard and "cold_drip" in a.heard)
			lamp.goes_out()
			await create_timer(2.1).timeout
			assert("flashover" in a.heard and "filament" in a.heard and not get_node_count_in_group("playing_tube"))
			a.vigil.over = true
			a.floor_cleared()
			await create_timer(4.2).timeout
			assert("settling" in a.heard and "let_go" in a.heard)
			a.go_to_floor(1)
			a.timer = 1e9
			await create_timer(1.1).timeout
			assert(a.gloom == 0)
		"last_diesel":
			a.go_to_floor(4)
			a.timer = 1e9
			a.go_back(4)
			for i in 600:
				if a.vigil and a.relic:
					break
				await physics_frame
			var old = a.relic
			assert(old and old.old and a.vigil)
			a.vigil.after = 30
			p.position = old.rigs[0].to_global(Vector3(0, 0, 1.4))
			await create_timer(1.1).timeout
			for i in old.LAST_PULLS:
				old.pull(0)
				await create_timer(0.7).timeout
			assert("rust_start" in a.heard and "afterfire" in a.heard and "spent_motor" in a.heard)
			await create_timer(old.LAST - 1).timeout
			assert("starved" in a.heard and "fuel_cut" not in a.heard)
			await create_timer(1.4).timeout
			assert("fuel_cut" in a.heard and not get_node_count_in_group("playing_spent_motor"))
			assert("idle_motor" not in a.heard)
		"crane_claw", "claw_miss", "claw_shot":
			await hang(a, 35)
			var h = a.Haunt.of(a)
			var c: Vector2i = a.map.keys().filter(func(k: Vector2i) -> bool:
				return range(9).all(func(i: int) -> bool: return a.map.get(k + Vector2i(i % 3 - 1, i / 3 - 1), " ") == "."))[0]
			var mid: Vector3 = a.cell_center(c.x, c.y) + a.level.position
			stand_at(a, p, mid)
			await frames(33)
			p.safe = 0
			h.begin(101, "claw", mid + Vector3.FORWARD * 2.0, mid, Vector2i.MAX)
			await frames(66)
			var hand = h.touches[0].hand
			assert(hand.middle().y > mid.y + 4.0)
			if which == "claw_shot":
				h.struck(hand, hand.middle())
			elif which == "claw_miss":
				stand_at(a, p, mid + Vector3.BACK * 2.2)
			await frames(78)
			if which == "crane_claw":
				assert(p.holds.has("leg") and p.position.y > mid.y + 0.8)
				Input.action_press("dodge")
				await frames(3)
				Input.action_release("dodge")
			await frames(125)
			assert(not p.holds.has("leg") and h.touches.is_empty())
			assert(a.heard.claw_feed < a.heard.claw_yawn and "stone_scream" not in a.heard)
			if which == "claw_shot":
				assert(a.heard.claw_yawn < a.heard.claw_spall and "claw_crash" not in a.heard)
			else:
				assert(a.heard.claw_yawn < a.heard.claw_plunge and a.heard.claw_plunge < a.heard.claw_crash)
				assert(a.heard.claw_shut < a.heard.claw_reel)
			for cue in ["claw_load", "collar_hook", "collar_torn"]:
				assert((cue in a.heard) == (which == "crane_claw"), cue)
		"stone_hand":
			a.go_to_floor(1)
			a.timer = 1e9
			p.position = a.by_stairs(0, 6)
			var h = a.Haunt.of(a)
			await create_timer(0.45).timeout
			assert(h.try_out("slap"))
			await create_timer(4.8).timeout
			for cue: String in ["ledge_grip", "tower_swing", "flat_palm", "slab_return", "finger_grooves"]:
				assert(cue in a.heard, cue)
			assert(h.try_out("slap"))
			for i in 3:
				await create_timer(0.28).timeout
				var hand = h.touches[0].hand
				h.struck(hand, hand.middle())
			await create_timer(1.4).timeout
			assert("hand_chips" in a.heard and "stone_scream" in a.heard)
			var foot: Vector3 = p.position
			h.begin(103, "rise", foot - p.basis.z * 4, foot, Vector2i.MAX)
			await create_timer(3).timeout
			assert("fault_split" in a.heard and "grab_ankle" in a.heard)
		"tower_name":
			a.hud.lie_down()
			var g = a.hud.grave
			a.playing = false
			await frames(18)
			a.set_process(false) # headless play would close the menu every frame
			g.open("menu")
			g.shows_code = true
			g.cut_code("https://example.invalid/#tower")
			await frames(158)
			assert(g.holes.visible_instance_count == g.pits.size(), str([g.how, g.lies_over, g.chipped, g.pits.size(), g.holes.visible_instance_count]))
			var h = a.Haunt.of(a)
			h.comes(2)
			await frames(85)
			h.rattle()
			await frames(63)
			h.leaves()
			await frames(99)
		"tower_voice", "tower_steps", "tower_above":
			a.go_to_floor(1)
			a.timer = INF
			a.to_spawn = 0
			await frames(6)
			stand_at(a, p, Vector3(18, 0, 18))
			a.alive = 100
			var h = a.Haunt.of(a)
			h.comes(1)
			await frames(90)
			if which == "tower_voice":
				h.laughs()
				await frames(128)
				var e = dummy(a, p.position - p.basis.z * 4)
				assert(h.try_out("hold"))
				await frames(55)
				e.hurt(20)
				await frames(125)
			elif which == "tower_steps":
				h.begin(301, "knock", p.position + p.basis.z * 7, Vector3.RIGHT, Vector2i.MAX)
				await frames(200)
				h.begin(302, "knock", p.position, Vector3.RIGHT, Vector2i.MAX)
				h.touches[-1].wall = [p.position + p.basis.x * 3 + Vector3.UP, -p.basis.x]
				await frames(108)
			else:
				a.alive = 0
				a.floor_cleared()
				await frames(132)
				h.above(p.position + p.basis.x * 4, false)
				await frames(160)
				h.above(p.position, true)
				await frames(80)
			h.leaves()
			await frames(98)
			var deeds := {"tower_steps": ["false_heel", "false_toe", "hollow_knock"], "tower_above": ["ceiling_walk", "trap_set"],
				"tower_voice": ["tower_laugh", "strings_in", "strings_out"]}
			for cue in deeds[which] + ["tower_wakes", "tower_chest", "tower_air", "tower_leaves"]:
				assert(cue in a.heard, str([cue, a.heard.keys()]))
		"tower":
			a.go_to_floor(1)
			a.timer = 1e9
			p.position = a.by_stairs(0, 6)
			var h = a.Haunt.of(a)
			await create_timer(0.4).timeout
			assert(h.try_out("lamp"))
			await create_timer(1.5).timeout
			assert("glass_fist" in a.heard)
			h.begin(101, "sky", p.position + Vector3.RIGHT * 2, p.position, Vector2i.MAX)
			await create_timer(3.35).timeout
			assert("hair_rise" in a.heard and "ground_strike" in a.heard)
			var e = put.call("walker", 1, 6)
			assert(h.try_out("dark"))
			await create_timer(2).timeout
			assert("total_dark" in a.heard and a.sounds.ambience.volume_db < -45)
			await create_timer(2.4).timeout
			assert("surge_back" in a.heard and "closer" in a.heard)
			if is_instance_valid(e):
				e.queue_free()
			a.go_to_floor(2)
			a.timer = 1e9
			await create_timer(0.4).timeout
			var key: Vector2i = a.shell.doors.keys()[0]
			var d: Dictionary = a.shell.doors[key]
			p.position = d.node.global_position + d.along * 2.5
			a.shell.open_door(key, d.along, 3.0)
			await create_timer(0.63).timeout
			h.begin(102, "door", d.node.global_position, Vector3.ZERO, key)
			await create_timer(1.5).timeout
			assert("sealed_in" in a.heard and "slam_door" in a.heard)
			var cell: Vector2i = a.shell.covered.keys()[0]
			var spot: Vector3 = a.cell_center(cell.x, cell.y) + Vector3.UP * a.level.position.y
			p.position = spot + Vector3.RIGHT * 2
			h.begin(103, "roof", spot, Vector3.ZERO, cell)
			await create_timer(2.8).timeout
			assert("stone_nails" in a.heard)
			a.go_to_floor(3)
			a.timer = 1e9
			await create_timer(0.4).timeout
			h.begin(104, "steam", p.position + Vector3.RIGHT, p.position + Vector3.RIGHT * 4, Vector2i.MAX)
			await create_timer(1.8).timeout
			assert("steam_line" in a.heard and get_node_count_in_group("playing_scaled_pipe"))
			h.leaves()
			await create_timer(0.24).timeout
			assert(not get_node_count_in_group("playing_scaled_pipe"))
		"box":
			var box = a.yard.stand("box", "", p.position + Vector3.FORWARD * 1.55, 0.0, 0.0)
			a.cash = 0
			await frames(42)
			assert(box.price() > 0 and "lot" not in a.heard)
			box.use()
			await frames(23)
			assert("lot" in a.heard and not p.reach.dark)
			var hole = box.hole
			hole.shows("opens")
			await create_timer(0.7).timeout
			for what: String in ["rag", "rounds", "hair", "wet", "warm", "lure", "steel"]:
				hole.shows(what, Color("62ffff"))
				await create_timer(1.85 if what == "lure" else 0.92).timeout
				if what == "lure":
					assert("false_light" in a.heard and "steel_find" not in a.heard)
			hole.shows("")
			hole.shows("rustle")
			await create_timer(0.62).timeout
			hole.shows("holds")
			await create_timer(1.2).timeout
			hole.shows("nips")
			await create_timer(0.75).timeout
			for what: String in ["tugs", "gulps", "bites", "chews", "shot", "breaks"]:
				hole.shows(what)
				await create_timer(1.0).timeout
			for cue: String in ["rag_fold", "loose_rounds", "hair_tight", "wet_palm", "hand_breath", "steel_find", "box_holds", "box_nip", "tooth_steel", "gun_gulp", "box_maul", "box_pain", "box_burst"]:
				assert(cue in a.heard, cue)
		"box_sleeve", "fourth", "full_hand":
			a.wave = 6
			a.cash = 9999
			p.position = Vector3(18.1, 0, 17.5)
			a.yard.stand("box", "", Vector3(18, 0, 16), 0.0, 0.0)
			await create_timer(1.1).timeout
			Input.action_press("use")
			await create_timer(0.13).timeout
			p.reach.dark.wakes = 1e6
			p.reach.dark.wait = 1e6
			await create_timer(0.75).timeout
			p.reach.deep = 0.5
			if which != "box_sleeve":
				var dark = p.reach.dark
				dark.snaps = dark.PATIENCE
				dark.wakes = 0.0
				await frames(2)
				dark.breath = 1.0
				if which == "full_hand":
					dark.thing = {what = "rounds"}
				Input.action_release("use")
				await frames(128)
				assert(dark.snaps == 4 and "box_burst" in a.heard and "box_escape" in a.heard)
				assert(p.holds.has("throat") == (which == "fourth"))
				return true
			p.reach.got = {what = "arm"}
			p.reach.leave()
			Input.action_release("use")
			await create_timer(2.5).timeout
			assert(p.reach.clings() and "climb_sleeve" in a.heard)
			p.reach.climbs = 0.98
			p.reach.heave = 0
			p.reach.choke = 0.3
			await create_timer(1.1).timeout
			p.blows.melee()
			await create_timer(0.81).timeout
			p.blows.melee()
			await create_timer(1).timeout
			assert("windpipe" in a.heard and "club_free" in a.heard)
		"arm_club", "head_club", "stone_club", "club_drop":
			const Club := preload("res://game/club.gd")
			stand_at(a, p, Vector3(18, 0, 20))
			a.alive = 50
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			await frames(30)
			var code := Club.code_for("gargoyle" if which == "stone_club" else "walker", 0, 0)
			var part := "head" if which == "head_club" else "arm0"
			var club := Club.new(p, part, code, p.camera.global_transform.translated_local(Vector3(-0.4, -0.3, -0.7)))
			await frames(26)
			p.blows.melee()
			await frames(46)
			assert(Club.worn_of(club.code) == 0 and p.holds.has("club"))
			if which == "club_drop":
				p.holds.drop("club")
			else:
				for n in Club.WORN + 1:
					clear(a)
					var e = dummy(a, p.position - p.basis.z * 1.9)
					e.attack = 99
					p.blows.melee()
					await frames(48)
					assert(e.health < 100000 and Club.worn_of(club.code) == mini(n + 1, Club.WORN))
			await frames(59)
			assert(not p.holds.has("club"))
			assert(("loose_club" in a.heard) == (which == "club_drop"))
			if which != "club_drop":
				var cue: String = {"head_club": "jaw_club", "stone_club": "club_stone", "arm_club": "arm_flop"}[which]
				assert(cue in a.heard and "club_bone" in a.heard and "club_split" in a.heard)
				assert(("club_peel" in a.heard) == (which != "stone_club"))
		"tip_over":
			a.wave = 1
			stand_at(a, p, a.cell_center(a.area.position.x + 8, a.area.position.y) + Vector3(0, 0, 3))
			p.rotation.y = 0
			a.alive = 50
			var e = dummy(a, p.position - p.basis.z * 1.45)
			e.attack = 99
			await frames(14)
			p.grabs.take_throat(e)
			await frames(35)
			Input.action_press("forward")
			await frames(70)
			Input.action_release("forward")
			assert(p.holds.has("throat") and p.holds.on.throat.at_edge(1.9))
			p.holds.on.throat.drop()
			await frames(204)
			assert("tip_cry" in a.heard and (not is_instance_valid(e) or e.position.y < -2))
		"throat":
			a.wave = 1
			p.endless = false
			p.position = Vector3(18, 0, 20)
			p.guns.assign([a.Guns.make("pistol")])
			p.loadout.equip(0)
			p.weapon().ammo = 5
			var e = put.call("walker", 0, 1.4)
			e.crawling = false
			e.health = 100000
			e.max_health = e.health
			await create_timer(0.5).timeout
			p.grabs.take_throat(e)
			await create_timer(1.2).timeout
			assert(p.holds.has("throat") and "neck_slap" in a.heard)
			Input.action_press("reload")
			await create_timer(0.15).timeout
			Input.action_release("reload")
			await create_timer(2.2).timeout
			assert("belt_seat" in a.heard and "rack_teeth" in a.heard, str(a.heard.keys()))
			Input.action_press("aim")
			await create_timer(0.8).timeout
			assert(p.holds.on.throat.ready())
			p.shots.shoot(p.weapon())
			Input.action_release("aim")
			await create_timer(1.35).timeout
			assert("chin_shot" in a.heard)
		"strays", "heel_grave", "stray_kick", "stray_stamp":
			stand_at(a, p, Vector3(18, 0, 18))
			a.wave = 3
			a.alive = 80
			a.spawns.assign([Vector3(18, 0, 25)])
			var r = a.rest
			await frames(14)
			if which == "heel_grave":
				r.inside = r.scraps(r.DEEP)
				r.open_up(p.position - p.basis.z)
				await frames(62)
				for n in r.DEEP:
					p.stamina = 1.0
					p.blows.melee()
					await frames(48)
				await frames(144)
				assert(r.caved and r.can_take(), str([r.inside.size(), r.pulped, r.gift.size()]))
				r.take()
				await frames(74)
				for cue in ["heel_lift", "heel_pulp", "buried_crush", "soil_caves", "gift_arm", "gift_taken"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
			else:
				var parts := [3, 4, 1, 8] if which == "strays" else [3]
				for n in parts:
					var at: Vector3 = p.position - p.basis.z * (2 if which == "strays" else 0.8)
					var e = dummy(a, at)
					e.sever(n, Vector3.UP)
					e.remove_from_group("enemies")
					e.queue_free()
					var loose = r.strays[-1]
					loose.b.position = at + Vector3.UP * 0.2
					loose.b.linear_velocity = Vector3.ZERO
					loose.waits = 0.1
					if which == "strays":
						await frames(77)
				if which == "strays":
					await frames(358)
					assert(r.under() > 0, str(a.heard.keys()))
					for cue in ["nerve_jolt", "fingernails", "shin_flop", "floor_teeth", "stub_flip", "dives_in"]:
						assert(cue in a.heard, str([cue, a.heard.keys()]))
				else:
					await frames(48)
					p.camera.rotation.x = -1.1 if which == "stray_stamp" else 0.0
					assert(r.for_boots())
					p.blows.melee()
					await frames(93)
					assert(("heel_pulp" if which == "stray_stamp" else "heel_flick") in a.heard)
		"heap_run", "heap_blind", "heap_heads", "heap_arms", "heap_throw":
			stand_at(a, p, Vector3(18, 0, 18))
			p.god = true
			a.wave = 3
			a.alive = 80
			a.rest.met = true
			var all := []
			var counts := [4, 0 if which == "heap_throw" else 6, 4, 3]
			if which == "heap_blind":
				counts[3] = 0
			var groups := [["chest"], ["thigh0", "shin0"], ["arm1", "hand1"], ["head"]]
			for j in groups.size():
				for k in counts[j]:
					var bones: Array = groups[j].map(func(part: String): return a.rest.scrap("walker", k % 4, part))
					all.append({id = all.size(), worth = 1, bones = bones})
			var e = a.make_enemy("heap")
			e.plan = a.rest.arrange(all)
			e.position = Vector3(18, 0, 11)
			a.game.add_child(e)
			e.t = e.COMES.slams - 0.02
			await frames(4)
			e.groan = 0.1
			e.next_run = 99.0
			e.way = Vector3.BACK
			if which == "heap_arms":
				await frames(48)
				e.position = p.position + Vector3.FORWARD * 1.7
				e.takes_hold()
				await frames(40)
				for k in 2:
					p.blows.melee()
					await frames(46)
				await frames(65)
				for cue in ["sewn_grip", "ear_bite", "skull_butt", "sewn_loose"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
				return true
			if which == "heap_heads":
				await frames(69)
				e.drop(e.limbs.front())
				await frames(29)
				while e.skulls:
					e.drop(e.skulls.front())
					await frames(33)
				e.heard = Vector3.INF
				e.notices(p.position + Vector3.RIGHT * 6)
				await frames(53)
				e.drop(e.links[1])
				await frames(57)
				a.slay(e)
				await frames(134)
				for cue in ["sewn_arm", "sewn_head", "last_throat", "heap_listens", "thread_break", "heap_folds", "back_unzips", "last_chest"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
				return true
			if which == "heap_throw":
				a.heard.erase("heap_slam")
				e.attack = 0
				e.next_fling = 0
				await frames(136)
				e.begin("rears")
				await frames(80)
				a.slay(e)
				await frames(149)
				for cue in ["heap_spring", "heap_flung", "heap_slam", "heap_swipe", "teeth_clash", "heap_unwinds", "last_chest"]:
					assert(cue in a.heard, str([cue, a.heard.keys()]))
				return true
			await frames(85)
			e.begin("paws")
			e.warn_of_rush()
			await frames(95)
			e.deed("crashes", e.position, e.way, 1.0)
			e.begin("heaves")
			await frames(94)
			for cue in ["heap_rush", "heap_wall", "heap_pile", "heap_winded" if e.skulls else "heap_leaks"]:
				assert(cue in a.heard, str([cue, a.heard.keys()]))
		"burrow", "no_skulls":
			a.go_to_floor(3)
			a.timer = INF
			await frames(8)
			clear(a)
			a.alive = 20
			var r = a.rest
			var at: Vector3 = a.by_stairs(0, 6)
			at.y = a.floor_y(3)
			p.position = at
			r.inside = r.scraps(12, 3)
			if which == "no_skulls":
				r.inside = r.inside.filter(func(remains): return r.name_of(remains.bones[0]) != "head")
			r.open_up(at + Vector3.LEFT * 5)
			await frames(51)
			assert(get_node_count_in_group("playing_breathing_grave") == 1)
			r.digs_on(at + Vector3.RIGHT * 4.5)
			await frames(39)
			assert(get_node_count_in_group("playing_under_tiles") == 1 and get_node_count_in_group("playing_breathing_grave") == 0)
			await frames(72)
			var heap = r.rise(true)
			assert(heap and r.digs < 0)
			await frames(275)
			for cue in ["hole_wakes", "burrow_in", "grave_buckles", "grave_splits"]:
				assert(cue in a.heard, cue)
			assert(("neck_stumps" if which == "no_skulls" else "heap_wakes") in a.heard)
			assert(get_node_count_in_group("playing_under_tiles") == 0 and get_node_count_in_group("playing_breathing_grave") == 0)
		"help_friend":
			p.down = true
			for k in 180:
				a.sounds.hauling_up(float(k) / 180, float(k + 1) / 180)
				await physics_frame
			p.get_up(40)
			await frames(78)
			for cue in ["cloth_grab", "pull_strap", "lift_mate", "help_up"]:
				assert(cue in a.heard, cue)
			assert("rush_out" not in a.heard)
		"join_power", "join_loading":
			a.go_to_floor(4)
			a.timer = INF
			var goal = a.goal
			p.position = goal.rigs[1].to_global(Vector3(0, 0, 1.4))
			await frames(22)
			var bank: Dictionary = a.Sfx.all
			var idle: Array = bank.idle_motor
			if which == "join_loading":
				bank.erase("idle_motor")
			goal.catch_up([[0.0, 1.0, 0.0], 0, false, 4.0, 0.0])
			await frames(12)
			bank.idle_motor = idle
			await frames(74)
			assert(get_node_count_in_group("playing_idle_motor") == 1, str(a.heard.keys()))
			assert("breaker" not in a.heard and "diesel" not in a.heard and "sputter" not in a.heard, str(a.heard.keys()))
			goal.catch_up([[1.0, 1.0, 1.0], 0, true, 8.0, 0.0])
			await frames(68)
			assert(get_node_count_in_group("playing_idle_motor") == 3 and "breaker" not in a.heard)
			a.go_to_floor(1)
			a.timer = INF
			await frames(76)
			assert(not get_first_node_in_group("playing_idle_motor"))
		"power_tide":
			a.go_to_floor(4)
			p.god = true
			a.timer = 0.6
			var goal = a.goal
			p.position = goal.rigs[0].to_global(Vector3(0, 0, 1.4))
			await frames(45)
			for pull in goal.PULLS:
				goal.pull(0)
			for frame in 950:
				await physics_frame
				if "many_throats" in a.heard:
					break
			for cue in ["diesel", "idle_motor", "cord_fault", "tide_in", "rush_front", "many_throats"]:
				assert(cue in a.heard, str([cue, a.rush.mood, a.heard.keys()]))
			assert(a.heard.tide_in > a.heard.diesel and a.heard.many_throats > a.heard.tide_in)
			await frames(84)
			a.go_to_floor(1)
			a.timer = INF
			await frames(81)
			assert(not a.rush.dark and not get_first_node_in_group("playing_idle_motor"))
		"crane_tide":
			await hang(a)
			var r = a.rush
			var side: Vector3 = (r.lamps[0].at - p.position) * Vector3(1, 0, 1)
			r.inhale(p.position, side.normalized(), Vector3.ZERO, 3.0, "runners", [])
			await frames(173)
			r.slam()
			await frames(17)
			r.flood()
			await frames(95)
			r.exhale()
			await frames(151)
			for cue in ["tide_in", "cage_dark", "many_boots", "power_cut", "many_throats", "cage_spark", "rush_out"]:
				assert(cue in a.heard, str([cue, r.lamps.size(), a.heard.keys()]))
		"below":
			a.wave = 1
			var rim := an_edge(a)
			var d = a.debt
			stand_at(a, p, rim[0])
			a.alive = 50
			a.hud.known.heap = 1
			a.wave = 3
			d.owe(9)
			a.wave = 1
			look_along(p, rim[1], 1.5)
			await frames(94)
			assert(p.ledge.over == 1, str([p.position, rim, p.ledge.able(), p.ledge.edge, p.camera.rotation.x, d.phase]))
			var r: Dictionary = d.climbing[0]
			assert(is_instance_valid(r.body))
			r.flung = [r.body.position, d.clock]
			await frames(82)
			assert(d.knock_down(d.where(r), Vector3.DOWN * 12, 1.3))
			await frames(247)
			for cue in ["look_over", "wall_load", "wall_chain", "wall_cry", "street_end"]:
				assert(cue in a.heard, str([cue, a.heard.keys()]))
		"elbow", "glass_shot":
			a.go_to_floor(4)
			a.timer = INF
			a.to_spawn = 0
			await frames(16)
			for pane in a.shell.panes:
				var at: Vector3 = a.shell.to_global(pane.at) - pane.out * 0.8
				at.y = a.level.position.y + 0.02
				if p.ledge.find(at, pane.out).get("how") == "glass":
					p.position = at
					p.velocity = Vector3.ZERO
					look_along(p, pane.out)
					if which == "glass_shot":
						await frames(12)
						p.shots.shoot(p.weapon())
						await frames(105)
						assert(pane.broken and "pane" in a.heard)
						a.heard.erase("pane")
						a.heard.erase("gun_pistol")
						p.shots.shoot(p.weapon())
						await frames(40)
						assert("gun_pistol" in a.heard and "pane" not in a.heard)
					else:
						Input.action_press("forward")
						await frames(106)
						Input.action_release("forward")
					assert(pane.broken)
					break
			await frames(40)
			if which == "elbow":
				assert("glass_elbow" in a.heard and "pane" in a.heard)
			else:
				assert("gun_pistol" in a.heard)
		"hearse":
			a.hud.lie_down()
			a.wave = 3
			a.debt.owe(3, 2, false)
			await frames(26)
			a.game_over()
			await frames(554)
			assert(a.hud.grave.strewn.there.size() == 3)
		"first_catch":
			await frames(int(a.debt.SAYS * 60))
			a.debt.heard_below()
			await frames(115)
			assert("wall_load" in a.heard and "still_alive" in a.heard)
		"returning", "return_inside":
			a.go_to_floor(4 if which == "return_inside" else 3)
			a.timer = 0.2
			await frames(3)
			clear(a)
			a.to_spawn = 0
			a.debt.owe(9 if which == "return_inside" else 5)
			a.debt.hush(a.debt.climbing)
			if which == "returning":
				if not a.debt.edges:
					a.debt.survey()
				var bird = put.call("crow", 0, 3)
				bird.sits_down()
				bird.position = bird.seat[0]
				bird.velocity = Vector3.DOWN
				bird.sit(1.0 / 60)
				assert("crow_stone" in a.heard)
			await frames(436)
			assert("vacancy" in a.heard and "hands_over" in a.heard, str([a.debt.phase, a.heard.keys()]))
			if which == "return_inside":
				assert("pane" in a.heard, str(a.heard.keys()))
			assert(a.heard.hands_over - a.heard.vacancy >= (a.debt.HUSH - 0.25) * 1000)
		"rush":
			a.go_to_floor(1)
			a.timer = 1e9
			p.position = a.by_stairs(0, 6)
			var r = a.rush
			r.inhale(p.position, Vector3.LEFT, Vector3.ZERO, 3.0, "crawlers", [])
			await create_timer(2.9).timeout
			r.relent()
			await create_timer(2.2).timeout
			r.inhale(p.position, Vector3.RIGHT, Vector3.ZERO, 3.0, "runners", [])
			await create_timer(2.9).timeout
			r.slam()
			await create_timer(0.21).timeout
			r.flood()
			await create_timer(1.63).timeout
			r.exhale()
			await create_timer(1.41).timeout
			var last = put.call("walker", 1, 5)
			r.turn_last(last)
			await create_timer(2.7).timeout
			a.slay(last)
			await create_timer(1.4).timeout
			for cue: String in ["tide_in", "many_elbows", "false_sigh", "many_boots", "power_cut", "rush_front", "many_throats", "swallows_all", "last_cry", "last_burst"]:
				assert(cue in a.heard, cue)
		"bells":
			for n in [1, 2, 3]:
				a.go_to_floor(n)
				a.timer = 1e9
				var b = a.rush.bell
				p.position = b.under() + b.global_basis.z * 3
				p.position.y = a.floor_y(n) + 0.05
				await create_timer(0.28).timeout
				b.swing(4.8)
				await create_timer(5.45).timeout
				assert(b.strokes >= 5 and "stop_bell" in a.heard)
			for name in ["gallows_bell", "fire_bell", "ship_bell"]:
				assert(name in a.heard, name)
		"escape":
			a.danger.level = 0.89
			a.sounds.tower(1.0)
			assert(a.sounds.tension)
			a.Toll.from_here(a, 5)
			await run_down(a, p, 60 * 85)
			assert(a.over and a.collapse.how == "out")
			assert("last_air" in a.heard and "home_earth" in a.heard)
			await create_timer(7.2).timeout
			assert(a.collapse.wayout.quiet and not a.sounds.ambience.playing and not a.sounds.rain.playing)
			assert(not a.play("groan", p.position))
			assert(not a.sounds.tension)
			for cue in ["shaft_air", "tower_grind", "crate_slide", "pipe_roll", "fall_wind"]:
				assert(not get_first_node_in_group("playing_" + cue))
		"shock", "shock_brute", "shock_stone":
			if which == "shock":
				for i in 7:
					put.call("walker" if i % 2 == 0 else "runner", i % 3 - 1, 2.0 + i * 0.61)
			else:
				var victim = put.call("brute" if which == "shock_brute" else "gargoyle", 0, 3.3)
				victim.rising = 0
				if which == "shock_stone":
					victim.be("ground")
					victim.position = p.position + Vector3(0, 0, -3.3)
			a.shock.discharge(p.position + Vector3(0, 1.4, -2.7))
			await create_timer(2.7).timeout
			assert(get_first_node_in_group("playing_cord_hum"))
			await create_timer(2.7).timeout
			assert(not get_first_node_in_group("playing_cord_hum"))
			for cue in ["cord_fault", "arc_jump", "cord_burn"]:
				assert(cue in a.heard, cue)
			if which == "shock_brute":
				assert("locked_knee" in a.heard and "locked_jaw" in a.heard)
			if which == "shock_stone":
				assert("statue_strain" in a.heard and "strangled" not in a.heard)
		"storm":
			var bolt = a.city.bolt
			var heard: Dictionary = a.heard.duplicate()
			a.city.shooting_star()
			assert(a.heard == heard and a.city.flight == 0.0)
			bolt.strike(p.position + Vector3.RIGHT * (bolt.NEAR + 1))
			assert(not bolt.is_near() and "roof_bolt" not in a.heard)
			await create_timer(3.1).timeout
			assert("city_crack" in a.heard)
			bolt.thunder(0.21, 4, "city_crack", Vector3.ZERO, Vector3.LEFT)
			await create_timer(3.2).timeout
			bolt.thunder(0.94, -2, "city_roll", Vector3.ZERO, Vector3.RIGHT)
			await create_timer(4.2).timeout
			bolt.crawl()
			await create_timer(4.5).timeout
			var rod: Variant = bolt.rod()
			bolt.home(rod if rod != null else p.position + Vector3.RIGHT * 6)
			assert(bolt.is_near() == (bolt.landed.distance_to(p.global_position) < bolt.NEAR))
			await create_timer(5.4).timeout
			for cue in ["sky_tear", "city_roll", "city_crack", "roof_bolt", "lamp_sag"]:
				assert(cue in a.heard)
			assert(is_zero_approx(a.Sfx.blackout.volume_db))
			# A lamp can be too far away to catch the old cut through the clap.
			p.guns.assign([a.Guns.make("rifle")])
			p.loadout.equip(0)
			await frames(42)
			Input.action_press("shoot")
			await frames(36)
			a.heard.erase("city_crack")
			bolt.home(p.position + Vector3.RIGHT * 6)
			for i in 24:
				await physics_frame
				assert(is_zero_approx(a.Sfx.blackout.volume_db))
			assert("gun_rifle" in a.heard and "city_crack" in a.heard)
			assert(get_first_node_in_group("playing_city_crack").bus == "Thunder")
			await frames(100)
			Input.action_release("shoot")
			assert(is_zero_approx(a.sounds.Mixer.dip))
			await frames(96)
		"brass":
			var at: Vector3 = a.by_stairs(0, 6.5) + Vector3.UP * 1.3
			p.position = at - Vector3.UP * 1.3
			for pair in [["pistol", "casing"], ["drone", "drone_brass"], ["minigun", "belt_brass"], ["cannon", "cannon_brass"]]:
				a.heard.erase(pair[1])
				var lands: float = a.brass.out(pair[0], at, Vector3.RIGHT)
				assert(lands > 0 and pair[1] not in a.heard)
				await create_timer(lands + 0.13).timeout
				assert(pair[1] in a.heard)
				await create_timer(0.43).timeout
			a.heard.erase("cannon_brass")
			assert(a.brass.out("cannon", at + Vector3.RIGHT * 300, Vector3.RIGHT) < 0)
			await create_timer(0.97).timeout
			assert("cannon_brass" not in a.heard)
		"blood":
			var at: Vector3 = p.position + Vector3.UP
			a.stains.blood_lands(at, Vector3.RIGHT, 2.6)
			a.stains.blood_lands(at, Vector3.UP, 0.15)
			assert("blood_floor" not in a.heard)
			for i in 3:
				a.play("gore", at)
				a.spray(at, Vector3.DOWN, 0.8 + i * 0.9)
				await create_timer(0.83).timeout
				assert("blood_floor" in a.heard)
				a.heard.erase("blood_floor")
		"pursuit":
			a.go_to_floor(5)
			a.timer = INF
			a.to_spawn = 0
			a.boss_due = false
			var run = preload("res://game/collapse.gd").new(a, 5)
			run.start()
			var slow := INF
			var quick := 0.0
			for i in 1800:
				await physics_frame
				if is_instance_valid(run.roar):
					slow = minf(slow, run.roar.pitch_scale)
					quick = maxf(quick, run.roar.pitch_scale)
				if a.over:
					break
			assert("tower_grind" in a.heard and quick > slow + 0.3)
			assert("tomb_weight" in a.heard and not is_instance_valid(run.roar))
			await create_timer(1.8).timeout
		"deathbell":
			a.go_to_floor(5)
			a.timer = 1e9
			a.to_spawn = 0
			a.boss_due = false
			a.floor_cleared()
			for i in 300:
				if is_instance_valid(a.toll):
					break
				await physics_frame
			assert(is_instance_valid(a.toll))
			var bell = a.toll
			p.position = bell.global_position + bell.global_basis.z * 2.3 + Vector3.UP * 0.05
			p.rotation.y = bell.global_rotation.y
			await create_timer(2.9).timeout
			assert("hoist_bell" in a.heard and "lock_frame" in a.heard)
			bell.struck(-p.basis.z)
			await create_timer(0.3).timeout
			bell.struck(-p.basis.z)
			assert("wake_bronze" in a.heard and "answer_dead" in a.heard and "death_knell" not in a.heard)
			await create_timer(3.7).timeout
			bell.struck(-p.basis.z)
			await create_timer(3.0).timeout
			assert(a.collapse and "death_knell" in a.heard and "yield_iron" in a.heard)
		"boots":
			p.position = a.cell_center(9, 14)
			Input.action_press("forward")
			await create_timer(0.95).timeout
			Input.action_press("sprint")
			await create_timer(1.1).timeout
			Input.action_release("sprint")
			await create_timer(0.6).timeout
			Input.action_release("forward")
			await create_timer(0.8).timeout
			p.dodge(Vector2.RIGHT)
			await create_timer(1.0).timeout
			for cue: String in ["step", "run", "gear", "push_off", "brake"]:
				assert(cue in a.heard)
		"sprint":
			p.god = false
			p.stamina = 0.45
			Input.action_press("forward")
			Input.action_press("sprint")
			await create_timer(2.2).timeout
			Input.action_release("sprint")
			Input.action_release("forward")
			p.click = 0.08
			await create_timer(3.8).timeout
		"contact":
			var h = put.call("hurler", 0, 6)
			h.set_physics_process(false)
			h.deed("whips", h.position, Vector3.RIGHT, 1.0)
			await create_timer(0.46).timeout
			a.play("hook_in")
			for k in 9:
				await create_timer(1.0 / 9).timeout
				a.play("hook_link", null, 0.82 + 0.04 * k)
			a.play("hook_out")
			await create_timer(0.71).timeout
			var wheel = put.call("wheel", 3, 7)
			wheel.set_physics_process(false)
			wheel.deed("snaps", wheel.position + Vector3.UP * 2, Vector3.RIGHT, 1.0)
			await create_timer(0.87).timeout
			a.play("coil", p.position + Vector3.UP)
			await create_timer(0.28).timeout
			a.play("lock_ribs")
			await create_timer(0.58).timeout
			assert("mill_arm" in a.heard and "unravel" in a.heard)
		"climber", "wheel":
			var giant = put.call(which, -2, 8)
			giant.set_physics_process(false)
			var calls := ["step", "holds", "howls", "shades"] if which == "climber" else ["sings", "draws", "screams", "gust"]
			for i in calls.size():
				giant.deed(calls[i], p.position + Vector3(-2 + i, 2, -8), Vector3.BACK, 0.6 if i == 0 else 1.0)
				await create_timer([1.6, 1.05, 2.2, 1.2][i]).timeout
			assert(("abyss" if which == "climber" else "wail") in a.heard)
		"bell":
			var giant = put.call("boss", 1.5, 7)
			giant.set_physics_process(false)
			giant.bellow()
			await create_timer(1.48).timeout
			giant.ding(giant.position + Vector3.UP * 3.0)
			await create_timer(0.47).timeout
			giant.deed("rings", giant.position, Vector3.FORWARD, 0.0)
			await create_timer(1.84).timeout
			giant.drop_bell()
			await create_timer(1.19).timeout
			assert("bell" in a.heard and "broken_bell" in a.heard)
		"hurler":
			var h = put.call("hurler", 0, 6)
			h.prey = put.call("walker", 0.7, 5)
			for k in 3:
				put.call("walker", -0.6 - k * 0.35, 6)
			h.bellow()
			await create_timer(1.2).timeout
			h.take_hold()
			await create_timer(0.92).timeout
			p.rotation.y = 0.6
			p.click = 0.08
			await create_timer(2.5).timeout
		"brute":
			var b = put.call("brute", 0, 5)
			b.speed = 1.35
			await create_timer(1.65).timeout
			b.health = b.max_health / 4
			await create_timer(1.2).timeout
			assert(b.rage > 0 and a.heard.has("pound"))
			b.slam(2)
			await create_timer(1.1).timeout
		"rites":
			put.call("walker", 1.0, 5)
			var priest = put.call("summoner", 0, 6)
			priest.attack = 0
			priest.begin_cast()
			await create_timer(3.2).timeout
			priest.hurt(1)
			await create_timer(1.5).timeout
		"chant_cut", "chant_floor", "priest_cut":
			var summoner := which == "priest_cut"
			var body = put.call("walker", 0, 4)
			if not summoner:
				body.hurt(body.health)
				await frames(84)
			var priest = put.call("summoner" if summoner else "necromancer", 1, 6)
			priest.attack = 0
			priest.begin_cast()
			await frames(74)
			var chants := ["procession", "refrain"] if summoner else ["dirge", "wake_dead"]
			assert(chants[1] in a.heard and get_node_count_in_group("playing_beam") == 1, str(a.heard.keys()))
			if which == "chant_floor":
				a.go_to_floor(2)
				a.timer = INF
			elif summoner:
				priest.hurt(1)
			else:
				priest.queue_free()
			await frames(12)
			for cue in chants + ["beam"]:
				assert(not get_first_node_in_group("playing_" + cue), "lingering " + cue)
			await frames(92)
		"revival":
			var body = put.call("walker", 0, 4)
			body.hurt(body.health)
			await create_timer(1.4).timeout
			var priest = put.call("necromancer", 1, 6)
			priest.attack = 0
			priest.begin_cast()
			await create_timer(4.7).timeout
		"leech", "mouth", "belly", "face_slip":
			var host = put.call("host", 0, 5)
			host.hurt(host.health)
			await create_timer(1.9).timeout
			var bug = get_first_node_in_group("enemies")
			if not bug.on:
				bug.position = p.position + Vector3(0, 0.2, -2.5)
				bug.dazed = 0
				bug.leap()
			await create_timer(0.65).timeout
			if not bug.on:
				bug.latch()
			await create_timer(1.65).timeout
			for sound in ["unfold", "clamp", "suction", "gnaw", "gulp", "fang"]:
				assert(sound in a.heard, sound)
			assert(a.heard.unfold <= a.heard.clamp and a.heard.clamp < a.heard.gnaw)
			assert(get_node_count_in_group("playing_suction") == 1)
			if which == "face_slip":
				await create_timer(2.1).timeout
				assert(bug.on and bug.suction.playing)
				p.holds.drop("face")
				await frames(24)
				assert(not bug.on and not is_instance_valid(bug.suction))
				return true
			for j in 8:
				p.grip = (j + 1) * 0.115
				await create_timer(0.095).timeout
			p.grip = 1.1
			await create_timer(0.08).timeout
			assert(get_node_count_in_group("playing_suction") == 0)
			if which != "leech":
				p.stab.end = which
				await create_timer(maxf(0.01, p.stab.opens - p.stab.t + 0.06)).timeout
				p.stab.press()
				await create_timer(3.3).timeout
				var last: int = a.heard.tear_free
				for hit in (["stab0", "stab1", "stab2", "stab3", "stab4"] if which == "belly" else ["skewer", "twist", "extract"]):
					assert(hit in a.heard and a.heard[hit] > last, hit)
					last = a.heard[hit]
				assert(a.heard.flop > last)
			else:
				await create_timer(1.0).timeout
		"spitter":
			var s = put.call("spitter", 0, 6)
			for arm in [-1, 0]:
				s.begin_cast()
				s.throwing = arm
				await create_timer(2.4).timeout
		"vents":
			var v = a.Vents.new()
			v.arena = a
			v.add(p.position + Vector3(0, 0, -3))
			a.level.add_child(v)
			v.due[0] = 0.65
			await create_timer(2.1).timeout
			p.click = 0.08
			await create_timer(1.8).timeout
		"press":
			var m = a.yard.stand("pap", "", p.position + Vector3(0, 0, -3), 0.0, 0.0)
			a.cash = 99999
			await create_timer(1.1).timeout
			m.use()
			assert(get_node_count_in_group("playing_gears") == 1)
			await create_timer(5.6).timeout
			assert("hammer" in a.heard and "flare" in a.heard and get_node_count_in_group("playing_gears") == 0)
			m.use()
			await create_timer(0.6).timeout
		"roost":
			a.tower_seed = 905298
			a.go_to_floor(16)
			a.timer = INF
			await frames(30)
			clear(a)
			a.alive = 100
			var bird = put.call("crow", 0, 3)
			for d: Vector3i in a.rig.rig.decks:
				if d.y != 1 or a.map[Vector2i(d.x, d.z)] != ".":
					continue
				p.position = a.cell_center(d.x, d.z) + Vector3.UP * a.floor_y(16)
				p.velocity = Vector3.ZERO
				await frames(3)
				if bird.lands_over_you():
					break
			assert(bird.mood == "roost")
			bird.trail.clear()
			bird.position = bird.to_there + Vector3.UP * (1.4 - bird.MID)
			bird.velocity = Vector3.ZERO
			await frames(62)
			assert("wings_fold" in a.heard and "grate_claws" in a.heard)
			assert(a.heard.grate_claws > a.heard.wings_fold and "crow_warn" not in a.heard)
			await frames(173)
		"crow":
			var bird = put.call("crow", 0, 6)
			bird.position = p.position + Vector3(3, 2.35, -5.4)
			bird.velocity = Vector3.ZERO
			bird.warn()
			await create_timer(0.38).timeout
			assert("crow_warn" in a.heard)
			p.click = 0.08
			await create_timer(1.98).timeout
		"gargoyle":
			var statue = put.call("gargoyle", -4, 6)
			statue.position = p.position + Vector3(-4, 2.9, 6)
			statue.wake()
			assert("awaken" in a.heard)
			await create_timer(0.44).timeout
			p.click = 0.08
			await create_timer(2.05).timeout
		"leaking":
			var bag = put.call("floater", 0.3, 1.8)
			bag.set_physics_process(false)
			bag.position.y = p.position.y + 2.8
			a.box(a.game, bag.position + Vector3(0, 1.1, -1.5), Vector3(3, 3, 0.25), null)
			bag.dying = bag.LEAK
			bag.leaking = true
			bag.drift = Vector3.FORWARD
			bag.velocity = bag.drift * 8.0
			for i in 20:
				await physics_frame
				bag.last_moments(1.0 / 60)
			assert("belly_slap" in a.heard and "crop" not in a.heard, str([bag.position, bag.hull.disabled, bag.collision_mask, a.heard.keys()]))
			await create_timer(0.66).timeout
		"floater":
			var bag = put.call("floater", 0.7, 0.6)
			bag.position.y = p.position.y + 3.1
			bag.air = 1
			await create_timer(0.44).timeout
			assert("pressure" in a.heard)
			p.click = 0.08
			await create_timer(0.64).timeout
			p.click = 0.08
			await create_timer(2.0).timeout
		"hurt_reload":
			p.guns.assign([a.Guns.make("pistol")])
			p.loadout.equip(0)
			for health in [p.max_health, 10, p.max_health]:
				p.health = health
				p.weapon().ammo = 1
				await frames(55)
				var ears := AudioServer.get_bus_effect(1, 1) as AudioEffectLowPassFilter
				assert(ears.cutoff_hz < 2100 if health == 10 else ears.cutoff_hz >= 19990)
				a.heard.clear()
				Input.action_press("reload")
				await frames(3)
				Input.action_release("reload")
				await create_timer(p.weapon().stats.reload + 0.3).timeout
				assert(p.weapon().ammo == p.weapon().stats.mag)
				for sound in ["mag_out", "mag_in", "slide_back", "rack"]:
					assert(sound in a.heard, sound)
		"hearing":
			a.go_to_floor(5)
			a.timer = INF
			a.boss_due = false
			a.to_spawn = 0
			await frames(12)
			var at: Vector3 = a.cell_center(a.area.get_center().x, a.area.get_center().y) + Vector3.UP * a.floor_y(5)
			stand_at(a, p, at + Vector3.FORWARD * 5)
			var ram = dummy(a, at, "boss")
			ram.ground = at.y
			ram.chief.age = 1.0
			ram.charge = INF
			ram.attack = INF
			a.boss = ram
			await frames(35)
			var ears := AudioServer.get_bus_effect(1, 1) as AudioEffectLowPassFilter
			assert(ears.cutoff_hz >= 19990)
			p.fall.hit("down", Vector3.BACK)
			await frames(72)
			assert(p.health == p.max_health and a.faint > 0.5 and ears.cutoff_hz < 3000)
			a.slay(ram)
			await frames(10)
			assert(ram in get_nodes_in_group("bowing") and "heart_stops" in a.heard)
			a.go_to_floor(6)
			a.timer = INF
			await frames(3)
			assert(not is_instance_valid(ram) and get_node_count_in_group("bowing") == 0)
			await frames(610)
			assert(p.fall.how == "" and p.health == p.max_health)
			assert(p.fall.stunned > 0.5 and a.faint > 0.5 and ears.cutoff_hz >= 19990)
			a.play("gun_pistol")
			await frames(60)
			p.health = 10
			await frames(55)
			assert(ears.cutoff_hz < 3000)
			a.play("gun_pistol")
			await frames(45)
			p.health = p.max_health
			await frames(55)
			assert(ears.cutoff_hz >= 19990)
			a.play("gun_pistol")
			await frames(305)
			assert(is_zero_approx(a.faint) and is_zero_approx(p.fall.daze) and ears.cutoff_hz >= 19990)
			assert(AudioServer.get_bus_volume_db(1) == a.Sfx.WORLD_DB)
			a.play("gun_pistol")
			await frames(65)
		"fallout":
			# Floor 2 of 552994 used to restart a crackle every 0.38 seconds.
			a.go_to_floor(2)
			await frames(210)
			var starts: Array[Node] = []
			a.game.child_entered_tree.connect(func(child):
				if child.is_in_group("playing_floor_fire"):
					starts.append(child))
			a.power_up("nuke")
			await frames(845)
			assert(a.wave == 2 and "nuke" in a.heard and "wood_flare" in a.heard, str(a.heard.keys()))
			assert(starts.size() == 1 and starts[0].playing and starts[0].stream.get_length() > 7.0, str(starts.size()))
			assert(a.blaze.cells.size() > 1 and get_node_count_in_group("playing_floor_fire") == 1)
			a.go_to_floor(3)
			await frames(45)
			assert(not is_instance_valid(starts[0]) and not get_first_node_in_group("playing_floor_fire"))
		"quench":
			# Rain reaches every pallet on the scaffold.
			var roof := 2
			while a.Floors.theme(a.tower_seed, roof).name != "THE SCAFFOLD" or a.Floors.generate(a.tower_seed, roof).values().count("c") < 3:
				roof += 1
				assert(roof < 150)
			a.go_to_floor(roof)
			a.timer = INF
			await frames(80)
			var b = a.blaze
			var boxes = a.map.keys().filter(func(c): return a.map[c] == "c" and b.what(c) != "")
			assert(boxes.size() >= 2)
			boxes.sort_custom(func(c, d): return b.spot(c).distance_to(p.position) < b.spot(d).distance_to(p.position))
			p.position = b.spot(boxes[0]) + Vector3(0, 0.6, 2.1)
			a.city.want = a.city.WEATHER.clear
			a.city.now.rain = 0.0
			b.catches(boxes[0], b.spot(boxes[0]), b.JUMPS)
			await frames(90)
			assert(get_first_node_in_group("playing_floor_fire"))
			a.smash(boxes[0], Vector3.RIGHT)
			await frames(25)
			assert("charred_wood" in a.heard)
			b.catches(boxes[1], b.spot(boxes[1]), b.JUMPS)
			await frames(65)
			a.city.want = a.city.WEATHER.rain
			a.city.now.rain = 1.0
			await frames(310)
			assert("wet_ash" in a.heard and not b.cells and not get_first_node_in_group("playing_floor_fire"), str([b.cells.keys(), a.heard.keys()]))
		"kaboom", "open", "braced", "crate", "wall":
			var exposed := which in ["open", "braced"]
			if which == "kaboom":
				for i in 12:
					put.call("walker", i % 6 * 1.4 - 3.4, 4 + i / 6 * 1.8)
				p.click = 0.08
			elif which == "braced":
				stand_at(a, p, Vector3(18, 0, 5))
			elif not exposed:
				var height := 4.0 if which == "wall" else 1.2
				a.box(a.game, p.position + Vector3(0, height / 2, -2), Vector3(3, height, 3), null)
			await create_timer(0.5).timeout
			a.power_up("nuke")
			var k = a.city.kaboom
			k.point(Vector3.FORWARD)
			var last_slide := -1
			var slides := 0
			var peak := 0.0
			var frames := 0
			while k.since < (16 if exposed else 9):
				await physics_frame
				if a.heard.get("glove_skid", -1) != last_slide:
					assert(p.fall.planted != null and p.fall.slides.length() > 0.0)
					last_slide = a.heard.glove_skid
					slides += 1
				if frames == 90:
					assert(get_node_count_in_group("playing_firefront") == 1 and "nuke" not in a.heard)
					assert(AudioServer.get_bus_volume_db(1) < -55 and "flinch" in a.heard)
				if k.since < k.met:
					assert("nuke" not in a.heard and "ringing" not in a.heard)
				else:
					assert(AudioServer.get_bus_volume_db(1) == a.Sfx.WORLD_DB)
					assert(abs(a.heard.ringing - a.heard.nuke) < 20)
				if k.since < 5:
					peak += maxf(0, maxf(AudioServer.get_bus_peak_volume_left_db(1, 0), AudioServer.get_bus_peak_volume_right_db(1, 0)) + 0.5)
					frames += 1
			if which == "kaboom":
				assert("ignite" in a.heard and "embers" in a.heard)
			else:
				assert({"open": "backfall", "braced": "backfall", "crate": "knee", "wall": "spall"}[which] in a.heard)
			if exposed:
				assert(get_node_count_in_group("playing_firefront") == 1)
				if which == "braced":
					assert(slides == 2)
				assert(a.heard.struggle_up < a.heard.chest_palm and a.heard.chest_palm <= a.heard.push_up)
				for cue in ["vacancy", "collapse", "find_gun", "cough", "cough_blood", "backdraft", "boot_catch"]:
					assert(cue in a.heard, cue)
				k.since = k.OVER - 0.05
				await create_timer(0.2).timeout
				assert(get_node_count_in_group("playing_firefront") == 0)
			print("SOUND fight with KABOOM, estimated reduction %.2f dB on average" % (peak / frames))
		"brute_rush":
			var ram = put.call("brute", 0, 9)
			ram.speed = 1.8
			ram.health = ram.max_health / 4
			put.call("walker", 0.7, 5)
			await create_timer(1.82).timeout
			assert("kneel" in a.heard and "pound" in a.heard)
			p.click = 0.08
			await create_timer(3.25).timeout
			assert("knuckle" in a.heard and "stomp" in a.heard)
			if is_instance_valid(ram):
				ram.kick = Vector3(0, 5, -3)
				ram.die() # overkill blows the ram apart before the body can land
			await create_timer(1.65).timeout
			assert("topple" in a.heard)
			a.smash(CRATE, Vector3.BACK)
			assert("splinter" in a.heard)
			await create_timer(1.2).timeout
		_:
			push_error("Unknown encounter " + which)
			return false
	return true

func energy(wave: AudioStreamWAV) -> float:
	var data := wave.data
	var total := 0.0
	for i in range(0, data.size(), 2):
		total += pow(data.decode_s16(i), 2)
	assert(total > 0)
	return total / data.size()

# Feed the real speaker a synthetic friend, without a device or a network.
class TestTalk extends "res://game/voices.gd":
	var departed := false

	func is_dead(_id: int) -> bool:
		return departed

	func place_of(_id: int) -> Variant:
		return arena.player.position + Vector3(4, 1.6, -8)
