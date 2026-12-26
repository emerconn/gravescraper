// The room between a game and whoever is its tower: somebody with a phone who scanned the code on the headstone (game/phone.gd,
// tower.html). There are two places in it: the game's, and the hand's. What one sends goes to the other as it is, and nothing is kept.
// Who may have which place:
// - The code is made from a secret only the game knows (`code_of`), so knowing the code never makes anybody the game.
// - Whoever has the code may be the hand, as long as the game is there and nobody else is. `me` is made up once for each page, so
//   someone whose line broke gets their place back. The game throws a hand out by hanging up, and its next code is another one.
import {DurableObject} from 'cloudflare:workers';

const LETTERS = 'abcdefghjkmnpqrstuvwxyz23456789'; // the same as in game/net.gd
const PLACES = {
	game: {rate: 8, burst: 60, longest: 16 * 1024}, // messages a second, how many at once, and bytes in one
	hand: {rate: 10, burst: 40, longest: 16},
};
const ASLEEP = 30; // seconds without a word from a hand, and somebody else may have its place

export const code_of = async secret => {
	const hashed = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(secret)));
	return [...hashed.slice(0, 10)].map(b => LETTERS[b % LETTERS.length]).join('');
};

export class Tower extends DurableObject {
	heard = new WeakMap(); // when each last said something, and how much more it may say
	woke = Date.now(); // it forgets that when it sleeps

	constructor(ctx, env) {
		super(ctx, env);
		ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong')); // it goes on sleeping
	}

	async fetch(request) {
		const url = new URL(request.url), as = url.searchParams.get('as'), secret = (url.searchParams.get('me') ?? '').slice(0, 40);
		const {0: client, 1: server} = new WebSocketPair();
		const no = why => { // say so, because a page can't see why a WebSocket was refused
			server.accept();
			server.close(4000, why);
			return new Response(null, {status: 101, webSocket: client});
		};
		if (!PLACES[as] || secret.length < 8) return no('nobody');
		if (as === 'game' && await code_of(secret) !== url.pathname.split('/').pop()) return no('nobody');
		if (as === 'hand' && !this.one('game')) return no('nobody');
		const there = this.one(as);
		if (there) {
			const quiet = Date.now() - (this.heard.get(there)?.at ?? this.woke);
			if (as === 'hand' && there.deserializeAttachment().secret !== secret && quiet < ASLEEP * 1000) return no('taken');
			there.close(4000, 'replaced');
		}
		this.ctx.acceptWebSocket(server, [as]);
		server.serializeAttachment({as, secret});
		this.heard.set(server, {at: Date.now(), many: PLACES[as].burst});
		this.say(server, {you: as, hand: !!this.one('hand')});
		if (as === 'hand') this.say(this.one('game'), {hand: true});
		return new Response(null, {status: 101, webSocket: client});
	}

	webSocketMessage(ws, data) {
		if (ws.readyState !== WebSocket.OPEN) return;
		const {as} = ws.deserializeAttachment(), {rate, burst, longest} = PLACES[as];
		if ((typeof data === 'string' && as === 'hand') || (data.byteLength ?? data.length) > longest) return this.gone(ws, 1008, 'not a message');
		const now = Date.now(), was = this.heard.get(ws) ?? {at: now, many: burst};
		const many = Math.min(burst, was.many + (now - was.at) / 1000 * rate) - 1;
		this.heard.set(ws, {at: now, many});
		if (many < 0) return this.gone(ws, 1008, 'too many messages');
		const other = this.one(as === 'game' ? 'hand' : 'game');
		try { other?.send(data); } catch {} // it's closing
	}

	webSocketClose(ws) { this.gone(ws); }
	webSocketError(ws) { this.gone(ws); }

	gone(ws, code = 1000, why = '') {
		const {as} = ws.deserializeAttachment();
		try { ws.close(code, why); } catch {} // it already is
		if (this.one(as)) return; // they came back already
		if (as === 'hand') this.say(this.one('game'), {hand: false});
		else this.say(this.one('hand'), {game: false});
	}

	one(as) { // getWebSockets also has those that are closing
		return this.ctx.getWebSockets(as).find(ws => ws.readyState === WebSocket.OPEN);
	}

	say(ws, what) {
		try { ws?.send(JSON.stringify(what)); } catch {}
	}
}
