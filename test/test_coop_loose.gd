extends "res://test/test_coop.gd"
# "loose": what one player does with the things and bodies that lie around, as a friend sees that: riding on a dead enemy (sled.gd).

func loose() -> void:
	await in_order([0, 1])
	await enter_room()
	await empty_floor()
	a.player.god = true
	await sleds()
	await all_at("the end")

func sleds() -> void:
	var p = a.player
	var at := Vector3(18, 0, 26)
	p.position = at if who == 0 else at + Vector3(9, 0, -8)
	p.rotation.y = 0.0
	await wait(1.0)
	await all_at("ready for the sled")
	if who == 0:
		put("walker", at + Vector3(0, 0, -1.0), 0, 0.0)
	check(await until(func() -> bool: return a.coop.roll.size() == 1, 6), "everybody knows the enemy")
	var e: Node3D = a.coop.roll.values()[0]
	await all_at("the enemy is there")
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
		check(await until(func() -> bool: return mate.sled and is_instance_valid(e) and e.parts and e.parts[0].linear_velocity.length() > 4, 6), "sees the body slide")
		var off := []
		for i in 30:
			await create_timer(0.0).timeout
			if is_instance_valid(e) and e.parts and e.parts[0].linear_velocity.length() > 4:
				off.append(((mate.global_position - e.parts[0].global_position) * Vector3(1, 0, 1)).length())
		off.sort()
		check(off.size() > 5 and off[off.size() / 2] < 1.6, "with the friend on top (%.2f m off, half of the time less)" % (off[off.size() / 2] if off else 99.0)) # a machine that stalls shows either too late for a moment
		check(await until(func() -> bool: return a.pools.wet.size() > 10, 4), "and the red trail")
	await all_at("the sled stands")
