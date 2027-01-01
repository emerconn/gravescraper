extends RefCounted
# Working on a gun by hand at the gunsmith's bench (issue 43). F puts the gun down on the bench, big, with the left side up. On the board hang the
# two special attachments of this weapon (fits.gd), and below the weapon's standard parts (sets.gd). The player looks at a part, F, and the
# player's hand takes the part from the board, brings the part to the gun and screws or knocks the part on. F on a part that is on the gun takes the part
# off again. If another part is in that place, the hand takes off that part first and hangs that part back. An attachment that the player has paid for stays
# the player's for the whole run (`bought` in player.gd) and goes on for nothing. S, Space, C or V: the player takes the gun and is done. shop.gd builds the bench and the board.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Guns := preload("res://game/guns.gd")
const Extras := preload("res://game/extras.gd")
const Rack := preload("res://game/rack.gd")
const COMES := 0.45 # seconds until the gun lies there
const STANDS := 1.2 # metres from the bench's middle
const LIES := Vector3(-0.12, 1.0, 0.27) # about the gun's middle, as the bench sees the gun
const LONG := 0.95 # metres. Small guns lie there bigger than big guns do
const MOST := 1.9
const LEAST := 0.6
const TOP := 0.935 # how high the bench is
const ROOM := [-0.09, 0.5] # from the boards to a hand's width over the front edge
const PROPPED := 0.22 # how far the gun's far side is propped up towards the player
const READS := Vector2(-0.12, 1.09) # where the lowest price hangs, and nothing on the bench may stand before the price
const RAG := "rag" # what the player looks at when the player looks down at the gun
const WIPES := {has = 0.35, stroke = 0.62, wipes = 0.72, left = [1.0, 0.55, 0.22, 0.05, 0.0], over = 0.5} # seconds until the hand has the rag, for one stroke, the share of the stroke on the gun, what each stroke leaves, and the shine at the end
const TAKES := 0.32 # seconds until the hand has the part,
const BRINGS := 0.66 # until the part is at the gun,
const TURNS := 1.24 # and until the part is on
const MEETS := 0.2 # seconds after the hand took the part, when the other hand may take the part over,
const GLANCE := 0.24 # seconds that the eyes have before the hand, when one part goes back and the next part comes
const OVER := 0.36 # and for how long both hands have the part then
const WIDE := 0.27 # metres on the bench: a longer part takes both hands
const MIDDLE := 0.05 # metres from the middle of the gun: the right hand does what lies there
const STROKES := 3 # of the wrist, for a part that is screwed on
const HURRIES := 1.5 # how much faster the old part comes off when another part is to go there
const ONE_BARREL := ["pistol", "smg", "revolver", "rifle", "nail_gun", "freeze"] # guns where a part at the muzzle is screwed on. Everything else is knocked on
const AMBER := "ffb46a"

var shop: Node3D
var me: CharacterBody3D
var arena: Node3D
var over := false
var t := 0.0
var gun: Node3D # on the bench
var id := "" # which gun that is. With another gun in the hands (the console can do that) there is nothing to work on
var props: Node3D # what the gun lies on
var wiping := -1.0 # seconds since the hand went for the rag
var shines: OmniLight3D # runs along the clean gun
static var beds := {} # gun and level: how the gun lies on the bench
var marks := {} # place: a light where a part could go
var job := {} # the part on the way: {part, node, off, t}
var goes := "" # the part that goes on the gun once everything in the part's place is off
var denied := 0.0 # seconds that the tag still says why not
var why := ""
var nudge := 0.0 # the gun gives a little under each knock, and so does the hand that holds the gun

func _init(at: Node3D) -> void:
	shop = at
	arena = shop.arena
	me = arena.player
	if not me.holds.take("bench", self):
		over = true
		return
	id = me.weapon().id
	me.reloading = 0
	Arena.rid_all(me.grabbing)
	Armory.fists(me, Vector3(0.3, -0.7, -0.35))
	props = Node3D.new()
	shop.add_child(props)
	lay_down()
	prop_up()
	arena.hud.learn.call("bench")

# --- Special attachments and standard parts, told apart here and nowhere else ---

static func special(part: String) -> bool:
	return part in Guns.FITS

# Name, price and what the part does.
static func about(part: String) -> Dictionary:
	return Guns.FITS[part] if special(part) else Extras.ALL[part]

static func gun_of(part: String) -> String:
	return about(part).gun

static func goes_on(g: Dictionary, part: String) -> bool:
	return Guns.FITS[part].gun == g.id if special(part) else Extras.fits_on(g, part)

# Everything here that goes on that gun, the special attachments first.
static func all_for(g: Dictionary) -> Array:
	return (Guns.FITS.keys() + Extras.ALL.keys()).filter(func(part: String) -> bool: return goes_on(g, part))

static func worn(g: Dictionary, part: String) -> bool:
	return g.get("fit", "") == part if special(part) else g.get("extras", {}).get(Extras.ALL[part].place, "") == part

func is_on(part: String) -> bool:
	return worn(me.weapon(), part)

# The part is on the gun, or off the gun and back on the wall.
func change(part: String, on: bool) -> void:
	var g: Dictionary = me.weapon()
	var fit: String = g.get("fit", "")
	var parts: Dictionary = g.get("extras", {}).duplicate()
	if special(part):
		fit = part if on else ""
	elif on:
		parts[Extras.ALL[part].place] = part
	else:
		parts.erase(Extras.ALL[part].place)
	me.loadout.rebuild(me.slot, fit, parts)
	if still(): # the bench may be gone with the floor
		lay_down()

# --- The gun on the bench ---

# The gun as the gun is now, with every part.
func lay_down() -> void:
	Arena.rid(gun)
	var g: Dictionary = me.weapon()
	gun = Guns.model(g.id, g.level, false, g.get("fit", ""))
	marks.clear()
	Extras.put_on(gun, g.id, g.get("extras", {}))
	if gun.has_node("gore"): # as in smith.gd: a new spike is clean
		gun.get_node("gore").visible = g.get("bloody", 0.0) > 0
	for part: String in Extras.Sets.of(g.id): # a light where another part could go
		var place: String = Extras.ALL[part].place
		if place in marks or in_place_of(part):
			continue
		var mark := Arena.mesh_box(Vector3.ONE * 0.012, Arena.glow(Color(AMBER), 1.3), Rack.middle_of(part))
		gun.add_child(mark)
		marks[place] = mark
	shop.add_child(gun)
	gun.transform = bed(g.id, g.level).at

# Every block of a gun: [where and how turned, half the size]. all: with every part and attachment there is for the gun.
static func blocks(gun_id: String, all := false) -> Array:
	var found: Array = Armory.MODELS[gun_id].parts.map(func(b: Array) -> Array: return [Transform3D(Basis.from_euler(b[4] if b.size() > 4 and b[4] else Vector3.ZERO), b[2]), b[1] / 2])
	if all:
		for part: String in Guns.FITS.keys().filter(func(p: String) -> bool: return Guns.FITS[p].gun == gun_id) + Extras.Sets.of(gun_id):
			for b: Array in Rack.blocks(part):
				found.append([b[0], b[1] / 2])
	return found

static func corners(of: Array) -> PackedVector3Array:
	var all := PackedVector3Array()
	for b: Array in of:
		for i in 8:
			all.append(b[0] * (b[1] * Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)))
	return all

# How the gun lies there: on the thin side, the far edge propped up a little. Worked out for the gun with every part there is, so the gun never moves when a part goes on or
# comes off, no part goes through the bench, and the player reads every price over the gun (the user, for all three). {at: where the gun is, bare: the gun alone, as the gun sees the gun}
static func bed(gun_id: String, level: int) -> Dictionary:
	var key := [gun_id, level]
	if key not in beds:
		var alone := AABB(corners(blocks(gun_id))[0], Vector3.ZERO)
		for p: Vector3 in corners(blocks(gun_id)):
			alone = alone.expand(p)
		var turn := Basis(Vector3.UP, PI / 2) # the muzzle to the left
		turn = Basis(Vector3.RIGHT, PROPPED if alone.size.y < alone.size.x else PROPPED - PI / 2) * turn # a crossbow and a scythe lie on the belly, and everything else with the left side up
		var all := corners(blocks(gun_id, true))
		var room := AABB(turn * all[0], Vector3.ZERO)
		for p: Vector3 in all:
			room = room.expand(turn * p)
		var big := minf(minf(LONG / alone.size.z, (ROOM[1] - ROOM[0]) / room.size.z), MOST)
		var at := Transform3D()
		while true:
			var middle := turn * alone.get_center() * big
			at = Transform3D(turn.scaled(Vector3.ONE * big), Vector3(LIES.x - middle.x, TOP + 0.004 - room.position.y * big, clampf(LIES.z - middle.z, ROOM[0] - room.position.z * big, ROOM[1] - room.end.z * big)))
			var hides := false
			for p: Vector3 in all:
				if absf(p.x) > 0.25 and alone.size.x < alone.size.y: # the coffin lid on the nail gun is a shield, and stands up wherever the gun lies
					continue
				var here := at * p
				hides = hides or here.y > lerpf(READS.y, Arena.Player.EYES, (here.z - READS.x) / (STANDS - READS.x))
			if not hides or big <= LEAST:
				break
			big -= 0.05
		beds[key] = {at = at, bare = alone}
	return beds[key]

# Two blocks of wood hold the gun up where the gun has room underneath.
func prop_up() -> void:
	var here := bed(id, me.weapon().level)
	var boxes := []
	for share: float in [0.24, 0.74]:
		var z: float = here.bare.position.z + here.bare.size.z * share
		var mid: Vector3 = here.at * Vector3(here.bare.get_center().x, 0, z)
		var low := INF
		for b: Array in blocks(id): # the lowest point of whatever the gun has there
			var own := corners([b])
			var from := INF
			var to := -INF
			for p: Vector3 in own:
				from = minf(from, p.z)
				to = maxf(to, p.z)
			if from <= z and to >= z:
				for p: Vector3 in own:
					var there: Vector3 = here.at * p
					if absf(there.z - mid.z) < 0.07:
						low = minf(low, there.y)
		if low < 9.0 and low - TOP > 0.012:
			boxes.append([Vector3(mid.x, (TOP + low) / 2, mid.z), Vector3(0.05, low - TOP, 0.1), "7a5a34"])
	if boxes:
		shop.show_boxes(boxes, props)

# --- For holds.gd ---

func still() -> bool:
	return is_instance_valid(shop) and shop.is_inside_tree() and me.weapon().id == id

func pace() -> float:
	return 0.0

func let_go() -> void:
	ends()

func says() -> String:
	if t < COMES or job or wiping >= 0:
		return ""
	if denied > 0:
		return why
	var part: String = shop.item
	if part == RAG:
		return "[F] Clean your gun" if is_dirty() else "Your gun is spotless"
	if not part:
		return ""
	var one := about(part)
	if not goes_on(me.weapon(), part):
		return "The %s doesn't go on the %s" % [one.name, me.weapon().stats.name]
	if is_on(part):
		return "[F] Take off: %s" % one.name
	return "[F] Put on: %s%s" % [one.name, "" if part in me.bought else "  $%d" % one.price]

func more() -> Array:
	if t < COMES or job or wiping >= 0 or not shop.item:
		return []
	return ["no blood, no scratch, like new" if shop.item == RAG else about(shop.item).what, "[SPACE] Take your gun and go"]

func hit() -> bool:
	leaves()
	return true

# F
func use() -> void:
	if t < COMES or job or wiping >= 0 or not shop.item:
		return
	if shop.item == RAG:
		if is_dirty():
			wiping = 0.0
			arena.play("peg_free")
		return
	shop.fills() # the old part needs a place on the wall, too
	var part: String = shop.item
	var g: Dictionary = me.weapon()
	var on := is_on(part)
	if not goes_on(g, part):
		refuses("The %s doesn't go on the %s" % [about(part).name, g.stats.name])
		return
	if not on and part not in me.bought:
		if arena.cash < about(part).price:
			refuses("The %s costs $%d" % [about(part).name, about(part).price])
			return
		arena.cash -= about(part).price
		me.bought[part] = true
		arena.play("coins", shop.global_position + Vector3.UP, 0.86, -14)
	goes = part
	next_job(on)

# The next thing for the hand: first take off whatever is where the part goes, one part after the other, and hang the old parts back on the board (the user),
# and then put the part on. off: the part is on the gun already, and comes off.
func next_job(off := false) -> void:
	var old := in_place_of(goes)
	if off:
		begin(goes, true)
		goes = ""
	elif old:
		begin(old[0], true)
	else:
		begin(goes, false)
		goes = ""

# The parts that are on the gun where this part goes. A special attachment can take up two places, and only one special attachment is on a gun at a time.
func in_place_of(part: String) -> Array:
	var g: Dictionary = me.weapon()
	var on: String = g.get("fit", "")
	var parts: Dictionary = g.get("extras", {})
	if special(part):
		return ([on] if on else []) + parts.keys().filter(func(place: String) -> bool: return place in Guns.FITS[part].takes).map(func(place: String) -> String: return parts[place])
	var place: String = Extras.ALL[part].place
	return [parts[place]] if parts.has(place) else [on] if on and place in Guns.FITS[on].takes else []

func begin(part: String, off: bool) -> void:
	var g: Dictionary = me.weapon()
	job = {part = part, off = off, t = 0.0, middle = Vector3.ZERO, node = Rack.loose(part, g.level)}
	job.merge(hands_for(part))
	job.node.top_level = true
	shop.add_child(job.node)
	job.node.hide()
	if off: # the part comes off the gun, so the gun on the bench is one without that part
		change(part, false)

# Which hand does what (the user, 2026-12-31: the right arm reached over the left arm and through the left arm, for every part). The muzzle lies on the player's left and the butt on the right. So the
# left hand works on the left half of the gun and the right hand on the right half, and the other hand holds the gun on that hand's own side: the arms never cross. A long part takes both hands.
# If the part hangs on the other side of the board, the nearer hand takes the part and hands the part over. {hand: 0 right, 1 left, takes: who takes the part from the board, two, over: seconds more}
func hands_for(part: String) -> Dictionary:
	var lies: Transform3D = bed(id, me.weapon().level).at
	var x: float = (lies * Rack.middle_of(part)).x - LIES.x
	var ends := reach_of(part, lies)
	var hand := int(x < -MIDDLE)
	var slot: float = shop.to_local(on_board(part).gun.global_position).x - LIES.x
	var takes := hand if absf(slot) < 0.14 or int(slot < 0) == hand else 1 - hand
	var two: bool = ends[1] - ends[0] > WIDE
	return {hand = hand, takes = takes, two = two, over = OVER if takes != hand and not two else 0.0}

# From where to where a part goes on the bench, from left to right.
static func reach_of(part: String, lies: Transform3D) -> Array:
	var low := INF
	var high := -INF
	for b: Array in Rack.blocks(part):
		for p: Vector3 in corners([[b[0], b[1] / 2]]):
			low = minf(low, (lies * p).x)
			high = maxf(high, (lies * p).x)
	return [low, high]

# How far the job has got, as if there were no handing over. Taking a part off is the same, backwards.
func how_far() -> float:
	var u: float = job.t if not job.off else TURNS + job.over + TAKES - job.t
	return u if u < TAKES + MEETS else maxf(u - job.over, TAKES + MEETS)

# Whether the player's hand has that part, so the part doesn't hang on the board.
func has_in_hand(part: String) -> bool:
	return not job.is_empty() and job.part == part and (job.off or job.node.visible)

func refuses(what: String) -> void:
	why = what
	denied = 1.6
	arena.play("lot", shop.global_position, 1.4)

# --- The rag ---

func is_dirty() -> bool:
	var g: Dictionary = me.weapon()
	return me.grime.blood > 0.02 or g.get("clean", 0.0) < 0.97 or g.get("bloody", 0.0) > 0 and is_instance_valid(gun) and gun.has_node("gore") # the blood goes with the spike

# Along the gun, 0 at the muzzle and 1 at the butt, on the side that is up. As the world sees the place.
func along(share: float) -> Vector3:
	var here := bed(id, me.weapon().level)
	var bare: AABB = here.bare
	var side := Vector3(0, bare.end.y * 0.4, 0) if bare.size.y < bare.size.x else Vector3(bare.position.x * 0.6, 0, 0)
	return shop.global_transform * (here.at * (side + Vector3(0, 0, lerpf(bare.position.z, bare.end.z, share))))

# Four strokes from the muzzle to the butt, and each takes off more. Then a light runs along the gun.
func wipe(delta: float) -> void:
	var before := wiping
	wiping += delta
	var strokes: int = WIPES.left.size() - 1
	var g: Dictionary = me.weapon()
	var u: float = (wiping - WIPES.has) / WIPES.stroke
	var was: float = (before - WIPES.has) / WIPES.stroke
	for k in strokes:
		if was < k and u >= k:
			arena.play("oil_wipe", null, 0.93 + 0.05 * k, -5.0 * k)
			arena.play("steel_wipe", null, 0.89 + 0.06 * k, -4.5 * (3 - k))
		if was < k + WIPES.wipes and u >= k + WIPES.wipes: # that stroke is done
			me.grime.blood *= WIPES.left[k + 1] / WIPES.left[k]
			g.clean = maxf(g.get("clean", 0.0), 1 - WIPES.left[k + 1])
	if u >= 0 and u < strokes:
		var k := int(u)
		var s: float = clampf((u - k) / WIPES.wipes, 0, 1)
		var left: float = WIPES.left[k + 1] / WIPES.left[k]
		me.grime.wiped = Vector3(along(s).distance_to(along(0)) if s < 1 else -1000.0, left, 1 - WIPES.left[k + 1])
	elif u >= strokes and was < strokes:
		me.grime.wiped = Vector3(-1000, 1, 0)
		me.grime.blood = 0.0
		g.clean = 1.0
		g.bloody = 0.0
		if gun.has_node("gore"):
			gun.get_node("gore").hide()
		arena.play("steel_clean", along(0.5))
		shines = OmniLight3D.new()
		shines.add_to_group("bare")
		shines.light_color = Color("fff4e0")
		shines.light_energy = 0.0
		shines.light_specular = 3.0
		shines.omni_range = 0.5
		shop.add_child(shines)
	if shines:
		var s: float = clampf((u - strokes) * WIPES.stroke / WIPES.over, 0, 1)
		shines.global_position = along(s) + Vector3.UP * 0.12
		shines.light_energy = 2.4 * sin(s * PI)
		if s >= 1:
			shines.queue_free()
			shines = null
			wiping = -1.0

# Where the rag is, in the hand or on the bench.
func rag_at() -> Vector3:
	var home: Vector3 = shop.to_global(shop.RAG_LIES)
	var u: float = (wiping - WIPES.has) / WIPES.stroke
	if wiping < 0:
		return home
	if u < 0:
		return home.lerp(along(0) + Vector3.UP * 0.03, smoothstep(0.45, 1, wiping / WIPES.has))
	if u >= WIPES.left.size() - 1:
		return along(1).lerp(home, smoothstep(0, 0.6, (u - WIPES.left.size() + 1) * WIPES.stroke / WIPES.over))
	var s: float = u - int(u)
	if s < WIPES.wipes:
		return along(s / WIPES.wipes) + Vector3.UP * 0.02
	var back: float = (s - WIPES.wipes) / (1 - WIPES.wipes)
	return along(1 - smoothstep(0, 1, back)) + Vector3.UP * (0.02 + 0.09 * sin(back * PI)) if int(u) < WIPES.left.size() - 2 else along(1) + Vector3.UP * 0.02

func leaves() -> void:
	if t >= COMES and not job:
		me.holds.drop("bench")

func ends() -> void:
	if over:
		return
	over = true
	if job: # the hand lets go of the part, and the part is where the part was going
		if not job.off and goes_on(me.weapon(), job.part):
			change(job.part, true)
		Arena.rid(job.node)
		job = {}
	goes = ""
	me.grime.wiped = Vector3(-1000, 1, 0) # what the rag has wiped so far stays clean
	me.holds.end("bench")
	for thing: Variant in [gun, props, shines]:
		Arena.rid(thing)
	if is_instance_valid(shop) and shop.rag:
		shop.rag.position = shop.RAG_LIES
	Arena.rid_all(me.grabbing)
	me.loadout.equip(me.slot)
	arena.play("gun_up")

# --- Every frame ---

func show_at(_base: Vector3, delta: float) -> void:
	if over or not still() or arena.get_tree().paused:
		return
	var before := t
	t += delta
	denied -= delta
	if before < COMES: # to the bench, face the bench, and down to the gun
		if t >= COMES:
			arena.play("gun_down", shop.to_global(LIES), 1.09 if me.weapon().id == "pistol" else 0.94)
		var u := smoothstep(0, COMES, t) - smoothstep(0, COMES, before)
		var share := u / maxf(1 - smoothstep(0, COMES, before), 0.001)
		var to: Vector3 = shop.global_transform * Vector3(LIES.x, 0, STANDS)
		me.position += ((to - me.position) * Vector3(1, 0, 1)) * share
		me.rotation.y = lerp_angle(me.rotation.y, shop.global_rotation.y, share)
		me.camera.rotation.x = lerpf(me.camera.rotation.x, -0.06, share)
	elif not job and ["jump", "back", "dodge"].any(Input.is_action_just_pressed):
		leaves()
		return
	if wiping >= 0:
		wipe(delta)
	if shop.rag:
		shop.rag.global_position = rag_at()
		shop.stain(clampf(1 - WIPES.left[clampi(int((wiping - WIPES.has) / WIPES.stroke), 0, 4)], 0, 1) if wiping >= 0 else 0.0)
	for place: String in marks:
		var wanted: bool = shop.item in Extras.ALL and Extras.ALL[shop.item].place == place
		marks[place].visible = not job or special(job.part) or Extras.ALL[job.part].place != place # no light where the hand is at work
		marks[place].scale = Vector3.ONE * (1.0 + 0.35 * sin(t * 7)) * (1.7 if wanted else 0.8)
	if job:
		works(delta)
	hands_go(delta)

# The part's place on the board. On the gun an attachment is drawn around the gun's own middle, so the place of the whole gun is the attachment's place.
func on_board(part: String) -> Dictionary:
	return shop.racks.filter(func(r: Dictionary) -> bool: return r.id == part)[0]

# From which side the part comes to the gun, and how far: along the barrel, from the side, from below or from above.
func comes_from(part: String) -> Vector3:
	if special(part):
		return Vector3(-0.12, 0.04, 0)
	var at := Rack.middle_of(part)
	if Extras.ALL[part].place in ["muzzle", "front"]:
		return Vector3(0, 0, -0.12)
	if absf(at.x) > 0.03:
		return Vector3(0.1 * signf(at.x), 0, 0)
	return Vector3(0, -0.12 if at.y < 0.03 else 0.12, 0)

func works(delta: float) -> void:
	var before: float = job.t
	job.t += delta * (HURRIES if goes else 1.0)
	var u := how_far()
	var part: String = job.part
	if before < TAKES and job.t >= TAKES:
		arena.play("part_loose" if job.off else "peg_free")
	var rack := on_board(part)
	var board: Transform3D = rack.part.global_transform
	var there := gun.global_transform
	var middle := Rack.middle_of(part)
	var node: Node3D = job.node
	# The player always looks at what the hand is about to do (the user, 2026-12-31): up at the board to take a part or to hang a part back, down at the gun to put a part on or to take a part off.
	# The eyes are a little ahead of the hand, both ways.
	var down := smoothstep(TAKES, lerpf(TAKES, BRINGS, 0.75), u) if not job.off else smoothstep(lerpf(TAKES, BRINGS, 0.5), BRINGS + 0.14, u)
	var to: Vector3 = rack.gun.global_position.lerp(there * middle, down) - me.camera.global_position
	var follows := 1 - exp(-delta * 10)
	me.rotation.y = lerp_angle(me.rotation.y, atan2(-to.x, -to.z), follows)
	me.camera.rotation.x = lerpf(me.camera.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()) + 0.05 * down, follows)
	node.visible = u > TAKES * 0.8
	var way := comes_from(part)
	var close := there * Transform3D(Basis(), way) # just before the place
	if u < BRINGS:
		var s := smoothstep(TAKES, BRINGS, u)
		node.global_transform = board.interpolate_with(close, s)
		node.global_position += Vector3.UP * sin(s * PI) * 0.08
		job.middle = rack.laid.middle.lerp(middle, s) # of what the hand holds
		if job.over: # before the player's chest the other hand takes the part
			var sm := smoothstep(TAKES, BRINGS, TAKES + MEETS)
			var chest: Vector3 = shop.to_global(Vector3(LIES.x, TOP + 0.26, 0.44))
			node.global_position += (chest - node.global_transform * job.middle) * (smoothstep(0, sm, s) if s < sm else 1 - smoothstep(sm, 1, s))
		for i in node.get_child_count(): # what hung close together on the wall goes to where each piece belongs on the gun
			node.get_child(i).position = rack.laid.moves[i] * (1 - s)
	else: # screwed on with a turn of the wrist, or pushed home in two knocks
		var s := clampf((u - BRINGS) / (TURNS - BRINGS), 0, 1)
		var spins := screws(part)
		var far := turned(s) if spins else floorf(s * 2.999) / 2
		job.middle = middle
		var axis := middle if spins else Vector3.ZERO # a barrel turns around the barrel, and not around the whole gun
		node.global_transform = there * Transform3D(Basis.IDENTITY, axis + way * (1 - far)) * Transform3D(Basis(Vector3.BACK, (1 - turned(s)) * TAU * 1.5 if spins else 0.0), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -axis)
		if int(s * 3) != int(clampf((u - delta - BRINGS) / (TURNS - BRINGS), 0, 1) * 3): # each turn and each knock
			me.rattle(0.12)
			nudge = 1.0
		# Two contacts in either direction, including the faster swap.
		var start: float = TAKES if job.off else BRINGS + job.over
		var step := (TURNS - BRINGS) / 3
		for beat in range(1, 3):
			var at: float = start + step * beat
			if before < at and job.t >= at:
				arena.play("thread_turn" if spins else "rail_tap", null, 0.83 + s * 0.32)
	if job.t < TURNS + job.over:
		return
	var on: bool = not job.off
	if job.off:
		arena.play("peg_back", rack.gun.global_position)
	node.queue_free()
	job = {}
	if goes:
		next_job()
		job.t = -GLANCE
	elif on:
		change(part, true)
		arena.play("install", gun.global_transform * middle)
		var sparks = arena.burst(gun.global_transform * middle, Color("ffd890"), 22, 0.012)
		sparks.fastest = 1.6
		sparks.life = 0.4

# A part that is screwed on turns only while the wrist turns. Between two turns the hand lets go and grips again.
static func turned(s: float) -> float:
	var k := clampf(s, 0, 1) * STROKES
	return minf((floorf(k) + smoothstep(0.0, 0.62, k - floorf(k))) / STROKES, 1)

# Where a hand holds the gun while the hand has nothing else to do: the right hand at the butt, the left hand behind the muzzle.
func rests_at(i: int) -> Vector3:
	return along(0.92 if i == 0 else 0.2) + me.camera.global_basis * Vector3(0.025 if i == 0 else -0.025, 0.0, 0.03) + Vector3.DOWN * 0.012 * nudge

func hands_go(delta: float) -> void:
	if me.grabbing.size() < 2:
		return
	nudge = move_toward(nudge, 0, delta * 7)
	var view: Basis = me.camera.global_basis
	var goals := [rests_at(0), rests_at(1)]
	var rolls := [0.0, 0.0] # of the wrist
	if wiping >= 0:
		goals[0] = rag_at() + Vector3.UP * 0.035
	if job and job.t >= 0:
		var u := how_far()
		var has: bool = u > TAKES
		var at: Vector3 = job.node.global_transform * job.middle if has else on_board(job.part).gun.global_position
		if job.two: # one hand at each end
			var lies: Transform3D = gun.global_transform
			var ends := reach_of(job.part, shop.global_transform.affine_inverse() * lies)
			var half: float = clampf((ends[1] - ends[0]) / 2 - 0.035, 0.09, 0.3) * lerpf(0.75, 1.0, smoothstep(TAKES, BRINGS, u))
			for i in 2:
				goals[i] = at + shop.global_basis.x.normalized() * half * (1 - 2 * i) + view * Vector3(0.008 * (1 - 2 * i), -0.014, 0.024)
		else:
			var now: float = job.t if not job.off else TURNS + job.over + TAKES - job.t
			var change_ := clampf((now - TAKES - MEETS) / maxf(job.over, 0.001), 0, 1) if job.over else 1.0
			for i in 2:
				var mine: bool = i == job.hand and (job.over == 0 or change_ > 0.15) or i == job.takes and (job.over == 0 or change_ < 0.8)
				if mine:
					goals[i] = at + view * Vector3(0.022 * (1 - 2 * i), -0.02, 0.028)
		if u > BRINGS:
			var s := clampf((u - BRINGS) / (TURNS - BRINGS), 0, 1)
			var k := s * STROKES - floorf(s * STROKES)
			for i in 2 if s < 1 else 0:
				if not job.two and i != job.hand:
					continue
				var side := 1 - 2 * i
				if screws(job.part): # turn, let go, and grip again
					rolls[i] = lerpf(-0.75, 0.85, smoothstep(0, 0.62, k)) if k < 0.62 else lerpf(0.85, -0.75, smoothstep(0.66, 0.96, k))
					goals[i] += view * Vector3(0.0, -0.012, 0.03) * sin(clampf((k - 0.62) / 0.38, 0, 1) * PI)
				else: # back, and home with the heel of the hand
					goals[i] += (gun.global_basis * comes_from(job.part)).normalized() * 0.055 * sin(clampf((k - 0.15) / 0.85, 0, 1) * PI) + view * Vector3(0.01 * side, 0, 0)
	var eyes: Transform3D = me.camera.global_transform.affine_inverse()
	for i in 2:
		var h: Node3D = me.grabbing[i]
		h.position = h.position.lerp(eyes * goals[i], 1 - exp(-delta * (16 if not job or how_far() < BRINGS else 26)))
		h.rotation = Vector3(0.5, [0.35, -0.35][i], lerp_angle(h.rotation.z, [0.4, -0.4][i] + rolls[i], 1 - exp(-delta * 30)))

static func screws(part: String) -> bool:
	return not special(part) and Extras.ALL[part].place == "muzzle" and Extras.ALL[part].gun in ONE_BARREL
