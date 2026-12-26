// Compare the working tree with the last review in the Codex sound issue.
//   node test/sound_changes.mjs <commit> [--map]
// Also lists files to inspect for timing changes, computed names and silent new actions.
import {execFileSync} from 'node:child_process';
import {readFileSync, readdirSync} from 'node:fs';
import {join} from 'node:path';

const cwd = join(import.meta.dirname, '..');
const git = (...args) => execFileSync('git', args, {cwd, encoding: 'utf8'}).trimEnd();
const files = () => readdirSync(join(cwd, 'game')).filter(f => f.endsWith('.gd')).map(f => 'game/' + f);
const synthesis = new Set(['game/sfx.gd', 'game/foley.gd', 'game/shapes.gd']);
const read = file => readFileSync(join(cwd, file), 'utf8');

// Include expressions and bindings in the comparison. Only a complete literal
// argument can be checked against the rendered bank without running the event.
function events(file, source) {
	const rows = [];
	let fn = 'setup';
	for (const line of source.split('\n')) {
		fn = line.match(/^(?:static )?func (\w+)/)?.[1] ?? fn;
		const code = line.split('#')[0].trim();
		if (/^(?:static )?func /.test(code)) continue;
		if (/\b(?:report|sound|cue|foot|noise)(?:: \w+)?\s*:?=\s*.*"|\.tell\("(?:heard|noise)"|\bFoley\.(?:CALLS|STRIKE)/.test(code))
			rows.push({at: file + ' ' + fn, code});
		for (const m of code.matchAll(/\b(play(?:_on|_for_all)?|passing|sound|noise|engine|outside_shot|hush|Sfx\.\w+)(?:\.bind)?\(/g)) {
			const args = code.slice(m.index + m[0].length).trimStart();
			const literal = args.match(m[1] === 'engine' ? /^[^,]+,\s*"(\w+)"\s*[,)]/ : /^"(\w+)"\s*[,)]/)?.[1];
			rows.push({at: file + ' ' + fn, code, literal});
		}
	}
	return rows;
}

const current = new Map(files().filter(f => !synthesis.has(f)).map(f => [f, events(f, read(f))]));
const calls = [...current.values()].flat();
export function checkCalls(names) {
	const missing = calls.filter(e => e.literal && !names.has(e.literal));
	if (missing.length) throw Error('No rendered sound for\n' + missing.map(e => e.at + ' ' + e.literal).join('\n'));
}

if (process.argv[1] === import.meta.filename) {
	const args = process.argv.slice(2);
	const from = args.find(a => !a.startsWith('-'));
	if (!from && !args.includes('--map')) throw Error('Give the reviewed commit from the sound issue or --map');
	if (from) {
		const base = git('rev-parse', '--verify', '--end-of-options', from + '^{commit}');
		const old = new Set(git('ls-tree', '-r', '--name-only', base, 'game').split('\n'));
		const changed = new Set(git('diff', '--no-renames', '--name-only', base, '--', 'game').split('\n').filter(Boolean));
		for (const f of files()) if (!old.has(f)) changed.add(f);
		console.log('Review since', base.slice(0, 10), [...changed].join(' ') || '(no game changes)');
		for (const file of changed) {
			if (synthesis.has(file) || !file.endsWith('.gd')) continue;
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
		for (const {literal, at} of calls) if (literal) {
			if (!sites.has(literal)) sites.set(literal, new Set());
			sites.get(literal).add(at);
		}
		for (const name of [...sites.keys()].sort()) console.log(name, [...sites.get(name)].join(', '));
	}
}
