// Which suites run together on one of GitHub's machines (.github/workflows/check.yml), from test/suites.txt. SUITES="edge carry" takes only edge and carry, five suites on
// a machine, and TIMES=10 runs everything ten times, to find out how rare a failure is.
import {readFileSync} from 'node:fs';

export const groups = readFileSync(new URL('suites.txt', import.meta.url), 'utf8').split('\n').filter(line => /^[^#].*: /.test(line)).map(line => {
	const [name, suites] = line.split(': ');
	return {name, suites: suites.split(' ').map(s => ({script: s.split(':')[0], suite: s.split(':')[1]}))};
});

export function machines(only = '', times = 1) {
	const all = groups.filter(g => g.name !== 'Quick look').map(g => ({name: g.name, suites: g.suites.map(s => s.suite)}));
	const known = groups.flatMap(g => g.suites.map(s => s.suite)), want = only.split(/\s+/).filter(Boolean), none = want.filter(s => !known.includes(s));
	if (none.length) throw Error(`There is no suite ${none.join(', ')}. All suites are in test/suites.txt.`);
	const once = want.length ? Array.from({length: Math.ceil(want.length / 5)}, (_, i) => want.slice(i * 5, i * 5 + 5)).map(suites => ({name: suites.join(', '), suites})) : all;
	return Array.from({length: times}, (_, i) => once.map(m => ({name: times > 1 ? `${m.name} (${i + 1})` : m.name, suites: m.suites.join(' ')}))).flat();
}

if (process.argv[1]?.endsWith('groups.mjs')) console.log('machines=' + JSON.stringify(machines(process.env.SUITES, +process.env.TIMES || 1)));
