// For film.mjs with WATCH=1: what the browser does with the graphics chip while a scene runs. The watch starts when the scene prints
// "FILM -- from here", and says which shaders are only prepared then (each stops the game for 5 to 15 ms: draw the shader in `warm_up`
// instead), which single calls take long, and what a frame spent the time on when the frame took more than 5 ms.
(() => {
	const all = WebGL2RenderingContext.prototype, code = new WeakMap(), log = console.log.bind(console);
	const say = text => log('FILM      GL ' + text);
	let spent = {}, sum = 0, started = false;
	console.log = (...a) => { started ||= String(a[0]).includes('FILM --'); log(...a); };
	for (const name of Object.getOwnPropertyNames(all)) {
		const call = Object.getOwnPropertyDescriptor(all, name).value;
		if (typeof call !== 'function') continue;
		all[name] = function (...a) {
			const from = performance.now(), out = call.apply(this, a), took = performance.now() - from;
			sum += took;
			(spent[name] ??= [0, 0])[0] += took;
			spent[name][1]++;
			if (name === 'shaderSource') code.set(a[0], a[1]);
			if (name === 'compileShader' && started) {
				const text = code.get(a[0]) ?? '', find = pattern => [...text.matchAll(pattern)].map(m => m[1]);
				say(`PREPARES a ${text.includes('gl_Position') ? 'vertex' : 'fragment'} shader: ${find(/^#define ((?:USE|DISABLE|MODE|BASE)_\w+)/gm).join(' ')}, with ${find(/^\s*(?:uniform )?(?:highp |mediump |lowp )?(?:float|vec[234]|ivec2|sampler2D|int|bool)\s+m_(\w+);/gm).join(' ') || 'no settings'}`);
			}
			if (took > 2.5 && started) say(`${name} took ${took.toFixed(1)} ms`);
			return out;
		};
	}
	const frame = () => {
		if (sum > 5 && started) say(`frame ${sum.toFixed(1)} ms: ` + Object.entries(spent).sort((a, b) => b[1][0] - a[1][0]).slice(0, 4).map(([name, s]) => `${name} ${s[0].toFixed(1)} ms in ${s[1]}`).join(', '));
		sum = 0;
		spent = {};
		requestAnimationFrame(frame);
	};
	requestAnimationFrame(frame);
})();
