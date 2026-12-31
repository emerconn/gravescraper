extends Node
# What happens before the first picture: a black cover with the game's name, and behind the cover everything there is, drawn once.

const Arena := preload("res://game/arena.gd")
const Player := preload("res://game/player.gd")
const Enemy := preload("res://game/enemy.gd")
const Hud := preload("res://game/hud.gd")
const Floors := preload("res://game/floors.gd")
const Shop := preload("res://game/shop.gd")
const Guns := preload("res://game/guns.gd")
const Gore := preload("res://game/gore.gd")
const Dressing := preload("res://game/dressing.gd")
const City := preload("res://game/city.gd")
const Flutter := preload("res://game/flutter.gd")
const Bodies := preload("res://game/bodies.gd")
const Orb := preload("res://game/orb.gd")
const Leech := preload("res://game/leech.gd")
const Flock := preload("res://game/flock.gd")
const Gargoyle := preload("res://game/gargoyle.gd")
const Downpour := preload("res://game/downpour.gd")
const Blaze := preload("res://game/blaze.gd")
const Rites := preload("res://game/rites.gd")
const Vents := preload("res://game/vents.gd")
const Shell := preload("res://game/shell.gd")
const Heap := preload("res://game/heap.gd")
const Chain := preload("res://game/chain.gd")
const Carrier := preload("res://game/carrier.gd")
const Collapse := preload("res://game/collapse.gd")
const Holes := preload("res://game/holes.gd")
const Horde := preload("res://game/horde.gd")
const Throng := preload("res://game/throng.gd")
const Studio := preload("res://game/studio.gd")
const Wounds := preload("res://game/wounds.gd")

var arena: Arena

func _init(from: Arena) -> void:
	arena = from

# What the player sees until everything has been drawn once: on the first start of a new version that takes up to half a minute.
static func hides(arena: Arena) -> void:
	if is_instance_valid(Arena.veil) or DisplayServer.get_name() == "headless": # after dying the last picture is there already (start_over)
		return
	var veil := CanvasLayer.new()
	Arena.veil = veil
	veil.layer = 100
	veil.process_mode = PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color(0.02, 0.018, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(black)
	for line: Array in [["GRAVESCRAPER", Hud.Letters.heavy, 96, Color("8c1a12"), -80.0]]:
		var text := Label.new()
		text.text = line[0]
		text.add_theme_font_override("font", line[1])
		text.add_theme_font_size_override("font_size", line[2])
		text.add_theme_color_override("font_color", line[3])
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.set_anchors_preset(Control.PRESET_CENTER)
		text.grow_horizontal = Control.GROW_DIRECTION_BOTH
		text.position.y = line[4]
		black.add_child(text)
	arena.get_tree().root.add_child.call_deferred(veil) # the tree is busy with this game
	arena.get_viewport().disable_3d = true

# The first time a new mesh or shader is drawn takes long. So draw everything once, tiny, behind the loading screen or the veil.
func _ready() -> void:
	if get_viewport().disable_3d: # the cover goes on the screen first, alone, because the next picture may take half a minute
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree(): # the next game has begun already
				return
		get_viewport().disable_3d = false
	var all := Node3D.new()
	all.position.z = -1
	all.scale = Vector3.ONE * 0.005
	get_viewport().get_camera_3d().add_child(all) # yours, or the one in your grave
	all.add_child(Guns.model("pistol")) # all guns are made of the same material (forge.gd), and only the glass isn't
	for kind: String in Enemy.KINDS:
		var e := arena.make_enemy(kind)
		e.process_mode = PROCESS_MODE_DISABLED
		all.add_child(e)
		e.remove_from_group("enemies")
		e.hull.disabled = true
		e.position = Vector3.ZERO
		if e is Rites: # with all the light around the summoner or necromancer
			for part: Node3D in [e.circle, e.beam, e.threads] + e.skulls:
				part.show()
			e.threads.multimesh.visible_instance_count = 1
		if kind == "walker": # with holes in the walker
			for i in e.pieces.size():
				Gore.carve(e.pieces[i], Vector3.ZERO, 0.1)
				Wounds.redraw(e, i)
			e.pieces[1].mesh.material_override = Arena.flesh
	for k in Carrier.Axe.LASTS: # what's left of the blade after each blow
		Carrier.Axe.worn(k)
	Player.Smith.Ice.make()
	City.Kaboom.Burnt.shape(0) # the pictures of all burnt shapes: 5 ms, and not in the middle of a KABOOM
	Gore.deliver(20000) # what other threads have made by now
	for part: String in Bodies.Giants.TITAN: # the giants' parts are big, so getting the parts to the graphics chip takes a moment
		var m := Arena.shown(Bodies.Giants.titan(part if part in ["chest", "head", "jaw", "palm", "finger", "tip", "hips"] else part + "0").mesh, Arena.flesh)
		all.add_child(m)
	for part: Dictionary in Bodies.Giants.choir() + range(2).map(func(k: int) -> Dictionary: return {mesh = Bodies.Giants.lit_head(k), own = true}):
		for many: bool in [false, true]: # the part alone, and a crowd of the same part
			var m: GeometryInstance3D = MultiMeshInstance3D.new() if many else MeshInstance3D.new()
			if many:
				m.multimesh = Arena.many_of(part.mesh, 1)
			else:
				m.mesh = part.mesh
			m.material_override = null if part.has("own") else Arena.flesh
			all.add_child(m)
	var ring := Enemy.Boss.Ring.new() # the floor heaves
	ring.arena = arena
	ring.process_mode = PROCESS_MODE_DISABLED
	all.add_child(ring)
	var marks := Arena.Climber.Antenna.Marks.new() # where lightning is going to strike
	marks.arena = arena
	marks.process_mode = PROCESS_MODE_DISABLED
	all.add_child(marks)
	marks.add(Vector3.ZERO)
	for how: Array in Arena.Climber.Antenna.HEAT: # and what draws the lightning, from cold to full
		all.add_child(Arena.mesh_box(Vector3.ONE, Arena.glow(Color(how[0]), how[1])))
	for n in 4:
		all.add_child(Bodies.prop("antenna%d" % n, Arena.Climber.Antenna.blocks(n, false)))
	Heap.make_thread()
	for seam: Mesh in Heap.stitches.values().slice(0, 2):
		var thread := MeshInstance3D.new()
		thread.mesh = seam
		all.add_child(thread)
	var wears := Bodies.Giants.wear()
	for what: String in wears:
		all.add_child(Bodies.prop(what, wears[what]))
	var leech := Leech.new()
	leech.arena = arena
	leech.process_mode = PROCESS_MODE_DISABLED
	all.add_child(leech)
	leech.remove_from_group("enemies")
	leech.hull.disabled = true
	all.add_child(Leech.Maw.new())
	for id: String in Player.Kit.ALL:
		var thing := Player.Kit.model(id)
		all.add_child(thing)
		for part in thing.get_children(): # also the item's searchlight, or the searchlight's shader is made in the middle of a fight
			part.show()
	all.add_child(Arena.Arrival.Copter.new()) # what a run begins with
	all.add_child(Arena.Arrival.Hemp.sample())
	all.add_child(Player.Kit.Mech.Pane.sample())
	for part: String in Player.Kit.Mech.Look.INSIDE:
		all.add_child(Player.Kit.Mech.Look.part(part))
	var mark := MeshInstance3D.new() # where a kamikaze drone comes down
	mark.mesh = Player.Kit.Dart.made.mark
	all.add_child(mark)
	var knife := Leech.Stab.blade()
	all.add_child(knife)
	for part in knife.get_children():
		part.show()
	for n: String in ["dead", "blind", "cap", "half0-1", "half01"]:
		var m := MeshInstance3D.new()
		m.mesh = Leech.meshes[n]
		all.add_child(m)
	leech.position = Vector3.ZERO
	var wings := Player.Wings.Look.new()
	wings.process_mode = PROCESS_MODE_DISABLED
	all.add_child(wings)
	var doll := Rites.Doll.Look.new()
	doll.process_mode = PROCESS_MODE_DISABLED
	all.add_child(doll)
	for part: String in Bodies.PARTS: # what's under a gargoyle's stone
		for look in Bodies.LOOKS:
			var under := Arena.shown(Bodies.model("gargoyle_raw", look, part).mesh, Arena.flesh)
			all.add_child(under)
	for raw: bool in [false, true]:
		for side: float in [-1.0, 1.0]:
			all.add_child(Gargoyle.wing_half(1, side, raw))
			all.add_child(Gargoyle.wing_half(3, side, raw))
		all.add_child(Gargoyle.trim("horns", raw))
		all.add_child(Gargoyle.trim("tail", raw))
	var crows := Flock.new()
	crows.process_mode = PROCESS_MODE_DISABLED
	all.add_child(crows)
	crows.sample()
	var pool := MeshInstance3D.new()
	pool.mesh = Downpour.pool_mesh(0)
	all.add_child(pool)
	for flesh: bool in [false, true]:
		var orb := Orb.new()
		orb.flesh = flesh
		orb.process_mode = PROCESS_MODE_DISABLED
		all.add_child(orb)
	for kind: String in Vents.JETS:
		var smoke := Vents.jet(kind)
		smoke.process_mode = PROCESS_MODE_ALWAYS
		smoke.local_coords = true # or the particles don't get tiny with all the rest: an orange box stood before the headstone (the user, twice)
		all.add_child(smoke)
		smoke.emitting = true
	for part in [[true, true], [false, false]]: # the jaws of a mouth, and the heart (bowels.gd)
		all.add_child(Arena.shown(Arena.Bowels.Look.jaw(part[0], part[1]), null))
	Arena.Bowels.Look.heart().map(all.add_child)
	all.add_child(arena.worm.Look.sample()) # copies of a wet part of a body
	for m in Collapse.samples():
		all.add_child(m)
	for look: Material in [Vents.heat(), Player.Kit.Pit.abyss(), arena.Collector.look_of_steps(), arena.builder.ground_of(1), Arena.Builder.rock_of(Floors.theme(arena.tower_seed, 1)), arena.moonlit, Guns.Lens.look("acog", true), City.Kaboom.bent("air"), City.Kaboom.bent("daze"), City.Kaboom.bent("wash")]:
		all.add_child(Arena.mesh_box(Vector3.ONE, look, Vector3.LEFT))
	var pane := MultiMeshInstance3D.new() # a window, and a glass roof
	pane.multimesh = Chain.copies(1, Color(0.6, 0.8, 0.9, 0.3))
	pane.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	pane.material_override = Shell.glass_look()
	all.add_child(pane)
	Arena.batch(all, [[Transform3D.IDENTITY, Vector3.ONE, Dressing.new({}, 0).glass("a8d8c0", 0.16)]])
	for look: Material in [arena.stone.holed(), Arena.Paint.hollow()]: # a wall with holes
		all.add_child(Holes.sample(look))
	all.add_child(Blaze.sample())
	all.add_child(Horde.sample())
	all.add_child(Shell.Disco.sample())
	all.add_child(Player.Loadout.Trail.sample())
	all.add_child(Horde.sample(Throng.looking()))
	all.add_child(Horde.sample(Studio.looking()))
	all.add_child(Arena.FreeFall.Adrift.sample())
	all.add_child(Arena.RedRain.sample())
	all.add_child(arena.city.colossus.sample())
	for worn: bool in [false, true]: # what hangs in the wind
		all.add_child(Flutter.sample(worn))
	var rope := MultiMeshInstance3D.new()
	rope.multimesh = Chain.copies(1, Color(Guns.LEVEL_COLORS[2]))
	rope.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	all.add_child(rope)
	all.add_child(Arena.Ropes.sample())
	all.add_child(Arena.Glint.sample())
	var sign := Label3D.new() # flat on a wall
	sign.text = "."
	all.add_child(sign)
	all.add_child(Player.Last.Facade.number_sign("0123456789"))
	for thing: Node3D in Carrier.samples():
		all.add_child(thing)
	for id: String in ["kin", "deep", "soda", "box"]:
		var c := Shop.new()
		c.arena = arena
		c.kind = "coffin" if id not in ["soda", "box"] else id
		c.item = id if id not in ["soda", "box"] else ""
		c.process_mode = PROCESS_MODE_DISABLED
		all.add_child(c)
		c.remove_from_group("shops")
	all.add_child(Shop.Hole.warm())
	all.add_child(arena.album.sample())
	for id: String in Player.Fire.ALL:
		for level in 3:
			Player.Fire.shape(id, level, Color(Guns.make(id, level).stats.glow))
	var fire := Player.Fire.new()
	fire.suits("pistol", 0, Color.WHITE)
	fire.lasts = 9.0
	all.add_child(fire)
	fire.go()
	var flame := MultiMeshInstance3D.new()
	flame.multimesh = fire.multimesh
	flame.material_override = fire.material_override
	var held := [flame, Guns.model("pistol"), arena.player.limbs.arms[0][0].duplicate(), Arena.mesh_box(Vector3.ONE, Arena.matte(Color("d8d0b4"))), Carrier.Axe.model()] # and what the player holds near a wall (near.gd)
	Guns.Extras.draw(held[1], [[Vector3.ONE, Vector3.ZERO, "505860", "", Vector3.ZERO], [Vector3.ONE, Vector3.ZERO, "!ff2010", "", Vector3.ZERO]])
	for scoped: bool in [false, true]:
		held.append(Arena.mesh_box(Vector3.ONE, Guns.Lens.look("acog" if scoped else "dot", true)))
	held.append(Arena.Loose.look("jar")) # glass and copies of a box in the player's hands (lug.gd)
	all.add_child(Player.Near.sample(held))
	all.add_child(Arena.Loose.look("lantern"))
	var jet := Arena.Hose.jet_of() # the hose, and the water
	jet.top_level = false
	jet.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3.ZERO))
	all.add_child(jet)
	var line := Arena.Hose.line_of()
	line.lies(PackedVector3Array([Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(0.1, -0.3, 0)]))
	line.top_level = false
	all.add_child(line)
	var here := arena.player.camera.global_position - arena.player.camera.global_basis.z * 2
	for k in 3: # blocks, soft smoke and dust. The bits fly for longer than the warm-up takes
		var b := arena.burst(here, Color("6a0808"), 1, 0.001)
		b.smoke = k > 0
		b.rough = k > 1
		b.life = 6.0
	arena.gush.throw("jet", here, Vector3.UP * 0.01, 0.0005, 0.1, 6.0)
	arena.brass.out("pistol", here, Vector3.RIGHT, Vector3.ZERO, false)
	arena.splat(arena.player.position + Vector3.FORWARD * 3, Vector3.UP, 0.02)
	var letters := arena.hud.letters()
	arena.hud.add_child(letters)
	Carrier.Rodeo.Mate.new(0).free() # paints the body on the photograph
	var second := Carrier.Rodeo.camera(arena, Vector2i(64, 40))
	second.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	arena.add_child(second)
	if get_viewport().get_camera_3d():
		second.get_child(0).global_transform = get_viewport().get_camera_3d().global_transform
	var lights := arena.level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.visible)
	for near: int in 4: # lamps change how things are drawn: right under one, with fewer, far from any, and where there are none at all
		arena.player.flash_mesh.visible = near == 0
		if arena.hud.grave:
			arena.hud.grave.lamp.visible = near == 0
		if near == 2:
			all.position.z = -300
			for lamp: Light3D in all.find_children("*", "Light3D", true, false): # some of the drawn nodes bring lamps along
				lamp.hide()
		if near == 3: # the city is so big that the city is always near a lamp, until all lamps are out. The lit city stopped the game for half a second
			for l: Variant in lights:
				if is_instance_valid(l):
					l.hide()
		arena.city.rain.due = 0.0 # the rain's picture from above shows everything, too
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree(): # the next game has begun already
				return
	all.position.z = -1
	var torch := SpotLight3D.new() # the flashlight on a gun is the only spotlight there is. The first one stopped the game for up to a second, when the player bought the flashlight
	torch.spot_range = 90
	torch.spot_angle = 80
	torch.light_projector = ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)) # as the flashlight carries the barrel's shadow (torch.gd)
	get_viewport().get_camera_3d().add_child(torch)
	for lamps_on: bool in [false, true]:
		for l: Variant in lights:
			if is_instance_valid(l):
				l.visible = lamps_on
		arena.player.flash_mesh.visible = lamps_on
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree(): # the next game has begun already
				return
	arena.player.flash_mesh.visible = false
	torch.queue_free()
	all.queue_free()
	letters.queue_free()
	second.queue_free()
	if arena.hud.grave:
		arena.hud.grave.lamp.show()
	for i in 300: # the grave's colours come from another thread, and with the empty table everything dark is black and everything bright burns out
		if arena.city.Film.YOURS in arena.city.film.tables:
			break
		await get_tree().process_frame
		if not is_inside_tree(): # the next game has begun already
			return
	arena.loaded = true
	if arena.climbs_again: # the player has clicked CLIMB AGAIN, and lies there still
		arena.climbs_again = false
		arena.playing = true
	for i in 2: # without all that
		await get_tree().process_frame
		if not is_inside_tree(): # the next game has begun already
			return
	Guns.make_ahead()
	if is_instance_valid(Arena.veil):
		var fades := Arena.veil.create_tween()
		fades.tween_property(Arena.veil.get_child(0), "modulate:a", 0.0, 0.6)
		fades.tween_callback(Arena.veil.queue_free)
	queue_free()
