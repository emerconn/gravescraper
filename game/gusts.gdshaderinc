// The gusts of the one wind: a front every 34 metres runs over the floor, for all that hangs (flutter.gd) and for the rain (rain.gd). The sound follows the same front (`gust` in sounds.gd).
// Goes with dice.gdshaderinc.
global uniform vec4 wind; // x, z: which way and how strong, then how far the gusts have run, and a clock that runs faster the harder the wind blows

// The gust that came by last, or the gust before (back = 1). No two gusts are alike: how hard and which way, how soon the gust dies down, and how many seconds ago the front came by.
// The gust blows exp(-dies * since) - exp(-6 * dies * since): up in a third of a second, and down in two or three.
vec2 gust(vec2 at, int back, out float dies, out float since) {
	const float EVERY = 4.86; // seconds, for a front that runs 7 metres a second. The front doesn't run faster in a storm, or everything would jump when the player walks in at a door
	vec2 way = wind.xy / max(length(wind.xy), 0.001);
	float u = (dot(at, way) - wind.z) / 34.0 + 0.13 * sin(dot(at, vec2(-way.y, way.x)) * 0.14);
	vec3 luck = rnd(floor(u) + float(back));
	since = (1.0 - fract(u) + float(back)) * EVERY;
	dies = mix(0.7, 1.6, luck.y);
	vec2 turn = vec2(cos(luck.z * 0.8 - 0.4), sin(luck.z * 0.8 - 0.4));
	return mat2(turn, vec2(-turn.y, turn.x)) * wind.xy * (1.2 + 2.8 * luck.x) * smoothstep(2.0 * EVERY, 1.2 * EVERY, since);
}
