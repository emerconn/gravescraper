// Service worker that adds the headers threads need, because GitHub Pages can't send them.
// Registered by html/head_include in export_presets.cfg. It caches nothing.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('fetch', e => {
	if (new URL(e.request.url).origin !== location.origin) return;
	e.respondWith(fetch(e.request).then(r => {
		const headers = new Headers(r.headers);
		headers.set('Cross-Origin-Opener-Policy', 'same-origin');
		headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
		return new Response(r.body, {status: r.status, statusText: r.statusText, headers});
	}));
});
