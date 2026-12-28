// A hint for Claude Code: which note belongs to the script a command has just read or changed. Claude Code runs this file after each command (.claude/settings.json).
// The Read tool brings the note along (.claude/rules), but sed, grep and cat don't, and two of three helpers changed code without all the right notes.
// Says each note once in two hours to each helper, never blocks anything, and says nothing for a search through many scripts.
import {execFileSync} from 'node:child_process';
import {readFileSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';

const MANY = 5, AGAIN = 2 * 3600e3; // scripts in one command; milliseconds until the same hint comes again, because a long conversation gets summed up and forgets
const call = JSON.parse(readFileSync(0, 'utf8')), what = call.tool_input ?? {};
const said = call.tool_name === 'Bash' ? what.command ?? '' : what.file_path ?? '';
const scripts = [...new Set(said.match(/\bgame\/\w+\.(?:gd|html|gdshaderinc)\b/g))], opened = [...said.matchAll(/\bnotes\/([\w-]+\.md)\b/g)].map(m => 'notes/' + m[1]);
if (!opened.length && (!scripts.length || scripts.length > MANY)) process.exit(0);
const file = join(tmpdir(), `gravescraper-notes-${call.session_id}-${call.agent_id ?? 'main'}`.replace(/[^\w/.-]/g, '')), now = Date.now();
let known = {};
try { known = JSON.parse(readFileSync(file, 'utf8')); } catch {}
const fresh = note => now - (known[note] ?? 0) > AGAIN, hints = [];
for (const note of opened) known[note] = now;
if (scripts.length && scripts.length <= MANY) {
	const answer = execFileSync('node', [resolve(import.meta.dirname, '../test/check_notes.mjs'), ...scripts], {encoding: 'utf8'}).split('\n');
	const about = Object.fromEntries(answer.filter(l => l.startsWith('  ')).map(l => l.trim().split(/: (.*)/)));
	for (const [, script, all] of answer.map(l => l.match(/^(\S+): (notes\/.+)/)).filter(Boolean)) {
		const notes = all.split(', ').filter(fresh);
		if (notes.length && call.tool_name === 'Bash') hints.push(`${script}: ${notes.map(n => `${n}, "${about[n]}"`).join(' and ')}`);
		for (const n of all.split(', ')) known[n] = now; // the Read tool has brought the note along
	}
}
writeFileSync(file, JSON.stringify(known));
if (hints.length) console.log(JSON.stringify({hookSpecificOutput: {hookEventName: 'PostToolUse', additionalContext: `Read the note before you change the script (how the part works, why, and what broke before).\n${hints.join('\n')}`}}));
