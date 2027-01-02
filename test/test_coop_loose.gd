extends "res://test/test_coop.gd"
# "loose": what one player does with the things and bodies that lie around, as a friend sees that: riding on a dead enemy (sled.gd), things in the hand, thrown, caught and broken
# (loose.gd), and the fire hose (hose.gd).

func loose() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.player.god = true
	await sleds()
	await throws()
	await waters()
	await all_at("the end")

func sleds() -> void:
	for ride in 3: # once more when the machine of TWO stood still, and TWO has seen next to nothing of the ride
		var off := await sled_ride(ride)
		if who == 1 and (off.size() > 5 or ride == 2):
			check(off.size() > 5 and off[off.size() / 2] < 1.6, "sees the body slide with the friend on top (%.2f m off, half of the time less, in ride %d)" % [off[off.size() / 2] if off else 99.0, ride + 1])
			FileAccess.open(notes + "/has seen the sled", FileAccess.WRITE).close()
		await all_at("ride %d is over" % ride)
		if FileAccess.file_exists(notes + "/has seen the sled"):
			return

# How far TWO saw the friend from the body, picture after picture.
func sled_ride(ride: int) -> Array:
	var p = a.player
	var at := Vector3(18, 0, 26)
	var off := []
	a.pools.wet.clear() # in the blood of the ride before the sled is faster with every ride, and in the end goes over the edge
	p.velocity = Vector3.ZERO
	p.position = at if who == 0 else at + Vector3(9, 0, -8)
	p.rotation.y = 0.0
	await wait(1.0)
	await all_at("ready for the sled %d" % ride)
	if who == 0:
		put("walker", at + Vector3(0, 0, -1.0), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 6), "everybody knows the enemy")
	var e: Node3D = a.coop.roll.values()[0]
	await all_at("the enemy is there %d" % ride)
	if who == 0:
		e.limp()
		e.hurt(e.health)
		await wait(0.4)
		p.velocity = Vector3(0, 0, -9)
		p.sled.ran = 9.0
		p.sled.arena = a
		p.sled.mounts(e)
		check(p.sled.body == e, "rides on the dead enemy")
		var far := await until(func() -> bool: return p.sled.body == null, 6)
		check(far and (p.position - at).length() > 5, "and slides %.1f m" % (p.position - at).length())
	else:
		var mate = a.coop.mates.values()[0]
		var block := StaticBody3D.new() # something in the way, only here: the sled slides on, as on the machine of the rider
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(3, 0.8, 0.3)
		block.add_child(shape)
		block.position = at + Vector3(0, 0.4, -3)
		block.collision_layer = a.WORLD
		a.level.add_child(block)
		await until(func() -> bool: return mate.sled and is_instance_valid(e) and e.parts and e.parts[0].linear_velocity.length() > 4, 3)
		var well := 0.0 # seconds since the machine last stood still. After that the friend is in the new place at once, and the body needs a moment
		while off.size() < 30 and mate.sled and is_instance_valid(e) and e.parts and e.parts[0].linear_velocity.length() > 4: # after the ride the body goes on alone
			await create_timer(0.0).timeout
			well = well + a.get_process_delta_time() if a.get_process_delta_time() < 0.05 else 0.0
			if well > 0.15 and mate.sled and is_instance_valid(e) and e.parts:
				off.append(((mate.global_position - e.parts[0].global_position) * Vector3(1, 0, 1)).length())
		off.sort()
		check(await until(func() -> bool: return a.pools.wet.size() > 10, 4), "and the red trail")
		block.free()
	await all_at("the sled stands %d" % ride)
	await until(func() -> bool: return a.coop.roll.is_empty(), 4)
	return off

func things_there() -> Array:
	var all: Array = a.loose.things.keys()
	all.sort()
	return all

func throws() -> void:
	var p = a.player
	var Loose = a.loose.get_script()
	var at := Vector3(18, 0, 20)
	check(await agree("the things on the floor", things_there()), "the same things lie on the floor for both (%d)" % a.loose.things.size())
	p.position = at if who == 0 else at + Vector3(0, 0, -7)
	p.rotation.y = 0.0 if who == 0 else PI
	p.camera.rotation.x = 0.0
	await wait(0.6)
	await all_at("ready to throw")
	# In the hand
	if who == 0:
		var b: RigidBody3D = a.loose.sends(5001, "sink", 0, Transform3D(Basis(), at + Vector3(0.0, 0.4, -1.0)), Vector3.ZERO, Vector3.ZERO)
		await wait(0.5)
		p.lug.takes(b)
		check(p.lug.kind == "sink" and not a.loose.things.has(5001), "has the sink in both hands")
	else:
		var mate = a.coop.mates.values()[0]
		var which: int = mate.LOOSE.find("thing")
		check(await until(func() -> bool: return mate.loose.has(which) and mate.loose[which].visible and mate.loose[which].get_child_count() > 0, 6), "sees the sink in the friend's hands")
		check(await until(func() -> bool: return not a.loose.things.has(5001), 3), "and no longer on the floor")
	await all_at("in the hand")
	# Thrown to the friend, who catches
	if who == 0:
		p.lug.puts_down(Vector3.ZERO)
		await wait(0.3)
		a.loose.sends(5002, "brick", 0, Transform3D(Basis(), at + Vector3(0.2, 1.5, -0.5)), Vector3(0, 2.8, -8.5), Vector3(4, 1, 0))
		check(await until(func() -> bool: return not a.loose.things.has(5002), 5), "the brick is in the friend's hand and not on the floor")
	else:
		var near := func() -> bool: return is_instance_valid(a.loose.things.get(5002)) and a.loose.things[5002].global_position.distance_to(p.camera.global_position) < 2.7
		check(await until(near, 5), "sees the brick come")
		Input.action_press("use")
		await wait(0.15)
		Input.action_release("use")
		check(p.lug.kind == "brick", "catches the brick")
	await all_at("caught")
	# Broken, a bucket on a head, and where a thing lies in the end
	if who == 0:
		a.loose.sends(5003, "pot", 0, Transform3D(Basis(), at + Vector3(2, 1.5, 0)), Vector3(2, 1, 9), Vector3.ZERO)
		a.loose.sends(5004, "bell", 0, Transform3D(Basis(), at + Vector3(-2, 1.0, 0)), Vector3(-1, 1, 2), Vector3.ZERO)
		var e: Node3D = put("walker", at + Vector3(3, 0, -4), 0, 0.0)
		await wait(0.5)
		a.loose.puts_on(e, "bucket", 5005)
	check(await until(func() -> bool: return a.loose.hats.size() == 1, 6), "the bucket is on the enemy's head")
	check(await until(func() -> bool: return not a.loose.things.has(5003), 6), "the pot is broken")
	await wait(3.0)
	check(is_instance_valid(a.loose.things.get(5004)), "the bell is still there")
	await all_at("the bell rests")
	if who == 1:
		check(p.lug.kind == "brick", "still has the brick")
		p.lug.puts_down(Vector3.ZERO)
	await wait(0.5)
	check(await agree("the things in the end", things_there().size()), "and in the end the same things lie there for both")

# The host takes a fire hose that hangs in the air on the range, and the friend sees nozzle, hose, water, puddles and the crowd that goes.
func waters() -> void:
	var p = a.player
	var at := Vector3(18, 0, 22)
	var r = a.hose.Reel.new()
	r.at = at + Vector3(0, 1.3, 3)
	r.out = Vector3.FORWARD
	var parts: Array = a.hose.hang(a.level, r.at, r.out, "")
	r.box = parts[0]
	r.pane = parts[1]
	r.coil = parts[2]
	a.hose.reels.append(r)
	p.position = at if who == 0 else at + Vector3(8, 0, -4)
	p.rotation.y = 0.0
	p.camera.rotation.x = 0.0
	await wait(0.6)
	await all_at("the box hangs there")
	if who == 0:
		for k in 4:
			put("walker", at + Vector3((k % 2) * 0.8 - 0.4, 0, -6.0 - k / 2), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() >= 4, 6), "everybody knows the enemies")
	await all_at("before the water")
	var far := func() -> int: return a.coop.roll.values().filter(func(e: Variant) -> bool: return not is_instance_valid(e) or e.position.z < at.z - 9.5).size()
	if who == 0:
		p.nozzle.takes(r)
		await wait(0.8)
		Input.action_press("shoot")
		check(await until(func() -> bool: return far.call() + 4 - a.coop.roll.size() >= 3, 6), "the water sweeps the enemies away")
		await wait(0.6)
		Input.action_release("shoot")
	else:
		var mate = a.coop.mates.values()[0]
		var which: int = mate.LOOSE.find("nozzle")
		check(await until(func() -> bool: return r.broken and mate.loose.has(which) and mate.loose[which].visible, 6), "sees the nozzle in the friend's hands")
		check(await until(func() -> bool: return r.press > 0.5 and r.arc.size() > 4 and r.jet and r.jet.jet.visible, 6), "and the water")
		check(await until(func() -> bool: return a.hose.damp.size() > 8, 6), "and puddles")
		check(await until(func() -> bool: return far.call() + 4 - a.coop.roll.size() >= 2, 6), "and the enemies go")
		check(r.points[-1].distance_to(mate.global_position) < 2.5, "the hose runs to the friend (%.1f m)" % r.points[-1].distance_to(mate.global_position))
	await all_at("the water is off")
	if who == 0:
		p.nozzle.use()
	check(await until(func() -> bool: return r.who == null and r.press <= 0 and r.nozzle.visible, 6), "and the nozzle lies on the floor for both")
	a.hose.moves_in()
	await all_at("no hose any more")
