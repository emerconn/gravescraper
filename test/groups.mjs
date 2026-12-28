// Which tests run together on one of GitHub's machines (.github/workflows/test.yml): all tests, or only the suites named in .github/suites on
// a try branch. We get 20 machines at once, for everybody, and building needs two machines. So a try takes only as many machines as needed.
// A machine has four cores: eight suites on one machine took five minutes, five suites half of that.
import {existsSync, readFileSync} from 'node:fs';
export const groups = { // the longest first: on main only ten run at once
	'Hanging, flying and dying': 'ledge hook edge dying flight ring lost',
	'Kinds of floors': 'inside rig hoist pieces past dark bulk holes blaze',
	'Your hands and the box': 'hand arm staff box carry noises',
	'Tides, the bell and jobs': 'horde rush lies ends turns goals',
	'The way down': 'down1 down2 down3 real trouble again dying2',
	'Chaos, threads and the phone': 'chaos seams threads tower mech ledge2',
	'Crows and bosses': 'fliers drones ram hurler climber wheel',
	'Friends in tides and bells': 'tides called bells bell bang hoisted',
	'Friends see the same': 'shows walls chiefs haunted leftovers unfound',
	'Guns and attachments': 'guns aims gore wares fits bow kaboom topple',
	'Crawlers, climbers and falls': 'rest heap fights hunts hunts2 debt rig2',
	'Basics and first floors': 'notes unused rules signs starts bot floors high hand2',
	'Friends go down': 'down heirs fallen owed hangs',
	'Friends join late': 'join late amid amid2 alone hosts',
	'Friends fight together': 'climb fight kinds wings faces',
	'Friends grab and throw': 'grip reach lifts over brings raised',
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
