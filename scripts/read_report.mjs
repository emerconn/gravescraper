// One page out of the report that a friend has sent (game/report.gd): what crashed, the errors, the slow places, the computer, and how the last games went.
//   node scripts/read_report.mjs "Gravescraper report 2026-12-28 22.41.07.zip"       or the folder, when the browser has unpacked the zip
//   node scripts/read_report.mjs <file> logs                                          every log and every crash in full
//   node scripts/read_report.mjs <file> names                                         with the functions of the engine behind the numbers in a crash (names.mjs)
// The file comes from another computer, so everything in the file is only text to print, without the signs that steer a terminal.
import {readFileSync, readdirSync, statSync} from 'node:fs';
import {join} from 'node:path';
import {inflateRawSync} from 'node:zlib';
import {names} from './names.mjs';

const [from, ...words] = process.argv.slice(2), all = words.includes('logs');
if (!from) { console.log('node scripts/read_report.mjs <the report> [logs] [names]'); process.exit(1); }
const files = statSync(from).isDirectory() ? unpacked(from) : unzip(readFileSync(from));
const clean = text => String(text).replace(/[\x00-\x08\x0b-\x1f\x7f-\x9f]/g, '');
const title = text => console.log(`\n${text}\n${'-'.repeat(text.length)}`), line = text => console.log(clean(text));
const about = JSON.parse(files['report.json'] ?? '{}');
const starts = Object.keys(files).filter(f => f.startsWith('diary/')).sort().map(f => ({file: f.slice(6), lines: files[f].split('\n').filter(Boolean).flatMap(l => { try { return [JSON.parse(l)]; } catch { return []; } })}));
const logs = Object.keys(files).filter(f => f.startsWith('logs/')), crashes = Object.keys(files).filter(f => f.startsWith('crashes/'));
const log_of = s => files[logs.find(f => files[f].includes('Diary ' + s.file)) ?? '']; // the engine's log of a start begins with the name of the diary (diary.gd)
const start_of = log => files[log].match(/^Diary (\S+ \S+)/m)?.[1];
const heard = starts.flatMap(s => s.lines.filter(l => l.said).map(l => ({...l, start: s.file.slice(0, 19)}))); // the errors in the diaries, with the time and the floor (diary.gd)
const minutes = secs => `${Math.floor(secs / 60)}:${String(Math.floor(secs % 60)).padStart(2, '0')}`;

function unpacked(folder) {
	return Object.fromEntries(readdirSync(folder, {recursive: true, withFileTypes: true}).filter(f => f.isFile()).map(f => join(f.parentPath, f.name)).map(f => [f.slice(join(folder).replace(/[\\/]$/, '').length + 1).replaceAll('\\', '/'), readFileSync(f, 'utf8')]));
}

// The list at the end of a zip says where each file begins.
function unzip(data) {
	const files = {};
	let at = data.lastIndexOf(Buffer.from('PK\x05\x06', 'latin1'));
	if (at < 0) throw Error('this is no zip');
	const many = data.readUInt16LE(at + 10);
	at = data.readUInt32LE(at + 16);
	for (let i = 0; i < many; i++) {
		const packed = data.readUInt16LE(at + 10), size = data.readUInt32LE(at + 20), name = data.readUInt16LE(at + 28), start = data.readUInt32LE(at + 42);
		const body = start + 30 + data.readUInt16LE(start + 26) + data.readUInt16LE(start + 28), bytes = data.subarray(body, body + size);
		const called = data.toString('utf8', at + 46, at + 46 + name);
		if (!called.endsWith('/')) files[called] = (packed ? inflateRawSync(bytes, {maxOutputLength: 5e7}) : bytes).toString('utf8');
		at += 46 + name + data.readUInt16LE(at + 30) + data.readUInt16LE(at + 32);
	}
	return files;
}

// How one start of the game went, in one line for each thing that happened.
function story(lines, last = Infinity) {
	return lines.filter(l => l.what !== 'frames').slice(-last).map(l => {
		const {t, what, ...rest} = l;
		return `  ${minutes(t).padStart(6)}  ${what.padEnd(8)} ${Object.entries(rest).filter(([, v]) => v !== '' && v !== false && !(Array.isArray(v) && !v.length)).map(([k, v]) => `${k} ${typeof v === 'object' ? JSON.stringify(v).replaceAll('"', '') : String(v).replaceAll('\n', ' ')}`).join(', ')}`;
	});
}

// The commands that lead to the same place in the same tower.
function way(seed, at, spot) {
	const floor = at.replace('floor ', '');
	return `-- --seed=${seed} "--cmd=god;fps;floor ${floor};calm;go ${spot.slice(0, 3).join(' ')}"`;
}

const {system = {}, graphics = {}, sound = {}, window: view = {}, screens = [], now = {}} = about;
line(`Gravescraper ${about.version}, report of ${about.made}, ${starts.length} starts of the game`);

title('CRASHED');
const running = starts.find(s => s.file === about.diary), broken = starts.filter(s => s !== running && s.lines.at(-1)?.what !== 'quit'); // the game that wrote the report still ran
if (!broken.length && !crashes.length) line('No start of the game ended without a goodbye, and the system knows of no crash.');
for (const s of broken) {
	line(`${s.file.slice(0, 19)}, version ${s.lines[0]?.version}: the game stopped after ${minutes(s.lines.at(-1)?.t ?? 0)} without a goodbye. The last lines:`);
	story(s.lines, 8).forEach(line);
	const l = s.lines.findLast(l => l.what === 'frames');
	if (l) line(`  The last count of frames, at ${minutes(l.t)}: ${l.fps} a second, slowest ${l.slow} ms, ${l.enemies} enemies, ${l.memory} MB of memory free, ${l.chip_memory} MB used on the graphics chip`);
	const said = (log_of(s) ?? '').split('\n').filter(l => l.trim()).slice(-6);
	if (said.length) line('  The last lines of the log:');
	said.forEach(l => line('    ' + l.slice(0, 200)));
}
if (broken.length && !crashes.length) line('The system has no crash report of the game. So the game may have frozen and been closed by force, the computer may have gone off, or the system wrote no report.');
const place = l => l.match(/Gravescraper\S*.* \+ (?:0x)?([0-9a-f]{1,16})\b/i)?.[1]; // where in the program, on a Mac as a decimal number
for (const c of crashes) {
	const lines = files[c].split('\n').slice(0, 60), system = {m: 'Mac', w: 'Windows', l: 'Linux'}[c[8]], spot = l => place(l) && (system === 'Mac' ? (+place(l)).toString(16) : place(l));
	const known = words.includes('names') && lines.some(spot) ? names(system, [...new Set(lines.map(spot).filter(Boolean))]) : {};
	line(`What the system says (${c.slice(8)}):`);
	lines.forEach(l => { line('  ' + l.slice(0, 200)); if (known[spot(l)]) line('      ' + known[spot(l)].slice(0, 400)); });
}
if (crashes.length && !words.includes('names')) line('The functions of the engine behind the numbers: the same command with the word names behind the file.');

title('ERRORS');
const errors = new Map(); // each error once, with how often and in which log
for (const f of logs) {
	const text = files[f].split('\n');
	text.forEach((l, i) => {
		if (!/^\s*(SCRIPT |USER |SHADER )?(ERROR|WARNING)|program crashed/i.test(l)) return;
		let more = i + 1;
		while (more < i + 9 && /^\s+(at:|GDScript backtrace|\[\d)/.test(text[more] ?? '')) more++; // where in the engine, and then where in the game
		const what = text.slice(i, more).join('\n'), one = errors.get(what) ?? {many: 0, logs: new Set()};
		one.many++;
		errors.set(what, {...one, logs: one.logs.add(start_of(f) ? 'the start of ' + start_of(f) : f.slice(5))});
	});
}
if (!errors.size) line(`None in ${logs.length} logs.`);
else if (![...errors.keys()].some(what => /GDScript backtrace/.test(what))) line('The app only knows the lines of the engine. The debug engine names the lines of the scripts: docker run --rm -v "$PWD":/game godot-arm -- --seed=... "--cmd=god;floor 3", with a tower and a floor from THE LAST GAMES.');
for (const [what, e] of [...errors].sort((a, b) => b[1].many - a[1].many).slice(0, 25)) {
	line(`${e.many === 1 ? 'Once' : e.many + ' times'}, in ${[...e.logs].slice(0, 2).join(' and ')}:`);
	const when = heard.filter(h => what.includes(h.said.split('\n')[0]));
	if (when.length) line(`  first ${when.slice(0, 4).map(h => `${minutes(h.t)} after the start of ${h.start} on floor ${h.floor}`).join(', ')}`);
	what.split('\n').forEach(l => line('  ' + l.slice(0, 300)));
}

title('SLOW PLACES');
const spans = [];
for (const s of starts) {
	let seed = 0;
	for (const l of s.lines) if (l.what === 'run') seed = l.seed; else if (l.what === 'frames') spans.push({...l, seed, start: s.file.slice(11, 19)});
}
const played = spans.filter(s => s.at !== 'grave' && s.seed), secs = played.reduce((n, s) => n + s.secs, 0);
if (!played.length) line('No frames were counted on a floor.');
else {
	line(`On floors: ${Math.round(played.reduce((n, s) => n + s.fps * s.secs, 0) / secs)} frames a second in ${minutes(secs)}, ${(100 * played.reduce((n, s) => n + s.late, 0) / played.reduce((n, s) => n + s.fps * s.secs, 0)).toFixed(1)}% came late.`);
	const tell = s => `  ${String(s.fps).padStart(4)} frames a second on ${s.at}, ${minutes(s.t)} after the start of ${s.start}, slowest frame ${s.slow} ms, chip ${s.chip}, drawing ${s.draw}, longest scripts ${s.scripts} and step ${s.steps} ms, ${s.lines} lines, ${s.enemies} enemies, ${s.things} draws\n        ${way(s.seed, s.at, s.spot)}`.split('\n').forEach(line);
	line('Behind each place are the words that lead there: build/Gravescraper.app/Contents/MacOS/Gravescraper -- --seed=...');
	line('The fewest frames in ten seconds:');
	const few = [...played].sort((a, b) => a.fps - b.fps).slice(0, 5);
	few.forEach(tell);
	if (played.length > few.length) line('The slowest single frames of all the others:');
	[...played].sort((a, b) => b.slow - a.slow).filter(s => !few.includes(s)).slice(0, 5).forEach(tell);
	const floors = Map.groupBy(played, s => s.at);
	line('Floor by floor:');
	for (const [at, some] of floors) line(`  ${at.padEnd(9)} ${Math.round(some.reduce((n, s) => n + s.fps * s.secs, 0) / some.reduce((n, s) => n + s.secs, 0))} frames a second in ${minutes(some.reduce((n, s) => n + s.secs, 0))}, slowest ${Math.max(...some.map(s => s.slow))} ms, ${Math.min(...some.map(s => s.lines))} lines or more`);
}

title('COMPUTER');
line(`${system.name} ${system.version} (${system.kind}), app for ${system.built_for}`);
line(`${system.model ? `Model ${system.model}, ` : ''}${system.processor}, ${system.cores} cores, ${system.memory} of memory, ${system.free_with_swap} free with the swap file`);
line(`${graphics.chip} (${graphics.maker}, ${graphics.kind}), ${graphics.way}, driver ${graphics.driver || 'not said'}`);
if (sound.driver) line(`Sound through ${sound.driver}, ${sound.rate} a second, ${sound.delay} ms late`);
for (const s of screens) line(`Screen ${s.size}, ${s.pictures} pictures a second, scale ${s.scale}${s.main ? ', with the game' : ''}`);
line(`Window ${view.size}${view.full ? ', full screen' : ''}, VSYNC ${{true: 'on', false: 'off'}[view.rhythm] ?? view.rhythm}${view.limit ? `, ${view.limit} frames a second at most` : ''}, 3D view with ${view.lines} lines`);
line(`Settings: ${Object.entries(about.settings ?? {}).map(([k, v]) => `${k} ${v}`).join(', ') || 'none'}`);
line(`When the report was made: ${minutes(now.seconds ?? 0)} after the start, tower ${now.tower}, floor ${now.floor}, ${now.friends} friends`);

title('THE LAST GAMES');
for (const s of starts) {
	line(`${s.file.slice(0, 19)}, version ${s.lines[0]?.version}${broken.includes(s) ? ', CRASHED' : s === running ? ', wrote this report' : ''}`);
	story(s.lines, all ? Infinity : 30).forEach(line);
}
for (const f of all ? [...logs, ...crashes] : []) { title(f); files[f].split('\n').forEach(line); }
if (!all) console.log(`\nEvery log and crash in full: node scripts/read_report.mjs "${clean(from)}" logs`);
