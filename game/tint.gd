extends RefCounted
# What the dead are coloured with. Every colour also says what the colour is a colour of, in the alpha, which nothing blends by: skin, something
# wet, bone, something that glows without light, or anything else. So never multiply a colour by a number (`dim` does the job), or the colour turns into
# something else.

const DRY := 1.0 # cloth, leather, hair, stone, iron
const SKIN := 0.75
const WET := 0.5
const BONE := 0.25
const GLOWS := 0.1

const BLACK := Color(0.045, 0.02, 0.022, DRY)
const DEEP := Color(0.2, 0.03, 0.04, WET) # nobody sees this colour until the body is shot open, and then `inside` in gore.gd says what's there
const LIVOR := Color(0.33, 0.19, 0.29) # where the blood sank to, on the side the dead lay on
const HOLLOW := Color(0.12, 0.07, 0.12)
const ACID := Color(0.2, 0.95, 0.03, GLOWS) # so green that no film makes the acid look any other colour
const LIPS := Color(0.24, 0.27, 0.36)
const BRUISES := [Color(0.31, 0.17, 0.33), Color(0.2, 0.2, 0.33), Color(0.36, 0.2, 0.2), Color(0.24, 0.25, 0.2)]

static func dry(hex: String) -> Color:
	return Color(hex, DRY)

static func wet(hex: String) -> Color:
	return Color(hex, WET)

static func bone(hex: String) -> Color:
	return Color(hex, BONE)

static func dim(c: Color, much: float) -> Color:
	return Color(c.r * much, c.g * much, c.b * much, c.a)

# What the bosses' colours are the colour of, which nobody wrote down.
static func guess(c: Color) -> float:
	var light := c.get_luminance()
	return WET if c.r > c.g * 2.1 and c.r > 0.09 else DRY if light < 0.19 else BONE if light > 0.52 else SKIN

# And what a zombie wears: bone, or anything else.
static func of_thing(c: Color) -> Color:
	return Color(c, BONE if c.get_luminance() > 0.42 and c.r > c.b * 1.2 else DRY)

# Smooth lumps that are the same everywhere, for bruises and stains.
static func lump(p: Vector3, salt: float) -> float:
	return sin(p.x * 3.1 + salt) * sin(p.y * 3.7 + salt * 1.7 + 1) * sin(p.z * 3.3 + salt * 0.6 + 2)

# Dead skin. p: where on that part, -1 to 1 each way.
static func flesh(p: Vector3, s: Dictionary, salt := 0.0) -> Color:
	var skin: Color = s.skin
	var from: float = s.salt
	from += salt
	var lay: Vector3 = s.lay
	var sunk := p.dot(lay) + sin(p.x * 5 + from) * sin(p.y * 4.3 + from * 1.7) * 0.22
	skin = skin.lerp(LIVOR, smoothstep(0.3, 0.7, sunk) * 0.68)
	var l := lump(p * 1.55, from)
	skin = skin.lerp(s.bruise, smoothstep(0.2, 0.55, l) * 0.62)
	skin = skin.lerp(Color(0.5, 0.45, 0.25), smoothstep(0.3, 0.7, -l) * 0.36) # an old one
	return Color(skin, SKIN)
