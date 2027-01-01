extends "res://test/test_fps.gd"
# THE CRACK (rift.gd): a floor that splits in two.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_rift.gd -- rift

const Floors := preload("res://game/floors.gd")

func _initialize() -> void:
	everywhere()
	await rift()
	await finish()

# Every tower has one such floor, and nobody is shut in on a half.
func everywhere() -> void:
	var wrong := []
	var on := {}
	for tower in range(1, 121):
		var all := range(1, 40).filter(func(n: int) -> bool: return Floors.splits(tower, n))
		if all.size() != 1:
			wrong.append("tower %d has %s" % [tower, all])
			continue
		var n: int = all[0]
		on[n] = on.get(n, 0) + 1
		var map := Floors.generate(tower, n)
		var strip := Floors.rift(n)
		if Floors.shell(tower, n) != "open" or not Floors.one_way(n, tower) or Floors.Arena.Goals.of(tower, n) or Floors.lives(tower, n) or Floors.falls(tower, n) or Floors.slabbed(tower, n):
			wrong.append("%d:%d has something else that is big" % [tower, n])
		for k in 2:
			var half := map.duplicate()
			Floors.fill(half, strip, " ")
			var reached := {}
			Floors.flood(half, reached, Floors.STAIRS_IN[k])
			if half.keys().any(func(c: Vector2i) -> bool: return half[c] not in "#c " and (c.x > strip.position.x) == (k == 1) and c not in reached):
				wrong.append("%d:%d has a place on half %d that nobody reaches" % [tower, n, k])
		if map.keys().any(func(c: Vector2i) -> bool: return strip.grow(1).has_point(c) and map[c] not in ". "):
			wrong.append("%d:%d has something beside the strip" % [tower, n])
	check(wrong.is_empty(), "120 towers with a floor that splits, on the floors %s %s" % [on, wrong.slice(0, 6)])

func still_floor() -> Node3D:
	var a: Node3D = await new_game()
	a.player.god = true
	var n := 1
	while not Floors.splits(1, n):
		n += 1
	a.go_to_floor(n)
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

# So far from the edge of one half, looking across. out: 1 on the half with the lower x.
func beside(a, out: float, far: float, z := 0.0) -> void:
	var r = a.rift
	a.player.position = a.level.position + Vector3((r.x0 if out > 0 else r.x1) - out * far, 0.05, lerpf(r.from_z, r.to_z, 0.5) + z)
	a.player.rotation.y = atan2(-out, 0)
	a.player.camera.rotation.x = 0
	a.player.velocity = Vector3.ZERO

# As if the player had run there, and nothing had thrown the player.
func runs(p, fast: float) -> void:
	p.velocity = Vector3(fast, 0, 0)
	p.edge.yours()

# Until the gap is so wide, by the clock of the sway.
func until_gap(a, low: float, high: float) -> void:
	for i in 60 * 20:
		if a.rift.gap() > low and a.rift.gap() < high:
			return
		await frames(1)
	check(false, "the gap is once between %.1f and %.1f m wide" % [low, high])

func rift() -> void:
	var a = await still_floor()
	var r = a.rift
	var p = a.player
	check(r != null and r.mood == "whole" and r.cells.size() > 20, "floor %d is whole, with a strip of %d cells" % [a.wave, r.cells.size()])
	var middle := Vector2i(r.strip.position.x, int((r.from_z + r.to_z) / 4))
	p.position = a.level.position + a.cell_center(middle.x, middle.y) + Vector3(0.6, 0.05, 0)
	await frames(30)
	check(p.is_on_floor() and a.map[middle] == ".", "the player stands on the strip")
	r.goes()
	await frames(60 * 5)
	check(r.mood == "cracks" and p.is_on_floor(), "the warning lasts for some seconds (%s)" % r.mood)
	await frames(60 * 4)
	check(r.mood == "sways" and r.cells.all(func(c: Vector2i) -> bool: return a.map[c] == " " and a.grid.is_point_solid(c)), "then the strip is gone (%s)" % r.mood)
	check(a.Holes.Wreck.list(a).filter(func(w: Array) -> bool: return w[0] == "gap").size() == 2, "and the parapet over both ends went along")
	check(p.edge.how in ["over", "hangs"], "and a player who stayed on the strip hangs from the rim (%s)" % p.edge.how)
	p.edge.ends()
	await jumps(a)
	await shots(a)
	await enemies(a)
	await climbs(a)
	await ends(a)
	a.queue_free()

# Near, the player gets across. Far, a hand gets hold of a rim.
func jumps(a) -> void:
	var r = a.rift
	var p = a.player
	p.edge.ends()
	for i in 60 * 8: # until the halves sway with all the might of the wind. Nobody brings back a player who is left in the crack
		beside(a, 1.0, 5.0)
		await frames(1)
	await until_gap(a, 2.2, 2.9)
	beside(a, 1.0, 0.8)
	await frames(3)
	runs(p, 5)
	check(r.leaps(), "the player jumps when the other half is near (%.1f m)" % r.gap())
	for i in 90:
		await frames(1)
		if r.hop.is_empty():
			break
	check(p.position.x > r.x1 and absf(p.position.y - a.level.position.y) < 0.4 and not p.holds.has("leap") and p.collision_mask == p.MEETS, "and lands on the other half (%.1f m past the edge)" % (p.position.x - r.x1))
	await until_gap(a, 5.4, 6.4)
	beside(a, -1.0, 0.8)
	await frames(3)
	runs(p, -5)
	check(not r.leaps(), "too far for a jump, the player jumps as anywhere (%.1f m)" % r.gap())
	await until_gap(a, 3.9, 4.6)
	beside(a, -1.0, 0.8)
	await frames(3)
	runs(p, -5)
	check(r.leaps(), "a little too far, and the player jumps all the same (%.1f m)" % r.gap())
	for i in 120:
		await frames(1)
		if r.hop.is_empty():
			break
	await frames(5)
	check(p.edge.how in ["over", "hangs"] or p.position.x < r.x0, "a little short, and a hand gets hold of the other rim (%s, x %.1f)" % [p.edge.how, p.position.x - r.x0])
	p.edge.ends()
	beside(a, 1.0, 4.0)
	await frames(5)

# The player sees an enemy on the other half elsewhere than the enemy is, and a shot at the enemy hits all the same.
func shots(a) -> void:
	var r = a.rift
	var p = a.player
	await until_gap(a, 5.6, 7.5)
	beside(a, 1.0, 2.0)
	var e = dummy(a, a.level.position + Vector3(r.x1 + 3.0, 0, lerpf(r.from_z, r.to_z, 0.5) + 4.0))
	await frames(3)
	var seen: Vector3 = e.position + Vector3.UP * 1.0 + r.by # where the shaders draw the enemy
	var from: Vector3 = p.camera.global_position
	var found: Dictionary = p.shots.trace((seen - from).normalized(), 0)
	check(found.hits.size() == 1 and found.hits[0].collider == e, "a shot at an enemy on the other half hits (%d hits, the half stands %.1f m off)" % [found.hits.size(), r.by.x])
	var past: Dictionary = p.shots.trace((e.position + Vector3.UP - from).normalized(), 0)
	check(past.hits.is_empty(), "and a shot to where the enemy only is for the game goes past")
	clear(a)

# Everybody comes across: walkers, runners, a brute and a crawler.
func enemies(a) -> void:
	var r = a.rift
	beside(a, 1.0, 5.0)
	var all := []
	for k in 8:
		var e = zombie_at(a, ["walker", "runner", "walker", "spitter", "walker", "runner", "brute", "walker"][k], a.level.position + Vector3(r.x1 + 3 + k % 2 * 1.5, 0, lerpf(r.from_z, r.to_z, 0.3 + k * 0.05)))
		if k == 7:
			a.Wounds.start_legless(e)
		all.append(e)
	var over := {}
	var fell := {}
	for i in 60 * 70:
		await frames(1)
		beside(a, 1.0, 5.0)
		for e: Variant in all:
			if not is_instance_valid(e) or e.health <= 0 or e.position.y < a.level.position.y - 3:
				fell[all.find(e)] = true
			elif e.position.x - a.level.position.x < r.x0:
				over[all.find(e)] = true
		if over.size() + fell.size() >= all.size():
			break
	check(over.size() + fell.size() == all.size() and over.size() >= 4, "of 8 enemies %d come across and %d fall, and nobody stays behind" % [over.size(), fell.size()])
	clear(a)

# Before a tide whole enemies climb up out of the gap on the steel mesh, hang at the broken edge, and come over (the user: arms alone floated there).
func climbs(a) -> void:
	var r = a.rift
	var R = a.rush
	a.slay_all()
	check(r.mats.size() >= 4 and r.ways_up().size() == r.mats.size(), "steel mesh hangs down in %d places" % r.mats.size())
	beside(a, 1.0, 5.0)
	a.to_spawn = 30
	R.mood = "breath"
	R.flavour = ""
	R.left_in = 10
	R.climbers.clear()
	for w: Dictionary in r.ways_up().filter(func(o: Dictionary) -> bool: return o.out.x < 0).slice(0, 3): # on the other half
		R.sends_up(w)
	var all: Array = R.climbers.duplicate()
	var deepest: float = all.map(func(e) -> float: return e.position.y - e.ground).min()
	for i in 60 * 4:
		for e in all:
			e.peeks = 0.2
		await frames(1)
	var hands := all.map(func(e) -> Array: return [3, 5].map(func(i: int) -> Vector3: return (e.pieces[i + e.LOWER].node.global_transform * Vector3(0, -0.2, 0) - e.lands_at).snapped(Vector3.ONE * 0.01)))
	check(all.size() >= 2 and deepest < -6 and all.all(func(e) -> bool: return e.health > 0 and e.position.y < e.ground - 0.5 and e.position.x < a.level.position.x + r.x1), "whole enemies come up from %.1f m below, and hang at the edge" % deepest)
	check(hands.all(func(h: Array) -> bool: return h.all(func(v: Vector3) -> bool: return absf(v.y) < 0.35 and absf(v.x) < 1.05)), "with the hands on the floor, and not in the air %s" % [hands])
	await frames(60 * 3)
	check(all.all(func(e) -> bool: return not is_instance_valid(e) or e.health <= 0 or e.rising <= 0), "and then come over the edge")
	a.slay_all()

# The halves come together, and both stairs can be reached.
func ends(a) -> void:
	var r = a.rift
	beside(a, 1.0, 5.0)
	a.alive = 0
	a.to_spawn = 0
	a.timer = 0.0
	for i in 60 * 20:
		await frames(1)
		if a.next:
			break
	check(a.next != null and r.mood == "jammed", "the halves come together, and then the next floor comes (%s)" % r.mood)
	check(r.cells.all(func(c: Vector2i) -> bool: return a.map[c] == "." and not a.grid.is_point_solid(c)), "slabs have jammed in the gap")
	var from: Vector3 = a.level.position + Vector3(r.x0 - 1, 0, lerpf(r.from_z, r.to_z, 0.5))
	var to: Vector3 = a.level.position + Vector3(r.x1 + 1, 0, lerpf(r.from_z, r.to_z, 0.5))
	check(a.path(from, to)[-1] == a.cell_of(to), "and everybody gets to the stairs")
	a.player.position = a.level.position + Vector3((r.x0 + r.x1) / 2, 0.3, lerpf(r.from_z, r.to_z, 0.5))
	await frames(40)
	check(a.player.is_on_floor() and absf(a.player.position.y - a.level.position.y) < 0.2, "the slabs hold the player")
