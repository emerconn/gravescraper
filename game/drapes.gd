extends RefCounted
# The strips of cloth in the doorways of the player's floor (Flutter.VEILS), as real cloth: each strip is a chain of points with weight. A body that goes through takes the strips along, the strips slide
# round the body, swing back past the middle, twist and need some seconds to hang still again. A floor has two such doorways at most, and a doorway where nobody has been for a while costs nothing.
# The shader in flutter.gd draws the blocks along the points, and adds the wind.

const Arena := preload("res://game/arena.gd")
const STRIPS := 8 # in one doorway
const POINTS := 7 # of one strip, STEP metres apart. The same numbers stand in the shader
const STEP := 0.4
const DOORS := 2
const FALLS := 12.0 # how hard the weight pulls, a little more than in the world, or the strips swing in slow motion
const KEEPS := 0.982 # share of the speed that is left after each step,
const DRAGS := 2.2 # and the faster the cloth flies, the more the air slows the cloth down: share for each metre in a step
const SWEEPS := 0.2 # how much of the speed of a body the cloth takes on in each step in which the body touches the cloth
const LINGERS := 7.0 # seconds until the strips hang still
const NEAR := 2.6 # metres from the doorway: nobody further off touches a strip
const MOST := 6 # bodies that one doorway counts with

class Door:
	var cell := Vector2i.ZERO
	var out := Vector3.ZERO # the way through
	var middle := Vector3.ZERO # on the floor
	var nails := PackedVector3Array()
	var at := PackedVector3Array() # strip after strip, from the nail down
	var was := PackedVector3Array() # and where each point was a step ago, for the speed
	var shown := PackedVector3Array() # and for the pictures in between
	var turn := PackedFloat32Array() # how far each strip has twisted, how fast the strip twists, and how far the strip had twisted a step ago
	var spin := PackedFloat32Array()
	var turned := PackedFloat32Array()
	var awake := 0.0 # seconds

var arena: Node3D
var of: Node3D # the shell of the floor the doors belong to
var doors: Array[Door] = []
var were := {} # who: where that body was a step ago
var told := false # the shader has the strips as the strips hang now

func _init(from: Node3D) -> void:
	arena = from

# Where the strips of a doorway are nailed up. middle: in the doorway, as high as the nails.
static func nails(middle: Vector3, out: Vector3, wide: float) -> PackedVector3Array:
	var all := PackedVector3Array()
	for i in STRIPS:
		all.append(middle + Vector3.UP.cross(out) * (i + 0.5 - STRIPS / 2.0) * wide / STRIPS + out * 0.02 * (i % 2))
	return all

func settle(shell: Node3D) -> void:
	of = shell
	doors.clear()
	were.clear()
	told = false
	for cell: Vector2i in shell.veils if shell else {}:
		var d := Door.new()
		d.cell = cell
		d.out = shell.veils[cell].out
		d.middle = arena.cell_center(cell.x, cell.y)
		d.nails = nails(d.middle + Vector3.UP * (shell.DOOR.y - 0.02), d.out, shell.DOOR.x)
		for nail in d.nails:
			for n in POINTS:
				d.at.append(nail + Vector3.DOWN * STEP * (n + 1))
		d.was = d.at.duplicate()
		d.shown = d.at.duplicate()
		d.turn.resize(STRIPS)
		d.spin.resize(STRIPS)
		d.turned.resize(STRIPS)
		doors.append(d)

# Who can touch cloth: [where, on the floor, how wide, from how high up to how high, how far that body went in this step].
func bodies() -> Array:
	var all := []
	var here := {}
	var me: CharacterBody3D = arena.player
	var mates: Array = arena.coop.mates.values() if arena.coop else []
	for who: Variant in arena.mist.wakes.keys() + mates:
		if not is_instance_valid(who) or not who.visible:
			continue
		var at := of.to_local(who.global_position)
		var goes: Vector3 = at - were.get(who, at)
		here[who] = at
		if goes.length_squared() > 1.0: # put somewhere else
			goes = Vector3.ZERO
		if not doors.any(func(d: Door) -> bool: return (d.middle - at).length_squared() < NEAR * NEAR):
			continue
		var size: float = who.size if "size" in who and who.size is float else 1.0
		if who == me:
			all.append([at, 0.33, at.y, at.y + me.head.position.y + 0.15, goes])
			if me.gun.visible: # and whatever the player holds before the chest
				all.append([at - me.basis.z * 0.5, 0.15, at.y + me.head.position.y - 0.55, at.y + me.head.position.y - 0.1, goes])
		elif who.is_in_group("bodies"):
			all.append([at, 0.34 * size, at.y - 0.4, at.y + 0.5, goes])
		else:
			all.append([at, 0.32 * size, at.y, at.y + (0.6 if "crawling" in who and who.crawling else 1.85 * size), goes])
	were = here
	return all

# Sixty times a second.
func step(delta: float) -> void:
	var shell: Node3D = arena.shell if is_instance_valid(arena.shell) else null
	if shell != of or of == null and doors:
		settle(shell)
	if doors.is_empty():
		return
	var all := bodies()
	for d in doors:
		if of.veils[d.cell].torn:
			d.awake = 0.0
			continue
		var near := all.filter(func(b: Array) -> bool: return (d.middle - b[0]).length_squared() < NEAR * NEAR).slice(0, MOST)
		if near:
			d.awake = LINGERS
		elif d.awake > 0:
			d.awake -= delta
		if d.awake > 0:
			swings(d, near, delta)
			arena.sounds.cloth_return(d, of, delta)

func swings(d: Door, near: Array, delta: float) -> void:
	d.shown = d.at.duplicate()
	d.turned = d.turn.duplicate()
	var aside := Vector3.UP.cross(d.out)
	var room: float = of.DOOR.x / 2 - 0.09
	var keeps := KEEPS if d.awake > 1.5 or near else 0.93 # at the end everything calms down for good
	for i in STRIPS:
		var first := i * POINTS
		for n in POINTS:
			var k := first + n
			var here := d.at[k]
			var goes := here - d.was[k]
			d.at[k] = here + goes * keeps / (1 + goes.length() * DRAGS) + Vector3.DOWN * FALLS * delta * delta
			d.was[k] = here
		var touched := 0.0
		for again in 3:
			var above := d.nails[i]
			for n in POINTS: # no piece of a strip gets longer: the point above gives way as well, but never the nail
				var k := first + n
				var off := d.at[k] - above
				var far := maxf(off.length(), 0.001)
				var much := off * (1 - STEP / far)
				if n == 0 or again == 2:
					d.at[k] -= much
				else:
					d.at[k] -= much * 0.5
					d.at[k - 1] += much * 0.5
				above = d.at[k]
			if again == 2:
				break
			for b: Array in near:
				for n in POINTS:
					var k := first + n
					var here := d.at[k]
					if here.y < b[2] or here.y > b[3]:
						continue
					var off := Vector3(here.x - b[0].x, 0, here.z - b[0].z)
					var far := off.length()
					if far < b[1]:
						here += (off / far if far > 0.001 else aside) * (b[1] - far)
						d.at[k] = here
						d.was[k] = here - (here - d.was[k]).lerp(b[4], SWEEPS)
						touched = b[4].length()
		for n in POINTS: # the door frame and the floor are in the way
			var k := first + n
			var off := (d.at[k] - d.middle).dot(aside)
			d.at[k] += aside * (clampf(off, -room, room) - off)
			d.at[k].y = maxf(d.at[k].y, d.middle.y + 0.02)
		d.spin[i] += (touched * (4.0 if i * 5 % 3 else -5.5) - d.turn[i] * 17 * delta) - d.spin[i] * 1.1 * delta
		d.turn[i] = clampf(d.turn[i] + d.spin[i] * delta, -1.4, 1.4)

# A shot goes through the cloth there, and the strip jumps. way: how the shot flies.
func kicks(cell: Vector2i, at: Vector3, way: Vector3) -> void:
	for d in doors:
		if d.cell != cell:
			continue
		d.awake = LINGERS
		arena.sounds.cloth_kick(d, of, at)
		for k in d.at.size():
			var off := (d.at[k] - at).length()
			if off < 0.5:
				d.was[k] -= way.normalized() * 0.13 * (1 - off / 0.5)

# Before each frame, to the shader: how far each point is from where the point hangs in still air, and how far the strip has twisted.
func tell(look: ShaderMaterial, u: float) -> void:
	var moves := doors.any(func(d: Door) -> bool: return d.awake > 0)
	if told and not moves:
		return
	told = not moves
	var all := PackedVector4Array()
	all.resize(DOORS * STRIPS * POINTS)
	for j in mini(doors.size(), DOORS):
		var d := doors[j]
		if d.awake <= 0:
			continue
		for i in STRIPS:
			var twist := lerpf(d.turned[i], d.turn[i], u)
			for n in POINTS:
				var k := i * POINTS + n
				var off := d.shown[k].lerp(d.at[k], u) - d.nails[i] + Vector3.DOWN * -STEP * (n + 1)
				all[j * STRIPS * POINTS + k] = Vector4(off.x, off.y, off.z, twist)
	look.set_shader_parameter("strips", all)
