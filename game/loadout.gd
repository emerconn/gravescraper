extends RefCounted
# The guns the player carries: taking, filling and swapping guns, putting parts on a gun, the way into the Pack-a-Punch and back, and the gun in the player's hands.

const Player := preload("res://game/player.gd")
const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Trail := preload("res://game/trail.gd")
const SLOTS := 2 # guns at most

var me: Player
var arena: Node3D:
	get: return me.arena

func _init(player: Player) -> void:
	me = player

# The gun of this kind you carry, or an empty dictionary.
func owned(id: String) -> Dictionary:
	for g in me.guns:
		if g.id == id:
			return g
	return {}

func is_full(g: Dictionary) -> bool:
	return g.ammo >= g.stats.mag and g.reserve >= g.stats.reserve

func fill(g: Dictionary) -> void:
	g.ammo = g.stats.mag
	g.reserve = g.stats.reserve

# The gunsmith fits a part to one of the player's guns, in place of the part that was on the gun. The rounds in the gun stay in the gun.
func fit(what: String) -> void:
	for i in me.guns.size():
		var g := me.guns[i]
		if g.id == Guns.FITS[what].gun and not g.has("away"):
			me.guns[i] = Guns.make(g.id, g.level, what, g.get("extras", {}))
			stock(me.guns[i])
			me.guns[i].ammo = mini(g.ammo, me.guns[i].stats.mag)
			me.guns[i].reserve = g.reserve + g.ammo - me.guns[i].ammo
			equip(i)

# A standard attachment goes on the gun in the player's hands (extras.gd).
func add_extra(part: String) -> void:
	var parts: Dictionary = me.weapon().get("extras", {}).duplicate()
	parts[Guns.Extras.ALL[part].place] = part
	var special: String = me.weapon().get("fit", "")
	refit("" if special and Guns.Extras.ALL[part].place in Guns.FITS[special].takes else special, parts)
	equip(me.slot)

# From now on the gun in the player's hands has this special attachment (or none, "") and the standard parts `parts`, by place, and no others.
func refit(special: String, parts: Dictionary) -> void:
	var g := me.weapon()
	me.guns[me.slot] = Guns.make(g.id, g.level, special, parts)
	stock(me.guns[me.slot])
	me.guns[me.slot].ammo = mini(g.ammo, me.guns[me.slot].stats.mag)
	me.guns[me.slot].reserve = g.reserve + g.ammo - me.guns[me.slot].ammo

# Goes in an empty slot, or replaces the gun in your hands.
func take(id: String, level := 0) -> void:
	if me.weapon().has("away") and me.guns.size() == SLOTS: # the gun in the machine is still the player's
		me.slot = 1 - me.slot
	if me.guns.size() < SLOTS:
		me.guns.append(Guns.make(id, level))
		equip(me.guns.size() - 1)
	else:
		me.guns[me.slot] = Guns.make(id, level)
		equip(me.slot)
	stock(me.weapon())
	fill(me.weapon())

# Into the Pack-a-Punch machine the gun goes. Until the player takes the gun back, that hand is empty.
func hand_over() -> void:
	me.weapon().away = true
	if me.guns.size() > 1:
		equip(1 - me.slot)
	else:
		equip(me.slot)

# The gun never went in after all.
func keep_gun() -> void:
	for i in me.guns.size():
		if me.guns[i].erase("away"):
			equip(i)

func take_back() -> void:
	for i in me.guns.size():
		if me.guns[i].has("away"):
			me.guns[i] = Guns.make(me.guns[i].id, me.guns[i].level + 1, me.guns[i].get("fit", ""), me.guns[i].get("extras", {}))
			equip(i)
			stock(me.weapon())
			fill(me.weapon())

func equip(to: int) -> void:
	if to >= me.guns.size() or me.guns[to].has("away") and to != me.slot:
		return
	me.slot = to
	me.reloading = 0
	me.heat = 0
	me.draw = 0
	me.held_for = 0
	me.cooldown = 0.4
	me.drawn = 0
	me.aim = 0
	draw_gun()

func draw_gun() -> void:
	for old in me.gun.get_children():
		if old not in [me.flash_mesh, me.fire]:
			old.queue_free()
	var g := me.weapon()
	for part: String in [g.get("fit", "")] + g.get("extras", {}).values():
		if part:
			me.bought[part] = true
	me.gun.visible = not g.has("away")
	me.heft = sqrt(g.stats.weight / 18) if me.gun.visible else 0.0
	me.wrist.stiff = 200 * pow(0.18, me.heft)
	me.wrist.damp = 0.9 * sqrt(me.wrist.stiff)
	me.arms.stiff = 190 * pow(0.2, me.heft)
	me.arms.damp = sqrt(me.arms.stiff)
	me.hands.clear()
	me.posed.clear()
	me.hand = 0
	for i in 2 if g.stats.has("dual") else 1:
		me.hands.append(Guns.model(g.id, g.level, true, g.get("fit", "")))
		me.hands[i].position.x = -2 * i * Player.GUN_POS.x / 0.65
		me.gun.add_child(me.hands[i])
		if i: # the left one is held in the left hand
			for n: String in ["left", "right"]:
				me.hands[i].get_node(n).scale.x = -1
		if g.stats.has("dual"):
			me.hands[i].get_node("left").hide()
	me.extras.wear()
	Arena.show_in_the_dark(me.gun)
	if g.stats.get("mode") == "swing":
		me.gun.add_child(Trail.of_blade(me.gun, Trail.SCYTHE, me.camera, me.blows.slashes, {paint = g.stats.glow}))
	me.lens = me.hands[0].find_child("lens", true, false)
	me.flash_mesh.position = Vector3(0, 0.02, g.stats.muzzle)
	me.flash.light_color = Color(g.stats.glow).lerp(Color("ffc060"), 0.5)
	me.fire.suits(g.id, g.level, Color(g.stats.glow))

# What your upgrades do to a gun you carry.
func stock(g: Dictionary) -> void:
	if "deep" in me.perks and not g.has("deep"):
		g.deep = true
		g.stats.mag = maxi(int(g.stats.mag * 1.5), g.stats.mag + g.stats.get("volley", 1) if g.stats.mag else 0)
