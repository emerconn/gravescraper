// Record the real mix, or just one encounter with --fight=pistol_II.
//   node test/check_sounds.mjs              how loud each one is, and how loud a fight gets
//   node test/check_sounds.mjs step head    also draws all variants of these: reference/game_<name>.png
//                                           (time across, pitch up from 50 Hz to 15 kHz, brighter is louder)
import {spawnSync} from 'node:child_process';
import {mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {picture} from './picture.mjs';
import {checkCalls} from './sound_changes.mjs';

const root = join(import.meta.dirname, '..'), dir = join(root, 'reference/.game');
rmSync(dir, {recursive: true, force: true});
mkdirSync(dir, {recursive: true});
writeFileSync(join(root, 'reference/.gdignore'), '');
const flags = process.argv.slice(2).filter(s => s.startsWith('--'));
const run = spawnSync('docker', ['run', '--rm', '-v', `${root}:/game`, '--entrypoint', 'timeout', 'godot-arm', '180', 'godot', '--headless', '--script', 'test/check_sounds.gd', '--', ...flags], {encoding: 'utf8'});
const said = run.stdout + run.stderr;
if (run.status || /SCRIPT ERROR/.test(said)) throw Error(said);
checkCalls(new Set(readdirSync(dir).map(file => file.split('.')[0])));
// The master limiter has a -0.5 dB ceiling. A saturated or silent recording
// can still pass the timing checks, particularly when changing output modes.
const scene = flags.find(f => f.startsWith('--fight='))?.slice(8);
if (['roof', 'behind', 'surrounded', 'vigil', 'black_room'].includes(scene)) {
	const name = `fight_${scene}${flags.includes('--headphones') ? '_phones' : ''}.wav`;
	const {x} = read(join('..', name));
	const peak = x.reduce((p, v) => Math.max(p, Math.abs(v)), 0);
	if (!(peak > 0.01 && peak < 0.98)) throw Error(`Invalid master peak ${peak} in ${name}`);
}
const lines = said.split('\n').filter(l => l.startsWith('SOUND')).map(l => l.slice(6));

function read(file) {
	const b = readFileSync(join(dir, file));
	let p = 12, rate, d;
	while (p < b.length) {
		const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4);
		if (id === 'fmt ') rate = b.readUInt32LE(p + 12);
		if (id === 'data') d = b.subarray(p + 8, p + 8 + n);
		p += 8 + n + (n & 1);
	}
	return {rate, x: Float64Array.from({length: d.length >> 1}, (_, i) => d.readInt16LE(i * 2) / 32768)};
}

// The loudest moment, weighted like a human ear, through laptop speakers that fade out below 220 Hz.
const ear = f => 1.26 * 12194 ** 2 * f ** 4 / ((f * f + 20.6 ** 2) * Math.sqrt((f * f + 107.7 ** 2) * (f * f + 737.9 ** 2)) * (f * f + 12194 ** 2)) / Math.sqrt(1 + (220 / f) ** 6);
function loudest({rate, x}) {
	const N = 512;
	let best = 0;
	for (let s = 0; s < x.length; s += Math.max(256, Math.floor(x.length / 40))) {
		let e = 0;
		for (let k = 1; k < N / 2 && k * rate / N < 12000; k++) {
			let a = 0, q = 0;
			for (let i = 0; i < N; i++) { const v = x[s + i] ?? 0; a += v * Math.cos(2 * Math.PI * k * i / N); q += v * Math.sin(2 * Math.PI * k * i / N); }
			e += (a * a + q * q) * ear(k * rate / N) ** 2;
		}
		best = Math.max(best, e * N / rate);
	}
	return 10 * Math.log10(best + 1e-12);
}
const sfx = readFileSync(join(root, 'game/sfx.gd'), 'utf8').match(/const LEVELS := \{([\s\S]*?)\}/)[1];
const volume = Object.fromEntries([...sfx.matchAll(/(\w+) = (-?[\d.]+)/g)].map(m => [m[1], +m[2]]));
const files = readdirSync(dir).filter(f => f.endsWith('.wav')).sort();
// The bang is the wave arriving. A later echo must never be the peak.
for (const f of files.filter(f => f.startsWith('nuke.'))) {
	const {x, rate} = read(f);
	const peak = x.reduce((best, v, i) => Math.abs(v) > Math.abs(x[best]) ? i : best, 0);
	if (peak >= rate * 0.01) throw Error('Late shockwave in ' + f + ' at ' + peak / rate + ' s');
}
const names = [...new Set(files.map(f => f.split('.')[0]))];
const requested = process.argv.slice(2).filter(s => !s.startsWith('--'));
const focused = flags.some(s => s.startsWith('--fight='));
const loud = names.filter(n => !focused || n === 'gun_pistol' || requested.includes(n)).map(n => [n, loudest(read(`${n}.0.wav`)) + (volume[n] ?? 0)]).sort((a, b) => a[1] - b[1]);
const pistol = loud.find(l => l[0] === 'gun_pistol')[1];
console.log('How loud on laptop speakers, compared to a pistol shot (below about -15 dB you hardly notice it in a fight):');
for (const [n, v] of loud) console.log(`${(v - pistol).toFixed(0).padStart(4)} dB  ${n}`);
console.log(`\n${lines.join('\n')}\n(keep average estimated reduction under 1 dB, listen to reference/fight_*.wav)`);
for (const n of requested) {
	const all = files.filter(f => f.split('.')[0] === n).map(read);
	if (!all.length) { console.log('no sound called', n); continue; }
	picture(join(root, `reference/game_${n}.png`), all.map(s => s.x), all[0].rate, 1);
	console.log(`drew reference/game_${n}.png`);
}
