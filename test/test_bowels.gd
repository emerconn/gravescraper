extends "res://test/test_fps.gd"
# THE BOWELS (bowels.gd): the floor that is made of flesh.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_bowels.gd -- bowels

const Floors := preload("res://game/floors.gd")

func _initialize() -> void:
	everywhere()
	await bowels()
	await finish()

# Every tower has one such floor, with a heart behind walls, and every place can be reached.
func everywhere() -> void:
	var wrong := []
	var on := {}
	for tower in range(1, 121):
		var all := range(1, 40).filter(func(n: int) -> bool: return Floors.lives(tower, n))
		if all.size() != 1:
			wrong.append("tower %d has %s" % [tower, all])
			continue
		var n: int = all[0]
		on[n] = on.get(n, 0) + 1
		var map := Floors.generate(tower, n)
		var heart := Floors.heart(tower, n)
		var reached := {}
		Floors.flood(map, reached, Floors.Arena.STAIRS[0].cells.position)
		if Floors.theme(tower, n).name != "THE BOWELS" or not Floors.is_inside(tower, n) or not Floors.one_way(n, tower) or Floors.Arena.Goals.of(tower, n) or Floors.falls(tower, n):
			wrong.append("%d:%d is no floor of flesh" % [tower, n])
		if heart == Vector2i.MAX or Floors.Arena.cells_of(Rect2i(heart - Vector2i.ONE, Vector2i(3, 3))).any(func(c: Vector2i) -> bool: return map[c] != "#"):
			wrong.append("%d:%d has no heart behind walls" % [tower, n])
		if not Floors.WAYS.any(func(way: Vector2i) -> bool: return heart + way * 2 in reached):
			wrong.append("%d:%d, nobody gets to the heart" % [tower, n])
		if map.keys().any(func(c: Vector2i) -> bool: return map[c] not in "#c " and c not in reached):
			wrong.append("%d:%d has a place that nobody reaches" % [tower, n])
		if map.values().count("D") < 3:
			wrong.append("%d:%d has %d mouths" % [tower, n, map.values().count("D")])
	check(wrong.is_empty(), "120 towers with a floor of flesh each, on the floors %s %s" % [on, wrong.slice(0, 6)])

func still_floor() -> Node3D:
	var a: Node3D = await new_game()
	a.player.god = true
	a.hud.console.run("bowels")
	await frames(20)
	a.timer = INF
	a.rest.met = true
	a.rest.rose = 99
	a.slay_all()
	for i in 600:
		if a.level.has_meta("dressed"):
			break
		await frames(1)
	return a

# In front of a mouth that isn't asleep, so far away, and looking at the mouth.
func before(a, cell: Vector2i, far: float) -> void:
	var m: Dictionary = a.bowels.mouths[cell]
	a.player.position = a.level.position + m.at + m.along * far + Vector3.UP * 0.05
	a.player.rotation.y = atan2(m.along.x, m.along.z)
	a.player.velocity = Vector3.ZERO

func bowels() -> void:
	var a = await still_floor()
	var b = a.bowels
	check(b != null and b.mouths.size() >= 3 and b.health == b.most and a.goal == null, "a heart with %d, and %d mouths" % [b.health, b.mouths.size()])
	check(a.holes.kind(b.heart) == "" and a.grid.is_point_solid(b.heart), "the heart is no stone, and nobody walks there")
	var cell: Vector2i = b.mouths.keys().filter(func(c: Vector2i) -> bool: return not b.mouths[c].sleeps)[0]
	var m: Dictionary = b.mouths[cell]
	before(a, cell, 3.0)
	await frames(10)
	check(m.state == "gapes" and m.shape.disabled, "a mouth gapes while the player stands still")
	for i in 200: # walking
		a.player.velocity = -m.along * 4.0
		await frames(1)
		if m.state == "shuts" and not m.shape.disabled:
			break
	check(m.state == "shuts" and not m.shape.disabled, "a mouth shuts before a player who comes (%s)" % m.state)
	var hit: Dictionary = a.ray(a.level.position + m.at + m.along * 2 + Vector3.UP * 1.4, a.level.position + m.at - m.along * 2 + Vector3.UP * 1.4, a.WORLD)
	check(hit and hit.collider.has_meta("organ") and b.shot(hit.collider, hit.position, 35, -m.along) and m.state == "opens", "a shot opens the mouth")
	for i in 90:
		await frames(1)
	check(m.state == "gapes" and m.shape.disabled and m.rests > 10, "and the mouth gapes for a while")
	b.tells("snaps", cell, 0)
	before(a, cell, 6.0)
	var secs := 0.0
	while m.state != "gapes" and secs < 12:
		await frames(6)
		secs += 0.1
	check(secs > 4 and secs < 8, "a shut mouth tires alone after %.1f s, so nobody is ever shut in" % secs)
	await enemies(a, cell)
	await wall(a)
	await heart(a)
	a.queue_free()

# A mouth lets enemies through, and bites enemies and players between the jaws.
func enemies(a, cell: Vector2i) -> void:
	var b = a.bowels
	var m: Dictionary = b.mouths[cell]
	a.player.position = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
	b.tells("snaps", cell, 0)
	await frames(50)
	var closed: bool = m.state == "shuts"
	var e = dummy(a, a.level.position + m.at + m.along * 1.6)
	await frames(40)
	check(closed and m.state in ["opens", "gapes"], "a shut mouth opens for an enemy (%s)" % m.state)
	e.position = a.level.position + m.at
	b.tells("snaps", cell, 0)
	await frames(40)
	check(not is_instance_valid(e) or e.health <= 0 or e.crawling, "and bites an enemy between the jaws in two, or bites off the legs")
	check(m.state in ["opens", "gapes"], "a mouth that has bitten gapes again (%s)" % m.state)
	clear(a)
	a.player.god = false
	a.player.health = 100
	a.player.safe = 0.0
	before(a, cell, 0.1)
	m.rests = 0.0
	b.tells("snaps", cell, 0)
	await frames(30)
	check(a.player.health < 100 and a.player.health > 60, "a mouth bites the player, too (%d left)" % a.player.health)
	check(absf((a.player.position - a.level.position - m.at).dot(m.along)) > 0.5, "and spits the player out")
	a.player.god = true
	b.tells("snaps", cell, 0)

# Walls bleed, and wounds close.
func wall(a) -> void:
	var b = a.bowels
	var cell: Vector2i = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "#" and maxi(absi(c.x - b.heart.x), absi(c.y - b.heart.y)) > 2 and a.map.get(c + Vector2i.RIGHT) == "." and a.holes.may_fall(c))[0]
	var at: Vector3 = a.level.position + a.cell_center(cell.x, cell.y) + Vector3(0.98, 1.5, 0)
	a.player.position = a.by_stairs(0, 1.5) + Vector3.UP * (a.level.position.y + 0.05)
	for i in 6:
		var hit: Dictionary = a.ray(at + Vector3(1.2, 0, 0), at + Vector3(-1.5, 0, 0), a.WORLD)
		check(hit and b.shot(hit.collider, hit.position, 60, Vector3.LEFT), "a wall is flesh") if i == 0 else b.shot(hit.collider, hit.position, 60, Vector3.LEFT)
		await frames(3)
	var lost: int = a.holes.gone[cell].count(1)
	check(lost > 8, "bullets tear %d blocks out of the flesh" % lost)
	await frames(60 * 5)
	check(a.holes.gone[cell].count(1) == lost, "the wound stays open for some seconds")
	var secs := 0
	while a.holes.gone[cell].count(1) and secs < 40:
		await frames(60)
		secs += 1
	check(a.holes.gone[cell].count(1) == 0 and a.holes.lumps[cell] == a.holes.whole(cell) and a.holes.bits[cell] == a.holes.whole_bits(cell), "and is closed %d s later, block by block" % secs)

# The heart dies: everything falls, every mouth hangs open, and there's one more coffin.
func heart(a) -> void:
	var b = a.bowels
	a.to_spawn = 10
	var all := []
	for k in 4:
		all.append(zombie_at(a, "walker", a.by_stairs(k - 1.5, 3.0) + Vector3.UP * a.level.position.y))
	await frames(5)
	b.stabbed(b.to_global(b.middle), 100, Vector3.LEFT)
	check(b.health == b.most - 100 and a.to_spawn == 14, "the first wound calls enemies")
	a.timer = INF
	b.stabbed(b.to_global(b.middle), b.most, Vector3.LEFT)
	check(b.dead >= 0, "the heart dies")
	await frames(60 * 9)
	check(all.all(func(e: Variant) -> bool: return not is_instance_valid(e) or e.health <= 0), "and nobody who walked there gets up")
	check(b.mouths.values().all(func(m: Dictionary) -> bool: return m.state == "slack" and m.shape.disabled), "every mouth hangs open")
	check(a.to_spawn == 7, "half of the rest never comes (%d)" % a.to_spawn)
	a.slay_all()
	a.to_spawn = 0
	a.timer = 0.0
	for i in 60 * 12:
		await frames(1)
		if a.next and a.yard.picks:
			break
	check(a.next != null and a.yard.picks == 2, "the floor is cleared, with one more coffin (%d)" % a.yard.picks)
