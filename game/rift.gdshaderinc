// THE CRACK (rift.gd). The floor never moves in the game's own places: the gap between the two halves is always as wide. Here everything further along x than the gap is drawn
// where the other half has swayed to, what is over the gap is drawn on the way between, and the half with the player's eyes stands still. In every shader of whatever stands, lies or flies on a floor.
global uniform vec4 rift; // x: where the gap begins, y: 1 / how wide the gap is, z: the share of the player's own eyes, w: 1 while a floor is split
global uniform vec4 rift_by; // how far the half further along x has swayed, and how high the floor lies: the storeys below sway less, down to the street
vec3 riven(vec3 at) { // at: where in the world
	return rift.w < 0.5 ? vec3(0.0) : rift_by.xyz * (clamp((at.x - rift.x) * rift.y, 0.0, 1.0) - rift.z) * clamp(1.0 + (at.y - rift_by.w) * 0.012, 0.0, 1.0);
}
