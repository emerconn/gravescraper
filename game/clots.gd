extends MultiMeshInstance3D
# Blood that lands (issue 39). Whatever sprays (gush.gd) also throws small blocks of blood, which fly in an arc, hit the floor, walls, crates, steel and railings and
# stay there: on a wall a block slides down and leaves a trace, through a grating and under a ceiling drops gather and fall one by one, and on the floor
# the blocks lie, get dry and sink into the pools (pools.gd). The graphics chip does all of the work for every block (WORK), and writes the blocks the player can see into
# the buffer that is drawn. The main thread only says where blood sprays, and which boxes the floor is made of. Without a chip (tests) blood is only counted.

const Arena := preload("res://game/arena.gd")
const Bits := preload("res://game/bits.gd")
const Settings := preload("res://game/settings.gd")
const MOST := 262144 # blocks. The newest take the places of the oldest
const SPRAYS := 32 # in one frame. More wait for the next frame
const BOXES := 4096 # that a floor is made of
const IN_CELL := 95 # boxes that the chip looks at in one cell of 2 m
const CELLS := 4 # walls and crates in one frame, whose looks are worked out for the chip
const WORN := 24 # heads and chests that get bloody
const NEAR := 14.0 # metres to an enemy who gets bloody
const ROWS := 512 # rows of blocks that a head or a chest has at most, each up to 32 blocks long
const LOOKS := 1.5 # seconds from one look at what the floor is made of to the next
const KINDS := {Arena.WORLD: 0.0, Arena.GRATE: 1.0, Arena.RAILS: 2.0, Arena.ROOF: 0.0}
const WORK := """#version 450
layout(local_size_x = 64) in;
struct Block {
	vec4 at; // where, and how big
	vec4 way; // the speed, or which way the surface under the block looks. Then what the block does: see below
	vec4 how; // when the block came out, since when the block is there, until when the block hangs there, dice
	vec4 along; // which way the trace goes, and how long the trace is
};
struct Box { vec4 middle, x, y, z; }; // and the kind of thing: 0 solid, 1 a grating, 2 a railing, from 8 on a part of a wall or a crate, and which cell. Each way ends with half of how long the box is that way
struct Spray { vec4 at, way, across, about; }; // the first block, how many, how flat, and [how wide, how big, dice]
layout(set = 0, binding = 0, std430) restrict buffer A { Block blocks[]; };
layout(set = 0, binding = 1, std430) restrict readonly buffer B {
	vec4 eye; // and how much time has gone by
	vec4 now; // the time, how many blocks there are, the next block, how many frames so far
	vec4 down; // and how near to the eyes nothing comes
	vec4 many; // how many blocks spray, how many sprays, how many boxes
	vec4 blast; // where, and how far the blast reaches. 0: no blast
	vec4 sides[4]; // of what the player sees
	Box worn[WORN]; // heads and chests of enemies. The kind is a number, new for every enemy. 0: nobody. Less than 0: the part is off or cut, and holds no blood
	Spray sprays[SPRAYS];
};
layout(set = 0, binding = 2, std430) restrict readonly buffer C { Box boxes[]; };
layout(set = 0, binding = 3, std430) restrict buffer D { uint cells[]; }; // for every cell how many boxes there are, and which
layout(set = 0, binding = 4, std430) restrict writeonly buffer E { vec4 seen[]; };
layout(set = 0, binding = 5, std430) restrict buffer F { uint draws[]; };
layout(set = 0, binding = 6, std430) restrict readonly buffer H { uint flesh[]; }; // for each head and chest how many blocks there are each way, and then a bit for each block that is there
layout(set = 1, binding = 0) uniform sampler2D pool; // the blood on the floor (pools.gd)
layout(set = 1, binding = 1) uniform sampler2D gone; // the blocks that are gone from walls and crates, and which cell has which place there (holes.gd)
layout(set = 1, binding = 2) uniform sampler2D slots;
layout(push_constant) uniform G { uvec4 job; };
const float BLOCKS = 32.0; // to a metre, as in paint.gd
const float GONE = 0.0, FLIES = 1.0, SLIDES = 2.0, LIES = 3.0, HANGS = 4.0, RIDES = 5.0; // on an enemy: then all places are the places on that enemy's head or chest

vec3 rnd(uint n) { // three numbers from 0 to 1
	uvec3 k = uvec3(n, n * 747796405u + 2891336453u, n ^ 277803737u) * 1664525u + 1013904223u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	k ^= k >> 16u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	return vec3(k & 65535u) / 65535.0;
}
uint cell_of(vec3 p) {
	ivec2 c = clamp(ivec2(floor((p.xz + 32.0) * 0.5)), ivec2(0), ivec2(63));
	return uint(c.y * 64 + c.x) * uint(IN_CELL + 1);
}
vec3 inside_of(Box b, vec3 v) { return vec3(dot(v, b.x.xyz), dot(v, b.y.xyz), dot(v, b.z.xyz)); }
bool is_gone(Box b, vec3 p) { // a hole in the wall (block_at in paint.gd)
	if (b.middle.w < 7.5) { return false; }
	int id = int(b.middle.w) - 8;
	ivec2 cell = ivec2(id & 63, id >> 6);
	int s = int(texelFetch(slots, cell, 0).r * 255.0 + 0.5) - 2;
	if (s < 0) { return s == -2; } // the whole wall is gone
	vec2 corner = (vec2(cell) + 64.0 * round((b.middle.xz * 0.5 - 0.5 - vec2(cell)) / 64.0)) * 2.0;
	ivec3 k = ivec3(clamp((p - vec3(corner.x, 0.0, corner.y)) * 4.0, vec3(0.0), vec3(7.99, 15.99, 7.99)));
	return texelFetch(gone, ivec2((s & 15) * 64 + k.x + 8 * k.z, (s >> 4) * 16 + k.y), 0).r > 0.5;
}
bool is_in(Box b, vec3 p) { return all(lessThan(abs(inside_of(b, p - b.middle.xyz)), vec3(b.x.w, b.y.w, b.z.w) + 0.005)); }
bool is_solid(vec3 p) {
	uint c = cell_of(p);
	for (uint k = 1u; k <= cells[c]; k++) {
		Box b = boxes[cells[c + k]];
		if (is_in(b, p) && !is_gone(b, p)) { return true; }
	}
	return false;
}
// Whether something still holds a drop that hangs there: a ceiling, a railing, or the wall over the edge that the drop has come down to.
bool is_held(vec3 p, vec3 n) { return is_solid(p - n * 0.03) || is_solid(p - n * 0.03 - down.xyz * 0.12); }
// Where on the way the block goes into the box, 2 for nowhere.
float enters(Box b, vec3 p, vec3 go, out vec3 normal) {
	vec3 o = inside_of(b, p - b.middle.xyz), d = inside_of(b, go) + 1e-6, half_ = vec3(b.x.w, b.y.w, b.z.w), s = sign(d);
	vec3 into = (-half_ * s - o) / d, out_ = (half_ * s - o) / d;
	float t = max(into.x, max(into.y, into.z));
	normal = -(t == into.x ? b.x.xyz * s.x : t == into.y ? b.y.xyz * s.y : b.z.xyz * s.z);
	return t < 0.0 || t >= 1.0 || t > min(out_.x, min(out_.y, out_.z)) ? 2.0 : t;
}
// Whether a head or a chest has a block at that place (from the middle, along the sides of the box). A boss has more belly than chest, so the corners of the box are air.
ivec3 blocks_of(int k) { uint d = flesh[k * (ROWS + 1)]; return ivec3(d & 255u, (d >> 8) & 255u, (d >> 16) & 255u); }
bool is_flesh(int k, ivec3 c, ivec3 n) {
	return all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, n)) && ((flesh[k * (ROWS + 1) + 1 + c.z * n.y + c.y] >> c.x) & 1u) == 1u;
}
// Where a drop that has come into the box lands: on the first block on the way. on: where the drop comes in, and then where the drop lies.
bool lands(int k, vec3 go, inout vec3 on, inout vec3 normal) {
	ivec3 n = blocks_of(k);
	if (n.x == 0) { return false; }
	vec3 half_ = vec3(worn[k].x.w, worn[k].y.w, worn[k].z.w), one = half_ * 2.0 / vec3(n), way = normalize(go) * min(one.x, min(one.y, one.z)) * 0.5, p = on + way * 0.02;
	ivec3 was = ivec3(-9);
	for (int i = 0; i < 90; i++, p += way) {
		ivec3 c = ivec3(floor((p + half_) / one));
		if (c == was) { continue; }
		if (is_flesh(k, c, n)) {
			vec3 crossed = was.x == -9 ? abs(normal) : abs(vec3(c - was)) * abs(way);
			vec3 side = crossed.x >= crossed.y && crossed.x >= crossed.z ? vec3(1.0, 0.0, 0.0) : crossed.y >= crossed.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
			normal = -side * sign(way);
			on = mix(p, (vec3(c) + 0.5) * one - half_ + normal * one * 0.5, side) - normal * 0.004;
			return true;
		}
		if (i > 2 && (any(lessThan(c, ivec3(-1))) || any(greaterThan(c, n)))) { return false; }
		was = c;
	}
	return false;
}
// What the block meets first.
float meets(vec3 p, vec3 go, out vec3 normal, out int which) {
	float best = 2.0;
	vec3 n;
	uint c = cell_of(p);
	for (uint k = 1u; k <= cells[c]; k++) {
		Box b = boxes[cells[c + k]];
		float t = enters(b, p, go, n);
		if (b.middle.w > 7.5) {
			if (t < 2.0) {
				if (is_gone(b, p + go * t - n * 0.01)) { continue; } // into the hole
			} else if (is_in(b, p + go) && is_gone(b, p) && !is_gone(b, p + go)) { // and against a block in there
				vec3 a = floor(p * 4.0), d = abs(floor((p + go) * 4.0) - a) * abs(go);
				n = d.x >= d.y && d.x >= d.z ? vec3(-sign(go.x), 0.0, 0.0) : d.y >= d.z ? vec3(0.0, -sign(go.y), 0.0) : vec3(0.0, 0.0, -sign(go.z));
				t = clamp(dot(abs(n), ((a + step(vec3(0.0), go)) * 0.25 - p) / (go + vec3(1e-6))), 0.0, 0.999);
			}
		}
		if (t >= best) { continue; }
		if (b.middle.w == 1.0 && abs(n.y) > 0.99) { // a grating is bars, too: every quarter metre, across in every other cell (`grating` in rig.gd)
			vec2 q = (p + go * t).xz;
			ivec2 in_cell = ivec2(floor(q * 0.5));
			if (abs(fract(((in_cell.x + in_cell.y) % 2 == 0 ? q.y : q.x) * 4.0) - 0.5) > 0.26) { continue; }
		}
		if (b.middle.w == 2.0) { // a railing is three bars, and air in between
			float high = dot(p + go * t - b.middle.xyz, b.y.xyz) + b.y.w;
			if (high > 0.17 && abs(high - 0.5) > 0.04 && high < b.y.w * 2.0 - 0.05) { continue; }
		}
		best = t;
		which = int(cells[c + k]);
		normal = n;
	}
	return best;
}

void sorts() { // which boxes reach into this cell
	uint c = gl_GlobalInvocationID.x, n = 0u;
	vec2 middle = vec2(c % 64u, c / 64u) * 2.0 - 31.0;
	for (int k = 0; k < int(many.z) && n < uint(IN_CELL); k++) {
		Box b = boxes[k];
		vec3 reach = abs(b.x.xyz) * b.x.w + abs(b.y.xyz) * b.y.w + abs(b.z.xyz) * b.z.w;
		if (all(lessThan(abs(b.middle.xz - middle), reach.xz + 1.35))) {
			n++;
			cells[c * uint(IN_CELL + 1) + n] = uint(k);
		}
	}
	cells[c * uint(IN_CELL + 1)] = n;
}

void starts() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= uint(many.x)) { return; }
	int s = 0;
	while (s < int(many.y) - 1 && i >= uint(sprays[s].way.w)) { i -= uint(sprays[s].way.w); s++; }
	Spray from = sprays[s];
	uint seed = uint(from.about.z) + i * 3u;
	vec3 a = rnd(seed), b = rnd(seed + 1u), c = rnd(seed + 2u);
	float fast = length(from.way.xyz), off = tan(min(from.about.x * sqrt(a.x), 1.35)), turn = a.y * 6.2831853;
	vec3 way = from.way.xyz / max(fast, 0.001), across = normalize(from.across.xyz - way * dot(from.across.xyz, way) + vec3(0.0001, 0.0, 0.0002));
	vec3 dir = normalize(way + (across * cos(turn) + cross(way, across) * sin(turn) * from.across.w) * off);
	Block o;
	o.at = vec4(from.at.xyz + dir * 0.1 * c.x, from.about.y * (0.6 + 1.3 * b.x * b.x * b.x * b.x));
	o.way = vec4(dir * fast * mix(0.3, 1.1, a.z), FLIES);
	o.how = vec4(now.x + b.y * 0.08, 0.0, 0.0, floor(c.y * 65535.0));
	o.along = vec4(0.0);
	blocks[(uint(from.at.w) + i) % uint(MOST)] = o;
}

void moves(uint i, inout Block o) {
	vec3 dice = rnd(uint(o.how.w)), p = o.at.xyz;
	float dt = eye.w, size = o.at.w, does = o.way.w;
	if (does == RIDES) {
		int k = int(o.how.z) % 32;
		Box b = worn[k];
		if (abs(b.middle.w) != floor(o.how.z / 32.0)) {
			o.way.w = GONE;
		} else if (b.middle.w < 0.0 || (i + uint(now.w)) % 8u == 0u && !is_flesh(k, ivec3(floor((o.at.xyz - o.way.xyz * 0.02) / vec3(b.x.w, b.y.w, b.z.w) * 0.5 * vec3(blocks_of(k)) + 0.5 * vec3(blocks_of(k)))), blocks_of(k))) { // what the blood lay on is cut off or shot away, and the blood falls
			mat3 turn = mat3(b.x.xyz, b.y.xyz, b.z.xyz);
			o.at.xyz = b.middle.xyz + turn * o.at.xyz;
			o.way = vec4(turn * o.way.xyz * (0.4 + 1.6 * dice.x) + (dice - 0.5) * 1.6, FLIES);
			o.along = vec4(0.0);
			o.how.y = now.x;
		}
		return;
	}
	float burst = 1.0 - distance(p, blast.xyz) / max(blast.w, 0.001);
	if (does != FLIES && burst > 0.0 && dice.y < burst * 1.6) { // off the wall again
		o.at.xyz += o.way.xyz * 0.02;
		o.way = vec4((normalize(p - blast.xyz) + o.way.xyz * 0.8) * (3.0 + 9.0 * burst) * (0.3 + dice.z), FLIES);
		o.along.w = 0.0;
		return;
	}
	if (does == FLIES) {
		vec3 v = (o.way.xyz + down.xyz * 9.8 * dt) * (1.0 - 0.25 * dt), n;
		int which;
		float t = meets(p, v * dt, n, which);
		o.way.xyz = v;
		o.at.xyz = p + v * dt * min(t, 1.0);
		if (t < 1.0) {
			float up = -dot(n, down.xyz), hard = -dot(v, n);
			vec3 slips = v + n * hard;
			o.way = vec4(n, LIES);
			o.how.y = now.x;
			o.how.z = 1e9;
			o.along = vec4(length(slips) > 0.1 ? -normalize(slips) : normalize(cross(n, vec3(0.3, 0.2, 0.9))), min(length(slips) * 0.03 * dice.x, 0.3)); // what comes in at a slant is a streak
			float kind = boxes[which].middle.w > 7.5 ? 0.0 : boxes[which].middle.w;
			if (kind > 1.5 || up < -0.5) {
				o.way.w = dice.y < 0.7 ? HANGS : LIES;
				o.how.z = o.way.w == HANGS ? now.x + 0.4 - log(dice.z + 0.02) * 4.0 : 1e9;
			} else if (kind > 0.5 && up > 0.5) { // seeps through the grating, sooner or later
				o.how.z = now.x + 0.2 - log(dice.z + 0.004) * 6.0;
			} else if (abs(up) <= 0.5) {
				o.way.w = SLIDES;
				o.along = vec4(normalize(-down.xyz + n * dot(n, down.xyz)), 0.0);
			}
			return;
		}
		if (o.at.y < -14.0) { o.way.w = GONE; }
		for (int k = 0; k < WORN; k++) {
			if (worn[k].middle.w > 0.5 && enters(worn[k], p, v * dt, n) < 1.0) {
				vec3 on = inside_of(worn[k], p + v * dt * enters(worn[k], p, v * dt, n) - worn[k].middle.xyz), out_ = inside_of(worn[k], n);
				if (!lands(k, inside_of(worn[k], v), on, out_)) { continue; } // past the belly, through the air in the corner of the box
				o.at.xyz = on;
				o.along = vec4(normalize(cross(out_, vec3(0.3, 0.2, 0.9))), 0.0);
				o.way = vec4(out_, RIDES);
				o.how.y = now.x;
				o.how.z = float(k) + 32.0 * worn[k].middle.w;
				return;
			}
		}
	} else if (does == SLIDES) { // quickly at first, then slower and slower
		float goal = size * (0.3 + 45.0 * dice.x * dice.x * dice.x * dice.x), slow = 0.8 + 6.0 * dice.y, age = now.x - o.how.y;
		float far = goal * (1.0 - exp(-age / slow));
		p -= o.along.xyz * max(far - o.along.w, 0.0);
		o.at.xyz = p;
		o.along.w = max(far, o.along.w);
		if (is_solid(p - o.along.xyz * size * 0.5 + o.way.xyz * 0.03) || age > slow * 5.0) { // down on the floor, or dry
			o.way.w = LIES;
		} else if (!is_solid(p - o.way.xyz * 0.03)) { // the edge
			o.way.w = HANGS;
			o.how.z = is_held(p, o.way.xyz) ? now.x + 0.3 + 3.0 * dice.z : now.x; // or the wall has gone, and the blood falls at once
		}
	} else if (does == HANGS) {
		if (now.x > o.how.z || (i + uint(now.w)) % 8u == 0u && !is_held(p, o.way.xyz)) {
			o.at.xyz += down.xyz * 0.02;
			o.way = vec4(o.way.xyz * 0.15, FLIES);
			o.along.w = 0.0;
		}
	} else if (now.x > o.how.z) { // through the grating
		o.at.xyz += down.xyz * 0.06;
		o.way = vec4(down.xyz, HANGS);
		o.along.w = 0.0;
		o.how.z = now.x + 0.6 + dice.x;
	} else if ((i + uint(now.w)) % 16u == 0u) {
		float up_to = fract(now.w * 0.618034); // somewhere on the trace
		if (!is_solid(p - o.way.xyz * 0.03)) { // what the block lay on has gone
			o.way = vec4(0.0, 0.0, 0.0, FLIES);
			o.along.w = 0.0;
		} else if (o.along.w > 0.08 && !is_solid(p + o.along.xyz * o.along.w * up_to - o.way.xyz * 0.03)) { // a long trace over a hole ends below the hole
			o.along.w *= up_to;
		} else if (o.way.y > 0.9 && abs(p.y) < 0.06) { // a deep fresh pool takes the block
			vec4 blood = texelFetch(pool, ivec2((p.xz + 32.0) * 8.0), 0);
			if (blood.r > 0.8 && blood.g > 0.3) { o.at.w *= 0.9; }
			if (o.at.w < 0.012) { o.way.w = GONE; }
		}
	}
}

void shows(uint i, Block o) {
	bool rides = o.way.w == RIDES;
	if (rides && worn[int(o.how.z) % 32].middle.w < 0.5) { return; }
	if (rides) {
		Box b = worn[int(o.how.z) % 32];
		mat3 turn = mat3(b.x.xyz, b.y.xyz, b.z.xyz);
		o = Block(vec4(b.middle.xyz + turn * o.at.xyz, o.at.w), vec4(turn * o.way.xyz, LIES), o.how, vec4(turn * o.along.xyz, 0.0));
	}
	vec3 dice = rnd(uint(o.how.w) + 7u), to = o.at.xyz - eye.xyz;
	float size = o.at.w, far = length(to), age = o.way.w == FLIES ? 0.0 : now.x - o.how.y, reach = size * 2.0 + o.along.w;
	for (int k = 0; k < 4; k++) {
		if (dot(sides[k].xyz, o.at.xyz) - sides[k].w > reach) { return; }
	}
	float share = (o.way.w == LIES && !rides ? pow(min(5.5 / far, 1.0), 2.2) : pow(min(9.0 / far, 1.0), 1.3)) - fract(float(i) * 0.61803399); // far away only some of the blocks are drawn, but bigger
	if (share <= 0.0 || far > 60.0 || far < max(down.w, 0.25)) { return; }
	size *= min(share * 12.0, 1.0) * clamp(pow(far / 9.0, 0.6), 1.0, 2.2);
	if (now.y >= float(MOST)) { // the oldest go
		size *= min(float((i + uint(MOST) - uint(now.z)) % uint(MOST)) / (float(MOST) * 0.05), 1.0);
	}
	vec3 x, y, z, big, middle = o.at.xyz;
	if (o.way.w == FLIES || o.way.w == HANGS) {
		float quick = length(o.way.xyz), longer = 1.0 + min(quick * 0.2, 2.2);
		y = o.way.w == FLIES && quick > 0.3 ? o.way.xyz / quick : -down.xyz;
		x = normalize(cross(y, dice - 0.5 + vec3(0.001)));
		z = cross(x, y);
		big = size * vec3(1.0 / sqrt(longer), longer, 1.0 / sqrt(longer));
		if (o.way.w == HANGS) {
			float grown = clamp(1.0 - (o.how.z - now.x) * 0.8, 0.25, 1.0);
			big = size * vec3(0.7, 0.5 + 1.1 * grown, 0.7);
			middle += down.xyz * big.y * 0.5;
		}
	} else {
		z = o.way.xyz;
		y = o.along.xyz;
		float dry = min(age / 120.0, 1.0), flat_ = dice.y < 0.3 ? 2.0 : 1.0; // some of the blocks burst into a flat patch
		big = vec3(size * (0.7 + 0.6 * dice.x) * flat_, size * flat_ + o.along.w, size * (0.3 + 0.5 * dice.y) * (1.0 - 0.5 * dry) / flat_);
		vec3 a = abs(z), b = abs(y);
		if (!rides && max(a.x, max(a.y, a.z)) > 0.99) { // blood takes over whole blocks of the floor or the wall under the blood (paint.gd), or the blood would lie there like confetti
			z = round(z);
			y = sign(y) * (b.x >= b.y && b.x >= b.z ? vec3(1.0, 0.0, 0.0) : b.y >= b.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
			x = cross(y, z);
			middle -= x * big.x * 0.5 + y * size * flat_ * 0.5;
			big = vec3(max(round(big.xy * BLOCKS), vec2(1.0)) / BLOCKS, dice.y > 0.8 && size > 0.03 ? big.z : 0.002 + 0.004 * dice.z);
			middle = mix(round(middle * BLOCKS) / BLOCKS, middle, abs(z)) + x * big.x * 0.5 + y * big.y * 0.5 + z * big.z * 0.5;
			size = -size;
		} else {
			x = cross(y, z);
			middle += y * o.along.w * 0.5 + z * big.z * 0.5;
		}
	}
	uint k = atomicAdd(draws[1], 1u) * 4u;
	seen[k] = vec4(x.x * big.x, y.x * big.y, z.x * big.z, middle.x);
	seen[k + 1u] = vec4(x.y * big.x, y.y * big.y, z.y * big.z, middle.y);
	seen[k + 2u] = vec4(x.z * big.x, y.z * big.y, z.z * big.z, middle.z);
	seen[k + 3u] = vec4(dice.z, clamp(age / 120.0, 0.0, 1.0), o.way.w == SLIDES || o.way.w == LIES ? o.along.w : 0.0, size);
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	if (job.x == 0u) { sorts(); return; }
	if (job.x == 1u) { starts(); return; }
	if (i >= uint(now.y)) { return; }
	Block o = blocks[i];
	if (o.way.w == GONE || now.x < o.how.x) { return; }
	if (eye.w > 0.0) {
		moves(i, o);
		blocks[i] = o;
	}
	if (o.way.w != GONE) { shows(i, o); }
}
"""
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/rift.gdshaderinc"
#include "res://game/around.gdshaderinc"
render_mode skip_vertex_transform, cull_disabled, ambient_light_disabled;
global uniform vec4 air_light; // the air's own light, which the engine would add. But the engine would also look for what each dot reflects, and that was a quarter of what landed blood cost
const float GREY = 0.006; // what even dry blood reflects: without that grey the film takes dried blood for fresh blood
varying flat vec4 mine; // dice, how dry, how long the trace is, how big. Less than 0: the blood has taken over blocks of the floor or the wall
varying flat float wide;
varying vec2 at; // in metres, from the lower end of the trace
varying vec3 paint;
varying float wet;
void vertex() { // three sides are enough: always the three sides that the player sees
	mat4 m = MODEL_MATRIX;
	vec3 to = CAMERA_POSITION_WORLD - m[3].xyz;
	vec3 turned = vec3(dot(to, m[0].xyz) < 0.0 ? -1.0 : 1.0, dot(to, m[1].xyz) < 0.0 ? -1.0 : 1.0, dot(to, m[2].xyz) < 0.0 ? -1.0 : 1.0);
	vec3 v = VERTEX * turned, n = NORMAL * turned;
	mine = INSTANCE_CUSTOM;
	wide = length(m[0].xyz);
	at = vec2(v.x * wide, (v.y + 0.5) * length(m[1].xyz));
	float thin = mine.z > 0.0 ? smoothstep(0.0, 1.0, v.y + 0.5) : 0.0;
	v.z = mix(v.z, -0.5, thin * step(0.0, v.z) * 0.7);
	paint = mix(vec3(0.15, 0.0, 0.004), vec3(0.56, 0.006, 0.01), mine.x * mine.x) * (1.0 + 0.35 * step(0.5, NORMAL.z));
	paint = mix(paint, vec3(0.13, 0.018, 0.012), mine.y * 0.75);
	wet = 1.0;
	if (mine.w < 0.0) { // the same red, slope and light as a pool of blood on the floor (paint.gd)
		paint = mix(mix(vec3(0.58, 0.0, 0.004), vec3(0.42, 0.0, 0.004), mine.x), vec3(0.15, 0.02, 0.012), mine.y);
		wet = 0.7; // no glint, but the light of a lamp nearby is held back, or the film turns the blood orange
	}
	vec3 round_ = normalize(m[0].xyz) * (n.x + v.x) + normalize(m[1].xyz) * (n.y + v.y * 0.6) + normalize(m[2].xyz) * (n.z + v.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(mine.w < 0.0 ? m[2].xyz : round_, 0.0)).xyz);
	VERTEX = (VIEW_MATRIX * (m * vec4(v, 1.0) + vec4(riven(m[3].xyz), 0.0))).xyz;
}
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	bool taken = mine.w < 0.0;
	vec2 c = taken ? floor(at * 32.0 + vec2(wide * 16.0, 0.0) + 0.01) : floor(at / 0.018 + vec2(0.5, 0.0));
	float grain = rnd(c + mine.x * 57.0);
	vec3 red = paint * (0.8 + 0.4 * grain);
	if (mine.z > 0.0 && at.y > abs(mine.w)) { // the trace: thinner than the block, and torn further up
		float up = at.y / (mine.z + abs(mine.w));
		red *= 0.7;
		if (!taken && abs(at.x) > wide * (0.2 + 0.3 * rnd(vec2(c.y, mine.x * 91.0))) || grain < up * up * 0.6) { discard; }
	}
	ALBEDO = to_light(red);
	EMISSION = to_light(red * (taken ? mix(0.3, 0.06, mine.y) : 0.3)); // blood is never lost in the dark, and in a golden haze blood without a little light of the blood's own is brown
	vec4 around = from_all_sides((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX) * NORMAL);
	EMISSION += (ALBEDO + GREY) * mix(air_light.rgb, around.rgb, around.a);
	ROUGHNESS = 1.0;
}
""" + Bits.WET

var arena: Node3D
var chip: RenderingDevice
var parts := {} # what the chip works with
var clock := 0.0
var frames := 0
var next := 0 # block
var used := 0 # blocks so far, MOST at most
var waiting := [] # sprays: [where, way, across, how flat, how wide, how big, how many]
var boxes := PackedFloat32Array() # what the floor is made of
var shapes := [] # and which shapes and walls of the floor the boxes came from
var packed := {} # what the chip is told about each shape, wall and crate
var skinned := false # every wall and crate is in there, as the player sees the wall and the crate
var due := 0.0
var stood := {} # where each solid box was at the last look, and how big, if the box may move
var blast := Vector4.ZERO # an explosion that throws the blood about: where, and how far the explosion reaches
var worn := [] # [enemy, number]
var known := [] # for the head and the chest of each enemy in `worn`: what the chip has been told about the blocks
var numbers := 0
var asks := 0.0
var sent := false # whether the chip knows the boxes

func _init() -> void:
	var look := Arena.shaded(LOOK)
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -300, Vector3.ONE * 900)
	process_mode = PROCESS_MODE_ALWAYS # the player can look around while the game stands still
	process_priority = 100 # after whatever moves the player's eyes
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	hide()

func _ready() -> void:
	chip = RenderingServer.get_rendering_device()
	if chip:
		RenderingServer.multimesh_allocate_data(multimesh.get_rid(), MOST, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
	multimesh.mesh = corner()
	if chip:
		RenderingServer.call_on_render_thread(sets_up)

func _exit_tree() -> void:
	if parts:
		RenderingServer.call_on_render_thread(func() -> void:
			for id: String in ["line", "shader", "blocks", "frame", "boxes", "cells", "flesh", "smooth", "dry"]: # the engine frees what hangs on the shader
				chip.free_rid(parts[id])
			parts = {})

# Three sides of a block of one metre.
static func corner() -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	for k in 3:
		for i: int in [0, 1, 2, 2, 1, 3]:
			order.append(points.size() + i)
		for i in 4:
			var p := Vector3.ONE * 0.5
			p[(k + 1) % 3] = i % 2 - 0.5
			p[(k + 2) % 3] = i / 2 - 0.5
			points.append(p)
			normals.append([Vector3.RIGHT, Vector3.UP, Vector3.BACK][k])
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

func sets_up() -> void:
	var source := RDShaderSource.new()
	source.source_compute = WORK.replace("SPRAYS", str(SPRAYS)).replace("MOST", str(MOST)).replace("WORN", str(WORN)).replace("IN_CELL", str(IN_CELL)).replace("ROWS", str(ROWS))
	var made := chip.shader_compile_spirv_from_source(source)
	if made.compile_error_compute:
		push_error("SHADER ERROR: " + made.compile_error_compute)
		return
	parts.shader = chip.shader_create_from_spirv(made)
	parts.line = chip.compute_pipeline_create(parts.shader)
	parts.blocks = chip.storage_buffer_create(MOST * 64)
	parts.frame = chip.storage_buffer_create((9 + WORN * 4 + SPRAYS * 4) * 16)
	parts.boxes = chip.storage_buffer_create(BOXES * 64)
	parts.cells = chip.storage_buffer_create(64 * 64 * (IN_CELL + 1) * 4)
	parts.flesh = chip.storage_buffer_create(WORN * (ROWS + 1) * 4)
	parts.command = RenderingServer.multimesh_get_command_buffer_rd_rid(multimesh.get_rid())
	var all: Array[RDUniform] = []
	for id: RID in [parts.blocks, parts.frame, parts.boxes, parts.cells, RenderingServer.multimesh_get_buffer_rd_rid(multimesh.get_rid()), parts.command, parts.flesh]:
		var one := RDUniform.new()
		one.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		one.binding = all.size()
		one.add_id(id)
		all.append(one)
	parts.smooth = chip.sampler_create(RDSamplerState.new())
	var small := RDTextureFormat.new()
	small.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	small.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	parts.dry = chip.texture_create(small, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])
	parts.with = chip.uniform_set_create(all, parts.shader, 0)

# The player is on another floor.
func moves_in() -> void:
	next = 0
	used = 0
	waiting.clear()
	shapes.clear()
	packed.clear()
	stood.clear()
	skinned = false
	worn.clear()
	known.clear()
	due = 0.0
	asks = 0.0

# Blood sprays. way: which way and how fast. wide: how far the blood spreads, in radians, and flat: how little of that goes up and down from `across`.
func pour(at: Vector3, way: Vector3, many: int, wide: float, size := 0.045, across := Vector3.ZERO, flat := 1.0) -> void:
	waiting.append([at, way, across if across else way.cross(Vector3.UP) + Vector3.RIGHT * 0.01, flat, wide, size, Settings.some(many)])

# Something solid has gone or moved, so the blood that lies there falls at once, and not only at the next look. A look costs 1 to 2 ms, so ten a second at most.
func soon() -> void:
	due = minf(due, 0.1)

# What the floor is made of. The chip hears of the floor only when something has changed: a crate broke, a door opened. A wall or a crate is what the player sees of the wall and the crate
# (clings.gd), and not the solid box: the solid box of a pew is mostly air. Holes need no message: the chip has the picture of the holes.
func looks() -> void:
	var walls: Array = arena.map.keys().filter(func(cell: Vector2i) -> bool: return arena.map[cell] in ["#", "c"] and cell in packed) if skinned else []
	var ground: Node = arena.level.get_node_or_null("solid%d" % Arena.WORLD)
	var all: Array = arena.level.find_children("*", "CollisionShape3D", true, false).filter(func(s: CollisionShape3D) -> bool:
		var on: Node = s.get_parent()
		return not s.disabled and on is StaticBody3D and on.collision_layer in KINDS and not (skinned and (on.get_parent() == arena.holes.holder or on == ground and arena.holes.is_wall(s))))
	var stands: Array = arena.get_tree().get_nodes_in_group("shops").map(func(s: Node3D) -> Vector3: return s.global_position) # the stands come up out of the floor
	if all + walls + stands == shapes:
		return
	shapes = all + walls + stands
	sent = false
	boxes.clear()
	var back: Transform3D = arena.level.global_transform.affine_inverse()
	for s: CollisionShape3D in all:
		if s.get_parent() == ground:
			if s not in packed:
				packed[s] = told(s)
		elif s.shape is not BoxShape3D:
			packed[s] = told(s)
		else:
			var now := [back * s.get_global_transform(), s.shape.size, s.get_parent().collision_layer]
			if stood.get(s) != now:
				stood[s] = now
				packed[s] = told(s)
		boxes.append_array(packed[s])
	for cell: Vector2i in walls:
		boxes.append_array(packed[cell])
	boxes.resize(mini(boxes.size(), BOXES * 16))

func told(s: CollisionShape3D) -> PackedFloat32Array:
	var place: Transform3D = arena.level.global_transform.affine_inverse() * s.global_transform
	if s.shape is BoxShape3D:
		return as_numbers(place, s.shape.size / 2, KINDS[s.get_parent().collision_layer])
	if s.get_parent().has_meta("steps"): # the stairs: a smooth ramp, and the player sees steps
		var all := PackedFloat32Array()
		for step: Array in arena.clings.steps(s.get_parent()):
			all.append_array(as_numbers(step[2], step[1], 0.0))
		return all
	if s.shape is ConvexPolygonShape3D:
		var plank := slant(s.shape.points)
		return as_numbers(place * plank[0], plank[1], KINDS[s.get_parent().collision_layer])
	return PackedFloat32Array()

static func as_numbers(place: Transform3D, half: Vector3, kind: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([place.origin.x, place.origin.y, place.origin.z, kind])
	for k in 3:
		var way := place.basis[k].normalized()
		out.append_array([way.x, way.y, way.z, half[k]])
	return out

# A few walls and crates in each frame, once the floor is dressed. Until then blood lands on the solid boxes.
func learns() -> void:
	if skinned or not arena.level.has_meta("dressed"):
		return
	var left := CELLS
	for cell: Vector2i in arena.map:
		if arena.map[cell] in ["#", "c"] and cell not in packed:
			packed[cell] = PackedFloat32Array()
			for b: Array in arena.clings.skin(cell):
				packed[cell].append_array(as_numbers(b[2], b[1], 8 + posmod(cell.x, 64) + 64 * posmod(cell.y, 64)))
			left -= 1
			if left == 0:
				return
	skinned = true
	due = 0.0

# The box that a ramp or a ramp's railing nearly is: [where, half the size].
static func slant(points: PackedVector3Array) -> Array:
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	var rise := Vector3.ZERO # how much the ramp goes up each way
	var run := Vector3.ONE * 0.0001
	for p in points:
		var off := p - middle
		rise += Vector3(off.x, 0, off.z) * off.y
		run += off * off
	var up := Vector3(-rise.x / run.x, 1, -rise.z / run.z).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.z) > absf(up.x) else Vector3.BACK).normalized()
	var turned := Basis(side, up, side.cross(up))
	var half := Vector3.ZERO
	for p in points:
		half = half.max((turned.inverse() * (p - middle)).abs())
	half.y /= 1.0 + absf(up.x + up.z) * 0.3 # the ends stand upright
	return [Transform3D(turned, middle), half]

# Whose head and chest get bloody: the enemies nearby, living before dead. The blood stays on until the enemy is gone.
func dresses() -> void:
	worn.resize(WORN / 2)
	var on := {}
	for k in worn.size():
		var who: Variant = worn[k][0] if worn[k] else null
		if is_instance_valid(who) and who.position.distance_to(arena.player.position) < NEAR * 1.5:
			on[who] = k
		else:
			worn[k] = null
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e in on or e.pieces.size() < 2 or e.position.distance_to(arena.player.position) > NEAR:
			continue
		var k := worn.find(null)
		if k < 0:
			k = worn.find_custom(func(w: Array) -> bool: return not w[0].is_in_group("enemies"))
		if k < 0:
			return
		numbers = numbers % 100000 + 1
		worn[k] = [e, numbers]

# Blood lies on the blocks of a head or a chest. A cut goes right through blocks, so a cut part drops all blood, or the blood would hang in the air in the shape of the body that was
# there (the user, about a brute that the scythe had cut up, and about the boss of floor 5: blood lay on the corners of the box around the chest, where the boss has no chest).
static func holds(part: Dictionary) -> bool:
	return not part.has("gone") and not part.get("cuts")

# One head or chest whose blocks the chip doesn't know, or not any more: which of the 24, and the blocks. One in each frame.
func tells_blocks() -> Array:
	known.resize(WORN)
	for k in worn.size() * 2:
		var w: Variant = worn[k / 2]
		var part: Variant = w[0].pieces[k % 2] if w and is_instance_valid(w[0]) and w[0].pieces.size() > k % 2 else null
		if part and known[k] != [w[1], part.get("left", 1.0)]:
			known[k] = [w[1], part.get("left", 1.0)]
			return [k, rows(part)]
	return []

# How many blocks there are each way, and then for each row the blocks that are there, a bit for each.
static func rows(part: Dictionary) -> PackedInt32Array:
	var d: Vector3i = part.dims
	var blocks: PackedByteArray = part.get("cells", part.solid)
	if d.x > 32 or d.y * d.z > ROWS:
		return PackedInt32Array([0])
	var out := PackedInt32Array([d.x | d.y << 8 | d.z << 16])
	for row in d.y * d.z:
		var bits := 0
		for x in d.x:
			bits |= int(blocks[row * d.x + x] > 0) << x
		out.append(bits)
	return out

func bodies(here: Vector3) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	for w: Variant in worn:
		for i in 2:
			var part: Variant = w[0].pieces[i] if w and is_instance_valid(w[0]) and w[0].pieces.size() > i else null
			if not part or not is_instance_valid(part.mesh) or not part.mesh.is_inside_tree() or not part.has("gone") and not part.mesh.is_visible_in_tree():
				all.resize(all.size() + 16)
				continue
			var t: Transform3D = part.mesh.global_transform
			all.append_array([t.origin.x - here.x, t.origin.y - here.y, t.origin.z - here.z, w[1] if holds(part) else -w[1]])
			for k in 3:
				var way := t.basis[k]
				var long := maxf(way.length(), 0.001)
				all.append_array([way.x / long, way.y / long, way.z / long, part.size[k] * long * 0.5])
	return all

func _process(delta: float) -> void:
	if not is_instance_valid(arena.level):
		return
	var dt := 0.0 if get_tree().paused else minf(delta, 0.05)
	clock += dt
	frames += 1
	learns()
	due -= dt
	if due <= 0:
		due = LOOKS
		looks()
	asks -= dt
	if asks <= 0:
		asks = 0.3
		dresses()
	var here: Vector3 = arena.level.global_position
	var head := PackedFloat32Array()
	var many := 0
	var now := waiting.slice(0, SPRAYS)
	waiting = waiting.slice(SPRAYS)
	for s: Array in now:
		var at: Vector3 = s[0] - here
		for v: Array in [[at, next], [s[1], s[6]], [s[2], s[3]], [Vector3(s[4], s[5], randi() % 1000000), 0]]:
			head.append_array([v[0].x, v[0].y, v[0].z, v[1]])
		next = (next + s[6]) % MOST
		used = mini(used + s[6], MOST)
		many += s[6]
	visible = used > 0
	var eye := get_viewport().get_camera_3d()
	if not chip or not parts or not used or not eye:
		return
	position = here
	var from := eye.global_position - here
	var about: ShaderMaterial = arena.bits.solid.look
	var up: Variant = about.get_shader_parameter("upwards")
	var down: Vector3 = -up if up else Vector3.DOWN
	var glass: Variant = about.get_shader_parameter("glass")
	var top := PackedFloat32Array([from.x, from.y, from.z, dt, clock, used, next, frames, down.x, down.y, down.z, glass if glass else 0.0, many, now.size(), boxes.size() / 16, 0, blast.x - here.x, blast.y - here.y, blast.z - here.z, blast.w])
	blast = Vector4.ZERO
	for side: Plane in eye.get_frustum().slice(2):
		top.append_array([side.normal.x, side.normal.y, side.normal.z, side.d - side.normal.dot(here)])
	top.append_array(bodies(here))
	RenderingServer.call_on_render_thread(works.bind((top + head).to_byte_array(), many, used, PackedByteArray() if sent else boxes.to_byte_array(), [arena.pools.pictures[0].get_rid() if arena.pools.pictures else RID(), arena.holes.blocks_shown.get_rid(), arena.holes.plan_shown.get_rid()], tells_blocks()))
	sent = true

func works(frame: PackedByteArray, many: int, all: int, made_of: PackedByteArray, pictures: Array, body: Array) -> void:
	if body:
		var told_now: PackedByteArray = body[1].to_byte_array()
		chip.buffer_update(parts.flesh, body[0] * (ROWS + 1) * 4, told_now.size(), told_now)
	chip.buffer_update(parts.frame, 0, frame.size(), frame)
	chip.buffer_clear(parts.command, 4, 4)
	if made_of:
		chip.buffer_update(parts.boxes, 0, made_of.size(), made_of)
	var seen: Array[RDUniform] = []
	for picture: RID in pictures:
		var one := RDUniform.new()
		one.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		one.binding = seen.size()
		one.add_id(parts.smooth)
		one.add_id(RenderingServer.texture_get_rd_texture(picture) if picture else parts.dry)
		seen.append(one)
	var list := chip.compute_list_begin()
	chip.compute_list_bind_compute_pipeline(list, parts.line)
	chip.compute_list_bind_uniform_set(list, parts.with, 0)
	chip.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(parts.shader, 1, seen), 1)
	for job: Array in [[0, 4096 if made_of else 0], [1, many], [2, all]]: # sort the boxes, throw what is new, move and show everything
		if job[1]:
			chip.compute_list_set_push_constant(list, PackedInt32Array([job[0], 0, 0, 0]).to_byte_array(), 16)
			chip.compute_list_dispatch(list, ceili(job[1] / 64.0), 1, 1)
			chip.compute_list_add_barrier(list)
	chip.compute_list_end()
