// Cloudflare serves the files in build/ alone. This worker only runs for what isn't there:
// index.wasm is over Cloudflare's 25 MiB limit per file, so index.wasm is uploaded compressed as index.wasm.br.
// And /gravescraper/room/<code>, where people who play together meet (game/net.gd), and /gravescraper/tower/<code>, where a game
// meets the phone of the friend who is the game's tower (tower.js).
import {DurableObject} from 'cloudflare:workers';

export {Tower} from './tower.js';

const MOST = 4; // players
const LONGEST = 64 * 1024; // bytes in a message
const RATE = 40; // messages a second from one player
const PATIENCE = 15; // seconds. What a bad line held up for that long may come all at once, and a player who is silent for longer is gone

export default {
	async fetch(request, env) {
		const url = new URL(request.url);
		const room = url.pathname.match(/^\/gravescraper\/(room|tower)\/([a-z0-9]{8,16})$/);
		if (room) {
			if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') return new Response('Expected a WebSocket', {status: 426});
			// Browsers always say which page is asking, and only ours may.
			if (request.headers.get('Origin') !== url.origin) return new Response('Not from here', {status: 403});
			const {success} = await env.KNOCKS.limit({key: request.headers.get('CF-Connecting-IP') ?? ''}); // or one script uses up the free plan for everybody
			if (!success) return new Response('Too often', {status: 429});
			return (room[1] === 'tower' ? env.TOWERS : env.ROOMS).getByName(room[2]).fetch(request);
		}
		if (url.pathname !== '/gravescraper/index.wasm') return new Response('Not found', {status: 404});
		url.pathname += '.br';
		const file = await env.ASSETS.fetch(new Request(url, request));
		const headers = new Headers(file.headers);
		headers.set('Content-Type', 'application/wasm'); // lets the browser compile the file during the download
		headers.set('Content-Encoding', 'br');
		return new Response(file.body, {status: file.status, headers, encodeBody: 'manual'});
	},
};

// One room. The room knows nothing about the game: the room says which players are here, and passes on what the players send. The first byte of a message is
// the player the message is for (a player's number, or 255 for everybody else), and is replaced by the player the message is from.
// Each player has a number from 0 to 3, and `since` counts up: the player who has been here longest runs the waves.
// In the address: `me`, a secret made up once for each page, so that a player whose line broke gets the same number back; `id`, the
// number the player had, for when the room restarted; and `build`, because two versions of the game may not understand each other.
export class Room extends DurableObject {
	budget = new WeakMap(); // how many messages each player may still send, and when the player last did

	async fetch(request) {
		const asked = new URL(request.url).searchParams;
		const secret = (asked.get('me') ?? '').slice(0, 40), build = (asked.get('build') ?? '').slice(0, 40);
		const {0: client, 1: server} = new WebSocketPair();
		const ghost = this.open().find(ws => secret && ws.deserializeAttachment().secret === secret); // the room hasn't noticed yet that the player's line broke
		const here = this.open().filter(ws => ws !== ghost).map(ws => ws.deserializeAttachment());
		const no = here.length >= MOST ? 'full' : here.some(p => p.build !== build) ? 'old' : '';
		if (no) { // say so, because a page can't see why a WebSocket was refused
			server.accept();
			server.send(JSON.stringify({[no]: true}));
			server.close(4000, no);
			return new Response(null, {status: 101, webSocket: client});
		}
		const wish = ghost ? ghost.deserializeAttachment().id : parseInt(asked.get('id'));
		if (ghost) this.drop(ghost, 4000, 'came back');
		for (const ws of this.open()) this.budget_of(ws).at = Date.now(); // a player who was alone had nobody to talk to
		const free = [...Array(MOST).keys()].filter(n => !here.some(p => p.id === n));
		const me = {id: free.includes(wish) ? wish : free[0], since: Math.max(0, ...here.map(p => p.since)) + 1};
		for (const ws of this.open()) this.say(ws, JSON.stringify({came: me}));
		this.ctx.acceptWebSocket(server); // the room may sleep while nobody says anything
		server.serializeAttachment({...me, secret, build});
		this.say(server, JSON.stringify({you: me.id, here: [...here.map(({id, since}) => ({id, since})), me]}));
		return new Response(null, {status: 101, webSocket: client});
	}

	webSocketMessage(ws, data) {
		if (ws.readyState !== WebSocket.OPEN) return; // what was still on the way when the room closed the line
		if (typeof data === 'string' || data.byteLength < 2 || data.byteLength > LONGEST) return this.drop(ws, 1008, 'not a message');
		const now = Date.now(), left = this.budget_of(ws);
		left.many = Math.min(RATE * PATIENCE, left.many + (now - left.at) / 1000 * RATE) - 1;
		left.at = now;
		if (left.many < 0) return this.drop(ws, 1008, 'too many messages');
		const bytes = new Uint8Array(data);
		const to = bytes[0];
		bytes[0] = ws.deserializeAttachment().id;
		for (const other of this.open()) {
			if (other === ws) continue;
			if (to === 255 || other.deserializeAttachment().id === to) this.say(other, bytes);
			if (now - this.budget_of(other).at > PATIENCE * 1000) this.drop(other, 4001, 'silent'); // asleep, or the player's line is dead
		}
	}

	webSocketClose(ws) {
		this.drop(ws);
	}

	webSocketError(ws) {
		this.drop(ws);
	}

	drop(ws, code = 1000, why = '') {
		const {id} = ws.deserializeAttachment();
		try { ws.close(code, why); } catch {} // the line already is closed
		const others = this.open().filter(other => other !== ws);
		if (others.some(other => other.deserializeAttachment().id === id)) return; // the player came back, or another player has that number now
		for (const other of others) this.say(other, JSON.stringify({left: id}));
	}

	open() { // getWebSockets also has lines that are closing
		return this.ctx.getWebSockets().filter(ws => ws.readyState === WebSocket.OPEN);
	}

	budget_of(ws) {
		if (!this.budget.has(ws)) this.budget.set(ws, {many: RATE * PATIENCE, at: Date.now()});
		return this.budget.get(ws);
	}

	say(ws, data) {
		try { ws.send(data); } catch {} // the line is closing
	}
}
