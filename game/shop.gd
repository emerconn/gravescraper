extends Node3D
# Things you walk up to and pay for: wall guns, perks, the mystery box and Pack-a-Punch.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const REACH := 2.6
const BOX_PRICE := 950
const PAP_PRICES := [5000, 10000]
const WONDER_CHANCE := 0.25
const ROLL_TIME := 2.0
const OFFER_TIME := 10.0

const PERKS := {
	skull = {name = "THICK SKULL", what = "+75 health", price = 2500, color = "ff4a4a"},
	hands = {name = "QUICK HANDS", what = "reload twice as fast", price = 2000, color = "5dff8f"},
	feet = {name = "FAST FEET", what = "20% faster, sprint for longer", price = 1500, color = "ffd84a"},
	wind = {name = "SECOND WIND", what = "get back up once", price = 3000, color = "4ac8ff"},
}
const COLORS := {gun = "e8e0c8", box = "ffb040", pap = "c04dff"}

var arena: Node3D
var kind := "" # gun, perk, box or pap
var item := "" # which gun or perk
var shown: Node3D # the gun on display
var rolling := 0.0
var offer := 0.0 # seconds left to take what the box rolled

func _ready() -> void:
	add_to_group("shops")
	var color := Color(PERKS[item].color if kind == "perk" else COLORS[kind])
	var tall := 1.1 if kind == "box" else 2.4
	arena.box(self, Vector3(0, tall / 2, 0), Vector3(1.8, tall, 0.5), arena.wood if kind in ["box", "gun"] else arena.stone)
	for x: float in [-0.92, 0.92]:
		add_child(Arena.mesh_box(Vector3(0.05, tall, 0.54), Arena.glow(color), Vector3(x, tall / 2, 0)))
	add_child(Arena.mesh_box(Vector3(1.8, 0.05, 0.54), Arena.glow(color), Vector3(0, tall, 0)))
	var sign := Label3D.new()
	sign.text = {gun = Guns.ALL[item].name if kind == "gun" else "", perk = PERKS[item].name if kind == "perk" else "", box = "MYSTERY BOX", pap = "PACK-A-PUNCH"}[kind]
	sign.font_size = 40
	sign.outline_size = 10
	sign.modulate = color
	sign.position = Vector3(0, tall - 0.3, 0.28)
	add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = 5
	lamp.position = Vector3(0, 1.6, 1.2)
	add_child(lamp)
	if kind == "gun":
		show_gun(item)

func show_gun(id: String) -> void:
	if shown:
		shown.queue_free()
	shown = null
	if id == "":
		return
	shown = Guns.model(id, 0, false)
	var size := AABB()
	for m: MeshInstance3D in shown.find_children("*", "MeshInstance3D", true, false):
		var at: AABB = m.get_parent().transform * m.get_aabb()
		size = size.merge(at) if size else at
	var big := minf(1.8, 1.5 / size.size.z) # fits between the lights
	shown.basis = Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * big)
	# In the middle of the wall, not hung by its grip, and just clear of it.
	shown.position = Vector3(0, 1.35 if kind == "gun" else 1.5, 0.28 + size.size.x * big / 2 if kind == "gun" else 0.0) - shown.basis * size.get_center()
	add_child(shown)

func _physics_process(delta: float) -> void:
	if rolling > 0:
		var before := int(rolling * 8)
		rolling -= delta
		if rolling <= 0:
			show_gun(item)
			offer = OFFER_TIME
			arena.play("wonder" if Guns.ALL[item].has("wonder") else "buy")
		elif int(rolling * 8) != before:
			show_gun(Guns.ALL.keys().pick_random())
			arena.play("deny")
	elif offer > 0:
		offer -= delta
		if offer <= 0:
			show_gun("")

func price() -> int:
	match kind:
		"perk": return PERKS[item].price
		"box": return 0 if offer > 0 else BOX_PRICE
		"pap": return PAP_PRICES[mini(arena.player.weapon().level, 1)]
	var owned: Dictionary = arena.player.owned(item)
	if owned:
		return Guns.ALL[item].price * (3 if owned.level else 1) / 2
	return Guns.ALL[item].price

# Why it can't be used right now, or "" if it can.
func blocked() -> String:
	var p = arena.player
	match kind:
		"perk":
			if item in p.perks:
				return "%s: you have it" % PERKS[item].name
		"box":
			if rolling > 0:
				return "..."
		"pap":
			if p.weapon().level >= Guns.MAX_LEVEL:
				return "%s can't be upgraded any more" % p.weapon().stats.name
		"gun":
			var owned: Dictionary = p.owned(item)
			if owned and p.is_full(owned):
				return "%s: ammo full" % owned.stats.name
	return ""

func prompt() -> String:
	var why := blocked()
	if why:
		return why
	var what := ""
	match kind:
		"perk": what = "%s, %s" % [PERKS[item].name, PERKS[item].what]
		"box": what = "Take %s" % Guns.ALL[item].name if offer > 0 else "Mystery box"
		"pap": what = "Pack-a-Punch your %s (%d of %d)" % [arena.player.weapon().stats.name, arena.player.weapon().level + 1, Guns.MAX_LEVEL]
		"gun":
			var owned: Dictionary = arena.player.owned(item)
			what = "%s ammo" % owned.stats.name if owned else Guns.ALL[item].name
	return "[F] " + what + ("  $%d" % price() if price() else "")

func use() -> void:
	var cost := price()
	if blocked() or arena.cash < cost:
		arena.play("deny")
		return
	arena.cash -= cost
	var p = arena.player
	match kind:
		"perk":
			p.add_perk(item)
			arena.play("wonder")
		"box":
			if offer > 0:
				p.take(item)
				offer = 0
				show_gun("")
				arena.play("buy")
			else:
				item = roll()
				rolling = ROLL_TIME
		"pap":
			p.upgrade()
			arena.play("wonder")
			arena.burst(global_position + Vector3.UP * 1.5, Color(p.weapon().stats.glow), 40)
			arena.hud.announce(p.weapon().stats.name)
		"gun":
			var owned: Dictionary = p.owned(item)
			if owned:
				p.fill(owned)
			else:
				p.take(item)
			arena.play("buy")

func roll() -> String:
	var wonder := randf() < WONDER_CHANCE
	var pool := Guns.ALL.keys().filter(func(id: String) -> bool:
		return id != "pistol" and Guns.ALL[id].has("wonder") == wonder and not arena.player.owned(id))
	return pool.pick_random()
