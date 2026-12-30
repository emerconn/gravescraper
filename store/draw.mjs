// Pictures for the stores, without any program but Node: reads and writes PNG, cuts, scales, and draws the game's logo. A picture is {w, h, d}, with four numbers from 0 to 1 for each dot,
// the colour already multiplied by how solid the dot is.
import {readFileSync, writeFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {join} from 'node:path';
import {crc32, deflateSync, inflateSync} from 'node:zlib';

export const BONE = '#e9e0c9', BLOOD = '#b3130f', INK = '#07090a', AMBER = '#ffb347', NIGHT = '#0b1214';
export const rgb = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16) / 255);
export const rnd = (x, y, n = 0) => { let h = (x + 71) * 374761393 ^ (y + 37) * 668265263 ^ n * 1274126177; h = Math.imul(h ^ h >>> 13, 1103515245); return ((h ^ h >>> 16) >>> 0) / 2 ** 32; };
export const empty = (w, h) => ({w, h, d: new Float32Array(w * h * 4)});

export function read(file) {
	const b = readFileSync(file), parts = [];
	let i = 8, w, h, n;
	while (i < b.length) {
		const long = b.readUInt32BE(i), what = b.toString('latin1', i + 4, i + 8), at = i + 8;
		if (what === 'IHDR') { w = b.readUInt32BE(at); h = b.readUInt32BE(at + 4); n = {2: 3, 6: 4}[b[at + 9]]; if (b[at + 8] !== 8 || !n || b[at + 12]) throw Error('not a plain PNG: ' + file); }
		if (what === 'IDAT') parts.push(b.subarray(at, at + long));
		i = at + long + 4;
	}
	const raw = inflateSync(Buffer.concat(parts)), out = empty(w, h), wide = w * n;
	let was = new Uint8Array(wide);
	for (let y = 0; y < h; y++) {
		const how = raw[y * (wide + 1)], row = raw.subarray(y * (wide + 1) + 1, (y + 1) * (wide + 1));
		for (let x = 0; x < wide; x++) {
			const a = x >= n ? row[x - n] : 0, u = was[x], c = x >= n ? was[x - n] : 0, p = a + u - c;
			row[x] += how === 1 ? a : how === 2 ? u : how === 3 ? a + u >> 1 : how === 4 ? (Math.abs(p - a) <= Math.abs(p - u) && Math.abs(p - a) <= Math.abs(p - c) ? a : Math.abs(p - u) <= Math.abs(p - c) ? u : c) : 0;
		}
		was = row;
		for (let x = 0; x < w; x++) {
			const solid = n === 4 ? row[x * 4 + 3] / 255 : 1, at = (y * w + x) * 4;
			for (let k = 0; k < 3; k++) out.d[at + k] = row[x * n + k] / 255 * solid;
			out.d[at + 3] = solid;
		}
	}
	return out;
}

// solid: without the fourth number, as Steam wants most pictures.
export function write(file, p, solid = false) {
	const n = solid ? 3 : 4, raw = Buffer.alloc((p.w * n + 1) * p.h);
	for (let y = 0; y < p.h; y++) {
		raw[y * (p.w * n + 1)] = 1;
		const was = [0, 0, 0, 0];
		for (let x = 0; x < p.w; x++) {
			const at = (y * p.w + x) * 4, a = p.d[at + 3];
			for (let k = 0; k < n; k++) {
				const v = Math.round(Math.min(Math.max(k === 3 ? a : a ? p.d[at + k] / (solid ? 1 : a) : 0, 0), 1) * 255);
				raw[y * (p.w * n + 1) + 1 + x * n + k] = v - was[k];
				was[k] = v;
			}
		}
	}
	const part = (name, data) => { const b = Buffer.concat([Buffer.from(name), data]), l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(data.length); c.writeUInt32BE(crc32(b)); return Buffer.concat([l, b, c]); };
	const head = Buffer.alloc(13); head.writeUInt32BE(p.w, 0); head.writeUInt32BE(p.h, 4); head.set([8, solid ? 2 : 6], 8);
	writeFileSync(file, Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), part('IHDR', head), part('IDAT', deflateSync(raw, {level: 9})), part('IEND', Buffer.alloc(0))]));
}

// The part of the picture from x, y on, w wide and h high, scaled to this size.
export function cut(p, x, y, w, h, wide, high) {
	const across = scaled(p.w, x, w, wide), down = scaled(p.h, y, h, high), half = empty(wide, p.h), out = empty(wide, high);
	for (let j = Math.max(Math.floor(y) - 2, 0); j < Math.min(Math.ceil(y + h) + 2, p.h); j++) for (let i = 0; i < wide; i++) for (const [from, much] of across[i]) for (let k = 0; k < 4; k++) half.d[(j * wide + i) * 4 + k] += p.d[(j * p.w + from) * 4 + k] * much;
	for (let j = 0; j < high; j++) for (const [from, much] of down[j]) for (let i = 0; i < wide * 4; i++) out.d[j * wide * 4 + i] += half.d[from * wide * 4 + i] * much;
	return out;
}
function scaled(all, from, long, to) {
	const by = long / to, reach = Math.max(by, 1);
	return Array.from({length: to}, (_, i) => {
		const at = from + (i + 0.5) * by - 0.5, some = [];
		let sum = 0;
		for (let k = Math.ceil(at - reach); k <= at + reach; k++) { const much = 1 - Math.abs(k - at) / reach; if (much > 0) { some.push([Math.min(Math.max(k, 0), all - 1), much]); sum += much; } }
		return some.map(([k, much]) => [k, much / sum]);
	});
}
// As much of the picture as fits this shape. at: which part, 0 to 1 across and down. zoom: more than 1 goes closer.
export function fill(p, wide, high, at = [0.5, 0.5], zoom = 1) {
	const by = Math.min(p.w / wide, p.h / high) / zoom;
	return cut(p, (p.w - wide * by) * at[0], (p.h - high * by) * at[1], wide * by, high * by, wide, high);
}

export function lay(on, p, x = 0, y = 0, much = 1) {
	for (let j = Math.max(0, -y); j < Math.min(p.h, on.h - y); j++) for (let i = Math.max(0, -x); i < Math.min(p.w, on.w - x); i++) {
		const a = (j * p.w + i) * 4, b = ((j + y) * on.w + i + x) * 4, left = 1 - p.d[a + 3] * much;
		for (let k = 0; k < 4; k++) on.d[b + k] = p.d[a + k] * much + on.d[b + k] * left;
	}
	return on;
}
// Each dot anew: how(x, y, [r, g, b, a]) changes the four numbers in place.
export function each(p, how) {
	for (let y = 0; y < p.h; y++) for (let x = 0; x < p.w; x++) how(x, y, p.d.subarray((y * p.w + x) * 4, (y * p.w + x) * 4 + 4));
	return p;
}
export const darken = (p, much) => each(p, (x, y, c) => { const m = 1 - much(x / p.w, y / p.h); for (let k = 0; k < 3; k++) c[k] *= m; });

function blur(mask, w, h, r) {
	for (let turn = 0; turn < 3; turn++) for (const [step, many, lines, next] of [[1, w, h, w], [w, h, w, 1]]) for (let l = 0; l < lines; l++) {
		const was = new Float32Array(many);
		let sum = 0;
		for (let i = 0; i < many; i++) was[i] = mask[l * next + i * step];
		for (let i = -r; i < many; i++) { sum += (was[i + r] ?? 0) - (was[i - r - 1] ?? 0); if (i >= 0) mask[l * next + i * step] = sum / (2 * r + 1); }
	}
	return mask;
}
// How much of each dot the shapes cover.
function covers(shapes, w, h) {
	const S = 4, out = new Float32Array(w * h), line = new Uint8Array(w * S);
	for (let j = 0; j < h * S; j++) {
		const y = (j + 0.5) / S;
		line.fill(0);
		for (const s of shapes) {
			const at = [];
			for (let i = 0; i < s.length; i++) { const [a, b] = s[i], [c, d] = s[(i + 1) % s.length]; if (b <= y !== d <= y) at.push(a + (y - b) / (d - b) * (c - a)); }
			at.sort((a, b) => a - b);
			for (let i = 0; i + 1 < at.length; i += 2) line.fill(1, Math.max(Math.round(at[i] * S), 0), Math.max(Math.round(at[i + 1] * S), 0));
		}
		for (let x = 0; x < w * S; x++) if (line[x]) out[Math.floor(j / S) * w + Math.floor(x / S)] += 1 / S ** 2;
	}
	return out;
}
const thicker = (shapes, r) => shapes.concat(shapes.flatMap(s => s.flatMap(([a, b], i) => {
	const [c, d] = s[(i + 1) % s.length], long = Math.hypot(c - a, d - b) || 1, x = (b - d) / long * r, y = (c - a) / long * r;
	return [[[a + x, b + y], [c + x, d + y], [c - x, d - y], [a - x, b - y]], Array.from({length: 10}, (_, k) => [a + Math.cos(k * 0.628) * r, b + Math.sin(k * 0.628) * r])];
})));

let cuts;
// The name of the game, this wide, on nothing. lines: how the name is broken. Bone, hacked with a knife (letters.gd), blood from the top down in blocks as on the icon, red and ink behind.
// blood: false leaves the blood out, for stores that show the name to children.
export function logo(wide, lines = ['GRAVE', 'SCRaPeR'], glow = 1, blood = true) {
	cuts ??= JSON.parse(spawnSync('docker', ['run', '--rm', '-v', `${join(import.meta.dirname, '..')}:/from:ro`, '--entrypoint', 'sh', 'godot-arm', '-c', 'mkdir /tmp/g && cp -r /from/game /from/project.godot /tmp/g && cp /from/store/letters.gd /tmp/g && cd /tmp/g && godot --headless --script letters.gd'], {encoding: 'utf8'}).stdout.match(/LETTERS (.*)/)[1]);
	const rim = wide * 0.055, inside = wide - rim * 2, all = [];
	let top = rim * 0.9;
	for (const line of lines) {
		const size = inside / ([...line].reduce((sum, c) => sum + cuts[c][0], 0) - 0.1), shapes = [];
		let x = rim;
		for (const c of line) {
			for (const one of cuts[c][1]) shapes.push(Array.from({length: one.length / 2}, (_, i) => [x + one[i * 2] * size, top + (1.02 - one[i * 2 + 1]) * size]));
			x += cuts[c][0] * size;
		}
		all.push({shapes, top, size});
		top += size * 1.21;
	}
	const high = Math.round(top + rim * 0.2), out = empty(wide, high), block = Math.max(wide / 150, 1), off = wide * 0.0085;
	const paint = (mask, colour, much = 1) => each(out, (x, y, c) => { const m = Math.min(mask[y * wide + x], 1) * much, p = typeof colour === 'function' ? colour(x, y) : colour; for (let k = 0; k < 3; k++) c[k] = p[k] * m + c[k] * (1 - m); c[3] = m + c[3] * (1 - m); });
	const every = all.flatMap(l => l.shapes), moved = every.map(s => s.map(([x, y]) => [x + off, y + off * 1.1]));
	if (glow) paint(blur(covers(thicker(every, off * 1.4), wide, high), wide, high, Math.round(wide * 0.012)), rgb(INK), 0.85 * glow);
	paint(covers(thicker(every.concat(moved), off * 0.75), wide, high), rgb(INK));
	paint(covers(moved, wide, high), rgb(BLOOD).map(v => v * 0.8));
	for (const {shapes, top, size} of all) paint(covers(shapes, wide, high), (x, y) => {
		const i = Math.floor(x / block), j = Math.floor(y / block), runs = (0.1 + 0.36 * rnd(Math.floor(i / 2), Math.round(size), 5) ** 2.2) * size / block;
		return blood && j - Math.floor((top + size * 0.02) / block) < runs ? rgb('#c4150f').map(v => v * (0.72 + 0.4 * rnd(i, j, 3))) : rgb(BONE).map(v => v * (0.9 + 0.12 * rnd(i, j)));
	});
	return out;
}
