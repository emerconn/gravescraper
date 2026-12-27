extends RefCounted
# What the gun in the player's hands has been through: a barrel that glows after a long burst and cools from behind, blood of enemies the player killed right
# in front of the player, on the gun and on the player's gloves, that dries and wears off, rain that stands on the gun in drops, and the city that slides along the gun's
# steel as you turn. All guns and gloves share one material (Armory.paint), so this only tells that where your muzzle is and how much there is of
# each. The shader (`forged` in paint.gd) does the rest, block by block, and only within an arm's length of your eyes.

const Armory := preload("res://game/armory.gd")
const NEAR := 2.6 # metres in which blood gets on you
const COOLS := 0.085 # share of the heat a second. The barrel's smoke is gone long before
const DRIES := 14.0 # seconds until the blood is brown
const WEARS := 0.011 # share of the blood a second,
const WASHES := 0.09 # and in the rain
const SOAKS := 1.4 # seconds until the gun is as wet as the gun gets

var me: CharacterBody3D
var hot := 0.0
var of := "" # which gun that was
var blood := 0.0
var old := 0.0 # how dry, 0-1
var rain := 0.0

func _init(player: CharacterBody3D) -> void:
	me = player
	tells(Vector3.DOWN * 1000, Vector3.FORWARD, 1.0)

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

func step(delta: float) -> void:
	var arena: Node3D = me.arena
	if me.weapon().id != of:
		of = me.weapon().id
		hot = 0.0
	hot = maxf(hot - delta * COOLS * (1 + rain), me.fire.warm ** 2)
	old = minf(old + delta / DRIES, 1)
	var pours: float = arena.city.now.rain * (1 - arena.dry)
	rain = move_toward(rain, minf(pours * 1.4, 1), delta / SOAKS if pours > rain else delta * 0.12)
	blood = maxf(blood - delta * lerpf(WEARS, WASHES, rain), 0)
	tells(me.flash_mesh.global_position, me.aim_way(), 1 - arena.cover * 0.85)
	me.limbs.dries(delta, rain)

func tells(muzzle: Vector3, way: Vector3, sky: float) -> void:
	var paint := Armory.paint()
	paint.set_shader_parameter("muzzle", Vector4(muzzle.x, muzzle.y, muzzle.z, hot))
	paint.set_shader_parameter("barrel", way)
	paint.set_shader_parameter("been", Vector4(blood, old, rain, sky))
