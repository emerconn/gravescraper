extends "res://game/job.gd"
# FEED THE CRACK, the objective of THE CRACK (the user, 2026-12-31: an objective on every floor): the halves come together again only when enough enemies lie in the gap. Kicked, thrown, pulled, or
# with a jump that was too short: every enemy counts who goes down there (rift.gd). Without any enemy left the floor cracks all the same, or nobody would ever get up.

const WANTS := 6

var fed := 0
var still := 0.0

func rift() -> Node3D:
	return get_parent().get_node_or_null("rift")

func line() -> String:
	return "FEED THE CRACK  %d OF %d" % [mini(fed, WANTS), WANTS] if rift() and rift().is_open() else "THE FLOOR GROANS"

func share() -> float:
	return clampf(float(fed) / WANTS, 0, 1)

func went_over(e: Node3D) -> void:
	var r := rift()
	if r and r.is_open() and e.position.x > r.x0 - 1.0 and e.position.x < r.x1 + 1.0:
		acts(["falls"])

func does(v: Array) -> void:
	if v == ["falls"]:
		fed += 1

func runs(delta: float) -> void:
	var r := rift()
	if not leads() or not r:
		return
	still = still + delta if r.mood == "whole" and arena.to_spawn <= 3 and not arena.is_cleared() else 0.0
	if still > 5:
		still = -999.0
		r.goes()
	if fed >= WANTS:
		finish()

func about() -> Array:
	return [fed]

func catch_up(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_INT]):
		fed = maxi(fed, clampi(v[0], 0, 99))
