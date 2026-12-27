// Lays the pictures of two folders side by side, and says how much each picture has changed.
//   node test/compare.mjs before after sheet.png        before and after, one row for each picture in both, by the picture's name
//   DIFF=1 node test/compare.mjs ...                    and in a third column what's different, eight times as bright
// The folders come from `OUT=folder node test/film.mjs test/moments.gd` (moments.gd says more). ONLY=2,3 takes only pictures whose names begin like 2 or 3.
import {existsSync, readFileSync, readdirSync} from 'node:fs';
import {basename, join} from 'node:path';
import {sheet} from './sheet.mjs';

const [before, after, out] = process.argv.slice(2);
if (!out) throw Error('node test/compare.mjs before after sheet.png');
const only = (process.env.ONLY ?? '').split(',').filter(Boolean), across = process.env.DIFF ? 3 : 2;
const pictures = dir => Object.fromEntries(readdirSync(dir).filter(f => /\.(png|jpe?g|webp)$/.test(f)).map(f => [f.replace(/\.\w+$/, ''), join(dir, f)]));
const was = pictures(before), is = pictures(after);
const names = Object.keys(was).filter(n => n in is && (!only.length || only.some(o => RegExp(`^${o}(?!\\d)`).test(n)))).sort((a, b) => a.localeCompare(b, 'en', {numeric: true}));
if (!names.length) throw Error('no picture is in both folders');
// What was measured, by the name of the moment. The middle of several runs, if there were several.
const numbers = dir => {
	const lines = existsSync(join(dir, 'numbers.txt')) ? readFileSync(join(dir, 'numbers.txt'), 'utf8').split('\n').filter(l => /FPS/.test(l)) : [];
	return Object.fromEntries((lines.some(l => l.startsWith('MIDDLE ')) ? lines.filter(l => l.startsWith('MIDDLE ')) : lines).map(l => l.replace('MIDDLE ', '').match(/^(.*?): (\d.*)$/).slice(1)));
};
const old = numbers(before), now = numbers(after), measured = [...new Set([...Object.keys(old), ...Object.keys(now)])];
const titles = existsSync(join(after, 'names.json')) ? JSON.parse(readFileSync(join(after, 'names.json'), 'utf8')) : {};
const lines = measured.flatMap(m => [m, `    ${basename(before)}: ${old[m] ?? ''}`, `    ${basename(after)}: ${now[m] ?? ''}`]);
const said = sheet(out, Math.floor(2400 / across), across, names.flatMap(n => [
	{file: was[n], text: `${titles[n] ?? n}: ${basename(before)}`},
	{file: is[n], text: `${n} ${basename(after)}`, against: was[n]},
	...across === 3 ? [{file: is[n], text: 'what is different', against: was[n], diff: true}] : [],
]), lines);
console.log([...said, ...lines, out].join('\n'));
