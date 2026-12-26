// A port that nobody uses, from the high ones that macOS gives out itself (49152 and up). The tests once counted up from 7000, which
// AirPlay has, and a run that got it waited for ever, with everybody else behind it.
import {createServer} from 'node:net';
export const freePort = () => new Promise(done => {
	const s = createServer();
	s.listen(0, '127.0.0.1', () => { const {port} = s.address(); s.close(() => done(port)); });
});
// Until something answers there. It gives up after 90 seconds.
export async function answers(url) {
	for (const until = Date.now() + 90000; !await fetch(url).then(r => r.ok, () => false);) {
		if (Date.now() > until) throw Error('nothing answers at ' + url);
		await new Promise(r => setTimeout(r, 200));
	}
}
