// Nouns only: no comment, note, test message or text in the game may say a pronoun, because the user can't tell who or what a pronoun means.
//   node test/check_words.mjs                 every pronoun in the repo, with the file and the line (part of the suite `notes`)
//   node test/check_words.mjs game/edge.gd    only in these files
// Without a file, also the first line of every commit that isn't on main yet and can still be changed: the word the line begins with, and pronouns.
// The test looks at comments, at sentences in quotes, at Markdown, and at the names of variables and functions: no `over_it`, no `them`.
import {execFileSync} from 'node:child_process';
import {lstatSync, readFileSync} from 'node:fs';
import {relative, resolve} from 'node:path';
const words = 'it|its|it.s|it.d|it.ll|itself|they|them|their|theirs|they.re|they.ve|they.d|they.ll|themselves|he|him|his|himself|he.s|he.d|he.ll|she|her|hers|herself|she.s|those|these|whoever|whomever|whom|somebody|someone|somebody.s|someone.s|one.s|ones|that.s'.replaceAll('.', "'");
const pronoun = RegExp(`(?<![\\w$.%{/\`-])(?:${words})(?![\\w\`(\\[=]|\\.[a-z_])`, 'gi');
export const pronouns = text => text.replace(/`[^`]*`/g, '`x`').replace(/\\n/g, '\n').match(pronoun) ?? [];

// "Half as long again" reads like a loss, and the user was furious twice (2026-12-31). Say "50% longer".
const again = /\b(?:as (?!deeply)[a-z]+(?: [a-z]+)? again|half again)\b/i;

// Where a file has text for people: [from, to] of each comment, each sentence in quotes and each line of Markdown.
export function texts(file, t) {
	const all = [], lines = (from, part) => { for (const m of part.matchAll(/[^\n]+/g)) all.push([from + m.index, from + m.index + m[0].length]); };
	if (file.endsWith('.md')) {
		let at = 0, code = false, head = t.startsWith('---\n');
		t.split('\n').forEach((line, i) => {
			if (head && i && line === '---') head = false;
			else if (!head) {
				if (line.startsWith('```')) code = !code;
				else if (!code) all.push([at, at + line.length]);
			}
			at += line.length + 1;
		});
		return all;
	}
	if (file.endsWith('.html')) {
		let at = 0;
		for (const m of t.matchAll(/<(script|style)[^>]*>([^]*?)<\/\1>/g)) {
			lines(at, t.slice(at, m.index));
			const from = m.index + m[0].indexOf('>') + 1;
			for (const [a, b] of texts('x.js', m[2])) all.push([a + from, b + from]);
			at = m.index + m[0].length;
		}
		lines(at, t.slice(at));
		return all;
	}
	const js = /\.(m?js|jsonc?)$/.test(file), gd = file.endsWith('.gd'), shell = /\.(sh|ya?ml)$|Dockerfile$/.test(file);
	const end = i => { const e = t.indexOf('\n', i); return e < 0 ? t.length : e; };
	let before = '';
	for (let i = 0; i < t.length;) {
		const c = t[i];
		if (!js && c === '#' && (gd || !i || /\s/.test(t[i - 1]))) { all.push([i + 1, end(i)]); i = end(i); continue; }
		if (js && t.startsWith('//', i) && t[i - 1] !== ':') { all.push([i + 2, end(i)]); i = end(i); continue; }
		if (js && t.startsWith('/*', i)) { const e = t.indexOf('*/', i); lines(i + 2, t.slice(i + 2, e)); i = e + 2; continue; }
		if (t.startsWith('"""', i)) { // a long text, or a shader
			const e = t.indexOf('"""', i + 3);
			if (!/[{;]/.test(t.slice(i, e))) { lines(i + 3, t.slice(i + 3, e)); i = e + 3; continue; }
			for (const m of t.slice(i + 3, e).matchAll(/\/\/([^\n]*)/g)) all.push([i + 5 + m.index, i + 5 + m.index + m[1].length]);
			i = e + 3; continue;
		}
		if (js && c === '`') {
			let j = i + 1;
			while (j < t.length && t[j] !== '`') j += t[j] === '\\' ? 2 : 1;
			all.push([i + 1, j]); i = j + 1; continue;
		}
		if ((c === '"' || c === "'") && !((js || shell) && c === "'" && /[\w]/.test(t[i - 1] ?? ''))) {
			let j = i + 1;
			while (j < t.length && t[j] !== c && !(t[j] === '\n' && !shell)) j += t[j] === '\\' ? 2 : 1;
			if (!/^[\w./-]*$/.test(t.slice(i + 1, j)) && !file.endsWith('shapes.gd')) all.push([i + 1, j]); // shapes.gd has measured numbers in quotes
			i = j + 1; continue;
		}
		if (js && c === '/' && '(,=:[!&|?{};\n'.includes(before)) { // a regular expression
			const m = /\/(?:\\.|\[(?:\\.|[^\]\\])*\]|[^/\\\n])+\/[a-z]*/y;
			m.lastIndex = i;
			const hit = m.exec(t);
			if (hit) { i += hit[0].length; before = '/'; continue; }
		}
		if (!/\s/.test(c) || c === '\n') before = c;
		i++;
	}
	return all;
}

if (import.meta.filename === process.argv[1]) {
	const root = resolve(import.meta.dirname, '..'), asked = process.argv.slice(2).map(f => relative(root, resolve(f)));
	process.chdir(root);
	const ignored = /\.(tscn|import|png|jpg)$|assetsignore|_headers$|^test\/check_words\.mjs$|^CHANGELOG\.md$/; // the changelog is made of the commits
	const files = asked.length ? asked : ['game', 'store', 'test', 'scripts', 'notes', '.github', '.codex', '.'].flatMap(d => list(d));
	const alone = new Set(words.replaceAll("'", '_').split('|'));
	let wrong = 0;
	for (const f of files) {
		if (ignored.test(f) || lstatSync(f).isSymbolicLink()) continue;
		const t = readFileSync(f, 'utf8');
		const code = [...Array(t.length)].map((_, k) => t[k]);
		for (const [a, b] of texts(f, t)) {
			const bad = pronouns(t.slice(a, b));
			if (again.test(t.slice(a, b)) && ++wrong) console.log(`FAIL words: ${f}:${t.slice(0, a).split('\n').length} says "${t.slice(a, b).match(again)[0]}". Write how much in percent, as in "50% longer": ${t.slice(a, b).trim().slice(0, 120)}`);
			for (let k = a; k < b; k++) if (code[k] !== '\n') code[k] = ' ';
			if (bad.length && wrong++ < (process.env.ALL ? 1e9 : 40)) console.log(`FAIL words: ${f}:${t.slice(0, a).split('\n').length} says "${bad.join('", "')}", so nobody knows who or what is meant. Write the noun: ${t.slice(a, b).trim().slice(0, 120)}`);
		}
		if (!/\.(gd|m?js|html)$/.test(f) || f.endsWith('shapes.gd')) continue;
		for (const m of code.join('').matchAll(/(?<![\w$%@])[A-Za-z_]\w*/g)) {
			if (m[0].toLowerCase().split('_').some(part => alone.has(part)) && wrong++ < (process.env.ALL ? 1e9 : 40)) console.log(`FAIL words: ${f}:${t.slice(0, m.index).split('\n').length} has a name with a pronoun: ${m[0]}. Name the variable or function after a noun`);
		}
	}
	if (!asked.length) {
		for (const author of commits('%ae')) if (!author.endsWith('@users.noreply.github.com') && ++wrong) console.log('FAIL words: the author of a commit has a private address, and everybody can read the address. Set user.email as in the other commits, then git commit --amend --reset-author');
		for (const commit of commits()) {
			if (!/^(feat|fix|chore|docs|test|ci|refactor)!?: /.test(commit) && ++wrong) console.log(`FAIL words: a commit has to begin with feat:, fix:, chore:, docs:, test:, ci: or refactor: (notes/releases.md, git commit --amend): ${commit}`);
			if (pronouns(commit).length && ++wrong) console.log(`FAIL words: a commit says "${pronouns(commit).join('", "')}", and players may read the line. Write the noun: ${commit}`);
		}
	}
	console.log(wrong ? `FAIL words: ${wrong} texts and names with pronouns` : 'PASS words: no pronoun in any comment, note, text or name');
	process.exit(wrong ? 1 : 0);
}
// The first lines, or the authors, of the commits that aren't on main yet. GitHub's machines get no history and don't know main, so nothing is checked there.
function commits(what = '%s') {
	try { return execFileSync('git', ['log', '--format=' + what, 'origin/main..HEAD'], {encoding: 'utf8', stdio: 'pipe'}).split('\n').filter(Boolean); } catch { return []; }
}
// Every file git knows or would take.
function list(d) {
	return execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard', d === '.' ? ':(glob)*' : d], {encoding: 'utf8'}).split('\n').filter(Boolean);
}
