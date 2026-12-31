// Which functions make a frame slow: puts a stopwatch round every function of the game, plays a scene without a window, and names the slowest functions in the
// slowest step of each event. Needs Docker, no screen and no graphics chip, so only the scripts are timed, and the times are about twice as long as in the real app.
//   node test/stopwatch.mjs test/spikes.gd            everything that has a `watch.call("what", seconds)` in the scene
//   LEAST=8 node test/stopwatch.mjs scene.gd          only events with a step over 8 ms
//   TOTAL=1 node test/stopwatch.mjs scene.gd          all steps of an event together, in ms: what costs a little in every step. AT=<commit> does the same with an older game
// own: time in the function alone. all: with everything the function called. In brackets how many calls. Functions that wait (`await`) have no stopwatch.
import {spawnSync} from 'node:child_process';
import {mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {dirname, join, resolve} from 'node:path';

const root = resolve(dirname(new URL(import.meta.url).pathname), '..');
const work = mkdtempSync(join(root, 'build/stopwatch-'));
const scene = join(mkdtempSync(join(tmpdir(), 'stopwatch-')), 'scene.gd');
const LEAST = +(process.env.LEAST ?? 0);
process.on('exit', () => rmSync(work, {recursive: true, force: true}));

// The scene's own `watch` needs a screen. This one counts steps.
const watch = `var watch := func(what: String, secs: float) -> void:
	var times: Array[float] = []
	var said := ""
	for i in int(secs * 60):
		Stopwatch.fresh()
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		times.append((Time.get_ticks_usec() - before) / 1000.0)
		if times[-1] >= times.max():
			said = "%.2f s in|%s|%s" % [i / 60.0, Stopwatch.top(Stopwatch.own, 9), Stopwatch.top(Stopwatch.all, 12)]
	times.sort()
	print("STEP|%s|%.1f|%.1f|%s" % [what, times[-1], times[times.size() / 2], said])
`.replace(/[^]*/, w => !process.env.TOTAL ? w : w.replace('		Stopwatch.fresh()\n', '').replace('	var said := ""\n', '	var said := ""\n	Stopwatch.fresh()\n').replace('		if times[-1] >= times.max():\n			said', '		if i == int(secs * 60) - 1:\n			said').replace(/top\((Stopwatch.\w+), \d+\)/g, 'top($1, 160)'));
const later = 'var watch := func(_what: String, _secs: float) -> void: pass # the stopwatch\n'; // film.mjs checks the scene before there is a stopwatch
writeFileSync(scene, readFileSync(resolve(process.argv[2]), 'utf8').replace(/^var watch := func.*\n(?:\t.*\n)+/m, () => later));
const built = spawnSync('node', [join(root, 'test/film.mjs'), scene], {cwd: root, env: {...process.env, BUILD: work}, encoding: 'utf8'});
if (built.status) {
	console.log(built.stdout + built.stderr);
	process.exit(1);
}

// The names of a function's parameters: the commas between brackets belong to default values.
const names = given => {
	let deep = 0, word = '';
	const all = [];
	for (const c of given + ',') {
		deep += '([{'.includes(c) - ')]}'.includes(c);
		if (c === ',' && !deep) {
			if (word.trim()) all.push(word.match(/\w+/)[0]);
			word = '';
		} else word += c;
	}
	return all;
};
const arena = join(work, 'game/arena.gd');
writeFileSync(arena, readFileSync(arena, 'utf8').replace('\t' + later, () => watch.replace(/^(?=.)/gm, '\t')));
let many = 0;
for (const file of readdirSync(join(work, 'game')).filter(f => f.endsWith('.gd') && !['steady.gd', 'sfx.gd', 'foley.gd', 'shapes.gd', 'console.gd'].includes(f))) {
	const base = file.slice(0, -3);
	const parts = readFileSync(join(work, 'game', file), 'utf8').split(/^(?=(?:static )?func )/m);
	writeFileSync(join(work, 'game', file), parts.map((part, i) => {
		const m = part.match(/^(static )?func (\w+)\((.*)\)\s*(?:->\s*([\w.[\], ]+))?:([^\n]*)\n/);
		if (!i || !m || /\bawait\b/.test(part) || ['_init', '_notification'].includes(m[2]) || m[5].trim() && !m[5].trim().startsWith('#')) return part;
		const [head, still = '', name, given, gives, note] = m;
		const lines = part.slice(head.length).split('\n');
		let end = lines.findIndex(l => l && !l.startsWith('\t'));
		if (end < 0) end = lines.length;
		const inside = lines.slice(0, end).join('\n').replace(/(?<![\w.])super\(/g, `super.${name}(`), after = lines.slice(end).join('\n');
		const call = `${name}__${base}(${names(given).join(', ')})`, sign = `(${given})${gives ? ' -> ' + gives : ''}:`;
		const silent = gives?.trim() === 'void' || !gives && !/\breturn\s+\S/.test(inside);
		many++;
		return `${still}func ${name}${sign}\n\tStopwatch.a("${base}.${name}")\n\t${silent ? '' : 'var out__ = '}${call}\n\tStopwatch.b()\n${silent ? '' : '\treturn out__\n'}`
			+ `${still}func ${name}__${base}${sign}${note}\n${inside}\n${after}`;
	}).join(''));
}
writeFileSync(join(work, 'game/stopwatch.gd'), `class_name Stopwatch
static var stack: Array = []
static var own := {}
static var all := {}
static var calls := {}
static func a(n: String) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		stack.append([n, Time.get_ticks_usec(), 0])
static func b() -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or stack.is_empty():
		return
	var s: Array = stack.pop_back()
	var took: int = Time.get_ticks_usec() - s[1]
	own[s[0]] = own.get(s[0], 0) + took - s[2]
	all[s[0]] = all.get(s[0], 0) + took
	calls[s[0]] = calls.get(s[0], 0) + 1
	if stack:
		stack[-1][2] += took
static func fresh() -> void:
	for d: Variant in [stack, own, all, calls]:
		d.clear()
static func top(of: Dictionary, most: int) -> String:
	var names := of.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return of[x] > of[y])
	return ", ".join(names.slice(0, most).map(func(n: String) -> String: return "%s %.1f (%d)" % [n, of[n] / 1000.0, calls.get(n, 0)]))
`);
console.log(`${many} functions have a stopwatch`);
// The scene ends with `FILM done`. `quit` can hang while other threads work (AGENTS.md).
const ran = spawnSync('docker', ['run', '--rm', '--init', '-v', `${work}:/src:ro`, '--entrypoint', 'sh', 'godot-arm', '-c',
	'mkdir /w && cp -r /src/game /src/project.godot /w && cd /w && godot --headless --import >/dev/null 2>&1; godot --headless --audio-driver Dummy --fixed-fps 60 >/tmp/said 2>&1 & while kill -0 $! 2>/dev/null && ! grep -q "^FILM done" /tmp/said; do sleep 1; done; cat /tmp/said; kill -9 $!'], {encoding: 'utf8', maxBuffer: 1e9});
const said = ran.stdout.split('\n');
for (const line of said.filter(l => /^(SCRIPT )?ERROR/.test(l)).slice(0, 5)) console.log(line);
for (const [, what, most, usual, when, own, all] of said.filter(l => l.startsWith('STEP|')).map(l => l.split('|'))) {
	if (+most >= LEAST) console.log(`${what}: ${most} ms, ${when}, usually ${usual}\n   own: ${own}\n   all: ${all}`);
}
