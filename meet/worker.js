// The meeting point: two games that want to play together tell each other here where each game is, and then open the way between the two routers from inside
// (game/meet.gd). No word of the fight ever goes through here.
// The host keeps one line open (/host/<room>), and a guest comes for a few seconds (/guest/<room>). The room is a number that only players with the code can
// work out. What the two write is sealed with the code, so the meeting point can't read a letter, and passes each letter on: from a guest to the host with the guest's
// number in front, and from the host to the guest whose number stands in front. Nothing is stored, nothing is logged.
// While nobody writes, the room sleeps and costs nothing, also with the host's line open.
import {DurableObject} from 'cloudflare:workers';

const PATH = /^\/(host|guest)\/([0-9a-f]{32})$/;
const LETTER = 1024; // bytes in a letter at most
const LETTERS = 60; // from one line in a minute
const GUESTS = 8; // at once: when one more comes, the guest who has been here longest goes
const NOBODY = 4004, NONSENSE = 4002, TOO_MUCH = 4029, REPLACED = 4000; // why a line ends

export default {
	async fetch(request, env) {
		const [, who, room] = new URL(request.url).pathname.match(PATH) ?? [];
		if (!room || request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') return new Response(null, {status: 404});
		if (!(await env.PACE.limit({key: request.headers.get('CF-Connecting-IP') ?? 'nobody'})).success) return new Response(null, {status: 429});
		return env.ROOMS.get(env.ROOMS.idFromName(room)).fetch(new Request('http://room/' + who, {headers: {Upgrade: 'websocket'}})); // without the address
	},
};

export class Room extends DurableObject {
	fetch(request) {
		const [there, here] = Object.values(new WebSocketPair()), guests = this.ctx.getWebSockets('guest');
		if (request.url.endsWith('/host')) {
			for (const old of this.ctx.getWebSockets()) old.close(REPLACED); // the host's line broke, and the host is back
			this.ctx.acceptWebSocket(here, ['host']);
			here.serializeAttachment({id: 0, came: Date.now(), from: Date.now(), letters: 0});
		} else if (!this.host()) {
			here.accept();
			here.close(NOBODY);
		} else {
			const all = guests.filter(g => g.readyState === WebSocket.OPEN).map(g => ({g, ...g.deserializeAttachment()})).sort((a, b) => a.came - b.came);
			for (const {g} of all.splice(0, Math.max(all.length + 1 - GUESTS, 0))) g.close(TOO_MUCH);
			let id = 1;
			while (all.some(a => a.id === id)) id++;
			this.ctx.acceptWebSocket(here, ['guest']);
			here.serializeAttachment({id, came: Date.now(), from: Date.now(), letters: 0});
		}
		return new Response(null, {status: 101, webSocket: there});
	}

	host() {
		return this.ctx.getWebSockets('host').find(h => h.readyState === WebSocket.OPEN);
	}

	webSocketMessage(from, letter) {
		const me = from.deserializeAttachment(), now = Date.now();
		if (now - me.from > 60000) Object.assign(me, {from: now, letters: 0});
		from.serializeAttachment({...me, letters: ++me.letters});
		if (me.letters > LETTERS) return from.close(TOO_MUCH);
		if (typeof letter === 'string' || letter.byteLength < 2 || letter.byteLength > LETTER) return from.close(NONSENSE);
		const bytes = new Uint8Array(letter);
		if (me.id) return this.host() ? this.host().send(new Uint8Array([me.id, ...bytes])) : from.close(NOBODY);
		this.ctx.getWebSockets('guest').find(g => g.deserializeAttachment().id === bytes[0])?.send(bytes.slice(1));
	}

	webSocketClose(line, code) {
		line.close(code === 1005 || code === 1006 ? 1000 : code);
	}

	webSocketError() {}
}
