extends RefCounted
# Leaning out over the edge of the tower. Go on walking into a parapet, a railing or a broken window for a moment, lean (Q or E) while
# facing the edge, or look steeply down beside the edge, and the player's belly is on the stone, the player's free hand has the pipe that runs along the
# outside, and you see straight down your own tower. Only your upper body goes: your feet, and everything that asks where you are,
# stay on the roof. Stepping back is instant.
# For whatever else happens at the edge: `edge` is the one you're leaning over (what `find` gives), `over` how far out you
# are, 0 to 1, and `find` looks for one in front of anybody.

const Arena := preload("res://game/arena.gd")
const PUSH := 0.33 # seconds the player walks into the edge before the player leans out
const GLASS := 0.65 # and into a window, until the player's elbow goes through the glass
const STEEP := 0.75 # look down further than this, in radians, and you lean out without pushing
const STAYS := 0.4 # and as long as the look down is steeper than this the player stays out there
const FAR := 0.62 # metres from your middle to the stone, at most. You can't get nearer than 0.4
const OUT := 0.98 # how far your eyes are beyond the stone: any less and you'd only see the first row of windows
const HIGH := 0.2 # and above the stone
const ASIDE := 0.4 # how far you lean towards where you look
const NOD := 0.42 # radians the player's head goes down unasked, or the player would only see the sky. Times the view movement slider
const UNDER := 0.36 # and how much further you can look than straight down
const WIDER := 6.0 # degrees more that the player sees out there, which makes the street even deeper,
const CLOSER := 26.0 # and fewer once the player stares straight down, or the cars would be too small to be afraid of. Times that slider, both
const TIMES := [0.36, 0.11] # seconds to get out there, and back
const GLANCE := {waits = 0.18, lasts = 1.25, near = 1.7, alone = 2.6} # after an enemy the player pushed: until the enemy is out of the way, how long the player looks unasked, how near the player has to stand, and not with any other enemy this near
const AFTER := 0.5 # seconds you can't lean out after something hit you
const THROWN := {push = 5.5, off = 2.2} # when a zombie comes up in the player's face: m/s, and seconds until the player dares to lean out again
const PIPE := Vector2(0.7, -0.42) # where the pipe is: so far out from the stone, and so far below the top of the stone
const LONG := 9.0 # and how much of the pipe there is

var me: CharacterBody3D
var edge := {}
var over := 0.0
var pushed := 0.0 # seconds
var reach := Vector3.ZERO # from your feet to where your eyes go
var off := 0.0 # seconds until you may again
var pipe: Node3D
var glance := 0.0 # seconds left of looking after the pushed enemy, times the view movement slider if the player doesn't look down anyway

func _init(player: CharacterBody3D) -> void:
	me = player

# The edge within reach of a player who stands there and looks that way, or nothing. at: on the inside of the stone, out: which
# way is outside, lip: the outer edge of the stone's top, how: stone, rail or glass (a window still whole), pane: which window.
func find(from: Vector3, way: Vector3, far := FAR) -> Dictionary:
	var arena: Node3D = me.arena
	var knee := from + Vector3.UP * 0.5
	var hit: Dictionary = arena.ray(knee, knee + way * far, Arena.FENCE) # the fence stands on every edge
	if not hit or absf(hit.normal.y) > 0.1 or -hit.normal.dot(way) < 0.55 or arena.ray(knee, hit.position - way * 0.04, Arena.WORLD): # or there's a crate or the mystery box in between
		return {}
	var out: Vector3 = -hit.normal
	if arena.is_roof(hit.position + out * 1.3): # there's more floor behind the fence, or a walkway under the edge
		return {}
	var stone: Dictionary = arena.ray(hit.position + out * 0.3 + Vector3.UP * 1.0, hit.position + out * 0.3 + Vector3.DOWN * 0.48, Arena.WORLD)
	var how := "stone"
	var high: float = stone.position.y - from.y if stone else 0.0
	if high < 0.6: # a railing, on a kerb or at the end of a walkway
		how = "rail"
		high = 1.12
	var deep: float = Arena.PARAPET_W if stone else 0.12
	var eye := from + Vector3.UP * (high + HIGH + 0.12)
	if arena.ray(eye, eye + out * ((hit.position - from).dot(out) + deep + OUT + 0.15), Arena.WORLD): # the post between two windows, or a wall
		return {}
	var found := {at = hit.position, out = out, lip = Vector3(hit.position.x, from.y + high, hit.position.z) + out * deep, how = how, pane = -1}
	if arena.shell:
		var here: Vector3 = arena.shell.to_local(hit.position)
		for p: Dictionary in arena.shell.panes:
			if not p.broken and p.out.dot(out) > 0.9 and absf((here - p.at).dot(out)) < 0.8 and absf((here - p.at).dot(out.cross(Vector3.UP))) < p.wide / 2 + 0.1:
				found.how = "glass"
				found.pane = p.i
	return found

# The player has just pushed an enemy over the edge with all the player's weight, so the player goes along with the push: up against the stone, eyes over the stone.
func looks_after(who: Node3D) -> void:
	var here: Dictionary = find(me.position, -me.basis.z, GLANCE.near)
	if here and here.how != "glass" and me.arena.hud.movement.value > 0.3 and me.arena.near(me.position, GLANCE.alone).all(func(e: Node3D) -> bool: return e == who or e.upset != null or e.rising > 0):
		glance = GLANCE.waits + GLANCE.lasts

# Whether the player is out over the edge and sees down the wall: leaning there, or hanging from the edge by one hand (edge.gd). And where that is.
func out_there(far := 0.0) -> bool:
	return over > far or me.edge.how in ["over", "hangs", "falls"]

func where() -> Dictionary:
	return edge if over > 0 or not me.edge.how else {at = me.edge.top(me.edge.s) - me.edge.off * me.edge.deep - Vector3.UP * me.edge.high, out = me.edge.off, lip = me.edge.top(me.edge.s), how = "stone", pane = -1}

func able() -> bool:
	return off <= 0 and me.is_on_floor() and me.holds.now().is_empty() and me.fall.armed() and not me.down and not me.arena.over and me.dodging <= 0 and not me.dragged

func step(delta: float) -> void:
	off -= delta
	var before := over
	glance = glance - delta if able() else 0.0
	var peers := glance > 0 and glance < GLANCE.lasts
	if glance > 0 and over == 0:
		var here := find(me.position, -me.basis.z, GLANCE.near)
		if here and (here.at - me.position).dot(here.out) > FAR - 0.08: # the last step to the edge
			me.velocity = here.out * 5
			me.edge.yours()
	var move := Input.get_vector("left", "right", "forward", "back") if not me.arena.over else Vector2.ZERO
	var down: float = -me.camera.rotation.x
	var wants := false
	var leans: bool = absf(Input.get_axis("lean_left", "lean_right")) > 0.5
	if able() and move.y < 0.1 and (move.y < -0.3 or down > STAYS or over > 0 or leans or peers):
		var now := find(me.position, -me.basis.z if over == 0 or not edge else edge.out) # you may turn to look along the wall
		if now and -me.basis.z.dot(now.out) > -0.1:
			edge = now
			var slow: bool = Vector2(me.velocity.x, me.velocity.z).length() < 2.0 # not while you run along the wall
			var pushes: bool = (me.basis * Vector3(move.x, 0, move.y)).dot(edge.out) > 0.5
			pushed = pushed + delta if pushes and (slow or over > 0) else 0.0
			leans = leans and slow and -me.basis.z.dot(edge.out) > 0.7
			if edge.how == "glass":
				if pushed > GLASS:
					through()
			else:
				wants = pushed > PUSH or leans or peers or over > 0 and (pushes or down > STAYS) or down > STEEP and slow
				var side: Vector3 = edge.out.cross(Vector3.UP)
				reach = edge.lip + edge.out * OUT + Vector3.UP * HIGH - me.position
				reach += side * (-me.basis.z.dot(side) * ASIDE - reach.dot(side))
		else:
			pushed = 0.0
	else:
		pushed = 0.0
	over = move_toward(over, float(wants), delta / TIMES[int(not wants)])
	show_pipe()
	if before == 0 and over > 0:
		me.arena.play("look_over")
		me.body.speed.y -= 0.8
	elif before > 0 and over == 0:
		me.body.speed.y -= 0.5
		edge = {}

# The player's elbow goes through the glass. The glass rains down on any zombie that hangs there.
func through() -> void:
	pushed = PUSH
	me.arena.play("glass_elbow")
	me.arena.shell.break_pane(edge.pane, edge.out)
	me.body.speed += Vector3(0, -0.4, -1.4)
	me.arms.speed += Vector3(-0.8, 0.2, -1.6)
	me.shake = maxf(me.shake, 0.4)

# Something hit you, or took hold of you.
func let_go() -> void:
	glance = 0.0
	over = minf(over, 0.25)
	pushed = 0.0
	off = AFTER

# A zombie comes up right in front of the player's face.
func thrown_in() -> void:
	var out: Vector3 = edge.out
	let_go()
	off = THROWN.off
	me.velocity = -out * THROWN.push + Vector3.UP * 1.5
	me.neck.speed += Vector3(4.5, randf_range(-1, 1), randf_range(-2, 2))
	me.body.speed += Vector3(0, 0.6, 1.6)
	me.arms.speed += Vector3(randf_range(-0.6, 0.6), 1.2, 1.8)
	me.shake = maxf(me.shake, 0.9)

# A pipe runs around the outside just below the edge. The player only ever sees the pipe from out there, so the pipe is only there then.
func show_pipe() -> void:
	if over <= 0:
		if pipe:
			pipe.hide()
		return
	if not is_instance_valid(pipe):
		pipe = Node3D.new()
		var iron: Material = Arena.matte(Color("4a3a30"))
		var rust: Material = Arena.matte(Color("5c3826"))
		pipe.add_child(Arena.mesh_box(Vector3(LONG, 0.075, 0.075), iron))
		for k in 7:
			var x := (k - 3) * 1.35
			pipe.add_child(Arena.mesh_box(Vector3(0.07, 0.11, 0.11), rust, Vector3(x, 0, 0)))
			pipe.add_child(Arena.mesh_box(Vector3(0.05, 0.05, PIPE.x), iron, Vector3(x, 0.0, PIPE.x / 2)))
			pipe.add_child(Arena.mesh_box(Vector3(0.16, 0.2, 0.05), rust, Vector3(x, 0.0, PIPE.x - 0.02)))
		me.arena.add_child(pipe)
	pipe.show()
	var along: Vector3 = edge.out.cross(Vector3.UP)
	var at: Vector3 = edge.lip + edge.out * PIPE.x + Vector3.UP * PIPE.y
	at += along * (snappedf(at.dot(along), 1.35) - at.dot(along)) # the pipe doesn't slide along with the player
	pipe.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), at)

# How far that moves your eyes, in the world.
func shift() -> Vector3:
	if over <= 0:
		return Vector3.ZERO
	var e := smoothstep(0, 1, over)
	return (reach - Vector3.UP * me.EYES) * e + Vector3.UP * sin(e * PI) * 0.07 # over the stone, and down behind the stone

# How far the player's head goes down unasked, and how much further the player can look than straight down: at whatever hangs on the wall under the player.
func nod() -> float:
	var down: float = -me.camera.rotation.x
	return smoothstep(0, 1, over) * (NOD * clampf(1 - down / 0.9, 0, 1) * me.arena.hud.movement.value + UNDER * smoothstep(0.6, 1.5, down))

func wider() -> float:
	return smoothstep(0, 1, over) * (WIDER - CLOSER * smoothstep(0.9, 1.4, -me.camera.rotation.x)) * me.arena.hud.movement.value

# Where what you throw goes from out there, aimed that way: past your face, and down along the wall.
func down(way: Vector3) -> Array:
	way = (way - edge.out * minf(way.dot(edge.out) + 0.02, 0)).normalized()
	var from: Vector3 = Vector3(me.position.x, edge.lip.y, me.position.z) + edge.out * ((edge.lip - me.position).dot(edge.out) + 0.6) + me.basis.x * 0.45 + Vector3.UP * 1.1
	return [from, from + way * 8, from + way * 45]

# Your free hand, on that pipe.
func hand() -> Transform3D:
	var side: Vector3 = edge.out.cross(Vector3.UP)
	var left: Vector3 = side * signf(-me.basis.x.dot(side)) if absf(me.basis.x.dot(side)) > 0.2 else Vector3.ZERO
	var at: Vector3 = me.position + reach
	at = Vector3(at.x, edge.lip.y, at.z) + edge.out * (PIPE.x - OUT) + Vector3.UP * (PIPE.y + 0.04) + left * 0.36
	return me.limbs.facing_point(at, Vector3.DOWN, edge.out)

