import {writeFileSync} from 'node:fs';
import {crc32, deflateSync} from 'node:zlib';

// Draws sounds as pictures: time across, pitch up from 50 Hz to 15 kHz, brighter is louder. Rows fill up first.
export function picture(file, sounds, RATE, rows = 2) {
	const W = 420, H = 130, N = 512, cols = Math.ceil(sounds.length / rows), img = Buffer.alloc((cols * (W + 6) * 3 + 1) * rows * (H + 6));
	const line = cols * (W + 6) * 3 + 1;
	sounds.forEach((x, n) => {
		const secs = Math.max(sounds[n - n % rows].length, 1), cells = [];
		for (let c = 0; c < W; c++) for (let y = 0; y < H; y++) {
			const f = 50 * 300 ** (y / H), s = Math.floor(c / W * secs);
			let a = 0, q = 0;
			for (let i = 0; i < N; i += 1) { const v = (x[s + i] ?? 0) * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / N)); a += v * Math.cos(2 * Math.PI * f * i / RATE); q += v * Math.sin(2 * Math.PI * f * i / RATE); }
			cells.push(10 * Math.log10(a * a + q * q + 1e-9));
		}
		const top = cells.reduce((m, v) => Math.max(m, v), -99);
		cells.forEach((v, i) => {
			const c = Math.floor(i / H), y = i % H, l = Math.max(0, 1 + (v - top) / 55), o = ((n % rows) * (H + 6) + H - 1 - y) * line + 1 + (Math.floor(n / rows) * (W + 6) + c) * 3;
			img[o] = 255 * Math.min(1, l * 2); img[o + 1] = 255 * Math.max(0, l * 2 - 1); img[o + 2] = 90 * (1 - l);
		});
	});
	const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length); b.write(t, 4); d.copy(b, 8); b.writeUInt32BE(crc32(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
	const h = Buffer.alloc(13);
	h.writeUInt32BE((line - 1) / 3); h.writeUInt32BE(rows * (H + 6), 4); h[8] = 8; h[9] = 2;
	writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', h), chunk('IDAT', deflateSync(img)), chunk('IEND', Buffer.alloc(0))]));
}
