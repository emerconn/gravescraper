extends Node3D
# Where friends gather (issue 82): the cemetery around the player's own grave (grave.gd). Every friend lies in a grave of the friend's own, and the four graves
# lie in a half circle, so everybody sees everybody. A friend who joins breaks the ground open, and a headstone pushes up. Space stands up and looks over the edge.
# F pulls the cord of a bell, which means READY. When all bells ring, the dead wake up and the climb begins for everybody at the same moment.
#
# Every machine shows the player's own grave in the same place, right before the tower, and the friends' graves around that grave (`placed`). What goes over the
# line is seen from the sender's own grave, so nobody has to know where the grave lies on another machine. How a player looks is a few bytes in every message
# (`block`), which may get lost. What happens once is told with `tells`, and the leader (coop.gd) says when the climb begins.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const Plot := preload("res://game/plot.gd")
const Sitter := Plot.Sitter
const Sfx := preload("res://game/sfx.gd")
const Keys := preload("res://game/keys.gd")
const Epitaph := preload("res://game/epitaph.gd")
const Pelt := preload("res://game/pelt.gd")
const Wakers := preload("res://game/wakers.gd")
const TowerSign := preload("res://game/tower_sign.gd")
const Churchyard := preload("res://game/churchyard.gd")
const DEEP := Plot.DEEP
const ORDER := [1, 0, 2, 3] # which player lies where in the half circle, so the host has a friend on each side
const ROUND := 4.7 # metres from the middle of the circle to the middle of each grave,
const STEP := 0.91 # and from one grave to the next
const BLOCK := 22 # bytes about a player in every message
const RINGS := 0.9 # seconds all bells ring before the climb begins
const WAKES := 1.7 # and how long the dead have, when no helicopter comes
const FORCES := 1.6 # seconds the leader holds the cord to begin without the others
const PATIENCE := 20.0 # seconds a player's bell has to ring until that player can begin without the others too: the leader may be the one who sleeps
const AGAIN := 0.3 # seconds after a pull until the player can take the word back
const RISEN := 1.4 # seconds the player sees the dead come up before the scene with the helicopter begins
const TURNS := 0.0022 # of the view, as in player.gd
const SEES := 52.0 # degrees from top to bottom that the player sees standing: fewer than in the fight, so the friends are nearer
const CLODS := 0.56 # metres, the blocks of the ground
const WIDE := 13.0 # metres, how far the ground of blocks reaches to each side from the middle of the circle
const PAGE := "FRIENDS" # of the menu (pages.gd)
const FILLED := 0.9 # how full the grave is when the player is buried,
const FREE := 0.35 # and when the player has dug the player out: eight strokes
const FRESH := 5.0
const FLIES := 1.4 # seconds a block of the ground is in the air

var grave: Node3D
var arena: Node3D
var hud: CanvasLayer
var plots := {} # number: Plot, with this player's own
var people := {} # number: what the friend's machine said last: {ready, act, nr, up, yaw, pitch, ...}
var pretends: Array[int] = [] # friends who are only there so that a player who is alone sees the lobby (console.gd)
var me := 0
static var seat := 0 # which player a player without real friends is: for pictures from every player's eyes
var body: Sitter # this player's own
var wants_up := false
var is_ready := false
var acts := 0 # how many things the player has done, so that friends see each only once
var due := -1 # what the player does as soon as the player stands
var ground := {} # which grave: the blocks of the ground that lie over the grave
var shards: Array[Dictionary] = [] # blocks of the ground in the air
var scene := Node3D.new() # what stands around the circle
var yard: Churchyard
var together := 0.0 # seconds since all bells ring
var held := 0.0 # seconds the player has held the cord
var holding := false
var ready_for := {} # number: seconds that player's bell has been ringing. Runs back when the word is taken back, because holding the key takes the word back first
var under := false # buried, until the player has dug the player out
var fresh := 0.0 # seconds that no earth stays in the grave, after that
var wakes := -1.0 # seconds since the dead woke up, or below 0
var flies := false # and whether the helicopter comes
var dead: Wakers # who wakes up when all bells ring
var sign_post: TowerSign # which tower comes next
var cover: Array[Node3D] = [] # earth before the player's eyes, from the bottom up
var pelt: Pelt # what flies from grave to grave
var hints := Control.new() # the keys, drawn while the player stands
var hints_at := Vector2.ZERO # where the picture beside a key is drawn right now
var room := "" # what the player's own headstone says about the room
var clock := 0.0
var stood := false # whether the player stands, and the writing on the walls is gone
var shown := false # the circle, instead of the fence and the hearse around the menu's grave

func _init(on: Node3D) -> void:
	grave = on
	arena = on.arena
	hud = on.hud

func _ready() -> void:
	me = arena.coop.net.me if arena.coop and arena.coop.net.me >= 0 else seat
	lay_ground()
	yard = Churchyard.new(self)
	scene.add_child(yard)
	add_child(scene)
	scene.hide()
	var own := Plot.new(self, me, true)
	plots[me] = own
	add_child(own)
	body = own.body
	pelt = Pelt.new(self)
	scene.add_child(pelt)
	sign_post = TowerSign.new(self)
	sign_post.position = Vector3(0, DEEP, -ROUND)
	scene.add_child(sign_post)
	grave.pages.drop(PAGE)
	grave.pages.add(PAGE, writes_page)
	dead = Wakers.new(self)
	scene.add_child(dead)
	covers_eyes()
	recalls()
	hints.set_anchors_preset(Control.PRESET_FULL_RECT)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints.draw.connect(paint_keys)
	hud.add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# Where that player's grave lies, seen from this player's own.
func placed(id: int) -> Transform3D:
	var at := func(k: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, ORDER.find(k & 3) * STEP)) * Transform3D(Basis(), Vector3(0, 0, ROUND))
	return (at.call(me) as Transform3D).affine_inverse() * (at.call(id) as Transform3D)

# A place in the circle, the same place for every player.
func common(at: Vector3) -> Vector3:
	return Basis(Vector3.UP, -ORDER.find(me) * STEP) * at + Vector3(0, DEEP, -ROUND)

# --- The place ---

# The ground is made of blocks, and the blocks over each grave wait to be thrown out.
func lay_ground() -> void:
	var d := Dressing.new({}, 71)
	d.stuff = "worn"
	d.edge = 0.03
	var many := ceili(WIDE / CLODS)
	var over: Array[Array] = []
	for x in range(-many, many + 1):
		for z in range(-many, many + 1):
			var at := Vector3(x * CLODS, 0, z * CLODS - ROUND)
			var whose := -1
			for id in 4:
				var in_plot := placed(id).affine_inverse() * at
				if Geometry2D.is_point_in_polygon(Vector2(in_plot.x, in_plot.z) * 0.93, Plot.edge(id == me)):
					whose = id
			if whose == me:
				continue
			var box := [Transform3D(Basis.from_euler(Vector3(d.some(-0.04, 0.04), d.some(-0.1, 0.1), d.some(-0.04, 0.04))), at + Vector3.UP * (DEEP - 0.27 + d.some(0, 0.07))), Vector3(CLODS * 1.08, 0.5, CLODS * 1.08), d.paint(["1b2318", "20291b", "182015", "262a1c", "2a241a"][d.rng.randi() % 5])]
			d.boxes.append(box)
			if whose >= 0:
				over.append([whose, box])
			elif d.rng.randf() < 0.5:
				for k in 2:
					var tuft := at + Vector3(d.some(-0.3, 0.3), DEEP + 0.07, d.some(-0.3, 0.3))
					d.add(Vector3(0.024, d.some(0.12, 0.34), 0.024), tuft, d.paint(["26331c", "1c2816", "384422"][d.rng.randi() % 3]), Vector3(d.some(-0.5, 0.5), 0, d.some(-0.5, 0.5)))
	var edge := many * CLODS + CLODS / 2 # and the ground further away
	for part: Array in [[-30.0, 30.0, -26.2, -ROUND - edge], [-30.0, 30.0, -ROUND + edge, 25.6], [-30.0, -edge, -ROUND - edge, -ROUND + edge], [edge, 30.0, -ROUND - edge, -ROUND + edge]]:
		d.add(Vector3(part[1] - part[0], 0.4, part[3] - part[2]), Vector3((part[0] + part[1]) / 2, DEEP - 0.22, (part[2] + part[3]) / 2), d.paint("1b2318"))
	Arena.batch(scene, d.boxes)
	for o: Array in over:
		ground.get_or_add(o[0], []).append(o[1])

# --- Who is here ---

# The friends in the cemetery, without this player.
func friends() -> Array:
	return people.keys()

# Whether this is the lobby right now: this player lies in the grave with friends, or waits for friends, and nobody climbs yet.
func is_open() -> bool:
	if pretends:
		return grave.how in ["menu", "death", "out"] and (arena.wave == 0 or arena.over) and wakes < 0
	return arena.coop != null and arena.coop.net.is_in() and not arena.coop.waiting and grave.landed and wakes < 0 and (grave.how == "menu" and not arena.arrival or grave.how in ["death", "out"] and grave.is_written()) and not climb_is_on()

func climb_is_on() -> bool:
	return not arena.over and arena.coop.net.others().any(func(id: int) -> bool: return not arena.coop.net.silent(id) and arena.coop.mates.has(id) and not arena.coop.mates[id].away)

func company() -> bool:
	return is_open() and not friends().is_empty()

# Whether the mouse turns the player's head.
func looks_about() -> bool:
	return wants_up and (is_open() or wakes >= 0) and grave.how != ""

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# Everybody who has no bell yet, by name.
func sleepers() -> Array:
	var missing: Array = friends().filter(func(id: int) -> bool: return not people[id].ready and not people[id].get("silent", false))
	if arena.coop: # who is still on the way into the lobby counts as well
		missing.append_array(arena.coop.net.others().filter(func(id: int) -> bool: return not people.has(id) and not arena.coop.net.silent(id)))
	return missing

static func name_of(id: int) -> String:
	return Sitter.Mate.LOOKS[id & 3].name

# A friend's place on the line has said something, or nothing more (coop.gd).
func meets() -> void:
	var there := {}
	if arena.coop:
		if arena.coop.net.me >= 0 and arena.coop.net.me != me: # another number after the line broke: another place in the circle
			grave.new_lobby()
			return
		for id: int in arena.coop.graves:
			if id != me and id in arena.coop.net.here:
				there[id] = read(arena.coop.graves[id])
				there[id].silent = arena.coop.net.silent(id) # the lantern goes out, and nobody waits for the friend
	for id in pretends:
		there[id] = people[id]
	people = there
	for id: int in people:
		if not plots.has(id) or plots[id].leaves > Plot.SHUTS:
			if plots.has(id):
				plots[id].free()
			var one := Plot.new(self, id, false)
			one.transform = placed(id)
			one.visible = shown
			plots[id] = one
			add_child(one)
			if recalled and clock < 6: # the friend was here before the game built another tower
				one.opened = 99.0
				continue
			noise("sod_heaves", one.global_position, 0.9)
			grave.shock = maxf(grave.shock, 0.7)
			grave.crumble(26, 1.2)
		elif plots[id].leaves >= 0:
			plots[id].leaves = -1.0
	for id: int in plots:
		if id != me and not people.has(id) and plots[id].leaves < 0:
			plots[id].leaves = 0.0
			noise("plot_sinks", plots[id].global_position, 0.75, 3.0)

# --- The line ---

# What friends have to know to show this player, in every message.
func block() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BLOCK)
	out[0] = int(is_ready) | int(body.hat) << 1
	out[1] = body.act
	out[2] = acts & 255
	out[3] = roundi(body.up * 255)
	out.encode_s16(4, roundi(wrapf(body.yaw, -PI, PI) * 10000))
	out.encode_s16(6, roundi(body.pitch * 10000))
	out[8] = roundi(plots[me].earth * 255)
	out[9] = body.holds
	var climb := Epitaph.last(arena)
	for i in 2:
		out.encode_u16(10 + i * 2, clampi(climb[i], 0, 65535))
	out[14] = clampi(climb[2], 0, 255)
	out[15] = TowerSign.choice
	out.encode_u32(16, sign_post.tower())
	out[20] = mini(pelt.tally, 255)
	out[21] = mini(pelt.heads, 255)
	return out

# The other way round, and never a value that makes no sense, because the bytes come from another player's computer.
static func read(b: PackedByteArray) -> Dictionary:
	return {ready = bool(b[0] & 1), hat = bool(b[0] & 2), act = b[1] % Sitter.LASTS.size(), nr = b[2], up = b[3] / 255.0, yaw = b.decode_s16(4) / 10000.0, pitch = clampf(b.decode_s16(6) / 10000.0, -1.5, 1.5),
		earth = b[8] / 255.0, holds = b[9] % 3, climb = [mini(b.decode_u16(10), Epitaph.MOST.floor), mini(b.decode_u16(12), Epitaph.MOST.far), mini(b[14], Epitaph.DEATHS.size() - 1)], tower = [b[15] % 3, b.decode_u32(16) % 1000000], tally = b[20], heads = b[21]}

# What happens once. For friends only, and only while friends are there.
func tells(what: String, values := []) -> void:
	if arena.coop:
		arena.coop.net.tell("lobby", [what, values])

func hear(from: int, v: Array) -> void:
	if v.size() != 2 or not v[0] is String or not v[1] is Array:
		return
	match v[0]:
		"go":
			if from == arena.coop.net.runs_room() and arena.coop.fits(v[1], [TYPE_BOOL]):
				goes(v[1][0])
		"hurry": # a little sooner than on the friend's own machine, because of the line and the key that takes the word back
			if leads() and is_open() and ready_for.get(from, 0.0) > PATIENCE - 6 and may_begin():
				begins()
		"toss":
			if arena.coop.fits(v[1], [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3]) and v[1][0] in range(3) and from in plots and v[1][1].length() < 5 and v[1][2].length() < 40:
				pelt.flies(from, v[1][0], plots[from].transform * v[1][1], plots[from].transform.basis * v[1][2])
		"load":
			if arena.coop.fits(v[1], [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_INT]) and from in plots and v[1][0].length() < 5 and v[1][1].length() < 40:
				pelt.scatters(from, plots[from].transform * v[1][0], plots[from].transform.basis * v[1][1], v[1][2])
		"struck":
			if arena.coop.fits(v[1], [TYPE_INT, TYPE_VECTOR3, TYPE_INT, TYPE_BOOL, TYPE_BOOL]) and v[1][1].length() < 1.1:
				pelt.struck(v[1][0], v[1][1], clampi(v[1][2], 0, 2), v[1][3], v[1][4])
		"crow":
			if arena.coop.fits(v[1], [TYPE_INT]):
				pelt.crow_falls(v[1][0], Vector3(randfn(0, 0.5), 0, randfn(0, 0.5)))

# --- Every frame, also while the helicopter comes ---

func step(delta: float) -> void:
	clock += delta
	fresh -= delta
	meets()
	var open := is_open()
	if not open or hud.console.visible or hud.asks(): # a key that comes up now, nobody tells the lobby
		holding = false
	if not open and wakes < 0:
		wants_up = false
		is_ready = false
		together = 0.0
	body.up = move_toward(body.up, float(wants_up), delta / 0.55)
	if due >= 0 and body.up > 0.8:
		does(due)
		due = -1
	plays_friends(delta)
	for id: int in people:
		show_friend(plots[id], people[id], delta)
	plots[me].ready_now = is_ready
	for id: int in plots.keys():
		plots[id].step(delta)
		if plots[id].leaves > Plot.SHUTS:
			plots[id].queue_free()
			plots.erase(id)
	fly(delta)
	pelt.step(delta)
	works()
	sign_post.step(delta)
	dead.step(delta)
	yard.step(delta, smoothstep(0.14, 0.8, body.up) * (1 - 0.6 * smoothstep(0.0, 0.7, wakes)), # the dead tear the mist apart, or nobody would see the dead
		 arena.arrival.washes() if arena.arrival else 0.0)
	tells_room()
	hints.queue_redraw()
	for i in cover.size():
		cover[i].visible = wants_up and plots[me].earth > 0.5 + 0.5 * i / cover.size()
	body.visible = not grave.staged and body.up > 0.3 # lying down, the hands would hide the writing on the walls, and on the rope the player has the arms of the fight again (arrival.gd)
	for id: int in people:
		if arena.arrival and arena.arrival.has_lifted(id):
			plots[id].body.hide()
	shows_circle(body.up > 0.14)
	if stood != (body.up > 0.45):
		stood = body.up > 0.45
		if not grave.staged:
			grave.reveal()
	if wakes >= 0:
		wake(delta)
		return
	together = together + delta if open and is_ready and friends() and sleepers().is_empty() else 0.0
	for id: int in plots:
		ready_for[id] = clampf(ready_for.get(id, 0.0) + (delta if (is_ready if id == me else people.has(id) and people[id].ready) else -delta), 0, PATIENCE + 6) if open else 0.0
	held = held + delta if open and holding and may_hurry() and friends() else 0.0 # also when the player's own bell rings already: then the pull has taken the word back, and that doesn't matter any more
	if (together > RINGS or held > FORCES) and may_begin():
		begins()
	elif held > FORCES and not leads(): # the leader's game begins for everybody, also when the leader sleeps
		held = 0.0
		holding = false
		tells("hurry")

func may_hurry() -> bool:
	return leads() or ready_for.get(me, 0.0) > PATIENCE

# The leader doesn't wait any longer.
func forces() -> void:
	if company() and may_begin():
		begins()
	elif company() and not leads() and may_hurry():
		tells("hurry")

# After a climb some friends may still be falling, or running out of the tower.
func may_begin() -> bool:
	return leads() and (not arena.over or arena.over_time > 3.5 and (not arena.collapse or arena.collapse.settled()))

func begins() -> void:
	var by_air: bool = not arena.over and not arena.Arrival.off and arena.loaded and not grave.still() and not arena.option("cmd") and not arena.option("seed") or not pretends.is_empty()
	tells("go", [by_air])
	goes(by_air)

# --- Pretended friends, for a player who wants to see the lobby alone (console.gd) ---

static func nobody() -> Dictionary:
	return {ready = false, hat = true, act = Sitter.IDLE, nr = 0, up = 1.0, yaw = 0.0, pitch = 0.0, earth = 0.0, holds = 0, climb = [randi_range(1, 24), randi_range(60, 620), randi_range(1, Epitaph.DEATHS.size() - 1)], tower = [0, 0], tally = 0, heads = 0}

func pretend(many: int) -> void:
	pretends.assign(range(4).filter(func(id: int) -> bool: return id != me).slice(0, clampi(many, 1, 3)))
	for id in pretends:
		people[id] = nobody()
		people[id].merge({next = randf_range(1.5, 4.0), looks_at = me, slow = 2.0 + 2.5 * pretends.find(id)})

func plays_friends(delta: float) -> void:
	for id in pretends:
		var p := people[id] as Dictionary
		if not p.has("next"):
			continue
		p.next -= delta
		p.slow -= delta * float(is_ready)
		var to := placed(id).affine_inverse() * (plots[p.looks_at] as Node3D).position
		if p.get("hatless", 0.0) > 0:
			p.hatless -= delta
		p.hat = p.get("hatless", 0.0) <= 0
		p.fresh = p.get("fresh", 0.0) - delta
		p.lies = p.get("lies", 0.0) + delta if p.earth > FILLED else 0.0
		if p.lies > 3.0: # the friend waves for help, and then gives up waiting
			p.earth = 0.0
			p.fresh = FRESH
		p.earth = maxf(p.earth - delta * 0.02, 0)
		p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z) + sin(clock * 0.7 + id) * 0.15, 1 - exp(-delta * 4))
		p.pitch = sin(clock * 0.5 + id * 2) * 0.08
		if is_ready and p.slow < 0 and not p.ready: # each friend rings a little later than the player
			p.ready = true
			p.act = Sitter.PULLS
			p.nr += 1
			p.next = 2.0
		elif p.next < 0:
			p.next = randf_range(1.2, 3.5)
			p.act = Sitter.THROWS if randf() < 0.75 else Sitter.SHOVELS
			p.nr += 1
			p.holds = randi() % 3
			p.looks_at = plots.keys().filter(func(other: int) -> bool: return other != id).pick_random()

func show_friend(p: Plot, says: Dictionary, delta: float) -> void:
	if not says:
		return
	var b := p.body
	var quick := 1 - exp(-delta * 14)
	b.yaw = lerp_angle(b.yaw, says.yaw, quick)
	b.pitch = lerpf(b.pitch, says.pitch, quick)
	b.up = move_toward(b.up, says.up, delta * 3)
	b.hat = says.hat
	b.holds = says.holds
	if says.earth < p.earth - 0.25 and p.earth > 0.3: # the friend breaks out of the earth
		throws_dirt(p.global_position + Vector3.UP * DEEP, 50, 6.5)
		noise("soil_scatters", p.global_position + Vector3.UP * DEEP, 1.15)
	p.earth = says.earth
	p.ready_now = says.ready
	p.is_dark = says.get("silent", false)
	p.carve([name_of(p.who)] + Epitaph.says(says.climb) + ["  ".join(["CROWS %d" % says.tally if says.tally else "", "HEADS %d" % says.heads if says.heads else ""].filter(func(line: String) -> bool: return line != ""))])
	if says.nr != b.get_meta("nr", 0):
		b.set_meta("nr", says.nr)
		if says.act != Sitter.IDLE:
			b.begins(says.act)

# The circle of graves takes the place of the fence, the tree and the hearse, which stand where the friends' graves are.
func shows_circle(on: bool) -> void:
	for id: int in plots:
		plots[id].visible = on or id == me
	if on != shown:
		shown = on
		scene.visible = on
		grave.around.visible = not on
		grave.strewn.visible = not on
	if on: # the player's own headstone sinks, or the headstone would stand before the middle of the circle
		grave.stone.position.y = DEEP - 1.9 * smoothstep(0.1, 0.9, body.up)
	for id: int in ground:
		if id != me and plots.has(id):
			breaks_open(id)
		elif id != me:
			closes(id)

# --- The ground ---

# The blocks over a new grave are thrown out, and lie around the grave from then on.
func breaks_open(id: int) -> void:
	var p: Plot = plots[id]
	if not shown: # nobody sees the ground break, so the ground waits
		p.opened = 0.0 if p.opened < 0.2 else p.opened
		return
	if p.leaves >= 0:
		closes(id)
		return
	for b: Array in ground[id]:
		if b.size() > 5 or p.opened < 0.1:
			continue
		if p.opened >= 99:
			b.append(true)
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), b[0].origin))
			continue
		var off: Vector3 = b[0].origin - p.position
		b.append(true) # is out
		var way := Vector3(off.x, 0, off.z).normalized()
		shards.append({box = b, at = b[0], speed = way * randf_range(2.0, 4.4) + Vector3.UP * randf_range(3.6, 6.4), spin = Vector3(randfn(0, 4), randfn(0, 4), randfn(0, 4)), t = 0.0, size = 1.0})
	if p.opened < 0.15 and p.opened > 0.05 and not p.has_meta("bang"):
		p.set_meta("bang", true)
		thumps(p.global_position + Vector3.UP * DEEP, 1.4)
		noise("soil_scatters", p.global_position)
		throws_dirt(p.global_position + Vector3.UP * DEEP, 26, 5.0)
		yard.sweep(p.global_position + Vector3.UP * DEEP, 4.5)

# A grave that nobody lies in any more fills with earth: the blocks are back, a little lower than before.
func closes(id: int) -> void:
	for b: Array in ground[id]:
		if b.size() > 5:
			b.resize(5)
			var low: Transform3D = b[0].translated(Vector3.DOWN * 0.16)
			shards.append({box = b, at = low.translated(Vector3.DOWN * 1.3), to = low, speed = Vector3.ZERO, spin = Vector3.ZERO, t = 0.0, size = 1.0})

func fly(delta: float) -> void:
	for s in shards:
		s.t += delta
		if s.has("to"):
			s.at = s.at.interpolate_with(s.to, 1 - exp(-delta * 5))
		else:
			s.speed.y -= 13 * delta
			s.at = Transform3D(Basis.from_euler(s.spin * delta) * s.at.basis, s.at.origin + s.speed * delta)
			s.size = 1.0 - 0.45 * minf(s.t, 1)
			if s.speed.y < 0 and s.at.origin.y < DEEP - 0.05: # the block lands, and stays as a clod beside the grave
				s.at.origin.y = DEEP - 0.05
				s.t = FLIES
		s.box[3].set_instance_transform(s.box[4], s.at.scaled_local(s.box[1] * s.size))
	shards = shards.filter(func(s: Dictionary) -> bool: return s.t < FLIES)

# --- What the player does ---

# Whether the lobby takes this event, and nobody else. Lying down, the mouse belongs to the writing on the walls (grave.gd).
func takes(event: InputEvent) -> bool:
	if not is_open():
		return false
	if event is InputEventMouseMotion and wants_up:
		var turn: Vector2 = event.screen_relative * TURNS * hud.sensitivity.value
		body.yaw = wrapf(body.yaw - turn.x, -PI, PI)
		body.pitch = clampf(body.pitch - turn.y, -1.3, 1.3)
		return true
	if event is InputEventKey and event.echo or not (event is InputEventKey or event is InputEventMouseButton):
		return false
	if wants_up and is_buried() and not is_key(event, "use") and not (event is InputEventKey and event.keycode == KEY_ESCAPE): # a buried player hammers on whatever there is
		if event.pressed:
			digs()
		return true
	if wants_up and is_key(event, "shoot") or wants_up and is_key(event, "aim"):
		if event.pressed and body.up > 0.7:
			if body.act == Sitter.IDLE:
				does(Sitter.THROWS if is_key(event, "shoot") else Sitter.SHOVELS)
		return true
	if is_key(event, "use"):
		holding = event.pressed
		if event.pressed:
			pulls()
		return true
	if is_key(event, "jump"):
		if event.pressed:
			stands(not wants_up)
		return true
	if event is InputEventMouseButton:
		return wants_up
	if (wants_up or grave.pages.page == PAGE) and sign_post.takes(event):
		return true
	if event.keycode == KEY_ESCAPE and event.pressed and (wants_up or company()): # or the player would climb without the friends
		stands(false)
		return true
	return false

# Whether that is one of the player's keys for that action (keys.gd). The engine's own actions sleep while the player is in the menu.
static func is_key(event: InputEvent, action: String) -> bool:
	return (-event.button_index if event is InputEventMouseButton else event.physical_keycode) in Keys.now[action]

func stands(on: bool) -> void:
	if wants_up == on:
		return
	wants_up = on
	noise("grave_stir", body.global_position, 1.05)
	grave.crumble(12, 0.8)
	if on: # with the eyes on the middle of the circle, or on the only friend
		body.yaw = 0.0
		body.pitch = -0.04
		if people.size() == 1:
			var off := placed(people.keys()[0]).origin
			body.yaw = atan2(-off.x, -off.z) * 0.92

# The cord of the bell: READY, or not any more. A player who lies down stands up first.
func pulls() -> void:
	if body.up <= 0.8: # also a player who is only just standing up: that press was lost, and the friends waited for a bell that the player thought had rung
		stands(true)
		due = Sitter.PULLS
	elif body.act != Sitter.PULLS or body.t > AGAIN:
		does(Sitter.PULLS)

func does(what: int) -> void:
	body.begins(what)
	acts += 1
	if what == Sitter.PULLS:
		arena.hud.did("cord bell")
		is_ready = not is_ready
		held = 0.0

# The hand opens, and the spade swings, some moments after the click. For pretended friends as well.
func works() -> void:
	for id: int in [me] + pretends:
		var b: Sitter = plots[id].body
		var done: bool = b.get_meta("done", false)
		if b.act == Sitter.THROWS and b.t >= Sitter.LETS_GO and not done:
			b.set_meta("done", true)
			pelt.throws(id)
		elif b.act == Sitter.SHOVELS and b.t >= Sitter.BITES and not b.get_meta("bitten", false):
			b.set_meta("bitten", true)
			var before: Vector3 = plots[id].where() * (b.eyes() * Vector3(-0.05, -0.45, -1.1))
			noise("spade_bites", to_global(before), randf_range(0.8, 0.95), -2.0)
			throws_dirt(to_global(Vector3(before.x, DEEP + 0.05, before.z)), 10, 2.6)
		elif b.act == Sitter.SHOVELS and b.t >= Sitter.FLINGS and not done:
			b.set_meta("done", true)
			pelt.flings(id)
		elif b.act not in [Sitter.THROWS, Sitter.SHOVELS]:
			b.set_meta("done", false)
			b.set_meta("bitten", false)

# --- When the game builds another tower ---

static var kept := {} # how the player stood, for the lobby in the next game
var recalled := false # and whether the player stood here before

func keeps() -> void:
	if wakes >= 0: # the climb begins: a player who dies soon lies in the grave, and doesn't stand there at once
		kept = {}
		return
	kept = {when = Time.get_ticks_msec(), up = wants_up, yaw = body.yaw, pitch = body.pitch, hat = body.hat, earth = plots[me].earth, tally = pelt.tally, heads = pelt.heads}

func recalls() -> void:
	if not kept or Time.get_ticks_msec() - kept.when > 20000:
		return
	recalled = true
	wants_up = kept.up
	body.up = float(kept.up)
	body.yaw = kept.yaw
	body.pitch = kept.pitch
	plots[me].earth = kept.earth
	pelt.tally = kept.tally
	pelt.heads = kept.heads
	kept = {}

# --- Buried by friends ---

func covers_eyes() -> void:
	var rng := Arena.seeded(9)
	for k in 90:
		var up := k / 90.0
		var size := rng.randf_range(0.03, 0.06)
		var b := Arena.mesh_box(Vector3(size * 1.3, size, size), Arena.matte(Color(["2c2016", "3a2a1c", "241a12", "4a3322"][k % 4])), Vector3(rng.randf_range(-0.3, 0.3), lerpf(-0.17, 0.17, up) + rng.randf_range(-0.03, 0.03), -0.2 + rng.randf_range(-0.02, 0.02)))
		b.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.5
		b.hide()
		grave.eye.add_child(b)
		cover.append(b)

func _exit_tree() -> void: # what hangs before the player's eyes isn't under this node
	Arena.rid(hints)
	for b: Variant in cover + pelt.mud.map(func(m: Dictionary) -> Node3D: return m.node):
		Arena.rid(b)

func is_buried() -> bool:
	under = plots[me].earth > (FREE if under else FILLED)
	return under

# Earth has come down in that grave: this player's own, or a pretended friend's.
func fills(id: int, much: float) -> void:
	if wakes >= 0:
		return
	if id != me:
		if people[id].get("fresh", 0.0) <= 0:
			people[id].earth = minf(people[id].earth + much, 1)
		return
	if fresh > 0:
		return
	var before := is_buried()
	plots[me].earth = minf(plots[me].earth + much, 1)
	grave.crumble(3, 0.8)
	if is_buried() and not before:
		noise("soil_overhead", body.global_position + Vector3.UP * 2)
		grave.shock = 1.0

# With both hands, back up into the air.
func digs() -> void:
	does(Sitter.DIGS)
	plots[me].earth = maxf(plots[me].earth - 0.09, 0)
	noise("earth_claw", body.global_position + Vector3.UP * 2, randf_range(0.9, 1.2))
	throws_dirt(to_global(Vector3(randfn(0, 0.4), DEEP + 0.5, randfn(0, 0.4))), 10, 3.5)
	if not is_buried(): # the rest of the earth flies out with the player, and nobody can bury the player again at once
		plots[me].earth = 0.0
		fresh = FRESH
		grave.shock = 0.8
		throws_dirt(to_global(Vector3(0, DEEP + 0.3, 0)), 50, 6.5)
		noise("surface_gasp", body.global_position + Vector3.UP * 2)

# --- The climb begins ---

# by_air: the helicopter comes, or else everybody flies up along the tower.
func goes(by_air: bool) -> void:
	if wakes >= 0:
		return
	wakes = 0.0
	flies = by_air
	arena.wants_arrival = by_air # also for a player who clicks before the helicopter comes
	for id: int in plots: # nobody stays buried
		if plots[id].earth > 0.05:
			throws_dirt(plots[id].global_position + Vector3.UP * DEEP, 40, 6.0)
		plots[id].earth = 0.0
	dead.wake()
	noise("grave_choir", global_position + Vector3(0, DEEP, -ROUND))

# A player who looks at another app stays in the grave, and comes up with one click later.
func leaves() -> void:
	if arena.over:
		if leads() and arena.coop:
			arena.coop.start_again()
	elif DisplayServer.get_name() == "headless" or get_window().has_focus():
		arena.playing = true

func wake(delta: float) -> void:
	var before := wakes
	wakes += delta
	for id: int in plots:
		if randf() < delta * 5:
			plots[id].rings(randf_range(0.6, 1.2))
	if before < WAKES and wakes >= WAKES and not flies:
		leaves()
	if before < RISEN and wakes >= RISEN and flies:
		leaves()
	if wakes > 10: # a player who comes back from another app much later finds the friends up there, and no helicopter
		arena.wants_arrival = false
	if wakes < 6 and randf() < delta * 9:
		var a := randf() * TAU
		throws_dirt(to_global(Vector3(sin(a) * randf_range(2, 11), DEEP, cos(a) * randf_range(2, 11) - ROUND)), 9, 4.0)

# --- What everybody sees and hears ---

func noise(what: String, at: Vector3, pitch := 1.0, louder := 0.0) -> void:
	if what not in Sfx.all:
		return
	var out := AudioStreamPlayer3D.new()
	out.stream = Sfx.pick(what)
	out.pitch_scale = pitch if what == "cord_bell" else pitch * randf_range(0.96, 1.04)
	out.volume_db = Sfx.LEVELS.get(what, 0.0) + louder
	out.unit_size = 7
	# A shovel or a handful of dirt can pass within centimetres of the ear.
	out.max_db = out.volume_db + 3.0
	out.finished.connect(out.queue_free)
	add_child(out)
	out.global_position = at
	out.play()

func thumps(at: Vector3, hard: float) -> void:
	noise("stone_seats", at, 0.85, 2.0)
	grave.shock = maxf(grave.shock, hard * smoothstep(16, 3, at.distance_to(grave.eye.global_position)))
	throws_dirt(at, 22, 4.0)

func throws_dirt(at: Vector3, many: int, fast: float) -> void:
	arena.untold(func() -> void: # every machine shows the dirt of the machine's own
		for k in 2:
			var dirt = arena.burst(at, Color(["3a2a1c", "553b26"][k]), many / 2 + 1, [0.09, 0.05][k])
			dirt.direction = Vector3.UP
			dirt.spread = 48
			dirt.slowest = fast * 0.4
			dirt.fastest = fast * 1.3)

# What stands on the wall at the player's feet: the big word, and the line under that word.
func words() -> Array:
	if friends().is_empty():
		return []
	var missing := sleepers().map(name_of)
	if not is_ready:
		return ["RING YOUR BELL", "click when you're ready. SPACE: stand up, %s here" % ("a friend is" if friends().size() == 1 else "your friends are")]
	return ["WAITING FOR %s" % missing[0].trim_prefix("THE ") if missing else "THE DEAD WAKE UP", "%shold F: climb without waiting" % "SPACE: stand up. " if may_hurry() else "SPACE: stand up"]

# Whether friends see this player in the cemetery, also while the dead wake up.
func is_here() -> bool:
	return is_open() or wakes >= 0 and (grave.how != "" or grave.staged)

func is_over() -> bool:
	return pretends.is_empty() and plots.size() == 1

# How far the zombies who lean over the grave have made room.
func crowded_out() -> float:
	return smoothstep(0.0, 0.5, body.up) * (1 - smoothstep(0.4, 1.8, wakes))

# The player's eyes, on the way up and over the edge.
func looks_out() -> void:
	var see := body.eyes()
	var s := smoothstep(0, 1, body.up)
	var shock: float = grave.shock
	see.origin.y += shock * shock * 0.12
	see.basis = see.basis * Basis.from_euler(Vector3(sin(clock * 60), 0, sin(clock * 47)) * 0.03 * shock)
	grave.eye.transform = grave.eye.transform.interpolate_with(see, s) if body.up < 1 else see
	grave.eye.fov = lerpf(grave.eye.fov, SEES, s)
	grave.lamp.position = grave.lamp.position.lerp(Vector3(0.2, DEEP + 2.0, 0.9), s) # behind the player, or the bone in the hand is all the player sees
	grave.lamp.light_energy *= 1 - 0.4 * s

# --- What is written, and the keys ---

# The room on the player's own headstone: who is here, and the code. Only the ends of the code, because the whole code tells everybody who sees the screen where
# the host lives. The whole code is only ever copied (COPY THE CODE AGAIN on the right wall).
func room_says() -> Array:
	if not arena.coop:
		return []
	var net = arena.coop.net
	var code: String = net.invites().trim_prefix("grave-") if net.is_in() and not (net.Host.us and net.Host.us.asks) else ""
	return ["%d OF %d ARE HERE" % [net.here.size(), net.Host.MOST] if net.here.size() > 1 else "WAITING FOR FRIENDS", "CODE %s...%s" % [code.left(3), code.right(3)] if code else "ASKING THE ROUTER"]

func tells_room() -> void:
	if int(clock * 2) == int(clock * 2 - 0.04): # asking for the address at home in every frame would be slow
		return
	var says := " ".join(room_says())
	if says != room:
		room = says
		if grave.how == "menu":
			grave.carve()

# On the walls of the grave (pages.gd), for a player who would rather click: who is ready, the code, the tower, and the start.
func writes_page() -> void:
	var pages = grave.pages
	var leader := func(text: String) -> Callable: return func() -> String: return text if leads() and is_open() else ""
	pages.button(0, func() -> String: return hud.friends() if arena.coop else "THE FRIENDS ARE PRETENDED", func() -> void: if arena.coop: hud.invite.pressed.emit(), "Paste the code into a message to a friend")
	pages.button(1, func() -> String: return hud.joins() if arena.coop else "", Callable())
	pages.button(2, leader.call("ANOTHER TOWER"), func() -> void: sign_post.picks_any(), "A tower that nobody has climbed yet")
	pages.button(3, func() -> String: return "THE LAST TOWER AGAIN" if leads() and is_open() and sign_post.last_tower() > 0 else "", func() -> void: sign_post.picks_last(), "The tower of the last climb")
	pages.button(4, func() -> String: return "TOWER " + sign_post.typed + "_" if sign_post.typed else "TOWER %d" % sign_post.shows_number() if sign_post.shows_number() > 0 else "", Callable(), "Type digits for a certain tower" if leads() else "")
	pages.button(5, func() -> String: return "CLIMB WITHOUT WAITING" if may_hurry() and company() else "", func() -> void: forces(), "Friends who sleep are pulled out of the grave")
	pages.button(6, pages.voice_says, pages.turns_voice, "Talk with friends. More on the page SOUND: mute, how loud, which key, which microphone")
	for id in 4:
		pages.cell(id % 2, id / 2, state_of.bind(id), name_of(id), Callable())
	for i in 4:
		var of: Array = [["SPACE", "stand up, lie down"], ["F", "ring the bell: ready"], ["CLICK", "throw"], ["RIGHT", "shovel earth"]][i]
		var key: Label3D = grave.written(Keys.cap(of[0]), 0.06, grave.WET)
		var what: Label3D = grave.written(of[1], 0.05, grave.CLAY)
		for l: Label3D in [key, what]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pages.line += 1
		grave.put(0, Vector2(0.04, pages.LEFT[i] + 0.05), key)
		grave.put(0, Vector2(0.31, pages.LEFT[i] + 0.05), what)

func state_of(id: int) -> String:
	if id == me:
		return "READY" if is_ready else "YOU"
	if not people.has(id):
		return "-"
	return "NO LINE" if people[id].get("silent", false) else "READY" if people[id].ready else "AWAKE" if people[id].up > 0.5 else "ASLEEP"

# A small cross where the bone will go, and the keys as pictures: the bell, the bone, the spade, and down into the grave.
func paint_keys() -> void:
	if not wants_up or body.up < 0.9 or wakes >= 0 or not is_open() or hud.console.visible or hud.asks():
		return
	var middle := hints.size / 2
	var ink := Color("e9e0c9")
	for part: Rect2 in [Rect2(-9, -1, 6, 2), Rect2(3, -1, 6, 2), Rect2(-1, -9, 2, 6), Rect2(-1, 3, 2, 6)]:
		hints.draw_rect(Rect2(middle + part.position, part.size), Color(ink, 0.8))
	if pelt.marks > 0: # the throw has hit
		hints.draw_set_transform(middle, PI / 4, Vector2.ONE * (1 + pelt.marks * 3))
		for part: Rect2 in [Rect2(-18, -2, 11, 4), Rect2(7, -2, 11, 4), Rect2(-2, -18, 4, 11), Rect2(-2, 7, 4, 11)]:
			hints.draw_rect(part, Color("e0301c"))
		hints.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var before: Control = hud.ink
	hud.ink = hints
	if under: # only one thing matters now: out, stroke by stroke
		hints.draw_set_transform(middle + Vector2(-58, 60 + 10 * absf(sin(clock * 12))), 0, Vector2.ONE)
		hud.key(Vector2.ZERO, "CLICK", 34)
		hints.draw_set_transform(middle + Vector2(0, 30), PI, Vector2.ONE * 1.8)
		paint_down(ink)
		hints.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		hud.ink = before
		return
	hints.draw_rect(Rect2(middle.x - 230, hints.size.y - 72, 470, 46), Color(0.02, 0.015, 0.01, 0.55))
	paint_bells(Vector2(middle.x, hints.size.y - 104))
	var x := middle.x - 210
	var y := hints.size.y - 62
	for of: Array in [["F", paint_bell.bind(sin(clock * 9) * 0.35 * float(not is_ready))], ["CLICK", paint_bone], ["RIGHT", paint_spade], ["SPACE", paint_down]]:
		hints.draw_set_transform(Vector2(x, y), 0, Vector2.ONE)
		var wide: float = hud.key(Vector2.ZERO, of[0], 17)
		hints_at = Vector2(x + wide + 20, y + 12)
		hints.draw_set_transform(hints_at, 0, Vector2.ONE)
		of[1].call(ink)
		x += wide + 58
	hints.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	hud.ink = before

# One bell for each player, in the colour of the player: the bells that ring are gold and swing. Who leads, or has waited for long, sees how to go without the others: hold the key.
func paint_bells(at: Vector2) -> void:
	var all: Array = plots.keys()
	all.sort()
	var waits := is_ready and may_hurry() and not sleepers().is_empty() or held > 0.1
	var x := at.x - all.size() * 25.0 + 25 - 55 * float(waits)
	for id: int in all:
		var rings: bool = is_ready if id == me else people.has(id) and people[id].ready
		var color := Color(Sitter.Mate.LOOKS[id & 3].color)
		hints.draw_set_transform(Vector2(x, at.y), sin(clock * 11 + id) * 0.4 if rings else 0.0, Vector2.ONE * (1.25 if rings else 1.0))
		draw_bell(Color("ffc24a") if rings else Color(color, 0.55))
		hints.draw_set_transform(Vector2(x, at.y), 0, Vector2.ONE)
		hints.draw_rect(Rect2(-12, 19, 24, 4), color)
		x += 50
	if waits:
		hints.draw_set_transform(Vector2(x + 6, at.y - 12), 0, Vector2.ONE)
		var wide: float = hud.key(Vector2.ZERO, "F", 17)
		var share := held / FORCES if held > 0.1 else fmod(clock, FORCES + 0.5) / FORCES * 0.35
		hints.draw_rect(Rect2(wide + 8, 8, 60, 9), Color(0, 0, 0, 0.6))
		hints.draw_rect(Rect2(wide + 8, 8, 60 * clampf(share, 0, 1), 9), Color("c4201a"))
		hints.draw_set_transform(Vector2(x + wide + 90, at.y), PI, Vector2.ONE)
		paint_down(Color("e9e0c9"))

func paint_bell(ink: Color, swings := 0.0) -> void:
	var on := Color("ffc24a") if is_ready else ink
	hints.draw_set_transform(hints_at, swings, Vector2.ONE)
	draw_bell(on)

func draw_bell(on: Color) -> void:
	for k in 4:
		hints.draw_rect(Rect2(-3 - k * 2.2, -11 + k * 5, 6 + k * 4.4, 5), on)
	hints.draw_rect(Rect2(-2, 10, 4, 4), on)

func paint_bone(ink: Color) -> void:
	hints.draw_rect(Rect2(-9, -2, 18, 4), ink)
	for k in 4:
		hints.draw_rect(Rect2(8 if k & 1 else -13, 0 if k & 2 else -5, 5, 5), ink)

func paint_spade(ink: Color) -> void:
	hints.draw_rect(Rect2(-1.5, -13, 3, 17), ink)
	hints.draw_rect(Rect2(-5, -14, 10, 3), ink)
	hints.draw_rect(Rect2(-6, 3, 12, 11), ink)

func paint_down(ink: Color) -> void:
	hints.draw_colored_polygon(PackedVector2Array([Vector2(-9, -3), Vector2(9, -3), Vector2(0, 11)]), ink)
	hints.draw_rect(Rect2(-3, -12, 6, 10), ink)
