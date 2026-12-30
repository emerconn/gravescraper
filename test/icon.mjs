// Draws the game's icon: a headstone that is a skyscraper, in blocks, with two lit windows for eyes. node test/icon.mjs writes game/icon.png, 1024 dots, with the round
// corners and the empty rim that a Mac wants. Godot makes the icons of the Mac and the Windows app from that picture. Change the picture here, never in the file.
//   node test/icon.mjs <file> store     for a store: 512 dots, the whole square, and no blood
import {writeFileSync} from 'node:fs';
import {deflateSync, crc32} from 'node:zlib';

const STORE = process.argv[3] === 'store';
const CELLS = 32, SIZE = 1024, RIM = STORE ? 0 : 96, BLOCK = (SIZE - RIM * 2) / CELLS, ROUND = STORE ? 0 : 188;
const rnd = (x, y, n = 0) => { let h = (x + 71) * 374761393 ^ (y + 37) * 668265263 ^ n * 1274126177; h = Math.imul(h ^ h >>> 13, 1103515245); return ((h ^ h >>> 16) >>> 0) / 2 ** 32; };
const hex = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16)), mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
// How far the stone goes at the top: the first row of each column, from the left.
const TOP = {7: 9, 8: 6, 9: 5, 10: 4, 11: 3, 12: 3, 13: 2, 14: 2, 15: 2, 16: 2, 17: 2, 18: 2, 19: 3, 20: 3, 21: 4, 22: 5, 23: 6, 24: 9};
const DRIPS = {8: 3, 9: 5, 10: 2, 11: 3, 12: 6, 13: 3, 14: 2, 15: 4, 16: 2, 17: 2, 18: 5, 19: 3, 20: 2, 21: 7, 22: 3, 23: 2};
const TEETH = [[10, 16, 2], [12, 17, 3], [14, 17, 2], [15, 17, 2], [17, 17, 3], [19, 17, 2], [21, 16, 2]];
const LIT = ['21 9', '22 13', '26 21', '26 13', '22 17', '27 9'];

function cell(x, y) { // colour, and whether the block glows
	const n = rnd(x, y), stone = y >= (TOP[x] ?? 99), side = x > 21;
	if (y > 27 + Math.round((Math.abs(x - 15.5) / 7) ** 1.6)) return [mix(hex('#241811'), hex('#3c2a1b'), n), 0];
	if (stone) {
		const eye = [[10, 9], [18, 9]].find(([a, b]) => x >= a && x < a + 4 && y >= b + (a < 15 ? (x > 11 ? 1 : 0) : (x < 20 ? 1 : 0)) && y < b + 4);
		if (eye) return [mix(hex('#ffd23c'), hex('#fff6c4'), +(x > eye[0] && x < eye[0] + 3 && y > eye[1] + 1 && y < eye[1] + 3)), 1];
		if (!STORE && y < TOP[x] + (DRIPS[x] ?? 0)) return [mix(hex('#8e0408'), hex('#d80c12'), n * 0.6 + 0.4 * (y === TOP[x] + DRIPS[x] - 1)), 0];
		if (TEETH.some(([a, b, tall]) => x === a && y >= b && y < b + tall)) return [hex('#ffb040'), 1];
		for (let row = 21; row < 29; row += 4) for (const a of [10, 14, 18]) if (x >= a && x < a + 2 + (a === 14 ? 1 : 0) && y >= row && y < row + 2) return LIT.includes(`${row} ${a}`) || rnd(a, row) < 0.45 ? [hex('#ffa836'), 1] : [hex('#10181a'), 0];
		return [mix(hex(side ? '#4d5352' : '#8f938c'), hex(side ? '#5f6664' : '#adb0a6'), n).map(v => v * (1 - 0.35 * (y / CELLS) ** 2)), 0];
	}
	const tower = Math.floor(x / 3), tall = 13 + Math.floor(rnd(tower, 9) * 9);
	if (y > tall) return (x + y) % 2 && rnd(x, y, 5) < 0.17 ? [hex('#a4621c'), 0.5] : [mix(hex('#0a1214'), hex('#121d20'), n), 0];
	const far = Math.hypot(x - 25, y - 7);
	if (far < 5.4) return [mix(hex('#cfd6bc'), hex('#eef0d8'), n).map(v => v * (rnd(x >> 1, y >> 1, 3) < 0.24 ? 0.84 : 1)), 0.4];
	return [mix(hex('#0c1a20'), hex('#23464a'), y / 22 + (n - 0.5) * 0.12 + Math.max(0, 0.45 - far / 26)), 0];
}

const cells = Array.from({length: CELLS}, (_, y) => Array.from({length: CELLS}, (_, x) => cell(x, y)));
function draw(size) {
	const out = Buffer.alloc(size * size * 4), many = 2, by = SIZE / size;
	for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
		const sum = [0, 0, 0, 0];
		for (let k = 0; k < many * many; k++) {
			const x = (px + (k % many + 0.5) / many) * by - RIM, y = (py + (Math.floor(k / many) + 0.5) / many) * by - RIM, wide = CELLS * BLOCK;
			const cx = Math.max(ROUND - x, x - wide + ROUND, 0), cy = Math.max(ROUND - y, y - wide + ROUND, 0);
			if (x < 0 || y < 0 || x >= wide || y >= wide || cx ** 5 + cy ** 5 > ROUND ** 5) continue;
			const i = Math.floor(x / BLOCK), j = Math.floor(y / BLOCK), [c, glows] = cells[j][i], u = x / BLOCK - i, v = y / BLOCK - j;
			const edge = glows === 1 ? 1 : v < 0.09 || u < 0.09 ? 1.16 : v > 0.91 || u > 0.91 ? 0.74 : 1;
			let light = 0; // what glows lights the blocks around
			for (let b = -2; b < 3; b++) for (let a = -2; a < 3; a++) if (cells[j + b]?.[i + a]?.[1] === 1) light = Math.max(light, 1 - Math.hypot(i + a + 0.5 - x / BLOCK, j + b + 0.5 - y / BLOCK) / 2.6);
			const lit = glows ? c : mix(c, [255, 176, 64], light * 0.42);
			for (let n = 0; n < 3; n++) sum[n] += Math.min(lit[n] * edge, 255);
			sum[3]++;
		}
		const at = (py * size + px) * 4;
		for (let n = 0; n < 3; n++) out[at + n] = sum[3] ? sum[n] / sum[3] : 0;
		out[at + 3] = sum[3] / many ** 2 * 255;
	}
	return out;
}
function png(size) {
	const raw = draw(size), rows = Buffer.concat(Array.from({length: size}, (_, y) => Buffer.concat([Buffer.from([0]), raw.subarray(y * size * 4, (y + 1) * size * 4)])));
	const part = (name, data) => { const b = Buffer.concat([Buffer.from(name), data]), n = Buffer.alloc(4), c = Buffer.alloc(4); n.writeUInt32BE(data.length); c.writeUInt32BE(crc32(b)); return Buffer.concat([n, b, c]); };
	const head = Buffer.alloc(13); head.writeUInt32BE(size, 0); head.writeUInt32BE(size, 4); head.set([8, 6], 8);
	return Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), part('IHDR', head), part('IDAT', deflateSync(rows, {level: 9})), part('IEND', Buffer.alloc(0))]);
}
writeFileSync(process.argv[2] ?? 'game/icon.png', png(STORE ? 512 : SIZE));
