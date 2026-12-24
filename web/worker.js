// Cloudflare serves the files in build/ by itself. This only runs for what isn't there:
// index.wasm is over its 25 MiB limit per file, so it is uploaded compressed as index.wasm.br.
export default {
	async fetch(request, env) {
		const url = new URL(request.url);
		if (url.pathname !== '/gravescraper/index.wasm') return new Response('Not found', {status: 404});
		url.pathname += '.br';
		const file = await env.ASSETS.fetch(new Request(url, request));
		const headers = new Headers(file.headers);
		headers.set('Content-Type', 'application/wasm'); // lets the browser compile it while it downloads
		headers.set('Content-Encoding', 'br');
		return new Response(file.body, {status: file.status, headers, encodeBody: 'manual'});
	},
};
