// Do the real apps find each other and play together, on whatever systems? Every game here is the release app with one more script inside, test/friends.gd,
// which clicks the buttons in the grave and plays. The suites run the scripts in the debug engine on Linux, where a fault only prints a line that ends a release app.
//   node test/friends.mjs build [Mac Windows Linux]       the apps with that script, in build/friends. AT=v0.2.0 takes the game from that commit
//   node test/friends.mjs play Mac Mac                    the first app hosts, the second app joins, and up to two more, all on this computer. Without a window,
//                                                         but WINDOW="guest 1" gives that guest a window. On Windows the Linux app runs in WSL.
//                                                         With MEET=1 the guests come through the real meeting point on the internet, and never otherwise
//                                                         With RELAY=1 as well only over the real relay, as between two strict routers
//   node test/friends.mjs everywhere <Linux, Mac or Windows>   on three computers at once, each with this command: every computer hosts a game and joins
//                                                         all three games, all at the same time, so all nine pairs. The computers find each other through the real meeting point, as
//                                                         players at home do (friends.yml), or at the addresses in PEERS:
//                                                         PEERS="Linux=127.0.0.1:9001 Mac=127.0.0.1:9002 Windows=127.0.0.1:9003"
//   node test/friends.mjs router                          whether the router here is strict, so that a pair behind two strict routers can't meet
// Every app has to say FINE, end with 0 and print no ERROR.
import {spawn, spawnSync} from 'node:child_process';
import {createHash, randomBytes} from 'node:crypto';
import {createSocket} from 'node:dgram';
import {chmodSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync} from 'node:fs';
import {createServer} from 'node:http';
import {constants, homedir, setPriority} from 'node:os';
import {join} from 'node:path';

const root = join(import.meta.dirname, '..'), apps = join(root, 'build/friends');
const LONG = 420; // seconds for everything, with the first start of an app on a computer without a graphics chip
const [what, ...rest] = process.argv.slice(2);
process.chdir(root);
let crash = false; // or an error: that never counts as chance
let unpacked = false;
if (what === 'build') build(rest.length ? rest : ['Mac', 'Windows', 'Linux']);
else if (what === 'play') process.exit(await play(rest) || !crash && (console.log('ONCE, so the same again: zombies are random'), await play(rest)) ? 0 : 1);
else if (what === 'everywhere') process.exit(await everywhere(...rest) ? 0 : 1);
else if (what === 'router') await router();
else throw Error('build, play, everywhere or router: see the top of test/friends.mjs');

function build(systems) {
	const work = join(root, 'build/friends-work');
	rmSync(work, {recursive: true, force: true});
	mkdirSync(work, {recursive: true});
	mkdirSync(apps, {recursive: true});
	writeFileSync(join(root, 'build/.gdignore'), '');
	const own = ['game', 'project.godot', 'export_presets.cfg'];
	if (process.env.AT) {
		const tar = spawnSync('git', ['archive', process.env.AT, ...own], {cwd: root, maxBuffer: 1e9});
		if (tar.status || spawnSync('tar', ['-x', '-C', work], {input: tar.stdout}).status) throw Error('no such version: ' + tar.stderr);
	} else for (const f of own) cpSync(join(root, f), join(work, f), {recursive: true});
	for (const f of ['Dockerfile', 'scripts/build.sh']) cpSync(join(root, f), join(work, f));
	cpSync(join(root, 'test/friends.gd'), join(work, 'game/friends.gd'));
	const project = readFileSync(join(work, 'project.godot'), 'utf8').replace('[application]\n', '[application]\n\nrun/flush_stdout_on_print=true\n'); // a release app keeps what the app says until the end
	writeFileSync(join(work, 'project.godot'), project + '\n[autoload]\n\nFriends="*res://game/friends.gd"\n');
	const built = spawnSync('scripts/build.sh', {cwd: work, encoding: 'utf8', env: {...process.env, FOR: systems.join(' ')}});
	const wrong = (built.stdout + built.stderr).split('\n').filter((line, i, all) => /ERROR/.test(line) || /ERROR/.test(all[i - 1]));
	if (built.status || wrong.length) { console.log(`The build went wrong (${built.status}):\n${wrong.slice(0, 20).join('\n')}`); process.exit(1); }
	for (const f of readdirSync(join(work, 'build')).filter(f => f.startsWith('Gravescraper'))) {
		rmSync(join(apps, f), {recursive: true, force: true});
		cpSync(join(work, 'build', f), join(apps, f), {recursive: true});
	}
	rmSync(work, {recursive: true, force: true});
	const at = readFileSync(join(root, 'game/meet.gd'), 'utf8').match(/const AT := "(.*?)"/)[1];
	writeFileSync(join(apps, 'meet.json'), JSON.stringify({at, secret: randomBytes(16).toString('hex')})); // for `everywhere`: nobody else can work out the names of the rooms
	console.log('built: ' + readdirSync(apps).join(', '));
}

// How to start the app for a system, as `build` or GitHub left the app in build/friends.
function app(system) {
	const at = 'build/friends/Gravescraper';
	if (system === 'Windows') return [at + '.exe'];
	if (system === 'Linux' && process.platform === 'win32') return ['wsl', '-d', 'linux', `./${at}.x86_64`];
	if (system === 'Linux') chmodSync(at + '.x86_64', 0o755);
	else if (existsSync(at + '.zip') && !unpacked) unpacked = !spawnSync('unzip', ['-q', '-o', at + '.zip', '-d', apps]).status; // once, never over a game that runs
	return [system === 'Linux' ? at + '.x86_64' : at + '.app/Contents/MacOS/Gravescraper'];
}

// Starts an app, and hands back what the app has said so far, and how the app ended.
function start(name, system, args, label = name) {
	const [command, ...more] = app(system);
	const engine = process.env.WINDOW === name ? ['--windowed', '--resolution', '640x360'] : ['--headless', '--max-fps', '60']; // or the games without a window take the processor from the game that draws
	const game = {name: label, said: '', code: null};
	const run = spawn(command, [...more, ...engine, '--audio-driver', 'Dummy', '--', `--seed=${name === 'host' ? 2 : 1}`, ...process.env.MEET ? name === 'host' ? ['--far=1'] : [] : ['--meet=off'], ...process.env.RELAY ? ['--relay=only'] : [], ...args], {stdio: ['ignore', 'pipe', 'pipe']});
	if (process.env.WINDOW === name && run.pid) setPriority(run.pid, constants.priority.PRIORITY_LOW); // without a graphics chip that game takes every processor, and the host stood still for a minute (2026-12-30)
	for (const from of [run.stdout, run.stderr]) from.on('data', text => {
		game.said += text;
		for (const line of String(text).split('\n')) if (/^FRIENDS|ERROR/.test(line)) console.log(`${label.padEnd(8)}| ${line.trim().replace(/grave-\w+/, 'grave-…')}`);
	});
	game.over = new Promise(done => run.on('exit', (code, signal) => done(game.code = code ?? signal)).on('error', e => { game.said += e; done(game.code = 'no start: ' + e.message); }));
	game.stop = () => run.kill('SIGKILL');
	return game;
}

function pause(ms) { return new Promise(r => setTimeout(r, ms)); }
function code(game) { return game.said.match(/CODE (grave-\w+)/)?.[1]; }
function fine(game) { return /: FINE/.test(game.said); }
function goes(game) { return /: GOES/.test(game.said); }

// What went wrong with an app that should be through by now, or ''.
async function judge(game) {
	const last = game.said.match(/(?<=^FRIENDS \S+ \w+: )(?!GOES).*/gm)?.at(-1);
	for (const end = Date.now() + 120000; fine(game) && !goes(game) && game.code === null && Date.now() < end;) await pause(200); // the host waits for the last guest to leave
	const from = Date.now();
	if (goes(game)) await Promise.race([game.over, pause(150000)]); // an app only ends once all sounds are made (quit in arena.gd), which takes a slow machine half a minute
	if (goes(game) && game.code !== null) console.log(`The ${game.name} ended ${Math.round((Date.now() - from) / 1000)} s later`);
	let why = '';
	if (game.code !== null && !goes(game)) why = `crashed (ended with ${game.code})`;
	else if (!fine(game)) why = 'did not get through, and last said: ' + last;
	else if (game.code) why = 'ended with ' + game.code;
	else if (game.code === null) why = 'never ended';
	else if (/^(SCRIPT )?ERROR/m.test(game.said)) why = 'printed an error';
	if (game.code === null) game.stop();
	if (/^SIG/.test(game.code) && process.platform === 'darwin') console.log(await crashed_at());
	crash ||= /crashed|error/.test(why);
	if (why) console.log(`The last lines of the ${game.name}:\n${game.said.split('\n').slice(-25).map(l => '     ' + l.replace(/grave-\w+/, 'grave-…')).join('\n')}`);
	return why;
}

// Where a game on a Mac crashed, as the Mac writes down some seconds later.
async function crashed_at() {
	const folder = join(homedir(), 'Library/Logs/DiagnosticReports'), from = Date.now() - 60000;
	for (const end = Date.now() + 20000; Date.now() < end; await pause(1000)) {
		const file = existsSync(folder) && readdirSync(folder).filter(f => /^Gravescraper.*\.ips$/.test(f) && statSync(join(folder, f)).mtimeMs > from).sort().at(-1);
		if (!file) continue;
		const report = JSON.parse(readFileSync(join(folder, file), 'utf8').split('\n').slice(1).join('\n')), thread = report.threads[report.faultingThread];
		return `The crash, ${report.exception?.signal} in the thread ${thread.name ?? thread.queue ?? report.faultingThread}:\n` + thread.frames.slice(0, 24).map(f => `     ${report.usedImages[f.imageIndex]?.name}+0x${f.imageOffset.toString(16)} ${f.symbol ?? ''}`).join('\n');
	}
	return 'The Mac wrote no crash report.';
}

async function play([host, ...guests]) {
	const end = Date.now() + LONG * 1000;
	const wait = async is => { while (!is() && Date.now() < end) await pause(200); };
	const names = guests.map((_, i) => 'guest ' + (i + 1)), looks = names.filter(n => n === process.env.WINDOW); // a window is slow on a computer without a graphics chip
	const games = [start('host', host, ['--friends=host', '--guests=' + guests.length, '--hunters=' + (guests.length - looks.length)])];
	await wait(() => code(games[0]) || games[0].code !== null);
	if (code(games[0])) {
		guests.forEach((g, i) => games.push(start(names[i], g, ['--friends=guest', '--code=' + code(games[0]), ...looks.includes(names[i]) ? ['--looks=1'] : []])));
		await wait(() => games.every(fine) || games.some(g => g.code !== null && !fine(g)));
	}
	const wrong = [];
	for (const g of games) wrong.push(await judge(g));
	const why = guests.map((_, i) => wrong[0] ? 'the host ' + wrong[0] : wrong[i + 1] && 'the guest ' + wrong[i + 1]);
	guests.forEach((g, i) => console.log(`${why[i] ? 'FAIL' : 'PASS'} ${host} hosts, ${g} joins${why[i] && ': ' + why[i]}`));
	return games.length > 1 && !why.some(Boolean);
}

// Three computers, and all at the same time: every computer hosts a game and joins all three games. Each computer tells the others over a small web page how far
// along the computer is: {code: how to get into the game here, ends: whether the guest from here got through with each host, over: nothing left to do}.
async function everywhere(me) {
	const all = ['Linux', 'Mac', 'Windows'], others = all.filter(o => o !== me), mine = {code: '', ends: {}, over: false};
	const peers = process.env.PEERS && Object.fromEntries(process.env.PEERS.split(' ').map(p => p.split('=')));
	let ask;
	if (peers) {
		createServer((_, answer) => answer.end(JSON.stringify(mine))).listen(+peers[me].split(':')[1]);
		ask = async who => { try { return await (await fetch('http://' + peers[who], {signal: AbortSignal.timeout(5000)})).json(); } catch { return null; } };
	} else { // each computer keeps a room at the meeting point, where the other two ask
		process.env.MEET = '1'; // the games come through the meeting point, too
		const {at, secret} = JSON.parse(readFileSync(join(apps, 'meet.json'), 'utf8'));
		const line = (as, who) => { const ws = new WebSocket(`${at}/${as}/${createHash('sha256').update(secret + who).digest('hex').slice(0, 32)}`); ws.binaryType = 'arraybuffer'; return ws; };
		const answers = () => {
			const ws = line('host', me);
			ws.onopen = () => ws.send(new Uint8Array(2));
			ws.onmessage = m => ws.send(Buffer.concat([Buffer.from(m.data, 0, 1), Buffer.from(JSON.stringify(mine))]));
			ws.onclose = () => setTimeout(answers, 3000);
		};
		answers();
		const lines = {};
		ask = who => new Promise(done => {
			const ws = lines[who] = lines[who]?.readyState <= 1 ? lines[who] : line('guest', who);
			ws.onmessage = m => { if (m.data.byteLength > 1) return done(JSON.parse(Buffer.from(m.data).toString())); ws.close(); done(null); }; // one zero: the other computer isn't there yet
			ws.onclose = () => done(null);
			const asks = () => ws.send(Buffer.from('ask'));
			if (ws.readyState === 1) asks(); else ws.onopen = asks;
			setTimeout(() => done(null), 5000);
		});
	}
	const said = {[me]: mine}, heard = {}; // the newest from each computer, and when
	for (const who of others) (async () => { // a line may carry 60 letters a minute, and the answers to two computers go over one line
		for (;; await pause(peers ? 500 : 3000)) { const news = await ask(who); if (news) { said[who] = news; heard[who] = Date.now(); } }
	})();
	const wait = async (is, secs) => { for (const end = Date.now() + secs * 1000; Date.now() < end; await pause(200)) if (is()) return true; return false; };
	const is_lost = who => who !== me && !said[who].over && Date.now() - heard[who] > 40000;
	const no_line = who => console.log(`::warning title=Not tested::NO LINE from ${me} to ${who}. That says nothing about the game.`);

	await wait(() => others.every(o => said[o]), 1000); // a Mac may have to wait for a free machine
	const here = all.filter(o => said[o]); // the others play without a computer that never came
	for (const o of all) if (!said[o]) no_line(o);
	console.log(`${here.join(', ')}: can hear each other.`);

	const fewer = join(apps, 'fewer');
	rmSync(fewer, {force: true});
	const room = start('host', me, ['--friends=host', '--guests=' + here.length, '--fewer=' + fewer, ...peers ? ['--reach=' + peers[me].split(':')[0]] : []]);
	const out = () => here.filter(g => said[g].ends[me] === false || is_lost(g)); // the guests who have given up
	const hosts = async () => {
		await wait(() => code(room) || room.code !== null, 300);
		mine.code = code(room) ?? 'none';
		let gone = 0;
		await wait(() => {
			if (out().length > gone) { // in one go, or the game reads half a file
				writeFileSync(fewer + '-new', String(here.length - (gone = out().length)));
				renameSync(fewer + '-new', fewer);
			}
			return fine(room) || goes(room) || room.code !== null;
		}, LONG);
		const why = await judge(room);
		if (gone) console.log(`The game on ${me} went on without ${out().join(' and ')}${why && ', and the host ' + why}`);
		else console.log(`${why ? 'FAIL' : 'PASS'} ${me} hosts all three${why && ': the host ' + why}`);
		return !why;
	};
	const joins = async host => {
		await wait(() => said[host].code || is_lost(host), 400);
		let why = 'never began, because the host never got ready';
		if (said[host].code && said[host].code !== 'none') {
			const guest = start('guest', me, ['--friends=guest', '--code=' + said[host].code], 'to ' + host);
			await wait(() => fine(guest) || goes(guest) || guest.code !== null, LONG);
			if (!fine(guest)) mine.ends[host] = false; // now, so the host doesn't wait for this guest
			why = await judge(guest);
		}
		mine.ends[host] = !why;
		if (why && is_lost(host)) { no_line(host); return true; }
		console.log(`${why ? 'FAIL' : 'PASS'} ${host} hosts, ${me} joins${why && ': the guest ' + why}`);
		return !why;
	};
	const well = await Promise.all([hosts(), ...here.map(joins)]);
	mine.over = true;
	await wait(() => here.every(o => said[o].over || is_lost(o)), LONG);
	await pause(4000); // the others may still be asking whether this computer is through
	return well.every(Boolean);
}

// A strict router gives each target another port. Then nobody can know the port beforehand, and two such routers never let two games meet (notes/meeting.md).
async function router() {
	const socket = createSocket('udp4'), seen = new Set();
	socket.on('message', said => {
		for (let i = 20; i < said.length; i += 4 + said.readUInt16BE(i + 2)) if (said.readUInt16BE(i) === 0x20) seen.add(said.readUInt16BE(i + 6) ^ 0x2112);
	});
	for (let i = 0; i < 4; i++) for (const port of [3478, 53]) {
		socket.send(Buffer.concat([Buffer.from([0, 1, 0, 0, 0x21, 0x12, 0xa4, 0x42]), randomBytes(12)]), port, 'stun.cloudflare.com');
		await pause(300);
	}
	console.log(`The router here is ${seen.size > 1 ? 'STRICT' : seen.size ? 'friendly' : 'silent: no answer'} (${seen.size} ports seen)`);
	socket.close();
}
