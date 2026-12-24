// Can you hear each sound through everything that plays with it?   node test/hear.mjs [--fix] [sound ...]
// Wind is left out: it comes and goes, so one recording says little. So are wall hits: up close they must stay well under the gun.
// --fix changes LEVELS in game/sfx.gd until each comes through as clearly as WANT says. Run it again until nothing moves.
// Records every sound out of the real game, then works out how much of it is left under what usually covers it, the way an ear
// works: a louder sound at the same pitch hides a softer one, and goes on hiding it for a moment after. On laptop speakers.
import {spawn} from 'node:child_process';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';

const root = join(import.meta.dirname, '..'), dir = join(root, 'reference/.heard');
mkdirSync(dir, {recursive: true});
writeFileSync(join(root, 'reference/.gdignore'), '');
const PISTOL = 'gun_pistol/0/1/0', RIFLE = 'gun_rifle/0/1/0', SHOTGUN = 'gun_sawed_off/0/1/0', PAIR = 'gun_pistol/0/0.93/-5', SCYTHE = 'gun_scythe/0/1/0', STEP = 'step/0/1/0', WIND = 'wind/0/1/0', HIT = 'hit/0/1/0';
// sound: [metres away, what covers it, how many ms after that it starts]
const USUAL = {
	hit: [0, PISTOL, 35], headshot: [0, PISTOL, 35], gore: [6, PISTOL, 60], crack: [6, PISTOL, 60], kill: [6, PISTOL, 0], rip: [6, SHOTGUN, 30], head: [6, PISTOL, 10], chest: [6, SHOTGUN, 30],
	chunk: [6, PISTOL, 60], impact: [8, PISTOL, 70], casing: [0, PISTOL, 450], thud: [6, PISTOL, 600], blast: [7, PAIR, 50], boom: [7, SHOTGUN, 0], slice: [0, SCYTHE, 100], shatter: [5, 'gun_freeze/0/1/0', 0],
	groan: [8, STEP, 0], shuffle: [6, WIND, 0], snarl: [2, STEP, 0], scream: [9, STEP, 0], dig: [9, STEP, 0], plop: [5, WIND, 0], orb: [9, STEP, 0], freeze: [5, 'gun_freeze/0/1/0', 0],
	step: [0, WIND, 0], swing: [0, WIND, 0], roar: [0, STEP, 0], hurt: [0, HIT, 0], heal: [0, PISTOL, 60], nuke: [0, SHOTGUN, 0], power: [0, PISTOL, 60], coins: [0, PISTOL, 60], buy: [0, WIND, 0], deny: [0, WIND, 0], wonder: [0, WIND, 0], wave: [0, STEP, 0], rumble: [0, STEP, 0],
	heart: [0, STEP, 60], die: [0, HIT, 0], far: [9, WIND, 0], thunder: [0, WIND, 0], wind: [0, null, 0],
mag_out: [0, STEP, 0], mag_in: [0, STEP, 0], rack: [0, STEP, 0], clack: [0, STEP, 0], shell_in: [0, STEP, 0], click: [0, STEP, 0], spin: [0, STEP, 0], lock: [0, PISTOL, 90],
	...Object.fromEntries(['pistol', 'sawed_off', 'smg', 'revolver', 'rifle', 'nail_gun', 'minigun', 'tesla', 'gravity', 'scythe', 'freeze'].map(g => ['gun_' + g, [0, STEP, 0]])),
};
// How clearly each should come through: 0 is a pistol shot, -10 half as loud, under -26 nobody notices.
const WANT = {
	blast: -3, boom: 0, hit: -6, headshot: -5, head: -7, chest: -7, rip: -10, gore: -11, crack: -13, chunk: -15, kill: -8, slice: -1, gun_scythe: -3, thud: -14, casing: -26, plop: -23,
	groan: -13, snarl: -8, scream: -8, shuffle: -21, dig: -11, orb: -12, roar: -5, shatter: -8, freeze: -11, step: -20, swing: -11, heart: -12, thunder: -8, hurt: -7, die: -6,
	mag_out: -9, mag_in: -7, rack: -6, clack: -6, shell_in: -9, lock: -8, click: -12, spin: -11, buy: -11, deny: -13, heal: -4, nuke: 2, power: -1, coins: -2, wonder: -8, wave: -9, rumble: -10,
};
const fix = process.argv.includes('--fix'), asked = process.argv.slice(2).filter(a => a !== '--fix');
const names = asked.length ? asked : Object.keys(USUAL);
const key = n => `${n}/${USUAL[n][0]}/1/0`;
const todo = [...new Set([PISTOL, ...names.flatMap(n => [key(n), USUAL[n][1]])])].filter(Boolean), JOBS = Math.min(6, todo.length);
await Promise.all(Array.from({length: JOBS}, (_, j) => new Promise(done => {
	const p = spawn('docker', ['run', '--rm', '-v', `${root}:/game`, 'godot-arm', '--script', 'test/hear.gd', '--', ...todo.filter((_, i) => i % JOBS === j)]);
	let said = '';
	p.stdout.on('data', d => said += d); p.stderr.on('data', d => said += d);
	p.on('close', () => { if (/SCRIPT ERROR/.test(said)) console.log(said); done(); });
})));

const ear = f => 1.26 * 12194 ** 2 * f ** 4 / ((f * f + 20.6 ** 2) * Math.sqrt((f * f + 107.7 ** 2) * (f * f + 737.9 ** 2)) * (f * f + 12194 ** 2)) / Math.sqrt(1 + (220 / f) ** 6);
const N = 512, B = 18, bandOf = f => Math.floor(B * Math.log(f / 90) / Math.log(12000 / 90));
const seen = {};
// Loudness in each pitch range for every 6 ms or so, from where the sound starts.
function bands(what) {
	if (seen[what]) return seen[what];
	const b = readFileSync(join(dir, `hear_${what.replaceAll('/', '_')}.wav`));
	let p = 12, rate, ch, d;
	while (p < b.length) {
		const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4);
		if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); rate = b.readUInt32LE(p + 12); }
		if (id === 'data') d = b.subarray(p + 8, p + 8 + n);
		p += 8 + n + (n & 1);
	}
	const x = Float64Array.from({length: Math.floor(d.length / 2 / ch)}, (_, i) => (d.readInt16LE(i * 2 * ch) + (ch > 1 ? d.readInt16LE(i * 2 * ch + 2) : 0)) / 65536);
	const first = Math.max(0, x.findIndex(v => Math.abs(v) > 0.0015)), hop = Math.round(rate * 0.006), out = [];
	for (let s = first; s + N < x.length; s += hop) {
		const row = new Float64Array(B);
		for (let k = 1; k * rate / N < 12000; k++) {
			const f = k * rate / N, at = bandOf(f);
			if (at < 0 || at >= B) continue;
			let a = 0, q = 0;
			for (let i = 0; i < N; i++) { const v = x[s + i] * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / N)); a += v * Math.cos(2 * Math.PI * k * i / N); q += v * Math.sin(2 * Math.PI * k * i / N); }
			row[at] += (a * a + q * q) * ear(f) ** 2;
		}
		out.push(row);
	}
	return seen[what] = out;
}
const sum = r => r.reduce((a, b) => a + b, 0), dB = v => 10 * Math.log10(v + 1e-12);
const top = Math.max(...bands(PISTOL).map(sum));
const rows = names.map(n => {
	const s = bands(key(n)), cover = USUAL[n][1] && bands(USUAL[n][1]), late = Math.round(USUAL[n][2] / 6);
	const hide = new Float64Array(B);
	let ms = 0, best = 0;
	const steps = [];
	for (let t = -late; t < s.length; t++) {
		for (let k = 0; k < B; k++) hide[k] = Math.max(cover?.[t + late]?.[k] ?? 0, hide[k] * 10 ** -0.09); // fades 25 dB in 170 ms
		if (t < 0) continue;
		let heard = 0;
		for (let k = 0; k < B; k++) if (s[t][k] > hide[k] * 0.4 && s[t][k] > top * 10 ** -4.2) heard += s[t][k];
		steps.push(heard);
		if (heard > top * 10 ** -3.2) ms += 6;
	}
	for (let t = 0; t < steps.length; t++) best = Math.max(best, sum(steps.slice(t, t + 8)) / 8); // the clearest 50 ms
	return [n, dB(Math.max(...s.map(sum)) / top), dB(best / top), ms];
}).sort((a, b) => a[2] - b[2]);
console.log('sound              loudest   heard   for      covered by      (dB compared to a pistol shot; "heard" is the clearest 50 ms of what gets through)');
for (const [n, peak, heard, ms] of rows) console.log(`${n.padEnd(18)} ${peak.toFixed(0).padStart(5)} ${heard.toFixed(0).padStart(8)}  ${String(ms).padStart(5)} ms  ${(USUAL[n][1] ?? '-').split('/')[0].padEnd(15)} ${heard < -26 || ms < 40 ? 'NOT HEARD' : heard < -20 ? 'faint' : ''}`);
if (fix) {
	const file = join(root, 'game/sfx.gd');
	let text = readFileSync(file, 'utf8');
	const block = text.match(/const LEVELS := \{[\s\S]*?\}/)[0], levels = Object.fromEntries([...block.matchAll(/(\w+) = (-?[\d.]+)/g)].map(m => [m[1], +m[2]]));
	let moved = 0;
	for (const [n, , heard] of rows) if (n in WANT && Math.abs(WANT[n] - heard) > 1.5) {
		const by = Math.max(-8, Math.min(8, WANT[n] - heard));
		levels[n] = Math.max(-30, Math.min(18, Math.round(((levels[n] ?? 0) + by) * 2) / 2));
		moved++;
	}
	const lines = [[]];
	for (const [n, v] of Object.entries(levels)) {
		if (lines.at(-1).join(', ').length > 150) lines.push([]);
		lines.at(-1).push(`${n} = ${v.toFixed(1)}`);
	}
	writeFileSync(file, text.replace(block, `const LEVELS := {\n\t${lines.map(l => l.join(', ')).join(',\n\t')}}`));
	console.log(`changed ${moved} levels`);
}
