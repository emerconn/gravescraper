// Record the real mix, or several encounters with --fight=blood,shock,pillow.
//   node test/check_sounds.mjs              how loud each one is, and how loud a fight gets
//   node test/check_sounds.mjs step head    also draws all variants of the named sounds: reference/game_<name>.png
//                                           (time across, pitch up from 50 Hz to 15 kHz, brighter is louder)
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createInterface} from 'node:readline';
import {mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {picture} from './picture.mjs';
import {checkCalls} from './sound_changes.mjs';

const root = join(import.meta.dirname, '..'), dir = join(root, 'reference/.game');
rmSync(dir, {recursive: true, force: true});
mkdirSync(dir, {recursive: true});
writeFileSync(join(root, 'reference/.gdignore'), '');
const args = process.argv.slice(2), requested = args.filter(s => !s.startsWith('--'));
const scenes = args.findLast(s => s.startsWith('--fight='))?.slice(8).split(',');
if (scenes?.some(s => !s)) throw Error('Expected a name for each --fight scene');
const timeout = 180 * (scenes?.length ?? 1);
// Only the recordings need a writable mount. Keep Godot errors in order with
// the scene markers, so a failed assertion names the right encounter.
const inside = 'cp -r game test project.godot export_presets.cfg /tmp/g && cd /tmp/g && exec timeout "$@" 2>&1';
const run = spawn('docker', ['run', '--rm', '--init', '-v', `${root}:/game:ro`, '-v', `${root}/reference:/tmp/g/reference`,
	'--entrypoint', 'sh', 'godot-arm', '-c', inside, 'sh', String(timeout), 'godot', '--headless', '--script', 'test/check_sounds.gd', '--', ...args],
	{stdio: ['ignore', 'pipe', 'inherit']});
const exit = once(run, 'close');
const lines = [], errors = [];
let bank, current = 'setup', completed = 0, location = false;
for await (const line of createInterface({input: run.stdout})) {
	if (line.startsWith('BANK ')) bank = new Set(JSON.parse(line.slice(5)));
	if (line.startsWith('SOUND ')) lines.push(line.slice(6));
	if (line.startsWith('BEGIN ')) current = scenes?.[Number(line.slice(6))] ?? 'full check';
	if (location && /^\s+at:/.test(line)) errors[errors.length - 1] += ' ' + line.trim();
	location = /^(SCRIPT )?ERROR:/.test(line);
	if (location) errors.push(`${current} — ${line}`);
	if (line.startsWith('END ')) {
		const [, index, seconds] = line.split(' ');
		const scene = scenes?.[Number(index)];
		if (scene) console.log(`${scene} ${seconds} s`);
		// The limiter ceiling is -0.5 dB. A silent or saturated recording can
		// still pass timing checks, particularly when switching output modes.
		if (scene?.startsWith('room_') || scene?.startsWith('crowd_') || ['landings', 'roof', 'roof_pillow', 'ammo_roof', 'ammo_cross', 'ammo_half', 'ammo_floor', 'spinup', 'mech', 'behind', 'surrounded', 'vigil', 'black_room'].includes(scene)) {
			const name = `fight_${scene}${args.includes('--headphones') ? '_phones' : ''}.wav`;
			try {
				const {x} = read(join('..', name));
				const peak = x.reduce((p, v) => Math.max(p, Math.abs(v)), 0);
				if (!(peak > 0.01 && peak < 0.98)) errors.push(`${scene} — invalid master peak ${peak} in ${name}`);
			} catch (err) {
				errors.push(`${scene} — ${err.message}`);
			}
		}
		completed++;
		current = 'cleanup';
	}
}
const [status, signal] = await exit;
if (status === 124) errors.push(`${current} — timed out after ${timeout} seconds`);
else if (status !== 0 && !errors.length) errors.push(`${current} — Docker exited with ${signal ?? status}`);
if (bank) {
	try { checkCalls(bank); } catch (err) { errors.push(err.message); }
} else errors.push('Missing rendered sound inventory');
if (completed !== (scenes?.length ?? 1)) errors.push('Incomplete run — ' + (scenes?.slice(completed).join(', ') ?? 'full check'));
if (errors.length) {
	console.error('Sound check failed\n' + errors.join('\n'));
	process.exit(1);
}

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
const names = [...new Set(files.map(f => f.split('.')[0]))];
const loud = names.map(n => [n, loudest(read(`${n}.0.wav`)) + (volume[n] ?? 0)]).sort((a, b) => a[1] - b[1]);
const pistol = loud.find(l => l[0] === 'gun_pistol')[1];
console.log('How loud on laptop speakers, compared to a pistol shot (a sound below about -15 dB is hardly noticed in a fight):');
for (const [n, v] of loud) console.log(`${(v - pistol).toFixed(0).padStart(4)} dB  ${n}`);
console.log(`\n${lines.join('\n')}\n(keep average estimated reduction under 1 dB, listen to reference/fight_*.wav)`);
for (const n of requested) {
	const all = files.filter(f => f.split('.')[0] === n).map(read);
	if (!all.length) { console.log('no sound called', n); continue; }
	picture(join(root, `reference/game_${n}.png`), all.map(s => s.x), all[0].rate, 1);
	console.log(`drew reference/game_${n}.png`);
}
