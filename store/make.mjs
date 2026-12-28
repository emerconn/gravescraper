// Draws every picture that the stores want, from the logo, the block city and the key pictures in shared/source: node store/make.mjs         all stores
//                                                                                                              node store/make.mjs itch    only one
// The list below is the whole truth: for a new store add a line for each picture, with the store's size. How the source pictures are taken: notes/stores.md.
import {existsSync, mkdirSync} from 'node:fs';
import {join} from 'node:path';
import {NIGHT, cut, darken, each, empty, fill, lay, logo, read, rgb, rnd, write} from './draw.mjs';

const here = import.meta.dirname, source = {}, logos = {};
const key = name => source[name] ??= read(join(here, 'shared/source', name + '.png'));
const named = (wide, lines) => logos[wide + String(lines)] ??= logo(Math.round(wide), lines);
const ONE = ['GRAVESCRaPeR'], TWO = ['GRAVE', 'SCRaPeR'];

// A key picture with the name of the game over the picture. at and zoom: which part of the picture. where: the middle of the name, 0 to 1. big: how wide the name is, as a share of the picture.
function capsule(wide, high, {of = 'crowd', at = [0.5, 0.5], zoom = 1, lines = TWO, where = [0.5, 0.74], big = 0.8, dark = 0.5}) {
	const p = fill(key(of), wide, high, at, zoom), name = named(wide * big, lines), tall = name.h / high;
	each(p, (x, y, c) => { for (let k = 0; k < 3; k++) c[k] = Math.min(c[k] * 1.12, 1); });
	darken(p, (x, y) => Math.min(dark * Math.exp(-((Math.max(Math.abs(y - where[1]) - tall * 0.3, 0) / 0.12) ** 2)) + 0.5 * Math.max(Math.abs(x - 0.5) * 2 - 0.65, 0), 1));
	return lay(p, name, Math.round(wide * where[0] - name.w / 2), Math.round(high * where[1] - name.h / 2));
}

// The city at night in blocks, as on the icon (test/icon.mjs), as wide as wanted. block: dots to a block. low: where the ground is, 0 to 1.
function city(wide, high, {block = 12, low = 1, moon = [0.82, 0.22, 8], bright = 1, seed = 1}) {
	const sky = [rgb('#0b1418'), rgb('#1d3c40')], down = Math.floor(high * low / block);
	return each(empty(wide, high), (px, py, c) => {
		const x = Math.floor(px / block), y = Math.floor(py / block), n = rnd(x, y, seed), left = down - y;
		let v = sky[0].map((s, k) => s + (sky[1][k] - s) * Math.min(Math.max(y / down * 1.15 - 0.1, 0), 1) * (0.94 + 0.12 * n));
		const mx = x - moon[0] * wide / block, my = y - moon[1] * down, far = Math.hypot(mx, my);
		v = far < moon[2] ? rgb('#d6dbc2').map(s => s * (0.9 + 0.1 * n) * (rnd(x >> 1, y >> 1, 3) < 0.22 ? 0.85 : 1)) : v.map((s, k) => s + [0.05, 0.075, 0.07][k] * Math.exp(-(far - moon[2]) / 9));
		for (const [deep, step, tall, colour, lights] of [[0, 5, 0.62, '#142428', 0.05], [1, 4, 0.42, '#0c171a', 0.1]]) { // towers far away, and towers near
			const t = Math.floor((x + deep * 2) / step), top = down * tall * (0.35 + 0.65 * rnd(t, 7 + deep, seed));
			if (left >= 0 && left < top) v = left < top - 1 && (x + deep * 2) % step && rnd(x, y, 5 + deep) < lights * (y % 2 ? 1.6 : 0.4) ? rgb(rnd(x, y, 9) < 0.8 ? '#c47a26' : '#7fa8a4').map(s => s * (deep ? 1 : 0.6)) : rgb(colour).map(s => s * (0.9 + 0.2 * n));
		}
		if (left < 0) v = rgb('#0a1315');
		const u = px / block - x, w = py / block - y, edge = u < 0.09 || w < 0.09 ? 1.1 : u > 0.91 || w > 0.91 ? 0.86 : 1;
		c.set([...v.map(s => s * edge * bright), 1]);
	});
}
const fades = (p, from, to = 1, into = NIGHT) => { const n = rgb(into); return each(p, (x, y, c) => { const m = Math.min(Math.max((y / p.h - from) / (to - from), 0), 1); for (let k = 0; k < 3; k++) c[k] += (n[k] - c[k]) * m; }); };

const stores = {
	shared: {
		'logo.png': () => named(1280, TWO), // see-through: for a video, a letter, a store that lays the logo over a picture
		'logo_wide.png': () => named(1920, ONE),
	},
	itch: {
		'cover.png': () => capsule(630, 500, {where: [0.5, 0.71], big: 0.76, at: [0.4, 0.72], zoom: 1.35}),
		'banner.png': () => { // over the text, on nothing, so the city behind shows through
			const p = empty(960, 230), name = named(940, ONE);
			return lay(p, name, 10, Math.round((230 - name.h) / 2));
		},
		'background.png': () => fades(city(1920, 1200, {block: 12, low: 0.74, bright: 0.72}), 0.62, 0.95),
	},
	// Ready for later, from Valve's page of 2026-12-27 (partner.steamgames.com/doc/store/assets/standard): only the name of the game may stand on a capsule, no blood on a capsule (PG-13).
	steam: {
		'header_capsule.png': () => capsule(920, 430, {where: [0.5, 0.67], big: 0.48, at: [0.22, 0.8], zoom: 1.2}),
		'small_capsule.png': () => capsule(462, 174, {lines: ONE, where: [0.5, 0.5], big: 0.97, at: [0.3, 0.45], zoom: 1.1, dark: 0.6}),
		'main_capsule.png': () => capsule(1232, 706, {where: [0.5, 0.71], big: 0.52, at: [0.25, 0.7], zoom: 1.15}),
		'vertical_capsule.png': () => capsule(748, 896, {where: [0.5, 0.75], big: 0.9, at: [0.42, 0.6], zoom: 1.2}),
		'library_capsule.png': () => capsule(600, 900, {where: [0.5, 0.77], big: 0.92, at: [0.43, 0.5], zoom: 1.12}),
		'library_header.png': () => capsule(920, 430, {where: [0.5, 0.67], big: 0.48, at: [0.22, 0.8], zoom: 1.2}),
		'library_logo.png': () => named(1280, TWO),
		'page_background.png': () => fades(city(1438, 810, {block: 9, low: 0.8, bright: 0.5}), 0.55),
	},
};

const wanted = process.argv.slice(2);
for (const [store, all] of Object.entries(stores)) {
	if (wanted.length && !wanted.includes(store)) continue;
	mkdirSync(join(here, store), {recursive: true});
	for (const [name, draw] of Object.entries(all)) {
		const p = draw(), seen = p.d.some((v, i) => i % 4 === 3 && v < 0.999);
		write(join(here, store, name), p, !seen);
		console.log(`${store}/${name}  ${p.w}x${p.h}`);
	}
}
