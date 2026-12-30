// Brings the settings of the domain in line with the secret DOMAIN_SETTINGS, after each upload of the meeting point (meet.yml). The repo and the logs are public, so what the settings
// are stands only in the secret, and this script never prints more than the number of an error. The user knows the settings.
// DOMAIN_SETTINGS is {"zone": the domain, "phase": which list of Cloudflare, "rule": the one rule, found again by "description"}.
const {zone, phase, rule} = JSON.parse(process.env.DOMAIN_SETTINGS);
const ask = async (way, path, body) => {
	const answer = await fetch('https://api.cloudflare.com/client/v4' + path, {method: way, headers: {Authorization: 'Bearer ' + process.env.CLOUDFLARE_API_TOKEN, 'Content-Type': 'application/json'}, body: body && JSON.stringify(body)});
	return {status: answer.status, ...await answer.json().catch(() => ({}))};
};
const ends = (what, said) => { console.log(`::error title=The domain::${what} (${said?.status ?? ''} ${said?.errors?.map(e => e.code).join(' ') ?? ''})`); process.exit(1); };

const found = await ask('GET', '/zones?name=' + zone);
if (!found.result?.length) ends('The key may not look the domain up', found);
const home = `/zones/${found.result[0].id}/rulesets`, list = await ask('GET', `${home}/phases/${phase}/entrypoint`);
if (list.status !== 404 && !list.success) ends('The key may not read the settings', list);
const rules = list.result?.rules ?? [], old = rules.find(r => r.description === rule.description);
if (!old && rules.length) ends('Something else is set already, and stays', list);
const same = old && Object.entries(rule).every(([k, v]) => JSON.stringify(sorted(old[k])) === JSON.stringify(sorted(v)));
if (!same) {
	const said = !list.result ? await ask('POST', home, {name: 'default', kind: 'zone', phase, rules: [rule]})
		: old ? await ask('PATCH', `${home}/${list.result.id}/rules/${old.id}`, rule) : await ask('POST', `${home}/${list.result.id}/rules`, rule);
	if (!said.success) ends('The key may not change the settings', said);
}
console.log(`The domain is set up as wanted (${same ? 'nothing to do' : 'changed'}).`);

// The same whatever the order of names and lists
function sorted(v) {
	if (Array.isArray(v)) return v.map(sorted).sort();
	return v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sorted(v[k])])) : v;
}
