// Compare the working tree with the last review in the Codex sound issue.
//   node test/sound_changes.mjs <commit> [--map]
// Also lists files to inspect for timing changes, computed names and silent new actions.
import {execFileSync} from 'node:child_process';
import {readFileSync, readdirSync} from 'node:fs';
import {join} from 'node:path';

const cwd = join(import.meta.dirname, '..');
const git = (...args) => execFileSync('git', args, {cwd, encoding: 'utf8'}).trimEnd();
const phone = 'server/tower.html';
const files = () => readdirSync(join(cwd, 'game')).filter(f => f.endsWith('.gd')).map(f => 'game/' + f).concat(phone);
const synthesis = new Set(['game/foley.gd', 'game/shapes.gd']);
const read = file => readFileSync(join(cwd, file), 'utf8');

// Follow the simple choices we can check without playing a scene. Don't
// interpret other strings (e.g. an enemy kind in the condition) as sounds.
function choices(arg) {
	const list = arg.match(/^\[("\w+"(?:,\s*"\w+")*)\](?:\.pick_random\(\)|\[)/);
	if (list) return [...list[1].matchAll(/"(\w+)"/g)].map(m => m[1]);
	const names = [];
	for (;;) {
		const m = arg.match(/^"(\w+)"\s*(?=,|\)|if\b)/);
		if (!m) break;
		arg = arg.slice(m[0].length);
		// Some actions intentionally fall back if the preferred sound doesn't exist.
		if (!arg.startsWith('if "' + m[1] + '" in arena.Sfx.all else ')) names.push(m[1]);
		if (!arg.startsWith('if ')) break;
		const other = arg.match(/^if [^,]*?\belse\s+/);
		if (!other) break;
		arg = arg.slice(other[0].length);
	}
	return names;
}

// The second player on a phone uses Web Audio, with a separate set of cues.
function tower(source) {
	const rows = [];
	let fn = 'setup', bank = false;
	for (const line of source.split('\n')) {
		if (line.startsWith('const SOUNDS = {')) bank = true;
		if (bank && line.startsWith('};')) bank = false;
		fn = line.match(/^(?:async )?(?:function|const) (\w+)/)?.[1] ?? fn;
		const code = line.trim();
		if (bank || /\b(?:tone|rasp)\(/.test(code)) rows.push({at: phone + ' ' + fn, code});
		for (const m of code.matchAll(/\bnoise\(['"](\w+)['"]\)/g))
			rows.push({at: phone + ' ' + fn, code, names: ['phone/' + m[1]]});
	}
	return rows;
}
// Vectors and nested calls in front of a sound name can contain commas.
const soundIndex = new Map([['engine', 1], ['toss', 2], ['on_landing', 2], ['Sfx.on_landing', 2], ['show_blast', 2], ['blast', 4]]);
function soundChoices(method, args) {
	let skip = soundIndex.get(method) ?? 0;
	if (!skip) return choices(args);
	let depth = 0;
	for (const m of args.matchAll(/"(?:\\.|[^"\\])*"|[()[\]{},]/g)) {
		const token = m[0];
		if (token.startsWith('"')) continue;
		if (token === ',') {
			if (!depth && --skip === 0) return choices(args.slice(m.index + 1).trimStart());
		} else if ('([{'.includes(token)) depth++;
		else if (depth) depth--;
		else return method === 'toss' && skip === 1 ? ['mag_drop'] : [];
	}
	return [];
}

function events(file, source) {
	if (file === phone) return tower(source);
	const rows = [];
	let fn = 'setup';
	for (const line of source.split('\n')) {
		fn = line.match(/^\s*(?:static )?func (\w+)/)?.[1] ?? fn;
		const code = line.split('#')[0].trim();
		if (/^(?:static )?func /.test(code)) continue;
		if (/\b(?:report|sound|cue|foot|noise|toll|landing|callout|voices)(?:: \w+)?\s*:?=\s*.*"|\.tell\("(?:heard|noise)"|\bFoley\.(?:CALLS|STRIKE)/.test(code))
			rows.push({at: file + ' ' + fn, code});
		for (const m of code.matchAll(/\b(play(?:_on|_for_all)?|passing|sounds?|speaks|cries|heard|land|reach\.cut|noise|engine|outside_shot|toss|on_landing|show_blast|blast|hush|Sfx\.\w+)(?:\.bind)?\(/g)) {
			const args = code.slice(m.index + m[0].length).trimStart();
			const names = soundChoices(m[1], args);
			rows.push({at: file + ' ' + fn, code, names});
		}
	}
	return rows;
}

const current = new Map(files().filter(f => !synthesis.has(f)).map(f => [f, events(f, read(f))]));
const calls = [...current.values()].flat();
export function checkCalls(names) {
	const bank = read(phone).split('const SOUNDS = {')[1]?.split('\n};')[0] ?? '';
	const known = new Set(names);
	for (const key of bank.matchAll(/^\s*(\w+):/gm)) known.add('phone/' + key[1]);
	const missing = calls.flatMap(e => (e.names ?? []).filter(n => !known.has(n)).map(literal => ({...e, literal})));
	if (missing.length) throw Error('No rendered sound for\n' + missing.map(e => e.at + ' ' + e.literal).join('\n'));
}

if (process.argv[1] === import.meta.filename) {
	const args = process.argv.slice(2);
	const from = args.find(a => !a.startsWith('-'));
	if (!from && !args.includes('--map')) throw Error('Give the reviewed commit from the sound issue or --map');
	if (from) {
		const base = git('rev-parse', '--verify', '--end-of-options', from + '^{commit}');
		const old = new Set(git('ls-tree', '-r', '--name-only', base, 'game', phone).split('\n'));
		const changed = new Set(git('diff', '--no-renames', '--name-only', base, '--', 'game', phone).split('\n').filter(Boolean));
		for (const f of files()) if (!old.has(f)) changed.add(f);
		console.log('Review since', base.slice(0, 10), [...changed].join(' ') || '(no game changes)');
		for (const file of changed) {
			if (synthesis.has(file) || (file !== phone && !file.endsWith('.gd'))) continue;
			const before = old.has(file) ? events(file, git('show', base + ':' + file)) : [];
			const counts = new Map();
			for (const [list, weight] of [[before, -1], [current.get(file) ?? [], 1]]) {
				for (const e of list) {
					const key = e.at + '  ' + e.code;
					counts.set(key, (counts.get(key) ?? 0) + weight);
				}
			}
			for (const [key, count] of counts) if (count) console.log(count > 0 ? '+' : '-', key);
		}
	}
	if (args.includes('--map')) {
		const sites = new Map();
		for (const {names, at} of calls) for (const literal of names ?? []) {
			if (!sites.has(literal)) sites.set(literal, new Set());
			sites.get(literal).add(at);
		}
		for (const name of [...sites.keys()].sort()) console.log(name, [...sites.get(name)].join(', '));
	}
}
