extends SceneTree
# Prints how the letters of the logo are cut (letters.gd), for draw.mjs: {letter: [how wide, [each cut as x, y, x, y...]]}. The second of two same letters is written small, and cut in another way.

func _initialize() -> void:
	var Letters := load("res://game/letters.gd")
	var all := {}
	for c in "GRAVESCP" + "raeS".to_lower():
		var cuts: Array = Letters.cuts(c, 1.0, 0.2, 0.86).map(func(cut: PackedVector2Array) -> Array:
			var out := []
			for p in cut:
				out.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
			return out)
		all[c] = [Letters.SHAPES[c.to_upper()][0] * 0.86 + 0.2 * 0.35 + 0.1, cuts]
	print("LETTERS ", JSON.stringify(all))
	quit()
