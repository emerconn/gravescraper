// Estimates masking on laptop speakers. Use with the fight captures.   node test/hear.mjs [sound ...]
import {spawn} from 'node:child_process';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';

const root = join(import.meta.dirname, '..'), dir = join(root, 'reference/.heard');
mkdirSync(dir, {recursive: true});
writeFileSync(join(root, 'reference/.gdignore'), '');
const PISTOL = 'gun_pistol/0/1/0', RIFLE = 'gun_rifle/0/1/0', SHOTGUN = 'gun_sawed_off/0/1/0', PAIR = 'gun_pistol/0/0.93/-1.5', SCYTHE = 'gun_scythe/0/1/0', STEP = 'step/0/1/0', WIND = 'wind/0/1/0', HIT = 'hit/0/1/0';
// sound: [metres away, what covers the sound, how many ms after the cover the sound starts]
const USUAL = {
	squelch: [4, WIND, 0], rasp: [4, STEP, 0], lunge: [2, PISTOL, 0],
	kneel: [7, STEP, 0], knuckle: [7, 'stomp/7/1/0', 95], shoulder: [7, 'stomp/7/1/0', 120], ram: [1, PISTOL, 30], topple: [6, PISTOL, 110], teeter: [9, WIND, 0], splinter: [7, 'stomp/7/1/0', 0], wreck: [6, 'stomp/6/1/0', 0],
	ringing: [0, 'nuke/0/1/0', 500],
	backfall: [0, 'nuke/0/1/0', 460], palm: [1, 'firefront/2/1/0', 20], effort: [0, WIND, 0], debris: [0, 'nuke/0/1/0', 0], spall: [2, 'nuke/0/1/0', 30], knee: [0, 'nuke/0/1/0', 340],
	ignite: [6, 'firefront/3/1/0', 300], burning: [8, 'nuke/0/1/0', 470], embers: [6, WIND, 0], wall_crash: [6, 'nuke/0/1/0', 400],
	firefront: [3, WIND, 0],
	pressure: [4, PISTOL, 0],
	awaken: [10, PISTOL, 0],
	crow_warn: [7, PISTOL, 0],
	deck: [0, STEP, 0], bridge_step: [5, STEP, 0], underfoot: [5, STEP, 0], harvest: [0, 'slice/0/1/0', 0],
	siren: [48, 'prop/48/1/-22', 0], pain: [0, 'gut_punch/0/1/0', 0], mate_down: [9, RIFLE, 0],
	knell: [0, RIFLE, 50], pounce: [2, PISTOL, 0], windup_teeth: [2, STEP, 0],
	gears: [3, STEP, 0], hammer: [3, 'gears/3/1/0', 0], flare: [3, 'hammer/3/1/0', 235],
	hiss: [5, STEP, 0], steam: [5, WIND, 0], flame: [4, PISTOL, 50],
	gurgle: [8, STEP, 0], spit: [8, STEP, 0], lob: [8, STEP, 0], acid: [1, HIT, 0],
	squirm: [3, STEP, 0], hatch: [5, STEP, 0], scuttle: [4, WIND, 0], shriek: [3, STEP, 0], clamp: [0, STEP, 0], snap: [0, HIT, 0], grind: [0, HIT, 70], tear_free: [0, STEP, 0],
	spiral: [6, STEP, 0], join_bone: [5, STEP, 0], stitch: [6, 'join_bone/6/1/0', 65], skull: [5, STEP, 0], reborn: [5, STEP, 0],
	chant: [8, STEP, 0], invoke: [8, STEP, 0], beam: [8, STEP, 0], sever_rite: [6, PISTOL, 0],
	stomp: [8, STEP, 0], pound: [6, 'roar/6/1.25/0', 90], slam: [4, PISTOL, 40],
	grasp: [6, STEP, 0], hoist: [7, STEP, 0], hurl: [7, PISTOL, 100], collision: [1, HIT, 0],
	run: [0, WIND, 0], pant: [0, 'run/0/1/0', 30],
	gasp: [0, STEP, 0], exhale: [0, 'strain/6/0.8/-11', 680], girder: [3, WIND, 0],
	hit: [0, PISTOL, 48], headshot: [0, PISTOL, 48], gore: [6, PISTOL, 50], crack: [6, PISTOL, 60], kill: [6, PISTOL, 0], rip: [6, SHOTGUN, 30], head: [6, PISTOL, 10], chest: [6, SHOTGUN, 30],
	chunk: [6, PISTOL, 48], impact: [8, PISTOL, 85], casing: [0, PISTOL, 450], thud: [6, PISTOL, 600], blast: [7, PAIR, 50], boom: [7, SHOTGUN, 0], slice: [0, SCYTHE, 100], shatter: [5, 'gun_freeze/0/1/0', 0],
	groan: [8, STEP, 0], shuffle: [6, WIND, 0], snarl: [2, STEP, 0], scream: [9, STEP, 0], dig: [9, STEP, 0], plop: [5, WIND, 0], orb: [9, STEP, 0], freeze: [5, 'gun_freeze/0/1/0', 0],
	step: [0, WIND, 0], swing: [0, WIND, 0], roar: [0, STEP, 0], hurt: [0, HIT, 0], heal: [0, PISTOL, 60], nuke: [0, SHOTGUN, 0], power: [0, PISTOL, 60], coins: [0, 'gun_smg/0/1/0', 18], buy: [0, WIND, 0], deny: [0, WIND, 0], wonder: [0, WIND, 0], wave: [0, STEP, 0], rumble: [0, STEP, 0],
	heart: [0, STEP, 60], die: [0, HIT, 0], strain: [6, WIND, 0], rain: [0, WIND, 0], far: [9, WIND, 0], thunder: [0, WIND, 0], wind: [0, null, 0],
	mag_out: [0, STEP, 0], mag_in: [0, STEP, 0], slide_back: [0, STEP, 0], rack: [0, STEP, 0], clack: [0, STEP, 0], shell_in: [0, STEP, 0], click: [0, STEP, 0], spin: [0, STEP, 0], lock: [0, PISTOL, 90],
	...Object.fromEntries(['pistol', 'sawed_off', 'smg', 'revolver', 'rifle', 'nail_gun', 'minigun', 'tesla', 'gravity', 'scythe', 'freeze'].map(g => ['gun_' + g, [0, STEP, 0]])),
};
const asked = process.argv.slice(2);
const names = asked.length ? asked : Object.keys(USUAL);
const key = n => `${n}/${USUAL[n][0]}/1/0`;
const todo = [...new Set([PISTOL, ...names.flatMap(n => [key(n), USUAL[n][1]])])].filter(Boolean), JOBS = Math.min(6, todo.length);
const bearings = names.includes('lunge') ? {front: 0, left: 90, right: -90, back: 180} : {};
const from = degrees => `snarl/3/1/0/${degrees}`;
await Promise.all(Array.from({length: JOBS}, (_, j) => new Promise(done => {
	const takes = todo.filter((_, i) => i % JOBS === j);
	if (!j) takes.push(...Object.values(bearings).map(from));
	const p = spawn('docker', ['run', '--rm', '-v', `${root}:/game`, 'godot-arm', '--script', 'test/hear.gd', '--', ...takes]);
	let said = '';
	p.stdout.on('data', d => said += d); p.stderr.on('data', d => said += d);
	p.on('close', code => { if (code || /SCRIPT ERROR/.test(said)) throw Error(said); done(); });
})));

const ear = f => 1.26 * 12194 ** 2 * f ** 4 / ((f * f + 20.6 ** 2) * Math.sqrt((f * f + 107.7 ** 2) * (f * f + 737.9 ** 2)) * (f * f + 12194 ** 2)) / Math.sqrt(1 + (220 / f) ** 6);
const N = 512, B = 18, bandOf = f => Math.floor(B * Math.log(f / 90) / Math.log(12000 / 90));
const seen = {};
function recording(what) {
	const b = readFileSync(join(dir, `hear_${what.replaceAll('/', '_')}.wav`));
	let p = 12, rate, ch, d;
	while (p < b.length) {
		const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4);
		if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); rate = b.readUInt32LE(p + 12); }
		if (id === 'data') d = b.subarray(p + 8, p + 8 + n);
		p += 8 + n + (n & 1);
	}
	return {rate, ch, d};
}
// Loudness in each pitch range for every 6 ms or so, from where the sound starts.
function bands(what) {
	if (seen[what]) return seen[what];
	const {rate, ch, d} = recording(what);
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
for (const [side, angle] of Object.entries(bearings)) {
	const {d, ch} = recording(from(angle));
	if (ch !== 2) throw Error('Expected stereo');
	let left = 0, right = 0;
	for (let i = 0; i < d.length; i += 4) {
		left += d.readInt16LE(i) ** 2;
		right += d.readInt16LE(i + 2) ** 2;
	}
	const level = dB((left + right) / (d.length / 2) / 32768 ** 2);
	const balance = dB(left) - dB(right);
	console.log(`snarl ${side}: ${level.toFixed(1)} dB, left minus right ${balance.toFixed(1)} dB`);
	if (side === 'left' && balance < 8 || side === 'right' && balance > -8) throw Error('Weak or reversed pan');
}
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
for (const [n, peak, heard, ms] of rows) console.log(`${n.padEnd(18)} ${peak.toFixed(0).padStart(5)} ${heard.toFixed(0).padStart(8)}  ${String(ms).padStart(5)} ms  ${(USUAL[n][1] ?? '-').split('/')[0].padEnd(15)} ${heard < -26 ? 'masked' : ms < 40 ? 'brief' : heard < -20 ? 'faint' : ''}`);
