extends Node3D
# The crane (crane.gd is the floor that hangs from the crane): a mast that comes up from the street beside the tower, an arm as long as
# a street is wide, red lights, a winch and a hook. The crane stands in the city, so the crane leans the way the city does (lean.gd), and belongs to no floor:
# the crane is up there from the start of the floor before, and stays as long as no floor needs the room, with the chains still on the hook (winch.gd).
# There's only one crane, `arena.mast`, and `of` finds the crane or puts the crane up.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/crane_look.gd")
const Winch := preload("res://game/winch.gd")
const HOOK := 21.0 # how high over the floor the hook hangs
const STANDS := Vector3(30, 0, -28) # from the middle of the tower, or on the other side (x). The arm swings from there, and out over the cemetery
const BLOCK := 3.4 # from the hook's ring to the end of the cable
const SHORT := 1.2 # and the shortest cable
const IDLE := 9.0 # how long the cable is while nothing hangs on the hook
const RISES := 7.0 # seconds until the whole crane is up
const LOW := 105.0 # metres further down, where nobody sees the crane
const ASIDE := 1.5 # how far to the side the arm waits, in radians
const ROOM := [2.6, 7.5] # metres between another floor and the mast, and between another floor and the chains at rest
const LASTS := 3 # floors after the crane's floor on which the crane may still stand there

static var planned := [] # [what for, where the crane stands and how far the arm turns]

var arena: Node3D
var number := 0 # the floor the crane is here for
var high := 0.0 # how high the arm is over the hook: the chains have to come clear of everything on the floor
var turn := 0.0 # how far the arm carries the chains away, in radians
var arm := Node3D.new()
var cable := Node3D.new()
var drum := Node3D.new()
var block := Node3D.new() # an empty hook, as long as nothing hangs on the hook
var red: Array[MeshInstance3D] = []
var before: Node3D # the crane of another floor, which has to be gone first
var up := 0.0 # 0-1, how far the crane has come up
var goes := false
var hook: Variant = null # where the crane's floor wants the hook in this frame, or null
var winch: Winch # what hangs there once the floor has landed
var aside := 1.0 # how far the arm is from the hook's place
var way := 0.0 # where the arm has to look
var turned := INF # and looks
var long := INF # the cable
var reach := Vector2(STANDS.x, STANDS.z).length()

static func of(from: Node3D, floor_number: int) -> Node3D:
	var was: Variant = from.mast
	if is_instance_valid(was) and was.number == floor_number and not was.goes:
		return was
	var m := new()
	if is_instance_valid(was):
		was.goes = true
		m.before = was
	m.arena = from
	m.number = floor_number
	from.mast = m
	from.game.add_child(m)
	return m

# A floor begins: does the next floor hang from a crane, or does the crane of an earlier floor still stand there?
static func looks_ahead(from: Node3D) -> void:
	var n: int = from.wave
	var tower: int = from.tower_seed
	if Floors.plan_of(tower, n + 1) == "crane":
		of(from, n + 1)
	elif Floors.plan_of(tower, n) != "crane":
		var below := still_up(tower, n)
		if below > from.city.topple.fell_at: # the falling skyscraper sent every older crane away
			of(from, below).keeps_chains()
		elif is_instance_valid(from.mast):
			from.mast.goes = true

# The floor under floor n whose crane still stands beside floor n, or 0. No crane stands where the next floor hangs over the player (slab.gd). The same for all friends, also for a friend who comes late.
static func still_up(tower: int, n: int) -> int:
	for k in range(n - 1, maxi(n - 1 - LASTS, 0), -1):
		if Floors.plan_of(tower, k) == "crane":
			return 0 if range(k + 1, n + 1).any(func(m: int) -> bool: return m % Arena.BOSS_EVERY == 0 or Floors.slabbed(tower, m) or in_the_way(tower, k, m + 1)) else k
	return 0

# --- Where there is room ---

# What a floor may cover, whichever of the two floors the player chooses, seen from the middle of the tower.
static func grounds(tower: int, n: int) -> Array[Rect2]:
	var all: Array[Rect2] = []
	for way: Dictionary in [{}] if Floors.one_way(n, tower) else [{}, Floors.other_way(tower, n)]:
		Floors.as_if(n, way, func() -> void: all.append(ground(tower, n)))
	return all

static func ground(tower: int, n: int) -> Rect2:
	var cells := Floors.area(tower, n).grow(-1)
	return Rect2(cells.position * Arena.CELL - Vector2(Arena.COLS, Arena.ROWS) * Arena.CELL / 2, cells.size * Arena.CELL)

static func gap(r: Rect2, at: Vector3) -> float:
	return (Vector2(at.x, at.z) - Vector2(at.x, at.z).clamp(r.position, r.end)).length()

# Where the crane stands for that floor, and how far the arm turns with the chains afterwards. Floors reach out to one side or the other, so the crane stands on the side
# where the mast and the chains are clear of the floors before and after, and if possible of the floor after that.
static func plan(tower: int, n: int) -> Dictionary:
	var key := [tower, n, Floors.plan_of(tower, n - 1), Floors.plan_of(tower, n)]
	if planned and planned[0] == key:
		return planned[1]
	var here: Array[Rect2] = [ground(tower, n)]
	var later := grounds(tower, n + 1)
	var found := {at = STANDS, turn = -ASIDE}
	for wish: Array in [[here + [ground(tower, n - 1)] + later + grounds(tower, n + 2), here + later + grounds(tower, n + 2)], [here + [ground(tower, n - 1)] + later, here + later], [here + later, here + later], [here, here + later]]:
		var least := INF
		for side: float in [1, -1]:
			var at := STANDS * Vector3(side, 1, 1)
			if wish[0].any(func(r: Rect2) -> bool: return gap(r, at) < ROOM[0]):
				continue
			for k in range(16, 44): # from half a radian on
				for a: float in [k * 0.035, k * -0.035]:
					if k * 0.035 < least and wish[1].all(func(r: Rect2) -> bool: return gap(r, at + (-at).rotated(Vector3.UP, a)) > ROOM[1]):
						least = k * 0.035
						found = {at = at, turn = a}
		if least < INF:
			break
	planned = [key, found]
	return found

# Whether the crane of floor k, with the arm turned away, stands where floor n might come down.
static func in_the_way(tower: int, k: int, n: int) -> bool:
	var p := plan(tower, k)
	var out: Vector3 = (-p.at).normalized().rotated(Vector3.UP, p.turn)
	return grounds(tower, n).any(func(r: Rect2) -> bool:
		return gap(r, p.at) < ROOM[0] or gap(r, p.at + out * p.at.length()) < 4.0 or range(-int(Look.BACK), int(Look.JIB), 3).any(func(z: int) -> bool: return gap(r, p.at + out * z) < 1.5))

# --- The crane ---

func _ready() -> void:
	top_level = true
	var ground_y: float = Arena.floor_y(number)
	var p := plan(arena.tower_seed, number)
	turn = p.turn
	high = Winch.longest(arena.tower_seed, number) + Winch.CLEARS + SHORT + BLOCK - HOOK
	var foot: Vector3 = arena.city.middle * Vector3(1, 0, 1) + p.at
	arm.position = foot + Vector3.UP * (ground_y + HOOK + high)
	add_child(arm)
	for at in Look.lamps():
		var one := Arena.mesh_box(Vector3.ONE * 0.7, Arena.glow(Color("ff1c10"), 5.0), at)
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(one)
		red.append(one)
	arm.add_child(cable)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.35, 0.35]:
			cable.add_child(Arena.mesh_box(Vector3(0.09, 1, 0.09), Look.paint(Look.DARK, 0.5), Vector3(x, -0.5, z)))
	drum.position = Vector3(0, -0.95, -reach)
	arm.add_child(drum)
	arm.add_child(block)
	way = atan2(p.at.x, p.at.z) # towards the tower
	transform = Transform3D(Basis(), Vector3.DOWN * LOW)
	turns_to(way - ASIDE * signf(p.at.x))
	hangs_down(IDLE)
	for part: Callable in [func() -> void: Look.draw(self, Look.mast(foot, arena.city.STREET, ground_y + HOOK + high), false), func() -> void: Look.draw(arm, Look.arm(reach)), func() -> void: Look.draw(block, Look.hook()), func() -> void: Look.draw(drum, Look.drum())]:
		part.call()
		await get_tree().process_frame # the crane is still far below

func _process(delta: float) -> void:
	if arena.get_tree().paused and delta > 0:
		return
	for i in red.size():
		red[i].visible = fposmod(Time.get_ticks_msec() / 1000.0 * 0.7 + i * 0.13, 1.0) < 0.55
	if is_instance_valid(before): # the old crane goes first, or one would stand in the other
		return
	var away: bool = winch.is_clear() if winch else aside >= 0.6
	up = move_toward(up, float(not goes or not away), delta / RISES) # the arm turns away first
	if goes and up <= 0:
		if arena.mast == self:
			arena.mast = null
		queue_free()
		return
	var stands: Transform3D = arena.lean.laid * Transform3D(Basis(), Vector3.DOWN * LOW * pow(1 - up, 2.2))
	if stands != transform: # setting the same place again counts as moving, and then every lamp in reach draws all shadows again
		transform = stands
	if winch:
		return
	aside = move_toward(aside, float(hook == null), delta / 4.0)
	if hook != null:
		way = atan2(arm.position.x - hook.x, arm.position.z - hook.z)
		reach = Vector2(hook.x - arm.position.x, hook.z - arm.position.z).length()
	turns_to(way - ASIDE * signf(arm.position.x - arena.city.middle.x) * smoothstep(0, 1, aside))
	hangs_down(maxf(arm.position.y - hook.y - BLOCK, 0.2) if hook != null else move_toward(long, IDLE, delta * 3))
	hook = null # the floor says so in every frame, and may be gone in the next: the player chose the other floor

func turns_to(angle: float) -> void:
	if turned != angle:
		turned = angle
		arm.rotation.y = angle

# Straight down from the arm, as long as this.
func hangs_down(metres: float) -> void:
	if long != metres:
		long = metres
		cable.position.z = -reach
		cable.scale.y = long
		drum.rotation.x = -long / Look.DRUM
		block.position = Vector3(0, -long - BLOCK, -reach)
	if block.visible != (hook == null and winch == null):
		block.visible = not block.visible

# The way the winch's load pulls the cable. to: from the arm to the ring of the hook.
func hangs_along(to: Vector3) -> void:
	long = to.length() - BLOCK
	cable.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, (arm.basis.inverse() * to).normalized())) * Basis.from_scale(Vector3(1, long, 1)), Vector3(0, 0, -reach))
	drum.rotation.x = -long / Look.DRUM

# Where the ring of the hook is while the cable hangs straight down.
func ring() -> Vector3:
	return arm.transform * Vector3(0, -long - BLOCK, -reach)

# The floor has landed, and everything on the hook is the winch's work from now on. floor_of: the crane's floor (crane.gd), or null when nobody saw the floor land.
func takes(floor_of: Node3D) -> void:
	lets_go()
	hook = null
	winch = Winch.new()
	winch.mast = self
	winch.arena = arena
	add_child(winch)
	winch.setup(floor_of)
	block.hide()

func lets_go() -> void:
	if winch:
		winch.queue_free()
		winch = null

# Beside a floor over the crane's floor. A friend who comes late, or a player from the console, hasn't seen the floor land.
func keeps_chains() -> void:
	if not winch:
		up = 1.0
		takes(null)
