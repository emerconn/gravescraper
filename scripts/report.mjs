#!/usr/bin/env node
// What a run on GitHub says, on one page: what is broken and why, which systems played together, what failed only by chance, and what takes longest.
//   node scripts/report.mjs                           the newest run of "Check the game" on main
//   node scripts/report.mjs <branch, run or link>     another run, also while the run is still going
//   node scripts/report.mjs <...> wait                says at once what breaks, and the whole page at the end
//   node scripts/report.mjs <...> chaos               everything the suite said, wherever the suite failed, also by chance
//   node scripts/report.mjs flaky 20                  which suites fail by chance: over the newest 20 runs on main, how often the first try failed, and at which check most
// The job "Result" of the workflow puts the same page on the page of the run.
import {execFile, spawnSync} from 'node:child_process';

// With the account that owns the repo, when several accounts are logged in: in a script gh would take the active account, which may be the one for work.
const ask = (...words) => spawnSync(words[0], words.slice(1), {encoding: 'utf8'}).stdout?.trim();
const owner = ask('git', 'remote', 'get-url', 'origin')?.match(/[:/]([^:/]+)\/[^/]+$/)?.[1];
const token = process.env.GH_TOKEN || ask('gh', 'auth', 'token', '--user', owner);
if (token) process.env.GH_TOKEN = token;

const gh = (...words) => new Promise((done, no) => execFile('gh', words, {maxBuffer: 1e9}, (e, out) => e ? no(e) : done(out)));
const api = async (path, left = 3) => { // GitHub doesn't know a new run for some seconds, and an error here would take away the branch of try.sh in the middle of the run
	let full = false; // GitHub answers 5,000 questions an hour, for all agents together: twelve agents used that up at one o'clock at night (2026-12-31)
	try { return JSON.parse(await gh('api', 'repos/{owner}/{repo}/actions/' + path)); } catch (e) { full = /rate limit/.test(e.message + e.stderr); if (!left) throw e; }
	await new Promise(r => setTimeout(r, full ? 60000 : 3000));
	return api(path, left - (full ? 0.05 : 1) > 0 ? left - (full ? 0.05 : 1) : 0);
};
const [which = 'main', word] = process.argv.slice(2), wait = word === 'wait', flaky = which === 'flaky';
const id = flaky ? 'many' : which.match(/runs\/(\d+)|^(\d{6,})$/)?.slice(1).find(Boolean) ?? (await api(`workflows/check.yml/runs?per_page=1&branch=${encodeURIComponent(which)}`)).workflow_runs[0]?.id;
if (!id) { console.log(`There is no run for ${which}.`); process.exit(1); }

// What the log of one machine says: {suites: [{name, well, seconds, lines}], pairs: [{well, host, guest, why}], errors}
function read(log) {
	const said = {suites: [], pairs: [], errors: []};
	let suite = null;
	for (const line of log.split('\n').map(l => l.replace(/^\uFEFF?\S+Z /, '').replace(/\x1b\[[\d;]*[A-Za-z]|[^\P{Cc}\t]/gu, '').trimEnd())) {
		const [, name, well, seconds] = line.match(/^##\[group\](\w+) (passed|FAILED) \((\d+) s\)$/) ?? [];
		if (name) said.suites.push(suite = {name, well: well === 'passed', seconds: +seconds, lines: []});
		else if (line.startsWith('##[endgroup]')) suite = null;
		else if (suite) suite.lines.push(line);
		const [, fine, host, guest, why] = line.match(/^(PASS|FAIL) (\w+) hosts, (\w+) joins(?:: (.+))?$/) ?? [];
		if (fine) said.pairs.push({well: fine === 'PASS', host, guest, why});
		if (/^##\[error\]/.test(line) && !/exit code/.test(line)) said.errors.push(line.slice(9));
	}
	return said;
}

const logs = new Map(), tries = new Map(); // GitHub hands out the log of a job some seconds after the result
async function look(id) {
	const [run, first] = await Promise.all([api('runs/' + id), api(`runs/${id}/jobs?per_page=100`)]), jobs = first.jobs;
	for (let n = 2; jobs.length < first.total_count && n < 9; n++) jobs.push(...(await api(`runs/${id}/jobs?per_page=100&page=${n}`)).jobs); // TIMES=8 of everything
	const work = jobs.filter(j => j.name !== 'Result' && j.conclusion !== 'skipped'), ended = work.filter(j => j.conclusion);
	await Promise.all(ended.filter(j => !logs.has(j.id)).map(async j => {
		const path = `repos/{owner}/{repo}/actions/jobs/${j.id}/logs`, n = (tries.get(j.id) ?? 0) + 1;
		const log = await gh('api', '--allow-escape-sequences', path).catch(() => gh('api', path)).catch(() => ''); // an older gh doesn't know the option
		tries.set(j.id, n);
		if (log.includes('Complete job') || log.includes('Cleaning up') || n > 5) logs.set(j.id, read(log));
	}));
	const done = ended.filter(j => logs.has(j.id));
	const suites = [], pairs = new Map(), broken = [];
	for (const j of done) {
		const log = logs.get(j.id), before = broken.length;
		for (const s of log.suites) {
			suites.push(s);
			const why = s.lines.filter(l => /^(FAIL|SCRIPT ERROR)/.test(l)).map(l => l.replace(/^FAIL /, ''));
			if (!s.well) broken.push({what: s.name, job: j, why: why.length ? why : s.lines.filter(Boolean).slice(-3), again: true});
		}
		for (const p of log.pairs) pairs.set(p.host + p.guest, {...p, job: j}); // the second try counts
		for (const p of pairs.values()) if (p.job === j && !p.well) broken.push({what: `${p.host} hosts, ${p.guest} joins`, job: j, why: [p.why ?? 'no reason']});
		if (j.conclusion !== 'success' && broken.length === before) broken.push({what: j.name, job: j, why: log.errors.length ? log.errors.slice(0, 5) : [`${j.conclusion}: the log says no more`]});
	}
	return {run, work, done, suites, pairs: [...pairs.values()], broken, over: done.length === work.length && (run.status === 'completed' || work.length > 1), late: ended.length > done.length};
}

const cut = text => text.length > 300 ? text.slice(0, 300) + ' …' : text;
const list = (b, link) => `- **${b.what}**${link ? ` ([${b.job.name}](${b.job.html_url}))` : ` (${b.job.name})`}\n${b.why.slice(0, 6).map(w => '  - ' + cut(w)).join('\n')}`;
function page({run, work, done, suites, pairs, broken, over}, files, link) {
	const seconds = Math.round((Math.max(...done.map(j => Date.parse(j.completed_at)), 0) - Date.parse(run.run_started_at)) / 1000), out = [];
	const add = (title, ...lines) => out.push(`\n## ${title}\n`, ...lines);
	out.push(broken.length ? `# ${broken.length === 1 ? '1 thing is' : broken.length + ' things are'} broken` : over ? '# Everything works' : '# Nothing is broken so far');
	out.push(`\n${over ? `${Math.floor(seconds / 60)} min ${seconds % 60} s` : `${done.length} of ${work.length} machines are done`}, ${suites.length} suites, ${run.head_branch} ${run.head_sha.slice(0, 8)}: ${run.display_title}${link ? '' : '\n' + run.html_url}`);
	if (broken.length) {
		add('Broken', ...broken.map(b => list(b, link)));
		const names = [...new Set(broken.filter(b => b.again).map(b => b.what))].slice(0, 6).join(' ');
		if (names) out.push(`\nThe same here: \`SUITES="${names}" scripts/test.sh\`. How often on GitHub: \`TIMES=10 scripts/try.sh ${names}\``);
	}
	if (files.length) add('The apps', files.map(f => `[${f.name.replace('Gravescraper for ', '')}](${run.html_url}/artifacts/${f.id})`).join(' · '));
	if (pairs.length) {
		const guests = [...new Set(pairs.map(p => p.guest))].sort(), hosts = [...new Set(pairs.map(p => p.host))].sort();
		const cell = (h, g) => { const p = pairs.find(p => p.host === h && p.guest === g); return p ? p.well ? 'works' : '**broken**' : '-'; };
		add('Played together', `| Host | ${guests.map(g => g + ' joins').join(' | ')} |`, `|---|${guests.map(() => '---|').join('')}`, ...hosts.map(h => `| ${h} | ${guests.map(g => cell(h, g)).join(' | ')} |`));
	}
	const chance = suites.filter(s => s.well && s.lines.some(l => l.startsWith('ONCE'))), times = (all, name) => all.filter(s => s.name === name).length; // and the second time all was well
	const again = [...new Set(chance.map(s => s.name))].map(name => {
		const ran = times(suites, name), why = chance.filter(s => s.name === name).map(s => s.lines.find(l => l.startsWith('ONCE')).replace(/^ONCE, so \w+ runs again: /, ''));
		return `- **${name}**${ran > 1 ? ` (${why.length} of ${ran})` : ''}: ${[...new Set(why)].slice(0, 4).map(cut).join('; ')}`;
	});
	if (again.length) add('Failed once, by chance', ...again);
	const longest = suites.filter(s => !suites.some(o => o.name === s.name && o.seconds > s.seconds));
	if (longest.length > 5) add('The longest suites', longest.sort((a, b) => b.seconds - a.seconds).slice(0, 5).map(s => `${s.name} ${s.seconds} s`).join(' · '));
	return out.join('\n');
}

if (flaky) {
	const many = +word || 20, runs = (await api('workflows/check.yml/runs?branch=main&status=completed&per_page=100')).workflow_runs.filter(r => r.conclusion !== 'cancelled').slice(0, many);
	const all = new Map(); // suite: {ran, why: {check: how often}}
	for (const run of runs) {
		for (const s of (await look(run.id)).suites) {
			const of = all.get(s.name) ?? all.set(s.name, {ran: 0, bad: 0, why: {}}).get(s.name), first = s.lines.find(l => /^(ONCE|FAIL|SCRIPT ERROR)/.test(l));
			of.ran++;
			if (s.well && !first?.startsWith('ONCE')) continue;
			const why = (first ?? 'no reason').replace(/^(ONCE, so \w+ runs again: |FAIL )/, '').replace(/-?\d[\d.]*/g, '#').slice(0, 120);
			of.bad++;
			of.why[why] = (of.why[why] ?? 0) + 1;
		}
		logs.clear();
	}
	const weak = [...all].filter(([, s]) => s.bad).sort((a, b) => b[1].bad / b[1].ran - a[1].bad / a[1].ran);
	console.log(`# The first try failed, in ${runs.length} runs on main since ${runs.at(-1).created_at.slice(0, 16).replace('T', ' ')}\n`);
	for (const [name, s] of weak) console.log(`- **${name}** ${s.bad} of ${s.ran}: ${Object.entries(s.why).sort((a, b) => b[1] - a[1]).slice(0, 2).map(([why, n]) => `${why} (${n})`).join('; ')}`);
	process.exit(0);
}
let now = await look(id);
for (const told = new Set(); now.late || wait && !now.over; now = await look(id)) {
	for (const b of now.broken) if (!told.has(b.what)) { told.add(b.what); console.log('BROKEN ' + list(b).slice(2)); }
	await new Promise(r => setTimeout(r, process.env.GITHUB_ACTIONS ? now.late ? 2000 : 10000 : 20000));
}
if (word && !wait) {
	const all = now.suites.filter(s => s.name === word), bad = all.filter(s => !s.well || s.lines.some(l => l.startsWith('ONCE')));
	for (const s of bad) console.log(`# ${s.name} ${s.well ? 'failed once' : 'FAILED'}\n${s.lines.filter(Boolean).join('\n')}\n`);
	console.log(all.length ? `${word}: ${bad.length} of ${all.length} failed at least once` : `The suite ${word} didn't run there.`);
	process.exit(0);
}
const files = (await api(`runs/${id}/artifacts`)).artifacts.filter(f => f.name.startsWith('Gravescraper for') && !f.expired);
console.log(page(now, files, !!process.env.GITHUB_ACTIONS));
process.exit(now.broken.length ? 1 : 0);
