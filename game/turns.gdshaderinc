mat3 rx(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); }
mat3 ry(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
mat3 rz(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }
mat3 turned(vec3 way, float a) {
	float s = sin(a), c = cos(a), o = 1.0 - c;
	return mat3(vec3(o * way.x * way.x + c, o * way.x * way.y + way.z * s, o * way.z * way.x - way.y * s),
		vec3(o * way.x * way.y - way.z * s, o * way.y * way.y + c, o * way.y * way.z + way.x * s),
		vec3(o * way.z * way.x + way.y * s, o * way.y * way.z - way.x * s, o * way.z * way.z + c));
}
