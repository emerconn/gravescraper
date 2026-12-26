// Which tests run together on one of GitHub's machines (.github/workflows/test.yml): all of them, or only the suites named in .github/suites on
// a try branch. We get 20 machines at once, for everybody, and publishing needs one of them. So a try takes only as many as it needs.
// A machine has four cores: with eight suites on it they took five minutes, with five of them half of that.
import {existsSync, readFileSync} from 'node:fs';
export const groups = {
	'Basics and first floors': 'notes rules signs quality starts bot floors',
	'Tides, the bell and jobs': 'rush bell turns goals fights',
	'Crawlers, climbers and falls': 'rest heap debt edge high',
	'Guns and attachments': 'guns fits bow kaboom mech bulk',
	'Your hands and the box': 'hand arm box carry',
	'Crows and bosses': 'fliers ram hurler climber wheel',
	'Kinds of floors': 'inside rig hoist pieces past dark',
	'Hanging, flying and dying': 'ledge dying flight ring',
	'The way down': 'down1 down2 down3 real trouble again',
	'Chaos, threads and the phone': 'chaos seams threads tower',
	'Friends fight together': 'climb fight kinds wings faces',
	'Friends join late': 'join late amid amid2 alone',
	'Friends in tides and bells': 'tides called bells bang hoisted',
	'Friends go down': 'down heirs fallen owed hangs',
	'Friends grab and throw': 'grip reach lifts over brings',
	'Friends see the same': 'shows walls chiefs haunted leftovers',
};
const all = Object.entries(groups).map(([name, suites]) => ({name, suites}));
export function chosen() {
	if (!existsSync('.github/suites')) return all;
	const known = all.flatMap(g => g.suites.split(' ')), want = readFileSync('.github/suites', 'utf8').split(/\s+/).filter(s => known.includes(s));
	const some = [];
	for (let i = 0; i < want.length; i += 5) some.push({name: want.slice(i, i + 5).join(', '), suites: want.slice(i, i + 5).join(' ')});
	return some;
}
if (process.argv[1]?.endsWith('groups.mjs')) console.log('groups=' + JSON.stringify(chosen()));
