extends "res://game/job.gd"
# GIVE THE DEAD A SHOW, the objective of LIVE ON AIR (the user, 2026-12-31: an objective on every floor): the audience lets nobody go before the audience has seen enough. All of the style counts that
# the player has shown (`pot` in live.gd), and the same trick twice is worth less and less.

const WANTS := 70.0 # style

func live() -> Node:
	return arena.studio.live if arena.studio else null

func line() -> String:
	return "GIVE THE DEAD A SHOW  %d%%" % floori(share() * 100)

func share() -> float:
	var l := live()
	return clampf(l.pot / WANTS, 0, 1) if l else 0.0

func runs(_delta: float) -> void:
	if leads() and share() >= 1:
		finish()

func ends() -> void:
	arena.hud.announce("WHAT A SHOW\nthe audience lets you go")
