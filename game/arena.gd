extends "res://game/boxes.gd"
# Runs the game: waves, going from floor to floor, pausing, money, and what blows and shots leave behind. Owns everything else there is.

const Player := preload("res://game/player.gd")
const Graft := preload("res://game/graft.gd")
const Enemy := preload("res://game/enemy.gd")
const Hud := preload("res://game/hud.gd")
const Sfx := preload("res://game/sfx.gd")
const Floors := preload("res://game/floors.gd")
const Worm := preload("res://game/worm.gd")
const Collector := preload("res://game/collector.gd")
const Soul := preload("res://game/soul.gd")
const Shop := preload("res://game/shop.gd")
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
const Tailor := preload("res://game/tailor.gd")
const Leech := preload("res://game/leech.gd")
const Crow := preload("res://game/crow.gd")
const Glide := preload("res://game/glide.gd")
const Flock := preload("res://game/flock.gd")
const Floater := preload("res://game/floater.gd")
const Gargoyle := preload("res://game/gargoyle.gd")
const Downpour := preload("res://game/downpour.gd")
const Bits := preload("res://game/bits.gd")
const Lines := preload("res://game/lines.gd")
const Pointer := preload("res://game/pointer.gd")
const Blaze := preload("res://game/blaze.gd")
const Gush := preload("res://game/gush.gd")
const Clots := preload("res://game/clots.gd")
const Brass := preload("res://game/brass.gd")
const Rites := preload("res://game/rites.gd")
const Bowels := preload("res://game/bowels.gd")
const Rift := preload("res://game/rift.gd")
const Glint := preload("res://game/glint.gd")
const Vents := preload("res://game/vents.gd")
const Shell := preload("res://game/shell.gd")
const Rig := preload("res://game/rig.gd")
const Goals := preload("res://game/goals.gd")
const Job := preload("res://game/job.gd")
const Jobs := preload("res://game/jobs.gd")
const Shock := preload("res://game/shock.gd")
const Rest := preload("res://game/rest.gd")
const Heap := preload("res://game/heap.gd")
const Carrier := preload("res://game/carrier.gd")
const Loose := preload("res://game/loose.gd")
const Hose := preload("res://game/hose.gd")
const Lean := preload("res://game/lean.gd")
const Crane := preload("res://game/crane.gd")
const Mast := preload("res://game/mast.gd")
const Slab := preload("res://game/slab.gd")
const Train := preload("res://game/train.gd")
const Lift := preload("res://game/lift.gd")
const Net := preload("res://game/net.gd")
const Coop := preload("res://game/coop.gd")
const Mason := preload("res://game/mason.gd")
const Memory := preload("res://game/memory.gd")
const Haunt := preload("res://game/haunt.gd")
const Debt := preload("res://game/debt.gd")
const Stage := preload("res://game/stage.gd")
const Astray := preload("res://game/astray.gd")
const Rush := preload("res://game/rush.gd")
const Collapse := preload("res://game/collapse.gd")
const Toll := preload("res://game/toll.gd")
const Pools := preload("res://game/pools.gd")
const Bounce := preload("res://game/bounce.gd")
const Reflections := preload("res://game/reflections.gd")
const Holes := preload("res://game/holes.gd")
const Clings := preload("res://game/clings.gd")
const Horde := preload("res://game/horde.gd")
const FreeFall := preload("res://game/freefall.gd")
const Album := preload("res://game/album.gd")
const Arrival := preload("res://game/arrival.gd")
const Epitaph := preload("res://game/epitaph.gd")
const Nails := preload("res://game/nails.gd")
const Warmup := preload("res://game/warmup.gd")
const Sounds := preload("res://game/sounds.gd")
const Voices := preload("res://game/voices.gd")
const Noises := preload("res://game/noise.gd")
const Builder := preload("res://game/builder.gd")
const Stains := preload("res://game/stains.gd")
const Breaks := preload("res://game/breaks.gd")
const Yard := preload("res://game/yard.gd")
const Ways := preload("res://game/ways.gd")
const Feud := preload("res://game/feud.gd")
const Wounds := preload("res://game/wounds.gd")
const Deaths := preload("res://game/deaths.gd")
const Trials := preload("res://game/trials.gd")
const Digger := preload("res://game/digger.gd")
const Ropes := preload("res://game/ropes.gd")
const Diary := preload("res://game/diary.gd")
const Bets := preload("res://game/bets.gd")
const Studio := preload("res://game/studio.gd")

const COLS := 18 # that every floor has, around the stairs. Floors.area has the real size.
const ROWS := 16
# Floors take turns between two stairways, so the stairs the player leaves by are never the stairs the player came up.
# "up" is the z direction the stairs climb in.
const STAIRS := [{cells = Rect2i(2, 5, 2, 6), up = -1}, {cells = Rect2i(14, 5, 2, 6), up = 1}]
const CELL := 2.0
const WALL_H := 4.0
const CRATE_H := 1.2
const PARAPET_H := 1.2
const PARAPET_W := 0.6
const KERB_H := 0.35
const FLOOR_H := 6.0
const AWE := 4.0 # seconds you've stood again after a KABOOM before the next floor comes down
const SLAB_H := 0.5
const STEPS := 20
const STEP_H := 0.12
const BUILD_TIME := 1.4 # for the next floor to drop in
const DEAR := 8.0 # see half_full
const SEAL_TIME := 1.8 # for the stairs to rise and close the hole behind you
const HEAL := 35
const BOSS_EVERY := 5 # floors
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
const BLOOD := Color("a00a0a")
const MOONLIGHT := 0.8 # dark enough that you go from lamp to lamp
const GLIDES := PHYSICS_INTERPOLATION_MODE_ON # for `physics_interpolation_mode` of whatever moves in steps: the engine shows the thing on the way from one step to the next. All else in the game stays off (arena.tscn)
const SEEN := 1 << 8 # the render layer of everybody who wants to kill you, and of what you hold (sheen in player.gd)
const SOOT := Color(0.075, 0.065, 0.058, 0.5)

static var best := 0

var tower_seed := 0 # which tower this is; 0 picks one

var game := Node3D.new() # everything that stops when paused
var coop: Coop # the others, if you don't play alone
var haunt: Haunt # a friend with a phone who is the tower, once the player has invited a friend
var quiet := false # what's happening now is a friend's doing: the player has seen the event before, and the event pays the player nothing
var apart := false # what shows now is also worked out by every friend's game, so friends aren't told
var player: Player
var hud: Hud
var grid := AStarGrid2D.new()
var dear := {} # cells that are half full, and how many times as long as an empty cell the way there seems
var spawns: Array[Vector3] = []
var map := {} # the floor being fought on (floors.gd)
var area := Rect2i(0, 0, COLS, ROWS) # and which cells the floor covers
var ways := Ways.new(self) # where things and enemies can go
var level: Node3D # the floor being fought on
var shell: Shell # what makes the floor the inside of a building, or null
var bowels: Bowels # what lives in a floor of flesh, or null
var rift: Rift # what splits this floor in two, or null
var job: Job # the objective of this floor (jobs.gd), or null
var goal: Goals # what this floor wants from you besides killing everybody, or null
var rig: Rig # what makes the floor an oil rig, or null
var hose := Hose.new() # on the walls of indoor floors
var loose := Loose.new() # what lies about and can be thrown
var glint := Glint.new(self) # the light that runs over whatever the player can take from the floor
var carriers := Carrier.new() # which enemies bring an item, and which brought items lie about
var crane: Crane # the crane that the floor hangs from, or null
var lift: Lift # the lift beside the broken stairs, or null
var train: Train # the night train that goes through the floor, or null
var slab: Slab # the next floor that hangs over this one as a weapon, or null
var mast: Node3D # and the crane's mast, from the floor before to the floor after the crane floor, or null
var lean := Lean.new(self) # how far the floor leans, and which way
var rest: Rest # what becomes of everything you shoot off
var cover := 0.0 # 1 when there's a ceiling over you
var gloom := 0.0 # 1 on a floor the player has come back to, with the floor's lamps out
var dry := 0.0 # and 1 when nothing falls on you, also because the next floor hangs over you
var next: Node3D # the floor above, only once this one is cleared
var upper := {} # what stands in for this floor while something breaks up there (up_there), or nothing
var upper_is := "" # which floor that is
var broken_up := {} # the same key: what is broken on a next floor that the player went away from (keeps_upper)
var up_due: Array[Callable] = [] # what friends broke up there before that floor was in place here
var leaving: Node3D # the floor the player has just come up from, until the stairs have closed behind the player
var sealing: Tween # and how the stairs rise
var relic: Goals # what this floor once wanted from the player, if the player has come back to this floor
var vigil: Memory.Vigil # the fight on a floor you've come back to in the dark, or null
var toll: Toll # a dead boss's bell, by the stairs
var collapse: Collapse # the way down, once a player has rung the bell
var mason := Mason.new(self) # builds the floors
var builder := Builder.new(self) # and what stands on the floors
var memory := Memory.new(self) # what the player left on the floors the player has been to
var steps: Array[MeshInstance3D] = [] # of the stairs up to the next floor, bottom first
var sounds := Sounds.new(self) # who hears what
var voices: Voices # friends who talk
var noise := Noises.new(self) # what enemies hear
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
var heard := {} # sound: when the sound last started
# When a sound moves, Godot 4.8 frees the sound's old volumes two frames later, and the mixer on the other thread may still be reading the old volumes (`_mix_step`): on a computer with all
# cores busy the mixer may rest for that long, and then the game crashes. Once a frame the game waits until the mixer is between two rounds, so that nobody has old volumes any more. Not on the Mac:
# the system there never lets the mixer rest, and the mixer would leave out a round instead of waiting.
static var mixer_rests := OS.get_name() != "macOS"
var lights_out := false # the tower swallowed the city, but you can still hear your attackers
var wave := 0
var score := 0 # only goes up
var cash := 0 # the same points, to spend
var boss: Enemy
var boss_due := false
var shop: Shop # the one you're standing at
var yard := Yard.new(self) # coffins and stands by the stairs, once the floor is cleared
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
var brick := Paint.wall("brick", Color("4a443f"))
var dirt := Paint.thing("worn", Color("3a2818"))
var mud := Paint.thing("worn", Color("261a10"))
var planks := Paint.thing("timber", Color("3d2a1a"))
var bone := Paint.thing("worn", Color("c9bd9a"))
var slate := Paint.wall("rock", Color("2e3338"))
var blood := matte(Color("3d0808"))
var pit := matte(Color("0a0705"))
var amber := glow(Color("ffb040"))
var stains := Stains.new(self) # blood and soot on whatever isn't the floor
var pools := Pools.new(self) # the blood on this floor
var bounce := Bounce.new(self) # the light that bounces there
var reflections := Reflections.new(self) # what puddles reflect
var breaks := Breaks.new(self) # what flies apart
var holes := Holes.new(self) # what is gone from the walls
var clings := Clings.new(self) # and what goes with the walls
var blaze := Blaze.new() # and what burns
var horde := Horde.new() # thousands of zombies on the outside of the tower
var freefall := FreeFall.new(self) # the floor that breaks away once in a run
var album := Album.new() # photographs of the best moments, for the player's grave
var arrival: Arrival # the helicopter that brings the player to the roof, or null
var wants_arrival := false # the player has asked for the helicopter in the console
var playing := false # not paused
var moonlight: DirectionalLight3D # and lightning. A second sun would mean compiling every shader again, in the middle of a fight
var loaded := false # the first picture is there
static var veil: CanvasLayer # what's over the picture while the next game is built (start_over)
var moonlit: Material # what the moon is made of
var moon := MeshInstance3D.new()
var lines := Lines.new(self) # how many the 3D view is drawn with
var later: Array[Array] = [] # heavy work that can wait a frame or two: [whose, function, what with]
var torn_at := -1 # the step in which the last body came apart (wounds.gd)
var settling := Vector2i(-1, 0) # the step, and how many microseconds hit body parts have taken in that step (wounds.gd)
var bits := Bits.new() # blood, sparks and the like
var gush := Gush.new() # and blood in one piece
var clots := Clots.new() # and the blocks of blood that land, stick and slide
var gushes := "" # how blood leaves the enemy who is hit just now (gush.gd): whatever hits the enemy says so
var brass := Brass.new() # empty shells
var shock := Shock.new() # current that has hold of everybody
var ropes := Ropes.new() # and what the player has tied together
var blade := Vector3.ZERO # and which way the shot or blade went, if the shot or blade cuts
var flock := Flock.new() # every crow
var debt := Debt.new() # the enemies the player threw off, who climb back up
var stage := Stage.new(self) # which part of a fight comes next
var worm := Worm.new() # which eats through the floors (worm.gd)
var studio: Studio # the TV studio with the dead audience, or null
var bets := Bets.new() # what the player has wagered on this floor
var soul := Soul.new() # a dead player who plays on inside an enemy (soul.gd)
var collector := Collector.new() # who comes when a player stays too long (collector.gd)
var digger: Digger # the gravedigger, while the gravedigger teaches
var astray := Astray.new(self) # and the last enemies, if the player can't find the last enemies
var need_mouse := true # the test turns this off
static var goes_on := false # the next game starts at once, without the menu,
var climbs_again := false # and as soon as this game has loaded, so that the helicopter comes

func _ready() -> void:
	Warmup.hides(self)
	Sfx.start()
	Epitaph.begins()
	Nails.begins(self)
	process_mode = PROCESS_MODE_ALWAYS
	climbs_again = goes_on and need_mouse and not Net.us and not Trials.goes() and not Arrival.off and not option("cmd") and not option("seed")
	playing = goes_on and not climbs_again # after dying and starting again
	goes_on = false
	if Net.us and Net.us.tower: # everybody started again
		tower_seed = Net.us.tower
	if tower_seed == 0:
		tower_seed = pick_seed()
	game.process_mode = PROCESS_MODE_PAUSABLE
	game.child_exiting_tree.connect(uncount)
	get_tree().node_added.connect(stop_at_walls)
	add_child(game)
	game.add_child(Glide.new())
	add_child(mason)
	build_lighting()
	player = Player.new()
	player.arena = self
	bleeds.arena = self
	city.setup(self, moon_way)
	add_child(city)
	add_child(reflections)
	mist.arena = self
	game.add_child(mist)
	flutter.arena = self
	game.add_child(flutter)
	blaze.arena = self
	game.add_child(blaze)
	horde.arena = self
	game.add_child(horde)
	game.add_child(freefall)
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
	ropes.arena = self
	game.add_child(ropes)
	flock.arena = self
	game.add_child(flock)
	debt.arena = self
	game.add_child(debt)
	worm.arena = self
	game.add_child(worm)
	collector.arena = self
	game.add_child(collector)
	soul.arena = self
	game.add_child(soul)
	carriers.arena = self
	game.add_child(carriers)
	loose.arena = self
	game.add_child(loose)
	hose.arena = self
	game.add_child(hose)
	rush.arena = self
	game.add_child(rush)
	bets.arena = self
	game.add_child(bets)
	album.arena = self
	game.add_child(album)
	game.add_child(stains.splats)
	rest = Rest.new(self)
	rest.smears.material_override = stains.splats.material_override
	game.add_child(rest)
	Sfx.vacuum()
	Sfx.muffle(0.0)
	game.add_child(sounds.ambience)
	game.add_child(sounds.rain)
	Floors.picked.clear()
	level = build_floor(1)
	use_map(1)
	settle_in(1)
	game.add_child(player)
	hud = Hud.new()
	hud.console.arena = self
	add_child(hud)
	get_window().size_changed.connect(lines.resized)
	lines.resized()
	if Nails.kit and not Trials.helps():
		Nails.packs(self)
	if need_mouse:
		Pointer.goes_with(get_window())
	Bodies.Giants.make_all() # the biggest first
	Bodies.make_all(Enemy.KINDS.keys() + ["gargoyle_raw"] + Bodies.GUISES)
	add_child(Warmup.new(self))
	add_child(Diary.new(self))
	voices = Voices.new(self)
	add_child(voices)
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
	if Net.us or not hud.trials:
		Trials.now = -1
	if Net.us:
		Trials.Lessons.now = -1
	hud.console.does(Trials.runs())
	for line in option("cmd").split(";") if not Trials.goes() else []: # film.mjs puts the call of the scene in front of this line
		if line:
			print(hud.console.run(line))

# Gravescraper -- --seed=123456 on the command line, or any tower.
func pick_seed() -> int:
	if Trials.helps():
		return Trials.where()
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
	Guns.coming.clear() # what the other thread hasn't finished never comes any more

# A shot of a machine ends in a wall: the shot does what a shot from the player's hands does. chain: whether the shot may also wear down a chain of the crane.
# Only what the player aims may do that, or a stray shot of a drone drops a corner of the floor. wall: how much harder than a gun's bullet the shot is on walls.
func hits_wall(shot: Dictionary, damage: float, dir: Vector3, chain := false, wall := 1.0) -> void:
	if worm.shot(shot.what, shot.end, damage, dir):
		return
	holes.bullet(shot.end + dir * 0.04, Holes.bite(damage) * wall, dir)
	wears(shot, {damage = damage}, dir)
	if chain:
		wears_down(shot.what, shot.end, damage)

# What the player aims or strikes has met something that wears down: a chain of the crane, a lock of the slab, a gas pipe on the bridge.
func wears_down(what: Object, at: Vector3, damage: float) -> void:
	if job and not job.done and not quiet:
		job.met(what, at, damage)
	if studio and studio.live and not quiet:
		studio.live.shot(at)
	if slab:
		slab.shot(what, at, damage)
	if crane:
		crane.shot(what, at, damage)
	elif goal and goal.bridge:
		goal.bridge.shot(what, at, damage)

# The same for an explosion or a blow of so much of an explosion.
func shakes(at: Vector3, reach: float, share := 1.0) -> void:
	if studio and studio.live:
		studio.live.blasted(at, reach)
	if job and not job.done and not quiet:
		job.shock(at, reach, share)
	if slab:
		slab.shock(at, reach, share)
	if crane:
		crane.shock(at, reach, share)
	elif goal and goal.bridge:
		goal.bridge.shock(at, reach, share)

# --- The floor over the player, while the player climbs (issue 57) ---

# Whether the next floor is in place over the player, so that things may break up there.
func is_up() -> bool:
	var site := Mason.site_of(next)
	if not site or not site.solid or not site.rests:
		return false
	if upper.get("level") != next:
		keeps_upper()
		upper_is = "%d %s" % [wave + 1, Floors.twist_of(wave + 1)]
		var around := AStarGrid2D.new()
		around.region = Floors.area(tower_seed, wave + 1)
		around.update()
		upper = {level = next, map = site.map, grid = around, area = around.region, wave = wave + 1, shell = next.get_node_or_null("shell"), bowels = next.get_node_or_null("bowels"), rig = next.get_node_or_null("rig"), crane = next.get_node_or_null("crane"), goal = null,
			holes = Holes.new(self), clings = Clings.new(self)}
		up_there("holes", "moves_in")
		if upper_is in broken_up:
			up_there("holes", "breaks_again", [broken_up[upper_is]])
	return true

# The player falls down, or takes the other floor, without having been on the next floor. What the player broke up there from the stairs is still broken when that floor comes back.
func keeps_upper() -> void:
	if upper and is_instance_valid(upper.level):
		broken_up[upper_is] = up_there("holes", "all_broken")
	upper = {}

func upstairs(at: Vector3) -> bool:
	return next != null and next.is_inside_tree() and at.y > next.global_position.y - SLAB_H and is_up()

# Everything that breaks knows only the floor that the player is on. So for one call the next floor takes the place of this floor. Nothing in that call may wait for anything.
# part: a variable of this script, or "" for this script. Ask is_up() first.
func up_there(part: String, what: String, args := []) -> Variant:
	var here := {next = next}
	for key: String in upper:
		here[key] = get(key)
		set(key, upper[key])
	next = null
	var on: Object = get(part) if part else self
	var out: Variant = on.callv(what, args) if on else null
	for key: String in here:
		set(key, here[key])
	return out

# The same for what a friend broke on floor n: on this floor, on the next one, or on the next one as soon as that floor is in place.
func on_floor(n: int, part: String, what: String, args: Array) -> void:
	if n == wave:
		if not part or get(part):
			(get(part) if part else self).callv(what, args)
	elif next and n == wave + 1:
		if is_up():
			up_there(part, what, args)
		else:
			up_due.append(on_floor.bind(n, part, what, args))

func step_walls() -> void:
	if up_due and is_up():
		var all := up_due.duplicate()
		up_due.clear()
		for did: Callable in all:
			untold(did)
	holes.step()
	clings.step()
	if coop and not coop.waiting and Engine.get_physics_frames() % 20 == 0:
		holes.agrees()
		if next and is_up():
			up_there("holes", "agrees")

# Something flies from here to there, and the glass in between breaks.
func pierce(from: Vector3, to: Vector3) -> void:
	if shell:
		shell.pierce(from, to)
	if next and next.is_inside_tree() and maxf(from.y, to.y) > next.global_position.y and is_up():
		up_there("shell", "pierce", [from, to])

# The same for the ceiling.
func burst_through(from: Vector3, to: Vector3) -> void:
	if shell:
		shell.burst_through(from, to)
	if next and next.is_inside_tree() and maxf(from.y, to.y) > next.global_position.y and is_up():
		up_there("shell", "burst_through", [from, to])

# What a shot does to a ceiling or a door where the shot ended.
func wears(shot: Dictionary, s: Dictionary, dir: Vector3) -> void:
	if upstairs(shot.end):
		up_there("shell", "shot", [shot, s, dir])
	elif shell:
		shell.shot(shot, s, dir)

# --- Level ---

# The stairs leading up from a floor.
static func stairs_of(floor_number: int) -> Dictionary:
	return STAIRS[(floor_number - 1) & 1]

static func floor_y(floor_number: int) -> float:
	return (floor_number - 1) * FLOOR_H

# In front of the first step of the stairs up from this floor, or before the lift, at head height.
func stairs_foot() -> Vector3:
	if lift and lift.is_way():
		return lift.at(lift.MOUTH + Vector3(-1, 1.6, 0))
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

# Also beyond the edge of the floor, unlike `cell_of`.
static func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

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
	grid.fill_weight_scale_region(grid.region, 1)
	dear.clear()
	spawns.clear()
	for at: Vector2i in map:
		if map[at] in "#c /":
			grid.set_point_solid(at)
		elif map[at] == "S":
			spawns.append(cell_center(at.x, at.y) + Vector3.UP * floor_y(floor_number))

func is_roof(p: Vector3) -> bool:
	return map.get(cell_at(p), " ") != " " or rig != null and rig.holds(p)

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
static func ground_plan(tower: int, floor_number: int) -> Array:
	return pieces(Floors.generate(tower, floor_number), ".#cPSHD/T", 99).map(func(r: Rect2i) -> Rect2: return Rect2(r.position * CELL, r.size * CELL))

# The whole of a floor that the player can stand on, at once. During play, ask the mason instead: build_floor makes a frame late.
func build_floor(floor_number: int) -> Node3D:
	var site := mason.ask(floor_number)
	site.finish(not loaded) # nobody is looking yet
	return site.root

# A crate breaks into the boxes the crate was made of, leaves the way open, and drops whatever was on the crate.
func smash(at: Vector2i, way: Vector3) -> void:
	if map.get(at) != "c":
		return
	if coop and not quiet:
		coop.net.tell("smash", [wave, at, way])
	only_here(breaks.break_crate.bind(at, way))

# Whether everything up there is wet, and everybody.
func rains_on(floor_number: int) -> bool:
	return Floors.theme(tower_seed, floor_number).shell != "inside" and Floors.weather(tower_seed, floor_number) in ["rain", "storm"]

# Earth thrown up by something underneath.
func dig(at: Vector3, power: float) -> void:
	for big: bool in [false, true]:
		var p := burst(at, Color("2f2015") if not crane and not bowels else Color("5a3420"), int(power * (10 if big else 26)), 0.11 if big else 0.056)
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

const CRISP := 0.5 # how wide the soft edge of a shadow is. The engine's usual 1 is a grey seam, and without any the dots of the shadow's picture stick out like teeth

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
	lamp.shadow_caster_mask &= ~Flock.ALOFT
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20.0 if small and not window else 45.0 # colours on the floor of a church went out 13 m from the player, in plain view (the user, 2026-12-30)
	lamp.distance_fade_shadow = 7.0 if window else 4.0 if small else 11.0 # thirty small lights with shadows took half of the chip's time in the cleared club, and nobody saw the shadows that far off (#58)
	lamp.distance_fade_length = 2.0 if small and not window else 5.0
	var shadows: int = lines.Settings.now.shadows
	if shadows == 1:
		lamp.distance_fade_shadow *= 0.6
	lamp.shadow_blur = CRISP
	lamp.shadow_enabled = shadows > 0 and (lamp.omni_range if lamp is OmniLight3D else lamp.spot_range) > 4.5

func build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1412")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa898")
	env.ambient_light_energy = 0.6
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
	moonlight.shadow_blur = CRISP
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

# --- Game loop ---

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_QUOTELEFT and not hud.asks(): # the player may be typing what is wrong
		hud.console.toggle()
	elif event.keycode == KEY_ESCAPE and need_mouse and loaded and not over:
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
	elif need_mouse and loaded: # a click while the first picture is still black took the player up before the helicopter could come
		playing = true

# Everything is built and drawn once again, for a second or so. Until then you see the last picture there was. The change waits for the end of the frame, because
# the engine takes this game out of the tree at once, and the code that called still wants the tree: after a click on JOIN every release app crashed there (0.2.0).
func start_over() -> void:
	Nails.ends(self) # also a climb that the player leaves for a friend's tower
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
	get_tree().reload_current_scene.call_deferred()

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

# The engine hangs when other threads still make sounds, up to three seconds after the start, or prepare shaders (`line_ends`). And a router that is slow to close the door gets two seconds.
# The last step of the engine sometimes hangs for good, too: no window any more, and the Dock said "Running in Background" until the user forced the game to quit
# (2026-12-29). So a Mac ends the process at once, because everything is saved by then. On other systems the engine keeps finished shaders only in that last step, and gets ten seconds.
func quit() -> void:
	Nails.ends(self) # a player who leaves in the middle of a climb gets the nails so far
	if coop:
		coop.end()
	var from := Time.get_ticks_msec()
	while (not Net.Meet.Post.is_gone() or not Net.Host.Door.shut()) and Time.get_ticks_msec() - from < 2000:
		await get_tree().process_frame
	var me := OS.get_process_id()
	if DisplayServer.get_name() != "headless":
		if OS.get_name() == "macOS":
			Diary.ends()
			OS.kill(me)
		elif OS.get_name() == "Windows":
			OS.create_process("cmd.exe", ["/c", "ping -n 11 127.0.0.1 >nul & taskkill /f /fi \"PID eq %d\" /fi \"IMAGENAME eq Gravescraper*\"" % me])
		else:
			OS.create_process("sh", ["-c", "sleep 10; kill -9 %d" % me])
	while Sfx.started and (Sfx.all.is_empty() or Sfx.pending > 0):
		await get_tree().process_frame
	await Gore.line_ends(get_tree())
	Diary.ends()
	get_tree().quit()

func _process(delta: float) -> void:
	if mixer_rests:
		AudioServer.lock()
		AudioServer.unlock()
	Gore.deliver(1200)
	Laid.goes_on()
	lines.step()
	Net.Meet.Post.is_gone()
	if yard.market:
		yard.set_up_stand()
	var paused := need_mouse and not playing
	if (paused or over) and (sounds.tension or sounds.city_power):
		sounds.still_tower()
		sounds.still_city()
	var gathers: bool = hud.grave != null and hud.grave.lobby != null and hud.grave.lobby.is_here() # the world goes on for friends who wait for each other
	var free := paused or hud.asks() or over and hud.grave != null and hud.grave.is_ready() # a dead player can use everything in the grave, too
	free = free and not (gathers and hud.grave.lobby.looks_about() and not hud.asks() and not hud.console.visible)
	if need_mouse and has_mouse() == free:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED
	var busy: bool = paused or hud.console.visible or hud.asks()
	if coop:
		coop.run(delta, busy)
	if haunt:
		haunt.run(delta)
	player.listen(not busy)
	get_tree().paused = not gathers if busy and (not coop or coop.alone()) else coop != null and coop.frozen() # nobody stops the game for the others
	if need_mouse:
		hud.settings.rests()
	lean.show(delta)
	hud.refresh(self, paused)
	if over: # what being badly hurt did to your eyes and ears is over too, or you'd see your grave like that (the user)
		over_time += delta
		if over_time > 1.0:
			rush.fade(delta)
			faint = move_toward(faint, 0, delta * 1.2)
			cover = move_toward(cover, 0, delta * 2)
			gloom = move_toward(gloom, 0, delta * 2)
			sounds.drain()

func _physics_process(delta: float) -> void:
	if get_tree().paused or over:
		return
	pools.step(delta)
	bounce.step(delta)
	reflections.step(delta)
	step_walls()
	if next and is_up():
		up_there("", "step_walls")
	blaze.step(delta)
	noise.step(delta)
	if coop:
		coop.step(delta)
	for p in get_tree().get_nodes_in_group("pickups"):
		p.rotate_y(delta * 2)
		if player.health < player.max_health and not player.down and p.global_position.distance_to(player.position + Vector3.UP * 0.8) < 1.3:
			p.queue_free()
			player.health = mini(player.health + HEAL, player.max_health)
			play("heal")
			hud.did("medkit")
	if player.position.y < level.position.y - FLOOR_H * 2 and not player.dragged and not player.wings.flew and not (arrival and arrival.carries()): # nobody should ever get there but on wings, and the fall would never end
		if not player.suit and not collapse and not player.edge.how and not is_roof(player.position): # over the fence from the top of a wall: that is a fall like any other
			player.wings.falls_off()
		else:
			player.position = by_stairs(0, 1.5) + Vector3.UP * (level.position.y + 0.05) # the iron coffin goes along with you
			player.velocity = Vector3.ZERO
			play("recovered")
	awe -= delta
	if awe > 0 and player.fall.helpless() and not player.down:
		awe = maxf(awe, AWE)
	lean.step(delta)
	stains.stain()
	catch_up()
	sounds.listen(delta)
	shop = null
	var nearest := INF
	for s: Shop in get_tree().get_nodes_in_group("shops"):
		var far := s.before_you()
		if far < nearest:
			nearest = far
			shop = s
	player.grabs.step(delta)
	glint.step(delta)
	if collapse or freefall.how or lift and lift.rides(): # nobody comes any more, and nothing is ever cleared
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
	if arrival and arrival.holds(): # the players are still on the way up
		return
	if hud.grave and hud.grave.lobby and hud.grave.lobby.is_here(): # or gather in the cemetery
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
	elif alive == 0 and not boss_fights() and not is_awed() and (not goal or goal.lets_go()) and (not job or job.lets_go()) and not rest.unfinished() and player.last.how != "falls": # the last one may have gone over with you
		if wave == 0:
			start_wave() # only the first wave; the other waves start when the player reaches the next floor
			if Digger.wanted(self):
				level.add_child(Digger.new(self))
		elif not get_tree().get_node_count_in_group("bowing"): # a boss dies slowly
			floor_cleared() # the last one died in this very step

# Whether the player leaves the grave on the rope of a helicopter: always (the user), but not when the command line has asked for something else. A friend
# who comes while the others are on the way already just appears on the roof. told: how far the scene is on a friend's machine.
func arrives(told := Arrival.NOWHERE) -> bool:
	if arrival:
		return arrival.stage != "" or arrival.t < Arrival.DROPS
	if told == Arrival.NOWHERE and not wants_arrival and (wave > 0 or Arrival.off or not loaded or collapse or hud.grave and hud.grave.still() or option("cmd") or option("seed") or coop and coop.waiting):
		return false
	wants_arrival = false
	arrival = Arrival.new(self)
	arrival.t = maxf(told, -Arrival.LETTERS)
	game.add_child(arrival)
	if coop and not quiet:
		coop.net.tell("arrive", [arrival.t])
	return arrival.t < Arrival.DROPS

# How many come on a floor. Fewer than that make no tides.
static func usual(n: int) -> int:
	return maxi(4 + n * 3, 13 + n)

func start_wave() -> void:
	wave += 1
	if wave >= Horde.FROM - 2:
		Horde.prepare()
	to_spawn = usual(wave) * {crowd = 3, march = 4}.get(twist(), 2) / 2
	if lift and lift.is_way(): # the others wait beside the way up
		to_spawn = to_spawn * 2 / 3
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
	if goal or job:
		player.last.goes_on()
	hud.announce("FLOOR %d\n%s" % [wave, goal.title() if goal else Floors.theme(tower_seed, wave).name if bowels else "%s\n%s" % [Floors.NAMES.railway, Floors.TWISTS[twist()].name] if train and twist() else "THE NEXT FLOOR HANGS ON CHAINS" if slab else Floors.TWISTS[twist()].name if twist() else Floors.NAMES.railway if train else "THE BLACK FORGE IS OUT THERE" if Floors.has_press(wave) and wave <= Floors.PRESSES else Floors.theme(tower_seed, wave).name] + ("\n%s" % Jobs.ALL[job.key][2] if job and not job.done else ""), true)
	danger.quiet = 0
	danger.knock = 0 if boss_due else 1.3

# All that a floor has from the floor's first second on: weather, bell, lamps that go out, enemies who bring items. A friend who comes in the
# middle of a floor gets the same, and is told after that how far each part is (`state` and `hear_state` in coop.gd). So anything new
# that begins with a floor belongs in `given`, and if the new part changes during play, in `state` and `hear_state` too.
func given() -> void:
	Nails.since = Nails.since if Nails.since else wave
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
	if job and not job.old:
		job.begins()
	if crane:
		crane.begin()
	Slab.comes(self)
	Mast.looks_ahead(self)
	debt.begin()
	worm.begin()
	collector.begin()

# Whether the fight is over. On the floor that hangs from a crane the fight is over a while before there's another floor over the player, and on a floor the player fell
# to, the stairs may be there while the enemies aren't done with the player yet (last.gd).
func is_cleared() -> bool:
	return collapse != null or (next != null or crane != null and crane.is_home()) and (not is_dark() or alive == 0 and not (vigil and vigil.busy()))

func floor_cleared() -> void:
	if next or collapse or freefall.how or lift and lift.rides(): # the last enemy aboard dies long before the lift is up
		return
	if crane and not crane.is_down(): # the crane floor has to be put back on the tower first, and then floor_cleared comes again
		crane.home()
		return
	if slab and not slab.lets_go(): # the next floor is on the way down as a weapon, and then floor_cleared comes again
		return
	if rift and not rift.lets_go(): # the halves come together first, or half of the floor has no stairs, and then floor_cleared comes again
		return
	if rig and rig.derrick and not rig.derrick.is_down(): # the next floor would come down right through the derrick (the user), so the derrick falls first, and then floor_cleared comes again
		if goal: # nobody comes any more
			goal.finish(true)
		rig.derrick.clears = true
		rig.derrick.blows(true)
		return
	if goal and goal.bridge and not goal.bridge.is_down(): # the same for the tower next door
		goal.bridge.clears = true
		return
	if goal:
		goal.finish(true)
	if job:
		job.finish(true)
	var called := rush.finish()
	if coop and coop.leads():
		coop.net.tell("clear", [wave, called, Floors.opened()])
	if player.last.gone:
		soul.climbs_out(player.max_health / 2)
	if player.down:
		player.get_up(player.max_health / 2)
	var before: bool = player.last.settled.has(wave) # and the player fell from the floor afterwards
	if wave % BOSS_EVERY == 0 and not before:
		player.last.pays_off()
	var machine := press_stand()
	if machine:
		machine.close_down()
	lower_next()
	var fell := slab != null and slab.is_down() # the next floor lies on this one already
	if fell:
		slab.builds_steps()
	else:
		rush.above.begin()
		builder.build_stairs()
	if is_dark(): # you've had what this floor has to give: only the way up again, or falling would be the best way to get rich
		danger.clear(self)
		play("settling", player.position + Vector3.UP * FLOOR_H)
		hud.announce("DEAD AGAIN\nGo back up")
		return
	if before:
		danger.clear(self)
		play("rumble")
		hud.announce("FLOOR %d\nas you left the floor" % wave)
		get_tree().create_timer(0.08, false).timeout.connect(yard.open_market.bind(player.last.settled[wave]))
		return
	player.last.settled[wave] = 0
	for g in player.guns: # later floors may not sell this gun
		g.reserve = mini(g.reserve + g.stats.reserve / 2, g.stats.reserve)
	get_tree().create_timer(0.08, false).timeout.connect(yard.open_market) # the floor above was work enough for one frame
	hud.waiting.clear() # whatever still waits to be read is about the fight
	hud.announce(slab.tells() if fell else "%s\n%s" % ["FLOOR CLEARED" if not called else "THE BELL STILL SWINGS", ("Take a coffin" if not called else "Take one more coffin") + (", then take the lift" if lift and lift.is_way() else ", choose a floor, climb" if not Floors.one_way(wave + 1, tower_seed) else ", then climb")])
	danger.clear(self)
	play("rumble")
	# The weight settles overhead after the last gunshot dies away.
	var above := player.position + Vector3.UP * FLOOR_H + player.basis.x * randf_range(-3, 3)
	game.create_tween().bind_node(next).tween_callback(play.bind("strain", above, randf_range(0.72, 0.9), -11)).set_delay(BUILD_TIME) # the sound waits until the floor is there

# After a KABOOM the next floor waits until the player is standing again and some seconds more, so the player can feel all of the KABOOM (the user). Also while
# a warhead is still on the way.
func is_awed() -> bool:
	return awe > 0 or carriers.busy() or freefall.how != "" or player.holds.has("rodeo")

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

# Black Forge, if the machine is out there.
func press_stand() -> Shop:
	for s: Shop in get_tree().get_nodes_in_group("shops"):
		if s.press and s.get_parent() == level:
			return s
	return null

# Whether the next floor is over this place.
func is_under_next(p: Vector3) -> bool:
	if not next or p.y > next.position.y:
		return false
	var at := cell_at(p)
	return Floors.generate(tower_seed, wave + 1).get(at, " ") != " " and not stairs_of(wave).cells.has_point(at)

# The next floor comes down out of the sky.
func lower_next() -> void:
	if lift and lift.is_way(): # no floor comes down here, but the lift
		lift.wakes()
		next = Node3D.new() # so everybody knows that the floor is cleared
		next.name = "no_floor"
		next.position.y = floor_y(wave + 1) + 400
		next.hide()
		game.add_child(next)
		return
	if slab and slab.brings_next(): # the next floor has hung there all along
		return
	var site := mason.above(Floors.picked.get(wave + 1, {}))
	next = site.root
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
	if slab:
		slab.lets_go_of_next()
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
	player.rattle(0.7)
	mason.due = Mason.AHEAD # in case you change your mind again
	hud.announce("%s\n%s" % [Floors.NAMES[way.plan], Floors.TWISTS[way.twist].name] if way else Floors.NAMES.get(Floors.plan_of(tower_seed, wave + 1), "THE USUAL"))

# A place by the stairs you leave by: this far towards the middle of the floor, and this far out from the first step.
func by_stairs(aside: float, out: float) -> Vector3:
	var s := stairs_of(wave)
	var middle: float = s.cells.get_center().x * CELL
	return Vector3(middle + aside * signf(COLS * CELL / 2 - middle), 0, (s.cells.position.y if s.up > 0 else s.cells.end.y) * CELL - s.up * out)

func has(perk: String) -> bool:
	return perk in player.perks and not quiet

func reached_next() -> bool:
	# Clear of the hole, so the hole can be sealed without catching the player.
	var clear := not stairwell(wave).grow(0.5).has_point(Vector2(player.position.x, player.position.z))
	return clear and player.is_on_floor() and player.position.y > floor_y(wave + 1) - 0.1

func enter_next() -> void:
	hud.did("stairs")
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
	for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"): # what lay on the steps came up with the steps, and a brute's arm lay on a floor where nobody had died yet (the user)
		if not g.freeze:
			g.remove_from_group("gibs")
			g.remove_from_group("arms")
			g.collision_layer = 0
			g.collision_mask = 0
			g.sleeping = false
			get_tree().create_timer(3.0, false).timeout.connect(func() -> void:
				if is_instance_valid(g):
					g.queue_free())
	seal_hole()
	stains.clean_up(floor_y(wave + 1) - 0.1)
	brass.only(floor_y(wave + 1) - 0.1, floor_y(wave + 1) + 5.4)
	carriers.leave()
	level = next
	next = null
	mason.forget()
	yard.market.clear()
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
	yard.market.clear()
	use_map(wave)
	settle_in(wave)
	rush.elsewhere()
	city.raise_to(floor_y(wave), ground_plan(tower_seed, wave))
	city.turn_to(Floors.weather(tower_seed, wave) if not site.how.has("dark") else "mist")
	carriers.clear()
	carriers.came = carriers.came or site.how.has("dark") # nobody brings anything where you've been
	debt.begin()
	site.come()
	return was

# Which building the player is in. `wave` may still be the floor below: the wave only begins after this.
func settle_in(floor_number: int) -> void:
	if arrival:
		arrival.ends()
	if slab:
		slab.ends()
	if lift:
		lift.ends()
	pools.moves_in()
	bounce.moves_in(floor_number)
	var known: bool = upper.get("level") == level # the player has seen the floor from the stairs, and may have broken things there
	if known:
		holes = upper.holes
		clings = upper.clings
		broken_up.erase(upper_is) # from here on the floor's note has everything (memory.gd)
		upper = {}
	else:
		keeps_upper()
		holes.moves_in()
		clings.moves_in()
	up_due.clear()
	holes.looks()
	blaze.moves_in()
	horde.ends()
	freefall.moves_in()
	worm.stops()
	collector.stops()
	loose.moves_in()
	hose.moves_in()
	clots.moves_in()
	shell = level.get_node_or_null("shell")
	bowels = level.get_node_or_null("bowels")
	rift = level.get_node_or_null("rift")
	Rift.rests()
	rig = level.get_node_or_null("rig")
	goal = level.get_node_or_null("goal")
	job = level.get_node_or_null("job")
	train = level.get_node_or_null("train")
	relic = level.get_node_or_null("was_goal")
	studio = level.get_node_or_null("studio")
	vigil = null
	crane = level.get_node_or_null("crane")
	lean.reset()
	if rig:
		rig.let_down()
	level.remove_meta("noted")
	var site := Mason.site_of(level)
	if site and (site.note or known): # what was broken when you left, or broke while you climbed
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
	for stand: Shop in get_tree().get_nodes_in_group("shops"):
		if stand.get_parent() == level and stand.kind in ["box", "ammo", "pap"]:
			half_full(stand.position)
	for chain: Dictionary in crane.chains if crane else []: # and what each chain is fixed to
		half_full(chain.at)
	for wants: Goals in [goal, relic]:
		if wants:
			wants.block()
	if job:
		job.block()
	Lift.comes(self, floor_number)

# An obstacle stands on this floor that isn't on the map, so everybody who walks has to go round the obstacle.
func in_the_way(at: Vector3) -> void:
	grid.set_point_solid(cell_of(at))
	if rig:
		rig.close(cell_of(at))

# A stand against a wall leaves half of the cell free, but the way leads through the middle of the cell, into the front of the stand. So the way goes past the
# cell if there's room, and through the cell if there's none: a shut cell might cut the floor in two.
func half_full(at: Vector3) -> void:
	var cell := cell_of(at)
	dear[cell] = DEAR
	grid.set_point_weight_scale(cell, DEAR)
	if rig:
		rig.weigh(cell, DEAR)

# The stairs rise together to become the floor: the top step locks in first, the bottom one last.
func seal_hole() -> void:
	var hole := stairwell(wave)
	var ground := builder.ground_of(wave + 1)
	var lid := Node3D.new() # with a separate body for the lid, because adding to a body in use takes long
	next.add_child(lid)
	builder.slab(lid, hole, null) # solid at once, so nobody falls in while the steps rise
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
		Slab.sheds_frame(self)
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
	if lift: # before the floor is built, because on the way up the old floor's number belongs to the deck
		lift.ends()
	player.last.settled.erase(floor_number) # the floor begins anew
	player.last.owed.erase(floor_number)
	memory.leave()
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies") + get_tree().get_nodes_in_group("bowing"):
		e.free()
	rush.above.forget()
	alive = 0
	carriers.clear()
	stains.splat_count = 0
	stains.splats.multimesh.visible_instance_count = 0
	level.free()
	if next:
		next.free()
	next = null
	sealed()
	mason.forget()
	yard.market.clear()
	level = build_floor(floor_number)
	if floor_number > 1:
		builder.slab(level, stairwell(floor_number - 1), builder.ground_of(floor_number))
	use_map(floor_number)
	settle_in(floor_number)
	city.raise_to(floor_y(floor_number), ground_plan(tower_seed, floor_number))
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
	if lift:
		lift.ends()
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
		stains.splat_count = 0
		stains.splats.multimesh.visible_instance_count = 0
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
	stains.splat_count = 0
	stains.splats.multimesh.visible_instance_count = 0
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

# How many of a rare kind come as one.
func together(kind: String) -> int:
	return Crow.many(wave) if kind == "crow" else 2 if kind == "floater" else 1

const MAKES := {leech = Leech, crow = Crow, floater = Floater, gargoyle = Gargoyle, summoner = Rites, necromancer = Rites, climber = Climber, wheel = Wheel, heap = Heap, hurler = Hurler, tailor = Tailor, boss = Ram, brute = Brute} # everybody else is a plain Enemy
func make_enemy(kind: String) -> Enemy:
	var e: Enemy = MAKES.get(kind, Enemy).new()
	e.arena = self
	e.kind = kind
	e.ready.connect(show_in_the_dark.bind(e))
	return e

# An enemy only to look at: nobody can hit the enemy, and the enemy doesn't move alone.
func make_puppet(kind: String, on: Node3D, look := -1) -> Enemy:
	var e := make_enemy(kind)
	if look >= 0:
		e.look = look
	e.process_mode = PROCESS_MODE_DISABLED
	e.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	on.add_child(e)
	e.remove_from_group("enemies")
	e.hull.disabled = true
	e.rising = 0.0
	return e

# Whatever node is given, `sheen` in player.gd falls on the node, and on nothing else.
static func show_in_the_dark(model: Node) -> void:
	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		part.layers = part.layers & ~1 | SEEN # not the walls' layer, or what's burnt into the walls (burnt.gd) would lie on every enemy who walks by

# For the console: a brute who is there at once, or null.
func brings_brute(at: Vector3, facing: float, kind := "brute") -> Enemy:
	var before := get_tree().get_nodes_in_group("enemies")
	spawn_enemy(kind)
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e not in before and e.kind == kind:
			if e.parts.is_empty():
				e.unearth()
			e.vaults = Vector3.ZERO
			for b: RigidBody3D in e.parts: # an enemy who came in by a window tumbles already, and the parts would stay at the window and fall off the tower
				b.position += at - e.position
				b.linear_velocity = Vector3.ZERO
			e.position = at
			e.ground = at.y
			e.rotation.y = facing
			return e
	return null

# climbs: the edge over which this enemy has to come, {at, edge, legs} (`sends_up` in rush.gd).
func spawn_enemy(kind := "", climbs := {}, look := -1) -> Enemy:
	var legs: bool = climbs.get("legs", kind != "" or randf() >= LEGLESS or wave < 2)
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
	if kind == "runner" and twist() == "march":
		kind = "walker"
	var e := make_enemy(kind)
	if carries:
		e.look = Carrier.look_of(carries)
		e.brings = true
	elif look >= 0:
		e.look = look
	if kind in Enemy.BOSSES:
		boss = e
	var prey: int = 0 if not coop else coop.net.me if climbs else coop.next_prey()
	var near_to: Vector3 = coop.place_of(prey) if coop else player.position
	var way := climbs if climbs else rush.way_for(kind, legs, not coop or prey == coop.net.me) # with a tide
	e.position = (way.at if way else ways.pick_grave(near_to)) if kind not in Enemy.BOSSES else Boss.spot(self, near_to, -player.basis.z)
	game.add_child(e)
	var how: Variant = way.get("how") if way else shell.way_in(near_to) if shell and legs and wave > 0 and kind in Enemy.COMMON else null # not by the grave
	if not legs and not e.boss and kind not in RARE:
		Wounds.start_legless(e)
	if e == boss:
		player.last.hurts_boss(e)
	alive += 1
	var out_there: bool = player.ledge.out_there() and prey == (coop.net.me if coop else 0)
	var edge: Variant = way.get("edge") if way else ways.way_over(near_to, player.ledge.where().out if out_there else Vector3.ZERO) if not shell and not crane and not (lift and lift.rides()) and (not coop or prey == coop.net.me) and legs and (wave > 1 or out_there and wave) and kind in Enemy.COMMON and randf() < (0.6 if out_there else 0.28) else null
	if edge and not way and out_there and player.edge.hangs() and player.edge.high > 1 and randf() < 0.5: # right under your boots
		edge = player.edge.way_up()
	if edge:
		ways.gets_over(e, edge[0], edge[1])
		if ways.goes_down(edge[0], edge[1]) and (climbs or rift and rift.is_lip(edge[0], edge[1]) or out_there and e.vaults.dot(player.ledge.where().out) > 0.5):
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
	return e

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
	var fewer: bool = not coop and alive < there and get_tree().get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e.get("kind") != "crow" and not e.is_queued_for_deletion()).size() > alive # a flock counts as one
	missing = missing + delta if alive != there and (alive > there or alive < 0 or fewer) and timer < 100 and (not coop or coop.leads()) else 0.0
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

# A floor never counts as cleared while the floor's boss lives, whatever the count says (the user, 2026-12-31: FLOOR CLEARED in the middle of the fight with the Climber).
func boss_fights() -> bool:
	if not is_instance_valid(boss) or not boss.is_in_group("enemies") or boss.health <= 0:
		return false
	if not coop:
		print("nobody counted, and the boss is there")
		alive = maxi(alive, 1)
	return true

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
	if carriers.double > 0: # a golden skull (gold.gd)
		points *= 2
	var got := roundi(points * (1.5 if has("goods") else 1.0) * (minf(float(RICH) / maxi(wave, 1), 1) if not promised else 1.0))
	if not next and (twist() == "charity" or wave == 1 and Nails.worn == "bearer"):
		got = 0
	cash += got
	made += got
	score += points
	if not Trials.helps(): # what the console gave the player for a try is no record
		best = maxi(best, score)

# What an enemy pays, if this floor still pays for enemies (goals.gd). If not, the money turns to dust before the player's eyes.
func pay(e: Enemy, points: int) -> void:
	if not goal or goal.pays(e):
		earn(per_head(points))
	elif points and not quiet:
		hud.crumbles(per_head(points))

func enemy_died(e: Enemy) -> void:
	alive -= 1
	rest.died(e)
	rush.died(e)
	album.died(e)
	if coop:
		coop.gone(e)
	if has("rob"):
		player.shots.rob()
	if not quiet:
		player.knacks.killed()
		if not city.kaboom.sweeping() and Time.get_ticks_msec() - heard.get("knell", -1000) > 100:
			play("knell", null, 0.73 if e.boss else 1.0)
		player.smith.killed(e)
		bets.died(e)
		if studio and studio.live:
			studio.live.died(e)
		Epitaph.kills(self, e)
	var bodies := get_tree().get_nodes_in_group("bodies")
	if bodies.size() > (BODIES if not crane or not crane.keeps() else BODIES * 3 / 2) and bodies[0].parts and not city.kaboom.sweeping(): # bodies with parts are still flying
		Deaths.rot_away(bodies[0])
	pay(e, e.points)
	if goal:
		goal.counts(e)
	if job and not job.done:
		job.enemy_died(e)
	carriers.died(e)
	if e.boss:
		var rain_ := RedRain.new()
		rain_.arena = self
		rain_.from = e.position + Vector3.UP * e.size
		game.add_child(rain_)
	if coop and not coop.leads():
		return
	if wave > 0 and alive == 0 and still_to_come() == 0 and not over and not is_awed() and player.last.how != "falls" and (not goal or goal.lets_go()) and (not job or job.lets_go()) and not get_tree().get_node_count_in_group("bowing") and not rest.unfinished() and not debt.comes(0):
		later.push_front([get_instance_id(), "floor_cleared", []]) # the last one dying was work enough for this frame

# --- What carriers carry (carrier.gd) ---

# A power-up by name, for the tests.
func power_up(kind: String) -> void:
	match kind:
		"ammo": player.guns.map(player.loadout.fill)
		"nuke": kaboom()

# from: which way the warhead comes, if the way is already decided. There's only one warhead for all players.
func kaboom(from: Variant = null) -> void:
	city.kaboom.begin(from)
	album.kaboom()
	timer = maxf(timer, City.Kaboom.ARRIVES + player.fall.TIMES.down.over + 1) # nobody new until you stand again
	awe = City.Kaboom.ARRIVES + City.Kaboom.RETURNS + (0.0 if not coop else player.fall.TIMES.down.over - City.Kaboom.RETURNS + AWE) # with friends the wait is as long as if a player had been thrown down
	if from == null and coop:
		coop.net.tell("kaboom", [city.kaboom.way])

func game_over() -> void:
	over = true
	Epitaph.ends(self)
	bounce.all_shine() # the player's eyes fly through the building
	album.ends()
	Sfx.vacuum()
	play("all_down" if coop and player.down else "die")

func path(from: Vector3, to: Vector3, tall := false) -> Array[Vector2i]:
	if goal and goal.bridge and goal.bridge.is_open(): # the bridge isn't on the map of the way
		if goal.bridge.holds(from) and goal.bridge.holds(to):
			return []
		from = goal.bridge.mouth(from)
		to = goal.bridge.mouth(to)
	if rig:
		return rig.path(from, to, tall)
	var way := grid.get_id_path(cell_of(from), cell_of(to), true)
	if crane: # a post stands on a corner between four cells, right in the middle of a diagonal step
		for i in range(way.size() - 1, 0, -1):
			if way[i - 1].x != way[i].x and way[i - 1].y != way[i].y and way[i - 1].max(way[i]) in crane.corners:
				var by: Array[Vector2i] = [Vector2i(way[i - 1].x, way[i].y), Vector2i(way[i].x, way[i - 1].y)] # past the side without fire, and without the block that holds a chain
				way.insert(i, by[int(grid.get_point_weight_scale(by[1]) < grid.get_point_weight_scale(by[0]))])
	return way

func ray(from: Vector3, to: Vector3, mask: int, skip: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, skip))

func near(at: Vector3, reach: float, group := "enemies") -> Array:
	return get_tree().get_nodes_in_group(group).filter(func(e: Enemy) -> bool: return e.position.distance_to(at) < reach or (e.boss or e.giant) and e.nearest_to(at).distance_to(at) < reach)

# Only hurts zombies.
func blast(at: Vector3, reach: float, damage: int, loud := true, sound := "") -> void:
	if damage >= 50:
		if upstairs(at): # never through the stone between two floors
			up_there("shell", "shock", [at, reach])
		elif shell:
			shell.shock(at, reach)
	if haunt:
		haunt.blasted(at, reach)
	debt.blast(at, reach)
	carriers.blasted(at, reach, damage)
	loose.blasted(at, reach, damage)
	worm.blasted(at, reach, damage)
	if bowels:
		bowels.blasted(at, reach, damage)
	if job and not job.done:
		job.blasted(at, reach, damage)
	if damage >= 50:
		shakes(at, reach)
	if rush.bell and not rush.deafens and rush.bell.middle().distance_to(at) < reach and damage >= 50:
		rush.bell.struck(rush.bell.middle(), rush.bell.middle() - at)
	var hit := near(at + Vector3.DOWN * 0.9, reach)
	hit.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	for e: Enemy in hit: # the nearest enemy at once, the rest as soon as there's time for more
		if e == hit[0]:
			e.blasted(at, damage)
		else:
			later.append([e.get_instance_id(), "blasted", [at, damage]])
	for e: Enemy in near(at + Vector3.DOWN * 0.9, reach, "collectors"):
		e.blasted(at, damage)
	for e: Enemy in near(at + Vector3.DOWN * 0.9, reach, "allies"): # the friendly zombies, too
		e.hurt(damage)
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

# Every part of the game plays sounds, so arena.play, arena.play_for_all and arena.hush stay short to write. The rest is arena.sounds (sounds.gd).
func play(sound: String, at = null, pitch := 1.0, louder := 0.0, source: Node3D = null, who := "") -> Node:
	return sounds.play(sound, at, pitch, louder, source, who)

func play_for_all(sound: String, at: Vector3, pitch := 1.0, louder := 0.0) -> Node:
	return sounds.play_for_all(sound, at, pitch, louder)

func hush(playing) -> void:
	sounds.hush(playing)

func out_of_view(at: Vector3) -> bool:
	return player.position.distance_squared_to(at) < 49 and not player.camera.is_position_in_frustum(at + Vector3.UP * 1.2)

# A magazine or other part thrown away in a reload: the part falls, clatters and lies there for a while.
# clinks: when the part hits the floor.
func toss(what: MeshInstance3D, speed: Vector3, landing := "mag_drop") -> RigidBody3D:
	var b := RigidBody3D.new()
	b.physics_interpolation_mode = GLIDES
	b.collision_layer = DEAD
	b.collision_mask = SOLID
	b.continuous_cd = true
	var box: AABB = what.get_aabb()
	var from := what.global_transform
	var size := from.basis.get_scale()
	b.add_child(box_shape((box.size * size).max(Vector3.ONE * 0.03)))
	var m := shown(what.mesh, what.material_override)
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
	if landing:
		sounds.landing(b, landing)
	life.tween_callback(b.queue_free).set_delay(GIB_TIME)
	return b

# A loose lump of zombie, made from some of a piece's blocks (null for the whole piece), with other pieces still hanging from the lump.
func add_gib(piece: Dictionary, cells: Variant, speed: Vector3, with := []) -> RigidBody3D:
	if piece.mesh.material_override in Player.Near.usual: # off the brute's arm on the player
		player.near.takes_off()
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
		var o := shown(other.mesh.mesh, gib_look(other.mesh.material_override))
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
	b.physics_interpolation_mode = GLIDES
	b.collision_layer = DEAD
	b.collision_mask = SOLID
	b.mass = 3
	if not look:
		b.set_meta("flesh", true)
	b.continuous_cd = true
	b.add_child(box_shape(box.size * size))
	b.add_child(m)
	b.transform = Transform3D(from.basis.orthonormalized(), from * box.get_center())
	b.linear_velocity = speed
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	b.add_to_group("gibs")
	game.add_child(b)
	if not look:
		sounds.landing(b, "flesh_drop")
	var life := b.create_tween()
	life.tween_callback(func() -> void:
		if look:
			return
		stains.drip(b.position, 0.25)).set_delay(randf_range(0.5, 0.9))
	life.tween_callback(func() -> void:
		memory.drop(b)
		b.queue_free()).set_delay(GIB_TIME)
	b.set_meta("life", life)
	return b

# thin: how wide the mark is for the mark's length.
# A mark that friends get too. The blood of a spray lands without this function.
func mark(at: Vector3, normal: Vector3, size: float, color := Color("6e0606"), thin := 1.0) -> void:
	splat(at, normal, size, color, thin)
	if coop and not quiet and not apart:
		coop.show([at, normal, size, color, thin])

func splat(at: Vector3, normal: Vector3, size: float, color := Color("6e0606"), thin := randf_range(0.5, 1)) -> void:
	if pools.lands(at, normal, size, color, thin): # the floor remembers blood
		return
	stains.sticks(at, normal, size, color, thin)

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
		stains.drops.append([at, (dir + Vector3(randfn(0, 0.3), randfn(-0.1, 0.25), randfn(0, 0.3))).normalized() * far, power, Engine.get_physics_frames() + int(4 + far * 5)])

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

# A shot meets something loose: a head, an arm, an empty magazine.
func knock_about(what: RigidBody3D, at: Vector3, dir: Vector3, force: float) -> void:
	if what.has_meta("warhead"):
		what.shot(at, dir, force)
		return
	if what.has_meta("thing"):
		loose.shot(what, at, dir, force)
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

# Friends see the explosion too.
func explode(at: Vector3, reach: float, sound := "") -> void:
	if coop and not quiet:
		coop.net.tell("boom", [at, reach, sound])
	for lamp in get_tree().get_nodes_in_group("last_lamps"):
		if lamp.global_position.distance_to(at) < reach:
			lamp.goes_out()
	only_here(breaks.show_blast.bind(at, reach, sound))

# What a friend has done already, or what every machine shows alone: nothing in there is told to friends, or paid. Never set `quiet` by hand: who sets the flag back to false
# in the middle of another friend's doing lets the rest of that doing go out once more.
func untold(what: Callable) -> void:
	var was := quiet
	quiet = true
	what.call()
	quiet = was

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
