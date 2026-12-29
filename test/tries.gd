# A picture of things to try (game/trials.gd), one after the other, each in a new game: TRY=19,24 OUT=folder node test/film.mjs test/tries.gd
# The console prints what every command said, and which guns the player has. For a new line of the table, because no suite sees where the player looks.
var list := Array(told("try").split(",")).map(func(s: String) -> int: return int(s))
if Trials.now < 0:
	hud.trials.starts(list[0])
	return
hud.console.answered.connect(func(line: String, said: String) -> void: print("FILM %d %s -> %s" % [Trials.now, line, said.left(90).replace("\n", " ")]))
while hud.console.todo:
	await get_tree().process_frame
await get_tree().create_timer(3.5).timeout
print("FILM %d guns %s, pockets %s" % [Trials.now, player.guns.map(func(g: Dictionary) -> String: return g.id), player.kit.have])
await shot("%d %s, floor %d, %d enemies" % [Trials.now, Trials.ALL[Trials.now][2], wave, get_tree().get_node_count_in_group("enemies")])
var n := list.find(Trials.now) + 1
if n < list.size():
	hud.trials.starts(list[n])
	return
