// Asks Cloudflare the question of the purse (`asks_use` in worker.js) with the real key, because the Worker itself says nothing when the answer is wrong. KEY=... ACCOUNT=... node numbers.mjs
import {readFileSync} from 'node:fs';

const query = readFileSync('worker.js', 'utf8').match(/query: '([^']+)'/)[1], day = ms => new Date(ms).toISOString().slice(0, 10);
const answer = await fetch('https://api.cloudflare.com/client/v4/graphql', {method: 'POST', headers: {Authorization: `Bearer ${process.env.KEY}`, 'Content-Type': 'application/json'}, signal: AbortSignal.timeout(9000),
	body: JSON.stringify({query, variables: {a: process.env.ACCOUNT, from: day(Date.now() - 30 * 86400000), to: day(Date.now())}})});
const all = await answer.json().catch(() => ({})), groups = all.data?.viewer?.accounts?.[0]?.callsTurnUsageAdaptiveGroups;
const wrong = !answer.ok ? `error ${answer.status}` : all.errors?.length ? all.errors.map(e => e.message.replaceAll(process.env.ACCOUNT, '...')).join(', ') : !groups ? 'no account in the answer' : '';
console.log(wrong ? 'FAIL Cloudflare does not say how much the relay has sent: ' + wrong : `PASS Cloudflare says how much the relay has sent (${groups.length ? 'some' : 'nothing yet'})`);
process.exitCode = +!!wrong;
