extends Node
# Builds floors a little each frame, so one can come up over you or under you while you fight, and throws them away the same way.
# A floor used to be built in one go, which is 25 ms and more.
#
#   var site = arena.mason.ask(7, {})    begins at once, and floor 7 is where floor 7 belongs. In "how", all of it optional:
#     high = 30.0       that much higher than it belongs
#     ready = true      only made ready: it stays out of the world until you call place()
#     way = {}          which of the two floors it is (Floors.picked). Without it, the one that has been chosen
#     soon = 1.5        seconds until somebody has to stand on it. It gets more time as that comes near, and is then finished at once
#     remembered = true as you left it (memory.gd), with your holes, your stains and your dead
#     dark = true       with its lamps out, but for one that won't die
#     open = true       with the hole you once came up through. Otherwise the stairs have closed it, if you've been there
#     holes = [Rect2i]  cells where it has no ground, and lid = [Rect2i] where the ceiling is gone (collapse.gd)
#   site.root           the floor itself, a Node3D that's there from the start and fills up
#   site.solid          you can stand on it: floor, walls, crates, doors. Until then don't let anybody near it
#   site.done           and it looks like itself, with everybody who lies there. site.when_solid(what) calls what then, or at once
#   site.finish(false)  what's missing until it's solid, all in this frame. finish() is everything
#   arena.mason.clear_away(root)         hides it and takes it apart, a little each frame
#
# Whatever builds a part of a floor gets the site as "b". In any loop that could take long it says
#   if b.tired(): await b.go
# and is called with await all the way up. It may only use what belongs to its floor: while it rests, you go on playing on another.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Gore := preload("res://game/gore.gd")
const MOST := 1500 # microseconds of a frame for all of this. At 120 frames a second there are 8,300, and a crowded fight needs half
const HURRIED := 6000 # when somebody is about to land on it
const FAST := 0.0125 # seconds a frame. On a screen as fast as that only every other one has a physics step in it
const RESTS := 60 # instead, in the tests, which count frames and must not depend on how fast the computer is
const AHEAD := 2.0 # seconds into a floor before the next one is made ready. Nobody has come out of the ground yet

var arena: Node3D
var sites: Array[Site] = [] # not done yet, or done and not in the world
var rubble := [] # what's going, the last one first
var rests := 0
var seen := 0 # the last physics step
var due := INF # seconds until the next floor is made ready, or, when it's there, the one you could take instead
var other := {} # the way to it that you could take instead, as long as its map isn't there: it gets carved in a gravestone
var spent := 0 # microseconds the last frame took, and the longest that was
var longest := 0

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
		arena.sealed() # it can't be there twice
	if how.get("remembered", false):
		s.note = arena.memory.note(number)
	s.way = how.get("way", s.note.get("way", Floors.picked.get(number, {})))
	s.wanted = not how.has("ready")
	s.by = Time.get_ticks_msec() + int(how.soon * 1000) if how.has("soon") else 0
	s.root = Node3D.new()
	s.root.position.y = Arena.floor_y(number) + how.get("high", 0.0)
	s.root.add_child(s)
	if s.by:
		sites.push_front(s)
	else:
		sites.append(s)
	return s

static func site_of(root: Variant) -> Site:
	return root.get_node_or_null("site") if is_instance_valid(root) else null

# The floor you'd climb to that way, if it has been made ready, or a new one.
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
		arena.city.raise_to(arena.level.position.y, Arena.ground_plan(arena.tower_seed, maxi(arena.wave, 1), 99))
	var s := site_of(thing)
	if s:
		sites.erase(s)
		for e: Variant in s.dead:
			if is_instance_valid(e) and e.health <= 0: # who's up again is a zombie like any other, and counts as one
				e.hide()
				e.remove_from_group("bodies")
				e.process_mode = PROCESS_MODE_DISABLED # or it goes on moving while half of it is gone
				rubble.append(e)
		s.dead.clear()
	thing.hide()
	for group: String in ["shops", "pickups", "last_lamps"]: # they'd still be in reach
		for n in get_tree().get_nodes_in_group(group):
			if thing.is_ancestor_of(n):
				n.remove_from_group(group)
	thing.process_mode = PROCESS_MODE_DISABLED # which takes its bodies out of physics too
	rubble.append(thing)

func _process(delta: float) -> void:
	var from := Time.get_ticks_usec()
	rests = RESTS
	if other and Floors.as_if(arena.wave + 1, other, Floors.is_drawn.bind(arena.tower_seed, arena.wave + 1)):
		other = {}
	if not arena.over and not get_tree().paused:
		due -= delta
		if due <= 0:
			due = INF
			var up: int = arena.wave + 1
			var way := Floors.other_way(arena.tower_seed, up)
			above(Floors.picked.get(up, {}) if not arena.next else {} if up in Floors.picked else way)
			if not Floors.one_way(up):
				other = way
	var steps := Engine.get_physics_frames()
	var stepped := steps != seen and delta < FAST and not Gore.at_once # everybody has just moved in this frame. The next one is half empty
	seen = steps
	if stepped and not sites.any(func(s: Site) -> bool: return s.by and not s.solid):
		spent = 0
		return
	for s: Variant in sites.duplicate():
		if not is_instance_valid(s): # whoever was told about the last one threw it away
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
	longest = maxi(longest, spent)

# One thing, from the bottom up, because freeing a node frees everything on it.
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

# One floor that's being built. It hangs on the floor, so it goes with it, whatever it was doing.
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
	var number := 0
	var tower := 0
	var way := {}
	var how := {}
	var wanted := true # in the world
	var by := 0 # milliseconds on the clock when somebody will stand on it, or 0
	var plan := {} # its map
	var map := {} # and what's left of that
	var note := {} # what you left there, if it's built again
	var dead: Array = [] # who lies there. They aren't on the floor but in arena.game, like everybody
	var coffins: Array = [] # that you didn't take
	var boxed: Node3D # one of the dead, if he's in one of those now, and in which
	var box: Node3D
	var lamps: Array[Vector3] = [] # where the light of each comes from, or came from
	var come_back := false # you're on it again
	var rests := true # it's where it belongs. The next one still has to come down
	var built := false # everything solid is made
	var solid := false # and in the world
	var done := false
	var told := 0 # which of the two everybody has been told
	var rush := 0 # 1: no rest until it's solid, 2: until it's done
	var until := 0 # microseconds on the clock when it's tired
	var begun := false
	var loose: Array[Node] = [] # still to be put into the world

	func tired() -> bool:
		if rush == 2 or rush == 1 and not solid:
			return false
		if Gore.at_once:
			mason.rests -= 1
			return mason.rests < 0
		return Time.get_ticks_usec() > until

	# Into the world with one that was only made ready. soon: how many seconds that may take, if it matters.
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

	# Goes on until it's tired. Everything asks Floors about this floor as it is, whichever of the two you've chosen since.
	func work(tired_at: int) -> void:
		if by and not solid and Time.get_ticks_msec() > by:
			rush = maxi(rush, 1)
		until = tired_at
		Floors.as_if(number, way, go_on)
		if solid and told < 1: # only now, because whoever hears it may ask Floors as well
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

	# Into the world, what's solid first. A few things at a time, because each of them takes a moment.
	func enter() -> void:
		if not root.is_inside_tree():
			for child in root.get_children():
				if child != self:
					loose.append(child)
					root.remove_child(child)
			loose.sort_custom(func(a: Node, b: Node) -> bool: return a is StaticBody3D and not b is StaticBody3D)
			arena.game.add_child(root)
			if arena.level and root.position.y < arena.level.position.y - 1: # the rest of the tower only reaches up to under it, or it would be inside
				arena.city.raise_to(root.position.y, Arena.ground_plan(tower, number, 99))
				if Floors.is_inside(tower, number): # and what's between its ceiling and the floor above, or that one hangs in the air
					var gap := Arena.FLOOR_H - Arena.SLAB_H - Arena.WALL_H - Shell.THICK
					var neck := Node3D.new()
					neck.name = "neck"
					Arena.batch(neck, Arena.ground_plan(tower, number, 99).map(func(r: Rect2) -> Array:
						return [Transform3D(Basis(), Vector3(r.get_center().x, Arena.FLOOR_H - Arena.SLAB_H - gap / 2, r.get_center().y)), Vector3(r.size.x, gap, r.size.y), Arena.matte(Color(Floors.theme(tower, number).stone).darkened(0.6))]))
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
		var ground: Arena.Paint = arena.ground_of(number)
		if tired(): await go
		ground = ground.duplicate()
		ground.set_shader_parameter("about", Arena.Laid.about(plan, Floors.plan_of(tower, number) != "crane"))
		if tired(): await go
		var torn := plan # with its holes
		if how.has("holes"):
			torn = plan.duplicate()
			for r: Rect2i in how.holes:
				for at: Vector2i in Arena.cells_of(r):
					torn[at] = "O"
		# Leave a hole for the stairs coming up. In small slabs, because only a few lamps can light each.
		for r: Rect2i in Arena.pieces(torn, ".#cPSHD/", 8, Arena.stairs_of(number - 1).cells if number > 1 else Rect2i()):
			arena.slab(root, Rect2(r.position * Arena.CELL, r.size * Arena.CELL), ground)
		if number > 1 and note and not how.has("open"): # the stairs you came up by are the floor by now
			arena.slab(root, Arena.stairwell(number - 1), ground)
		if tired(): await go
		var inside: Shell = null
		if Floors.is_inside(tower, number):
			inside = Shell.new()
			root.add_child(inside)
			await inside.setup(arena, number, look, self)
			for r: Rect2i in how.get("lid", []):
				inside.as_left([[], Arena.cells_of(r), [], [], []])
		var frame: Rig = null
		if Floors.shell(tower, number) == "rig":
			frame = Rig.new()
			root.add_child(frame)
			await frame.setup(arena, number, look, self)
		var hoisted := Floors.plan_of(tower, number) == "crane" # that has railings and lamps of its own (crane.gd)
		var posts: Array[Vector3] = []
		if not hoisted:
			posts = await arena.add_edges(root, plan, look, inside, frame, self)
		if frame:
			await frame.build(root, self)
		# dress() makes these look like something.
		for r in Arena.pieces(plan, "#", 99):
			arena.box(root, Vector3(r.position.x + r.size.x / 2.0, Arena.WALL_H / 2 / Arena.CELL, r.position.y + r.size.y / 2.0) * Arena.CELL, Vector3(r.size.x * Arena.CELL, Arena.WALL_H, r.size.y * Arena.CELL), null)
		if tired(): await go
		for r in Arena.pieces(map, "c", 1): # each by itself, because they can break
			arena.box(root, Vector3(r.position.x + r.size.x / 2.0, Arena.CRATE_H / 2 / Arena.CELL, r.position.y + r.size.y / 2.0) * Arena.CELL, Vector3(r.size.x * Arena.CELL, Arena.CRATE_H, r.size.y * Arena.CELL), null)
		for at: Vector2i in plan:
			if plan[at] == "P" and number == 1 and how.is_empty():
				arena.player.position = arena.cell_center(at.x, at.y)
			elif plan[at] == "H" and note.get("medkit", true):
				var up_there: Array = frame.rig.nodes.filter(func(c: Vector2i) -> bool: return Vector3i(c.x, 1, c.y) in frame.rig.decks) if frame else []
				arena.add_pickup(root, arena.cell_center(at.x, at.y) if not up_there else arena.cell_center(up_there[-1].x, up_there[-1].y) + Vector3.UP * Rig.HIGH) # something to go up for
				if how.has("dark"): # you have to find it
					for m: MeshInstance3D in root.get_child(-1).get_children():
						m.material_override = Arena.glow(Color("a01822"), 0.25)
		if tired(): await go
		if inside:
			inside.glaze()
			await inside.add_lamps(root, self)
			lamps.assign(inside.lamps.map(func(l: Dictionary) -> Vector3: return l.light.position))
		elif not hoisted:
			arena.add_lamps(root, plan, look, posts, number)
		if tired(): await go
		var falls: bool = how.has("holes") # the tower is coming down, and nothing may stand in the way (collapse.gd)
		var taken: Dictionary = arena.add_shops(root, plan, number) if not falls else {}
		if how.has("dark"): # nothing is for sale down there
			for s in root.get_children():
				if s is Arena.Shop:
					s.waits = true
					if s.kind == "pap": # it went when they were all dead
						s.free()
		if tired(): await go
		if falls and note:
			note.coffins = []
		if hoisted:
			var hung := Arena.Crane.new()
			root.add_child(hung)
			await hung.setup(arena, number, plan, look, taken, self)
			if note or falls: # it was put back on the tower before you left
				hung.is_over(note.get("rails", []))
		if Rush.Bell.hangs(tower, number) and not falls:
			Rush.Bell.hang(arena, root, plan, number, taken)
		if tired(): await go
		if Goals.of(tower, number) and not falls:
			var wants := Goals.new()
			root.add_child(wants)
			wants.setup(arena, number, plan, taken)
			if how.has("dark") or note and not arena.player.last.unfinished(number):
				wants.is_over(how.has("dark"))
		if note:
			arena.memory.break_again(self, inside)
		built = true
		await go
		await arena.dress(root, torn, look, number, taken, inside, self)
		if note:
			await arena.memory.haunt(self)
		done = true

	# You're on it.
	func come() -> void:
		come_back = true
		if root.has_node("neck"): # the floor above goes, and through a hole in the ceiling you see the sky again
			root.get_node("neck").queue_free()
		arena.memory.wake(self) # and those who aren't there yet as they come

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			if is_instance_valid(mason):
				mason.sites.erase(self)
			for thing in loose:
				thing.free()
			for e: Variant in dead:
				if is_instance_valid(e) and not e.is_queued_for_deletion() and e.health <= 0:
					e.queue_free()
