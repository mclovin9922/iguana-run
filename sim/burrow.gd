class_name Burrow extends RefCounted
## A burrow under the sand, as numbers: a short open trench, a tunnel one lizard wide
## going down, and a round room at the end. Places inside are told as s, metres in from
## the mouth, and l, metres to the right of the middle line.
const TRENCH := 1.65             # open to the sky this far in
const LENGTH := 6.6              # of the tunnel, mouth to room
const HALF := .60                # of its width
const TALL := 1.05
const ROOM := 2.7                # radius
const MIDDLE := LENGTH + ROOM - .35
const DEEP := 3.4
const PILE := MIDDLE + .35       # the stash lies past here

var mouth := Vector3.ZERO
var dir := Vector3.FORWARD       # the way in, level
var right := Vector3.RIGHT
var surface: Callable            # (x, z) -> height of the sand above

func _init(at_: Vector3, dir_: Vector3, surface_: Callable) -> void: mouth = at_; dir = dir_; right = Vector3(-dir_.z, 0, dir_.x); surface = surface_

func local(p: Vector3) -> Vector2: var d := p - mouth; return Vector2(d.x * dir.x + d.z * dir.z, d.x * right.x + d.z * right.z)
static func sink(s: float) -> float: var t := clampf(s / LENGTH, 0, 1); return DEEP * lerpf(t, t * t * (3.0 - 2.0 * t), .45)
func floor_at(s: float) -> float: return mouth.y - sink(s)
func at(s: float, l := 0.0) -> Vector3: var p := mouth + dir * s + right * l; p.y = floor_at(s) if s > 0 else surface.call(p.x, p.z); return p
## Straight up from the floor here.
func up(s: float) -> Vector3: var k := (sink(s + .3) - sink(s - .3)) / .6; return (Vector3.UP + dir * k).normalized() if s > .2 else Vector3.UP
## How high the roof is over the floor.
static func roof(s: float, l: float) -> float:
	var q := Vector2(s - MIDDLE, l).length() / ROOM; var t := TALL - .22 * pow(absf(l) / HALF, 2.0) if absf(l) <= HALF + .001 and s < MIDDLE else 0.0
	return maxf(t, .55 + 1.45 * sqrt(1.0 - q * q)) if q < 1.0 else t
static func inside(s: float, l: float, pad := 0.0) -> bool: return s > 0 and s < MIDDLE and absf(l) <= HALF - pad or Vector2(s - MIDDLE, l).length() <= ROOM - pad
## The nearest place inside with this much room round it.
static func hold(q: Vector2, pad: float) -> Vector2:
	if inside(q.x, q.y, pad): return q
	var a := Vector2(clampf(q.x, -9.0, MIDDLE), clampf(q.y, pad - HALF, HALF - pad)); var m := Vector2(MIDDLE, 0); var b := m + (q - m).limit_length(ROOM - pad)
	return a if a.distance_squared_to(q) < b.distance_squared_to(q) else b
## The same for a point in the air: off the walls, the floor and the roof.
func hold_air(p: Vector3, pad: float) -> Vector3:
	var q := local(p)
	if q.x < 0.0: return p
	var h := hold(q, pad); var o := at(h.x, h.y); var lo := o.y + pad; o.y = maxf(p.y, lo)
	if h.x > TRENCH: o.y = minf(o.y, lo - pad + maxf(roof(h.x, h.y) - pad, pad + .02))
	return o
## Within the hole or under the sand.
func holds(p: Vector3) -> bool: var q := local(p); return p.y < mouth.y - .02 and inside(q.x, q.y, -.25) and (q.x > .15)
## Over the open part, or near enough to be in the way of anyone using it.
func over(p: Vector3, pad := 0.0) -> bool: var q := local(p); return q.x > -pad and q.x < TRENCH + pad * .4 and absf(q.y) < HALF + pad
