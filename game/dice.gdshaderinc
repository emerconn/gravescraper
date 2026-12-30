vec3 rnd(float n) { // three numbers from 0 to 1
	uvec3 k = uvec3(uint(int(n)), uint(int(n)) * 747796405u + 2891336453u, uint(int(n)) ^ 277803737u);
	k = k * 1664525u + 1013904223u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	k ^= k >> uvec3(16u);
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	return vec3(k & uvec3(65535u)) / 65535.0;
}
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(rnd(i), rnd(i + vec3(1, 0, 0)), f.x), mix(rnd(i + vec3(0, 1, 0)), rnd(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(rnd(i + vec3(0, 0, 1)), rnd(i + vec3(1, 0, 1)), f.x), mix(rnd(i + vec3(0, 1, 1)), rnd(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
