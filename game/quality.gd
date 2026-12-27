extends Node
# How much this computer gets to draw. The game finds that out unasked, and the player should never notice.
#   3  everything
#   2  a little less sharp, without what's only there for a strong chip (use_hdr_2d, crowd shadows, wet mirrors)
#   1  an ordinary laptop with nothing but the processor to draw with: half as sharp, no smoothed edges (MSAA)
#   0  whatever still runs: as little as you can play with. Enemies who come from now on throw no shadow, only walls do. What you have to see to stay alive is never less
# How something new joins in:
#   const Quality := preload("res://game/quality.gd"), and then `if Quality.level >= 2`, as often as you like: the level is only a number.
#   Whatever stands there already hears of a change: `arena.quality.changed.connect(...)`. The change comes in the middle of a fight, so the listener may only show, hide, thin out or shorten.
#   What makes the browser compile shaders again (MSAA, use_hdr_2d, glow, how shadows are filtered) goes into `rebuild`, which only runs while loading, before `warm_up`.
#   Measure the new effect at `quality 2` as well, and never take away what the player would aim at, hear about or run from.
# For tests and pictures: ?quality=2 in the address, or `quality 2` in the console. Neither is remembered.

signal changed

const NAMES := ["LOWEST", "LOW", "HIGH", "FULL"]
# On top of what the browser says about each frame: how long the frame was, how long the main thread worked, and when the chip was done with
# the picture. No browser tells when the chip was done. But the page can put a mark behind a picture and ask every millisecond whether the mark is there yet.
# What comes back is the last time that the mark wasn't there: while the main thread is busy nobody asks, and a busy thread is no reason to blame the chip.
const WATCH := """
if (!window.pace) {
	const gl = document.getElementById('canvas').getContext('webgl2'), raf = window.requestAnimationFrame.bind(window);
	const name = gl.getExtension('WEBGL_debug_renderer_info'), steps = beats.map((t, i) => t - beats[i - 1]).slice(1).sort((a, b) => a - b); // beats: export_presets.cfg
	let frames = [], chip = [], last = 0, worked = 0, asked = 0;
	window.requestAnimationFrame = f => raf(t => {
		const from = performance.now();
		f(t);
		const to = performance.now();
		if (last) frames.push((t - last).toFixed(2), worked.toFixed(2)); // t: when the screen was ready for the frame, without what this page made of that time
		last = t;
		worked = to - from;
		if (to - asked < 100) return;
		const mark = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
		if (!mark) return; // the chip is gone
		asked = to;
		gl.flush();
		let busy = to;
		const look = () => {
			if (gl.getSyncParameter(mark, gl.SYNC_STATUS) === gl.SIGNALED || busy - to > 3000) {
				chip.push((busy - from).toFixed(2));
				gl.deleteSync(mark);
			} else {
				busy = performance.now();
				setTimeout(look, 1);
			}
		};
		setTimeout(look, 1);
	});
	window.pace = () => { const all = frames.join(' ') + '|' + chip.join(' '); frames = []; chip = []; return all; };
	window.pace.what = (name ? gl.getParameter(name.UNMASKED_RENDERER_WEBGL) : '') + '|' + (steps.length > 7 ? steps[Math.floor(steps.length / 5)] : 0);
}
window.pace.what"""
# How many dots there are to a point on the page. The browser says the number, and the engine makes the window that sharp.
const DOTS := """(most => {
	const real = window.real_dots ??= Object.getOwnPropertyDescriptor(window, 'devicePixelRatio').get;
	Object.defineProperty(window, 'devicePixelRatio', {configurable: true, get: () => {
		const now = real.call(window), less = most / innerHeight;
		return less < now * 0.85 ? less : now; // or the picture is blurred for next to nothing
	}});
	return Math.floor(innerWidth * devicePixelRatio) + ' ' + Math.floor(innerHeight * devicePixelRatio);
})(%d)"""
const MOST := 100000
# How big a share of the screen's lines each level draws at most, and how long a frame may take before the level goes down from there, in ms. The
# further down, the longer: another step costs more of the picture by then than the step gives back.
const SHARES := [0.42, 0.55, 0.75, 1.0]
const LEAST := 0.33
const LINES := 360.0 # and never fewer lines, or the player would read nothing on the gun
const IN_GRAVE := 0.7 # the menu is written on the grave's walls
const SLOW := [19.0, 13.5, 11.5, 10.0]
const WINDOW := [900, 1100, 1500, MOST] # the lines of the whole window, with the display on top: twice as dear as all of the world behind the display
const LOOKS := 1.5 # seconds that the judge looks at, twice, before the judge does something
const PROVES := 20.0 # and how long something new has to go well
const AGAIN := 300.0 # until the judge tries again what didn't work, and twice as long each time after that
const EASES := false # whether a lower level is less work for the main thread. Nothing in the game is yet: the change that adds the first such effect (shadows from every lamp, wind) turns EASES on, and then a slow processor steps down as well
const AFTER_BLAST := 25.0 # seconds after a KABOOM

static var level := 3
static var sharp := 1.0 # the share of the screen's lines that the world is drawn with now

# All of this stays when you die and everything is built again.
static var wish := -1 # what the player chose: a level, or -1 when the game should find out
static var judge := Judge.new()
static var kept := [] # what's in the settings about this computer
static var watches := false
static var began := false
static var dots := MOST # the most lines the window may have now

var arena: Node3D
var asks := 0.0
var was_in := false

# Knows nothing about the game: the judge is given the length of each frame, and says how much to draw. All times in ms, but patience in seconds.
class Judge:
	var beat := 0.0 # how long the screen shows each picture, 0 when nobody knows yet
	var share := 1.0 # what the chip can do: how many of the screen's lines
	var most := 3 # what the main thread can do: a level
	var before := [] # the share and level when the judge last tried for more, while the new level isn't proven
	var patience := PROVES # so long the frames have to go well before the judge tries for more
	var fails := 0 # how often that was no good
	var well := 0.0 # seconds since the last change that all frames went well
	var slow := 0 # looks in a row that were too slow
	var late := 0
	var resting := 3.0
	var frames: Array[float] = []
	var works: Array[float] = []
	var chips: Array[float] = []
	var why := "" # the level last went down
	var hoped := [] # what the main thread had before the thread was given less, and how long the thread worked then
	var innocent := false # giving the main thread less was no use
	var eases := EASES

	func level() -> int:
		var n := 3
		while n > 0 and share <= SHARES[n - 1] + 0.001:
			n -= 1
		return mini(n, most)

	func rest(secs: float) -> void:
		resting = maxf(resting, secs)
		forget()

	func forget() -> void:
		frames.clear()
		works.clear()
		chips.clear()

	func proven() -> Array:
		return before if before else [share, most]

	# How long a frame may be: what the screen gives, or a hundredth of a second if the screen gives less.
	func allowed() -> float:
		return maxf(SLOW[level()], beat * 1.09)

	# Whether anything has changed.
	func feed(frame: float, work: float) -> bool:
		if frame > 250: # the tab was away, or something big was built. Unless all frames are like that
			late += 1
			if late < 4:
				rest(1.0)
				return false
		else:
			late = 0
		if resting > 0:
			resting -= frame / 1000
			chips.clear()
			return false
		frames.append(frame)
		works.append(work)
		var all := 0.0
		for f in frames:
			all += f
		return all >= LOOKS * 1000 and (chips or all > 6000) and looks(all / 1000)

	func looks(secs: float) -> bool:
		var long := usual(frames)
		var work := usual(works)
		var chip := usual(chips)
		frames.sort()
		var quick := maxf(frames[frames.size() / 10], 1000.0 / 240)
		beat = minf(beat, quick) if beat else quick
		forget()
		if hoped and (most == 0 or long <= allowed()): # there's no sense in drawing less if that doesn't help
			var had: int = hoped[0]
			innocent = work > hoped[1] * 0.95
			hoped = []
			if innocent:
				most = had
				rest(1.0)
				return true
		if long <= allowed():
			slow = 0
			well += secs
			return tries_more()
		well = 0
		# What is the frame waiting for? If neither chip nor processor, then the browser is saving power, or something else is busy. Less to draw wouldn't help.
		var by_chip := chip > long and chip - work > long * 0.4 # the chip still wasn't done with one picture when the next was begun. In Chrome the chip is five behind by then
		var by_thread := eases and not innocent and most > 0 and (work > long * 0.85 or long > 17.5 and long < (work + beat) * 1.05)
		slow = slow + 1 if by_chip or by_thread else 0
		if slow < 2:
			return false
		var was := [share, most]
		if before:
			share = before[0]
			most = before[1]
			before = []
			fails += 1
		elif by_chip:
			share = snappedf(clampf(share * clampf(sqrt(allowed() * 0.85 / long), 0.6, 0.92), LEAST, 1.0), 0.01)
		else:
			hoped = hoped if hoped else [most, work]
			most -= 1
		why = "chip" if by_chip else "processor"
		patience = AGAIN * pow(2, fails)
		slow = 0
		rest(1.0) # there are still a few of the old frames on the way
		return was != [share, most]

	func tries_more() -> bool:
		if before and well >= PROVES:
			before = []
			patience = PROVES
			return true # so the level is written down
		if well < patience or share >= 1 and most >= 3:
			return false
		before = [share, most]
		well = 0
		if most < 3 and most <= level():
			most += 1
		else:
			share = minf(share + 0.1, 1)
		rest(0.5)
		return true

	# The middle of all frames, without the longest frames: a single late frame says nothing.
	static func usual(from: Array[float]) -> float:
		if from.is_empty():
			return 0.0
		var all := from.duplicate()
		all.sort()
		var many := maxi(all.size() - ceili(all.size() * 0.07), 1)
		var sum := 0.0
		for i in many:
			sum += all[i]
		return sum / many

func _init(where: Node3D) -> void:
	arena = where
	process_mode = PROCESS_MODE_ALWAYS

func _ready() -> void:
	if not began:
		began = true
		arena.Hud.config.load(arena.Hud.SETTINGS)
		var asked: String = arena.from_address("quality")
		wish = clampi(int(asked), -1, 3) if asked.is_valid_int() else arena.Hud.config.get_value("video", "quality", -1)
		kept = arena.Hud.config.get_value("video", "manages", [])
		var chip := watch()
		if kept.size() == 3:
			judge.share = kept[0]
			judge.most = kept[1]
			judge.innocent = today() - kept[2] < 7 # a new version may have more for the main thread to do
		else:
			judge.share = first_guess(chip)
	apply()
	rebuild()

# Begins to look at every frame, and says what the chip is called.
func watch() -> String:
	if watches or not auto() or not OS.has_feature("web"):
		return ""
	var what := str(JavaScriptBridge.eval(WATCH, true)).split("|")
	watches = what.size() == 2 # if not, the watch didn't work, and everything stays as before
	if not watches:
		return ""
	if float(what[1]) > 0:
		judge.beat = clampf(float(what[1]), 1000.0 / 240, 50)
	return what[0]

# So the first minute isn't the worst minute. The level goes up from there if the guess was too low.
static func first_guess(chip: String) -> float:
	for weak: Array in [["SwiftShader", 0], ["llvmpipe", 0], ["Basic Render", 0], ["HD Graphics", 1], ["Mali", 1], ["Adreno", 1]]:
		if weak[0] in chip:
			return SHARES[weak[1]]
	return 1.0

func auto() -> bool:
	return wish < 0

func force(to: int) -> void:
	wish = clampi(to, -1, 3)
	apply()

# The next one, for the menu.
func choose() -> void:
	wish = 3 if auto() else wish - 1 # auto, full, high, low, lowest and auto again
	if DisplayServer.get_name() != "headless": # the tests all share one file
		arena.Hud.config.set_value("video", "quality", wish)
		arena.Hud.config.save(arena.Hud.SETTINGS)
	apply()
	fit_window()

func says() -> String:
	return "QUALITY: " + ("AUTO" if auto() else NAMES[wish])

func apply() -> void:
	watch()
	var was := [level, sharp]
	level = judge.level() if auto() else wish
	var high := minf(get_window().size.y, arena.MAX_LINES)
	sharp = clampf(judge.share if auto() else SHARES[wish], minf(maxf(LINES / high, IN_GRAVE if in_grave() else 0.0), 1.0), 1.0)
	if was != [level, sharp] or not arena.loaded:
		arena.fit_view()
		changed.emit()

# Only while you lie in your grave, or while loading: every letter has to be made again.
func fit_window() -> void:
	if not OS.has_feature("web") or WINDOW[level] == dots:
		return
	dots = WINDOW[level]
	var size := str(JavaScriptBridge.eval(DOTS % dots, true)).split_floats(" ")
	if size.size() == 2 and size[0] > 0 and size[1] > 0:
		get_window().size = Vector2i(size[0], size[1])

# Only while loading.
func rebuild() -> void:
	fit_window()
	get_window().msaa_3d = Viewport.MSAA_2X if level >= 2 else Viewport.MSAA_DISABLED

func in_grave() -> bool:
	return arena.hud != null and arena.hud.grave != null and arena.hud.grave.visible

func _process(delta: float) -> void:
	if in_grave() != was_in:
		was_in = in_grave()
		if was_in:
			fit_window()
		apply()
	asks -= delta
	if asks > 0 or not watches:
		return
	asks = 0.5
	var said := str(JavaScriptBridge.eval("pace()", true)).split("|")
	if not auto() or said.size() != 2:
		return
	if not is_play():
		judge.rest(3.0)
		return
	if arena.city.kaboom.since < AFTER_BLAST:
		judge.rest(1.0)
		return
	judge.chips.append_array(said[1].split_floats(" ", false))
	var all := said[0].split_floats(" ", false)
	var news := false
	for i in range(0, all.size() - 1, 2):
		news = judge.feed(all[i], all[i + 1]) or news
	if news:
		apply()
		remember()

# Whether what's drawn now is what the game is like: not loading, not in your grave, not stopped.
func is_play() -> bool:
	return arena.loaded and not arena.over and not get_tree().paused and not in_grave()

func today() -> int:
	return int(Time.get_unix_time_from_system() / 86400)

func remember() -> void:
	var now := judge.proven() + [today() if judge.innocent else 0]
	if kept == now:
		return
	kept = now
	arena.Hud.config.set_value("video", "manages", kept)
	arena.Hud.config.save(arena.Hud.SETTINGS)
