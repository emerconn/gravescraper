// node test/compare_sounds.mjs reference/blood.json --fight=blood blood_floor gore
import {execFile, spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {promisify} from 'node:util';

const root = join(import.meta.dirname, '..');
const [file, fight, cue, cover = 'gun_pistol'] = process.argv.slice(2);
if (!/^--fight=\w+(,\w+)*$/.test(fight) || !cue || !/^\w+$/.test(cue) || !/^\w+$/.test(cover))
	throw Error('Expected designs.json --fight=scene[,scene] sound [masking_sound]');
const designs = Object.entries(JSON.parse(readFileSync(file, 'utf8')));
if (designs.length !== 3 || designs.some(([name]) => !/^[\w-]+$/.test(name)))
	throw Error('Give three names using letters, numbers, underscores or hyphens');
const batch = 'compare-' + Date.now() + '-';
const solos = [...new Set([cue, cover])].map(n => 'solo_' + n);
const runs = await Promise.allSettled(designs.map(async ([name, edits]) => {
	const folder = batch + name;
	console.log('Recording reference/' + folder);
	const {stdout} = await promisify(execFile)(process.execPath, ['test/check_sounds.mjs', '--out=' + folder,
		'--both', [fight, ...solos].join(',')], {cwd: root, env: {...process.env, SOUND_DESIGN: JSON.stringify(edits)}});
	console.log(name, stdout.split('\n').filter(s => s.endsWith(' s') || s.includes(' dB on average')).join('  '));
	return 'reference/' + folder;
}));
for (const [i, run] of runs.entries()) if (run.status === 'rejected') {
	console.error(designs[i][0], run.reason.stderr || run.reason.message);
	process.exitCode = 1;
}
if (process.exitCode) process.exit(process.exitCode);

// Keep stereo on headphones. For laptop playback use the mono filter in SOUND.md.
// Measure before MP3 encoding. Four bands per ear, 20 ms per frame.
function measure(path, phones) {
	const filter = phones ? '' : 'pan=mono|c0=0.5*c0+0.5*c1,volume=-4dB,highpass=f=220,highpass=f=160,lowpass=f=10500,';
	const graph = '[0:a]' + filter + 'ebur128=peak=sample:framelog=verbose,asplit[clip][split];' +
		'[split]aformat=sample_rates=48000:channel_layouts=' + (phones ? 'stereo' : 'mono') + ',acrossover=split=220|1000|4000[a][b][c][d];[a][b][c][d]amerge=inputs=4,' +
		'asetnsamples=n=960,astats=metadata=1:reset=1:measure_perchannel=RMS_level:measure_overall=none,ametadata=print:file=-[meter]';
	const result = spawnSync('test/audio.sh', ['ffmpeg', '-hide_banner', '-nostats', '-y', '-i', path + '.wav',
		'-filter_complex', graph, '-map', '[meter]', '-f', 'null', '-', '-map', '[clip]', '-ar', '24000',
		'-b:a', phones ? '80k' : '48k', path + '.mp3'], {cwd: root, encoding: 'utf8', maxBuffer: 16 << 20});
	if (result.status !== 0) throw result.error ?? Error(result.stderr);
	const loud = result.stderr.match(/I:\s+(\S+) LUFS/)[1], peak = result.stderr.match(/Peak:\s+(\S+) dBFS/)[1];
	const power = Array.from(result.stdout.matchAll(/RMS_level=(\S+)/g), m => m[1] === '-inf' ? 0 : 10 ** (Number(m[1]) / 10));
	const ears = phones ? 2 : 1, bands = [0, 0, 0, 0];
	if (!power.length || power.length % (4 * ears) || power.some(Number.isNaN)) throw Error('Incomplete frequency readings for ' + path);
	power.forEach((x, i) => bands[Math.floor(i / ears) % 4] += x * 4 / power.length);
	return {loud, peak, power, bands: bands.map(x => (10 * Math.log10(x)).toFixed(1))};
}

// Estimate the share of cue energy covered by a simultaneous sound. As in hear.mjs,
// allow a loud band to hide a weaker band for a short time after the attack.
function masked(signal, noise, channels) {
	const tail = Array(channels).fill(0);
	let hidden = 0, total = 0;
	signal.forEach((x, i) => {
		const k = i % channels;
		tail[k] = Math.max(noise[i] ?? 0, tail[k] * 10 ** -0.3);
		if (x <= 0.4 * tail[k]) hidden += x;
		total += x;
	});
	return total ? (100 * hidden / total).toFixed(1) + '%' : 'silent';
}

for (const phones of [false, true]) {
	const table = {};
	for (const [i, {value: dir}] of runs.entries()) {
		const read = name => measure(dir + '/' + name + (phones ? '_phones' : ''), phones);
		const target = read('solo_' + cue), other = cue === cover ? target : read('solo_' + cover);
		const column = (metric, value) => (table[metric] ??= {})[designs[i][0]] = value;
		column('Solo masked by ' + cover, masked(target.power, other.power, phones ? 8 : 4));
		for (const scene of [null, ...fight.slice(8).split(',')]) {
			const mix = scene ? read(scene === 'stairs' || scene.startsWith('reload_') ? scene : 'fight_' + scene) : target;
			const label = scene ?? 'solo ' + cue;
			column(label + ' LUFS', mix.loud);
			column(label + ' peak dBFS', mix.peak);
			column(label + ' bands dBFS', mix.bands.join(' / '));
		}
	}
	console.log(phones ? 'Headphones' : 'Laptop', '— RMS bands below 220 Hz / 220–1k / 1–4k / above 4k');
	console.table(table);
}
