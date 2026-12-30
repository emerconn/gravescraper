extends RefCounted
# What the gun in the player's hands has been through: a barrel that glows after a long burst and cools from behind, blood of enemies the player killed right
# in front of the player, on the gun and on the player's gloves, that dries and wears off, rain that stands on the gun in drops, and the city that slides along the gun's
# steel as you turn. All guns and gloves share one material (Armory.paint, and near a wall a twin of that, near.gd), so this only tells that where your muzzle is and how much there is of
# each. The shader (`forged` in paint.gd) does the rest, block by block, and only within an arm's length of your eyes.

const Armory := preload("res://game/armory.gd")
const Near := preload("res://game/near.gd")
const NEAR := 2.6 # metres in which blood gets on you
const COOLS := 0.085 # share of the heat a second. The barrel's smoke is gone long before
const DRIES := 14.0 # seconds until the blood is brown
const WEARS := 0.011 # share of the blood a second,
const WASHES := 0.09 # and in the rain
const SOAKS := 1.4 # seconds until the gun is as wet as the gun gets
const SCRATCHES := {shot = 0.0014, blood = 0.05} # how much less like new a clean gun is after a second of a hot barrel, and after a body bled right there
const NEAR_BY := 1.25 # metres from the eyes in which the gun shows all this,
const ON_BENCH := 1.45 # and on the bench

var me: CharacterBody3D
var hot := 0.0
var of := "" # which gun that was
var blood := 0.0
var old := 0.0 # how dry, 0-1
var rain := 0.0
var wiped := Vector3(-1000, 1, 0) # while the rag is at work (`wipe` in bench.gd): how far the rag has come from the muzzle, how much blood the rag leaves, and how much is like new behind the rag

func _init(player: CharacterBody3D) -> void:
	me = player
	tells(Vector3.DOWN * 1000, Vector3.FORWARD)

# A body bleeds there.
func splashed(at: Vector3, power: float) -> void:
	if me.suit:
		return
	me.limbs.splashed(at, power)
	var eye: Transform3D = me.camera.global_transform
	var off := at - eye.origin
	if off.length() > NEAR or off.dot(-eye.basis.z) < 0:
		return
	blood = minf(blood + power * 0.27 * (1 - off.length() / NEAR), 0.9)
	old = minf(old, maxf(old - power * 0.5, 0))
	wears(power * SCRATCHES.blood)

# A clean gun doesn't stay clean.
func wears(much: float) -> void:
	var g: Dictionary = me.weapon()
	if g.get("clean", 0.0) > 0:
		g.clean = maxf(g.clean - much, 0)

func step(delta: float) -> void:
	var arena: Node3D = me.arena
	if me.weapon().id != of:
		of = me.weapon().id
		hot = 0.0
	hot = maxf(hot - delta * COOLS * (1 + rain), me.fire.warm ** 2)
	wears(delta * hot * SCRATCHES.shot * 10)
	old = minf(old + delta / DRIES, 1)
	var pours: float = arena.city.pours * (1 - arena.dry)
	rain = move_toward(rain, minf(pours * 1.4, 1), delta / SOAKS if pours > rain else delta * 0.12)
	blood = maxf(blood - delta * lerpf(WEARS, WASHES, rain), 0)
	var bench: RefCounted = me.holds.on.get("bench")
	if bench and is_instance_valid(bench.gun) and bench.gun.is_inside_tree():
		tells(bench.along(0), (bench.along(0) - bench.along(1)).normalized(), ON_BENCH)
	else:
		tells(me.flash_mesh.global_position, me.aim_way())
	me.limbs.dries(delta, rain)

func tells(muzzle: Vector3, way: Vector3, near_by := NEAR_BY) -> void:
	var paint := Armory.paint()
	Near.tell(paint, "muzzle", Vector4(muzzle.x, muzzle.y, muzzle.z, hot))
	Near.tell(paint, "barrel", way)
	Near.tell(paint, "been", Vector3(blood, old, rain))
	Near.tell(paint, "clean", float(me.weapon().get("clean", 0.0)) if me.guns else 0.0)
	Near.tell(paint, "wiped", Vector4(wiped.x, wiped.y, wiped.z, near_by))
