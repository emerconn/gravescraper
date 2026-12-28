// The room between a game and the person who is the game's tower: a person with a phone who scanned the code on the headstone (game/phone.gd,
// tower.html). There are two places in the room: the game's, and the hand's. What the game sends goes to the hand unchanged, and the other way round, and nothing is kept.
// Who may have which place:
// - The code is made from a secret only the game knows (`code_of`), so knowing the code never makes anybody the game.
// - Any person with the code may be the hand, as long as the game is there and no other hand is. `me` is made up once for each page, so
//   a person whose line broke gets the same place back. The game throws a hand out by hanging up, and the game's next code is a new code.
import {DurableObject} from 'cloudflare:workers';

const LETTERS = 'abcdefghjkmnpqrstuvwxyz23456789'; // the same as in game/net.gd
const PLACES = {
	game: {rate: 8, burst: 60, longest: 16 * 1024}, // messages a second, how many at once, and bytes in one
	hand: {rate: 10, burst: 40, longest: 16},
};
const ASLEEP = 30; // seconds without a word from a hand, and another person may have the hand's place

export const code_of = async secret => {
	const hashed = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(secret)));
	return [...hashed.slice(0, 10)].map(b => LETTERS[b % LETTERS.length]).join('');
};

export class Tower extends DurableObject {
	heard = new WeakMap(); // when each socket last said something, and how much more the socket may say
	woke = Date.now(); // the room forgets `heard` when the room sleeps

	constructor(ctx, env) {
		super(ctx, env);
		ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong')); // the room goes on sleeping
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
		try { other?.send(data); } catch {} // the other socket is closing
	}

	webSocketClose(ws) { this.gone(ws); }
	webSocketError(ws) { this.gone(ws); }

	gone(ws, code = 1000, why = '') {
		const {as} = ws.deserializeAttachment();
		try { ws.close(code, why); } catch {} // the socket is closed already
		if (this.one(as)) return; // the game or hand came back already
		if (as === 'hand') this.say(this.one('game'), {hand: false});
		else this.say(this.one('hand'), {game: false});
	}

	one(as) { // getWebSockets also has sockets that are closing
		return this.ctx.getWebSockets(as).find(ws => ws.readyState === WebSocket.OPEN);
	}

	say(ws, what) {
		try { ws?.send(JSON.stringify(what)); } catch {}
	}
}
