extends SceneTree
# Run by hear.mjs. Plays each sound named in the arguments through the real game, from where the sound is usually heard, and records the sound.
# Each argument is sound, metres away (0 for in your ears), pitch, extra dB: hit/0/1/0

func _initialize() -> void:
	var sfx = load("res://game/sfx.gd")
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = 1
	root.add_child(a)
	a.timer = 1e9
	while not sfx.all or sfx.pending:
		await create_timer(0.05).timeout
	a.alive = 1000
	a.sounds.far_time = 1e9
	a.set_physics_process(false) # no wind
	a.sounds.ambience.stop()
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	await create_timer(0.3).timeout
	for what in OS.get_cmdline_user_args():
		var w := what.split("/")
		var away := float(w[1])
		tape.set_recording_active(true)
		if w[0] == "wind":
			a.sounds.ambience.volume_db = sfx.LEVELS.wind
			a.sounds.ambience.play()
		else:
			var offset := Vector3(away * 0.3, 1, -away)
			if w.size() > 4: # same take and pitch at all four bearings
				seed(1)
				sfx.last.erase(w[0])
				offset = a.player.basis * Vector3(0, 1, -away).rotated(Vector3.UP, deg_to_rad(float(w[4])))
			a.play(w[0], a.player.position + offset if away else null, float(w[2]), float(w[3]))
		await create_timer(1.1).timeout
		tape.set_recording_active(false)
		tape.get_recording().save_to_wav("res://reference/.heard/hear_%s.wav" % what.replace("/", "_"))
		a.sounds.ambience.stop()
		for n in get_nodes_in_group("playing"):
			n.free()
		await create_timer(0.35).timeout # the echo
	quit()
