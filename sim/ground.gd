class_name Ground extends RefCounted
## The place a match happens in, as numbers only: heights, what is solid, what
## hides you, where you can dig, where there is water. Every map supplies one.
## No rendering in here, so a server and a phone work out the same place.
## x runs to the right and p = -z runs "up" the map.

class Rock:
	var pos: Vector3
	var r: float       # collision radius
	var h: float
	var kind: int
	var yaw: float
	var cover: bool    # big enough that hawks cannot dive beside it
	var low := false   # one to leap over
	## How far out its side is in this direction from its middle, at body height.
	func edge(dx: float, dz: float) -> float:
		if kind < 0: return r
		var u := fposmod(atan2(dx * sin(yaw) + dz * cos(yaw), dx * cos(yaw) - dz * sin(yaw)) / TAU, 1.0) * RockShape.N; var i := int(u) % RockShape.N; var E: Array = RockShape.EDGE[kind]
		return r * lerpf(E[i], E[(i + 1) % RockShape.N], u - floorf(u)) * .95

## A fallen trunk: leap it or go round.
class Trunk:
	var pos: Vector3
	var dir: Vector2     # along the trunk, in x and p
	var half: float
	var h := 0.55

## A slab: nothing overhead can see under it.
class Roof:
	var pos: Vector3     # middle of its underside
	var yaw: float
	var round := 0.0     # radius, when it is a disc rather than a slab
	var long := LONG
	var deep := DEEP
	const LONG := 3.9
	const DEEP := 2.7

## A straight-sided thing: wall, planter, table leg. Turned by yaw about its middle.
class Block:
	var pos: Vector3     # middle of its foot
	var half: Vector2    # half its width and depth
	var h: float
	var yaw := 0.0
	var on := true       # off once it has been moved or has fallen

var roofs: Array[Roof] = []
var rocks: Array[Rock] = []
var trunks: Array[Trunk] = []
var blocks: Array[Block] = []
var buckets: Dictionary = {}
var block_buckets: Dictionary = {}
var heights := PackedFloat32Array()
# The height grid
var nx := 0; var np := 0; var cell := .8; var gx := 0.0; var gp := 0.0
var bare := false             # some of the ground here is smooth: see lumps()
var to_sun := Vector3(0.40923, 0.35837, -0.83907)

func grid(x0: float, p0: float, w: float, d: float, step: float, f: Callable) -> void:
	gx = x0; gp = p0; cell = step; nx = int(w / step) + 1; np = int(d / step) + 1; heights.resize(nx * np)
	for j in np: for i in nx: heights[j * nx + i] = f.call(x0 + i * step, p0 + j * step)

func height(x: float, z: float) -> float:
	var fx := clampf((x - gx) / cell, 0.0, nx - 1.001); var fp := clampf((-z - gp) / cell, 0.0, np - 1.001)
	var i := int(fx); var j := int(fp); var u := fx - i; var v := fp - j; var k := j * nx + i
	return lerpf(lerpf(heights[k], heights[k + 1], u), lerpf(heights[k + nx], heights[k + nx + 1], u), v)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - .5, z) - height(x + .5, z), 1.0, height(x, z - .5) - height(x, z + .5)).normalized()

# What a map says about itself. The defaults are a dry, open, bottomless plain --
func sandy(_x: float, _z: float) -> bool: return false                # can you dig here?
func fence(q: Vector3) -> Vector3: return q                          # the edge of the map
func reach(_p: float) -> float: return 60.0                          # middle to edge, sideways
func ends() -> Vector2: return Vector2(-60, 60)                      # least and most p a bird may fly to
func has_sea(_x: float, _p: float) -> bool: return false
func sea(_x: float, _z: float, _t: float) -> float: return -99.0     # the surface
func roller(_x: float, _p: float, _t: float) -> float: return 1e3    # to the nearest breaker, behind it is positive
func rough(_p: float) -> float: return 0.0                           # how hard breakers hit, 0 to 1
func firm(_p: float) -> bool: return true                            # ground that jumps when something slams into it
func too_wet(_p: float) -> bool: return false                        # a snake will not follow here
func bulge(_q: Vector3) -> float: return 0.0      # how far what is drawn of a block stands out from it, for the lens
func ceiling(_x: float, _z: float) -> float: return 1e6           # as high as the lens may be here
func deadly(_x: float, _z: float) -> bool: return false              # off the edge, or into the fire
func lumps(_x: float, _z: float) -> float: return 1.0                # how uneven the ground looks, 0 for paving
func cave(_i: int) -> Burrow: return null                            # somewhere to be under the ground
func cave_at(_p: Vector3) -> int: return -1                          # which of them this place is in
func perch() -> Vector3: return Vector3(0, 0, 12)                    # where a hawk somebody flies starts out

const NONE := []
const STEP := .30              # a lizard walks up anything lower
static func _cell(p: float, x: float) -> int: return int(floorf(p / 8.0) + 8.0) * 64 + clampi(int(floorf(x / 8.0)) + 32, 1, 62)
## Every rock within reach of here, and some that are not.
func rocks_near(p: float, x: float) -> Array: return buckets.get(_cell(p, x), NONE)

func add_rock(x: float, p: float, r: float, h: float, kind := 0, yaw := 0.0) -> Rock:
	var k := Rock.new(); k.r = r; k.h = h; k.low = h < .5; k.kind = kind; k.yaw = yaw; k.cover = r > 1.45 and h > .9; k.pos = Vector3(x, height(x, -p) - r * .18, -p); rocks.append(k)
	var b := _cell(p, x)
	for j in [-64, 0, 64]: for i in [-1, 0, 1]: buckets.get_or_add(b + j + i, []).append(k)
	return k

func add_block(x: float, p: float, half: Vector2, h: float, yaw := 0.0) -> Block:
	var k := Block.new(); k.pos = Vector3(x, height(x, -p), -p); k.half = half; k.h = h; k.yaw = yaw; blocks.append(k); index_block(k); return k

func index_block(k: Block) -> void:
	var R := k.half.length() + 2.0; var seen := {}
	for j in range(int(-R / 4) - 1, int(R / 4) + 2): for i in range(int(-R / 4) - 1, int(R / 4) + 2): seen[_cell(-k.pos.z + j * 4.0, k.pos.x + i * 4.0)] = true
	for c in seen: block_buckets.get_or_add(c, []).append(k)

func add_roof(x: float, y: float, p: float, yaw := 0.0, round_ := 0.0, long := Roof.LONG, deep := Roof.DEEP) -> Roof:
	var q := Roof.new(); q.pos = Vector3(x, y, -p); q.yaw = yaw; q.round = round_; q.long = long; q.deep = deep; roofs.append(q); return q

func blocks_near(p: float, x: float) -> Array: return block_buckets.get(_cell(p, x), NONE)

## Moves a body of this radius clear of straight-sided things. Tops can be stood on.
func shove(q: Vector3, pad: float) -> Vector3:
	for k: Block in blocks_near(-q.z, q.x):
		if not k.on or q.y > k.pos.y + k.h - STEP or q.y < k.pos.y - 3.0: continue
		var d := Vector2(q.x - k.pos.x, k.pos.z - q.z).rotated(-k.yaw); var gap := d.abs() - k.half - Vector2(pad, pad)
		if gap.x >= 0 or gap.y >= 0: continue
		if gap.x > gap.y: d.x = signf(d.x if d.x else 1.0) * (k.half.x + pad)
		else: d.y = signf(d.y if d.y else 1.0) * (k.half.y + pad)
		d = d.rotated(k.yaw); q.x = k.pos.x + d.x; q.z = k.pos.z - d.y
	return q

## Where a round thing of this size has to go to be out of whatever it is in. For looks: it
## lets things rest on top of rocks as well as against them.
func push(q: Vector3, pad: float) -> Vector3:
	var o := q
	for k: Rock in rocks_near(-q.z, q.x):
		var dx := o.x - k.pos.x; var dz := o.z - k.pos.z; var R := k.r * 1.25 + pad; var dd := dx * dx + dz * dz
		if dd > R * R or o.y > k.pos.y + k.h * 1.1 + pad: continue
		var e := k.edge(dx, dz) + pad; var H := k.h + pad; var v := Vector3(dx / e, maxf(o.y - k.pos.y, 0.0) / H, dz / e); var l := v.length()
		if l < 1.0 and l > .001: v /= l; o = Vector3(k.pos.x + v.x * e, k.pos.y + v.y * H, k.pos.z + v.z * e)
	if blocks:
		for k: Block in blocks_near(-q.z, q.x):
			if not k.on or o.y > k.pos.y + k.h + pad or o.y < k.pos.y - 3.0: continue
			var d := Vector2(o.x - k.pos.x, k.pos.z - o.z).rotated(-k.yaw); var gap := d.abs() - k.half - Vector2(pad, pad)
			if gap.x >= 0 or gap.y >= 0: continue
			if o.y - (k.pos.y + k.h + pad) > maxf(gap.x, gap.y): o.y = k.pos.y + k.h + pad; continue
			if gap.x > gap.y: d.x = signf(d.x if d.x else 1.0) * (k.half.x + pad)
			else: d.y = signf(d.y if d.y else 1.0) * (k.half.y + pad)
			d = d.rotated(k.yaw); o.x = k.pos.x + d.x; o.z = k.pos.z - d.y
	return o

## The top of whatever block is under these feet, or nothing.
func top(q: Vector3) -> float:
	var o := -99.0
	for k: Block in blocks_near(-q.z, q.x):
		if not k.on or q.y < k.pos.y + k.h - .5: continue
		var d := Vector2(q.x - k.pos.x, k.pos.z - q.z).rotated(-k.yaw).abs()
		if d.x < k.half.x + .1 and d.y < k.half.y + .1: o = maxf(o, k.pos.y + k.h)
	return o

func in_block(q: Vector3, pad: float) -> bool:
	for k: Block in blocks_near(-q.z, q.x):
		if not k.on or q.y > k.pos.y + k.h + pad: continue
		var d := Vector2(q.x - k.pos.x, k.pos.z - q.z).rotated(-k.yaw).abs()
		if d.x < k.half.x + pad and d.y < k.half.y + pad: return true
	return false

## Can something at a see something at b? Rocks and blocks stand in the way, and slabs overhead.
func sight(a: Vector3, b: Vector3) -> bool:
	var dx := b.x - a.x; var dz := b.z - a.z; var l := sqrt(dx * dx + dz * dz)
	for q in roofs:
		if a.y <= q.pos.y or b.y >= q.pos.y or absf(q.pos.z - b.z) > 30.0: continue
		var t := (a.y - q.pos.y) / (a.y - b.y)
		if _under(q, a.x + dx * t, a.z + dz * t, 0.0): return false
	if l < .5: return true
	var n := int(l / 7.0) + 1; var ux := dx / l; var uz := dz / l
	for i in n + 1:
		var s := l * i / n; var y := lerpf(a.y, b.y, float(i) / n)
		for k: Rock in rocks_near(-(a.z + uz * s), a.x + ux * s):
			if k.r < .7 or k.low: continue
			var kx := k.pos.x - a.x; var kz := k.pos.z - a.z; var u := kx * ux + kz * uz
			if u < .2 or u > l - .2 or absf(kx * uz - kz * ux) > k.r * .85: continue
			if lerpf(a.y, b.y, u / l) < k.pos.y + k.h * 1.1: return false
	if blocks:
		var m := int(l / 1.2) + 1
		for i in range(1, m):
			var q := a.lerp(b, i / float(m))
			if in_block(q, 0.0) or q.y < height(q.x, q.z) - .1: return false
	return true

static func _under(q: Roof, x: float, z: float, pad: float) -> bool:
	if q.round > 0: return Vector2(x - q.pos.x, z - q.pos.z).length() < q.round + pad
	var d := Vector2(x - q.pos.x, q.pos.z - z).rotated(-q.yaw); return absf(d.x) < q.long + pad and absf(d.y) < q.deep + pad

func roofed(pos: Vector3) -> bool: return roofs.any(func(q): return pos.y < q.pos.y and _under(q, pos.x, pos.z, .15))

func trunk_hit(_pos: Vector3, _pad: float) -> Vector3: return Vector3.ZERO

func in_cover(pos: Vector3) -> bool:
	if roofed(pos): return true
	for k: Rock in rocks_near(-pos.z, pos.x):
		if k.cover and Vector2(k.pos.x - pos.x, k.pos.z - pos.z).length() < k.r + 1.25: return true
	return blocks and blocks_near(-pos.z, pos.x).any(func(k): return k.on and k.h > 1.0 and Vector2(maxf(0, absf(Vector2(pos.x - k.pos.x, k.pos.z - pos.z).rotated(-k.yaw).x) - k.half.x), maxf(0, absf(Vector2(pos.x - k.pos.x, k.pos.z - pos.z).rotated(-k.yaw).y) - k.half.y)).length() < 1.1)
