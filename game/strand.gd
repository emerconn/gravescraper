extends MultiMeshInstance3D
# Arms that bend: the roots in the gardens (roots.gd) and the stems of the plant in the greenhouse (maw_plant.gd). Every arm is a row of blocks along a curve from the foot over a bend to the tip,
# thick at the foot and thin at the tip, and all arms of one plant are drawn at once. No arm throws a shadow, or all lamps around would draw all shadows anew in every frame.

const Arena := preload("res://game/arena.gd")
const LINKS := 9

var thick := 0.3
var thin := 0.25 # share of the thickness at the tip

func _init(many: int, mat: Material, how_thick := 0.3, tip := 0.25, room := AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))) -> void:
	multimesh = Arena.box_copies(many * LINKS)
	for i in many * LINKS: # no block is exactly as bright as the next one
		multimesh.set_instance_color(i, Color.WHITE * (0.72 + 0.28 * fposmod(i * 0.618, 1.0)))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = room
	thick = how_thick
	thin = tip

# foot, bend, tip: the curve. left: how much of the arm is there, 0 to 1. swells: where a lump runs along the arm, 0 to 1, or less than 0 for no lump.
func pose(arm: int, foot: Vector3, bend: Vector3, tip: Vector3, left := 1.0, swells := -1.0) -> void:
	var was := foot
	for k in LINKS:
		var u := (k + 1.0) / LINKS * left
		var now := foot.lerp(bend, u).lerp(bend.lerp(tip, u), u)
		var way := now - was
		var long := way.length()
		var wide := thick * lerpf(1.0, thin, (k + 0.5) / LINKS) * (1.0 + 0.14 * float(k % 2)) * smoothstep(0.0, 0.12, left)
		if swells >= 0:
			wide *= 1.0 + 1.1 * maxf(1.0 - absf(swells - (k + 0.5) / LINKS) * 5.0, 0.0)
		var turn := Basis(Quaternion(Vector3.UP, way / long)) * Basis(Vector3.UP, k * 0.5 + arm) if long > 0.002 and way.y > -long * 0.999 else Basis()
		multimesh.set_instance_transform(arm * LINKS + k, Transform3D(turn.scaled_local(Vector3(wide, long * 1.3 + wide * 0.25, wide)), (was + now) / 2))
		was = now

static func along(foot: Vector3, bend: Vector3, tip: Vector3, u: float) -> Vector3:
	return foot.lerp(bend, u).lerp(bend.lerp(tip, u), u)
