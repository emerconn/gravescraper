// Measures real recordings (reference/, from fetch_references.sh) and writes game/shapes.gd, from which sfx.gd rebuilds the sounds.
//   node test/match_sounds.mjs                 all the sounds
//   node test/match_sounds.mjs gore step       only the named sounds, either way with a picture of real above rebuilt: reference/<name>.png
// macOS only (the script decodes with afconvert). A recording is reduced to how loud each of 20 pitch ranges is over time, plus
// the pitch and strength of the recording's bass and voice. Everything else is made up again by the game.
import {spawn, spawnSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import {cpus} from 'node:os';
import {join} from 'node:path';
import {picture} from './picture.mjs';

const ROOT = join(import.meta.dirname, '../reference'), OUT = join(import.meta.dirname, '../game/shapes.gd');
export const RATE = 32000, BANDS = 20, LOW = 200, HIGH = 13000;

// name: [folder/file (part of the file's name), start, seconds, voice?]. Start is a time to search from: the sound begins at the first loud moment after the start.
const MAP = JSON.parse(readFileSync(join(import.meta.dirname, 'match_sounds.json'), 'utf8'));

const files = readdirSync(ROOT, {recursive: true}).map(String).filter(f => /\.(wav|ogg|mp3|flac)$/i.test(f)).sort();
function load(part) {
	const [dir, ...rest] = part.split('/'), name = rest.join('/').toLowerCase();
	const f = files.find(f => f.startsWith(dir) && f.split('/').pop().toLowerCase().startsWith(name));
	if (!f) throw Error('no recording ' + part);
	mkdirSync(join(ROOT, '.decoded'), {recursive: true});
	const wav = join(ROOT, '.decoded', createHash('md5').update(f).digest('hex') + '.wav');
	if (!existsSync(wav)) spawnSync('afconvert', ['-f', 'WAVE', '-d', `LEI16@${RATE}`, '-c', '1', join(ROOT, f), wav]);
	const b = readFileSync(wav);
	let p = 12, d;
	while (p < b.length) {
		const n = b.readUInt32LE(p + 4);
		if (b.toString('latin1', p, p + 4) === 'data') d = b.subarray(p + 8, p + 8 + n);
		p += 8 + n + (n & 1);
	}
	return Float64Array.from({length: d.length >> 1}, (_, i) => d.readInt16LE(i * 2) / 32768);
}

// The moments that get measured: close together at the start, where sounds change fastest. Voices stay close together,
// because what makes a growl rough happens dozens of times a second. Same as in sfx.gd.
export function moments(secs, voice, fine = false) {
	const all = [0];
	while (all.at(-1) < secs) {
		const t = all.at(-1);
		all.push(t + (fine || t < 0.008 ? 0.001 : t < 0.04 ? 0.003 : voice ? 0.005 : t < 0.2 ? 0.007 : t < 1 ? 0.012 : t < 4 ? 0.03 : 0.1));
	}
	return all;
}

const hz = b => LOW * (HIGH / LOW) ** (b / (BANDS - 1));
function bandpass(x, f, q) {
	const w = 2 * Math.PI * f / RATE, a = Math.sin(w) / 2 / q, a0 = 1 + a, a1 = -2 * Math.cos(w) / a0, a2 = (1 - a) / a0, b0 = a / a0;
	let y = x;
	for (let twice = 0; twice < 2; twice++) {
		const o = new Float64Array(y.length);
		let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
		for (let i = 0; i < y.length; i++) {
			const v = b0 * (y[i] - x2) - a1 * y1 - a2 * y2;
			x2 = x1; x1 = y[i]; y2 = y1; y1 = v; o[i] = v;
		}
		y = o;
	}
	return y;
}
function lowpass(x, f) {
	const a = 1 - Math.exp(-2 * Math.PI * f / RATE);
	let y = x;
	for (let n = 0; n < 3; n++) {
		let l = 0;
		y = y.map(v => l += a * (v - l));
	}
	return y;
}
const loudness = (x, ts) => ts.map((t, i) => {
	const from = Math.round((t - (i ? (t - ts[i - 1]) / 2 : 0)) * RATE), to = Math.round((t + ((ts[i + 1] ?? t + 0.01) - t) / 2) * RATE);
	let e = 0;
	for (let j = from; j < to; j++) e += (x[j] ?? 0) ** 2;
	return Math.sqrt(e / Math.max(1, to - from));
});
const noise = n => Float64Array.from({length: n}, () => (Math.random() * 2 - 1) * Math.sqrt(3));
const bank = Array.from({length: BANDS}, (_, b) => {
	const x = bandpass(noise(RATE * 2 + b * 977), hz(b), 3.2), r = Math.sqrt(x.reduce((s, v) => s + v * v, 0) / x.length);
	return x.map(v => v / r);
});
const measure = (x, ts) => ({bands: bank.map((_, b) => loudness(bandpass(x, hz(b), 3.2), ts)), bass: loudness(lowpass(x, 150), ts)});

// How regular the sound is around a moment, and the sound's pitch.
function pitch(x, at, low, high) {
	const n = Math.round(RATE / low * 2.5), s = Math.max(0, Math.round(at * RATE) - (n >> 1));
	let best = 0, found = low, zero = 1e-9;
	for (let i = 0; i < n; i += 2) zero += (x[s + i] ?? 0) ** 2;
	for (let lag = Math.floor(RATE / high); lag <= RATE / low; lag++) {
		let c = 0, e = 1e-9;
		for (let i = 0; i < n; i += 2) { c += (x[s + i] ?? 0) * (x[s + i + lag] ?? 0); e += (x[s + i + lag] ?? 0) ** 2; }
		c /= Math.sqrt(zero * e);
		if (c > best * 1.06) { best = c; found = RATE / lag; }
	}
	return [found, best];
}

const between = (row, ts, i, k) => row[k] + (row[Math.min(k + 1, row.length - 1)] - row[k]) * Math.min(1, (i / RATE - ts[k]) / ((ts[k + 1] ?? 1e9) - ts[k]));
function rebuild(s, ts) {
	const n = Math.round(ts.at(-1) * RATE), out = new Float64Array(n);
	let source;
	if (s.voice) {
		source = noise(n);
		let ph = 0;
		for (let i = 0, k = 0; i < n; i++) {
			while (ts[k + 1] <= i / RATE) k++;
			ph += between(s.hz, ts, i, k) / RATE;
			ph -= Math.floor(ph);
			const v = between(s.voice, ts, i, k);
			source[i] = source[i] * (1 - v) + (ph < 0.12 ? 2.6 * (1 - ph / 0.06) : -0.02) * v;
		}
	}
	s.bands.forEach((row, b) => {
		let x = bank[b];
		if (source) {
			x = bandpass(source, hz(b), 3.2);
			const r = Math.sqrt(x.reduce((t, v) => t + v * v, 0) / n) || 1;
			x = x.map(v => v / r);
		}
		const off = source ? 0 : Math.floor(Math.random() * 20000);
		for (let i = 0, k = 0; i < n; i++) {
			while (ts[k + 1] <= i / RATE) k++;
			out[i] += x[(i + off) % x.length] * between(row, ts, i, k);
		}
	});
	let ph = 0;
	for (let i = 0, k = 0; i < n; i++) {
		while (ts[k + 1] <= i / RATE) k++;
		ph += 2 * Math.PI * between(s.hz, ts, i, k) / RATE;
		out[i] += Math.sin(ph) * between(s.bass, ts, i, k) * 1.41;
	}
	return out;
}

// How much the loudness jumps about from one 5 ms to the next: about 0.1 is a hum, 0.4 a growl.
function roughness(x) {
	const all = [];
	for (let i = 0; i + 160 < x.length; i += 160) all.push(Math.sqrt(x.subarray(i, i + 160).reduce((s, v) => s + v * v, 0) / 160));
	return all.slice(1).reduce((s, v, i) => s + Math.abs(v - all[i]), 0) / all.reduce((s, v) => s + v, 0);
}

const level = v => String.fromCharCode(48 + Math.max(0, Math.min(40, Math.round(40 + 20 * Math.log10(v + 1e-9) / 1.5))));
const unlevel = c => c === 48 ? 0 : 10 ** ((c - 88) * 1.5 / 20);
const note = f => String.fromCharCode(48 + Math.max(0, Math.min(40, Math.round(8 * Math.log2(f / 30)))));

function match([part, start = 0, secs = 1, voice = false]) {
	let x = load(part);
	if (only[1] === "pant") { // The runner's breath hits the mic. Filter wind before finding each onset.
		for (let pass = 0; pass < 3; pass++) {
			let low = 0;
			x = x.map(v => v - (low += 0.045 * (v - low)));
		}
	}
	x = x.subarray(Math.round(start * RATE));
	if (x.length < 100) throw Error(`${part} is shorter than ${start} s`);
	// A catch or a puncture can last a millisecond before a louder strike.
	const fine = ['handgun', 'knife', 'gun_pillow'].includes(only[1]);
	const seen = start ? x.subarray(0, Math.round((fine ? secs : secs + 0.6) * RATE)) : x;
	let top = seen.reduce((m, v) => Math.max(m, Math.abs(v)), 0);
	const first = seen.findIndex(v => Math.abs(v) > top * (voice ? 0.05 : start ? 0.12 : 0.25));
	x = Float64Array.from(x.subarray(Math.max(0, first - 40), first + Math.round(secs * RATE)));
	top = x.reduce((m, v) => Math.max(m, Math.abs(v)), 0);
	if (top < 0.01) throw Error(`${part} is silent at ${start} s`);
	const fade = only[1] === 'gun_pillow' ? 0.01 : 0.04;
	x = x.map((v, i) => v / top * Math.min(1, (x.length - i) / (fade * RATE)));
	// (a voice is never marked 0, which is how sfx.gd can tell)
	const ts = moments(x.length / RATE, voice, fine), want = measure(x, ts), low = lowpass(x, voice ? 500 : 150);
	const s = {bands: want.bands.map(r => [...r]), bass: [...want.bass], hz: [], voice: voice ? [] : null};
	for (const t of ts) {
		const [f, sure] = only[1] === "roar" ? pitch(low, t, 32, 65) : pitch(low, t, voice ? 45 : 32, voice ? 400 : 150);
		s.hz.push(f);
		if (voice) s.voice.push(Math.max(0, Math.min(0.96, (sure - 0.23) * 1.7)));
	}
	for (let i = 1; i < ts.length - 1; i++) s.hz[i] = [s.hz[i - 1], s.hz[i], s.hz[i + 1]].sort((a, b) => a - b)[1]; // no jumps
	for (let round = 0; round < 3; round++) { // neighbouring ranges overlap; correct for that
		const got = measure(rebuild(s, ts), ts);
		const fix = (row, w, g) => row.forEach((v, k) => row[k] = v * Math.max(0.5, Math.min(2, ((w[k] + 1e-4) / (g[k] + 1e-4)) ** 0.8)));
		s.bands.forEach((row, b) => fix(row, want.bands[b], got.bands[b]));
		fix(s.bass, want.bass, got.bass);
	}
	// A single noise draw overcorrects narrow bands and makes voices and outdoor reflections flutter.
	if (voice || ['pant', 'rain', 'wind', 'thunder', 'strain', 'far', 'nuke'].includes(only[1]) || only[1].startsWith('gun_') && !['gun_freeze', 'gun_nail_gun', 'gun_pillow'].includes(only[1])) s.bands = s.bands.map((row, b) => row.map((v, i) => {
		if (!voice && ts[i] < 0.018) return v;
		const window = want.bands[b].slice(Math.max(0, i - 2), i + 3);
		return Math.hypot(...window) / Math.sqrt(window.length) * 0.7;
	}));
	const text = ts.map((_, k) => s.bands.map(r => level(r[k])).join('') + level(s.bass[k]) + note(s.hz[k]) + (voice ? level(Math.max(s.voice[k] ** 2, 0.0013)) : '0')).join('');
	const got = measure(rebuild(s, ts), ts);
	let off = 0, n = 0;
	want.bands.forEach((r, b) => r.forEach((v, k) => { if (v > 0.003) { off += Math.abs(20 * Math.log10((got.bands[b][k] + 1e-4) / (v + 1e-4))); n++; } }));
	return {text, x, y: rebuild(s, ts), off: off / n, rough: [x, rebuild(s, ts)].map(roughness)};
}

const only = process.argv.slice(2);
const old = existsSync(OUT) ? Object.fromEntries([...readFileSync(OUT, 'utf8').matchAll(/^\t(\w+) = \[(.*)\],$/gm)].map(m => [m[1], JSON.parse(`[${m[2]}]`)])) : {};
if (only[0] === '--one') { // one sound, for the process that started this one
	const done = MAP[only[1]].map(match);
	picture(join(ROOT, only[1] + '.png'), done.slice(0, 4).flatMap(d => [d.x, d.y]), RATE);
	process.stdout.write(JSON.stringify([done.map(d => d.text), done.map(d => d.off), done.map(d => d.rough)]), () => process.exit());
	await new Promise(() => {});
}
const all = {};
for (const name of Object.keys(MAP)) all[name] = old[name];
const todo = Object.keys(MAP).filter(n => !only.length || only.includes(n));
await Promise.all(Array.from({length: Math.max(1, cpus().length - 4)}, async () => {
	for (let name; name = todo.shift();) {
		const p = spawn(process.execPath, [import.meta.filename, '--one', name], {stdio: ['ignore', 'pipe', 'inherit']});
		let text = '';
		for await (const part of p.stdout) text += part;
		if (!text) throw Error('Failed to match ' + name);
		const [shapes, off, rough] = JSON.parse(text);
		all[name] = shapes;
		console.log(name.padEnd(17), off.map(o => o.toFixed(1)).join(' '), 'dB off on average; roughness real/rebuilt', rough.map(r => r.map(v => v.toFixed(2)).join('/')).join(' '));
	}
}));
for (const name in all) if (!all[name]) delete all[name];
writeFileSync(OUT, `extends RefCounted
# Written by test/match_sounds.mjs: the measured shapes of real recordings. Don't edit this file.
# Each moment is ${BANDS + 3} characters: the loudness of ${BANDS} pitch ranges, then the bass's loudness, the bass's pitch, and how voiced the sound is.

const ALL := {
${Object.entries(all).map(([n, l]) => `\t${n} = [${l.map(t => `"${t}"`).join(', ')}],`).join('\n')}
}
`);
console.log(`${(readFileSync(OUT).length / 1024).toFixed(0)} KB`);
