// Colours in the game's shaders are as on the screen, so FF1810 has 0.09 of green. The renderer reckons with light, where the same colour has 0.01.
vec3 to_light(vec3 color) {
	return mix(pow((color + 0.055) / 1.055, vec3(2.4)), color / 12.92, lessThan(color, vec3(0.04045)));
}
// And back, for what a shader reads from the picture so far.
vec3 to_screen(vec3 light) {
	return mix(1.055 * pow(max(light, 0.0), vec3(1.0 / 2.4)) - 0.055, light * 12.92, lessThan(light, vec3(0.0031308)));
}
