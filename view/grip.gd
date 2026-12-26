class_name Grip extends RefCounted
## Where one animal holds another. A gripped lizard plays the 'held' clip, whose
## ribs never move, so talons, coils and the dents they press all come from the
## same few numbers. Keep in step with shaders/grip.gdshaderinc and hawk.py.
const HELD := 51.0           # first frame of the clip, 14 long
const NONE := 1.0            # instance colour alpha: 1 none, 2..3 talons, 4..5 coils, 6..7 jaws
const AXIS := .081           # height of the rib axis, in lizard lengths
const MID := -.155           # the middle of the ribs
const HAWK := 2.25 / 1.95    # hawk length to lizard length when it carries one
const IN := .030             # coils close to this radius
const A_END := 13.4          # radians of coil, from the nape to where it leaves
const HEAD := .24            # metres of head and neck lying along the nape
static var now := 0.0        # same clock as sim_time in the shaders
static var _t: PackedVector2Array      # by .02 m of snake: angle, z

static func pulse() -> float: return pow(.5 + .5 * sin(now * 4.2), 2.0)
static func frame(t: float) -> float: return HELD + fposmod(t * 11.0, 14.0)

## The lizard in a hawk's feet, given where the hawk is.
static func talons(hawk: Transform3D) -> Transform3D:
	return hawk * Transform3D(Basis().scaled(Vector3.ONE / HAWK), Vector3(0, -.3693, .116))

## A lizard lifted on the coils under it: c is the ground below, roll in radians.
static func coiled(c: Vector3, yaw: float, up: Vector3, roll: float, size: float) -> Transform3D:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); f = (f - up * f.dot(up)).normalized(); var u := up.rotated(f, roll)
	var b := Basis(f.cross(u), u, -f).scaled(Vector3.ONE * size)
	return Transform3D(b, c + up * (IN + .066) * size - b * Vector3(0, AXIS, MID))

static func z_at(a: float) -> float: return lerpf(-.285, -.205, smoothstep(0.0, PI, a)) if a < PI else -.205 + (a - PI) * .01027
static func thick(a: float) -> float: return lerpf(.0225, .0318, clampf(a / 11.0, 0, 1))

static func _table() -> void:
	var a := 0.0; var s := 0.0
	while a < A_END:
		_t.append(Vector2(a, z_at(a))); var r := IN + thick(a) - .002
		var step := .02 / 1.95; var dz := (z_at(a + .01) - z_at(a)) / .01; a += step / sqrt(r * r + dz * dz); s += .02

## Metres of snake used up by the coils.
static func length() -> float:
	if _t.is_empty(): _table()
	return HEAD + _t.size() * .02

## The middle of a snake's body s metres behind its snout, in the lizard's own space.
static func coil(s: float) -> Vector3:
	if _t.is_empty(): _table()
	var a := 0.0; var z := -.285; var r := IN + .0225
	if s < HEAD:
		var u := 1.0 - s / HEAD; z = -.285 - (HEAD - s) / 1.95; r += .006 * sin(u * PI) - .015 * u * u
	else:
		var k := minf((s - HEAD) / .02, _t.size() - 1.001); var q := _t[int(k)].lerp(_t[int(k) + 1], k - int(k)); a = q.x; z = q.y; r = IN + thick(a)
	r = r * 1.018 - .004 * pulse()
	return Vector3(sin(a) * r, axis(z) + cos(a) * r, z)

## The spine bends up toward the neck.
static func axis(z: float) -> float:
	var s := (z + .47) * 345.0
	return .080 + .010 * clampf((110 - s) / 40, 0, 1) + .018 * clampf((70 - s) / 25, 0, 1) + .010 * clampf((45 - s) / 25, 0, 1)
