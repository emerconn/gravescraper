// The mirror balls of the nightclub (disco.gd): which tile of a ball throws the light of which lamp where. The same numbers stand in disco.gd.
global uniform mat4 mirrors; // each ball on the player's floor: where the ball hangs, and how far the ball has turned
const float RINGS = 24.0; // of tiles, from the bottom of a ball to the top
const float ROUND = 48.0; // tiles in the widest ring
const vec3 LAMPS[3] = vec3[](vec3(0.7593, 0.5893, 0.2763), vec3(-0.6189, 0.5893, 0.5194), vec3(-0.1403, 0.5893, -0.7957)); // which way each lamp is, from the ball
const vec3 HUES[3] = vec3[](vec3(1.0, 0.06, 0.6), vec3(0.05, 0.75, 1.0), vec3(1.0, 0.8, 0.12)); // light, and not colours as on the screen
// No name in here may be the name of a uniform in paint.gd, or the uniform wins: with `wide` every square was 1,024 metres wide.
// The light that lands `far` metres away from a ball: small squares with dark between the squares, sharper than any picture that a lamp could carry. way: from the ball to that spot.
vec3 thrown(vec3 way, float far, float turned) {
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		vec3 n = way + LAMPS[k] + vec3(0.00001); // only a tile that faces half way between the lamp and the spot throws the lamp's light there
		n /= max(length(n), 0.001);
		float height = asin(clamp(n.y, -1.0, 1.0)) / PI + 0.5, ring = min(floor(height * RINGS), RINGS - 1.0), tilt = ((ring + 0.5) / RINGS - 0.5) * PI;
		float many = max(floor(cos(tilt) * ROUND + 0.5), 3.0), along = fract((atan(n.z, n.x) + turned) / TAU) * many, tile = min(floor(along), many - 1.0);
		vec2 off = abs(vec2((along - tile - 0.5) * TAU / many * cos(tilt), (height * RINGS - ring - 0.5) * PI / RINGS)) * 2.0 * far; // metres from the middle of the square
		int id = (int(ring) * 73 + int(tile) * 151 + int(ring) * int(tile) * 13) % 97;
		float big = 0.045 + 0.012 * far;
		sum += HUES[k] * (1.0 - smoothstep(big - 0.008 - 0.002 * far, big, max(off.x, off.y))) * (id < 9 || ring < 1.0 || ring > RINGS - 2.0 ? 0.0 : 0.3 + 0.7 * fract(float(id) * 0.37)); // the first nine tiles have fallen off
	}
	return sum;
}
// What a player sees in one tile. faces: which way the tile faces, to_eye: from the tile to the eye.
vec3 flashes(vec3 faces, vec3 to_eye) {
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float near = dot(faces, normalize(to_eye + LAMPS[k] + vec3(0.00001)));
		sum += mix(HUES[k], vec3(1.0), 0.35) * smoothstep(0.978, 0.994, near) * 16.0 + HUES[k] * (smoothstep(0.86, 0.99, near) * 1.1 + max(dot(faces, LAMPS[k]), 0.0) * 0.16);
	}
	return sum;
}
