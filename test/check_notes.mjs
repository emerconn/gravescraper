// The notes in notes/, which say how each part of the game works and why.
//   node test/check_notes.mjs game/edge.gd web/tower.js    which notes the named files belong to: read the notes before you change a file
//   node test/check_notes.mjs                              whether everything is in order (the suite `notes`)
// Claude Code loads a note automatically when Claude Code opens a file in the note's `paths`, through .claude/rules, which is a link to notes/.
// Codex reads only AGENTS.md automatically, and once got no more than the first 32 kB of 164, so AGENTS.md has to stay short.
import {groups} from './groups.mjs';
import {existsSync, readFileSync, readdirSync, readlinkSync, statSync} from 'node:fs';
import {relative, resolve} from 'node:path';
const MAIN = 20000, NOTE = 24000; // bytes
const root = resolve(import.meta.dirname, '..');
process.chdir(root);
// The same patterns Claude Code understands: ** any folders, * anything in one, {a,b} either.
const pattern = p => RegExp('^' + p.replace(/[.+^$()|[\]\\]/g, '\\$&').replace(/\*\*\/?|\*|\{|\}|,/g, m => ({'*': '[^/]*', '{': '(?:', '}': ')', ',': '|'})[m] ?? '.*') + '$');
const matches = (file, p) => pattern(p).test(file);
const files = readdirSync('.').filter(f => statSync(f).isFile()).concat(...['game', 'web', 'test', '.github'].map(d => readdirSync(d, {recursive: true}).map(f => `${d}/${f}`)));
const notes = readdirSync('notes').filter(f => f.endsWith('.md')).map(f => {
	const text = readFileSync('notes/' + f, 'utf8');
	const head = text.match(/^---\npaths:\n((?:  - ".+"\n)+)---\n/);
	return {file: 'notes/' + f, text, paths: head ? [...head[1].matchAll(/"(.+)"/g)].map(m => m[1]) : []};
});
const of = file => notes.filter(n => n.paths.some(p => matches(file, p)));
const asked = process.argv.slice(2);
if (asked.length) {
	for (const a of asked) {
		const file = relative(root, resolve(process.env.INIT_CWD ?? root, a));
		console.log(`${file}: ${of(file).map(n => n.file).join(', ') || (/(sfx|foley|shapes)\.gd$/.test(file) ? 'SOUND.md' : 'no note')}`);
	}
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
	if (!main.includes(`](${n.file})`)) wrong.push(`${n.file} isn't in the list in AGENTS.md`);
	for (const p of n.paths) if (!files.some(f => matches(f, p))) wrong.push(`${n.file}: there's no ${p}`);
}
for (const m of main.matchAll(/\]\((notes\/[^)]+)\)/g)) if (!existsSync(m[1])) wrong.push(`AGENTS.md lists ${m[1]}, which isn't there`);
for (const f of files.filter(f => /^game\/[^/]+\.gd$|^web\/[^/]+\.(js|html)$/.test(f))) {
	if (/(sfx|foley|shapes)\.gd$/.test(f)) continue; // SOUND.md
	const owners = of(f);
	if (!owners.length) wrong.push(`${f} belongs to no note: add the file to the paths of a note, with a line in the note's table`);
	else if (f.startsWith('game/') && !owners.some(n => n.text.includes('`' + f + '`'))) wrong.push(`${f} has no line in the table of ${its.map(n => n.file).join(' or ')}`);
	else if (f.startsWith('game/') && !main.includes('`' + f.slice(5, -3) + '`')) wrong.push(`${f} isn't in the list in AGENTS.md`);
}
// And every suite runs on GitHub after a push, once: publishing only ran 7 of 81 for two days, because nobody had added the new suites.
const suites = readFileSync('test.sh', 'utf8').match(/\|\| SUITES="([^"]+)"/)[1].split(' ').filter(s => s !== 'web');
const there = Object.values(groups).flatMap(g => g.split(' '));
for (const s of suites) if (there.filter(t => t === s).length !== 1) wrong.push(`the suite ${s} has to be in exactly one group of test/groups.mjs`);
for (const t of there) if (!suites.includes(t)) wrong.push(`test/groups.mjs runs ${t}, which isn't in test.sh`);
for (const w of wrong) console.log('FAIL notes: ' + w);
if (!wrong.length) console.log(`PASS notes: AGENTS.md has ${size('AGENTS.md')} bytes, and every file has a note (${notes.length})`);
process.exit(wrong.length ? 1 : 0);
