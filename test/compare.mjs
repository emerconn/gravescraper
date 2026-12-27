// Lays the pictures of two folders side by side, and says how much each picture has changed.
//   node test/compare.mjs before after sheet.png        before and after, one row for each picture in both, by the picture's name
//   DIFF=1 node test/compare.mjs ...                    and in a third column what's different, eight times as bright
// The folders come from `OUT=folder node test/film.mjs test/moments.gd` (moments.gd says more). ONLY=2,3 takes only pictures whose names begin like 2 or 3.
import {spawnSync} from 'node:child_process';
import {existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {basename, join, resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const [before, after, sheet] = process.argv.slice(2).map(p => resolve(p));
if (!sheet) throw Error('node test/compare.mjs before after sheet.png');
const only = (process.env.ONLY ?? '').split(',').filter(Boolean), work = mkdtempSync(join(tmpdir(), 'compare-'));
const pictures = dir => Object.fromEntries(readdirSync(dir).filter(f => /\.(png|jpe?g|webp)$/.test(f)).map(f => [f.replace(/\.\w+$/, ''), join(dir, f)]));
const was = pictures(before), is = pictures(after);
const names = Object.keys(was).filter(n => n in is && (!only.length || only.some(o => RegExp(`^${o}(?!\\d)`).test(n)))).sort((a, b) => a.localeCompare(b, 'en', {numeric: true}));
if (!names.length) throw Error('no picture is in both folders');
const across = process.env.DIFF ? 3 : 2, WIDE = 2400, column = Math.floor(WIDE / across);
// What was measured, by the name of the moment. The middle of several runs, if there were several.
const numbers = dir => {
	const lines = existsSync(join(dir, 'numbers.txt')) ? readFileSync(join(dir, 'numbers.txt'), 'utf8').split('\n').filter(l => /FPS/.test(l)) : [];
	return Object.fromEntries((lines.some(l => l.startsWith('MIDDLE ')) ? lines.filter(l => l.startsWith('MIDDLE ')) : lines).map(l => l.replace('MIDDLE ', '').match(/^(.*?): (\d.*)$/).slice(1)));
};
const old = numbers(before), now = numbers(after), measured = [...new Set([...Object.keys(old), ...Object.keys(now)])];
const titles = existsSync(join(after, 'names.json')) ? JSON.parse(readFileSync(join(after, 'names.json'), 'utf8')) : {}, title = n => titles[n] ?? n;
const text = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const [, w, h] = spawnSync('sips', ['-g', 'pixelWidth', '-g', 'pixelHeight', was[names[0]]], {encoding: 'utf8'}).stdout?.match(/pixelWidth: (\d+)[^]*pixelHeight: (\d+)/) ?? [0, 16, 10];
const row = Math.ceil(column * h / w) + 20;
writeFileSync(join(work, 'page.html'), `<!doctype html><meta charset="utf-8"><style>
body { margin: 0; overflow: hidden; background: #000; color: #ddd; font: 14px/20px sans-serif } .row { display: grid; grid-template-columns: repeat(${across}, ${column}px); height: ${row}px; overflow: hidden }
img, canvas { width: ${column - 4}px; display: block } pre { margin: 0; font: 11px/16px monospace; white-space: pre-wrap }</style>
${names.map(n => `<div class="row" id="${n}"><div>${text(title(n))}: ${text(basename(before))}<img src="${pathToFileURL(was[n])}"></div><div><b></b><img src="${pathToFileURL(is[n])}"></div></div>`).join('\n')}
${measured.map(m => `<pre>${text(m)}\n  ${text(basename(before))}: ${old[m] ?? ''}\n  ${text(basename(after))}: ${now[m] ?? ''}</pre>`).join('')}
<script>onload = () => {
	for (const row of document.querySelectorAll('.row[id]')) {
		const two = [...row.querySelectorAll('img')], c = document.createElement('canvas'), pen = c.getContext('2d', {willReadFrequently: true});
		c.width = two[0].naturalWidth; c.height = two[0].naturalHeight;
		const [a, b] = two.map(i => { pen.drawImage(i, 0, 0, c.width, c.height); return pen.getImageData(0, 0, c.width, c.height); });
		let sum = 0, seen = 0;
		for (let i = 0; i < a.data.length; i += 4) {
			let most = 0;
			for (let k = 0; k < 3; k++) {
				const d = Math.abs(a.data[i + k] - b.data[i + k]);
				sum += d; most = Math.max(most, d);
				b.data[i + k] = d * 8;
			}
			if (most > 12) seen++;
		}
		const says = row.id + ' ${basename(after)}: ' + (100 * seen * 4 / a.data.length).toFixed(2) + '% of the picture looks different, ' + (sum / a.data.length * 4 / 3).toFixed(2) + ' of 255 on average';
		row.querySelector('b').textContent = says;
		if (${across === 3}) { pen.putImageData(b, 0, 0); row.appendChild(document.createElement('div')).append('what is different', c); }
	}
}</script>`);
const said = spawnSync(CHROME, ['--headless=new', '--mute-audio', '--allow-file-access-from-files', '--hide-scrollbars', `--user-data-dir=${join(work, 'profile')}`, `--window-size=${WIDE},${names.length * row + measured.length * 48 + 100}`, '--dump-dom', `--screenshot=${sheet}`, pathToFileURL(join(work, 'page.html')).href], {encoding: 'utf8', maxBuffer: 1e8});
for (const m of (said.stdout ?? '').matchAll(/<b>(.+?)<\/b>/g)) console.log(m[1]);
for (const m of measured) console.log(`${m}\n  ${basename(before)}: ${old[m] ?? ''}\n  ${basename(after)}: ${now[m] ?? ''}`);
rmSync(work, {recursive: true, force: true, maxRetries: 5, retryDelay: 200});
if (!existsSync(sheet)) throw Error('no sheet: ' + said.stderr?.slice(-300));
console.log(sheet);
