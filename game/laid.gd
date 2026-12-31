extends RefCounted
# What floors and walls are laid out of. The graphics chip draws each kind once, block by block, into two pictures that paint.gd lays
# over everything: colour and how rough, and slope, how high and how much metal. Reading the pictures costs next to nothing, so there can be as
# much in the pictures as anybody likes: large shapes first, then chips, then dirt. A block is 3 cm, a cell of the map 64 blocks, and the pictures
# repeat, so whatever's in here has to fit into the pictures a whole number of times (wrap).

const FLOORS := 1024 # blocks to a floor's picture, 32 m
const WALLS := 512 # and to a wall's
const THINGS := 256 # and to what single things are made of
const KEEP := 4 # floors' pictures, for this floor, the next and the floor the player could take instead. The pictures are 11 MB each
const KINDS := ["flags", "poured", "setts", "mats", "carpet", "tiles", "firebrick", "marble", "dancefloor", "earth", "clay", "plates", "asphalt", "boards", "ashlar", "brick", "planks", "rock", "worn", "steel", "timber", "leaves", "plaster", "tiled", "boiler", "gunmetal", "skin", "sinew", "gut"]
const OF := { # theme: what's on the theme's floor, and what the walls around the floor are made of
	"THE GRAVEYARD": ["flags", "ashlar"], "THE SCAFFOLD": ["poured", "rock"], "THE GARDENS": ["setts", "ashlar"], "THE HOIST": ["mats", "rock"], "THE OFFICES": ["carpet", "rock"],
	"THE MORGUE": ["tiles", "ashlar"], "THE BOILERS": ["firebrick", "brick"], "THE CATHEDRAL": ["marble", "ashlar"], "THE NIGHTCLUB": ["dancefloor", "rock"], "THE STUDIO": ["poured", "rock"], "THE CATACOMBS": ["earth", "ashlar"],
	"THE GREENHOUSE": ["clay", "brick"], "THE RIG": ["plates", "rock"], "THE REFINERY": ["asphalt", "brick"], "THE GALLOWS": ["boards", "ashlar"], "THE BOWELS": ["skin", "sinew"],
}

const GREY := Color(0.5, 0.5, 0.5) # what walls are drawn in, because the wall's material gives the wall the colour
const DARK := Color(0.25, 0.25, 0.25)

static var press: ShaderMaterial
static var drawn := {} # [kind, colours]: both pictures, the last pictures used at the end
static var blank: ImageTexture
static var spares := [] # pairs of pictures for floors, not used yet or not used any more
static var unpainted := [] # the floors that are being painted: [pictures, kind, colour, colour of the seams, rows painted so far]

static func pictures(kind: String, base := GREY, line := DARK) -> Array:
	var key := [kind, base, line]
	var made: Array = drawn.get(key, [])
	drawn.erase(key)
	if not made:
		if not press:
			press = ShaderMaterial.new()
			press.shader = Shader.new()
			press.shader.code = DRAWN.replace("//LOOKS", LOOKS)
			blank = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
			for k in KEEP + 1: # in a fight a new picture makes the main thread wait 5 to 11 ms for the graphics chip, so floors paint over old pictures
				spares.append(pair(FLOORS))
		var wide := FLOORS if base != GREY else THINGS if kind in ["worn", "steel", "timber", "leaves", "gunmetal", "gut"] else WALLS
		var free := range(spares.size() if wide == FLOORS else 0).filter(func(k: int) -> bool: return spares[k][0].get_reference_count() <= 2) # 3 as soon as a material still shows the picture
		made = spares.pop_at(free[0]) if free else pair(wide)
		if wide == FLOORS:
			unpainted.append([made, kind, base, line, 0])
		else:
			paints(made, kind, base, line, wide, 0, wide)
	drawn[key] = made
	var floors := drawn.keys().filter(func(k: Array) -> bool: return k[1] != GREY)
	for k in floors.size() - KEEP: # a floor that still uses the picture keeps the picture
		spares.append(drawn[floors[k]])
		drawn.erase(floors[k])
	return made

# Part of a picture: so many rows from there.
static func paints(made: Array, kind: String, base: Color, line: Color, wide: int, from: int, rows: int) -> void:
	press.set_shader_parameter("what", KINDS.find(kind))
	press.set_shader_parameter("wide", wide)
	press.set_shader_parameter("main_color", Vector3(base.r, base.g, base.b))
	press.set_shader_parameter("seam_color", Vector3(line.r, line.g, line.b))
	made[0].blit_rect_multi(Rect2i(0, from, wide, rows), [blank], [made[1]], Color.WHITE, 0, press)
	if from + rows >= wide:
		made[0].generate_mipmaps()
		made[1].generate_mipmaps()

# Once a frame: the next strip of a floor's picture, because the graphics chip needs up to 12 ms for a whole floor of earth, and the main thread waits for the chip.
static func goes_on(rows := FLOORS / 16) -> void:
	if unpainted:
		var f: Array = unpainted[0]
		paints(f[0], f[1], f[2], f[3], FLOORS, f[4], mini(rows, FLOORS - f[4]))
		f[4] += rows
		if f[4] >= FLOORS:
			unpainted.pop_front()

# All at once, when nobody is looking yet.
static func finish() -> void:
	while unpainted:
		goes_on(FLOORS)

static func pair(wide: int) -> Array:
	return range(2).map(func(_k: int) -> DrawableTexture2D:
		var picture := DrawableTexture2D.new()
		picture.setup(wide, wide, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8, Color.GRAY, true)
		return picture)

# What stands near, for the dirt along walls: a dot for each cell, smoothed by the graphics chip. No floor is wider than 64 cells, so the picture
# may repeat. Red: walls and edges. Green: open graves. Blue: how low the floor lies, for puddles.
static func about(plan: Dictionary, graves := true) -> ImageTexture:
	var dots := PackedByteArray()
	dots.resize(64 * 64 * 4)
	for k in 64 * 64:
		dots[k * 4] = 255
	for at: Vector2i in plan:
		var k := (posmod(at.x, 64) + posmod(at.y, 64) * 64) * 4
		dots[k] = {"#": 255, " ": 255, "c": 120}.get(plan[at], 0)
		dots[k + 1] = 255 if graves and plan[at] == "S" else 0
		dots[k + 2] = hash(at) & 255
	return ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_RGBA8, dots))

const DRAWN := """
shader_type texture_blit;
render_mode blend_disabled;
uniform int what;
uniform int wide; // blocks to the whole picture
uniform vec3 main_color;
uniform vec3 seam_color;
//LOOKS
void blit() {
	ivec2 c = ivec2(FRAGCOORD.xy);
	Spot s = at(what, c, main_color, seam_color);
	float l = at(what, wrap(c - ivec2(1, 0), wide), main_color, seam_color).high, r = at(what, wrap(c + ivec2(1, 0), wide), main_color, seam_color).high;
	float u = at(what, wrap(c - ivec2(0, 1), wide), main_color, seam_color).high, d = at(what, wrap(c + ivec2(0, 1), wide), main_color, seam_color).high;
	COLOR0 = vec4(s.tint, s.rough);
	COLOR1 = vec4(vec2(l - r, u - d) * 0.5 + lean(what, c) * smoothstep(0.3, 0.5, s.high) + 0.5, s.high, s.metal);
}
"""

# Plain GLSL, so the code can also be tried alone.
const LOOKS := """
struct Spot {
	vec3 tint;
	float high; // 0 at the bottom of a seam, 1 on top
	float rough;
	float metal; // on floors. On everything else: how much the block keeps the block's own colour, whatever the thing is painted
};
struct Piece { // one slab, plank or tile
	ivec2 from;
	ivec2 to;
	int id;
};

float rnd(ivec2 p, int s) {
	uvec3 k = uvec3(uint(p.x), uint(p.y), uint(s)) * 1664525u + 1013904223u;
	k.x += k.y * k.z;
	k.y += k.z * k.x;
	k.z += k.x * k.y;
	k ^= k >> uvec3(16u);
	k.x += k.y * k.z;
	k.y += k.z * k.x;
	return float(k.y & 65535u) / 65536.0;
}
ivec2 wrap(ivec2 p, int n) { return ((p % ivec2(n)) + ivec2(n)) % ivec2(n); }
int wrap1(int p, int n) { return ((p % n) + n) % n; }
ivec2 down(ivec2 c, int by) { return ivec2(floor(vec2(c) / float(by))); }
// Blocks of so many blocks, each with a separate number
float grain(ivec2 c, int big, int s) { return rnd(wrap(down(c, big), wide / big), s); }
// Soft hills, so many blocks from one to the next
float hills(vec2 c, int far, int s) {
	vec2 p = c / float(far);
	ivec2 i = ivec2(floor(p));
	vec2 f = p - vec2(i);
	f = f * f * (3.0 - 2.0 * f);
	int n = wide / far;
	return mix(mix(rnd(wrap(i, n), s), rnd(wrap(i + ivec2(1, 0), n), s), f.x), mix(rnd(wrap(i + ivec2(0, 1), n), s), rnd(wrap(i + ivec2(1, 1), n), s), f.x), f.y);
}
// Rougher hills, and in blocks: for whatever has spread, run or grown somewhere
float patches(ivec2 c, int far, int s) {
	vec2 m = vec2(down(c, 2)) * 2.0;
	return hills(m, far, s) * 0.55 + hills(m, far / 2, s + 1) * 0.28 + hills(m, far / 4, s + 2) * 0.17;
}
// How far into a piece, from the piece's nearest side
int inside(ivec2 c, Piece p) { ivec2 e = min(c - p.from, p.to - 1 - c); return min(e.x, e.y); }
int corner(ivec2 c, Piece p) { ivec2 e = min(c - p.from, p.to - 1 - c); return e.x + e.y; }
// How far the block is from the nearest crack, with pieces some so many blocks big
float cracks(ivec2 c, int far, int s) {
	vec2 p = (vec2(c) + (vec2(grain(c, 4, s + 5), grain(c, 4, s + 6)) - 0.5) * 3.5) / float(far);
	ivec2 i = ivec2(floor(p));
	int n = wide / far;
	float near = 9.0, next = 9.0;
	vec2 a = vec2(0.0), b = vec2(1.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 q = i + ivec2(x, y);
			ivec2 w = wrap(q, n);
			vec2 m = vec2(q) + vec2(rnd(w, s), rnd(w, s + 1));
			float d = distance(p, m);
			if (d < near) { next = near; b = a; near = d; a = m; }
			else if (d < next) { next = d; b = m; }
		}
	}
	return dot(p - (a + b) * 0.5, normalize(a - b)) * float(far);
}

// Each cell is cut into one to four pieces, never the same way twice
Piece slabs(ivec2 c, int s) {
	ivec2 cell = down(c, 64);
	ivec2 here = c - cell * 64;
	ivec2 w = wrap(cell, wide / 64);
	float how = rnd(w, s);
	ivec2 cut = ivec2(24 + 8 * int(rnd(w, s + 1) * 3.0), 24 + 8 * int(rnd(w, s + 2) * 3.0));
	Piece p = Piece(ivec2(0), ivec2(64), 0);
	bool x = how > 0.18 && how < 0.4 || how > 0.62;
	bool y = how >= 0.4;
	if (how > 0.62 && how < 0.8 && here.x < cut.x) { y = false; } // three
	if (how >= 0.8 && how < 0.9 && here.x >= cut.x) { y = false; }
	if (x) { if (here.x < cut.x) { p.to.x = cut.x; } else { p.from.x = cut.x; p.id += 1; } }
	if (y) { if (here.y < cut.y) { p.to.y = cut.y; } else { p.from.y = cut.y; p.id += 2; } }
	p.from += cell * 64;
	p.to += cell * 64;
	p.id = w.x + w.y * 16 + p.id * 256;
	return p;
}
// Rows along x, each pushed on by some of a piece's length
Piece rows(ivec2 c, int longs, int high, int push) {
	int row = int(floor(float(c.y) / float(high)));
	int off = wrap1(row, wide / high) * push;
	int k = int(floor(float(c.x + off) / float(longs)));
	ivec2 from = ivec2(k * longs - off, row * high);
	return Piece(from, from + ivec2(longs, high), wrap1(from.x, wide) + wrap1(row, wide / high) * 1024);
}
float of(int id, int s) { return rnd(ivec2(id & 1023, id >> 10), s); }
vec3 moss(ivec2 c) { return mix(vec3(0.115, 0.145, 0.06), vec3(0.215, 0.255, 0.1), grain(c, 1, 2)) * (0.7 + 0.5 * grain(c, 4, 21)); }
vec3 soil(ivec2 c) { return mix(vec3(0.1, 0.08, 0.055), vec3(0.165, 0.13, 0.09), grain(c, 2, 1)) * (0.75 + 0.45 * grain(c, 5, 22)); }
vec3 rust(ivec2 c) { return mix(vec3(0.185, 0.105, 0.062), vec3(0.31, 0.185, 0.105), grain(c, 2, 1)) * (0.8 + 0.35 * grain(c, 1, 23)); }

// Flagstones, worn round at the edges, with moss in the seams and a grave under every tenth
Spot flags(ivec2 c, vec3 base, vec3 line) {
	Piece p = slabs(c, 11);
	int e = inside(c, p);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), green = patches(c, 128, 20);
	Spot s = Spot(soil(c), 0.12 + 0.16 * grain(c, 3, 10), 1.0, 0.0);
	bool open = e < 1 + int(grain(c, 3, 4) > 0.72) + int(grain(c, 5, 5) > 0.86) || float(corner(c, p)) < 2.0 + 9.0 * of(p.id, 7) * grain(c, 4, 8);
	bool gone = of(p.id, 3) < 0.06; // this one isn't there any more: earth and pebbles
	if (gone) {
		if (fines > 0.95) { s.tint = base * 1.1; s.high = 0.45; }
		if (e < 1) { s.high = 0.02; }
	} else if (open) {
		s.tint = mix(line * (0.7 + 0.5 * fines), s.tint, 0.4);
		s.high = 0.06 + 0.1 * fines;
	} else {
		s.tint = base * (0.76 + 0.5 * of(p.id, 12)) * mix(vec3(1.07, 1.0, 0.9), vec3(0.93, 0.99, 1.07), of(p.id, 13)) * (0.86 + 0.2 * fine + 0.1 * grain(c, 8, 14));
		s.tint *= mix(1.2, 1.0, smoothstep(1.0, 5.0, float(e))) * mix(0.94, 1.05, smoothstep(0.0, 14.0, float(e))); // paler where boots have gone
		s.high = 0.62 + 0.3 * of(p.id, 15) + 0.05 * fine;
		s.rough = 0.66 + 0.28 * fine;
		if (fines > 0.968) { s.tint *= 0.62; s.high -= 0.12; } // pocked
		if (patches(c + 300, 32, 30) > 0.66 && fine > 0.35) { s.tint = mix(s.tint, vec3(0.36, 0.385, 0.32), 0.4); } // lichen
		if (of(p.id, 16) > 0.62 && cracks(c, 32, 17) < 0.8) { s.tint = line * 0.5; s.high = 0.2; s.rough = 1.0; }
		ivec2 big = p.to - p.from;
		if (big.x * big.y >= 24 * 64 && of(p.id, 18) < 0.24) {
			ivec2 m = c - (p.from + p.to) / 2;
			if (big.y < big.x) { m = m.yx; }
			bool cross_ = abs(m.x) < 2 && m.y > -20 && m.y < 12 || abs(m.y + 9) < 2 && abs(m.x) < 8;
			if ((e == 5 || e == 6 || cross_) && fines > 0.12) { s.tint *= 0.42; s.high = 0.36; }
		}
	}
	float grows = smoothstep(0.42, 0.7, green) * (gone ? 0.55 : open ? 1.5 : 1.0 - float(e) * 0.09);
	if (grows > 0.25 + 0.6 * fine) { s = Spot(moss(c), min(s.high, 0.5) + 0.22 * fines + 0.08, 0.95, 0.0); }
	return s;
}

// Poured in panels against boards, broken down to the steel, and filled up again
Spot poured(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 128, 64, 64);
	int e = inside(c, p);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	int board = c.y / 8;
	float plank = rnd(ivec2(board, p.id & 1023), 3), water = patches(c, 128, 5), broken = patches(c + 77, 64, 9);
	Spot s = Spot(base * (0.86 + 0.22 * of(p.id, 4)) * (0.9 + 0.13 * fine) * (0.93 + 0.13 * plank), 0.7 + 0.05 * plank + 0.04 * fine, 0.8 + 0.2 * fine, 0.0);
	if (c.y % 8 == 0 && fines > 0.25) { s.tint *= 0.86; s.high -= 0.05; }
	s.tint *= mix(1.12, 0.74, smoothstep(0.38, 0.62, water));
	s.rough -= 0.35 * smoothstep(0.5, 0.7, water);
	if (fines > 0.978) { s.tint *= 0.45; s.high -= 0.2; } // air holes
	float later = hills(vec2(down(c, 3)) * 3.0 + 500.0, 128, 12);
	if (abs(later - 0.72) < 0.014) { s.tint = vec3(0.095, 0.09, 0.085); s.high = 0.5; }
	else if (later > 0.72) { s.tint = base * vec3(0.66, 0.68, 0.73) * (0.85 + 0.25 * fine); s.rough = 0.75; }
	if (broken > 0.675) {
		s = Spot(mix(base, vec3(0.3, 0.27, 0.22), 0.5) * (0.4 + 0.5 * grain(c, 2, 11)), 0.26 + 0.2 * grain(c, 3, 10) - 0.1 * smoothstep(0.68, 0.8, broken), 1.0, 0.0);
		if (broken > 0.692 && (c.x % 16 < 2 || c.y % 16 < 2)) { s = Spot(rust(c) * 1.1, 0.52, 0.8, 0.3); }
	} else if (broken > 0.65) { s.tint *= 1.22; s.high -= 0.12; }
	if (cracks(c, 64, 14) < 0.8 && hills(vec2(c), 64, 15) > 0.45) { s.tint = line * 0.4; s.high = 0.15; }
	ivec2 m = abs(c - (p.from + p.to) / 2);
	if (abs(m.x - 40) < 2 && abs(m.y - 18) < 2) { s.tint = line * 0.45; s.high = 0.2; } // the slab was bolted here
	else if (abs(m.x - 40) < 3 && abs(m.y - 18) < 3) { s.tint *= 0.75; }
	if (e < 1 + int(grain(c, 3, 16) > 0.8)) { s = Spot(line * (0.4 + 0.25 * fines), 0.08, 0.7, 0.0); }
	int stripe = wrap1(c.y, 512); // a stripe sprayed on once, and most of the paint has worn off
	if (stripe > 219 && stripe < 225 && patches(c, 32, 17) + 0.25 * fine < 0.66 && s.high > 0.4) { s.tint = mix(vec3(0.54, 0.38, 0.1), s.tint, 0.25); s.rough = 0.6; }
	return s;
}

// Small stones with moss in between, and some stones lost to the earth
Spot setts(ivec2 c, vec3 base, vec3 line) {
	ivec2 w = wrap(c, 256);
	bool kerb = w.x < 12 || w.y < 12;
	Piece p = rows(c, 16, 16, 8);
	int e = inside(c, p);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), wild = patches(c, 128, 3);
	if (kerb) {
		p = rows(w.x < 12 ? c.yx : c, 32, 16, 0);
		p.id += 77;
		e = min(w.x < 12 ? min(w.x, 11 - w.x) : min(w.y, 11 - w.y), (w.x < 12 ? c.y : c.x) % 32);
	}
	float loose = of(p.id, 4);
	Spot s = Spot(base * (0.68 + 0.6 * of(p.id, 5)) * mix(vec3(1.09, 1.0, 0.88), vec3(0.92, 1.0, 1.08), of(p.id, 6)) * (0.86 + 0.24 * fine), 0.55 + 0.4 * loose + 0.05 * fine, 0.6 + 0.32 * fine, 0.0);
	if (kerb) { s.tint *= 1.18; s.high = 0.95; }
	if (e == 1) { s.tint *= 1.13; }
	bool open = e < 1 || !kerb && corner(c, p) < 3 + int(3.0 * fine);
	if (open) { s = Spot(mix(line, soil(c), 0.5) * (0.65 + 0.5 * fines), 0.08 + 0.1 * fines, 1.0, 0.0); }
	if (!kerb && loose < 0.05 + 0.5 * smoothstep(0.55, 0.75, wild)) {
		s = Spot(fines > 0.94 ? base * 1.1 : soil(c), 0.12 + 0.2 * grain(c, 3, 8) + float(fines > 0.94) * 0.15, 1.0, 0.0);
		open = true;
	}
	float grows = smoothstep(0.4, 0.66, wild) * (open ? 1.7 : 0.75 - float(e) * 0.06);
	if (grows > 0.2 + 0.7 * fine) { s = Spot(moss(c), min(s.high, 0.6) + 0.25 * fines, 0.95, 0.0); }
	if (grain(c, 3, 10) > 0.986 && fines > 0.2) { s.tint = mix(vec3(0.3, 0.165, 0.07), vec3(0.36, 0.27, 0.09), grain(c, 3, 11)); s.high = 0.95; } // leaves
	return s;
}

// Timber mats, bolted to steel that was painted once
Spot mats(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 128, 16, 64);
	int side = min(c.y - p.from.y, p.to.y - 1 - c.y), end = min(c.x - p.from.x, p.to.x - 1 - c.x);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	float along = rnd(ivec2(int(float(c.x) / 11.0 + 3.0 * of(p.id, 2)), c.y), 3), streak = rnd(ivec2(p.id & 1023, c.y), 4); // the grain of the wood
	Spot s = Spot(base * mix(vec3(1.1, 0.98, 0.8), vec3(0.9, 0.92, 0.94), of(p.id, 5)) * (0.68 + 0.5 * of(p.id, 6)) * (0.76 + 0.22 * along + 0.24 * streak), 0.72 + 0.16 * of(p.id, 7) + 0.05 * streak, 0.82 + 0.16 * along, 0.0);
	if (streak > 0.9 && along > 0.3) { s.tint *= 0.5; s.high -= 0.16; } // the wood has split
	float ring = length((vec2(c - p.from) - vec2(20.0 + 80.0 * of(p.id, 8), 8.0)) * vec2(0.6, 1.0));
	if (of(p.id, 9) > 0.55 && ring < 3.6) { s.tint *= ring < 1.6 ? 0.4 : 0.72; }
	if (side == 1) { s.tint *= 1.16; }
	if (side < 1 && fines > 0.08 || end < 1) { s = Spot(line * 0.35, 0.02, 1.0, 0.0); }
	else if (end > 3 && end < 10 && side > 3) {
		bool nut = abs(end - 6) < 2 && side > 5;
		s = Spot(mix(rust(c), vec3(0.23, 0.225, 0.215), grain(c, 3, 10)) * (nut ? 1.5 : 1.0), nut ? 1.0 : 0.92, 0.55, 0.5);
	}
	float oil = patches(c + 90, 64, 13);
	if (oil + 0.03 * fine > 0.7) { s.tint *= 0.42; s.rough *= 0.42; }
	int b = wrap1(c.x, 256);
	if (b < 10) {
		bool rim = b < 1 || b > 8, off = patches(c, 32, 12) + 0.2 * fine > 0.62;
		s = Spot(off ? rust(c) : wrap1(c.y + b, 24) < 12 ? vec3(0.52, 0.37, 0.09) : vec3(0.085, 0.085, 0.09), rim ? 0.65 : 0.9, off ? 0.9 : 0.5, off ? 0.2 : 0.4);
		s.tint *= (0.8 + 0.3 * fine) * (rim ? 0.5 : 1.0);
		if ((b == 2 || b == 7) && c.y % 16 < 2) { s.high = 1.0; s.tint = vec3(0.36, 0.33, 0.3); }
	}
	return s;
}

// Carpet in squares, every other square turned, and what the carpet was glued to
Spot carpet(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 32, 32, 0);
	int e = inside(c, p);
	ivec2 k = down(c, 32), here = c - p.from;
	bool turned = (k.x + k.y) % 2 == 0;
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), gone = rnd(k, 3), spill = patches(c, 64, 9);
	int along = turned ? c.x : c.y;
	Spot s = Spot(base * (0.82 + 0.2 * rnd(ivec2(along, k.x + k.y * 32), 4) + 0.16 * fines) * (turned ? 1.16 : 0.86) * (0.92 + 0.16 * rnd(k, 5)), 0.6 + 0.14 * fines, 1.0, 0.0);
	if (along % 8 == 3) { s.tint *= vec3(1.12, 1.2, 1.38); }
	if (rnd(k, 6) > 0.9) { s.tint *= vec3(1.34, 1.12, 0.82); } // from another box
	if (e < 1) { s.tint *= 0.6; s.high = 0.4; }
	int up = here.x + here.y;
	if (gone < 0.05) {
		s = Spot(mix(vec3(0.3, 0.29, 0.265), vec3(0.22, 0.21, 0.185), grain(c, 3, 7)) * (0.8 + 0.25 * fines), 0.22 + 0.06 * fine, 0.85, 0.0);
		if (grain(c, 4, 8) > 0.55) { s.tint = vec3(0.26, 0.2, 0.1) * (0.75 + 0.3 * fines); s.rough = 0.45; }
		if (e < 2) { s.tint *= 0.45; }
	} else if (gone > 0.95 && up < 22) { // one corner has come up
		s = Spot(vec3(0.25, 0.24, 0.215) * (0.7 + 0.3 * fine), 0.2, 0.9, 0.0);
		if (up >= 15) { s = Spot(vec3(0.33, 0.31, 0.275) * (0.8 + 0.2 * fines), 0.98, 1.0, 0.0); }
	}
	if (spill > 0.66) { s.tint *= mix(vec3(0.72, 0.64, 0.54), vec3(0.42, 0.35, 0.28), smoothstep(0.68, 0.76, spill)); } // coffee, or not
	else if (spill > 0.645) { s.tint *= 0.55; }
	return s;
}

// Tiles in dark bands, cracked, some tiles gone, and the grout is black
Spot tiles(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 16, 16, 0);
	ivec2 k = down(c, 16), here = c - p.from;
	int e = min(here.x, here.y);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), gone = rnd(k, 3), wet = patches(c, 128, 4);
	bool band = k.x % 8 == 0 != (k.y % 8 == 0);
	Spot s = Spot(base * (band ? vec3(0.42, 0.58, 0.54) : vec3(1.08, 1.08, 1.05)) * (0.86 + 0.2 * rnd(k, 6)) * (0.95 + 0.08 * fine), 0.8 + 0.1 * rnd(k, 7), 0.2 + 0.18 * rnd(k, 8) + 0.1 * fine, 0.0);
	if (inside(c, p) == 1 || here.x == 15 || here.y == 15) { s.tint *= 1.08; }
	s.tint *= mix(vec3(1.0), vec3(0.7, 0.66, 0.5), smoothstep(0.5, 0.7, wet)); // the water has run to somewhere
	if (gone > 0.87) { // broken across
		float way = dot(vec2(here) - 8.0, vec2(cos(gone * 700.0), sin(gone * 700.0))) + 2.0 * grain(c, 2, 9) - 1.0;
		if (abs(way) < 0.9) { s = Spot(line * 0.4, 0.3, 1.0, 0.0); }
		else if (way > 0.0) { s.tint *= 0.86; s.high -= 0.14; }
		if (gone > 0.965 && way > 0.9) { s = Spot(vec3(0.19, 0.18, 0.155) * (0.7 + 0.5 * fine), 0.2, 1.0, 0.0); }
	}
	if (gone < 0.012 + 0.6 * smoothstep(0.66, 0.8, hills(vec2(k) * 16.0 + 8.0, 64, 5))) { // the glue is left
		s = Spot(mix(vec3(0.15, 0.14, 0.12), vec3(0.23, 0.215, 0.18), grain(c, 2, 10)), 0.2 + 0.1 * float((c.x + c.y) % 4 < 2), 1.0, 0.0);
		if (fines > 0.93) { s.tint = base * 0.9; s.high = 0.45; }
	}
	if (e == 0) { s = Spot(mix(line, vec3(0.035, 0.04, 0.035), smoothstep(0.25, 0.55, wet + 0.3 * fine - 0.1)) * (0.8 + 0.3 * fines), 0.36, 0.9, 0.0); }
	return s;
}

// Fire bricks, black where the floor is hottest, and iron plates over the pipes
Spot firebrick(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 16, 8, 8);
	int e = min(c.x - p.from.x, c.y - p.from.y);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), gone = of(p.id, 7);
	Spot s = Spot(base * mix(vec3(1.32, 1.02, 0.86), vec3(0.84, 0.88, 0.94), of(p.id, 4)) * (0.84 + 0.62 * of(p.id, 5)) * (0.85 + 0.25 * fine), 0.6 + 0.3 * of(p.id, 6) + 0.05 * fine, 0.8 + 0.18 * fine, 0.0);
	if (gone > 0.965) { s = Spot(vec3(0.08, 0.068, 0.058) * (0.7 + 0.6 * fine), 0.12, 1.0, 0.0); }
	else if (gone > 0.88 && float(corner(c, p)) < 3.0 + 4.0 * fine) { s.tint = line * 0.9; s.high = 0.25; }
	if (e == 0) { s = Spot(line * (0.55 + 0.4 * fines), 0.1, 1.0, 0.0); }
	s.tint *= mix(vec3(1.0), vec3(0.34, 0.33, 0.35), smoothstep(0.45, 0.68, patches(c, 128, 3)) * (0.7 + 0.3 * fine));
	ivec2 w = wrap(c, 512);
	bool along = w.x >= 320 && w.x < 384;
	if (along || w.y >= 192 && w.y < 256) {
		ivec2 d = along ? c.yx : c;
		Piece q = rows(d, 64, 64, 0);
		int g = inside(d, q);
		ivec2 here = d - q.from, tread = here % ivec2(8);
		s = Spot(vec3(0.215, 0.2, 0.19) * (0.8 + 0.3 * of(q.id, 9)) * (0.86 + 0.2 * fine), 0.86, 0.4 + 0.3 * fine, 0.4);
		if (g > 4 && (tread.x == tread.y || tread.x + tread.y == 7) && tread.x > 1 && tread.x < 6 && (here.x / 8 + here.y / 8) % 2 == 0) { s.high = 1.0; s.tint *= 1.35; }
		if (patches(c, 32, 8) > 0.5 + 0.2 * fines) { s.tint = rust(c); s.metal = 0.2; s.rough = 0.9; }
		if (g < 1) { s = Spot(vec3(0.03), 0.05, 1.0, 0.0); }
		else if (g == 2 && wrap1(d.x + d.y, 8) < 2) { s.tint = vec3(0.33, 0.31, 0.285); s.high = 1.0; }
	}
	return s;
}

// Marble, light and dark, worn hollow, and slabs with names nobody can read any more
Spot marble(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 32, 32, 0);
	int e = inside(c, p);
	ivec2 k = down(c, 32);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), worn = patches(c, 128, 7);
	bool light = (k.x + k.y) % 2 == 0;
	Spot s = Spot((light ? base * vec3(1.62, 1.5, 1.32) : base * vec3(0.6, 0.57, 0.6)) * (0.82 + 0.26 * rnd(k, 4)) * (0.93 + 0.1 * fine), 0.74 + 0.16 * rnd(k, 5), 0.2 + 0.14 * fine + 0.12 * rnd(k, 6), 0.0);
	if (abs(patches(c + k * 97, 32, 3 + (k.x + k.y * 3) % 5) - 0.5) < 0.022) { s.tint = mix(s.tint, light ? base * 0.85 : base * 1.3, 0.65); }
	s.rough += 0.4 * smoothstep(0.5, 0.7, worn);
	s.tint *= mix(1.06, 0.74, smoothstep(0.45, 0.72, worn));
	ivec2 t = wrap(c, 512) - ivec2(128, 192); // two by four metres
	if (t.x >= 128) { t -= ivec2(256, 192); }
	if (t.x >= 0 && t.x < 64 && t.y >= 0 && t.y < 128) {
		e = min(min(t.x, 63 - t.x), min(t.y, 127 - t.y));
		s = Spot(base * vec3(0.94, 0.88, 0.8) * (0.85 + 0.2 * fine + 0.1 * grain(c, 8, 8)), 0.95, 0.6 + 0.2 * fine, 0.0);
		ivec2 m = t - ivec2(32, 40);
		if (e == 4 || e == 5 || abs(m.x) < 3 && abs(m.y) < 26 || abs(m.y + 10) < 3 && abs(m.x) < 14 || t.y > 76 && t.y < 116 && t.y % 8 < 3 && t.x > 12 && t.x < 52 && rnd(c / ivec2(2, 8), 9) > 0.35) { s.tint *= 0.4; s.high = 0.6; }
	} else if (rnd(k, 12) > 0.75 && float(corner(c, p)) < 2.0 + 8.0 * fine) { s = Spot(line * 0.8 + 0.02 * fines, 0.3, 1.0, 0.0); }
	if (cracks(c, 64, 11) < 0.8 && hills(vec2(c), 64, 15) > 0.5) { s = Spot(line * 0.5, 0.3, 1.0, 0.0); }
	if (e < 1) { s = Spot(line * (0.55 + 0.3 * fines), 0.25, 0.9, 0.0); }
	return s;
}

// Black glass and coloured glass in frames, and what a thousand shoes did to the glass
Spot dancefloor(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 32, 32, 0);
	int e = inside(c, p);
	ivec2 k = down(c, 32);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), which = rnd(k, 3);
	bool lit = (k.x + k.y) % 2 == 0;
	vec3 hue = which < 0.33 ? vec3(1.55, 0.5, 1.45) : which < 0.66 ? vec3(0.45, 1.0, 1.65) : vec3(1.0, 0.75, 1.8);
	Spot s = Spot(base * (lit ? hue * 1.25 : vec3(0.62)) * (0.86 + 0.22 * rnd(k, 4)) * (0.95 + 0.08 * fine), 0.82, 0.1 + 0.06 * fine, 0.0);
	if (lit && e / 5 % 2 == 1) { s.tint *= 0.72; }
	if (patches(c, 64, 5) + 0.25 * fine > 0.72) { s.rough = 0.55; s.tint = mix(s.tint, vec3(0.15, 0.14, 0.17), 0.35); }
	if (grain(c, 2, 6) > 0.993) { s.tint = mix(vec3(0.5, 0.42, 0.2), vec3(0.42, 0.28, 0.52), fines); s.rough = 0.3; s.metal = 0.6; } // glitter
	if (rnd(k, 7) > 0.92) { // a dancer fell here
		vec2 m = vec2(c - p.from) - 10.0 - 12.0 * vec2(rnd(k, 8), rnd(k, 9));
		if (fract(atan(m.y, m.x) * 1.6 + 0.6 * grain(c, 3, 10)) < 0.11 + 0.8 / max(length(m), 1.0)) { s.tint = vec3(0.27, 0.27, 0.33); s.high = 0.55; s.rough = 0.4; }
		if (length(m) < 3.0 + 2.0 * fine) { s = Spot(vec3(0.03, 0.025, 0.035), 0.2, 1.0, 0.0); }
	}
	if (e < 1) { s = Spot(line * (0.7 + 0.4 * fines), 0.95, 0.35, 0.6); }
	return s;
}

// Earth, trodden flat, with stones sunk into the earth and bones coming up out of the earth
Spot earth(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), lie = patches(c, 64, 3);
	Spot s = Spot(base * mix(vec3(0.74, 0.68, 0.58), vec3(1.14, 1.07, 0.94), lie) * (0.7 + 0.34 * fine + 0.2 * grain(c, 5, 4)), 0.2 + 0.45 * lie + 0.14 * fine, 0.95, 0.0);
	if (cracks(c, 32, 30) < 0.7 && lie > 0.45) { s.tint *= 0.5; s.high -= 0.14; } // the earth dried
	Piece p = slabs(c, 41);
	int e = inside(c, p), bite = 2 + int(5.0 * grain(c, 6, 8)) + int(3.0 * fine);
	if (of(p.id, 7) > 0.42 && patches(c + 200, 128, 6) > 0.36 && e >= bite && corner(c, p) > 12 + int(9.0 * grain(c, 5, 9))) {
		s = Spot(base * vec3(1.14, 1.13, 1.08) * (0.84 + 0.4 * of(p.id, 10)) * (0.86 + 0.24 * fine), 0.86 + 0.1 * of(p.id, 11), 0.7, 0.0);
		if (e == bite) { s.tint *= 1.18; }
		if (cracks(c, 32, 12) < 0.8 && of(p.id, 13) > 0.5) { s.tint = line * 0.7; s.high = 0.45; }
	}
	ivec2 g = down(c, 32);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 q = g + ivec2(x, y), w = wrap(q, wide / 32);
			if (rnd(w, 20) < 0.26) {
				vec2 m = vec2(c - q * 32) - vec2(rnd(w, 21), rnd(w, 22)) * 32.0;
				float a = rnd(w, 23) * 6.283, r = length(m * vec2(1.0, 1.15)), half_ = 6.0 + 5.0 * rnd(w, 25);
				vec3 bone = mix(vec3(0.38, 0.34, 0.25), vec3(0.5, 0.455, 0.35), fines);
				if (rnd(w, 24) > 0.68) { // the top of a skull
					if (r < 5.6) {
						s = Spot(bone * (r < 3.8 ? 1.08 : 0.78), 1.0 - 0.05 * r, 0.7, 0.0);
						if (abs(abs(m.x) - 2.0) < 1.1 && m.y > 0.5 && m.y < 3.2 || abs(m.x) < 0.6 && m.y > 3.0) { s.tint = vec3(0.04, 0.03, 0.02); s.high = 0.3; }
					}
				} else {
					m = floor(vec2(cos(a) * m.x + sin(a) * m.y, cos(a) * m.y - sin(a) * m.x) + 0.5);
					if (abs(m.x) < half_ && abs(m.y) < 1.0 || abs(abs(m.x) - half_) < 1.5 && abs(m.y) < 2.0) { s = Spot(bone, 0.85, 0.7, 0.0); }
				}
			}
		}
	}
	if (fines > 0.987) { s.tint = base * 1.4; s.high += 0.25; }
	return s;
}

// Clay tiles laid like a basket, white from the water, and what grows doesn't care
Spot clay(ivec2 c, vec3 base, vec3 line) {
	ivec2 k = down(c, 32);
	bool up = (k.x + k.y) % 2 == 0;
	ivec2 d = up ? c.yx : c;
	Piece p = rows(d, 32, 16, 0);
	int e = min(d.x - p.from.x, d.y - p.from.y), f = inside(d, p), id = p.id + (up ? 500009 : 0);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), wild = patches(c, 128, 3);
	Spot s = Spot(mix(base, vec3(0.36, 0.225, 0.15), 0.55) * (0.66 + 0.56 * of(id, 4)) * (0.86 + 0.22 * fine), 0.62 + 0.28 * of(id, 5) + 0.04 * fine, 0.62 + 0.28 * fine, 0.0);
	if (f == 1) { s.tint *= 1.13; }
	if (patches(c + 60, 32, 6) > 0.64 && fine > 0.3) { s.tint = mix(s.tint, vec3(0.42, 0.42, 0.37), 0.4); }
	bool open = e == 0;
	if (open) { s = Spot(line * (0.5 + 0.5 * fines), 0.12, 1.0, 0.0); }
	if (of(id, 7) < 0.03 + 0.75 * smoothstep(0.58, 0.72, wild)) { s = Spot(soil(c), 0.12 + 0.24 * grain(c, 3, 9), 1.0, 0.0); open = true; }
	float grows = smoothstep(0.44, 0.66, wild) * (open ? 1.35 : 0.8 - float(f) * 0.05);
	if (grows > 0.22 + 0.75 * fine) { s = Spot(mix(vec3(0.1, 0.17, 0.055), vec3(0.23, 0.33, 0.115), fines) * (0.65 + 0.6 * grain(c, 4, 10)), 0.55 + 0.4 * fines, 0.8, 0.0); }
	return s;
}

// Steel plates with a tread on top, riveted, and rust from the edges in
Spot plates(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 128, 64, 64);
	int e = inside(c, p);
	ivec2 here = c - p.from, t = here % ivec2(8), n = here / 8;
	int along = min(here.x, p.to.x - 1 - c.x), aside = min(here.y, p.to.y - 1 - c.y);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), look = of(p.id, 4);
	float eaten = patches(c, 64, 3) + 0.17 * smoothstep(9.0, 0.0, float(e)) + 0.12 * (fine - 0.5);
	Spot s = Spot(base * (1.05 + 0.42 * of(p.id, 5)) * (0.88 + 0.16 * fine), 0.72 + 0.2 * of(p.id, 7), 0.36 + 0.2 * fine + 0.12 * of(p.id, 6), 0.35);
	bool one = (n.x + n.y) % 2 == 0;
	if (look > 0.35 && e > 5) {
		if (one && t.y > 2 && t.y < 5 && t.x > 0 && t.x < 7 || !one && t.x > 2 && t.x < 5 && t.y > 0 && t.y < 7) { s.tint *= 1.36; s.high += 0.1; s.rough *= 0.8; }
	} else if (rnd(ivec2(c.y, p.id & 1023), 8) > 0.86 && fines > 0.35) { s.tint *= 1.25; } // scratched
	if (look < 0.14 && e > 3 && e < 14) { s = Spot(((c.x + c.y) % 32 < 16 ? vec3(0.53, 0.38, 0.1) : vec3(0.07, 0.07, 0.075)) * (0.75 + 0.3 * fine), s.high, 0.6, 0.1); }
	if (eaten > 0.6) {
		s = Spot(rust(c) * mix(1.1, 0.62, smoothstep(0.62, 0.82, eaten)), s.high - 0.05 * fines, 0.95, 0.1);
		if (eaten > 0.86) { s.tint = vec3(0.045, 0.034, 0.026); s.high = 0.2; } // through
	}
	if (e == 3 || e == 4) {
		int r = (aside < along ? here.x : here.y) % 8;
		if (r == 3 || r == 4) { s = Spot((eaten > 0.6 ? rust(c) * 1.4 : vec3(0.38)) * (r + e == 6 ? 1.2 : 0.8), 1.0, 0.45, 0.5); }
	}
	if (e < 1) { s = Spot(line * (0.4 + 0.25 * fines), 0.05, 0.9, 0.0); }
	return s;
}

// Asphalt: cut open and filled again, cracked like a crocodile's back, oil, and lines nobody keeps to
Spot asphalt(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	Spot s = Spot(fines > 0.93 ? mix(base, vec3(0.37, 0.355, 0.325), 0.5) : base * (0.66 + 0.36 * fines + 0.22 * fine), 0.6 + 0.2 * fines, 0.9, 0.0);
	s.tint *= mix(0.8, 1.2, patches(c, 128, 3));
	ivec2 k = down(c, 128), w = wrap(k, wide / 128);
	ivec2 a = k * 128 + ivec2(16) + 8 * ivec2(int(rnd(w, 4) * 5.0), int(rnd(w, 5) * 5.0)), b = a + ivec2(24) + 8 * ivec2(int(rnd(w, 6) * 5.0), int(rnd(w, 7) * 5.0));
	ivec2 q = min(c - a, b - 1 - c);
	int e = min(q.x, q.y);
	if (rnd(w, 8) < 0.65 && e >= 0) {
		s = Spot(base * vec3(0.52, 0.52, 0.56) * (0.8 + 0.36 * fines), 0.82, 0.8, 0.0);
		if (e < 2) { s = Spot(vec3(0.045, 0.043, 0.042), 0.66, 0.4, 0.0); }
	}
	ivec2 m = wrap(c, 512);
	if ((c.x % 256 < 5 && m.y % 96 < 64 || m.y > 506) && patches(c, 16, 9) + 0.3 * fines < 0.74) { s.tint = vec3(0.5, 0.385, 0.12) * (0.75 + 0.3 * fine); s.high = 0.78; s.rough = 0.6; }
	float where = hills(vec2(c), 128, 12);
	if (cracks(c, 64, 10) < 0.9 && where > 0.35 || cracks(c, 16, 13) < 0.7 && where > 0.6 + 0.1 * fine) { s = Spot(vec3(0.028, 0.026, 0.024), 0.1, 1.0, 0.0); }
	float hole = patches(c + 40, 64, 14), oil = patches(c + 170, 64, 16) + 0.03 * fine;
	if (hole > 0.7) { s = Spot(mix(vec3(0.18, 0.16, 0.13), vec3(0.1, 0.09, 0.075), fine) * (0.8 + 0.5 * float(fines > 0.8)), 0.12 + 0.2 * fine, 1.0, 0.0); }
	else if (hole > 0.68) { s.tint *= 0.5; s.high = 0.4; }
	else if (oil > 0.66) {
		float deep = smoothstep(0.66, 0.74, oil);
		s = Spot(mix(s.tint * 0.5, vec3(0.036, 0.033, 0.042), deep), mix(s.high, 0.6, deep), mix(0.5, 0.14, deep), 0.0);
	}
	return s;
}

// Boards with gaps you'd rather not look through
Spot boards(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 128, 8, 40);
	int end = min(c.x - p.from.x, p.to.x - 1 - c.x), low = c.y - p.from.y, far = c.x - p.from.x, nail = far % 32;
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), gone = of(p.id, 8), wet = patches(c, 128, 10);
	float along = rnd(ivec2(int(float(c.x) / 9.0 + 5.0 * of(p.id, 2)), c.y), 3), streak = rnd(ivec2(p.id & 1023, c.y), 4);
	Spot s = Spot(mix(base, vec3(0.27, 0.205, 0.145), 0.55) * mix(vec3(1.08, 0.97, 0.83), vec3(0.87, 0.95, 0.98), of(p.id, 5)) * (0.62 + 0.62 * of(p.id, 6)) * (0.74 + 0.22 * along + 0.24 * streak), 0.62 + 0.3 * of(p.id, 7) + 0.05 * streak, 0.85, 0.0);
	if (streak > 0.88 && along > 0.25) { s.tint *= 0.5; s.high -= 0.14; }
	if (low == 1) { s.tint *= 1.2; }
	s.tint *= mix(1.12, 0.72, smoothstep(0.4, 0.68, wet));
	if (gone < 0.05) { s = Spot(vec3(0.36, 0.27, 0.17) * (0.7 + 0.2 * along + 0.2 * streak), 1.0, 0.85, 0.0); } // a new board over the hole
	if (nail > 2 && nail < 6) { s.tint *= mix(vec3(1.0), vec3(0.72, 0.54, 0.42), 0.6 * fine); } // rust has run into the wood
	if ((nail == 3 || nail == 4) && (low == 2 || low == 6)) { s = Spot(nail == 4 && low == 6 ? vec3(0.3, 0.285, 0.265) : vec3(0.075, 0.063, 0.054), 0.9, 0.5, 0.4); }
	if (wet > 0.58 && low < 3 && fine > 0.45) { s = Spot(moss(c), 0.6, 0.95, 0.0); }
	int rot = int(10.0 * grain(c, 3, 9)) + 2;
	if (low == 0 || end == 0) { s = Spot(vec3(0.02, 0.018, 0.015), 0.0, 1.0, 0.0); }
	else if (gone > 0.96 && far > 20 + rot && far < 60 + rot) { s = Spot(c.x % 32 > 26 ? vec3(0.085, 0.068, 0.05) : vec3(0.016, 0.014, 0.012), c.x % 32 > 26 ? 0.2 : 0.0, 1.0, 0.0); } // broken in
	return s;
}

// --- Walls: y goes down from the top. As grey as "base", because the wall's material gives the wall the colour ---

// Big cut stones, each a little further out than the next, and green where the rain runs down
Spot ashlar(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 32, 16, 16);
	if (of(p.id, 3) > 0.6 && c.x - p.from.x >= 16) { p.from.x += 16; p.id += 512; } else if (of(p.id, 3) > 0.6) { p.to.x -= 16; }
	int e = inside(c, p);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	Spot s = Spot(base * (0.74 + 0.48 * of(p.id, 4)) * mix(vec3(1.05, 1.0, 0.92), vec3(0.95, 1.0, 1.05), of(p.id, 5)) * (0.84 + 0.22 * fine + 0.08 * grain(c, 5, 6)), 0.6 + 0.35 * of(p.id, 7) + 0.06 * fine, 0.75 + 0.22 * fine, 0.0);
	if (e == 1) { s.tint *= 1.15; }
	if (fines > 0.965) { s.tint *= 0.65; s.high -= 0.12; }
	if (cracks(c, 32, 9) < 0.7 && of(p.id, 10) > 0.6) { s.tint *= 0.4; s.high = 0.25; }
	bool open = e < 1 || float(corner(c, p)) < 1.0 + 7.0 * grain(c, 3, 8) * of(p.id, 11);
	if (open) { s = Spot(line * (0.6 + 0.4 * fines), 0.1, 1.0, 0.0); }
	if (smoothstep(0.52, 0.74, patches(c, 64, 15)) * (open ? 1.5 : 0.95 - float(e) * 0.1) > 0.3 + 0.6 * fine) { s = Spot(moss(c), min(s.high, 0.5) + 0.25 * fines, 0.95, 0.85); }
	float runs = hills(vec2(float(c.x), float(c.y) * 0.25), 32, 13) * 0.75 + hills(vec2(float(c.x), 40.0), 4, 12) * 0.35;
	s.tint *= mix(1.06, 0.7, smoothstep(0.6, 1.0, runs));
	return s;
}

Spot brick(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 16, 8, 8);
	int e = min(c.x - p.from.x, c.y - p.from.y);
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	Spot s = Spot(base * (0.66 + 0.6 * of(p.id, 4)) * mix(vec3(1.12, 0.97, 0.88), vec3(0.92, 1.0, 1.05), of(p.id, 5)) * (0.85 + 0.25 * fine), 0.6 + 0.35 * of(p.id, 6), 0.8 + 0.18 * fine, 0.0);
	if (of(p.id, 7) > 0.96) { s.tint *= 0.3; s.high = 0.15; }
	else if (of(p.id, 7) > 0.86 && float(corner(c, p)) < 3.0 + 4.0 * fine) { s.tint *= 0.55; s.high = 0.3; }
	if (e == 0) { s = Spot(line * (0.7 + 0.45 * fines), 0.12, 1.0, 0.0); }
	s.tint *= mix(1.05, 0.68, smoothstep(0.5, 0.75, patches(c, 64, 9)));
	return s;
}

Spot planks(ivec2 c, vec3 base, vec3 line) { // the planks stand up
	Piece p = rows(c.yx, 256, 8, 40);
	int low = c.x - p.from.y;
	float fines = grain(c, 1, 2), along = rnd(ivec2(c.x, int(float(c.y) / 9.0 + 5.0 * of(p.id, 2))), 3), streak = rnd(ivec2(c.x, p.id & 1023), 4);
	Spot s = Spot(base * (0.7 + 0.55 * of(p.id, 6)) * (0.76 + 0.22 * along + 0.24 * streak), 0.62 + 0.3 * of(p.id, 7), 0.85, 0.0);
	if (streak > 0.88 && along > 0.25) { s.tint *= 0.5; s.high -= 0.14; }
	if (low == 1) { s.tint *= 1.18; }
	if (low == 0) { s = Spot(line * 0.4, 0.0, 1.0, 0.0); }
	return s;
}

// One big piece of stone or cement: pits, stains, and here and there a crack
Spot rock(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), stain = patches(c, 64, 3);
	Spot s = Spot(base * (0.82 + 0.2 * fine + 0.12 * grain(c, 5, 4)) * mix(1.12, 0.78, smoothstep(0.35, 0.68, stain)), 0.7 + 0.1 * fine, 0.8 + 0.18 * fine, 0.0);
	if (fines > 0.96) { s.tint *= 0.6; s.high -= 0.2; }
	if (cracks(c, 64, 9) < 0.7 && hills(vec2(c), 32, 11) > 0.55) { s.tint *= 0.4; s.high = 0.25; }
	if (wrap1(c.x, 64) < 1 || wrap1(c.y, 64) < 1) { s = Spot(line * (0.55 + 0.3 * fines), 0.1, 1.0, 0.0); }
	return s;
}

// --- What single things are made of. The first block is at the corner of each box, and x runs along the box ---

// Whatever has no look elsewhere: stone, cloth, bone
Spot worn(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), lump = grain(c, 5, 3);
	Spot s = Spot(base * (0.64 + 0.18 * fine + 0.1 * fines + 0.12 * lump) * mix(1.07, 0.84, smoothstep(0.4, 0.68, patches(c, 64, 4))), 0.45 + 0.25 * fine + 0.2 * lump, 0.8 + 0.2 * fine, 0.0);
	if (fines > 0.965) { s.tint *= 0.6; s.high = 0.2; }
	return s;
}

// Painted once, scratched since, and rusty where that went through
Spot steel(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), eaten = patches(c, 64, 3) + 0.14 * (fine - 0.5) + 0.05 * fines;
	Spot s = Spot(base * (0.76 + 0.1 * fine + 0.05 * grain(c, 7, 4)) * mix(1.06, 0.88, patches(c, 32, 5)), 0.55 + 0.12 * fine, 0.75 + 0.2 * fine, 0.0);
	if (rnd(ivec2(c.y, (c.x + c.y * 11) / 28), 6) > 0.975 && fines > 0.2) { s.tint *= 1.35; s.rough *= 0.8; }
	if (eaten > 0.71) { s = Spot(rust(c) * mix(1.15, 0.7, smoothstep(0.71, 0.84, eaten)), 0.4 + 0.2 * fines, 1.0, 0.85); }
	else if (eaten > 0.685) { s.tint *= 0.72; }
	return s;
}

Spot timber(ivec2 c, vec3 base, vec3 line) {
	float fines = grain(c, 1, 2), along = rnd(ivec2((c.x + c.y * 5) / 9, c.y), 3), streak = rnd(ivec2(c.x / 64, c.y), 4);
	Spot s = Spot(base * (0.58 + 0.22 * along + 0.26 * streak + 0.06 * fines), 0.5 + 0.3 * streak + 0.1 * along, 0.85 + 0.15 * along, 0.0);
	if (streak > 0.86 && along > 0.2) { s.tint *= 0.48; s.high = 0.15; } // split
	ivec2 k = down(c, 32);
	float ring = length((vec2(c - k * 32) - vec2(8.0 + 16.0 * rnd(k, 5), 8.0 + 16.0 * rnd(k, 6))) * vec2(0.55, 1.0));
	if (rnd(k, 7) > 0.55 && ring < 3.4) { s.tint *= ring < 1.5 ? 0.42 : 0.74; }
	return s;
}

Spot leaves(ivec2 c, vec3 base, vec3 line) {
	ivec2 k = down(c + ivec2(down(c, 4).y % 2 * 2, 0), 4), here = (c + ivec2(down(c, 4).y % 2 * 2, 0)) % 4;
	float one = rnd(wrap(k, wide / 4), 1), fines = grain(c, 1, 2);
	bool cut_ = here.x + here.y == 0 || here.x + here.y == 6 || one < 0.16;
	Spot s = Spot(base * (0.45 + 0.75 * one) * mix(vec3(0.85, 1.0, 0.9), vec3(1.2, 1.02, 0.75), rnd(wrap(k, wide / 4), 3)) * (0.9 + 0.2 * fines), 0.4 + 0.6 * one, 0.7 + 0.2 * fines, 0.0);
	if (here.x == here.y) { s.tint *= 1.18; }
	if (cut_) { s.tint = base * 0.2; s.high = 0.05; s.rough = 1.0; }
	return s;
}

// Painted plaster, damp from above, come off in places
Spot plaster(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), off = patches(c, 64, 3) + 0.05 * fine;
	Spot s = Spot(base * (0.84 + 0.06 * fine + 0.05 * grain(c, 6, 4)), 0.7 + 0.05 * fine, 0.85, 0.0);
	s.tint *= mix(1.05, 0.66, smoothstep(0.5, 0.95, hills(vec2(float(c.x), float(c.y) * 0.2), 32, 5) * 0.7 + hills(vec2(float(c.x), 9.0), 4, 6) * 0.4));
	if (off > 0.68) { s = Spot(vec3(0.27, 0.25, 0.225) * (0.72 + 0.4 * grain(c, 3, 7)), 0.3 + 0.12 * fine, 1.0, 0.8); }
	else if (off > 0.655) { s.tint *= 1.25; s.high = 0.95; }
	else if (cracks(c, 64, 9) < 0.6 && hills(vec2(c), 64, 11) > 0.5) { s.tint *= 0.45; s.high = 0.3; }
	return s;
}

Spot tiled(ivec2 c, vec3 base, vec3 line) {
	ivec2 k = down(c, 16), here = c - k * 16;
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), gone = rnd(k, 3), run = hills(vec2(float(c.x), float(c.y) * 0.2), 32, 5);
	Spot s = Spot(base * (0.86 + 0.16 * rnd(k, 6)) * (0.96 + 0.06 * fine), 0.8 + 0.1 * rnd(k, 7), 0.32 + 0.2 * rnd(k, 8), 0.0);
	if (here.x == 1 || here.y == 1) { s.tint *= 1.1; }
	s.tint *= mix(vec3(1.0), vec3(0.62, 0.58, 0.42), smoothstep(0.62, 0.9, run));
	if (gone > 0.9) {
		float way = dot(vec2(here) - 8.0, vec2(cos(gone * 700.0), sin(gone * 700.0))) + 2.0 * grain(c, 2, 9) - 1.0;
		if (abs(way) < 0.9) { s.tint *= 0.35; s.high = 0.3; s.rough = 1.0; }
		else if (way > 0.0 && gone > 0.955) { s = Spot(vec3(0.2, 0.19, 0.165) * (0.7 + 0.5 * fine), 0.2, 1.0, 0.85); }
	}
	if (here.x == 0 || here.y == 0) { s = Spot(mix(line * 1.1, line * 0.3, smoothstep(0.4, 0.8, run + 0.3 * fine)) * (0.8 + 0.3 * fines), 0.3, 1.0, 0.0); }
	return s;
}

// Big plates with rivets all round, and rust running down from every rivet
Spot boiler(ivec2 c, vec3 base, vec3 line) {
	Piece p = rows(c, 64, 32, 32);
	int e = inside(c, p);
	ivec2 here = c - p.from;
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), run = hills(vec2(float(c.x), float(c.y) * 0.15), 8, 5) * 0.6 + hills(vec2(c), 64, 6) * 0.55;
	Spot s = Spot(base * (0.68 + 0.3 * of(p.id, 4) + 0.1 * fine), 0.6 + 0.2 * of(p.id, 7), 0.75 + 0.2 * fine, 0.0);
	if (run + 0.1 * fine > 0.7) { s = Spot(rust(c) * mix(1.1, 0.7, smoothstep(0.7, 0.95, run)), 0.45 + 0.15 * fines, 1.0, 0.85); }
	if ((e == 2 || e == 3) && ((here.y < 5 || here.y > 26 ? here.x : here.y) % 8 == 3 || (here.y < 5 || here.y > 26 ? here.x : here.y) % 8 == 4)) { s.tint = base * (here.y % 2 == 0 ? 1.15 : 0.7); s.high = 1.0; s.metal = 0.0; }
	if (e < 1) { s = Spot(line * (0.35 + 0.25 * fines), 0.08, 1.0, 0.0); }
	return s;
}

// Oiled and brushed, and dull where hands have been
Spot gunmetal(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), brushed = rnd(ivec2(c.x / 12, c.y), 3), held = patches(c, 32, 4);
	Spot s = Spot(base * (0.62 + 0.2 * brushed + 0.18 * fine + 0.1 * fines) * mix(1.08, 0.78, smoothstep(0.35, 0.65, held)), 0.45 + 0.2 * brushed + 0.1 * fine, 0.62 + 0.24 * brushed + 0.35 * smoothstep(0.45, 0.65, held), 0.0);
	if (fines > 0.975) { s.tint *= 0.6; }
	if (rnd(ivec2((c.x + c.y * 3) / 20, c.y), 6) > 0.965) { s.tint *= 1.4; }
	return s;
}

// --- THE BOWELS (bowels.gd). In all three `metal` says how much of a vein is there, and paint.gd sends the beat of the heart along the veins ---

// 1 in the middle of a vein, 0 beside: a crooked line where a hill is just half as high
float vein(ivec2 c, int far, float wide_, int s) {
	vec2 q = vec2(c) + 7.0 * vec2(hills(vec2(c), 16, s + 3) - 0.5, hills(vec2(c), 16, s + 4) - 0.5);
	return 1.0 - smoothstep(wide_ * 0.45, wide_, abs(hills(q, far, s) * 0.8 + hills(q, far / 2, s + 1) * 0.2 - 0.5));
}
vec3 vessel(ivec2 c) { return mix(vec3(0.2, 0.15, 0.25), vec3(0.29, 0.2, 0.31), grain(c, 2, 31)); }
vec3 fat(ivec2 c) { return mix(vec3(0.42, 0.35, 0.22), vec3(0.52, 0.45, 0.3), grain(c, 3, 32)) * (0.85 + 0.2 * grain(c, 1, 33)); }

// Underfoot: wet folds that wind like a brain, fat in patches, and veins under the skin
Spot skin(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	vec2 q = vec2(c) + 18.0 * vec2(hills(vec2(c), 32, 3) - 0.5, hills(vec2(c), 32, 4) - 0.5);
	float one = abs(hills(q, 32, 5) * 0.8 + hills(q, 16, 6) * 0.2 - 0.5), two = abs(hills(q, 64, 7) - 0.5);
	float furrow = min(one * 1.5, two * 2.6 + 0.04), high = smoothstep(0.0, 0.15, furrow), lie = patches(c, 128, 9);
	Spot s = Spot(mix(line * 1.3, base, high) * (0.9 + 0.12 * fine + 0.05 * fines) * mix(vec3(1.09, 0.98, 0.93), vec3(0.9, 0.96, 1.05), lie), 0.16 + 0.62 * high + 0.05 * fine, 0.3 - 0.1 * high + 0.18 * fine, 0.0);
	s.tint *= 1.0 + 0.16 * smoothstep(0.2, 0.42, furrow);
	if (patches(c + 90, 64, 12) + 0.05 * fine > 0.7) { s = Spot(mix(fat(c), s.tint, 0.35), 0.62 + 0.2 * grain(c, 3, 13), 0.4, 0.0); }
	if (fines > 0.988) { s.tint *= 0.66; s.high -= 0.1; } // pores
	float big = vein(c, 128, 0.02, 15), small = vein(c, 64, 0.022, 21) * step(0.5, hills(vec2(c), 128, 25));
	s.metal = max(big, small * 0.8);
	s.tint = mix(s.tint, vessel(c), 0.75 * s.metal);
	s.high = min(s.high + 0.2 * big, 1.0);
	return s;
}

// The walls: muscle that runs up in soft strands, folds between the muscles, and pale tendons
Spot sinew(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2);
	vec2 q = vec2(c) + vec2(34.0 * (hills(vec2(c), 64, 3) - 0.5), 14.0 * (hills(vec2(c), 64, 4) - 0.5)), up = vec2(q.x, float(c.y) * 0.125);
	float strand = hills(up, 4, 5) * 0.6 + hills(up, 8, 6) * 0.4, furrow = abs(hills(vec2(q.x, q.y * 0.5), 32, 7) * 0.85 + hills(q, 16, 8) * 0.15 - 0.5), high = smoothstep(0.0, 0.1, furrow);
	Spot s = Spot(mix(line * vec3(1.1, 0.8, 0.82), base, high) * (0.78 + 0.34 * strand + 0.06 * fine + 0.05 * fines) * mix(vec3(1.07, 0.97, 0.94), vec3(0.93, 0.98, 1.04), hills(vec2(c), 64, 9)), 0.15 + 0.4 * high + 0.35 * strand, 0.36 + 0.16 * fine, 0.0);
	if (strand > 0.72 && high > 0.6) { s.tint = mix(s.tint, base * vec3(1.55, 1.45, 1.25), 0.7); s.high += 0.1; } // a tendon
	if (patches(c + 60, 64, 12) > 0.71) { s = Spot(mix(s.tint, base * vec3(1.4, 1.25, 0.9), 0.6) * (0.85 + 0.2 * grain(c, 3, 13)), 0.6 + 0.2 * grain(c, 3, 14), 0.4, 0.0); }
	float v = max(vein(c, 128, 0.024, 15), vein(c, 32, 0.03, 21) * step(0.55, hills(vec2(c), 64, 25)) * 0.8);
	s.tint = mix(s.tint, vessel(c), v);
	s.high = min(s.high + 0.25 * v, 1.0);
	s.metal = v;
	return s;
}

// Organs, gums, lids: smooth and wet, with fine veins
Spot gut(ivec2 c, vec3 base, vec3 line) {
	float fine = grain(c, 2, 1), fines = grain(c, 1, 2), lump = hills(vec2(c), 16, 3);
	Spot s = Spot(base * (0.74 + 0.22 * lump + 0.12 * fine + 0.08 * fines) * mix(vec3(1.08, 0.97, 0.94), vec3(0.92, 0.98, 1.04), hills(vec2(c), 64, 5)), 0.35 + 0.5 * lump, 0.24 + 0.2 * fine, 0.0);
	if (fines > 0.985) { s.tint *= 0.75; }
	s.metal = vein(c, 32, 0.035, 9) * 0.85;
	s.tint = mix(s.tint, vessel(c), s.metal);
	return s;
}

Spot at(int kind, ivec2 c, vec3 base, vec3 line) {
	Spot s = Spot(vec3(0.0), 0.5, 1.0, 0.0);
	switch (kind) {
		case 0: s = flags(c, base, line); break;
		case 1: s = poured(c, base, line); break;
		case 2: s = setts(c, base, line); break;
		case 3: s = mats(c, base, line); break;
		case 4: s = carpet(c, base, line); break;
		case 5: s = tiles(c, base, line); break;
		case 6: s = firebrick(c, base, line); break;
		case 7: s = marble(c, base, line); break;
		case 8: s = dancefloor(c, base, line); break;
		case 9: s = earth(c, base, line); break;
		case 10: s = clay(c, base, line); break;
		case 11: s = plates(c, base, line); break;
		case 12: s = asphalt(c, base, line); break;
		case 13: s = boards(c, base, line); break;
		case 14: s = ashlar(c, base, line); break;
		case 15: s = brick(c, base, line); break;
		case 16: s = planks(c, base, line); break;
		case 17: s = rock(c, base, line); break;
		case 18: s = worn(c, base, line); break;
		case 19: s = steel(c, base, line); break;
		case 20: s = timber(c, base, line); break;
		case 21: s = leaves(c, base, line); break;
		case 22: s = plaster(c, base, line); break;
		case 23: s = tiled(c, base, line); break;
		case 24: s = boiler(c, base, line); break;
		case 26: s = skin(c, base, line); break;
		case 27: s = sinew(c, base, line); break;
		case 28: s = gut(c, base, line); break;
		default: s = gunmetal(c, base, line); break;
	}
	return s;
}

// No piece lies quite level, so each catches the lamps differently: whole pieces, and every block of a piece a little
vec2 lean(int kind, ivec2 c) {
	int id = 0;
	switch (kind) {
		case 0: id = slabs(c, 11).id; break;
		case 1: case 3: case 11: id = rows(c, 128, kind == 3 ? 16 : 64, 64).id; break;
		case 2: id = rows(c, 16, 16, 8).id; break;
		case 5: id = rows(c, 16, 16, 0).id; break;
		case 6: case 15: id = rows(c, 16, 8, 8).id; break;
		case 7: case 8: id = rows(c, 32, 32, 0).id; break;
		case 10: id = down(c, 16).x + down(c, 16).y * 1024; break;
		case 13: id = rows(c, 128, 8, 40).id; break;
		case 14: id = rows(c, 32, 16, 16).id; break;
		case 23: id = down(c, 16).x + down(c, 16).y * 1024; break;
		case 24: id = rows(c, 64, 32, 32).id; break;
	}
	return (vec2(of(id, 60), of(id, 61)) - 0.5) * (id == 0 ? 0.0 : 0.085) + (vec2(grain(c, 2, 62), grain(c, 2, 63)) - 0.5) * (kind == 5 || kind == 8 || kind == 13 ? 0.15 : 0.045); // on what shines, or a lamp is a smooth round spot in the shine
}
"""
