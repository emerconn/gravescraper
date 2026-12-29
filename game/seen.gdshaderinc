// What whatever shines reflects: puddles, fresh blood, steel, wet flesh, ice (reflections.gd).
global uniform sampler2D seen : filter_linear, repeat_disable; // the world as the player saw the world a frame ago: the light, and how many metres away
global uniform mat4 seen_from; // from the world onto that picture
global uniform sampler2D beyond : filter_linear, repeat_disable; // all around, in six directions: three and three beside each other
global uniform vec4 air_light; // the air's own light, which the engine adds to everything that lets the engine
// Follows a line of sight from `here` until the line meets something in the picture. The light there, and how sure that is. uneven: 0 to 1, a number of the block's own, so that gaps
// between two steps break up into blocks. calm: 1 for floors, where even a small lamp far away glints, and the slope of every block shows. A wall or a ceiling like that glittered. blurs: 0 for glass, more for
// whatever is matt, which reflects a patch and not a point.
vec4 reflected(vec3 here, vec3 way, float uneven, float calm, float blurs) {
	float was = 0.0, t = 0.12 + 0.1 * uneven, grows = calm > 0.5 ? 1.15 : 1.42;
	for (int i = 0; i < (calm > 0.5 ? 44 : 16); i++) {
		vec4 at = seen_from * vec4(here + way * t, 1.0);
		vec2 on = at.xy / at.w * 0.5 + 0.5;
		if (at.w < 0.05 || any(greaterThan(abs(on - 0.5), vec2(0.5)))) { break; }
		float deep = at.w - texelFetch(seen, ivec2(on * vec2(textureSize(seen, 0))), 0).a;
		if (deep > 0.0 && deep < (t - was) * 1.3 + 0.2) { // not far behind something, or the line only passes behind
			for (int k = 0; k < 4; k++) {
				float half_way = (was + t) * 0.5;
				vec4 there = seen_from * vec4(here + way * half_way, 1.0);
				vec2 spot_ = there.xy / there.w * 0.5 + 0.5;
				if (there.w > texelFetch(seen, ivec2(spot_ * vec2(textureSize(seen, 0))), 0).a) {
					t = half_way;
					on = spot_;
				} else {
					was = half_way;
				}
			}
			vec2 rim = smoothstep(vec2(0.0), vec2(0.08), 0.5 - abs(on - 0.5)); // the picture ends, and the reflection fades before the end
			float sure = rim.x * rim.y * (1.0 - smoothstep(20.0 + 20.0 * calm, 30.0 + 25.0 * calm, t));
			vec2 patch_ = vec2(0.62, 1.0) * blurs * t / max(at.w, 0.5);
			vec3 light = textureLod(seen, on, 0.0).rgb;
			if (blurs > 0.02) {
				for (int k = 0; k < 6; k++) {
					float turn = 6.283 * (uneven + float(k) / 6.0);
					light += textureLod(seen, on + vec2(cos(turn), sin(turn)) * patch_ * (k % 2 == 0 ? 1.0 : 0.5), 0.0).rgb;
				}
				light /= 7.0;
			}
			return vec4(light * sure, sure);
		}
		was = t;
		t *= grows;
	}
	return vec4(0.0);
}
// The light from all around, for what lies outside the player's view.
vec3 from_beyond(vec3 way) {
	vec3 a = abs(way);
	vec3 on = a.x > max(a.y, a.z) ? vec3(sign(way.x) * way.z, -way.y, a.x) : a.z > a.y ? vec3(-sign(way.z) * way.x, -way.y, a.z) : vec3(sign(way.y) * way.x, -way.z, a.y);
	float side = a.x > max(a.y, a.z) ? step(way.x, 0.0) : a.z > a.y ? 2.0 + step(way.z, 0.0) : 4.0 + step(way.y, 0.0);
	vec2 in_side = clamp(on.xy / on.z * 0.5 + 0.5, 0.003, 0.997);
	return textureLod(beyond, (vec2(mod(side, 3.0), floor(side / 3.0)) + in_side) / vec2(3.0, 2.0), 0.0).rgb;
}
// All that a spot throws back of the world. rough and shiny as the engine means ROUGHNESS and the colour of the shine, air: the light from all sides there.
vec3 reflects_back(vec3 here, vec3 look, vec3 faces, vec3 smooth_, float rough, vec3 shiny, float metal, vec3 air, float uneven, float calm) {
	float facing = clamp(-dot(look, faces), 0.0001, 1.0);
	vec4 r = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04); // how much, by how rough and how flat the player looks, nearly as the engine reckons
	vec2 much = vec2(-1.04, 1.04) * (min(r.x * r.x, exp2(-9.28 * facing)) * r.x + r.y) + r.zw;
	vec3 light = air; // whatever is dull reflects only a grey of everything
	float dull = calm > 0.5 ? 0.7 : 0.4; // dull walls, doors and ceilings flickered when the view moved, and no picture showed what the reflections were good for there
	if (rough < dull) {
		float matt = smoothstep(0.2, 0.5, rough);
		vec3 way = reflect(look, normalize(mix(faces, smooth_, max(matt * 0.85, 0.8 - 0.8 * calm))));
		light = from_beyond(way);
		if (matt > 0.02) {
			vec3 aside = normalize(cross(way, vec3(0.31, 0.9, 0.3))), over = cross(way, aside);
			for (int k = 0; k < 4; k++) {
				float turn = 6.283 * (uneven + float(k) * 0.25);
				light += from_beyond(way + (aside * cos(turn) + over * sin(turn)) * matt * (k % 2 == 0 ? 0.5 : 0.25));
			}
			light *= 0.2;
		}
		vec4 saw = reflected(here + faces * 0.01, way, uneven, calm, matt * 0.12);
		light = mix(light * (1.0 - saw.a) + saw.rgb, air, smoothstep(dull - 0.1, dull, rough));
	}
	return light * (shiny * much.x + clamp(50.0 * shiny.g, metal, 1.0) * much.y);
}
