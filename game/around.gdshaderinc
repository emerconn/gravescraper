// The light that comes from all sides on the player's floor (bounce.gd), for IRRADIANCE of whatever stands or lies there: the light, and how much of the air's own light
// this light takes the place of, because no sky is there. What leaves this out is too bright in every room, and seems to float over the floor.
global uniform sampler2D bounced : filter_linear, repeat_disable; // this floor from above
global uniform vec4 bounce_at; // y: how high this floor lies, w: how much of that counts
vec4 from_all_sides(vec3 here, vec3 faces) {
	float counts = bounce_at.w * step(abs(here.y - bounce_at.y - 2.8), 3.1);
	vec4 around = texture(bounced, (here.xz + faces.xz * 0.6 + 32.0) / 128.0);
	float shut = counts * clamp(1.0 - around.a * (0.65 + 0.35 * faces.y), 0.15, 1.0);
	return vec4(around.rgb * counts / max(shut, 0.001), shut);
}
