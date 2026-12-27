// Lays pictures out on one page, with a line of text over each picture (sheet.gd does the drawing, in Docker).
//   sheet('page.png', 900, 2, [{file: 'a.png', text: 'before'}, {file: 'b.png', text: 'after', against: 'a.png'}], ['a line of text below'])
// `against` adds how different the picture is from another picture, and `diff: true` shows only what's different, eight times as bright. Gives back what was said about the differences.
import {spawnSync} from 'node:child_process';
import {copyFileSync, existsSync, mkdtempSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {basename, dirname, join, resolve} from 'node:path';

export function sheet(out, column, across, cells, lines = []) {
	for (const c of cells) for (const f of [c.file, c.against]) if (f && !existsSync(f)) throw Error('no picture ' + f);
	const job = mkdtempSync(join(tmpdir(), 'sheet-')), folders = [];
	const inside = file => {
		const folder = dirname(resolve(file));
		if (!folders.includes(folder)) folders.push(folder);
		return `/in${folders.indexOf(folder)}/${basename(file)}`;
	};
	const all = cells.map(c => ({...c, file: inside(c.file), against: c.against && inside(c.against)}));
	writeFileSync(join(job, 'project.godot'), 'config_version=5\n');
	writeFileSync(join(job, 'job.json'), JSON.stringify({column, across, cells: all, lines}));
	copyFileSync(join(import.meta.dirname, 'sheet.gd'), join(job, 'sheet.gd'));
	const said = spawnSync('docker', ['run', '--rm', '-v', `${job}:/job`, ...folders.flatMap((f, i) => ['-v', `${f}:/in${i}:ro`]), '--entrypoint', 'godot', 'godot-arm', '--headless', '--path', '/job', '--script', 'sheet.gd'], {encoding: 'utf8'});
	try {
		copyFileSync(join(job, 'sheet.png'), resolve(out));
	} catch {
		throw Error('no page: ' + said.stdout + said.stderr);
	} finally {
		rmSync(job, {recursive: true, force: true});
	}
	return said.stdout.split('\n').filter(l => l.startsWith('SAYS ')).map(l => l.slice(5));
}
