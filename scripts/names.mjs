// The functions of the engine behind the numbers in a crash of a release app. The apps are Godot's own templates, and Godot's makers offer the names for exactly the
// same templates as separate files, so nothing of that is in the players' download. read_report.mjs asks here.
//   node scripts/names.mjs Windows 1a2b3c 4d5e6f        the places inside the program, in hexadecimal numbers, for Windows, Mac or Linux
// The first question about a system fetches 200 to 440 MB, which stay in build/symbols, unpacked 0.7 to 1.6 GB. The folder may be deleted at any time.
import {spawnSync} from 'node:child_process';
import {existsSync, mkdirSync, readFileSync, renameSync, rmSync} from 'node:fs';
import {join} from 'node:path';

const root = join(import.meta.dirname, '..');
const FILES = { // what the file is called on GitHub, what lies in the zip, and where the program thinks the first byte lies
	Windows: ['windows_release_x86_64.exe', 'windows_release_x86_64.exe.debugsymbols', 0x140000000],
	Mac: ['macos_release.arm64', 'godot_macos_release.arm64.dSYM/Contents/Resources/DWARF/godot_macos_release.arm64', 0x100000000],
	Linux: ['linux_release.x86_64', 'linux_release.x86_64.debugsymbols', 0],
};

function run(command, args, options = {}) {
	const done = spawnSync(command, args, {encoding: 'utf8', maxBuffer: 1e8, ...options});
	if (done.status) throw Error(`${command} went wrong: ${done.stderr || done.error || done.status}`);
	return done.stdout;
}

function told(all) {
	const [inner, ...more] = all.filter(s => s.FunctionName).map(s => `${s.FunctionName}, ${s.FileName.replace(/^(\.\/)+/, '')}:${s.Line}`);
	return more.length ? `${more.at(-1)}, in there ${inner}` : inner;
}

// {number: 'function, file:line'}. Where the compiler has put small functions into a big one: the big one, and then the innermost.
export function names(system, places) {
	const version = readFileSync(join(root, 'Dockerfile'), 'utf8').match(/^ARG V=(\S+)/m)[1], folder = join(root, 'build/symbols', version);
	const [called, inside, base] = FILES[system], zip = join(folder, called + '.zip');
	mkdirSync(folder, {recursive: true});
	if (!existsSync(join(folder, inside))) {
		console.error(`Fetching the names for ${system}, once ...`);
		run('curl', ['-fL', '-sS', '-o', zip + '.part', `https://github.com/godotengine/godot-builds/releases/download/${version}-stable/Godot_v${version}-stable_debugsymbols_${called}.zip`]);
		renameSync(zip + '.part', zip);
		run('unzip', ['-q', '-o', zip, inside, '-d', folder]);
		rmSync(zip);
	}
	run('docker', ['build', '-q', '-t', 'symbols', '-'], {input: 'FROM debian:stable-slim\nRUN apt-get update && apt-get install -y --no-install-recommends llvm && rm -rf /var/lib/apt/lists/*\n'});
	const said = run('docker', ['run', '--rm', '-i', '--network', 'none', '-v', `${folder}:/symbols:ro`, 'symbols', 'llvm-symbolizer', '--obj=/symbols/' + inside, '--output-style=JSON'], {input: places.map(p => `0x${(base + parseInt(p, 16)).toString(16)}\n`).join('')});
	return Object.fromEntries(said.trim().split('\n').map((line, i) => [places[i], told(JSON.parse(line).Symbol ?? [])]));
}

if (process.argv[1]?.endsWith('names.mjs')) {
	const [system, ...places] = process.argv.slice(2);
	if (!FILES[system] || !places.length || !places.every(p => /^[0-9a-f]+$/i.test(p))) { console.log('node scripts/names.mjs Windows|Mac|Linux <places in hexadecimal numbers>'); process.exit(1); }
	for (const [place, name] of Object.entries(names(system, places))) console.log(`${place}  ${name || 'no name'}`);
}
