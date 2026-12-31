// The notes in notes/, which say how each part of the game works and why.
//   node test/check_notes.mjs game/edge.gd game/hud.gd  which notes the named files belong to, and what each note is about: read the notes before you change a file
//   node test/check_notes.mjs "tower sign" crow            which notes and scripts belong to the words of the user
//   node test/check_notes.mjs                              whether everything is in order (the suite `notes`)
// Claude Code loads a note automatically when Claude Code opens a file in the note's `paths`, through .claude/rules, which is a link to notes/.
// Claude Code gets no note from sed, grep or cat.
// Codex reads only AGENTS.md automatically, and once got no more than the first 32 kB of 164, so AGENTS.md has to stay short.
import {groups} from './groups.mjs';
import {existsSync, readFileSync, readdirSync, readlinkSync, statSync} from 'node:fs';
import {dirname, relative, resolve} from 'node:path';
const MAIN = 19500, NOTE = 12000, LINE = 900; // bytes. A note is loaded whole, and a search returns whole lines: both have to stay short
const root = resolve(import.meta.dirname, '..');
process.chdir(root);
// The same patterns Claude Code understands: ** any folders, * anything in one, {a,b} either.
const pattern = p => RegExp('^' + p.replace(/[.+^$()|[\]\\]/g, '\\$&').replace(/\*\*\/?|\*|\{|\}|,/g, m => ({'*': '[^/]*', '{': '(?:', '}': ')', ',': '|'})[m] ?? '.*') + '$');
const matches = (file, p) => pattern(p).test(file);
const files = readdirSync('.').filter(f => statSync(f).isFile()).concat('.claude/settings.json', ...['game', 'store', 'test', 'scripts', '.github'].map(d => readdirSync(d, {recursive: true}).map(f => `${d}/${f}`)), ...readdirSync('meet').map(f => 'meet/' + f));
const notes = readdirSync('notes').filter(f => f.endsWith('.md')).map(f => {
	const text = readFileSync('notes/' + f, 'utf8');
	const head = text.match(/^---\npaths:\n((?:  - ".+"\n)+)---\n/);
	return {file: 'notes/' + f, text, paths: head ? [...head[1].matchAll(/"(.+)"/g)].map(m => m[1]) : []};
});
const of = file => notes.filter(n => n.paths.some(p => matches(file, p)));
const asked = process.argv.slice(2);
if (asked.length) {
	const about = new Map();
	const list = readFileSync('AGENTS.md', 'utf8').split('\n').filter(l => /^- \*\*[a-z-]+\*\*:/.test(l));
	for (const a of asked) {
		const file = relative(root, resolve(process.env.INIT_CWD ?? root, a));
		if (!existsSync(file) && !/[/.]/.test(a)) { // words of the user: whole words only, or "crow" finds every crowd
			const word = RegExp('(?<![a-z])(?:' + a.toLowerCase().trim().split(/[\s,]+/).map(w => w.replace(/[^a-z0-9-]/g, '') + "(?:e?s|'s)?").join('|') + ')(?![a-z])', 'gi');
			const words = a.trim().split(/[\s,]+/).length;
			const hits = text => new Set([...text.matchAll(word)].map(m => m[0].toLowerCase().replace(/(e?s|'s)$/, ''))).size / words; // how many of the words are there
			const best = notes.map(n => {
				const rows = n.text.split('\n').filter(l => /^\| `[^|]+` \|/.test(l)).map(l => [hits(l), l.match(/`([^`]+)`/)[1]]).sort((x, y) => y[0] - x[0]);
				const line = list.find(l => l.startsWith(`- **${n.file.slice(6, -3)}**:`)) ?? '';
				const often = [...n.text.matchAll(word)].length;
				return {n, row: rows[0]?.[0] ? rows[0][1] : '', often, score: 4 * hits(line) + 3 * hits(n.text.match(/^# .+/m)?.[0] ?? '') + 3 * (rows[0]?.[0] ?? 0) + 2 * hits(n.text) + Math.min(often, 40) / 20};
			}).filter(b => b.often).sort((x, y) => y.score - x.score).slice(0, 5);
			console.log(`"${a}":${best.length ? '' : ' in no note'}`);
			for (const b of best) console.log(`  ${b.n.file}: ${b.n.text.match(/^# (.+)/m)?.[1]}${b.row ? ' -> ' + b.row : ''} (${b.often} times)`);
			continue;
		}
		const found = of(file);
		for (const n of found) about.set(n.file, `${n.text.match(/^# (.+)/m)?.[1]} (${Math.ceil(n.text.length / 1000)} kB)`);
		console.log(`${file}: ${found.map(n => n.file).join(', ') || (/(sfx|sounds|foley|shapes)\.gd$/.test(file) ? 'SOUND.md' : 'no note')}`);
	}
	for (const [note, text] of about) console.log(`  ${note}: ${text}`);
	process.exit(0);
}
const wrong = [];
const main = readFileSync('AGENTS.md', 'utf8');
const size = f => statSync(f).size;
if (size('AGENTS.md') > MAIN) wrong.push(`AGENTS.md has ${size('AGENTS.md')} bytes, and ${MAIN} is the most: text about one part of the game belongs in the note of the part`);
if (!existsSync('.claude/rules') || readlinkSync('.claude/rules') !== '../notes') wrong.push('.claude/rules is no link to ../notes any more, so Claude Code gets no notes');
for (const n of notes) {
	if (!n.paths.length) wrong.push(`${n.file} doesn't begin with a list of paths, like the other notes`);
	if (size(n.file) > NOTE) wrong.push(`${n.file} has ${size(n.file)} bytes, and ${NOTE} is the most: make two notes of the file`);
	n.text.split('\n').forEach((line, i) => { if (Buffer.byteLength(line) > LINE) wrong.push(`${n.file}:${i + 1} has ${Buffer.byteLength(line)} bytes in one line, and ${LINE} is the most: one fact, one line`); });
	if (!main.includes(`- **${n.file.slice(6, -3)}**`)) wrong.push(`${n.file} isn't in the list in AGENTS.md`);
	for (const p of n.paths) if (!files.some(f => matches(f, p))) wrong.push(`${n.file}: there's no ${p}`);
}
for (const [, name] of main.matchAll(/^- \*\*([a-z-]+)\*\*:/gm)) if (!existsSync(`notes/${name}.md`)) wrong.push(`AGENTS.md lists notes/${name}.md, which isn't there`);
// `drop` in `gore.gd`: the name has to be in that script. When enemy.gd, player.gd and arena.gd were split, a dozen notes and comments pointed to the old place.
const code = new Map(files.filter(f => /^(game|test)\/.+\.(gd|mjs|html)$/.test(f)).map(f => [f.split('/').pop(), readFileSync(f, 'utf8')]));
for (const [file, text] of [['AGENTS.md', main], ...notes.map(n => [n.file, n.text])]) {
	for (const [, name, script] of text.matchAll(/`(\w+)`(?:\(\))? in `(?:game\/|test\/)?(\w+\.\w+)`/g)) {
		if (code.has(script) && !RegExp(`\\b${name}\\b`).test(code.get(script))) wrong.push(`${file}: there's no ${name} in ${script}`);
	}
	for (const [, script] of text.matchAll(/`(\w+\.gd)`/g)) if (!code.has(script) && !files.some(f => f.endsWith('/' + script))) wrong.push(`${file}: there's no script ${script}`);
}
// Links from one text to another, which break when a note is split
for (const [file, text] of [['AGENTS.md', main], ['README.md', readFileSync('README.md', 'utf8')], ...notes.map(n => [n.file, n.text])]) {
	for (const [, to] of text.matchAll(/\]\(([^)#:]+\.md)\)/g)) if (!existsSync(resolve(dirname(file), to))) wrong.push(`${file} links to ${to}, which isn't there`);
}
for (const f of files.filter(f => /^game\/[^/]+\.(gd|html)$/.test(f))) {
	if (/(sfx|sounds|foley|shapes)\.gd$/.test(f)) continue; // SOUND.md
	const owners = of(f);
	if (!owners.length) wrong.push(`${f} belongs to no note: add the file to the paths of a note, with a line in the note's table`);
	else if (f.startsWith('game/') && !owners.some(n => n.text.includes('`' + f + '`'))) wrong.push(`${f} has no line in the table of ${owners.map(n => n.file).join(' or ')}`);
	else if (f.startsWith('game/') && !main.includes('`' + f.slice(5).replace('.gd', '') + '`')) wrong.push(`${f} isn't in the list in AGENTS.md`);
}
for (const f of files.filter(f => /^test\/.+\.(gd|mjs|sh)$/.test(f))) if (!of(f).length) wrong.push(`${f} belongs to no note: add the file to the paths of a note`);
// Every suite stands once in the list of suites, and the script is there.
const suites = groups.flatMap(g => g.suites);
for (const {script, suite} of suites) {
	if (suites.filter(s => s.suite === suite).length > 1) wrong.push(`the suite ${suite} stands twice in test/suites.txt`);
	if (!['check', 'coop'].includes(script) && !existsSync(`test/test_${script}.gd`)) wrong.push(`test/suites.txt: there's no test/test_${script}.gd for the suite ${suite}`);
}
for (const w of wrong) console.log('FAIL notes: ' + w);
if (!wrong.length) console.log(`PASS notes: AGENTS.md has ${size('AGENTS.md')} bytes, and every file has a note (${notes.length})`);
process.exit(wrong.length ? 1 : 0);
