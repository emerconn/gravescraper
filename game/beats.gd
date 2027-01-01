extends "res://game/job.gd"
# THE HEART, the objective of THE BOWELS: no way up until the heart is dead (the user, 2026-12-31: an objective on every floor). Everything that happens is in bowels.gd, and this script only
# waits for the end of the heart, counts, and shows the way to a player who doesn't find the heart by the beat.

const FINDS := 45.0 # seconds until an arrow shows the way

func alive() -> Node3D:
	return get_parent().get_node_or_null("bowels")

func line() -> String:
	return "KILL THE HEART" if share() <= 0 else "KILL THE HEART  %d%% LEFT" % maxi(roundi((1 - share()) * 100), 1)

func share() -> float:
	var b := alive()
	return 1.0 - float(b.health) / b.most if b else 0.0

func next_place() -> Variant:
	var b := alive()
	return [b.to_global(b.middle), "THE HEART", 5.0] if b and (clock > FINDS or share() > 0) else null

func runs(_delta: float) -> void:
	var b := alive()
	if leads() and (not b or b.dead >= 0):
		finish()

func shown() -> bool: # the last breath has run through the floor
	return since > 5.0
