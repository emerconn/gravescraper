extends Node
# Builds floors a little each frame, so a floor can come up over the player or under the player during a fight, and throws floors away the same way.
# A floor used to be built in one go, which is 25 ms and more.
#
#   var site = arena.mason.ask(7, {})    begins at once, and floor 7 is where floor 7 belongs. In "how", every entry optional:
#     high = 30.0       that much higher than the floor belongs
#     ready = true      only made ready: the floor stays out of the world until the caller calls place()
#     way = {}          which of the two floors to build (Floors.picked). Without `way`, the floor that has been chosen
#     soon = 1.5        seconds until a player has to stand on the floor. The floor gets more time as that moment comes near, and is then finished at once
#     remembered = true as the player left the floor (memory.gd), with the player's holes, the blood stains and the dead
#     dark = true       with the floor's lamps out, but for one lamp that won't die
#     open = true       with the hole the player once came up through. Otherwise the stairs have closed the hole, if the player has been there
#     holes = [Rect2i]  cells where the floor has no ground, and lid = [Rect2i] where the ceiling is gone (collapse.gd)
#   site.root           the floor, a Node3D that is there from the start and fills up
#   site.solid          a player can stand on the floor: floor, walls, crates, doors. Until then don't let anybody near the floor
#   site.done           and the floor looks finished, with every body that lies there. site.when_solid(what) calls what then, or at once
#   site.finish(false)  what's missing until the floor is solid, all in this frame. finish() is everything
#   arena.mason.clear_away(root)         hides the floor and takes the floor apart, a little each frame
#
# Whatever builds a part of a floor gets the site as "b". Any loop that could take long says
#   if b.tired(): await b.go
# and is called with await all the way up. The loop may only use what belongs to the loop's floor: while the loop rests, the player goes on playing on another floor.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Gore := preload("res://game/gore.gd")
const MOST := 1500 # microseconds of a frame for all of this. At 120 frames a second there are 8,300, and a crowded fight needs half
const HURRIED := 6000 # when a player is about to land on the floor
const FAST := 0.0125 # seconds a frame. On a screen as fast as that only every other frame has a physics step
const RESTS := 60 # instead, in the tests, which count frames and must not depend on how fast the computer is
const AHEAD := 2.0 # seconds into a floor before the next one is made ready. Nobody has come out of the ground yet

var arena: Node3D
var sites: Array[Site] = [] # not done yet, or done and not in the world
var rubble := [] # what's going, the last one first
var rests := 0
var seen := 0 # the last physics step
var due := INF # seconds until the next floor is made ready, or, when the next floor is there, the floor the player could take instead
var other := {} # the way to the floor the player could take instead, as long as that floor's map isn't there: the map gets carved in a gravestone
var spent := 0 # microseconds the last frame took

func _init(from: Node3D) -> void:
	arena = from
	name = "mason"

func ask(number: int, how := {}) -> Site:
	var s := Site.new()
	s.name = "site"
	s.mason = self
	s.arena = arena
	s.number = number
	s.tower = arena.tower_seed
	s.how = how
	if arena.leaving and site_of(arena.leaving) and site_of(arena.leaving).number == number:
		arena.sealed() # the floor can't be there twice
	if how.get("remembered", false):
		s.note = arena.memory.note(number)
	s.way = how.get("way", s.note.get("way", Floors.picked.get(number, {})))
	s.wanted = not how.has("ready")
	s.by = Time.get_ticks_msec() + int(how.soon * 1000) if how.has("soon") else 0
	s.root = Node3D.new()
	s.root.name = "floor %d" % number # the suites name what is left behind in memory
	s.root.position.y = Arena.floor_y(number) + how.get("high", 0.0)
	s.root.add_child(s)
	if s.by:
		sites.push_front(s)
	else:
		sites.append(s)
	return s

static func site_of(root: Variant) -> Site:
	return root.get_node_or_null("site") if is_instance_valid(root) else null

# The floor the player would climb to that way, if the floor has been made ready, or a new floor.
func above(way: Dictionary) -> Site:
	for s in sites:
		if not s.wanted and s.number == arena.wave + 1 and s.tower == arena.tower_seed and s.way == way:
			return s
	var been: Dictionary = arena.memory.note(arena.wave + 1)
	return ask(arena.wave + 1, {ready = true, way = way} if not been or been.way != way else {ready = true, way = way, remembered = true, open = true}) # you've been up there before, and have to get up there again

# Whatever has been made ready and nobody wants any more.
func forget() -> void:
	due = INF
	other = {}
	for s in sites.duplicate():
		if not s.wanted:
			clear_away(s.root)

func clear_away(thing: Node3D) -> void:
	if not is_instance_valid(thing) or thing in rubble:
		return
	if arena.level and thing != arena.level and thing.position.y < arena.level.position.y - 1:
		arena.city.raise_to(arena.level.position.y, Arena.ground_plan(arena.tower_seed, maxi(arena.wave, 1)))
		for e: Arena.Enemy in get_tree().get_nodes_in_group("bodies"): # a body that lies still would hang in the air there, and lie there twice when the player falls back down
			if e.parts and absf(e.parts[0].position.y - thing.position.y - 1) < 2 and e.parts[0].linear_velocity.length() < 0.5:
				clear_body(e)
	var s := site_of(thing)
	if s:
		sites.erase(s)
		for e: Variant in s.dead:
			if is_instance_valid(e) and e.health <= 0 and e not in rubble: # who's up again is a zombie like any other, and counts as one
				clear_body(e)
		s.dead.clear()
	thing.hide()
	for group: String in ["shops", "pickups", "last_lamps"]: # or the shops and pickups would still be in reach
		for n in get_tree().get_nodes_in_group(group):
			if thing.is_ancestor_of(n):
				n.remove_from_group(group)
	thing.process_mode = PROCESS_MODE_DISABLED # which takes the floor's bodies out of physics too
	rubble.append(thing)

func clear_body(e: Arena.Enemy) -> void:
	e.hide()
	e.remove_from_group("bodies")
	e.process_mode = PROCESS_MODE_DISABLED # or the body goes on moving while half of the body is gone
	rubble.append(e)

func _process(delta: float) -> void:
	var from := Time.get_ticks_usec()
	rests = RESTS
	if other and Floors.as_if(arena.wave + 1, other, Floors.is_drawn.bind(arena.tower_seed, arena.wave + 1)):
		other = {}
	if not arena.over and not get_tree().paused and arena.wave > 0: # before floor 1 there is nothing to choose yet, and `given` in arena.gd sets the clock again
		due -= delta
		if due <= 0:
			due = INF
			var up: int = arena.wave + 1
			var way := Floors.other_way(arena.tower_seed, up)
			above(Floors.picked.get(up, {}) if not arena.next else {} if up in Floors.picked else way)
			if not Floors.one_way(up, arena.tower_seed):
				other = way
	var steps := Engine.get_physics_frames()
	var stepped := steps != seen and delta < FAST and not Gore.at_once # everybody has just moved in this frame. The next one is half empty
	seen = steps
	if stepped and not sites.any(func(s: Site) -> bool: return s.by and not s.solid):
		spent = 0
		return
	for s: Variant in sites.duplicate():
		if not is_instance_valid(s): # the code that was told about the last site threw the site away
			continue
		s.work(from + (MOST if not s.by or s.solid else int(lerpf(HURRIED, MOST, clampf((s.by - Time.get_ticks_msec()) / 500.0, 0, 1)))))
		if s.done and s.solid:
			sites.erase(s)
		if Time.get_ticks_usec() - from > MOST or Gore.at_once and rests < 0:
			break
	while rubble and (rests > 0 if Gore.at_once else Time.get_ticks_usec() - from < MOST):
		rests -= 1
		take_apart()
	spent = Time.get_ticks_usec() - from

# One node, from the bottom up, because freeing a node frees every node below.
func take_apart() -> void:
	var last: Variant = rubble[-1]
	if not is_instance_valid(last) or last.is_queued_for_deletion():
		rubble.pop_back()
	elif last.get_child_count() == 0:
		rubble.pop_back()
		last.free()
	else:
		var child: Node = last.get_child(-1)
		if child.get_child_count() > 6:
			rubble.append(child)
		else:
			child.free()

func _exit_tree() -> void:
	Floors.finish()
	for thing: Variant in rubble.duplicate(): # what's in no scene, so nothing else would
		if is_instance_valid(thing) and not thing.get_parent():
			thing.free()
	for s: Variant in sites.duplicate():
		if not s.root.get_parent():
			s.root.free()

# One floor in the making. The site hangs on the floor, so the site goes with the floor, whatever the site was doing.
class Site extends Node:
	const Shell := preload("res://game/shell.gd")
	const Rig := preload("res://game/rig.gd")
	const Goals := preload("res://game/goals.gd")
	const Rush := preload("res://game/rush.gd")

	signal go # there's time to go on
	signal stands
	signal finished

	var mason: Node
	var arena: Node3D
	var root: Node3D
	var ground: ShaderMaterial # what the floor is made of (pools.gd paints the blood into the ground)
	var blood := [] # that the player left on this floor once (memory.gd), as pools.gd writes the stains down
	var number := 0
	var tower := 0
	var way := {}
	var how := {}
	var wanted := true # in the world
	var by := 0 # milliseconds on the clock when a player will stand on the floor, or 0
	var plan := {} # the floor's map
	var map := {} # and what's left of that
	var note := {} # what the player left there, if the floor is built again
	var dead: Array = [] # the bodies that lie there. The bodies aren't on the floor but in arena.game, like every enemy
	var coffins: Array = [] # that you didn't take
	var boxed: Node3D # one dead zombie, if the zombie is in a coffin now, and in which coffin
	var box: Node3D
	var lamps: Array[Vector3] = [] # where the light of each comes from, or came from
	var come_back := false # the player is on the floor again
	var rests := true # the floor is where the floor belongs. The next floor still has to come down
	var built := false # everything solid is made
	var solid := false # and in the world
	var done := false
	var told := 0 # which of the two everybody has been told
	var rush := 0 # 1: no rest until the floor is solid, 2: until the floor is done
	var until := 0 # microseconds on the clock when the site is tired
	var begun := false
	var loose: Array[Node] = [] # still to be put into the world

	func tired() -> bool:
		if rush == 2 or rush == 1 and not solid:
			return false
		if Gore.at_once:
			mason.rests -= 1
			return mason.rests < 0
		return Time.get_ticks_usec() > until

	# Into the world with a floor that was only made ready. soon: how many seconds that may take, if the time matters.
	func place(soon := 0.0) -> void:
		wanted = true
		by = Time.get_ticks_msec() + int(soon * 1000) if soon else 0

	func when_solid(what: Callable) -> void:
		if told > 0:
			what.call()
		else:
			stands.connect(what, CONNECT_ONE_SHOT)

	func finish(all := true) -> void:
		rush = 2 if all else maxi(rush, 1)
		rests = rests or all
		while not solid and wanted or all and not done:
			work(0)
		if rush == 1:
			rush = 0

	# Goes on until the site is tired. Everything asks Floors about this floor as the floor is, whichever of the two floors the player has chosen since.
	func work(tired_at: int) -> void:
		if by and not solid and Time.get_ticks_msec() > by:
			rush = maxi(rush, 1)
		until = tired_at
		Floors.as_if(number, way, go_on)
		if solid and told < 1: # only now, because the code that hears the signal may ask Floors as well
			told = 1
			stands.emit()
		if done and solid and told < 2:
			told = 2
			finished.emit()

	func go_on() -> void:
		arena.unlit = Floors.twist_of(number) == "blackout" or how.has("dark")
		if wanted and built and not solid:
			enter()
		if not done and (solid or not wanted or not built) and not tired():
			if begun:
				go.emit()
			else:
				begun = true
				build()

	# Into the world, what's solid first. A few nodes at a time, because each node takes a moment.
	func enter() -> void:
		if not root.is_inside_tree():
			for child in root.get_children():
				if child != self:
					loose.append(child)
					root.remove_child(child)
			loose.sort_custom(func(a: Node, b: Node) -> bool: return a is StaticBody3D and not b is StaticBody3D)
			arena.game.add_child(root)
			if arena.level and root.position.y < arena.level.position.y - 1: # the rest of the tower only reaches up to under this floor, or the tower would be inside the floor
				arena.city.raise_to(root.position.y, Arena.ground_plan(tower, number))
				if Floors.is_inside(tower, number): # and what's between this floor's ceiling and the floor above, or the floor above hangs in the air
					var gap := Arena.FLOOR_H - Arena.SLAB_H - Arena.WALL_H - Shell.THICK
					var under: Dictionary = Floors.generate(tower, number).duplicate()
					for r: Rect2i in how.get("lid", []) + [Arena.stairs_of(number).cells]: # not under the holes of the floor above, or the player falls through a black floor that isn't there (the user, 2026-12-31)
						for c: Vector2i in Arena.cells_of(r):
							under.erase(c)
					var neck := Node3D.new()
					neck.name = "neck"
					Arena.batch(neck, Arena.pieces(under, ".#cPSHD/T", 99).map(func(r: Rect2i) -> Array:
						return [Transform3D(Basis(), Vector3(r.get_center().x + 0.5 * (r.size.x % 2), 0, r.get_center().y + 0.5 * (r.size.y % 2)) * Arena.CELL + Vector3.UP * (Arena.FLOOR_H - Arena.SLAB_H - gap / 2)), Vector3(r.size.x * Arena.CELL, gap, r.size.y * Arena.CELL), Arena.matte(Color(Floors.theme(tower, number).stone).darkened(0.6))]))
					loose.append(neck)
		while loose:
			root.add_child(loose.pop_front())
			if tired():
				return
		solid = true

	func build() -> void:
		while not rush and not Floors.is_drawn(tower, number):
			await go
		plan = Floors.generate(tower, number)
		map = plan.duplicate()
		for at: Vector2i in arena.memory.which(Floors.area(tower, number), note.get("crates", PackedByteArray())):
			map[at] = "."
		var look := Floors.theme(tower, number)
		var ground: Arena.Paint = arena.builder.ground_of(number)
		while Arena.Laid.unpainted: # the floor's picture, a strip in each frame
			if rush: # which may begin at any time
				Arena.Laid.finish()
			else:
				await go
		ground = ground.duplicate()
		self.ground = ground
		ground.set_shader_parameter("about", Arena.Laid.about(plan, Floors.plan_of(tower, number) not in ["crane", "bowels", "lift"]))
		if tired(): await go
		var torn := plan # the map with the holes
		if how.has("holes"):
			torn = plan.duplicate()
			for r: Rect2i in how.holes:
				for at: Vector2i in Arena.cells_of(r):
					torn[at] = "O"
		var splits: bool = Floors.plan_of(tower, number) == "rift" and not note and not how.has("holes") and not how.has("dark")
		if splits: # the strip that falls later is made of pieces (rift.gd)
			torn = plan.duplicate()
			for at: Vector2i in plan:
				if plan[at] != " " and Floors.rift(number).has_point(at):
					torn[at] = "O"
		# Leave a hole for the stairs coming up.
		for r: Rect2i in Arena.pieces(torn, ".#cPSHD/T", 8, Arena.stairs_of(number - 1).cells if number > 1 else Rect2i()):
			arena.builder.slab(root, Rect2(r.position * Arena.CELL, r.size * Arena.CELL), ground)
		if number > 1 and (note or how.has("gates")) and not how.has("open"): # the stairs you came up by are the floor by now, and the lift needs no hole
			arena.builder.slab(root, Arena.stairwell(number - 1), ground)
		if tired(): await go
		var inside: Shell = null
		if Floors.is_inside(tower, number):
			inside = Shell.new()
			root.add_child(inside)
			await inside.setup(arena, number, look, self)
			for r: Rect2i in how.get("lid", []):
				inside.as_left([[], Arena.cells_of(r), [], [], [], []])
		var frame: Rig = null
		if Floors.shell(tower, number) == "rig":
			frame = Rig.new()
			root.add_child(frame)
			await frame.setup(arena, number, look, self)
		var lifts := Floors.plan_of(tower, number) == "lift" # the deck has railings and a lamp from lift.gd
		var hoisted := Floors.plan_of(tower, number) == "crane" # and the crane floor from crane.gd
		var posts: Array[Vector3] = []
		if not hoisted and not lifts:
			posts = await arena.builder.add_edges(root, plan, look, inside, frame, self)
		if Floors.plan_of(tower, number) == "shaft":
			Arena.Lift.wrecks(root, arena, true if note or how.has("dark") else false)
		if Floors.plan_of(tower, number) == "railway" and not how.has("holes"):
			var line := Arena.Train.new()
			root.add_child(line)
			await line.setup(arena, number, plan, look, self)
		if inside:
			await inside.put_frames(root, self)
		if frame:
			await frame.build(root, self)
			if frame.derrick and how.has("holes"): # the tower is coming down, and the derrick fell long ago
				frame.derrick.is_over(true)
		# dress() makes the bare boxes look like something.
		var whole := plan # the walls without a window
		if inside and look.wall == "bowels":
			whole = plan.duplicate()
			whole[Floors.heart(tower, number)] = "w" # the heart hangs in there
		if inside and inside.saints:
			whole = plan.duplicate()
			for at: Vector2i in inside.saints:
				whole[at] = "w"
		for r in Arena.pieces(whole, "#", 99):
			arena.box(root, Vector3(r.position.x + r.size.x / 2.0, Arena.WALL_H / 2 / Arena.CELL, r.position.y + r.size.y / 2.0) * Arena.CELL, Vector3(r.size.x * Arena.CELL, Arena.WALL_H, r.size.y * Arena.CELL), null)
		if tired(): await go
		for r in Arena.pieces(map, "c", 1): # each crate alone, because crates can break
			arena.box(root, Vector3(r.position.x + r.size.x / 2.0, Arena.CRATE_H / 2 / Arena.CELL, r.position.y + r.size.y / 2.0) * Arena.CELL, Vector3(r.size.x * Arena.CELL, Arena.CRATE_H, r.size.y * Arena.CELL), null)
		for at: Vector2i in plan:
			if plan[at] == "P" and number == 1 and how.is_empty():
				arena.player.position = arena.cell_center(at.x, at.y)
			elif plan[at] == "H" and note.get("medkit", true):
				var up_there: Array = frame.rig.nodes.filter(func(c: Vector2i) -> bool: return Vector3i(c.x, 1, c.y) in frame.rig.decks) if frame else []
				arena.builder.add_pickup(root, arena.cell_center(at.x, at.y) if not up_there else arena.cell_center(up_there[-1].x, up_there[-1].y) + Vector3.UP * Rig.HIGH) # something to go up for
				if how.has("dark"): # the player has to find the medkit
					for m: MeshInstance3D in root.get_child(-1).get_children():
						m.material_override = Arena.glow(Color("a01822"), 0.25)
		if tired(): await go
		if inside:
			inside.glaze()
			await inside.add_lamps(root)
			if look.wall == "bowels":
				var alive := Arena.Bowels.new()
				root.add_child(alive)
				await alive.setup(arena, number, plan, self)
				if note or how.has("holes") or how.has("dark"):
					alive.is_over()
			lamps.assign(inside.lamps.map(func(l: Dictionary) -> Vector3: return l.light.position))
		elif not hoisted and not lifts:
			arena.builder.add_lamps(root, plan, look, posts, number)
		if tired(): await go
		var falls: bool = how.has("holes") # the tower is coming down, and nothing may stand in the way (collapse.gd)
		var taken: Dictionary = arena.builder.add_shops(root, plan, number, inside.saints if inside else {}) if not falls and not lifts else {}
		if lifts: # nothing lies about there
			for at: Vector2i in plan:
				taken[at] = Vector2i.ZERO
		if how.has("dark"): # nothing is for sale down there
			for s in root.get_children():
				if s is Arena.Shop:
					s.waits = true
					if s.kind == "pap": # the machine went when all enemies were dead
						s.free()
		if tired(): await go
		if falls and note:
			note.coffins = []
		if hoisted:
			var hung := Arena.Crane.new()
			root.add_child(hung)
			await hung.setup(arena, number, plan, look, taken, self)
			if note or falls: # the floor was put back on the tower before the player left
				hung.is_over(note.get("rails", []))
		if splits:
			var rift := Arena.Rift.new()
			root.add_child(rift)
			await rift.setup(arena, number, plan, self)
		if Rush.Bell.hangs(tower, number) and not falls:
			Rush.Bell.hang(arena, root, plan, number, taken)
		if tired(): await go
		if Goals.of(tower, number) and not falls:
			var wants := Goals.new()
			root.add_child(wants)
			await wants.setup(arena, number, plan, taken, self)
			if how.has("dark") or note and not arena.player.last.unfinished(number):
				wants.is_over(how.has("dark"))
		if Arena.Jobs.of(tower, number) and not falls:
			var job: Arena.Job = Arena.Jobs.make(Arena.Jobs.of(tower, number))
			root.add_child(job)
			await job.setup(arena, number, plan, taken, self)
			if how.has("dark") or note and not arena.player.last.unfinished(number):
				job.was_over()
		if Floors.plan_of(tower, number) == "studio" and not falls:
			var show := Arena.Studio.new()
			root.add_child(show)
			await show.setup(arena, number, self)
		if note:
			arena.memory.break_again(self, inside)
		built = true
		await go
		arena.hose.lays(root, torn, look.wall, number, taken, inside) # before the dressing, so no cloth hangs over the box
		await arena.builder.dress(root, torn, look, number, taken, inside, self)
		await arena.loose.lays(root, torn, look.wall, number, taken, self)
		root.set_meta("dressed", true) # and walls may break (holes.gd)
		for torn_out: AABB in root.get_meta("bare", []): # a boss or a derrick took the parapet there (wreck.gd)
			arena.clings.unties(torn_out, Vector3.ZERO, root)
		if note:
			await arena.memory.haunt(self)
		done = true

	# The player is on the floor.
	func come() -> void:
		come_back = true
		if root.has_node("neck"): # the floor above goes, and through a hole in the ceiling you see the sky again
			root.get_node("neck").queue_free()
		arena.memory.wake(self) # and the bodies that aren't there yet as the bodies come

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			if is_instance_valid(mason):
				mason.sites.erase(self)
			for thing in loose:
				thing.free()
			for e: Variant in dead:
				if is_instance_valid(e) and not e.is_queued_for_deletion() and e.health <= 0:
					e.queue_free()
