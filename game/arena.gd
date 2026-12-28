extends Node3D
# Builds the tower floor by floor, runs the waves, and owns pausing, effects and sound.

const Player := preload("res://game/player.gd")
const Graft := preload("res://game/graft.gd")
const Enemy := preload("res://game/enemy.gd")
const Hud := preload("res://game/hud.gd")
const Sfx := preload("res://game/sfx.gd")
const Floors := preload("res://game/floors.gd")
const Shop := preload("res://game/shop.gd")
const Offer := Shop.Offer
const Perks := preload("res://game/perks.gd")
const Guns := preload("res://game/guns.gd")
const Gore := preload("res://game/gore.gd")
const Dressing := preload("res://game/dressing.gd")
const City := preload("res://game/city.gd")
const Mist := preload("res://game/mist.gd")
const Flutter := preload("res://game/flutter.gd")
const Bleeds := preload("res://game/bleeds.gd")
const RedRain := preload("res://game/redrain.gd")
const Sight := preload("res://game/sight.gd")
const Bodies := preload("res://game/bodies.gd")
const Orb := preload("res://game/orb.gd")
const Brute := preload("res://game/brute.gd")
const Boss := preload("res://game/boss.gd")
const Ram := preload("res://game/ram.gd")
const Climber := preload("res://game/climber.gd")
const Wheel := preload("res://game/wheel.gd")
const Hurler := preload("res://game/hurler.gd")
const Leech := preload("res://game/leech.gd")
const Crow := preload("res://game/crow.gd")
const Flock := preload("res://game/flock.gd")
const Floater := preload("res://game/floater.gd")
const Gargoyle := preload("res://game/gargoyle.gd")
const Downpour := preload("res://game/downpour.gd")
const Bits := preload("res://game/bits.gd")
const Blaze := preload("res://game/blaze.gd")
const Gush := preload("res://game/gush.gd")
const Clots := preload("res://game/clots.gd")
const Brass := preload("res://game/brass.gd")
const Rites := preload("res://game/rites.gd")
const Vents := preload("res://game/vents.gd")
const Shell := preload("res://game/shell.gd")
const Rig := preload("res://game/rig.gd")
const Goals := preload("res://game/goals.gd")
const Shock := preload("res://game/shock.gd")
const Rest := preload("res://game/rest.gd")
const Heap := preload("res://game/heap.gd")
const Chain := preload("res://game/chain.gd")
const Carrier := preload("res://game/carrier.gd")
const Lean := preload("res://game/lean.gd")
const Crane := preload("res://game/crane.gd")
const Mast := preload("res://game/mast.gd")
const Net := preload("res://game/net.gd")
const Coop := preload("res://game/coop.gd")
const Mason := preload("res://game/mason.gd")
const Memory := preload("res://game/memory.gd")
const Haunt := preload("res://game/haunt.gd")
const Debt := preload("res://game/debt.gd")
const Stage := preload("res://game/stage.gd")
const Astray := preload("res://game/astray.gd")
const Paint := preload("res://game/paint.gd")
const Laid := Paint.Laid
const Rush := preload("res://game/rush.gd")
const Collapse := preload("res://game/collapse.gd")
const Toll := preload("res://game/toll.gd")
const Target := preload("res://game/target.gd")
const Pools := preload("res://game/pools.gd")
const Bounce := preload("res://game/bounce.gd")
const Mirror := preload("res://game/mirror.gd")
const Holes := preload("res://game/holes.gd")
const Horde := preload("res://game/horde.gd")
const Album := preload("res://game/album.gd")
const Feud := preload("res://game/feud.gd")

const COLS := 18 # that every floor has, around the stairs. Floors.area has the real size.
const ROWS := 16
# Floors take turns between two stairways, so the stairs the player leaves by are never the stairs the player came up.
# "up" is the z direction the stairs climb in.
const STAIRS := [{cells = Rect2i(2, 5, 2, 6), up = -1}, {cells = Rect2i(14, 5, 2, 6), up = 1}]
const CELL := 2.0
const WALL_H := 4.0
const CRATE_H := 1.2
const PARAPET_H := 1.2
const ALTAR := Vector2(0.5, 5.2) # where the middle coffin stands: metres beside the way to the steps, and in front of the first step. Coffins, shovel, pocket item and sodas stand in front of the stairs in an arc and face the stairs (the user), and the stairs' corner and the stands along the side of the stairs close the yard
const PARAPET_W := 0.6
const KERB_H := 0.35
const FLOOR_H := 6.0
const AWE := 4.0 # seconds you've stood again after a KABOOM before the next floor comes down
const SLAB_H := 0.5
const STEPS := 20
const STEP_H := 0.12
const BUILD_TIME := 1.4 # for the next floor to drop in
const SEAL_TIME := 1.8 # for the stairs to rise and close the hole behind you
const HEAL := 35
const BOSS_EVERY := 5 # floors. Pack-a-Punch is on the one before.
const CROWD := 20 # most zombies at once
const RICH := 5 # the last floor on which you're paid in full (earn)
const BODIES := 12 # most dead bodies lying around
const NOBODY := 4.0 # seconds the floor waits for a counted enemy that isn't there
const BOWS := 45.0 # and at most for a big enemy to be done with dying
const GIBS := 45 # most loose body parts
const GIB_TIME := 10.0
const LEGLESS := 0.08 # zombies that crawl from the start
const RARE := { # from this floor on there is one enemy of the kind, and one more every so many floors
	crow = {floor = 6, every = 4, most = 3}, # a flock of crows, but not on boss floors
	brute = {floor = 6, every = 3, most = 4},
	summoner = {floor = 7, every = 5, most = 2},
	necromancer = {floor = 8, every = 5, most = 2},
	floater = {floor = 9, every = 4, most = 3}, # two at a time, and not on boss floors
	gargoyle = {floor = 11, every = 4, most = 3}, # and no gargoyles on boss floors either
}
const SPLATS := 500 # most blood stains from fighting; the oldest go first
const BLOOD := Color("a00a0a")
const CHAR := Color("2a2220") # what's left of the colours of a body burnt black
const TILE := 8 # cells; decoration is drawn in squares this big
const LAMP_REACH := 13.0
const MOST_LAMPS := 18
const MOONLIGHT := 0.8 # dark enough that you go from lamp to lamp
const LAMPLIGHT := 3.7 # and what the lamps give, out in the open
const STAINS := 10 # that land in one physics step
# Marks are made of blocks like the blocks of the walls. Blood (of whatever colour) is a wet blot, thick and dark in the middle, with
# fingers and drops around the blot. Soot (with a see-through colour) is thick in the middle and crumbles away.
const MARKS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
varying flat float wet;
varying vec3 at;
varying vec2 inside;
varying flat vec3 middle;
varying flat vec3 long;
varying flat vec3 wide;
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inside = VERTEX.xz;
	middle = MODEL_MATRIX[3].xyz;
	long = MODEL_MATRIX[0].xyz;
	wide = MODEL_MATRIX[2].xyz;
	wet = step(0.9, COLOR.a);
}
void fragment() {
	float far = clamp(length(fwidth(at)) / 0.07 - 0.4, 0.0, 1.0); // blocks smaller than a pixel would flicker
	if (wet < 0.5) {
		vec3 block = floor(at / 0.07);
		float out_there = distance((block + 0.5) * 0.07, middle) / (length(long) * 0.5) * (0.8 + 0.5 * rnd(floor(block / 3.0)));
		float grain = rnd(block);
		if (mix(grain, 0.5, far) < smoothstep(0.1, 1.0, out_there)) discard;
		ALBEDO = COLOR.rgb * (0.5 + 1.3 * mix(rnd(block + 7.0), 0.5, far));
		ROUGHNESS = 1.0;
	} else {
		vec3 block = floor(at / 0.03125), off = (block + 0.5) * 0.03125 - middle; // the blocks of the wall under the stain (paint.gd)
		float l = dot(long, long), w = dot(wide, wide);
		vec2 p = vec2(l > 0.02 ? dot(off, long) / l : inside.x, w > 0.02 ? dot(off, wide) / w : inside.y) * 2.0; // what's narrower than a block has none
		float turn = floor(atan(p.y, p.x) * 2.2 + middle.x * 9.0), finger = rnd(vec3(turn, floor(middle.xz * 50.0))), grain = mix(rnd(block), 0.5, far);
		float edge = 0.42 + 0.58 * finger, reach = length(p) + (grain - 0.5) * 0.35;
		if (reach > edge) discard;
		float deep = smoothstep(0.0, 0.7, (edge - reach) * min(sqrt(l), 1.2) * 1.6);
		ALBEDO = COLOR.rgb * mix(1.5, 0.42, deep) * (0.8 + 0.4 * grain);
		vec3 tilt = vec3(rnd(block + 3.0), rnd(block + 5.0), rnd(block + 9.0)) - 0.5; // or a big one mirrors a lamp as one white square
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz * 0.25 * (1.0 - far));
		ROUGHNESS = 1.0;
	}
	IRRADIANCE = from_all_sides((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX) * NORMAL);
	ALBEDO = to_light(ALBEDO);
}
""" + Bits.WET
const SEEN := 1 << 8 # the render layer of everybody who wants to kill you, and of what you hold (sheen in player.gd)
const SOOT := Color(0.075, 0.065, 0.058, 0.5)
const MAX_LINES := 1200.0 # the 3D view is drawn at most this tall, then stretched; the text stays sharp

# Physics layers
const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const BODY := 16 # ragdoll torsos, so torsos bump into each other
const DEAD := 32 # bodies and loose parts: shots tear bodies and parts up and go on
const ROOF := 64 # ceilings (shell.gd). Only what moves or shoots meets ceilings: looking up at the sky doesn't
const GRATE := 128 # walkways (rig.gd): the player stands on walkways, and sees and shoots through walkways
const SOLID := WORLD | GRATE # whatever can be stood on
const FENCE := 8 # invisible: keeps everyone on the tower but lets shots out
const RAILS := 256 # the railings of walkways, as high as the railings look. The fences there are taller, and only stop bodies that walk
const AIR := SOLID | RAILS # what's in the way of everything that flies

static var best := 0
# Making materials and meshes anew for every zombie and shot caused stutters. Don't change a shared material or mesh: duplicate() the material or mesh first.
static var boxes := {}
static var mattes := {}
static var glows := {}
static var shared := {} # what batch() draws with
static var inks := {} # material: which of the shared materials, and in what colour

var tower_seed := 0 # which tower this is; 0 picks one

var game := Node3D.new() # everything that stops when paused
var coop: Coop # the others, if you don't play alone
var haunt: Haunt # a friend with a phone who is the tower, once the player has invited a friend
var quiet := false # what's happening now is a friend's doing: the player has seen the event before, and the event pays the player nothing
var apart := false # what shows now is also worked out by every friend's game, so friends aren't told
var player: Player
var hud: Hud
var grid := AStarGrid2D.new()
var spawns: Array[Vector3] = []
var map := {} # the floor being fought on (floors.gd)
var area := Rect2i(0, 0, COLS, ROWS) # and which cells the floor covers
var level: Node3D # the floor being fought on
var shell: Shell # what makes the floor the inside of a building, or null
var goal: Goals # what this floor wants from you besides killing everybody, or null
var rig: Rig # what makes the floor an oil rig, or null
var carriers := Carrier.new() # which enemies bring an item, and which brought items lie about
var crane: Crane # the crane that the floor hangs from, or null
var mast: Node3D # and the crane's mast, from the floor before to the floor after the crane floor, or null
var lean := Lean.new(self) # how far the floor leans, and which way
var rest: Rest # what becomes of everything you shoot off
var cover := 0.0 # 1 when there's a ceiling over you
var gloom := 0.0 # 1 on a floor the player has come back to, with the floor's lamps out
var dry := 0.0 # and 1 when nothing falls on you, also because the next floor hangs over you
var next: Node3D # the floor above, only once this one is cleared
var leaving: Node3D # the floor the player has just come up from, until the stairs have closed behind the player
var sealing: Tween # and how the stairs rise
var relic: Goals # what this floor once wanted from the player, if the player has come back to this floor
var vigil: Memory.Vigil # the fight on a floor you've come back to in the dark, or null
var toll: Toll # a dead boss's bell, by the stairs
var collapse: Collapse # the way down, once a player has rung the bell
var mason := Mason.new(self) # builds the floors
var memory := Memory.new(self) # what the player left on the floors the player has been to
var steps: Array[MeshInstance3D] = [] # of the stairs up to the next floor, bottom first
var ambience := AudioStreamPlayer.new()
var danger := preload("res://game/danger.gd").new()
var faint := 0.0 # how muffled things sound, 0-1
var air: Environment
var mist := Mist.new() # the air on this floor, which bodies push aside
var flutter := Flutter.new() # the wind, and what hangs in the wind
var bleeds := Bleeds.new() # the blood that runs down the outside of the tower
var sight := Sight.new() # nearly dead, the player sees by the heartbeat
var city := City.new()
var rush := Rush.new() # who comes when and from where
var moon_way := Vector3.UP # towards the moon
var rain := AudioStreamPlayer.new()
var heard := {} # sound: when the sound last started
var breath := 0.0
var pursuer: Enemy
var lights_out := false # the tower swallowed the city, but you can still hear your attackers
var drip_time := 1.2
var far_time := 3.8 # until the next sound from the city
var wave := 0
var score := 0 # only goes up
var cash := 0 # the same points, to spend
var boss: Enemy
var boss_due := false
var shop: Shop # the one you're standing at
var coffins: Array[Shop] = []
var market: Array[Array] = [] # stands that are still to come up by the stairs
var picks := 0 # coffins you may still take
var deals := 0 # how often this floor's were dealt
var to_spawn := 0
var unlit := false # the floor under construction has no lamps
var waking := 0 # of the zombies to spawn, come out one right after another
var worthless := 0 # and so many pay nothing
var made := 0 # all the money you ever got
var alive := 0
var missing := 0.0 # seconds that more enemies have counted than there are
var bows := 0.0 # and that something big has been dying
var rare: Array[String] = [] # still to come on this floor
var timer := 2.0 # until the next spawn or wave
var awe := 0.0 # and until the next floor may come down after a KABOOM
var over := false
var over_time := 0.0
var stone: Paint = Paint.wall("rock", Color("3b4039"))
var loose_stone: Paint = stone.loose() # for what flies or turns
var grounds := {} # what each floor is laid out of
var brick := Paint.wall("brick", Color("4a443f"))
var wood := Paint.wall("planks", Color("4d3521"))
var low_brick := Paint.wall("brick", Color("4a443f"), PARAPET_H)
var dirt := Paint.thing("worn", Color("3a2818"))
var mud := Paint.thing("worn", Color("261a10"))
var planks := Paint.thing("timber", Color("3d2a1a"))
var moss := Paint.thing("worn", Color("33401f"))
var bone := Paint.thing("worn", Color("c9bd9a"))
var wax := Paint.thing("worn", Color("d8cfb4"))
var pale := Paint.wall("rock", Color("6a6d66"))
var slate := Paint.wall("rock", Color("2e3338"))
var steel := Paint.thing("steel", Color("7d8488"), 0.35, 0.6)
var blood := matte(Color("3d0808"))
var pit := matte(Color("0a0705"))
static var coat := painted() # for anything made of painted blocks
static var cloth := sewn() # and for sleeves: nothing chips off sleeves
static var flesh: Paint = Paint.body() # for anybody
static var burnt: Paint = charred()
var amber := glow(Color("ffb040"))
var splats := MultiMeshInstance3D.new() # all splats at once, because each separate splat costs time
var splat_count := 0
var pools := Pools.new(self) # the blood on this floor
var bounce := Bounce.new(self) # the light that bounces there
var mirror := Mirror.new(self) # what puddles mirror
var holes := Holes.new(self) # what is gone from the walls
var blaze := Blaze.new() # and what burns
var horde := Horde.new() # thousands of zombies on the outside of the tower
var album := Album.new() # photographs of the best moments, for the player's grave
var playing := false # not paused
var moonlight: DirectionalLight3D # and lightning. A second sun would mean compiling every shader again, in the middle of a fight
var loaded := false # the first picture is there
static var veil: CanvasLayer # what's over the picture while the next game is built (start_over)
var moonlit: Material # what the moon is made of
var moon := MeshInstance3D.new()
var later: Array[Array] = [] # heavy work that can wait a frame or two: [whose, function, what with]
var stains: Array[Array] = [] # drops still in the air: [from, how far the drops go, power, the step in which the drops land]
var bits := Bits.new() # blood, sparks and the like
var gush := Gush.new() # and blood in one piece
var clots := Clots.new() # and the blocks of blood that land, stick and slide
var gushes := "" # how blood leaves the enemy who is hit just now (gush.gd): whatever hits the enemy says so
var brass := Brass.new() # empty shells
var shock := Shock.new() # current that has hold of everybody
var blade := Vector3.ZERO # and which way the shot or blade went, if the shot or blade cuts
var flock := Flock.new() # every crow
var debt := Debt.new() # the enemies the player threw off, who climb back up
var stage := Stage.new(self) # which part of a fight comes next
var astray := Astray.new(self) # and the last enemies, if the player can't find the last enemies
var need_mouse := true # the test turns this off
static var goes_on := false # the next game starts at once, without the menu

func _ready() -> void:
	hides()
	Sfx.start()
	process_mode = PROCESS_MODE_ALWAYS
	playing = goes_on # after dying and starting again
	goes_on = false
	if Net.us and Net.us.tower: # everybody started again
		tower_seed = Net.us.tower
	if tower_seed == 0:
		tower_seed = pick_seed()
	game.process_mode = PROCESS_MODE_PAUSABLE
	game.child_exiting_tree.connect(uncount)
	get_tree().node_added.connect(stop_at_walls)
	add_child(game)
	add_child(mason)
	build_lighting()
	player = Player.new()
	player.arena = self
	bleeds.arena = self
	city.setup(self, moon_way)
	add_child(city)
	add_child(mirror)
	mist.arena = self
	game.add_child(mist)
	flutter.arena = self
	game.add_child(flutter)
	blaze.arena = self
	game.add_child(blaze)
	horde.arena = self
	game.add_child(horde)
	sight.arena = self
	game.add_child(sight)
	game.add_child(bleeds)
	game.add_child(bits)
	gush.arena = self
	game.add_child(gush)
	clots.arena = self
	game.add_child(clots)
	brass.arena = self
	game.add_child(brass)
	shock.arena = self
	game.add_child(shock)
	flock.arena = self
	game.add_child(flock)
	debt.arena = self
	game.add_child(debt)
	carriers.arena = self
	game.add_child(carriers)
	rush.arena = self
	game.add_child(rush)
	album.arena = self
	game.add_child(album)
	build_splats()
	rest = Rest.new(self)
	rest.smears.material_override = splats.material_override
	game.add_child(rest)
	Sfx.vacuum()
	Sfx.muffle(0.0)
	game.add_child(ambience)
	game.add_child(rain)
	Floors.picked.clear()
	level = build_floor(1)
	use_map(1)
	settle_in(1)
	game.add_child(player)
	hud = Hud.new()
	hud.console.arena = self
	add_child(hud)
	get_window().size_changed.connect(fit_view)
	fit_view()
	Bodies.Giants.make_all() # the biggest first
	Bodies.make_all(Enemy.KINDS.keys() + ["gargoyle_raw"] + Bodies.GUISES)
	warm_up()
	var first := not Net.begun # what the command line says about friends counts once, not after every death
	Net.begun = true
	if first and Net.reads(option("join")):
		Net.join(Net.reads(option("join")))
	if Net.us:
		coop = Coop.new(self, Net.us)
	elif first and "--host" in OS.get_cmdline_user_args():
		hud.console.run("address " + option("address"))
		invite()
	if Haunt.Phone.us: # the phone is still the tower
		Haunt.of(self)
	for line in option("cmd").split(";"):
		if line:
			print(hud.console.run(line))

# Gravescraper -- --seed=123456 on the command line, or any tower.
func pick_seed() -> int:
	var wanted := option("seed")
	return int(wanted) if wanted.is_valid_int() and int(wanted) > 0 else randi_range(1, 999999)

# What the command line says after --: seed, join (a friend's code), address (for --host, console.gd), or cmd for lines of the console.
static func option(key: String) -> String:
	for said in OS.get_cmdline_user_args():
		if said.begins_with("--%s=" % key):
			return said.get_slice("=", 1)
	return ""

func _exit_tree() -> void:
	Gore.finish()
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN) # whatever leaned
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8)
	for gun: Node3D in Guns.built.values(): # the built guns are in no scene, so nothing else would free the guns
		gun.free()
	Guns.built.clear()

func fit_view() -> void:
	get_window().scaling_3d_scale = minf(1, MAX_LINES / get_window().size.y)

# What the player sees until everything has been drawn once: on the first start of a new version that takes up to half a minute.
func hides() -> void:
	if is_instance_valid(veil) or DisplayServer.get_name() == "headless": # after dying the last picture is there already (start_over)
		return
	veil = CanvasLayer.new()
	veil.layer = 100
	veil.process_mode = PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color(0.02, 0.018, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(black)
	for line: Array in [["GRAVESCRAPER", Hud.Letters.heavy, 96, Color("8c1a12"), -80.0], ["DIGGING", Hud.Letters.plain, 28, Color("8a8272"), 40.0]]:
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
	get_tree().root.add_child.call_deferred(veil) # the tree is busy with this game
	get_viewport().disable_3d = true

# The first time a new mesh or shader is drawn takes long. So draw everything once, tiny, behind the loading screen or the veil.
func warm_up() -> void:
	if get_viewport().disable_3d: # the cover goes on the screen first, alone, because the next picture may take half a minute
		for i in 2:
			await get_tree().process_frame
		get_viewport().disable_3d = false
	var all := Node3D.new()
	all.position.z = -1
	all.scale = Vector3.ONE * 0.005
	get_viewport().get_camera_3d().add_child(all) # yours, or the one in your grave
	all.add_child(Guns.model("pistol")) # all guns are made of the same material (forge.gd), and only the glass isn't
	for kind: String in Enemy.KINDS:
		var e := make_enemy(kind)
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
				e.redraw(i)
			e.pieces[1].mesh.material_override = flesh
	for k in Carrier.Axe.LASTS: # what's left of the blade after each blow
		Carrier.Axe.worn(k)
	Player.Smith.Ice.make()
	Gore.deliver(20000) # what other threads have made by now
	for part: String in Bodies.Giants.TITAN: # the giants' parts are big, so getting the parts to the graphics chip takes a moment
		var m := MeshInstance3D.new()
		m.mesh = Bodies.Giants.titan(part if part in ["chest", "head", "jaw", "palm", "finger", "tip", "hips"] else part + "0").mesh
		m.material_override = flesh
		all.add_child(m)
	for part: Dictionary in Bodies.Giants.choir() + range(2).map(func(k: int) -> Dictionary: return {mesh = Bodies.Giants.lit_head(k), own = true}):
		for many: bool in [false, true]: # the part alone, and a crowd of the same part
			var m: GeometryInstance3D = MultiMeshInstance3D.new() if many else MeshInstance3D.new()
			if many:
				m.multimesh = MultiMesh.new()
				m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
				m.multimesh.mesh = part.mesh
				m.multimesh.instance_count = 1
			else:
				m.mesh = part.mesh
			m.material_override = null if part.has("own") else flesh
			all.add_child(m)
	var ring := Enemy.Boss.Ring.new() # the floor heaves
	ring.arena = self
	ring.process_mode = PROCESS_MODE_DISABLED
	all.add_child(ring)
	Heap.make_thread()
	for seam: Mesh in Heap.stitches.values().slice(0, 2):
		var thread := MeshInstance3D.new()
		thread.mesh = seam
		all.add_child(thread)
	var wears := Bodies.Giants.wear()
	for what: String in wears:
		all.add_child(Bodies.prop(what, wears[what]))
	var leech := Leech.new()
	leech.arena = self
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
	for part: String in Bodies.PARTS: # what's under a gargoyle's stone
		for look in Bodies.LOOKS:
			var under := MeshInstance3D.new()
			under.mesh = Bodies.model("gargoyle_raw", look, part).mesh
			under.material_override = flesh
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
	for smoke: CPUParticles3D in [Vents.puff(), Vents.flames()]:
		smoke.process_mode = PROCESS_MODE_ALWAYS
		smoke.local_coords = true # or the particles don't get tiny with all the rest: an orange box stood before the headstone (the user, twice)
		all.add_child(smoke)
		smoke.emitting = true
	for m in Collapse.samples():
		all.add_child(m)
	for look: Material in [Vents.heat(), Player.Kit.Pit.abyss(), ground_of(1), rock_of(Floors.theme(tower_seed, 1)), moonlit, Guns.Lens.look("acog", true), City.Kaboom.bent("air"), City.Kaboom.bent("daze"), City.Kaboom.bent("wash")]:
		all.add_child(mesh_box(Vector3.ONE, look, Vector3.LEFT))
	var pane := MultiMeshInstance3D.new() # a window, and a glass roof
	pane.multimesh = Chain.copies(1, Color(0.6, 0.8, 0.9, 0.3))
	pane.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	pane.material_override = Shell.glass_look()
	all.add_child(pane)
	batch(all, [[Transform3D.IDENTITY, Vector3.ONE, Dressing.new({}, 0).glass("a8d8c0", 0.16)]])
	all.add_child(Holes.sample(rock_of(Floors.THEMES[0]))) # a wall with holes
	all.add_child(Blaze.sample())
	all.add_child(Horde.sample())
	for worn: bool in [false, true]: # what hangs in the wind
		all.add_child(Flutter.sample(worn))
	var rope := MultiMeshInstance3D.new()
	rope.multimesh = Chain.copies(1, Color(Guns.LEVEL_COLORS[2]))
	rope.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	all.add_child(rope)
	var sign := Label3D.new() # flat on a wall
	sign.text = "."
	all.add_child(sign)
	all.add_child(Player.Last.Facade.number_sign("0123456789"))
	for thing: Node3D in Carrier.samples():
		all.add_child(thing)
	for id: String in ["kin", "deep", "soda", "box"]:
		var c := Shop.new()
		c.arena = self
		c.kind = "coffin" if id not in ["soda", "box"] else id
		c.item = id if id not in ["soda", "box"] else ""
		c.process_mode = PROCESS_MODE_DISABLED
		all.add_child(c)
		c.remove_from_group("shops")
	all.add_child(Shop.Hole.warm())
	all.add_child(album.sample())
	for id: String in Player.Fire.ALL:
		for level in 3:
			Player.Fire.shape(id, level, Color(Guns.make(id, level).stats.glow))
	var fire := Player.Fire.new()
	fire.suits("pistol", 0, Color.WHITE)
	fire.lasts = 9.0
	all.add_child(fire)
	fire.go()
	var here := player.camera.global_position - player.camera.global_basis.z * 2
	for smokes: bool in [false, true]: # the bits fly for longer than the warm-up takes
		var b := burst(here, Color("6a0808"), 1, 0.001)
		b.smoke = smokes
		b.life = 6.0
	gush.throw("jet", here, Vector3.UP * 0.01, 0.0005, 0.1, 6.0)
	brass.out("pistol", here, Vector3.RIGHT, Vector3.ZERO, false)
	splat(player.position + Vector3.FORWARD * 3, Vector3.UP, 0.02)
	var letters := hud.letters()
	hud.add_child(letters)
	var lights := level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.visible)
	for near: int in 4: # lamps change how things are drawn: right under one, with fewer, far from any, and where there are none at all
		player.flash_mesh.visible = near == 0
		if hud.grave:
			hud.grave.lamp.visible = near == 0
		if near == 2:
			all.position.z = -300
			for lamp: Light3D in all.find_children("*", "Light3D", true, false): # some of the drawn nodes bring lamps along
				lamp.hide()
		if near == 3: # the city is so big that the city is always near a lamp, until all lamps are out. The lit city stopped the game for half a second
			for l: Variant in lights:
				if is_instance_valid(l):
					l.hide()
		for i in 2:
			await get_tree().process_frame
	all.position.z = -1
	var torch := SpotLight3D.new() # the flashlight on a gun is the only spotlight there is. The first one stopped the game for up to a second, when the player bought the flashlight
	torch.spot_range = 90
	torch.spot_angle = 80
	get_viewport().get_camera_3d().add_child(torch)
	for lamps_on: bool in [false, true]:
		for l: Variant in lights:
			if is_instance_valid(l):
				l.visible = lamps_on
		player.flash_mesh.visible = lamps_on
		for i in 2:
			await get_tree().process_frame
	player.flash_mesh.visible = false
	torch.queue_free()
	all.queue_free()
	letters.queue_free()
	if hud.grave:
		hud.grave.lamp.show()
	loaded = true
	for i in 2: # without all that
		await get_tree().process_frame
	Guns.make_ahead()
	if is_instance_valid(veil):
		var fades := veil.create_tween()
		fades.tween_property(veil.get_child(0), "modulate:a", 0.0, 0.6)
		fades.tween_callback(veil.queue_free)

# A shot of a machine ends in a wall: the shot does what a shot from the player's hands does. chain: whether the shot may also wear down a chain of the crane.
# Only what the player aims may do that, or a stray shot of a drone drops a corner of the floor.
func hits_wall(shot: Dictionary, damage: float, dir: Vector3, chain := false) -> void:
	holes.shot(shot.end + dir * 0.04, clampf(sqrt(damage) * 0.03, 0.15, 0.55), dir)
	if shell:
		shell.shot(shot, {damage = damage}, dir)
	if crane and chain:
		crane.shot(shot.what, shot.end, damage)

# --- Level ---

# The stairs leading up from a floor.
static func stairs_of(floor_number: int) -> Dictionary:
	return STAIRS[(floor_number - 1) & 1]

static func floor_y(floor_number: int) -> float:
	return (floor_number - 1) * FLOOR_H

# In front of the first step of the stairs up from this floor, at head height.
func stairs_foot() -> Vector3:
	var s := stairs_of(wave)
	return cell_center(s.cells.position.x, s.cells.position.y if s.up > 0 else s.cells.end.y - 1) + Vector3(CELL / 2, floor_y(wave) + 1.6, 0)

static func stairwell(floor_number: int) -> Rect2:
	var cells: Rect2i = stairs_of(floor_number).cells
	return Rect2(cells.position * CELL, cells.size * CELL)

# Whether the player is this far up the stairs to the next floor, or up there already. A walkway of this floor is just as high, so height alone says nothing.
func goes_up(high := SLAB_H + 0.5, beside := 0.0) -> bool:
	var at := player.position - Vector3.UP * floor_y(maxi(wave, 1))
	return next != null and at.y > high and (stairwell(maxi(wave, 1)).grow(beside).has_point(Vector2(at.x, at.z)) or at.y > FLOOR_H - 0.5)

func cell_center(x: int, y: int) -> Vector3:
	return Vector3((x + 0.5) * CELL, 0, (y + 0.5) * CELL)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL)).clamp(area.position, area.end - Vector2i.ONE)

# Points pathfinding and spawning at a floor.
func use_map(floor_number: int) -> void:
	map = Floors.generate(tower_seed, floor_number).duplicate() # crates can break
	area = Floors.area(tower_seed, floor_number)
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region, false)
	spawns.clear()
	for at: Vector2i in map:
		if map[at] in "#c /":
			grid.set_point_solid(at)
		elif map[at] == "S":
			spawns.append(cell_center(at.x, at.y) + Vector3.UP * floor_y(floor_number))

# Which way to fall for a body or item lying over the edge of the floor. Zero if the body or item lies on the floor.
func off_edge(p: Vector3) -> Vector3:
	var at := cell_of(p)
	if map[at] != " " or rig and rig.holds(p):
		return Vector3.ZERO
	var out := Vector3.ZERO # away from the floor beside the body
	for way: Vector2i in Floors.WAYS:
		if map.get(at + way, " ") != " ":
			out -= Vector3(way.x, 0, way.y)
	return out if out else (cell_center(at.x, at.y) - p) * Vector3(1, 0, 1)

func is_roof(p: Vector3) -> bool:
	return map.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), " ") != " " or rig != null and rig.holds(p)

# The upper part of a parapet: a player who aims there means over the parapet.
func is_low_edge(p: Vector3) -> bool:
	return not is_roof(p) and p.y > floor_y(wave) + PARAPET_H / 2 and p.y < floor_y(wave) + PARAPET_H + 0.1

# The points a body or item thrown along this line flies through to get off the roof: over the edge, down past the edge, and on.
func way_out(from: Vector3, dir: Vector3) -> Array:
	var ground := minf(floor_y(wave), from.y - Player.EYES) # you can stand on a walkway below the floor
	var edge := from
	for i in 160:
		var p := from + dir * i * 0.5
		if p.y < ground:
			break
		if is_roof(p):
			edge = p
	edge.y = maxf(edge.y, floor_y(wave) + PARAPET_H + 0.9)
	var goals := [edge]
	var down := (from.y - ground + 1) / maxf(-dir.y, 0.001)
	if down < 60:
		goals.append(from + dir * down)
	goals.append(goals[-1] + dir * 20)
	return goals

# Whether a body fits through between the points. The body may touch whatever is at the last point.
func fits(points: Array) -> bool:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.4
	ball.collision_mask = WORLD
	for i in points.size() - 1:
		var way: Vector3 = points[i + 1] - points[i]
		ball.transform.origin = points[i]
		ball.motion = way
		var gap := (1 - get_world_3d().direct_space_state.cast_motion(ball)[0]) * way.length()
		if gap > (0.8 if i == points.size() - 2 else 0.05) or ray(points[i], points[i + 1], WORLD): # the ball doesn't feel what the ball starts in
			return false
	return true

# How a floating item gets to the goal points: straight, or by way of the player's line of sight, because what's between the item and the goals
# isn't between the player and the goals, or over the top of everything.
func way_past(at: Vector3, goals: Array, solid: bool, eye: Vector3) -> Array:
	at.y = maxf(at.y, floor_y(wave) + 0.45)
	var first: Vector3 = goals[0] + Vector3.UP * 0.15
	var by := Geometry3D.get_closest_point_to_segment(at, eye, goals[0])
	if fits([at, first]):
		return goals.duplicate()
	if fits([at, by, first]):
		return [by] + goals
	var over := over_top(at, goals)
	if not solid:
		return over
	return [over[0]] + goals if fits([at, over[0], first]) else goals.duplicate()

# Straight up, and then above everything on the roof.
func over_top(at: Vector3, goals: Array) -> Array:
	var top := floor_y(wave) + WALL_H + 0.7
	return ([at] + goals).map(func(p: Vector3) -> Vector3: return Vector3(p.x, maxf(p.y, top), p.z) if is_roof(p) else p)

# The cells that hold any of the characters in `what`, as a few rectangles that don't overlap.
static func pieces(map: Dictionary, what: String, most: int, but := Rect2i()) -> Array[Rect2i]:
	var left := {}
	for at: Vector2i in map:
		if map[at] in what and not but.has_point(at):
			left[at] = true
	var all: Array[Rect2i] = []
	for at: Vector2i in left.keys():
		if at not in left:
			continue
		var size := Vector2i.ONE
		while size.x < most and at + Vector2i(size.x, 0) in left:
			size.x += 1
		while size.y < most and range(size.x).all(func(i: int) -> bool: return at + Vector2i(i, size.y) in left):
			size.y += 1
		for x in size.x:
			for y in size.y:
				left.erase(at + Vector2i(x, y))
		all.append(Rect2i(at, size))
	return all

static func cells_of(r: Rect2i) -> Array:
	return range(r.get_area()).map(func(i: int) -> Vector2i: return r.position + Vector2i(i % r.size.x, i / r.size.x))

# The bare floor, in metres.
static func ground_plan(tower: int, floor_number: int, most: int, but := Rect2i()) -> Array:
	return pieces(Floors.generate(tower, floor_number), ".#cPSHD/", most, but).map(func(r: Rect2i) -> Rect2: return Rect2(r.position * CELL, r.size * CELL))

# The whole of a floor that the player can stand on, at once. During play, ask the mason instead: build_floor makes a frame late.
func build_floor(floor_number: int) -> Node3D:
	var site := mason.ask(floor_number)
	site.finish(not loaded) # nobody is looking yet
	return site.root

# A parapet around the floor, a railing the player can see down through at gaps in the parapet, and a lamp on every corner that sticks out.
# Returns where the lamps are.
func add_edges(root: Node3D, plan: Dictionary, look: Dictionary, inside: Shell, frame: Rig, b: Mason.Site) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([look.name, plan.size()])
	var rock := rock_of(look)
	var corners := []
	var rails := []
	var outside := func(at: Vector2i) -> bool: return Floors.WAYS.any(func(way: Vector2i) -> bool: return at + way not in plan)
	var gates: Dictionary = frame.rig.gates if frame else {}
	for way in Floors.WAYS:
		if b.tired(): await b.go
		var none := func(at: Vector2i) -> bool: return plan.get(at, " ") == " "
		var is_edge := func(at: Vector2i) -> bool: return not none.call(at) and none.call(at + way) and [at, way] not in gates
		var along := Vector2i(absi(way.y), absi(way.x))
		var axis := 0 if along.x else 1
		for at: Vector2i in plan:
			if not is_edge.call(at) or is_edge.call(at - along):
				continue # not at an edge, or in the middle of one
			if b.tired(): await b.go
			var end := at
			while is_edge.call(end + along):
				end += along
			var r := Rect2(at * CELL, (end - at + Vector2i.ONE) * CELL)
			if way.x + way.y > 0:
				r.position[1 - axis] = r.end[1 - axis]
			else:
				r.position[1 - axis] -= PARAPET_W
			r.size[1 - axis] = PARAPET_W
			for side: int in [-1, 1]:
				var last := at if side < 0 else end
				if none.call(last + along * side) and none.call(last + along * side + way): # the corner sticks out here
					r = r.grow_side(axis if side < 0 else axis + 2, PARAPET_W)
					if axis == 0:
						corners.append([Vector2(last.x + (side + 1) / 2, last.y + (way.y + 1) / 2) * CELL, Vector2(side, way.y)])
			var c := r.get_center()
			var tall := PARAPET_H if outside.call(at + way) else KERB_H
			box(root, Vector3(c.x, (tall - SLAB_H) / 2, c.y), Vector3(r.size.x, tall + SLAB_H, r.size.y), rock)
			if inside and tall == PARAPET_H:
				await inside.add_windows(root, r, axis, way, rng, b)
			if tall == KERB_H:
				var long := r.size[axis]
				for high: float in [0.75, 1.1]:
					rails.append([Transform3D(Basis(), Vector3(c.x, high, c.y)), Vector3(long, 0.06, 0.06) if axis == 0 else Vector3(0.06, 0.06, long), steel])
				for i in ceili(long / CELL) + 1:
					var by := minf(i * CELL, long - 0.1) - long / 2 + 0.05
					rails.append([Transform3D(Basis(), Vector3(c.x + (by if axis == 0 else 0.0), 0.72, c.y + (by if axis == 1 else 0.0))), Vector3(0.07, 0.76, 0.07), steel])
			if not frame:
				box(root, Vector3(c.x, FLOOR_H / 2, c.y), Vector3(r.size.x, FLOOR_H, r.size.y), null, FENCE)
				continue
			box(root, Vector3(c.x, 1.4, c.y), Vector3(r.size.x, 2.8, r.size.y), null, FENCE)
			for k in absi((end - at).x) + absi((end - at).y) + 1: # and above that fence, except where a walkway goes over the fence
				var here := at + along * k
				if Vector3i(here.x, 1, here.y) not in frame.rig.decks or Vector3i(here.x + way.x, 1, here.y + way.y) not in frame.rig.decks:
					var over := cell_center(here.x, here.y) + Vector3(way.x, 0, way.y) * (1 + PARAPET_W / 2)
					box(root, over + Vector3.UP * 4.4, Vector3(CELL, 3.2, PARAPET_W) if axis == 0 else Vector3(PARAPET_W, 3.2, CELL), null, FENCE) # up to the next floor and no further
	for gate: Array in gates: # over the ramps down, or you could jump into the shaft off a walkway
		var here: Vector2i = gate[0]
		var way: Vector2i = gate[1]
		if Vector3i(here.x, 1, here.y) not in frame.rig.decks or Vector3i(here.x + way.x, 1, here.y + way.y) not in frame.rig.decks:
			box(root, cell_center(here.x, here.y) + Vector3(way.x, 0, way.y) * (1 + PARAPET_W / 2) + Vector3.UP * 4.4, Vector3(CELL if way.y else PARAPET_W, 3.2, CELL if way.x else PARAPET_W), null, FENCE)
	if b.tired(): await b.go
	batch(root, rails)
	var lamps: Array[Vector3] = []
	for corner: Array in corners:
		# Flush with the parapet's inside, so zombies in the corner graves don't rise into the lamp post.
		var out: Vector2 = corner[1]
		var at := Vector3(corner[0].x + out.x * 0.6, 0, corner[0].y + out.y * 0.6)
		if lamps.any(func(l: Vector3) -> bool: return l.distance_to(at) < 9):
			continue
		if inside:
			box(root, at + Vector3.UP * (WALL_H + Shell.THICK - 0.5) / 2, Vector3(1.2, WALL_H + Shell.THICK + 0.5, 1.2), rock)
			continue
		box(root, at + Vector3.UP * 1.0, Vector3(1.2, 3.0, 1.2), rock)
		var shine := mesh_box(Vector3(0.4, 0.5, 0.4), glow(Color(look.lamp), 2.6) if not unlit else slate, at + Vector3.UP * 2.75)
		root.add_child(shine)
		lamps.append(at)
		add_light(root, at + Vector3(-out.x, 3.2, -out.y), look, shine)
	return lamps

# shine: what the player sees of the lamp, which goes dark with the lamp (rush.gd).
func add_light(root: Node3D, at: Vector3, look: Dictionary, shine: MeshInstance3D = null) -> void:
	Mason.site_of(root).lamps.append(at)
	if unlit:
		return
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(look.lamp)
	lamp.light_energy = LAMPLIGHT
	lamp.omni_range = LAMP_REACH
	if shine:
		lamp.set_meta("shine", shine)
	root.add_child(lamp)

# More lamps on walls and parapets further in, so big floors aren't dark in the middle.
func add_lamps(root: Node3D, plan: Dictionary, look: Dictionary, lamps: Array[Vector3], floor_number: int) -> void:
	var spots := []
	var gates: Dictionary = Rig.of(tower_seed, floor_number).get("gates", {})
	for at: Vector2i in plan:
		if plan[at] in ".S":
			for way in Floors.WAYS:
				if plan[at + way] in "# " and [at, way] not in gates:
					spots.append([at, way])
	for s: Array in Floors.shuffled(spots, "%d/%d/lamps" % [tower_seed, floor_number]):
		var out := Vector3(s[1].x, 0, s[1].y)
		var wall: bool = plan[s[0] + s[1]] == "#"
		var at := cell_center(s[0].x, s[0].y) + out * (0.86 if wall else 1.3) + Vector3.UP * (2.9 if wall else PARAPET_H)
		if lamps.size() >= MOST_LAMPS or lamps.any(func(l: Vector3) -> bool: return Vector2(l.x - at.x, l.z - at.z).length() < LAMP_REACH):
			continue
		lamps.append(at)
		if wall:
			root.add_child(mesh_box(Vector3(0.12, 0.12, 0.12) + out.abs() * 0.3, slate, at + out * 0.05 + Vector3.DOWN * 0.24))
		else:
			root.add_child(mesh_box(Vector3(0.14, 0.9, 0.14), slate, at + Vector3.UP * 0.45))
			root.set_meta("posts", root.get_meta("posts", []) + [at])
			at.y += 1.1
		var shine := mesh_box(Vector3(0.24, 0.36, 0.24), glow(Color(look.lamp), 2.6) if not unlit else slate, at)
		root.add_child(shine)
		add_light(root, at - out * 0.5 + Vector3.UP * 0.2, look, shine)

# Where the edge is out from there, how far along the edge the nearest lamp post stands: to the right of a player who looks out, or left if the number is
# less than nothing. Nobody goes over the edge, stands on the edge or is pushed off the edge with a lamp post through the chest.
func post_by(at: Vector3, out: Vector3) -> float:
	var nearest := 99.0
	for post: Vector3 in level.get_meta("posts", []):
		var by := level.position + post - at
		if absf(by.dot(out)) < 1.3 and absf(by.y) < 2.5 and absf(by.dot(out.cross(Vector3.UP))) < absf(nearest):
			nearest = by.dot(out.cross(Vector3.UP))
	return nearest

# A crate breaks into the boxes the crate was made of, leaves the way open, and drops whatever was on the crate.
func smash(at: Vector2i, way: Vector3) -> void:
	if map.get(at) != "c":
		return
	if coop and not quiet:
		coop.net.tell("smash", [wave, at, way])
	only_here(break_crate.bind(at, way))

func break_crate(at: Vector2i, way: Vector3) -> void:
	holes.clears(at)
	map[at] = "."
	grid.set_point_solid(at, false)
	if rig:
		rig.open(at)
	var middle := cell_center(at.x, at.y)
	for shape: CollisionShape3D in level.get_node("solid%d" % WORLD).get_children():
		if shape.position.is_equal_approx(middle + Vector3.UP * CRATE_H / 2):
			shape.disabled = true
	var crates: Dictionary = level.get_meta("crates", {}) # {} if the floor isn't dressed yet
	crumble(crates.get(at, []), middle, way, level.position.y, blaze.dark(at))
	crates[at] = []
	middle.y += level.position.y
	play("charred_wood" if at in blaze.cells else "splinter", middle)
	let_fall(AABB(middle - Vector3(CELL / 2, 0, CELL / 2), Vector3(CELL, CRATE_H, CELL)), way)

# The given boxes (from Dressing) stop being drawn in place and fly apart. ground: how high the floor under the boxes is.
func crumble(boxes: Array, middle: Vector3, way: Vector3, ground: float, dark := 1.0) -> void: # dark: less than 1 for what has burnt
	var broken := []
	var lit := [] # the boxes that glow
	for b: Array in boxes:
		var use := ink(b[2])
		(lit if use[0] == b[2] else broken).append([b[0].scaled_local(b[1]), b[2], use[1]])
		b[1] = Vector3.ZERO # the box may not be drawn yet
		if b.size() > 3:
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), middle))
	broken.sort_custom(func(a: Array, b: Array) -> bool: return a[0].basis.determinant() > b[0].basis.determinant())
	var flying := lit + broken.slice(0, maxi(10 - lit.size(), 4))
	for k in flying.size(): # what glows, whole, then lumps of the biggest parts, and splinters of all parts
		var b: Array = flying[k]
		var size: Vector3 = b[0].basis.get_scale()
		var from: Vector3 = b[0].origin + Vector3.UP * ground
		var look: Material = b[1]
		if k < lit.size():
			burst(from, look.albedo_color, 24)
		else:
			from += b[0].basis * Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
			size = (size * randf_range(0.5, 0.9)).clamp(Vector3.ONE * 0.05, Vector3(randf_range(0.2, 0.55), randf_range(0.14, 0.34), randf_range(0.2, 0.55)))
			look = matte((b[2] * [0.65, 0.8, 0.95, 1.1].pick_random() * dark).clamp())
		gib_body(mesh_box(size, look), Transform3D(b[0].basis.orthonormalized(), from), AABB(-size / 2, size),
			way * randf_range(2, 9) + (from - middle) * randf_range(1, 4) + Vector3.UP * randf_range(1.5, 5), look)
	for k in mini(broken.size(), 3):
		for big: bool in [false, true]:
			var chips := burst(middle + Vector3.UP * (0.3 + k * 0.3), broken[k][2], 16 if big else 30, 0.2 if big else 0.07)
			chips.direction = way + Vector3.UP * 0.6
			chips.spread = 75
			chips.slowest = 1.5
			chips.fastest = 9
			chips.life = 1.1
			chips.smallest = 0.35

# Takes the blood and soot off something that goes away.
func wipe(thing: AABB) -> void:
	for i in mini(splat_count, SPLATS):
		if thing.has_point(splats.multimesh.get_instance_transform(i) * Vector3(0, -0.04, 0)): # just under the stain
			splats.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# What was on a crate that broke: the stains go with the crate, and whatever lay on, leant on or stuck in the crate comes down.
# ways: where another wall can still hold up a zombie who's nailed there, and skip: what doesn't count, because the wall or crate is going.
func let_fall(crate: AABB, way: Vector3, bodies := true, down_to := crate.position.y, ways: Array = Floors.WAYS, skip := []) -> void:
	wipe(crate)
	var past: Array[RID] = []
	past.assign(skip)
	var about := PhysicsShapeQueryParameters3D.new()
	about.shape = BoxShape3D.new()
	about.shape.size = crate.size + Vector3.ONE * 0.4
	about.transform.origin = crate.get_center()
	about.collision_mask = BODY | DEAD
	for hit in get_world_3d().direct_space_state.intersect_shape(about, 200) if bodies else []:
		var b := hit.collider as RigidBody3D
		if not b: # an enemy who dies standing
			continue
		if b.freeze: # nailed to the crate, unless a necromancer is putting the body back together, or the body is nailed to what's next to the crate
			var whose: Enemy = b.get_meta("zombie") if b.has_meta("zombie") else null # a loose arm on the way back to a zombie
			if get_tree().get_nodes_in_group("enemies").any(func(e: Enemy) -> bool: return e is Rites and whose in e.revivals) \
				or ways.any(func(w: Vector2i) -> bool: return not ray(b.position, b.position + Vector3(w.x, 0, w.y) * 0.5, WORLD, past).is_empty()):
				continue
			b.freeze = false
		b.sleeping = false # bodies that lie still don't notice that the crate is gone
		b.apply_central_impulse((way + Vector3.UP * 2) * b.mass)
	for arrow in get_tree().get_nodes_in_group("arrows"):
		var tip: Vector3 = arrow.global_position
		if arrow.stuck_in or crate.intersects_segment(tip, tip + arrow.global_basis.z * 0.3) == null:
			continue
		if arrow.chained():
			arrow.chain.snap(0 if arrow == arrow.chain.ends[0] else Chain.POINTS)
		var fall: Tween = arrow.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var time := sqrt(maxf(tip.y - down_to, 0) / 4.9)
		fall.tween_property(arrow, "global_position:y", down_to + 0.03, time)
		fall.tween_property(arrow, "rotation:x", 0.0, time)

# Everything that makes a floor look like the floor's theme, a little each frame so the game never stops for the dressing.
func dress(root: Node3D, plan: Dictionary, look: Dictionary, floor_number: int, taken: Dictionary, inside: Shell, b: Mason.Site) -> void:
	var d := Dressing.new(look, hash([tower_seed, floor_number, "dressing"]))
	var hangs := Flutter.Hangs.new(hash([tower_seed, floor_number, "hangs"]), look)
	var gates: Dictionary = Rig.of(tower_seed, floor_number).get("gates", {})
	for at: Vector3 in root.get_meta("posts", []):
		hangs.post(at)
	if root.has_node("crane"):
		hangs.hook(root.get_node("crane"))
	var all := Floors.area(tower_seed, floor_number)
	var covered := Floors.covered(tower_seed, floor_number)
	var crates := {} # cell: the boxes of the crate there, for when the crate breaks
	root.set_meta("crates", crates)
	var walls := {} # and the same for each cell of the walls
	root.set_meta("walls", walls)
	root.set_meta("taken", taken)
	var marks := 0
	for tile in all.get_area() / TILE / TILE * 2 + 99: # patch by patch, because what's out of view isn't drawn
		var across := ceili(float(all.size.x) / TILE)
		var corner := all.position + Vector2i(tile % across, tile / across) * TILE
		if corner.y >= all.end.y:
			break
		d.boxes = []
		for y in range(corner.y, mini(corner.y + TILE, all.end.y)):
			for x in range(corner.x, mini(corner.x + TILE, all.end.x)):
				if b.tired(): await b.go
				var at := Vector2i(x, y)
				var middle := cell_center(x, y)
				if at in covered:
					var above := d.boxes.size()
					d.ceiling(middle, at, plan[at] != "#")
					if at not in inside.covered: # the ceiling is down already
						var was := d.boxes.slice(above)
						d.boxes.resize(above)
						if b.note and plan[at] in ".S":
							d.boxes.append_array(Memory.rubble(was, middle, 5))
							above = d.boxes.size()
					inside.get_or_add_panels(root, at).append_array(d.boxes.slice(above))
				if not inside and plan[at] in ".SP":
					hangs.edges(at, middle, plan, gates)
				if plan[at] in " PHDO":
					continue
				var sideways := [Vector2i.LEFT, Vector2i.RIGHT].filter(func(way: Vector2i) -> bool: return plan[at + way] == " ")
				if plan[at] == "S" and Floors.plan_of(tower_seed, floor_number) == "crane": # there's no earth up there
					d.boxes.append_array(Crane.Look.hatch(middle, hash([tower_seed, floor_number, at]) % 4 * PI / 2))
				elif plan[at] == "S":
					var solid := func(way: Vector2i) -> bool: return plan[at + way] in "#c" or plan[at - way] in "#c"
					var g := grave(middle, solid.call(Vector2i.RIGHT), solid.call(Vector2i.DOWN), hash([tower_seed, floor_number, at]))
					gather(g, d.boxes)
					g.free()
				elif plan[at] == "#":
					var before := d.boxes.size()
					var sides := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].map(func(way: Vector2i) -> bool:
						return plan[at + way] != "#" and taken.get(at + way) != -way) # nothing behind a shop
					d.wall(middle, sides)
					walls[at] = d.boxes.slice(before)
					hangs.wall(middle, sides) # only where nothing glows (faces)
				elif plan[at] == "c":
					var first := d.boxes.size()
					d.crate(middle)
					if at in crates or b.map[at] != "c": # the crate had been broken before the player came
						var was := d.boxes.slice(first)
						d.boxes.resize(first)
						if b.note:
							d.boxes.append_array(Memory.rubble(was, middle, 9))
							crates[at] = []
							continue
					crates[at] = d.boxes.slice(first)
				elif Floors.kept_clear(at, floor_number) or at in taken:
					continue
				elif sideways and marks < 12 and d.rng.randf() < 0.16:
					marks += 1
					d.landmark(middle + Vector3(sideways[0].x * 0.75, 0, 0))
				elif d.rng.randf() < 0.3:
					d.clutter(middle)
				elif d.rng.randf() < 0.06: # old blood
					d.add(Vector3(d.some(0.5, 1.6), 0.02, d.some(0.5, 1.6)), middle, blood)
		if b.how.has("dark"):
			Memory.put_out(d.boxes)
		await batch_slowly(root, d.boxes, b)
		await hangs.hang(root, b)
	if not b.how.has("dark"):
		for l: Array in d.lights:
			root.add_child(Dressing.light(l))
	if d.grates and not b.how.has("dark"):
		var vents := Vents.new()
		vents.name = "vents"
		vents.arena = self
		d.grates.map(vents.add)
		root.add_child(vents)

static var rocks := {}
static func rock_of(look: Dictionary) -> Material:
	if look.name not in rocks:
		rocks[look.name] = Paint.wall(Laid.OF[look.name][1], Color(look.stone), PARAPET_H)
	return rocks[look.name]

# What's out on the floor during the fight: ammo, and the mystery box as far from the stairs as the box can get. The other shops come up by the
# stairs afterwards (open_market). Against walls and parapets, never in a passage. Returns the cells the shops stand in and which
# way the shops' backs are.
func add_shops(root: Node3D, plan: Dictionary, floor_number: int) -> Dictionary:
	var taken := {}
	if floor_number < 2:
		return taken
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/shops" % [tower_seed, floor_number])
	var stock := ["box", "ammo", "pap"] if Floors.has_press(floor_number) else ["box", "ammo"]
	var spots := []
	var gates: Dictionary = Rig.of(tower_seed, floor_number).get("gates", {}) # where a ramp goes down
	for at: Vector2i in plan:
		for way in Floors.WAYS:
			var side := Vector2i(way.y, way.x)
			if plan[at] == "." and [at, way] not in gates and plan[at + way] in "# " and not Floors.kept_clear(at, floor_number) and plan[at + way + side] in "# " and plan[at + way - side] in "# " \
				and [at + side, at - side, at - way, at - way + side, at - way - side].all(func(c: Vector2i) -> bool: return plan[c] == "."):
				spots.append([at, way])
	for what: String in stock:
		var best_spot := []
		var most := -1.0
		for i in 20:
			var spot: Array = spots[rng.randi_range(0, spots.size() - 1)]
			var room := 99.0
			for other: Vector2i in taken.keys() + STAIRS.map(func(st: Dictionary) -> Vector2i: return st.cells.get_center()):
				room = minf(room, Vector2(other - spot[0]).length())
			if room > most:
				most = room
				best_spot = spot
		var way: Vector2i = best_spot[1]
		taken[best_spot[0]] = way
		var new_shop := Shop.new()
		new_shop.arena = self
		new_shop.kind = what
		new_shop.position = cell_center(best_spot[0].x, best_spot[0].y) + Vector3(way.x, 0, way.y) * (0.75 if what != "pap" else 0.61) # Pack-a-Punch is deeper
		new_shop.rotation.y = atan2(-way.x, -way.y)
		root.add_child(new_shop)
	return taken

# Whether everything up there is wet, and everybody.
func rains_on(floor_number: int) -> bool:
	return Floors.theme(tower_seed, floor_number).shell != "inside" and Floors.weather(tower_seed, floor_number) in ["rain", "storm"]

# What a floor is laid out of. What stands on the floor isn't known here: the mason tells the mason's own ground (Laid.about).
func ground_of(floor_number: int) -> Paint:
	if floor_number not in grounds:
		for n: int in grounds.keys().filter(func(k: int) -> bool: return absi(k - floor_number) > 2): # or the pictures of old floors stay for good
			grounds.erase(n)
		var look := Floors.theme(tower_seed, floor_number)
		grounds[floor_number] = Paint.ground(Laid.OF[look.name][0], Color(look.ground), Color(look.line), float(rains_on(floor_number)))
	return grounds[floor_number]

func slab(root: Node3D, area: Rect2, mat: Material) -> void:
	var c := area.get_center()
	box(root, Vector3(c.x, -SLAB_H / 2, c.y), Vector3(area.size.x, SLAB_H, area.size.y), mat)

# No material makes the box invisible.
func box(root: Node3D, at: Vector3, size: Vector3, mat: Material, layer := WORLD) -> void:
	var body: StaticBody3D = root.get_node_or_null("solid%d" % layer) # one body for the whole floor, or moving the floor takes long
	if not body:
		body = StaticBody3D.new()
		body.name = "solid%d" % layer
		body.collision_layer = layer
		root.add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)
	if mat:
		root.add_child(mesh_box(size, mat, at))

# A pit in a mound of dug-up earth, with whatever is left of the grave around the pit. No two graves are alike.
# The floor can't really have a hole, but black among the clods looks like one.
# Next to a wall or crate the grave lies along the wall or crate, and is smaller, so nothing pokes into a wall.
func grave(at: Vector3, tight_x: bool, tight_z: bool, random_seed: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var g := Node3D.new()
	g.position = at
	g.rotation.y = rng.randf() * TAU
	if tight_x or tight_z:
		g.rotation.y = (PI / 2 if tight_z and not tight_x else 0.0) + PI * (rng.randi() % 2) + rng.randf_range(-0.12, 0.12)
		g.scale = Vector3.ONE * 0.76
	var wide := rng.randf_range(0.82, 1.05)
	var long := rng.randf_range(1.3, 1.65)
	g.add_child(mesh_box(Vector3(wide, 0.05, long), pit))
	var heap := rng.randf_range(0.8, 1.5) # some are freshly dug, some have sunk
	var most: float = rng.randf() * TAU # the side most of the earth was thrown to
	for i in 22:
		var way := TAU * i / 22
		var more := heap * (1 + 0.6 * cos(way - most))
		var size := Vector3(rng.randf_range(0.2, 0.42), rng.randf_range(0.12, 0.3) * more, rng.randf_range(0.2, 0.42))
		clod(g, size, [dirt, mud, dirt, moss][rng.randi() % (4 if heap < 1.1 else 3)], Vector3(cos(way) * (wide / 2 + rng.randf_range(0.08, 0.2)), 0.05, sin(way) * (long / 2 + rng.randf_range(0.08, 0.2))), rng, 0.3)
	for i in rng.randi_range(2, 6): # thrown further
		clod(g, Vector3.ONE * rng.randf_range(0.08, 0.2), dirt, Vector3(rng.randf_range(-1, 1), 0.04, rng.randf_range(-1.1, 1.1)), rng, 1.0)
	for i in rng.randi_range(0, 4): # what's left of the lid
		clod(g, Vector3(0.16, 0.04, rng.randf_range(0.4, 0.95)), planks, Vector3([-0.75, 0.75][i % 2] + rng.randf_range(-0.1, 0.1), 0.1 + i * 0.03, rng.randf_range(-0.7, 0.7)), rng, 0.3)
	for i in rng.randi_range(0, 3): # another dead man's bones
		clod(g, Vector3(0.05, 0.05, rng.randf_range(0.2, 0.36)), bone, Vector3(rng.randf_range(-0.9, 0.9), 0.07, rng.randf_range(-0.9, 0.9)), rng, 0.2)
	var head := Node3D.new()
	head.position = Vector3(rng.randf_range(-0.08, 0.08), 0, -long / 2 - 0.25)
	head.rotation = Vector3(rng.randf_range(-0.3, 0.12), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.25, 0.25))
	g.add_child(head)
	headstone(head, rng)
	if rng.randf() < 0.4: # still burning
		for i in rng.randi_range(1, 3):
			var spot := Vector3(rng.randf_range(-0.45, 0.45), 0, -long / 2 - 0.02 + rng.randf_range(-0.05, 0.08))
			var tall := rng.randf_range(0.1, 0.22)
			g.add_child(mesh_box(Vector3(0.07, tall, 0.07), wax, spot + Vector3.UP * (tall / 2 + 0.05)))
			g.add_child(mesh_box(Vector3(0.035, 0.06, 0.035), amber, spot + Vector3.UP * (tall + 0.09)))
	return g

# Every box under a node, as [where, size, material].
static func gather(root: Node3D, into: Array) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up: Node = m
		while up != root:
			up = up.get_parent()
			at = up.transform * at
		into.append([at, m.mesh.size, m.material_override])

# Draws lots of boxes as copies of one box, each with the box's own colour. Separate meshes, or one mesh for each material, take far longer.
# Adds to each box where the box went: the copies, and which copy the box is.
static func batch(root: Node3D, all: Array) -> void:
	var kinds := by_ink(all)
	for mat: Material in kinds:
		var copies := box_copies(kinds[mat].size())
		var size := AABB()
		for i in copies.instance_count:
			var b: Array = kinds[mat][i]
			put_box(copies, i, b)
			var box := b[0] * AABB(-b[1] / 2, b[1]) as AABB
			size = size.merge(box) if i else box
		var one := drawn(copies, mat)
		one.set_meta("size", size) # for the code that measures the thing (extent in guns.gd): without a display there is no other way to know
		root.add_child(one)

# The same as batch, for a floor under construction (mason.gd).
func batch_slowly(root: Node3D, all: Array, site: Mason.Site) -> void:
	var kinds := by_ink(all)
	for mat: Material in kinds:
		var copies := box_copies(kinds[mat].size())
		for i in copies.instance_count:
			if i % 12 == 0 and site.tired(): await site.go
			put_box(copies, i, kinds[mat][i])
		root.add_child(drawn(copies, mat))

static func by_ink(all: Array) -> Dictionary:
	var kinds := {}
	for b: Array in all:
		if b[2] not in inks:
			inks[b[2]] = ink(b[2])
		var use: Array = inks[b[2]]
		if use[0] not in kinds:
			kinds[use[0]] = []
		kinds[use[0]].append(b)
	return kinds

static func box_copies(many: int) -> MultiMesh:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = box_mesh(Vector3.ONE)
	copies.instance_count = many
	return copies

static func put_box(copies: MultiMesh, i: int, b: Array) -> void:
	copies.set_instance_transform(i, b[0].scaled_local(b[1]))
	copies.set_instance_color(i, inks[b[2]][1])
	b.append_array([copies, i])

static func drawn(copies: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var instances := MultiMeshInstance3D.new()
	instances.multimesh = copies
	instances.material_override = mat
	return instances

# A shared material that takes the colour from each copy, and the colour that makes the shared material look like the given material.
static func ink(mat: Material) -> Array:
	if not mat is Paint or not mat.kind or mat.emission != Color.BLACK or mat.how.has("wet"): # materials like that can't share, and no floor does
		return [mat, Color.WHITE]
	var key: Array = mat.alike()
	if key not in shared:
		shared[key] = mat.duplicate()
		shared[key].albedo_color = Color.WHITE
		shared[key].metallic = key[1]
		shared[key].roughness = 0.95 - key[1] * 0.78
	return [shared[key], mat.albedo_color] # the colour as on the screen: the shader turns the colour into light

# Turns everything under a node into one mesh, because each separate thing takes time to draw.
static var unit_box := []
static var sides := [] # of that box, in pairs, eight points each: [which way the side faces, which way x and y go on the side, where on the side each point is, and which of the two sides]
static func merge(root: Node3D) -> MeshInstance3D:
	var all := {} # material: [points, which way the points face, texture coordinates, colours if any, and the order]
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = m
		while up != root:
			at = up.transform * at
			up = up.get_parent()
		if m.material_override not in all:
			all[m.material_override] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), PackedVector2Array(), PackedFloat32Array()]
		var to: Array = all[m.material_override]
		if not unit_box:
			unit_box = BoxMesh.new().surface_get_arrays(0)
			for k in 3:
				var n: Vector3 = unit_box[Mesh.ARRAY_NORMAL][k * 8].abs()
				var axes: Array = [0, 2, 1.0] if n.y > 0.5 else [2, 1, -1.0] if n.x > 0.5 else [0, 1, -1.0]
				var on := PackedVector2Array()
				var which := []
				for i in range(k * 8, k * 8 + 8):
					var v: Vector3 = unit_box[Mesh.ARRAY_VERTEX][i]
					on.append(Vector2(v[axes[0]], v[axes[1]] * axes[2]))
					which.append(signf(unit_box[Mesh.ARRAY_NORMAL][i].dot(n)) * (1.0 if n.x > 0.5 else -1.0))
				sides.append([axes, on, which])
		var from: Array = unit_box if m.mesh is BoxMesh else m.mesh.surface_get_arrays(0) # a mesh comes back from the graphics chip, which takes long
		var first: int = to[0].size()
		var many: int = from[Mesh.ARRAY_VERTEX].size()
		to[0].append_array((at if m.mesh is not BoxMesh else at.scaled_local(m.mesh.size)) * from[Mesh.ARRAY_VERTEX])
		var turn := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO)
		var faces: PackedVector3Array = turn * from[Mesh.ARRAY_NORMAL]
		if not at.basis.get_scale().is_equal_approx(Vector3.ONE):
			for i in many:
				faces[i] = faces[i].normalized()
		to[1].append_array(faces)
		if m.material_override is Paint: # each box says where on the box a point is, or nobody would know any more where the box's edges are
			to[5].resize(first)
			to[6].resize(first * 4)
			if m.mesh is BoxMesh:
				var size: Vector3 = m.mesh.size * at.basis.get_scale()
				for side: Array in sides:
					var across := Vector2(size[side[0][0]], size[side[0][1]])
					to[2].append_array(Transform2D(0, across, 0, Vector2.ZERO) * side[1])
					var way := at.basis[side[0][0]].normalized()
					for w: float in side[2]:
						to[5].append(across / 2)
						to[6].append_array([way.x, way.y, way.z, w])
			else:
				var forged: bool = m.material_override.how.has("forged") # on forged parts the texture coordinates say how the part shines
				for i in many:
					to[2].append(from[Mesh.ARRAY_TEX_UV][i] if forged else Vector2.ZERO)
					to[5].append(-Vector2.ONE)
					to[6].append_array([1.0, 0.0, 0.0, 1.0])
		elif from[Mesh.ARRAY_TEX_UV] != null:
			to[2].resize(first)
			to[2].append_array(from[Mesh.ARRAY_TEX_UV])
		if from[Mesh.ARRAY_COLOR] != null:
			while to[3].size() < first:
				to[3].append(Color.WHITE)
			to[3].append_array(from[Mesh.ARRAY_COLOR])
		var order: Variant = from[Mesh.ARRAY_INDEX]
		for i in many if order == null else order.size():
			to[4].append(first + (i if order == null else order[i]))
	for child in root.get_children():
		child.free()
	var whole := MeshInstance3D.new()
	whole.mesh = ArrayMesh.new()
	for mat: Material in all:
		var made := []
		made.resize(Mesh.ARRAY_MAX)
		var many: int = all[mat][0].size()
		for k: Array in [[Mesh.ARRAY_VERTEX, 0], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TEX_UV, 2], [Mesh.ARRAY_COLOR, 3]]:
			if all[mat][k[1]]:
				while all[mat][k[1]].size() < many: # no such values in the last meshes
					all[mat][k[1]].append(Color.WHITE if k[1] == 3 else Vector2.ZERO)
				made[k[0]] = all[mat][k[1]]
		if mat is Paint:
			made[Mesh.ARRAY_TEX_UV2] = all[mat][5]
			made[Mesh.ARRAY_TANGENT] = all[mat][6]
		made[Mesh.ARRAY_INDEX] = all[mat][4]
		whole.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		whole.mesh.surface_set_material(whole.mesh.get_surface_count() - 1, mat)
	root.add_child(whole)
	return whole

func clod(on: Node3D, size: Vector3, mat: Material, at: Vector3, rng: RandomNumberGenerator, tilt: float) -> void:
	var c := mesh_box(size.snappedf(0.04).max(Vector3.ONE * 0.04), mat, at)
	c.rotation = Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))
	on.add_child(c)

func headstone(on: Node3D, rng: RandomNumberGenerator) -> void:
	var rock: Material = [stone, pale, slate][rng.randi() % 3]
	var add := func(size: Vector3, at: Vector3, mat: Material = rock) -> MeshInstance3D:
		var m := mesh_box(size, mat, at)
		on.add_child(m)
		return m
	match rng.randi() % 7:
		0: # rounded
			add.call(Vector3(0.8, 0.75, 0.18), Vector3(0, 0.37, 0))
			add.call(Vector3(0.6, 0.16, 0.18), Vector3(0, 0.83, 0))
			add.call(Vector3(0.34, 0.1, 0.18), Vector3(0, 0.96, 0))
			add.call(Vector3(0.4, 0.04, 0.02), Vector3(0, 0.62, 0.095), pit)
			add.call(Vector3(0.28, 0.04, 0.02), Vector3(0, 0.5, 0.095), pit)
		1: # a stone cross
			add.call(Vector3(0.2, 1.25, 0.18), Vector3(0, 0.62, 0))
			add.call(Vector3(0.72, 0.2, 0.16), Vector3(0, 0.88, 0))
			add.call(Vector3(0.5, 0.14, 0.34), Vector3(0, 0.07, 0))
		2: # two planks nailed together
			add.call(Vector3(0.12, 1.05, 0.06), Vector3(0, 0.52, 0), planks)
			add.call(Vector3(0.6, 0.12, 0.05), Vector3(0, 0.78, 0.05), planks).rotation.z = rng.randf_range(-0.3, 0.3)
		3: # snapped off, with the rest lying in front
			add.call(Vector3(0.74, 0.34, 0.18), Vector3(0, 0.17, 0))
			add.call(Vector3(0.3, 0.2, 0.18), Vector3(-0.2, 0.42, 0))
			var top: MeshInstance3D = add.call(Vector3(0.66, 0.4, 0.16), Vector3(0.62, 0.1, 0.25))
			top.rotation = Vector3(1.4, rng.randf_range(-0.6, 0.6), 0.1)
		4: # an obelisk
			add.call(Vector3(0.56, 0.2, 0.56), Vector3(0, 0.1, 0))
			add.call(Vector3(0.36, 0.8, 0.36), Vector3(0, 0.6, 0))
			add.call(Vector3(0.26, 0.4, 0.26), Vector3(0, 1.2, 0))
			add.call(Vector3(0.14, 0.14, 0.14), Vector3(0, 1.45, 0))
		5: # a slab with a skull on top
			add.call(Vector3(0.95, 0.5, 0.22), Vector3(0, 0.25, 0))
			add.call(Vector3(1.05, 0.1, 0.3), Vector3(0, 0.55, 0))
			add.call(Vector3(0.2, 0.17, 0.2), Vector3(0.1, 0.69, 0), bone)
			add.call(Vector3(0.05, 0.05, 0.02), Vector3(0.055, 0.7, 0.105), pit)
			add.call(Vector3(0.05, 0.05, 0.02), Vector3(0.145, 0.7, 0.105), pit)
		6: # nothing but a shovel left standing
			add.call(Vector3(0.05, 1.1, 0.05), Vector3(0.3, 0.6, 0.2), planks).rotation.z = 0.15
			add.call(Vector3(0.2, 0.05, 0.05), Vector3(0.215, 1.15, 0.2), planks).rotation.z = 0.15
			add.call(Vector3(0.22, 0.3, 0.03), Vector3(0.39, 0.1, 0.2), slate).rotation.z = 0.15

# Earth thrown up by something underneath.
func dig(at: Vector3, power: float) -> void:
	for big: bool in [false, true]:
		var p := burst(at, Color("2f2015") if not crane else Color("5a3420"), int(power * (10 if big else 26)), 0.11 if big else 0.056)
		p.direction = Vector3.UP
		p.spread = 48
		p.slowest = 1.5
		p.fastest = 2.5 + power * 2.5
		p.smallest = 0.4
		p.life = 0.9
	if apart and next: # Stalls rising beside the steps on each machine.
		play("paving", at, randf_range(0.76, 1.02))
	elif not (apart and rest and rest.digs >= 0): # One continuous sound follows the burrow.
		play("dig", at, randf_range(0.85, 1.1))


func build_stairs() -> void:
	var up: int = stairs_of(wave).up
	var area := stairwell(wave)
	var foot := area.position.y if up > 0 else area.end.y
	var run := area.size.y / STEPS
	var build := level.create_tween()
	steps.clear()
	for i in STEPS:
		var top := (i + 0.5) * FLOOR_H / STEPS
		var step := mesh_box(Vector3(area.size.x, STEP_H, run), stone, Vector3(area.get_center().x, top - STEP_H / 2, foot + up * (i + 0.5) * run))
		step.add_child(mesh_box(Vector3(area.size.x, 0.05, 0.06), amber, Vector3(0, STEP_H / 2, -up * run / 2)))
		step.visible = false
		level.add_child(step)
		steps.append(step)
		build.tween_callback(step.show).set_delay(BUILD_TIME / STEPS)
		build.tween_callback(play.bind("stone_step", step.global_position, lerpf(0.81, 1.23, float(i) / STEPS), -1))
	build.tween_callback(open_stairs)

# You walk on a smooth, thin ramp; the steps are only for show.
func open_stairs() -> void:
	var up: int = stairs_of(wave).up
	var area := stairwell(wave)
	var foot := area.position.y if up > 0 else area.end.y
	var head := area.end.y if up > 0 else area.position.y
	var points := PackedVector3Array()
	for x: float in [area.position.x, area.end.x]:
		for y: float in [0, -STEP_H]:
			points.append_array([Vector3(x, y, foot), Vector3(x, FLOOR_H + y, head)])
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = points
	var body := StaticBody3D.new()
	body.collision_layer = WORLD
	var shape := CollisionShape3D.new()
	shape.shape = ramp
	body.add_child(shape)
	level.add_child(body)
	# Anyone the stairs grew through ends up on top of the stairs. Under the high end there's room to stand.
	var p := player.position
	var surface := level.position.y + absf(p.z - foot) / area.size.y * FLOOR_H
	if area.has_point(Vector2(p.x, p.z)) and surface < p.y + 2.3:
		player.position.y = maxf(p.y, surface + 0.3)

static func box_mesh(size: Vector3) -> BoxMesh:
	if size not in boxes:
		boxes[size] = BoxMesh.new()
		boxes[size].size = size
	return boxes[size]

static func mesh_box(size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = box_mesh(size)
	m.material_override = mat
	m.position = at
	if mat is Paint and mat.emission_energy_multiplier > 1.0 and mat.emission != Color.BLACK: # or a lamp would stand in the lamp's own light
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# A surface with nothing but a colour, like all that glows.
static func plain() -> Paint:
	return Paint.new()

# A part of only skin, only bone or only wet flesh: the colour says which (tint.gd).
static var bodily := {}
static func made_of(color: Color) -> Paint:
	if color not in bodily:
		var m: Paint = Paint.body()
		m.albedo_color = Color(color, 1)
		m.set_shader_parameter("like", color.a)
		bodily[color] = m
	return bodily[color]

# Parts painted block by block: the colours are in the mesh.
static func painted() -> Paint:
	return Paint.thing("worn", Color.WHITE, 0.0, 0.85, {blocks = 77.0, edge = 0.0, stands = 0.0})

static func sewn() -> Paint:
	var m := plain()
	m.roughness = 0.85
	return m

static func charred() -> Paint:
	var m: Paint = Paint.body()
	m.albedo_color = CHAR
	return m

static func glow(color: Color, energy := 2.0) -> Paint:
	var key := [color, energy]
	if key not in glows:
		var m := plain()
		m.albedo_color = color
		m.emission = color
		m.emission_energy_multiplier = energy
		glows[key] = m
	return glows[key]

# A surface of this colour. The colour decides the material.
static func matte(color: Color) -> Paint:
	if color not in mattes:
		mattes[color] = Paint.thing(Paint.guess(color, 0.0), color)
	return mattes[color]

# Every lamp with some reach stops at walls and throws the shadow of whatever stands before the lamp. Not what shines from the player's own eyes or gun
# (the group "bare"), where the player would never see the shadow. Far off the shadows fade away.
func stop_at_walls(node: Node) -> void:
	if node is OmniLight3D or node is SpotLight3D:
		bounce.lights.append(node)
		shade.call_deferred(node) # once the lamp knows how far the lamp reaches

func shade(lamp: Variant) -> void:
	if not is_instance_valid(lamp) or lamp.is_in_group("bare") or lamp.light_cull_mask != 0xFFFFFFFF:
		return
	var small: bool = lamp.is_in_group("candles")
	var window: bool = small and lamp is SpotLight3D # the dearest, because each point asks for the picture
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 13.0 if window else 20.0 if small else 45.0
	lamp.distance_fade_shadow = 7.0 if small else 11.0
	lamp.distance_fade_length = 5.0
	lamp.shadow_enabled = (lamp.omni_range if lamp is OmniLight3D else lamp.spot_range) > 4.5

func build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1412")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa898")
	env.ambient_light_energy = 0.6
	env.ssr_enabled = true # wet stone, blood and polished floors mirror what the player sees
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.2
	env.volumetric_fog_enabled = true # the haze here, and what lies on the floor in mist.gd
	env.volumetric_fog_emission = Color("1a2a22")
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color("202020") # the haze has a colour already, and only the mist nearby shines in the moon
	env.volumetric_fog_length = 64.0 # kaboom.gd (through_air) goes on from there
	env.volumetric_fog_anisotropy = 0.45 # a lamp is brightest behind a zombie
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true # colour drains away when you're badly hurt
	env.adjustment_color_correction = city.film.here
	air = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moonlight = DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-40, 25, 0)
	moonlight.light_color = Color("c4dccb")
	moonlight.light_energy = MOONLIGHT
	moonlight.shadow_enabled = true
	moonlight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL # one pass; the default is four
	moonlight.directional_shadow_max_distance = 45
	add_child(moonlight)
	moon.mesh = SphereMesh.new()
	moon.mesh.radius = 58
	moon.mesh.height = 116
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d9e6c4")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	moon.material_override = mat
	moonlit = mat
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon_way = moonlight.basis.z
	moon.position = moon_way * 1250
	add_child(moon)

func add_pickup(root: Node3D, at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at + Vector3.UP * 0.8
	var mat := glow(Color("ff3848"), 1.5)
	p.add_child(mesh_box(Vector3(0.6, 0.2, 0.2), mat))
	p.add_child(mesh_box(Vector3(0.2, 0.6, 0.2), mat))
	p.add_to_group("pickups")
	root.add_child(p)

# --- Game loop ---

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_QUOTELEFT:
		hud.console.toggle()
	elif event.keycode == KEY_ESCAPE and need_mouse and not over:
		playing = not playing
		hud.console.hide()
	else:
		return
	get_viewport().set_input_as_handled()

func has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

# Unhandled, so clicks on the menu's slider don't start the game.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if over:
		if over_time > (1.0 if not coop or not coop.net.others() else 3.5) and event.button_index == MOUSE_BUTTON_LEFT and (not collapse or collapse.settled()): # some of you were still shooting
			playing = true
			if not coop:
				start_over()
			elif coop.leads():
				coop.start_again()
			else:
				coop.net.tell("want_again")
	elif need_mouse:
		playing = true

# Everything is built and drawn once again, for a second or so. Until then you see the last picture there was.
func start_over() -> void:
	goes_on = playing
	if not is_instance_valid(veil):
		veil = CanvasLayer.new()
		veil.layer = 100
		veil.process_mode = PROCESS_MODE_ALWAYS
		var last: Image = get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
		var picture: Control = ColorRect.new() if not last else TextureRect.new()
		if last:
			picture.texture = ImageTexture.create_from_image(last)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		else:
			picture.color = Color.BLACK
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.add_child(picture)
		get_tree().root.add_child(veil) # the veil outlives this game
	get_tree().reload_current_scene()

# Playing with friends: this game hosts, and as soon as the router has answered there's a code for the friends to copy. A friend can copy the host's code too.
func invite() -> void:
	if not coop:
		if not Net.host():
			hud.tells("NO PORT IS FREE\nOther games on this computer host already")
			return
		coop = Coop.new(self, Net.us)
	if Net.Host.us:
		Net.Host.us.ask()
	else:
		copy_code()

func copy_code() -> void:
	DisplayServer.clipboard_set(coop.net.invites())
	hud.invited = 6.0
	if "--host" in OS.get_cmdline_user_args():
		print(coop.net.invites())
	var why: Array = hud.shut_out()
	if why:
		hud.announce("ONLY FRIENDS IN YOUR HOME CAN JOIN\n%s. %s%s" % [why[0], why[1], " in the router" if "UPnP" in why[1] else ""])

# With the code that a friend has sent and the player has copied. Everything is built again, as the friend's tower.
func join() -> bool:
	var code := Net.reads(DisplayServer.clipboard_get())
	if code:
		Net.join(code)
		start_over()
	return code != ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		playing = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()

# The engine hangs when other threads still make sounds, up to three seconds after the start. And a router that is slow to close the door gets two seconds.
func quit() -> void:
	if coop:
		coop.end()
	var from := Time.get_ticks_msec()
	while not Net.Host.Door.shut() and Time.get_ticks_msec() - from < 2000:
		await get_tree().process_frame
	while Sfx.started and (Sfx.all.is_empty() or Sfx.pending > 0):
		await get_tree().process_frame
	get_tree().quit()

func _process(delta: float) -> void:
	Gore.deliver(1200)
	if market:
		set_up_stand()
	var paused := need_mouse and not playing
	var free := paused or over and hud.grave != null and hud.grave.is_ready() # a dead player can use everything in the grave, too
	if need_mouse and has_mouse() == free:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED
	var busy: bool = paused or hud.console.visible
	if coop:
		coop.run(delta, busy)
	if haunt:
		haunt.run(delta)
	player.listen(not busy)
	get_tree().paused = busy if not coop else busy and coop.alone() or coop.frozen() # nobody stops the game for the others
	lean.show(delta)
	hud.refresh(self, paused)
	if over: # what being badly hurt did to your eyes and ears is over too, or you'd see your grave like that (the user)
		over_time += delta
		if over_time > 1.0:
			rush.fade(delta)
			faint = move_toward(faint, 0, delta * 1.2)
			cover = move_toward(cover, 0, delta * 2)
			gloom = move_toward(gloom, 0, delta * 2)
			drain()

func _physics_process(delta: float) -> void:
	if get_tree().paused or over:
		return
	pools.step(delta)
	bounce.step(delta)
	mirror.step(delta)
	holes.step()
	blaze.step(delta)
	if coop:
		coop.step(delta)
	for p in get_tree().get_nodes_in_group("pickups"):
		p.rotate_y(delta * 2)
		if player.health < player.max_health and not player.down and p.global_position.distance_to(player.position + Vector3.UP * 0.8) < 1.3:
			p.queue_free()
			player.health = mini(player.health + HEAL, player.max_health)
			play("heal")
	if player.position.y < level.position.y - FLOOR_H * 2 and not player.dragged: # nobody should ever get there, but the fall would never end
		player.position = by_stairs(0, 1.5) + Vector3.UP * (level.position.y + 0.05) # the iron coffin goes along with you
		player.velocity = Vector3.ZERO
		play("recovered")
	awe -= delta
	if awe > 0 and player.fall.helpless() and not player.down:
		awe = maxf(awe, AWE)
	lean.step(delta)
	stain()
	catch_up()
	listen(delta)
	shop = null
	var nearest := INF
	for s: Shop in get_tree().get_nodes_in_group("shops"):
		var far := s.before_you()
		if far < nearest:
			nearest = far
			shop = s
	player.grabs.step(delta)
	if collapse: # nobody comes any more, and nothing is ever cleared
		return
	recount(delta)
	astray.step(delta)
	if vigil and vigil.busy() and not next: # nobody else comes, and the fight isn't over while a vigil zombie still lies there
		return
	if next:
		if coop:
			coop.up = reached_next() # you go on when everybody is there
		elif reached_next():
			enter_next()
		return
	if coop and not coop.leads():
		return
	if debt.comes(delta): # the turn of the enemies who climb back up
		return
	timer -= delta
	if timer > 0:
		return
	if to_spawn > 0:
		if alive >= CROWD or waking <= 0 and not rush.lets_in():
			return
		var chief_first := boss_due
		spawn_enemy()
		to_spawn -= 1
		timer = rush.next_in() if waking <= 0 else 0.2
		if chief_first: # and the boss gets the roof alone for a moment
			timer = 7.0
		waking = maxi(waking - 1, 0)
	elif alive == 0 and not is_awed() and (not goal or goal.lets_go()) and not rest.unfinished() and player.last.how != "falls": # the last one may have gone over with you
		if wave == 0:
			start_wave() # only the first wave; the other waves start when the player reaches the next floor
		elif not get_tree().get_node_count_in_group("bowing"): # a boss dies slowly
			floor_cleared() # the last one died in this very step

# How many come on a floor. Fewer than that make no tides.
static func usual(n: int) -> int:
	return maxi(4 + n * 3, 13 + n)

func start_wave() -> void:
	wave += 1
	if wave >= Horde.FROM - 2:
		Horde.prepare()
	to_spawn = usual(wave) * (3 if twist() == "crowd" else 2) / 2
	if coop:
		to_spawn = coop.more(to_spawn)
	to_spawn = player.last.still_owed(to_spawn)
	waking = 0
	worthless = 0
	timer = 3.0 # a breath before the wave starts
	boss_due = player.last.boss_waits(wave % BOSS_EVERY == 0)
	given()
	if coop and coop.leads():
		coop.net.tell("wave", [wave, to_spawn])
	if goal:
		player.last.goes_on()
	hud.announce("FLOOR %d\n%s" % [wave, goal.title() if goal else Floors.TWISTS[twist()].name if twist() else "PACK-A-PUNCH IS OUT THERE" if Floors.has_press(wave) else Floors.theme(tower_seed, wave).name], true)
	danger.quiet = 0
	danger.knock = 0 if boss_due else 1.3

# All that a floor has from the floor's first second on: weather, bell, lamps that go out, enemies who bring items. A friend who comes in the
# middle of a floor gets the same, and is told after that how far each part is (`state` and `hear_state` in coop.gd). So anything new
# that begins with a floor belongs in `given`, and if the new part changes during play, in `state` and `hear_state` too.
func given() -> void:
	city.turn_to(Floors.weather(tower_seed, wave) if twist() != "blackout" else "mist")
	carriers.begin()
	rare.clear()
	for kind: String in RARE:
		for i in clampi((wave - RARE[kind].floor) / RARE[kind].every + 1, 0, RARE[kind].most) if to_spawn and wave >= RARE[kind].floor and not ((boss_due or shell) and kind in ["crow", "floater", "gargoyle"]) else 0:
			rare.append(kind)
	if twist() == "brutes":
		rare.append_array(["brute", "brute"])
	rare.shuffle()
	mason.due = Mason.AHEAD # the next floor, so the next floor is ready when needed
	to_spawn = rush.begin(to_spawn)
	if goal:
		goal.begin()
	if crane:
		crane.begin()
	Mast.looks_ahead(self)
	debt.begin()

# Whether the fight is over. On the floor that hangs from a crane the fight is over a while before there's another floor over the player, and on a floor the player fell
# to, the stairs may be there while the enemies aren't done with the player yet (last.gd).
func is_cleared() -> bool:
	return collapse != null or (next != null or crane != null and crane.is_home()) and (not is_dark() or alive == 0 and not (vigil and vigil.busy()))

func floor_cleared() -> void:
	if next or collapse:
		return
	if crane and not crane.is_down(): # the crane floor has to be put back on the tower first, and then floor_cleared comes again
		crane.home()
		return
	if goal:
		goal.finish(true)
	var called := rush.finish()
	if coop and coop.leads():
		coop.net.tell("clear", [wave, called])
	if player.down:
		player.get_up(player.max_health / 2)
	var before: bool = player.last.settled.has(wave) # and the player fell from the floor afterwards
	if wave % BOSS_EVERY == 0 and not before:
		player.last.pays_off()
	var machine := press_stand()
	if machine:
		machine.close_down()
	lower_next()
	rush.above.begin()
	build_stairs()
	if is_dark(): # you've had what this floor has to give: only the way up again, or falling would be the best way to get rich
		danger.clear(self)
		play("settling", player.position + Vector3.UP * FLOOR_H)
		hud.announce("DEAD AGAIN\nGo back up")
		return
	if before:
		danger.clear(self)
		play("rumble")
		hud.announce("FLOOR %d\nas you left the floor" % wave)
		get_tree().create_timer(0.08, false).timeout.connect(open_market.bind(player.last.settled[wave]))
		return
	player.last.settled[wave] = 0
	for g in player.guns: # later floors may not sell this gun
		g.reserve = mini(g.reserve + g.stats.reserve / 2, g.stats.reserve)
	get_tree().create_timer(0.08, false).timeout.connect(open_market) # the floor above was work enough for one frame
	hud.announce("%s\n%s" % ["FLOOR CLEARED" if not called else "THE BELL STILL SWINGS", ("Take a coffin" if not called else "Take one more coffin") + (", choose a floor, climb" if not Floors.one_way(wave + 1) else ", then climb")])
	danger.clear(self)
	play("rumble")
	# The weight settles overhead after the last gunshot dies away.
	var above := player.position + Vector3.UP * FLOOR_H + player.basis.x * randf_range(-3, 3)
	game.create_tween().bind_node(next).tween_callback(play.bind("strain", above, randf_range(0.72, 0.9), -11)).set_delay(BUILD_TIME) # the sound waits until the floor is there

# After a KABOOM the next floor waits until the player is standing again and some seconds more, so the player can feel all of the KABOOM (the user). Also while
# a warhead is still on the way.
func is_awed() -> bool:
	return awe > 0 or carriers.busy()

# How many are still to come, or to get up.
func still_to_come() -> int:
	return to_spawn + (vigil.left() if vigil else 0)

# Whether the player is back on a floor the player had left, with the floor's lamps out.
func is_dark() -> bool:
	var site := Mason.site_of(level)
	return site != null and site.how.has("dark")

# The mystery box on this floor.
func mystery() -> Shop:
	for s: Shop in get_tree().get_nodes_in_group("shops"):
		if s.hole and s.get_parent() == level:
			return s
	return null

# Pack-a-Punch, if the machine is out there.
func press_stand() -> Shop:
	for s: Shop in get_tree().get_nodes_in_group("shops"):
		if s.press and s.get_parent() == level:
			return s
	return null

# The next floor comes down out of the sky.
# Whether the next floor is over this place.
func is_under_next(p: Vector3) -> bool:
	if not next or p.y > next.position.y:
		return false
	var at := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	return Floors.generate(tower_seed, wave + 1).get(at, " ") != " " and not stairs_of(wave).cells.has_point(at)

func lower_next() -> void:
	var site := mason.above(Floors.picked.get(wave + 1, {}))
	next = site.root
	city.hang_over(Floors.generate(tower_seed, wave + 1), Floors.covered(tower_seed, wave + 1), stairs_of(wave).cells)
	next.position.y = floor_y(wave + 1) + 30
	next.hide()
	site.rests = false
	site.place(0.7) # the floor has to be down before anybody can be up there
	site.when_solid(func() -> void:
		site.root.show()
		var down := site.root.create_tween()
		down.tween_property(site.root, "position:y", floor_y(site.number), BUILD_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		down.tween_callback(func() -> void: site.rests = true))

# --- Between floors ---

func twist() -> String:
	return Floors.twist_of(wave)

# The one that hangs over you flies off again, and the other one comes down.
func choose_way(way: Dictionary, told := false) -> void:
	if not next or way.get("twist", "") == Floors.twist_of(wave + 1):
		return
	if coop and not told and coop.anyone_up(): # friends up there would be carried off with the floor
		return
	if coop and not told: # everybody needs the same tower, so only one says which
		if not coop.leads():
			coop.net.tell("want_way", [way])
			return
		coop.net.tell("way", [wave, way])
	rush.above.leave_with(next)
	var old := next
	if way:
		Floors.picked[wave + 1] = way
	else:
		Floors.picked.erase(wave + 1)
	for p in old.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.is_in_group("shops")): # the old floor's shops would still be in reach
		p.remove_from_group("shops")
	if old.visible:
		memory.rain(Mason.site_of(old))
		var off := old.create_tween()
		off.tween_property(old, "position:y", old.position.y + 60, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		off.tween_callback(mason.clear_away.bind(old))
	else: # the old floor hadn't come yet
		mason.clear_away(old)
	lower_next()
	rush.above.again()
	if goes_up(SLAB_H + 0.5, 1.0):
		player.position = by_stairs(0, 1.5) + Vector3.UP * (floor_y(wave) + 0.05)
		player.velocity = Vector3.ZERO
	play("settle", player.position + Vector3.UP * FLOOR_H, 0.94)
	player.shake = maxf(player.shake, 0.7)
	mason.due = Mason.AHEAD # in case you change your mind again
	hud.announce("%s\n%s" % [Floors.NAMES[way.plan], Floors.TWISTS[way.twist].name] if way else Floors.NAMES.get(Floors.plan_of(tower_seed, wave + 1), "THE USUAL"))

# A place by the stairs you leave by: this far towards the middle of the floor, and this far out from the first step.
func by_stairs(aside: float, out: float) -> Vector3:
	var s := stairs_of(wave)
	var middle: float = s.cells.get_center().x * CELL
	return Vector3(middle + aside * signf(COLS * CELL / 2 - middle), 0, (s.cells.position.y if s.up > 0 else s.cells.end.y) * CELL - s.up * out)

# A stand in front of the stairs, looking at a player who comes: [where, how the stand is turned]. turned: that much more towards the way to the steps.
func before_stairs(aside: float, out: float, turned := 0.0) -> Array:
	return [by_stairs(aside, out), (0.0 if stairs_of(wave).up < 0 else PI) - turned]

# The same beside the way, but with the front to the rest of the floor, where the player comes from (the user: coffins, pocket items and the soda
# machine once showed the player the backs).
func beside_stairs(aside: float, out: float, turned := 0.0) -> Array:
	return [by_stairs(aside, out), (PI if stairs_of(wave).up < 0 else 0.0) + turned]

# The way to the steps is open, with a headstone for each next floor right at the two corners of the first step, like gateposts. In front of the stairs, facing
# the steps in an arc, stand the coffins, close together like an altar, with the shovel leaning against the last one, and then what's for your pockets and
# the sodas. The other stands are along the side of the stairs.
# left: how many you hadn't taken yet when you fell from here.
func open_market(left := -1) -> void:
	picks = (2 if wave % BOSS_EVERY == 0 else 1) + int(twist() == "restless") + int(rush.won) if left < 0 else left
	deals = 0
	coffins.clear()
	if picks:
		deal_coffins()
	market.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/market" % [tower_seed, wave])
	var stands := ["gun", "ammo", "heal", "bench"]
	if not Floors.one_way(wave + 1) and not memory.note(wave + 1): # there's only one way to a boss, or back to a floor you've been on
		mason.due = Mason.AHEAD
		for i in 2:
			market.append(["way", ["", "other"][i]] + before_stairs(2.8 * (i * 2 - 1), 0.7, 0.35 * (i * 2 - 1)) + [0.7 + i * 0.2])
	if Offer.needed(player): # the gun comes to the player instead
		market.append(["gun", Guns.for_floor(wave + 1, rng), Vector3.INF, 0.0, 0.9])
		stands[0] = ""
	for i in stands.size():
		if stands[i]:
			market.append([stands[i], Guns.for_floor(wave + 1, rng) if stands[i] == "gun" else "", by_stairs(2.3, -1.5 - i * 2.2), PI / 2 * signf(by_stairs(1, 0).x - by_stairs(0, 0).x), 1.0 + i * 0.15])
	if picks:
		market.append(["redeal", ""] + beside_stairs(ALTAR.x + 2.35, ALTAR.y - 0.45, 0.3) + [1.4])
	market.append(["kit", Player.Kit.for_floor(wave, rng)] + beside_stairs(ALTAR.x + 4.4, ALTAR.y - 0.5, 0.25) + [1.5])
	if wave in Player.Kit.UNLOCKS: # once the floor's own announcement has been read
		get_tree().create_timer(3.4, false).timeout.connect(func() -> void:
			if next:
				hud.announce("NEW: %s\n%s" % [Player.Kit.ALL[Player.Kit.UNLOCKS[wave]].name, "the first one is free"]))
	market.append(["soda", ""] + beside_stairs(ALTAR.x + 6.8, ALTAR.y - 1.5, 0.6) + [1.65])
	if wave % BOSS_EVERY == 0:
		Toll.hang(self)
	var bench: Array = market.filter(func(m: Array) -> bool: return m[0] == "bench")[0]
	Target.stands(self, bench[2], bench[3])
	while Gore.at_once and market:
		set_up_stand()

# One stand each frame, because all stands at once are too much for one frame. The stands are still deep in the ground.
func set_up_stand() -> void:
	stand.callv(market.pop_front())

func stand(kind: String, item: String, at: Vector3, turn: float, delay: float) -> Shop:
	var new_shop := Shop.new()
	new_shop.arena = self
	new_shop.kind = kind
	new_shop.item = item
	if not at.is_finite(): # the hand that holds a gun out to the player
		new_shop.offered = true
		at = Offer.spot(self)
		grid.set_point_solid(cell_of(at))
	new_shop.position = at
	new_shop.rotation.y = turn
	level.add_child(new_shop)
	if new_shop.offer:
		new_shop.offer.faces(player.position)
	new_shop.rise(delay)
	return new_shop

func deal_coffins() -> void:
	var site := Mason.site_of(level)
	for c: Variant in coffins + (site.coffins if site else []): # also the coffins that waited here since the player left
		if is_instance_valid(c):
			c.sink()
	if site:
		site.coffins.clear()
	coffins.clear()
	deals += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/coffins %d" % [tower_seed, wave, deals])
	var dealt := Perks.deal(player.perks, 3, rng)
	for i in dealt.size():
		var off := i - (dealt.size() - 1) / 2.0
		var place := beside_stairs(ALTAR.x + off * 1.42, ALTAR.y - absf(off) * 0.42, off * 0.44) # the outer coffins look at the same place as the middle coffin
		var at: Vector3 = place[0]
		coffins.append(stand("coffin", dealt[i], at, place[1], 0.5 + i * 0.3 if deals == 1 else 0.9 + i * 0.15))
		grid.set_point_solid(cell_of(at))

func coffin_taken(c: Shop) -> void:
	picks -= 1
	coffins.erase(c)
	c.sink(0.6)
	if picks == 0:
		memory.turned_down = coffins.map(Memory.what_stands)
		for other in coffins:
			other.sink(0.2)
		coffins.clear()

func has(perk: String) -> bool:
	return perk in player.perks and not quiet

func reached_next() -> bool:
	# Clear of the hole, so the hole can be sealed without catching the player.
	var clear := not stairwell(wave).grow(0.5).has_point(Vector2(player.position.x, player.position.z))
	return clear and player.is_on_floor() and player.position.y > floor_y(wave + 1) - 0.1

func enter_next() -> void:
	memory.leave()
	player.last.leaves_enemies()
	var site := Mason.site_of(next)
	if site:
		if not site.solid: # a player alone can't have climbed that fast, but with friends the player goes when the friends go
			site.finish(false)
			next.position.y = floor_y(wave + 1)
			next.show()
		site.rests = true
		site.come()
	seal_hole()
	clean_up()
	carriers.leave()
	level = next
	next = null
	mason.forget()
	market.clear()
	use_map(wave + 1)
	settle_in(wave + 1)
	start_wave()

# You're on another floor than the one above: one that was built below you, or anywhere (mason.gd). Returns the one you were on,
# which stays in place until the caller clears the old floor away. Who lives here, and how the fight goes on, is up to the code that brought the player.
func come_to(site: Mason.Site) -> Node3D:
	sealed() # you may have come up only a second ago
	site.finish(false)
	memory.leave()
	var was := level
	steps.clear()
	level = site.root
	wave = site.number
	mason.forget()
	market.clear()
	use_map(wave)
	settle_in(wave)
	rush.elsewhere()
	city.raise_to(floor_y(wave), ground_plan(tower_seed, wave, 99))
	city.turn_to(Floors.weather(tower_seed, wave) if not site.how.has("dark") else "mist")
	carriers.clear()
	carriers.came = carriers.came or site.how.has("dark") # nobody brings anything where you've been
	debt.begin()
	site.come()
	return was

# Which building the player is in, and what the rain needs to know about the building. `wave` may still be the floor below: the wave only begins after this.
func settle_in(floor_number: int) -> void:
	pools.moves_in()
	bounce.moves_in(floor_number)
	holes.moves_in()
	blaze.moves_in()
	horde.ends()
	clots.moves_in()
	shell = level.get_node_or_null("shell")
	rig = level.get_node_or_null("rig")
	goal = level.get_node_or_null("goal")
	relic = level.get_node_or_null("was_goal")
	vigil = null
	crane = level.get_node_or_null("crane")
	lean.reset()
	if rig:
		rig.let_down()
	level.remove_meta("noted")
	var site := Mason.site_of(level)
	if site and site.note: # what was broken when you left
		for at: Vector2i in site.map:
			if site.map[at] != map[at]:
				map[at] = site.map[at]
				grid.set_point_solid(at, map[at] == " ")
				if rig:
					rig.open(at)
	if site:
		for c: Variant in site.coffins:
			if is_instance_valid(c):
				in_the_way(c.position)
	for wants: Goals in [goal, relic]:
		if wants:
			wants.block()
	city.shelter(shell)

# An obstacle stands on this floor that isn't on the map, so everybody who walks has to go round the obstacle.
func in_the_way(at: Vector3) -> void:
	grid.set_point_solid(cell_of(at))
	if rig:
		rig.close(cell_of(at))

# The stairs rise together to become the floor: the top step locks in first, the bottom one last.
func seal_hole() -> void:
	var hole := stairwell(wave)
	var ground := ground_of(wave + 1)
	var lid := Node3D.new() # with a separate body for the lid, because adding to a body in use takes long
	next.add_child(lid)
	slab(lid, hole, null) # solid at once, so nobody falls in while the steps rise
	var cover := mesh_box(Vector3(hole.size.x, SLAB_H, hole.size.y), ground, Vector3(hole.get_center().x, -SLAB_H / 2, hole.get_center().y))
	cover.visible = false
	cover.add_to_group("over_hole")
	next.add_child(cover)
	var rise := next.create_tween().set_parallel()
	sealing = rise
	for step in steps:
		var top := FLOOR_H - STEP_H / 2
		var time := (top - step.position.y) / FLOOR_H * SEAL_TIME # all at the same speed
		var last_sound: bool = step == steps.front()
		rise.tween_property(step, "position:y", top, time)
		rise.tween_callback(func() -> void:
			step.material_override = ground
			step.get_child(0).hide() # the step's glowing edge
			if last_sound:
				play("seal", step.global_position)
			else:
				play("stone_step", step.global_position, lerpf(1.22, 0.76, time / SEAL_TIME))
		).set_delay(time)
	leaving = level
	rise.chain().tween_callback(sealed)

func sealed() -> void:
	if sealing: # the steps go with the floor the steps belong to, however far up the steps are
		sealing.kill()
	sealing = null
	if is_instance_valid(leaving):
		mason.clear_away(leaving) # which lets the tower reach up to under this one
		get_tree().call_group("over_hole", "show")
	leaving = null

# The tower isn't coming down after all, because you're put somewhere else.
func stands_again() -> void:
	if not collapse:
		return
	collapse.free()
	collapse = null
	for system: Node3D in [debt, rest]:
		system.process_mode = PROCESS_MODE_INHERIT
		system.show()

# For the console.
func go_to_floor(floor_number: int, starts := true) -> void:
	if coop and starts and not coop.leads():
		return
	player.last.stops()
	stands_again()
	player.last.settled.erase(floor_number) # the floor begins anew
	player.last.owed.erase(floor_number)
	memory.leave()
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies") + get_tree().get_nodes_in_group("bowing"):
		e.free()
	rush.above.forget()
	alive = 0
	carriers.clear()
	splat_count = 0
	splats.multimesh.visible_instance_count = 0
	level.free()
	if next:
		next.free()
	next = null
	sealed()
	mason.forget()
	market.clear()
	level = build_floor(floor_number)
	if floor_number > 1:
		slab(level, stairwell(floor_number - 1), ground_of(floor_number))
	use_map(floor_number)
	settle_in(floor_number)
	city.raise_to(floor_y(floor_number), ground_plan(tower_seed, floor_number, 99))
	var stairs: Rect2i = stairs_of(floor_number).cells
	player.position = cell_center(stairs.position.x, stairs.position.y - 1) + Vector3.UP * floor_y(floor_number)
	player.velocity = Vector3.ZERO
	if not starts: # you've come to where the others are
		wave = floor_number
		given()
		return
	wave = floor_number - 1
	if coop:
		coop.roll.clear()
	start_wave()
	rest.settle() # what's in the grave down there isn't what's true up here
	if coop:
		coop.net.tell("state", [coop.state(), true])

# For the console: a floor the player has been on, as the player left the floor and with the lamps out. The dead who lay there get up again.
func go_back(floor_number: int) -> void:
	stands_again()
	memory.leave()
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies") + get_tree().get_nodes_in_group("bowing") + get_tree().get_nodes_in_group("gibs"):
		e.free()
	alive = 0
	to_spawn = 0
	boss_due = false
	timer = 20.0
	var site := mason.ask(floor_number, {remembered = true, dark = true, soon = 1.0})
	site.when_solid(func() -> void:
		var up := next
		var was := come_to(site)
		next = null
		for old in [was, up]:
			mason.clear_away(old)
		mason.due = Mason.AHEAD
		splat_count = 0
		splats.multimesh.visible_instance_count = 0
		player.position = by_stairs(0, 6.5) + Vector3.UP * (floor_y(wave) + 0.05)
		player.velocity = Vector3.ZERO
		hud.announce("FLOOR %d\nAS YOU LEFT THE FLOOR" % wave, true)
		site.finish()
		memory.stir(site, 4.0))

# The player joins friends who have fallen to a floor the friends had been on. The friends remember the floor, and the player's game is told how.
func goes_dark(floor_number: int, note: PackedByteArray) -> void:
	player.last.stops()
	memory.notes[floor_number] = note
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies") + get_tree().get_nodes_in_group("bowing"):
		e.free()
	alive = 0
	var site := mason.ask(floor_number, {remembered = true, dark = true})
	site.finish()
	var up := next
	var was := come_to(site)
	next = null
	for old in [was, up]:
		mason.clear_away(old)
	splat_count = 0
	splats.multimesh.visible_instance_count = 0
	player.position = by_stairs(0, 6.5) + Vector3.UP * (floor_y(wave) + 0.05)
	player.velocity = Vector3.ZERO

# For the console: every enemy dies, however much health the enemy has, and so does what gets out of the enemy.
func slay_all() -> void:
	for tries in 4:
		for e: Enemy in get_tree().get_nodes_in_group("enemies"):
			if not e.is_queued_for_deletion():
				slay(e)

func slay(e: Enemy) -> void:
	if e is Gargoyle and e.crust > 0:
		only_here(e.shed)
	e.unearth()
	e.spared = 0
	e.doomed = true
	if e.chief: # however little a boss feels otherwise
		e.chief.sure = true
	e.hurt(maxi(e.health, 1))

func pick_grave(near_to := player.position) -> Vector3:
	var far := spawns.filter(func(s: Vector3) -> bool: return s.distance_to(player.position) > 8 and s.distance_to(near_to) > 8)
	if not far:
		far = spawns.duplicate()
	far.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(near_to) < b.distance_to(near_to))
	return far.slice(0, 6).pick_random() + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.2, 0.2))

# The given graves, first the grave with the shortest way on foot. Through walls the nearest grave may be the furthest.
func by_way(graves: Array, to: Vector3) -> Array:
	var far := {}
	for g: Vector3 in graves:
		var way := path(g, to)
		far[g] = way.size() if way else 9999
	graves.sort_custom(func(a: Vector3, b: Vector3) -> bool: return far[a] < far[b])
	return graves

# Where an enemy that has lost the player comes out: not far for the enemy to walk.
func way_back() -> Vector3:
	var all: Array = spawns.filter(func(s: Vector3) -> bool: return s.distance_to(player.position) > 8)
	if not all:
		return pick_grave()
	return by_way(all, player.position).slice(0, 3).pick_random() + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.2, 0.2))

# How many of a rare kind come as one.
func together(kind: String) -> int:
	return Crow.many(wave) if kind == "crow" else 2 if kind == "floater" else 1

func make_enemy(kind: String) -> Enemy:
	var e: Enemy = Leech.new() if kind == "leech" else Crow.new() if kind == "crow" else Floater.new() if kind == "floater" else Gargoyle.new() if kind == "gargoyle" else Rites.new() if kind in Rites.RITES else Climber.new() if kind == "climber" else Wheel.new() if kind == "wheel" else Heap.new() if kind == "heap" else Hurler.new() if kind == "hurler" else Ram.new() if kind == "boss" else Brute.new() if kind == "brute" else Enemy.new()
	e.arena = self
	e.kind = kind
	e.ready.connect(show_in_the_dark.bind(e))
	return e

# Whatever node is given, `sheen` in player.gd falls on the node, and on nothing else.
static func show_in_the_dark(model: Node) -> void:
	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		part.layers = part.layers & ~1 | SEEN # not the walls' layer, or what's burnt into the walls (burnt.gd) would lie on every enemy who walks by

func spawn_enemy(kind := "") -> void:
	var legs := kind != "" or randf() >= LEGLESS or wave < 2
	var carries := ""
	var any := kind == "" # nobody asked for this one
	if kind == "":
		var roll := randf()
		# Nastier mixes higher up, but always some walkers.
		var spitters := minf(0.1 + wave * 0.03, 0.35) if wave > 2 and not rush.too_soon("spitter") else 0.0
		var runners := minf(0.2 + wave * 0.03, 0.45) if wave > 1 else 0.0
		var hosts := minf(0.05 + wave * 0.01, 0.14) if wave > 3 and not rush.too_soon("host") else 0.0
		if twist() == "restless":
			runners = 0.72
		elif twist() == "infested":
			hosts = 0.4
		if boss_due:
			kind = Boss.who(tower_seed, wave)
			boss_due = false
		elif carriers.due():
			carries = carriers.sends()
			kind = Carrier.WHO[carries].kind
			legs = true
		elif randf() < float(rare.size()) / maxi(to_spawn, 1): # spread over the whole floor, and none left out
			kind = rare.pop_back()
			for i in together(kind) - 1:
				spawn_enemy(kind)
		elif rush.who():
			var one := rush.who()
			kind = one.kind
			legs = one.legs
		elif roll < spitters:
			kind = "spitter"
		elif roll < spitters + runners:
			kind = "runner"
		elif roll < spitters + runners + hosts:
			kind = "host"
		else:
			kind = "walker"
	var e := make_enemy(kind)
	if carries:
		e.look = Carrier.look_of(carries)
		e.brings = true
	if kind in Enemy.BOSSES:
		boss = e
	var prey: int = coop.next_prey() if coop else 0
	var near_to: Vector3 = coop.place_of(prey) if coop else player.position
	var way := rush.way_for(kind, legs, not coop or prey == coop.net.me) # with a tide
	e.position = (way.at if way else pick_grave(near_to)) if kind not in Enemy.BOSSES else Boss.spot(self, near_to, -player.basis.z)
	game.add_child(e)
	var how: Variant = way.get("how") if way else shell.way_in(near_to) if shell and legs and wave > 0 and kind in ["walker", "runner", "spitter", "host"] else null # not by the grave
	if not legs and not e.boss and kind not in RARE:
		e.start_legless()
	if e == boss:
		player.last.hurts_boss(e)
	alive += 1
	var out_there: bool = player.ledge.out_there() and prey == (coop.net.me if coop else 0)
	var edge: Variant = way.get("edge") if way else way_over(near_to, player.ledge.where().out if out_there else Vector3.ZERO) if not shell and not crane and (not coop or prey == coop.net.me) and legs and (wave > 1 or out_there and wave) and kind in ["walker", "runner", "spitter", "host"] and randf() < (0.6 if out_there else 0.28) else null
	if edge and not way and out_there and player.edge.hangs() and player.edge.high > 1 and randf() < 0.5: # right under your boots
		edge = player.edge.way_up()
	if edge:
		e.position = edge[0] + Vector3.DOWN * Enemy.DEPTH
		e.ground = edge[0].y
		e.lands_at = edge[0]
		e.vaults = edge[1]
		if out_there and e.vaults.dot(player.ledge.where().out) > 0.5:
			debt.starts_below(e)
	if how:
		e.whose = prey if coop else -1
		if shell:
			shell.let_in(e, how)
		else:
			rush.drop_in(e, how)
	elif crane and any and legs and (not coop or prey == coop.net.me):
		crane.let_in(e)
	rush.came(e)
	if any and worthless > 0:
		worthless -= 1
		e.points = 0
	if coop:
		coop.born(e, prey, maxi(to_spawn - 1, 0))
	if e.boss:
		carriers.arm(e)
	if shell and to_spawn > 1 and not way and randf() < 0.45:
		shell.warn(near_to)

# A place at the edge of the roof where an enemy can climb over: [where the enemy comes down, which way is out], or null.
# side: the side a player leans out over, who'll get to see the enemy there.
func way_over(near_to: Vector3, side := Vector3.ZERO) -> Variant:
	var found := []
	for at: Vector2i in map:
		if map[at] != "." or Floors.kept_clear(at, wave):
			continue
		var here := cell_center(at.x, at.y) + Vector3.UP * floor_y(wave)
		var far := Vector2(here.x - near_to.x, here.z - near_to.z).length()
		if far < (6 if not side else 2) or far > (22 if not side else 9):
			continue
		for way in Floors.WAYS:
			if side and side.dot(Vector3(way.x, 0, way.y)) < 0.9:
				continue
			if map.get(at + way, " ") == " " and not (rig and Vector3i(at.x + way.x, -1, at.y + way.y) in rig.rig.decks):
				found.append([here + Vector3(way.x, 0, way.y) * 0.35, Vector3(way.x, 0, way.y)])
	return found.pick_random() if found else null

# Every enemy who counts is in `game`. An enemy who leaves `game` without having died is taken off the count here and nowhere else: fallen all the
# way to the street, swallowed, or gone with a floor.
func uncount(who: Node) -> void:
	if not who is Enemy or not who.is_in_group("enemies"): # the dead have left that one (enemy.gd, die)
		return
	if not coop:
		alive = maxi(alive - 1, 0)
	elif coop.roll.has(who.tag) and coop.mine(who): # and friends stop looking for the enemy
		coop.gone(who)

# And if an enemy counts all the same and is nowhere to be found for some seconds, nobody waits for the missing enemy any longer: a floor that
# can't end is the end of a run. (In tests and films the floor isn't supposed to end, and there the timer never runs out.)
func recount(delta: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies") if Engine.get_physics_frames() % 30 == 0 else []:
		if not e.position.is_finite():
			e.queue_free()
	bows = bows + delta if get_tree().get_node_count_in_group("bowing") and timer < 100 else 0.0
	if bows > BOWS:
		for e in get_tree().get_nodes_in_group("bowing"):
			print("%s never got done with dying" % e)
			e.queue_free()
	var there := get_tree().get_node_count_in_group("enemies")
	missing = missing + delta if alive != there and (alive > there or alive < 0) and timer < 100 and (not coop or coop.leads()) else 0.0
	if missing < NOBODY:
		return
	missing = 0.0
	print("%d enemies counted and %d were there" % [alive, there])
	if not coop:
		alive = there
		return
	for e: Variant in coop.roll.values():
		if is_instance_valid(e) and not e.is_in_group("enemies"):
			coop.gone(e)

# Whether this machine moves the enemy.
func is_ours(e: Enemy) -> bool:
	return not coop or coop.mine(e)

# More zombies than the floor would have had. Nobody pays the player for the extra zombies: the player woke the zombies, and with the mystery box the player could go on like that for ever.
func wake(many: int) -> void:
	if coop and not coop.leads():
		coop.net.tell("want_more", [many])
		return
	to_spawn += many
	waking += many
	worthless += many
	timer = minf(timer, 0.4)

# A parasite was living in this host, or in the mystery box. The parasite counts as alive from now on, so the floor isn't cleared while the parasite lives.
func hatch(host: Node3D) -> Leech:
	if quiet: # the friend who killed the host says what came out
		return null
	var l := Leech.new()
	l.arena = self
	l.host = host if host is Enemy else null
	l.position = host.position + Vector3.UP
	game.add_child(l)
	l.ground = host.ground if host is Enemy else floor_y(wave)
	if rig and host is Enemy and host.rising <= 0 and rig.holds(host.position): # the host may have stood on a walkway below the floor
		l.ground = clampf(host.position.y, floor_y(wave) - Rig.HIGH, l.ground)
	alive += 1
	if coop:
		coop.born(l, coop.net.me, -1)
	return l

# What killing an enemy pays. On the first floors there are more enemies than 4 + 3 a floor, which would make no tide, and each enemy is
# worth that much less. Not quite as much: nothing else there pays you any more.
func per_head(points: int) -> int:
	return roundi(points * minf((6.0 + wave * 3) / (13 + wave), 1) / 5) * 5 if wave > 0 else points

# From RICH on the pay for a kill goes down as fast as the number of enemies goes up, so a floor earns the player about one purchase, however high up the player is.
# Your score knows nothing of that. There are no bonuses: what you did well is there to see.
# promised: the player has been told how much, so the player gets exactly that much.
func earn(points: int, promised := false) -> void:
	if quiet or carriers.unpaid > 0 or crane and crane.holds_back(points):
		return
	if player.edge.how in ["over", "hangs", "up"]: # the player gets the money once the player stands again
		player.edge.owed += points
		return
	if twist() == "crowd" and not next:
		points *= 2
	var got := roundi(points * (1.5 if has("goods") else 1.0) * (minf(float(RICH) / maxi(wave, 1), 1) if not promised else 1.0))
	cash += got
	made += got
	score += points
	best = maxi(best, score)

func enemy_died(e: Enemy) -> void:
	alive -= 1
	rest.died(e)
	rush.died(e)
	album.died(e)
	if coop:
		coop.gone(e)
	if has("rob"):
		player.rob()
	if not quiet:
		if not city.kaboom.sweeping() and Time.get_ticks_msec() - heard.get("knell", -1000) > 100:
			play("knell", null, 0.73 if e.boss else 1.0)
		player.smith.killed(e)
	var bodies := get_tree().get_nodes_in_group("bodies")
	if bodies.size() > (BODIES if not crane or not crane.keeps() else BODIES * 3 / 2) and bodies[0].parts and not city.kaboom.sweeping(): # bodies with parts are still flying
		bodies[0].rot_away()
	earn(per_head(e.points))
	carriers.died(e)
	if e.boss:
		var rain_ := RedRain.new()
		rain_.arena = self
		rain_.from = e.position + Vector3.UP * e.size
		game.add_child(rain_)
	if coop and not coop.leads():
		return
	if alive == 0 and still_to_come() == 0 and not over and not is_awed() and player.last.how != "falls" and (not goal or goal.lets_go()) and not get_tree().get_node_count_in_group("bowing") and not rest.unfinished() and not debt.comes(0):
		later.push_front([get_instance_id(), "floor_cleared", []]) # the last one dying was work enough for this frame

# --- What carriers carry (carrier.gd) ---

# A power-up by name, for the tests and the console.
func power_up(kind: String) -> void:
	match kind:
		"ammo": player.guns.map(player.fill)
		"nuke": kaboom()

# from: which way the warhead comes, if the way is already decided. There's only one warhead for all players.
func kaboom(from: Variant = null) -> void:
	city.kaboom.begin(from)
	album.kaboom()
	timer = maxf(timer, City.Kaboom.ARRIVES + player.fall.TIMES.down.over + 1) # nobody new until you stand again
	awe = City.Kaboom.ARRIVES + City.Kaboom.RETURNS + (0.0 if not coop else player.fall.TIMES.down.over - City.Kaboom.RETURNS + AWE) # with friends the wait is as long as if a player had been thrown down
	if from == null and coop:
		coop.net.tell("kaboom", [city.kaboom.way])

# What's between a player standing here and the wave. A wall covers the whole player ("whole"), a crate or the parapet only the legs.
# Cover is the same as standing in the shadow of the blast, so the player can see where the player is safe.
func shelter(at: Vector3, way: Vector3, low_too := true) -> Dictionary:
	var to := (way + Vector3.UP * City.Kaboom.LIGHT) * 14
	for aside: float in [0.0, -0.3, 0.3]: # the edge of a wall will do
		var from := at + Vector3.UP * 1.3 + way.cross(Vector3.UP) * aside
		var hit := ray(from, from + to, WORLD)
		if hit:
			return {whole = true, position = hit.position}
	var low := ray(at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + to, WORLD) if low_too else {}
	return {whole = false, position = low.position} if low else {}

# Everywhere you can walk to from here in so many metres: [how far, where], nearest first.
func within(from: Vector3, most: float) -> Array:
	var start := cell_of(from)
	var far := {start: 0.0}
	var found := [[0.0, from]]
	var queue: Array[Vector2i] = [start]
	while queue:
		var at: Vector2i = queue.pop_front()
		for way in Floors.WAYS + [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var to: Vector2i = at + way
			var d: float = far[at] + way.length() * CELL
			if d > most or far.get(to, INF) <= d or map.get(to, " ") in "#c " or map.get(at + Vector2i(way.x, 0), " ") in "#c " or map.get(at + Vector2i(0, way.y), " ") in "#c ":
				continue
			far[to] = d
			queue.append(to)
	for at: Vector2i in far:
		if at != start:
			found.append([far[at], cell_center(at.x, at.y) + Vector3.UP * from.y])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found

func game_over() -> void:
	over = true
	album.ends()
	Sfx.vacuum()
	play("all_down" if coop and player.down else "die")

func path(from: Vector3, to: Vector3, tall := false) -> Array[Vector2i]:
	return grid.get_id_path(cell_of(from), cell_of(to), true) if not rig else rig.path(from, to, tall)

func ray(from: Vector3, to: Vector3, mask: int, skip: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, skip))

# Whether something this big gets from here to there through the air without touching anything.
func gets_through(from: Vector3, to: Vector3, room: float, mask := AIR) -> bool:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = room
	ball.collision_mask = mask
	ball.transform.origin = from
	ball.motion = to - from
	var space := get_world_3d().direct_space_state
	return space.intersect_shape(ball, 1).is_empty() and space.cast_motion(ball)[0] >= 1 # the ball doesn't feel what the ball starts in

func near(at: Vector3, reach: float, group := "enemies") -> Array:
	return get_tree().get_nodes_in_group(group).filter(func(e: Enemy) -> bool: return e.position.distance_to(at) < reach or (e.boss or e.giant) and e.nearest_to(at).distance_to(at) < reach)

# Only hurts zombies.
func blast(at: Vector3, reach: float, damage: int, loud := true, sound := "") -> void:
	if shell and damage >= 50:
		shell.shock(at, reach)
	if haunt:
		haunt.blasted(at, reach)
	debt.blast(at, reach)
	carriers.blasted(at, reach, damage)
	if crane and damage >= 50:
		crane.shock(at, reach)
	if rush.bell and not rush.deafens and rush.bell.middle().distance_to(at) < reach and damage >= 50:
		rush.bell.struck(rush.bell.middle(), rush.bell.middle() - at)
	var hit := near(at + Vector3.DOWN * 0.9, reach)
	hit.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	for e: Enemy in hit: # the nearest enemy at once, the rest as soon as there's time for more
		if e == hit[0]:
			e.blasted(at, damage)
		else:
			later.append([e.get_instance_id(), "blasted", [at, damage]])
	rest.blasted(at, reach, damage)
	for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"):
		if g.position.distance_to(at) < reach:
			g.apply_central_impulse(((g.position - at).normalized() * 6 + Vector3.UP * 4) * g.mass)
	for e: Enemy in get_tree().get_nodes_in_group("bodies"):
		if e.position.distance_to(at + Vector3.DOWN * 0.9) < reach * 0.75 and damage >= 50 and e.rising <= 0 and not e.burst:
			later.append([e.get_instance_id(), "blow_apart", [0.5]])
			e.blown = true
			e.touched = 2.5
		for b in e.parts:
			if b.position.distance_to(at) < reach:
				b.apply_central_impulse(((b.position - at).normalized() * 5 + Vector3.UP * 3) * b.mass)
	if loud:
		explode(at, reach, sound)
	else:
		burst(at, Color("ff9a40"), 25)

# --- Effects ---

func out_of_view(at: Vector3) -> bool:
	return player.position.distance_squared_to(at) < 49 and not player.camera.is_position_in_frustum(at + Vector3.UP * 1.2)

func hear_breath(e: Enemy, distance: float) -> void:
	if breath > 0 or not out_of_view(e.position):
		return
	if not is_instance_valid(pursuer) or distance < player.position.distance_to(pursuer.position):
		pursuer = e

func hauling_up(before: float, now: float) -> void:
	if before == 0:
		play("cloth_grab")
	if before < 0.43 and now >= 0.43:
		play("pull_strap")
	if before < 0.82 and now >= 0.82:
		play("lift_mate")

# Give each shooter's bursts a limit of the shooter's own. Two friends with the same
# gun can fire on the same frame and each friend still hears the friend's own shots.
func outside_shot(report: String, at: Vector3, pitch: float, gain: float, who: int) -> void:
	var far := smoothstep(3, 21, at.distance_to(player.position))
	var shot := play(report, at, pitch, gain - 3 + far, null, str(who))
	if shot is AudioStreamPlayer3D:
		shot.unit_size = 3.0 if report == "gun_pillow" else 5.5
		shot.attenuation_filter_cutoff_hz = lerpf(6800, 1550, far)
		shot.attenuation_filter_db = -21
		if report != "gun_pillow":
			shot.bus = "Across" if far > 0.15 else "Rooftop"

func play(sound: String, at = null, pitch := 1.0, louder := 0.0, source: Node3D = null, who := "") -> Node:
	if over and collapse and collapse.how == "out" and is_instance_valid(collapse.wayout) and collapse.wayout.quiet:
		return null # Nothing on the old floor can break the silence in the grave.
	if sound not in Sfx.all: # the sound is still being made, but a friend may have the sound already
		if who == "":
			say_too(sound, at, pitch, louder)
		return null
	var now := Time.get_ticks_msec()
	var key := sound if who == "" else sound + "_" + who
	var playing := "playing_" + key
	var rear := false
	var approach := at != null and (sound in Sfx.APPROACH or sound in Sfx.Foley.calls)
	var urgent := approach and out_of_view(at)
	if urgent:
		var local: Vector3 = player.basis.inverse() * (at - player.position)
		rear = local.z > absf(local.x) * 0.5
		playing += "_back" if rear else "_left" if local.x < 0 else "_right"
		louder += 4.5 * (1 - smoothstep(1.5, 7.0, local.length()))
	elif now - heard.get(key, -99) < 30:
		return null
	elif approach and now - heard.get("rasp", -2000) < 1500:
		louder -= 2
	elif sound.begins_with("gun_"):
		var since: int = now - heard.get("lunge", -1000)
		louder -= 3 * (1 - smoothstep(420, 760, since))
	var others := get_tree().get_nodes_in_group(playing)
	var small_sound := not urgent and sound in Sfx.SMALL
	# Keep the closest warning on each side, even if a crowd steps on the same frame.
	if urgent and others:
		if others[0].global_position.distance_squared_to(player.position) <= player.position.distance_squared_to(at):
			return null
		hush(others[0])
	elif others.size() >= Sfx.MOST.get(sound, 2 if sound.begins_with("gun_") else 99):
		hush(others[0])
	elif get_tree().get_node_count_in_group("playing") >= Sfx.VOICES:
		var small := get_tree().get_nodes_in_group("playing_small")
		if small:
			hush(small[0])
		elif small_sound:
			return null
	if sound == "lunge":
		# Let the first cry cut through. Keep the others audible without burying the gun.
		if now - heard.get(sound, -1000) < 420:
			louder -= 4
		breath = maxf(breath, 0.6)
	if sound in ["far", "thunder", "lonely", "iron_wind", "knocking", "rainpipe"]:
		louder -= danger.hush_db + (2 if Sfx.headphones else -1)
	elif sound == "dig":
		louder -= 7 * danger.level
	heard[key] = now
	if who == "":
		say_too(sound, at, pitch, louder)
	var out: Node = AudioStreamPlayer.new() if at == null else AudioStreamPlayer3D.new()
	out.stream = Sfx.pick(sound)
	out.pitch_scale = pitch * randf_range(0.95, 1.05)
	out.volume_db = Sfx.LEVELS.get(sound, 0.0) + louder
	if not urgent and now - heard.get("gun_pillow", -1000) < 100:
		out.volume_db -= Sfx.UNDER_PILLOW.get(sound, 0)
	out.bus = "Behind" if rear else Sfx.bus(sound)
	if gloom > 0.5 and out.bus == "Rooftop":
		out.bus = "World" # the city has gone silent, even the echoes
	out.add_to_group(playing)
	out.add_to_group("playing")
	if small_sound:
		out.add_to_group("playing_small")
	(source if source else game).add_child(out)
	if at != null:
		out.global_position = at
		if approach:
			out.panning_strength = 1.7
		out.unit_size = Sfx.RANGE.get(sound, 3.5)
		out.max_db = out.volume_db
		out.attenuation_filter_cutoff_hz = 9500 # keep nearby threats crisp
	out.finished.connect(out.queue_free)
	out.play()
	if rig and sound in ["scuff", "step", "land", "ally_step", "shuffle", "squelch", "drag", "crawl", "scramble", "stomp", "tread", "knuckle"]:
		rig.ring_deck(at, pitch, louder + (4 if sound in ["stomp", "tread", "land"] else -6 if sound == "scuff" else 0))
	if out.stream is AudioStreamWAV and out.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED: # once round, or the sound would never stop
		var ends := out.create_tween()
		ends.tween_callback(hush.bind(out)).set_delay(out.stream.get_length() / out.pitch_scale - 0.06)
		out.set_meta("ends", ends)
	return out

# What a zombie of this player's machine does unprompted, friends hear as well.
func say_too(sound: String, at: Variant, pitch: float, louder: float) -> void:
	if coop and at != null and not quiet and (sound in Coop.SPOKEN or sound in Sfx.Foley.calls):
		coop.net.tell("heard", [sound, at, pitch, louder])

# Move a short passing sound with the sound's source, including on a friend's machine.
func passing(sound: String, source: Node3D, at: Vector3, pitch := 1.0) -> void:
	play(sound, at, pitch, 0.0, source)

# A motor lives exactly as long as the aircraft the motor follows. Start on the
# next frame if the recording isn't ready yet. Mirrors use the same motor.
func engine(source: Node3D, sound: String, pitch: float, gain := 0.0, at = null) -> void:
	var motor: AudioStreamPlayer3D = source.get_node_or_null("motor_" + sound)
	if not motor:
		motor = play_on(sound, source.global_position if at == null else at, pitch, gain, source)
		if not motor:
			return
		motor.name = "motor_" + sound
	if at != null:
		motor.global_position = at
	motor.pitch_scale = maxf(pitch, 0.21)
	motor.volume_db = Sfx.LEVELS[sound] + gain
	motor.max_db = motor.volume_db

# A sound that goes on for as long as the caller wants: keep the returned node, and `hush` the node. Otherwise the loops among the sounds end without a `hush`.
func play_on(sound: String, at = null, pitch := 1.0, louder := 0.0, source: Node3D = null) -> Node:
	var speaker := play(sound, at, pitch, louder, source)
	if speaker and speaker.has_meta("ends"):
		speaker.get_meta("ends").kill()
	return speaker

# One that friends hear as well, from the same place.
func play_for_all(sound: String, at: Vector3, pitch := 1.0, louder := 0.0) -> Node:
	if coop and not quiet:
		coop.net.tell("heard", [sound, at, pitch, louder])
	return play(sound, at, pitch, louder)

func hush(playing) -> void:
	if not is_instance_valid(playing) or not playing.is_in_group("playing") or not playing.is_inside_tree():
		return
	for group in playing.get_groups():
		playing.remove_from_group(group)
	var fade: Tween = playing.create_tween()
	fade.tween_property(playing, "volume_db", -50.0, 0.06)
	fade.tween_callback(playing.queue_free)

# Wind, the city, and the sound of being hunted.
func listen(delta: float) -> void:
	if over and collapse and collapse.how == "out" and is_instance_valid(collapse.wayout) and collapse.wayout.quiet:
		return
	breath -= delta
	if is_instance_valid(pursuer):
		play("rasp", pursuer.position + Vector3.UP, pursuer.throat)
		breath = 0.66 + 0.16 * player.position.distance_to(pursuer.position)
		pursuer = null
	if not ambience.playing and "wind" in Sfx.all:
		ambience.stream = Sfx.all.wind[0]
		ambience.volume_db = Sfx.LEVELS.wind
		ambience.bus = "World"
		ambience.play()
	if not rain.playing and "rain" in Sfx.all:
		rain.stream = Sfx.all.rain[0]
		rain.bus = "World"
		rain.volume_db = -60
		rain.play()
	var injury := maxf(clampf(1 - (player.health - 10) / 35.0, 0, 1), player.edge.worn())
	var hurt := maxf(injury, player.fall.stunned)
	cover = move_toward(cover, float(shell != null and shell.is_covered(player.position)), delta * 1.6)
	var site := Mason.site_of(level)
	gloom = move_toward(gloom, float(site != null and site.how.has("dark")), delta * 1.6)
	dry = move_toward(dry, float(shell != null and shell.is_covered(player.position) or is_under_next(player.position)), delta * 1.6)
	var before := danger.beat
	danger.listen(self, delta, hurt)
	if danger.beat > before: # the player hears the beat, so the player sees the beat
		hud.pulse = 1
	var returning := city.kaboom.returns()
	var hush_db := 0.0 if city.kaboom.since < City.Kaboom.LEAVES else danger.hush_db * (1 - returning) + rush.hush * 26
	rain.volume_db = linear_to_db(maxf(city.now.rain, 0.001)) + Sfx.LEVELS.rain - hush_db - maxf(cover * 9, dry * 5)
	rain.volume_db -= 26 * debt.still
	ambience.volume_db = Sfx.LEVELS.wind - 45 * debt.still + 6 * player.ledge.over + city.now.wind * 5 - hush_db - cover * 7 + (-2 if Sfx.headphones else 1)
	if city.kaboom.since < City.Kaboom.LEAVES:
		ambience.volume_db += 8 * (1 - smoothstep(0, 1.65, absf(city.kaboom.due(player.position))))
	ambience.volume_db += 7 * returning + player.edge.wind() + player.flight.wind()
	if gloom > 0 and city.kaboom.since > City.Kaboom.LEAVES:
		ambience.volume_db -= 36 * gloom
		rain.volume_db -= 36 * gloom
		drip_time -= delta
		if drip_time <= 0:
			drip_time = randf_range(2.7, 5.8)
			var at := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(2.5, 6.0)
			play("cold_drip" if randf() < 0.72 or "cold_drip" not in heard else "cloth_shift", player.position + at, randf_range(0.83, 1.15))
	else:
		drip_time = 1.2
	if player.reach and is_instance_valid(player.reach.hole) and player.reach.hole.hushed:
		ambience.volume_db -= 24
		rain.volume_db -= 24
	if lights_out:
		ambience.volume_db = -80
		rain.volume_db = -80
	far_time -= delta
	if far_time <= 0:
		far_time = randf_range(8.5, 19)
		if not lights_out and gloom == 0 and danger.level < 0.58 and danger.quiet <= 0 and rush.hush <= 0 and city.kaboom.since > City.Kaboom.LEAVES:
			var where := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(6, 10)
			var voices := ["far", "lonely", "knocking" if shell else "iron_wind"]
			if city.now.rain > 0.21:
				voices.append("rainpipe")
			play(voices.pick_random(), player.position + where + Vector3.DOWN * 3, randf_range(0.79, 1.14))
	faint = move_toward(faint, hurt, delta * 1.5)
	drain(injury)

# Colours and sounds go away when you're badly hurt.
func drain(injury := 0.0) -> void:
	var muffled := maxf(faint * 0.75, smoothstep(0, 0.7, player.fall.daze) if not over else 0.0)
	# The pulse and pale colours last longer than the ringing. Let the player
	# hear again while getting up, even with the heart still pounding.
	var fall = player.fall
	if not over and fall.stunned > 0:
		var up := smoothstep(fall.FOURS[0], fall.TIMES.down.over, fall.t) if fall.how == "down" else 1.0
		muffled = lerpf(muffled, minf(muffled, injury * 0.75), up)
	if is_instance_valid(player.leech) and player.leech.on:
		muffled = maxf(muffled, 0.91 * smoothstep(0.54, 0.66, player.leech.bite))
	var k = city.kaboom
	if not over and k.since < k.met and k.since < k.LEAVES:
		Sfx.vacuum(51 * smoothstep(0.0, 0.39, k.since))
	elif not over and k.since >= k.met and k.since - k.met < 1.1:
		# Keep the edge of the bang clear before your hearing goes.
		var after: float = k.since - k.met
		muffled = maxf(muffled, 1 - smoothstep(0.43, 1.1, after)) * smoothstep(0.083, 0.4, after)
	Sfx.muffle(muffled)
	air.adjustment_saturation = 1 - maxf(faint * 0.7, debt.still * 0.55)
	air.adjustment_contrast = 1 + faint * 0.15

# A magazine or other part thrown away in a reload: the part falls, clatters and lies there for a while.
# clinks: when the part hits the floor.
func toss(what: MeshInstance3D, speed: Vector3, landing := "mag_drop") -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = DEAD
	b.collision_mask = SOLID
	b.continuous_cd = true
	var box: AABB = what.get_aabb()
	var from := what.global_transform
	var size := from.basis.get_scale()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = (box.size * size).max(Vector3.ONE * 0.03)
	b.add_child(shape)
	var m := MeshInstance3D.new()
	m.mesh = what.mesh
	m.material_override = what.material_override
	m.scale = size
	m.position = -box.get_center() * size
	for more in what.get_children(): # what's fitted to the part
		m.add_child(more.duplicate())
	b.add_child(m)
	b.transform = Transform3D(from.basis.orthonormalized(), from * box.get_center())
	b.linear_velocity = speed
	b.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	b.add_to_group("gibs")
	game.add_child(b)
	var life := b.create_tween()
	if landing: # An empty may bounce off a wall or sail right over the edge.
		b.contact_monitor = true
		b.max_contacts_reported = 1
		b.body_entered.connect(func(_on: Node) -> void: play(landing, b.position, randf_range(0.86, 1.12)), CONNECT_ONE_SHOT)
	life.tween_callback(b.queue_free).set_delay(GIB_TIME)
	return b

# A loose lump of zombie, made from some of a piece's blocks (null for the whole piece), with other pieces still hanging from the lump.
func add_gib(piece: Dictionary, cells: Variant, speed: Vector3, with := []) -> RigidBody3D:
	var box: AABB = Gore.extent(piece, cells) if cells != null else Gore.bounds(piece)
	if box.size == Vector3.ZERO:
		return null
	var from: Transform3D = piece.mesh.global_transform
	var m := MeshInstance3D.new()
	if cells == null: # until the piece's own mesh is ready, if the piece was hit just now
		m.mesh = piece.mesh.mesh
	if cells != null or piece.get("stale", 0):
		Gore.dress(m, piece, cells if cells != null else piece.cells)
	for extra in piece.mesh.get_children(): # the piece's eyes go with the piece
		if extra is MeshInstance3D and extra.visible and (cells == null or Gore.around(piece, cells, extra.position)) and not Gore.is_cut(piece, extra.position):
			m.add_child(extra.duplicate())
	for other: Dictionary in with:
		var o := MeshInstance3D.new()
		o.mesh = other.mesh.mesh
		o.material_override = gib_look(other.mesh.material_override)
		o.transform = from.affine_inverse() * other.mesh.global_transform
		if other.get("stale", 0):
			Gore.dress(o, other, other.cells)
		m.add_child(o)
	m.set_meta("own", piece.mesh.material_override)
	return gib_body(m, from, box, speed)

# own: the zombie's skin and clothes, if the zombie who lost the piece had any.
func gib_look(own: Material = null) -> Material:
	return burnt if city.kaboom.sweeping() else shed(own) if own else flesh

# The zombie's skin and clothes as the skin and clothes are now, for what the zombie loses. The material the zombie still wears goes on: that material flashes, freezes, burns, and gets paler all the
# way down to the street (street.gd), and the zombie's arm up here lit up like a lamp when the arm shared the material.
static func shed(own: Material) -> Material:
	if own in [flesh, burnt]:
		return own
	var now: Material = own.get_meta("shed") if own.has_meta("shed") else null
	if not now or now.albedo_color != own.albedo_color:
		own.remove_meta("shed")
		now = own.duplicate()
		now.emission_energy_multiplier = 0.0
		own.set_meta("shed", now)
	return now

# m is drawn as if m were still at from; box is the space m takes up there.
func gib_body(m: MeshInstance3D, from: Transform3D, box: AABB, speed: Vector3, look: Material = null) -> RigidBody3D:
	var old := get_tree().get_nodes_in_group("gibs").filter(func(g: Node) -> bool: return not g.has_meta("stray") and not g.has_meta("worth"))
	if old.size() >= GIBS:
		memory.drop(old[0])
		old[0].remove_from_group("gibs")
		old[0].queue_free()
	var size := from.basis.get_scale()
	m.material_override = look if look else gib_look(m.get_meta("own") if m.has_meta("own") else null)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = size
	m.position = -box.get_center() * size
	var b := RigidBody3D.new()
	b.collision_layer = DEAD
	b.collision_mask = SOLID
	b.mass = 3
	if not look:
		b.set_meta("flesh", true)
	b.continuous_cd = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size * size
	b.add_child(shape)
	b.add_child(m)
	b.transform = Transform3D(from.basis.orthonormalized(), from * box.get_center())
	b.linear_velocity = speed
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	b.add_to_group("gibs")
	game.add_child(b)
	var life := b.create_tween()
	life.tween_callback(func() -> void:
		if look:
			return
		drip(b.position, 0.25)
		play("plop", b.position)).set_delay(randf_range(0.5, 0.9))
	life.tween_callback(func() -> void:
		memory.drop(b)
		b.queue_free()).set_delay(GIB_TIME)
	b.set_meta("life", life)
	return b

func build_splats() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2.ONE
	m.instance_count = SPLATS
	m.visible_instance_count = 0
	splats.multimesh = m
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = MARKS
	splats.material_override = look
	splats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splats.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	game.add_child(splats)

# thin: how wide the mark is for the mark's length.
# A mark that friends get too. The blood of a spray lands without this function.
func mark(at: Vector3, normal: Vector3, size: float, color := Color("6e0606"), thin := 1.0) -> void:
	splat(at, normal, size, color, thin)
	if coop and not quiet and not apart:
		coop.show([at, normal, size, color, thin])

func splat(at: Vector3, normal: Vector3, size: float, color := Color("6e0606"), thin := randf_range(0.5, 1)) -> void:
	if pools.lands(at, normal, size, color, thin): # the floor remembers blood
		return
	sticks(at, normal, size, color, thin)

# A stain on whatever isn't the floor.
func sticks(at: Vector3, normal: Vector3, size: float, color: Color, thin: float) -> void:
	var flat := Basis(Quaternion(Vector3.UP, normal)) if normal.y > -0.99 else Basis(Vector3.RIGHT, PI)
	flat = flat * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(size, 1, size * thin))
	if size > 0.5:
		var share := fit(Transform3D(flat, at))
		if not share:
			return
		flat = flat.scaled_local(Vector3(share, 1, share))
	var i := splat_count % SPLATS
	# Slightly different heights, or overlapping marks flicker.
	splats.multimesh.set_instance_transform(i, Transform3D(flat, at + normal * randf_range(0.012, 0.03)))
	splats.multimesh.set_instance_color(i, color.darkened(randf() * 0.5))
	splat_count += 1
	splats.multimesh.visible_instance_count = mini(splat_count, SPLATS)
	if lean.far > lean.LOOSE and normal.y > 0.9 and size > 0.1 and color.r > 0.2: # blood runs down a floor that leans
		lean.runs(at, size, color)

# How much of a mark's size fits without sticking out into the air past an edge. 0: there's nothing under the mark.
func fit(mark: Transform3D) -> float:
	var up := mark.basis.y.normalized() * 0.15
	var share := 1.0
	while share > 0.1:
		var all_on := true
		for corner: Vector3 in [Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5)]:
			var at := mark * (corner * share)
			if ray(at + up, at - up, WORLD).is_empty():
				all_on = false
				break
		if all_on:
			return share
		share *= 0.75
	return 0.0

# Where a body hits a surface or another body at full speed: dust, bits of the floor, and a lot of blood. solid: whether the body hit more than another body.
func crater(at: Vector3, normal: Vector3, way: Vector3, solid: bool) -> void:
	var back := (way.bounce(normal) + normal).normalized()
	spray(at + normal * 0.2, back, 3.0)
	spray(at + normal * 0.2, normal, 2.0)
	player.shake = maxf(player.shake, clampf(1.5 - at.distance_to(player.position) / 14, 0, 1.1))
	if not solid:
		return
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var big := clampf(at.distance_to(player.camera.global_position) / 6, 0.3, 1.2) # at the player's feet the dust would hide everything
	for i in 9: # a ring of dust that runs out along the floor, and some dust straight up
		var dust := burst(at + normal * 0.2, Color("5a5249").darkened(randf() * 0.4), 14 if i else 24, (0.28 if i else 0.4) * big)
		dust.life = 0.9
		dust.direction = side.rotated(normal, i * TAU / 8) + normal * 0.22 if i else normal
		dust.spread = 14 if i else 40
		dust.slowest = 5
		dust.fastest = 17 if i else 14
		dust.damping = 34 # the dust stops well before the player's face
		dust.gravity = 0.6
		dust.smallest = 0.3
		dust.shrinks = true
	var chips := burst(at + normal * 0.1, Color("2a2723"), 40, 0.13)
	chips.life = 1.0
	chips.direction = back
	chips.spread = 60
	chips.slowest = 3
	chips.fastest = 10
	chips.smallest = 0.3
	for i in 11: # blood, and cracks that all go through the middle
		if i < 5:
			mark(at + side.rotated(normal, randf() * TAU) * randf_range(0, 0.9), normal, randf_range(0.7, 1.5), Color("6e0606"), randf_range(0.5, 1))
		else:
			mark(at + side.rotated(normal, randf() * TAU) * 0.2, normal, randf_range(1.6, 3.4), Color("0b0a09"), 0.035)

# A spray can land on ten spots at once. One wet slap follows the first
# nearby floor hit. Leave small drips, walls and gaps quiet.
func blood_lands(at: Vector3, normal: Vector3, power: float) -> void:
	if power < 0.7 or normal.y < 0.55 or over or player.camera.global_position.distance_squared_to(at) > 196:
		return
	if Time.get_ticks_msec() - heard.get("blood_floor", -1000) >= 155:
		var weight := smoothstep(0.7, 2.6, power)
		play("blood_floor", at, lerpf(1.2, 0.76, weight), lerpf(-6, 3, weight))

# Blood falling on whatever is below.
func drip(from: Vector3, size: float, power := 0.0) -> void:
	var hit := ray(from + Vector3.UP * 0.2, from + Vector3.DOWN * 4, WORLD)
	if hit:
		splat(hit.position, hit.normal, size * randf_range(0.6, 1.3))
		if power > 0:
			blood_lands(hit.position, hit.normal, power)

# Drops the stains on the floor you left.
func clean_up() -> void:
	brass.only(floor_y(wave + 1) - 0.1, floor_y(wave + 1) + 5.4)
	for i in mini(splat_count, SPLATS):
		if splats.multimesh.get_instance_transform(i).origin.y < floor_y(wave + 1) - 0.1:
			splats.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# Blood thrown in a direction, which stains the walls and floor the blood reaches. Power is about 0.3 to 3. how: what the blood looks like in the
# air (gush.gd), and across: which way an arc of blood is drawn out.
func spray(at: Vector3, dir: Vector3, power: float, how := gushes, across := Vector3.ZERO) -> void:
	if how == "":
		how = "jet" if power < 1.3 else "sheet"
	if how == "arc" and across == Vector3.ZERO: # after the blade, and spread out across the player's view, or the player would see the arc from the arc's edge
		dir = (blade + dir * 0.35 + Vector3.UP * 0.3).normalized()
		across = (at - player.camera.global_position).cross(blade).normalized()
	var glass: bool = player.suit != null and player.suit.worn()
	if glass:
		dir = player.suit.past_glass(at, dir, power)
	player.grime.splashed(at, power)
	if coop:
		for m: Node3D in coop.mates.values():
			m.body.splashed(at, power)
	if coop and not quiet and not apart:
		coop.show([at, dir, power, how, across])
	gush.pour(at, dir, power, how, across)
	var seen := player.camera.to_local(at)
	if seen.z < 0 and seen.z > -2.4 and not glass: # right in front of you
		hud.eyes.spatter(Vector2(0.5, 0.5) + Vector2(seen.x * 0.4, -seen.y * 0.6) / -seen.z, power * (1 + seen.z / 2.6))
	for i in int(clampf(power * 5, 2, 12)):
		var far := randf_range(1, 2.5 + power * 1.5)
		stains.append([at, (dir + Vector3(randfn(0, 0.3), randfn(-0.1, 0.25), randfn(0, 0.3))).normalized() * far, power, Engine.get_physics_frames() + int(4 + far * 5)])

# At least one thing each step, and more while there's time. Several bodies coming apart at once are too much for one frame.
func catch_up() -> void:
	var from := Time.get_ticks_usec()
	for i in later.size(): # not the jobs that the running jobs put off
		if Time.get_ticks_usec() - from > 1200 and not Gore.at_once:
			return
		var job: Array = later.pop_front()
		var who := instance_from_id(job[0])
		if who and not who.is_queued_for_deletion() and not (who is Node and who.process_mode == PROCESS_MODE_DISABLED): # what the mason takes apart is still there, but not the whole of what was built
			who.callv(job[1], job[2])

# Hurts an enemy and throws the enemy, one or two enemies each step: a whole crowd going limp at once takes a frame.
func hurl(e: Enemy, way: Vector3, power: float, hurts := 0) -> void:
	if Engine.get_physics_frames() < e.hurled_at + 8:
		return
	e.hurled_at = Engine.get_physics_frames()
	if hurts:
		later.append([e.get_instance_id(), "hurt", [hurts]])
	later.append([e.get_instance_id(), "launch", [way, power]])

# Where the blood of a few sprays lands. A body blown apart throws a hundred drops at once, so the drops take turns.
func stain() -> void:
	var landed := 0
	while landed < mini(STAINS, stains.size()) and stains[landed][3] <= Engine.get_physics_frames():
		var s := stains[landed]
		landed += 1
		var hit := ray(s[0], s[0] + s[1], WORLD | ROOF)
		if hit:
			splat(hit.position, hit.normal, randf_range(0.12, 0.3) * (0.8 + s[2] * 0.4))
			blood_lands(hit.position, hit.normal, s[2])
		else:
			drip(s[0] + s[1], 0.16 + s[2] * 0.08, s[2])
	stains = stains.slice(landed)

# A shot meets something loose: a head, an arm, an empty magazine.
func knock_about(what: RigidBody3D, at: Vector3, dir: Vector3, force: float) -> void:
	if what.has_meta("warhead"):
		what.shot(at, dir, force)
		return
	if what.has_meta("stray"):
		what.get_meta("stray").shot(at, dir, force)
		return
	what.apply_impulse((dir * force * 1.6 + Vector3.UP * 2) * what.mass, (at - what.global_position) * 0.5)
	if not what.has_meta("flesh"):
		return
	spray(at, dir, 0.5)
	if randf() < 0.3 and not what.has_meta("worth"): # the shot destroyed the loose part
		spray(what.global_position, dir, 1.4)
		play("plop", at)
		what.remove_from_group("gibs")
		what.queue_free()

# Blood pumping out where a part came off.
func bleed(on: Node3D, at: Vector3, dir: Vector3, time: float) -> void:
	var life := on.create_tween().set_loops(int(time / 0.08))
	var i := [0] # in a list, so the function can change the number
	life.tween_callback(func() -> void:
		var from := on.global_transform * at
		if on.is_visible_in_tree():
			var way := (on.global_basis * dir).normalized()
			var b := drop_of(from)
			b.direction = way
			b.spread = 14
			b.slowest = 2.5
			b.fastest = 4.5
			b.smallest = 0.5
			if i[0] % 3 == 0:
				gush.throw("spurt", from, way * lerpf(4.6, 1.6, i[0] * 0.08 / time) * randf_range(0.85, 1.1), 0.034, 0.1, 0.95)
		i[0] += 1
		if i[0] % 3 == 0:
			drip(from + Vector3(randfn(0, 0.35), 0, randfn(0, 0.35)), 0.3)).set_delay(0.08)

# On every machine the bodies bleed without being told.
func drop_of(from: Vector3) -> Bits.Burst:
	apart = true
	var b := burst(from, BLOOD, 3, 0.05)
	apart = false
	return b

# Fireball, flash, sparks, smoke, a scorch mark and a shake.
func explode(at: Vector3, reach: float, sound := "") -> void:
	if coop and not quiet:
		coop.net.tell("boom", [at, reach, sound])
	for lamp in get_tree().get_nodes_in_group("last_lamps"):
		if lamp.global_position.distance_to(at) < reach:
			lamp.goes_out()
	only_here(show_blast.bind(at, reach, sound))

func show_blast(at: Vector3, reach: float, sound: String) -> void:
	holes.hits(at, reach * 0.45)
	holes.tears(at, reach)
	blaze.heat(at, reach * 0.9, 0.45 if reach > 3 else 0.12)
	horde.blast(at, reach)
	mist.sweep(at, reach * 1.3)
	flutter.blast(at, reach)
	album.bang(at, reach)
	clots.blast = Vector4(at.x, at.y, at.z, reach * 1.2)
	player.edge.blast(at, reach)
	if sound:
		play(sound, at)
	elif reach > 3:
		play("boom", at)
	else: # just after the gun that fired the shot, or the gun drowns the blast out
		get_tree().create_timer(0.05, false).timeout.connect(play.bind("blast", at))
	var big := clampf(reach / 3, 0.6, 1.8)
	# A white heart, a ball that goes from yellow to red to soot as the ball rises, black smoke that the fire lights from inside, and streaks.
	var core := burst(at, Color("fff0c8"), 7, 0.75 * big)
	core.shine = 5
	core.life = 0.13
	core.fastest = 3
	var fire := burst(at, Color("ff7a20"), 24 if reach < 3 else 72, 0.5 * big)
	fire.burns = true
	fire.shine = 3.0
	fire.life = 0.55 if reach < 3 else 0.95
	fire.slowest = 0.5 * reach
	fire.fastest = 2.9 * reach
	fire.damping = 3.8 * reach
	fire.gravity = 2.5
	var smoke := burst(at + Vector3.UP * 0.15 * reach, Color("241f1c"), 14 if reach < 3 else 40, 0.55 * big)
	smoke.smoke = true
	smoke.shine = 0.1 if reach < 3 else 0.3
	smoke.life = 1.1 if reach < 3 else 2.4
	smoke.direction = Vector3.UP
	smoke.spread = 75
	smoke.slowest = 0.5 * reach
	smoke.fastest = 2.0 * reach
	smoke.damping = 2.6 * reach
	smoke.gravity = 1.8
	for p: Bits.Burst in [fire, core, smoke]:
		p.smallest = 0.3
		p.shrinks = true
	core.gravity = 0.0
	var sparks := burst(at, Color("ffb050"), 40, 0.04)
	sparks.shine = 4
	sparks.slowest = 4 * big
	sparks.fastest = 17 * big
	sparks.damping = 5
	sparks.life = 0.8
	bits.flare(at, Color("ff8a30"), 5.0, reach * 0.5, 0.35 if reach < 3 else 0.7)
	if get_tree().get_node_count_in_group("flashes") < 4: # lights cost a lot
		var light := OmniLight3D.new()
		light.position = at + Vector3.UP * 0.4
		light.light_color = Color("ff9a40")
		light.light_energy = 9
		light.omni_range = reach * 3.5
		light.add_to_group("flashes")
		game.add_child(light)
		var dim := light.create_tween()
		dim.tween_property(light, "light_energy", 0.0, 0.28)
		dim.tween_callback(light.queue_free)
	var ground := ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * reach, WORLD)
	if ground:
		for i in 4:
			splat(ground.position + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25)) * big, ground.normal, 1.3 * big, SOOT, 1)
	player.shake = maxf(player.shake, big * clampf(1.3 - at.distance_to(player.position) / 14, 0, 1))

# For what happens on every friend's machine anyway, like an explosion the friends have been told about: the friends don't get the explosion's bursts as well.
func only_here(what: Callable) -> void:
	var was := apart
	apart = true
	what.call()
	apart = was

# Friends see the burst too, whatever made the burst, unless the burst is `quiet` or `apart`.
func burst(at: Vector3, color: Color, amount: int, size := 0.045) -> Bits.Burst:
	var b := Bits.Burst.new()
	b.at = at
	b.color = color
	b.amount = amount
	b.size = size
	b.shine = 2.0 if size < 0.05 and color.v > 0.75 and color.s > 0.3 else 0.0 # sparks, but no teeth or dust
	bits.waiting.append(b)
	if coop and not quiet and not apart:
		coop.show(b)
	return b

# With a muzzle, the tracer's near end stays at the muzzle while the player moves.
func tracer(from: Vector3, to: Vector3, color := Color("ffe08a"), width := 0.02, time := 0.05, muzzle: Node3D = null, shortest := 0.5) -> void:
	if coop and not quiet:
		coop.streak([from, to, color, width, time, shortest])
	var m := mesh_box(Vector3(width, width, 1), glow(color, 1.7))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_to_group("tracers")
	game.add_child(m)
	stretch(m, from, to, shortest)
	var life := m.create_tween()
	if muzzle:
		life.tween_method(func(_t: float) -> void: stretch(m, muzzle.global_position, to), 0.0, 1.0, time)
	else:
		life.tween_interval(time)
	life.tween_callback(m.queue_free)

func stretch(m: Node3D, from: Vector3, to: Vector3, shortest := 0.5) -> void:
	stretch_out(m, from, to, shortest)

static func stretch_out(m: Node3D, from: Vector3, to: Vector3, shortest := 0.05) -> void:
	var length := from.distance_to(to)
	m.visible = length > shortest
	if m.visible:
		m.look_at_from_position((from + to) / 2, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
		m.scale = Vector3(1, 1, length)
