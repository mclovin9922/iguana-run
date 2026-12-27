class_name Course extends RefCounted
## The level: terrain heights, rocks and waves. No rendering in here, so a
## headless server and the client compute exactly the same world from a seed.
## Progress `p` runs from the nests (0) to the feeding rock, and world z = -p.

const OPEN := 206.0      # the gullies end and the hunter's open ground begins
const LAVA := 340.0      # beach turns to jagged lava
const SHORE := 372.0     # last dry step
const ISLE_A := 422.0
const ISLE_B := 482.0
const ROCK := 532.0      # out of the water: the climb begins
const SUMMIT := 688.0    # the climb levels off into green pasture
const FINISH := 716.0    # the stone arch
const TO_SUN := Vector3(0.40923, 0.35837, -0.83907)
const SUN_FALLS := Vector2(-0.40923 / 0.35837, 0.83907 / 0.35837)      # how far a shadow lands, x and z, for each metre up
const WALLS := [92.0, 140.0, 186.0, 590.0, 640.0]   # boulder walls with a few gaps
const SURGE_GAP := 58.0
const SURGE_SPEED := 9.0

const CELL := 0.8
const X0 := -116.0
const P0 := -48.0
const NX := 291
const NP := 1101

class Rock:
	var pos: Vector3
	var r: float       # collision radius
	var h: float
	var kind: int
	var yaw: float
	var cover: bool    # big enough that hawks cannot dive beside it
	var low := false   # one to leap over

## A fallen trunk: leap it or go round.
class Trunk:
	var pos: Vector3
	var dir: Vector2     # along the trunk, in x and p
	var half: float
	var h := 0.55

## A slab on two boulders: nothing overhead can see under it.
class Roof:
	var pos: Vector3     # middle of its underside
	var yaw: float
	const LONG := 3.9
	const DEEP := 2.7

class Cliff:
	var kind: int
	var at: Vector3      # foremost point of its foot
	var yaw: float
	var scale: Vector3

## A narrow cut across the beach, to leap or to climb through.
class Trench:
	var x: float; var p: float
	var dir: Vector2     # along it, in x and p
	var half: float

var roofs: Array[Roof] = []
var cliffs: Array[Cliff] = []
var trenches: Array[Trench] = []
var ledges: Array[Vector2] = []   # x and p of shelves through the walls
var side_l := PackedFloat32Array()     # where the cliff face stops a body, per row of the grid
var side_r := PackedFloat32Array()
var rear := PackedFloat32Array()       # and behind the nests, per column
var rocks: Array[Rock] = []
var trunks: Array[Trunk] = []
var gaps: Array = []              # per wall, each way through: [x, half its width, 0 clear, 1 ledge, 2 low rocks]
var vents: Array[Vector3] = []    # blowholes on the climb
var stands: Array[Vector3] = []   # clifftops the hunter shoots from
var buckets: Dictionary = {}
var heights := PackedFloat32Array()
var dens: Array[Vector3] = []     # moray holes
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()

func _init(seed_: int) -> void:
	_n1.seed = seed_; _n1.frequency = 0.03; _n1.fractal_octaves = 3
	_n2.seed = seed_ + 7; _n2.frequency = 0.11; _n2.fractal_octaves = 3
	_n2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	heights.resize(NX * NP)
	for j in NP:
		for i in NX:
			heights[j * NX + i] = _raw(X0 + i * CELL, P0 + j * CELL)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 99
	_plan(rng); _cliffs()
	_place_rocks(rng)

## Middle to cliff, at this point of the course.
static func half(p: float) -> float: return lerpf(Tune.HALF_WIDTH, Tune.HALF_WIDTH_CLIMB, smoothstep(SHORE + 6.0, ROCK - 8.0, p))

## -1 left, 0 middle, 1 right
static func side(x: float, p: float) -> int:
	var u := x / half(p); return 1 if u > Tune.SIDE_FROM else -1 if u < -Tune.SIDE_FROM else 0

func sandy(x: float, z: float) -> bool: return -z < LAVA - 12.0 and height(x, z) > .3

func _raw(x: float, p: float) -> float:
	var n := _n1.get_noise_2d(x, p)
	var rid := _n2.get_noise_2d(x, p) * 0.5 + 0.5
	# Beach: rises behind the nests, falls toward the sea, with rolling dunes.
	var beach := 1.1 + 6.4 * (1.0 - smoothstep(0.0, LAVA, p)) + n * 1.7
	beach += smoothstep(-4.0, -40.0, p) * 11.0
	var lava := 0.55 + rid * rid * 2.6 + n * 0.5
	var h := lerpf(beach, lava, smoothstep(LAVA - 14.0, LAVA + 6.0, p))
	# Sea floor
	var sea := -6.2 + n * 2.2 + rid * 1.1
	h = lerpf(h, sea, smoothstep(SHORE, SHORE + 7.0, p))
	for c in [ISLE_A, ISLE_B]:
		var d := absf(p - c - _n1.get_noise_2d(x * 1.7, c) * 6.0)
		var top := _n1.get_noise_2d(x * 2.3, c * 3.0) * 6.5 + 0.1 + rid * 1.4
		h = maxf(h, lerpf(minf(top, 1.9), -7.0, smoothstep(2.0, 9.5, d)))
	# The climb goes up in broken steps, then opens onto a plateau
	var c := clampf((p - ROCK - 8.0) / (SUMMIT - ROCK - 8.0), 0.0, 1.0)
	var st := c * 9.0 + n * .5; var tread := (floorf(st) + smoothstep(.55, .95, st - floorf(st))) / 9.0
	var hill := 1.2 + rid * lerpf(1.5, .35, c) + lerpf(c, tread, .55 * (1.0 - smoothstep(.9, 1.0, c))) * 22.0 + n * .6
	h = lerpf(h, hill, smoothstep(ROCK - 6.0, ROCK + 3.0, p))
	# Cliff walls funnel everyone in
	h += smoothstep(0.0, 13.0, absf(x) - half(p) + n * 4.0) * (9.0 + rid * 6.0 + (6.0 if p > SHORE and p < ROCK else 0.0))
	return h

## The openings in each wall, the trenches and the ledges, cut into the ground.
func _plan(rng: RandomNumberGenerator) -> void:
	for w in WALLS:
		var g := []; var H := half(w); var n := 6 if H > 60.0 else 3; var cell := 2.0 * H / n
		for i in n:
			var x := -H + cell * (i + .5) + rng.randf_range(-.24, .24) * cell; g.append([x, 5.4 if side(x, w) < 0 else 3.6, 0])
		if n == 6:      # between the clear ways: a ledge to spring onto, and a row of rocks to clear
			for k in [[1, 1], [4, 1], [0, 2], [2, 2], [3, 2]]:
				var x: float = (g[k[0]][0] + g[k[0] + 1][0]) * .5; g.append([x, 2.6, k[1]])
				if k[1] == 1: ledges.append(Vector2(x, w))
		gaps.append(g)
	for l in ledges: _each(l.x, l.y, 8.0, func(k, x, p):
		var u := absf(x - l.x); var v: float = p - l.y
		heights[k] += Tune.LEDGE_HEIGHT * smoothstep(3.6, 2.8, u) * smoothstep(-5.6, -5.0, v) * (1.0 - smoothstep(1.0, 7.0, v)))
	for i in Tune.TRENCHES:
		var t := Trench.new(); t.p = lerpf(30.0, LAVA - 34.0, (i + rng.randf_range(.2, .8)) / Tune.TRENCHES)
		for w in WALLS: if absf(t.p - w) < 13.0: t.p = w + (15.0 if t.p > w else -15.0)
		var a := rng.randf_range(-.35, .35); t.dir = Vector2(cos(a), sin(a)); t.half = rng.randf_range(10.0, 21.0); t.x = lerpf(-66.0, 66.0, fposmod(i * .382 + .5, 1.0)) + rng.randf_range(-7, 7); trenches.append(t)
		_each(t.x, t.p, t.half + 3.0, func(k, x, p):
			var d := Vector2(x - t.x, p - t.p); var u := absf(d.dot(t.dir)); var v := absf(d.dot(Vector2(-t.dir.y, t.dir.x)))
			heights[k] -= Tune.TRENCH_DEPTH * smoothstep(Tune.TRENCH_WIDTH * .5 + .3, Tune.TRENCH_WIDTH * .5 - .7, v) * smoothstep(t.half, t.half - 4.0, u))

func _each(x: float, p: float, r: float, f: Callable) -> void:
	for j in range(maxi(0, int((p - r - P0) / CELL)), mini(NP, int((p + r - P0) / CELL) + 2)):
		for i in range(maxi(0, int((x - r - X0) / CELL)), mini(NX, int((x + r - X0) / CELL) + 2)): f.call(j * NX + i, X0 + i * CELL, P0 + j * CELL)

## Scanned sea cliffs down both sides and behind the nests, left open round the
## hunter's ledges. Their faces are what stops you, and nothing else does.
func _cliffs() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	for q in [Vector2(103, 292), Vector2(-103, 208), Vector2(55, 604), Vector2(-55, 676)]: stands.append(Vector3(q.x, height(q.x, -q.y) - .3, -q.y))
	side_l.resize(NP); side_r.resize(NP); side_l.fill(1e9); side_r.fill(1e9); rear.resize(NX); rear.fill(1e9)
	var low := PackedFloat32Array(); low.resize(NP * 2); var foot := heights.duplicate()
	for sd in [-1.0, 1.0]:
		var p := -52.0; var i := 0 if sd < 0 else 1; var edge := side_l if sd < 0 else side_r
		while p < 735.0:
			var k := i % 2; i += 1; var s: float = [1.95, 2.75][k] * rng.randf_range(.92, 1.12); var len_: float = CliffShape.BOX[k][1].x * s; var mid := p + len_ * .46
			if _by_stand(sd, mid, len_):      # room for a smaller piece before the ledge?
				k = 1; s = 2.7
				while s > 1.2:
					len_ = CliffShape.BOX[1][1].x * s; mid = p + len_ * .46
					if not _by_stand(sd, mid, len_): break
					s -= .25
				if _by_stand(sd, mid, len_): p += 4.0; continue
			p += len_ * .86
			var y := 1e9
			for q in 13: var pq := mid + len_ * (q / 12.0 - .5); y = minf(y, height(sd * (half(pq) + 1.0), -pq))
			var turn := atan((half(mid + 5.0) - half(mid - 5.0)) / 10.0)
			var c := Cliff.new(); c.kind = k; c.yaw = -sd * PI / 2 - sd * turn + rng.randf_range(-.05, .05); c.scale = Vector3(s, s * rng.randf_range(1.0, 1.25), s)
			c.at = Vector3(sd * (half(mid) + [2.6, 1.2][k]), y - 1.4, -mid); cliffs.append(c)
			for j in NP:
				var pj := P0 + j * CELL; var d := absf(pj - mid) - len_ * .5; low[j * 2 + int(sd > 0)] = maxf(low[j * 2 + int(sd > 0)], smoothstep(1.0, -3.0, d))
				if d < 0.0: var b := clampi(int(((pj - mid) * sd / len_ + .5) * 40.0), 0, 39); edge[j] = minf(edge[j], absf(c.at.x) + (half(pj) - half(mid)) + minf(CliffShape.FACE[k][b] * s, 5.0) - .3)
	for j in NP:       # behind the faces the beach runs on flat, out of sight
		var p := P0 + j * CELL; var H := half(p)
		for i in NX:
			var x := X0 + i * CELL; var a := absf(x) - H; if a < -1.0: continue
			var w := smoothstep(-1.0, 2.0, a) * low[j * 2 + int(x > 0)]
			if w > 0.0: var k := j * NX + i; heights[k] = lerpf(heights[k], minf(foot[k], height(signf(x) * H, -p)) + clampf(a - 7.0, 0, 9.0) * 1.1, w)
	for pass_ in 3:       # weathered, not terraced
		var was := heights.duplicate()
		for j in range(1, NP - 1):
			var H := half(P0 + j * CELL)
			for i in range(1, NX - 1):
				var a := absf(X0 + i * CELL) - H
				if a > 1.5: var k := j * NX + i; heights[k] = was[k] * .4 + (was[k - 1] + was[k + 1] + was[k - NX] + was[k + NX]) * .15
	for sd in 2:       # where no cliff stands, the bank itself is too steep from here
		var edge := side_r if sd else side_l; var g := 1.0 if sd else -1.0
		for j in NP:
			if edge[j] < 1e8: continue
			var p := P0 + j * CELL; var x := half(p) - 4.0; var base := height(g * x, -p)
			while height(g * x, -p) < base + 2.2 and x < half(p) + 12.0: x += .4
			edge[j] = x
		var smooth := edge.duplicate()
		for j in range(1, NP - 1): smooth[j] = minf(edge[j], minf(edge[j - 1], edge[j + 1]) + .5)
		if sd: side_r = smooth
		else: side_l = smooth
	var x := -104.0; var i := 0
	while x < 104.0:
		var k := i % 2; i += 1; var s: float = [1.95, 2.75][k] * rng.randf_range(.92, 1.08); var len_: float = CliffShape.BOX[k][1].x * s; var mid := x + len_ * .46; x += len_ * .86
		var c := Cliff.new(); c.kind = k; c.yaw = PI; c.scale = Vector3(s, s, s); var y := 1e9
		for q in 9: y = minf(y, height(mid + len_ * (q / 8.0 - .5), 13.0))
		c.at = Vector3(mid, y - 1.4, 13.5); cliffs.append(c)
		for n in NX: var xn := X0 + n * CELL; var u := (mid - xn) / len_ + .5; if u >= 0.0 and u < 1.0: rear[n] = minf(rear[n], c.at.z + minf(CliffShape.FACE[k][int(u * 40.0)] * s, 5.0) - .3)

func _by_stand(sd: float, mid: float, len_: float) -> bool: return stands.any(func(q): return signf(q.x) == sd and absf(-q.z - mid) < len_ * .5 + 6.0)

## Keeps a body in front of the rock faces.
func fence(q: Vector3) -> Vector3:
	var j := clampi(roundi((-q.z - P0) / CELL), 0, NP - 1); q.x = clampf(q.x, -side_l[j], side_r[j])
	if q.z > 8.0: q.z = minf(q.z, rear[clampi(roundi((q.x - X0) / CELL), 0, NX - 1)])
	return q

func height(x: float, z: float) -> float:
	var fx := clampf((x - X0) / CELL, 0.0, NX - 1.001)
	var fp := clampf((-z - P0) / CELL, 0.0, NP - 1.001)
	var i := int(fx); var j := int(fp)
	var u := fx - i; var v := fp - j
	var k := j * NX + i
	return lerpf(lerpf(heights[k], heights[k + 1], u), lerpf(heights[k + NX], heights[k + NX + 1], u), v)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - .5, z) - height(x + .5, z), 1.0, height(x, z - .5) - height(x, z + .5)).normalized()

func _place_rocks(rng: RandomNumberGenerator) -> void:
	# Walls of boulders. The pack has to squeeze through the openings, or leap the low ones.
	for n in WALLS.size():
		var w: float = WALLS[n]; var H := half(w); var x := -H - 2.0; var g: Array = gaps[n]
		while x < H + 2.0:
			var rr := rng.randf_range(2.0, 2.9); x += rr * .82
			if g.all(func(q): return absf(q[0] - x) > q[1] + rr * .8): _rock(rng, x, w + rng.randf_range(-1.6, 1.6) + sin(x * .13 + w) * 3.0, rr)
			x += rr * .82
		for q in g: if q[2] == 2: for k in 5: _rock(rng, q[0] + (k - 2) * 1.15, w + rng.randf_range(-.25, .25), rng.randf_range(.72, .86), Tune.LOW_ROCK)
	# Clusters: thick on the right, a scatter in the middle, next to nothing on the left.
	# Sparse everywhere the hunter has his view.
	for z in [[-1, Tune.ROCK_CLUSTERS_LEFT], [0, Tune.ROCK_CLUSTERS_MID], [1, Tune.ROCK_CLUSTERS_RIGHT]]:
		for c in int(z[1]):
			var p := lerpf(20.0, LAVA + 22.0, (c + rng.randf()) / z[1])
			if p > OPEN and p < LAVA - 14.0 and c % 3 == 0: continue
			var x := _in_zone(rng, z[0], p); var big := rng.randf_range(1.6, 3.2)
			_rock(rng, x, p, big)
			for k in rng.randi_range(1, 4):
				var a := rng.randf() * TAU
				_rock(rng, x + cos(a) * big * 1.7, p + sin(a) * big * 1.7, rng.randf_range(0.45, 1.3))
	for c in 46: var p := rng.randf_range(LAVA, SHORE); _rock(rng, rng.randf_range(-half(p), half(p)), p, rng.randf_range(0.7, 2.0))
	for c in [ISLE_A, ISLE_B]:
		for k in 14: _rock(rng, rng.randf_range(-half(c), half(c)), c + rng.randf_range(-5, 5), rng.randf_range(0.8, 2.2))
	for k in 34: var p := rng.randf_range(SHORE + 12.0, ROCK - 12.0); _rock(rng, rng.randf_range(-half(p), half(p)), p, rng.randf_range(0.8, 2.6))
	for k in 30: var p := rng.randf_range(ROCK + 8.0, SUMMIT - 6.0); _rock(rng, rng.randf_range(-half(p), half(p)), p, rng.randf_range(0.6, 2.1))
	for z in [[-1, Tune.OVERHANGS_LEFT], [0, Tune.OVERHANGS_MID], [1, Tune.OVERHANGS_RIGHT]]:
		for c in int(z[1]):
			var p := lerpf(34.0, LAVA - 30.0, (c + rng.randf_range(.25, .75)) / z[1])
			for w in WALLS: if absf(p - w) < 13.0: p = w + (15.0 if p > w else -15.0)
			for tries in 30:
				var x := _in_zone(rng, z[0], p); var at := Vector3(x, 0, -p)
				if rocks_near(p, x).any(func(q): return Vector2(q.pos.x - x, q.pos.z + p).length() < q.r + 5.5) or trenches.any(func(t): return absf(t.p - p) < 7.0 and absf(t.x - x) < t.half + 5.0): continue
				var o := Roof.new(); o.yaw = rng.randf_range(-.3, .3); at.y = height(x, -p) + 1.75; o.pos = at; roofs.append(o)
				for sd in [-1.0, 1.0]: _rock(rng, x + cos(o.yaw) * sd * 3.5, p + sin(o.yaw) * sd * 3.5, 1.25, 2.1)
				break
	for k in Tune.TRUNKS_BEACH + 6:
		var t := Trunk.new(); var p := rng.randf_range(32.0, LAVA - 12.0) if k < Tune.TRUNKS_BEACH else rng.randf_range(ROCK + 22.0, SUMMIT - 14.0)
		var a := rng.randf_range(-.45, .45); t.dir = Vector2(cos(a), sin(a)); t.half = rng.randf_range(3.2, 6.0); var x := rng.randf_range(-half(p) + 10.0, half(p) - 10.0)
		if _by_wall(p, 11.0) or side(x, p) < 0 and k % 3 or roofs.any(func(q): return absf(-q.pos.z - p) < 7.0 and absf(q.pos.x - x) < 11.0) or trenches.any(func(q): return absf(q.p - p) < 6.0 and absf(q.x - x) < q.half + 4.0): continue
		t.pos = Vector3(x, height(x, -p), -p); trunks.append(t)
	for k in 9:
		var p := ROCK + 14.0 + k * 5.0; var x := rng.randf_range(-34, 34); vents.append(Vector3(x, height(x, -p), -p))
	for k in 30:
		var p: float = [ISLE_A, ISLE_B, SHORE + 6.0, ROCK - 6.0][k % 4] + rng.randf_range(-3, 3)
		var x := rng.randf_range(-.82, .82) * half(p)
		dens.append(Vector3(x, minf(height(x, -p) + 0.3, -0.7), -p))

func _in_zone(rng: RandomNumberGenerator, z: int, p: float) -> float:
	var H := half(p) - 1.0; var k := Tune.SIDE_FROM
	return rng.randf_range(-k, k) * H if z == 0 else z * rng.randf_range(k, 1.0) * H

func _by_wall(p: float, d: float) -> bool: return WALLS.any(func(w): return absf(w - p) < d)

func _rock(rng: RandomNumberGenerator, x: float, p: float, r: float, h := 0.0) -> void:
	if p < 13.0 or absf(x) > half(p) + 2.0: return
	if h != Tune.LOW_ROCK and trenches.any(func(t): var d := Vector2(x - t.x, p - t.p); return absf(d.dot(t.dir)) < t.half + r and absf(d.dot(Vector2(-t.dir.y, t.dir.x))) < r + 3.2): return
	if h != Tune.LOW_ROCK: for i in gaps.size(): if absf(p - WALLS[i]) < 12.0 and gaps[i].any(func(q): return absf(q[0] - x) < r + q[1] - .4): return
	var k := Rock.new()
	k.r = r; k.h = h if h > 0.0 else r * rng.randf_range(0.75, 1.15); k.low = h > 0.0 and h < .5
	k.pos = Vector3(x, height(x, -p) - r * 0.18, -p)
	k.kind = rng.randi() % 5; k.yaw = rng.randf() * TAU
	k.cover = r > 1.45
	rocks.append(k)
	var b := _cell(p, x)
	for j in [-64, 0, 64]: for i in [-1, 0, 1]: buckets.get_or_add(b + j + i, []).append(k)

static func _cell(p: float, x: float) -> int: return int(floorf(p / 8.0) + 8.0) * 64 + clampi(int(floorf(x / 8.0)) + 32, 1, 62)
const NONE := []
## Every rock within reach of here, and some that are not.
func rocks_near(p: float, x: float) -> Array: return buckets.get(_cell(p, x), NONE)

## Can something at a see something at b? Rocks stand in the way, and slabs overhead.
func sight(a: Vector3, b: Vector3) -> bool:
	var dx := b.x - a.x; var dz := b.z - a.z; var l := sqrt(dx * dx + dz * dz)
	for q in roofs:
		if a.y <= q.pos.y or b.y >= q.pos.y or absf(q.pos.z - b.z) > 30.0: continue
		var t := (a.y - q.pos.y) / (a.y - b.y)
		if _under(q, a.x + dx * t, a.z + dz * t, 0.0): return false
	if l < .5: return true
	var n := int(l / 7.0) + 1; var ux := dx / l; var uz := dz / l
	for i in n + 1:
		var s := l * i / n; var y := lerpf(a.y, b.y, float(i) / n); if y > height(a.x + ux * s, a.z + uz * s) + 5.0: continue
		for k: Rock in rocks_near(-(a.z + uz * s), a.x + ux * s):
			if k.r < .7 or k.low: continue
			var kx := k.pos.x - a.x; var kz := k.pos.z - a.z; var u := kx * ux + kz * uz
			if u < .2 or u > l - .2 or absf(kx * uz - kz * ux) > k.r * .85: continue
			if lerpf(a.y, b.y, u / l) < k.pos.y + k.h * 1.1: return false
	return true

static func _under(q: Roof, x: float, z: float, pad: float) -> bool:
	var d := Vector2(x - q.pos.x, q.pos.z - z).rotated(-q.yaw); return absf(d.x) < Roof.LONG + pad and absf(d.y) < Roof.DEEP + pad
func roofed(pos: Vector3) -> bool: return roofs.any(func(q): return absf(q.pos.z - pos.z) < 6.0 and _under(q, pos.x, pos.z, .15))

## Where to steer to get through the next wall, or `x` when there is none near.
## Springy bodies will also use the openings that take a leap.
func way(x: float, p: float, springy := false) -> float:
	for i in WALLS.size():
		var d: float = WALLS[i] - p
		if d < -3.0 or d > 34.0: continue
		var b := x; var bd := 1e9
		var w := 2.2
		for g in gaps[i]:
			var e: float = absf(g[0] - x) + (0.0 if g[2] == 0 else 1.5 if springy else 900.0 if g[2] == 2 else 5.0)
			if e < bd: bd = e; b = g[0]; w = g[1] - 1.5
		return b + clampf(x - b, -w, w)
	return x

var _tb := {}                 # trunks by 8 m of progress
## How far to push a body so it is clear of any fallen trunk.
func trunk_hit(pos: Vector3, pad: float) -> Vector3:
	if _tb.is_empty():
		for t in trunks: for q in range(int(floorf((-t.pos.z - 7.0) / 8.0)), int(floorf((-t.pos.z + 7.0) / 8.0)) + 1): _tb.get_or_add(q, []).append(t)
		_tb[-9999] = []
	for t: Trunk in _tb.get(int(floorf(-pos.z / 8.0)), []):
		if absf(t.pos.z - pos.z) > 7.0: continue
		var d := Vector2(pos.x - t.pos.x, t.pos.z - pos.z); var u := d.dot(t.dir)
		if absf(u) > t.half + pad: continue
		var n := Vector2(-t.dir.y, t.dir.x); var v := d.dot(n)
		if absf(v) < .42 + pad and pos.y < t.pos.y + t.h + absf(height(pos.x, pos.z) - t.pos.y):
			var k := (.42 + pad - absf(v)) * (1.0 if v > 0 else -1.0); return Vector3(n.x * k, 0, -n.y * k)
	return Vector3.ZERO

func in_cover(pos: Vector3) -> bool:
	if roofed(pos): return true
	for k: Rock in rocks_near(-pos.z, pos.x):
		if k.cover and Vector2(k.pos.x - pos.x, k.pos.z - pos.z).length() < k.r + 1.25: return true
	return false

# --- Water. Keep in step with shaders/waves.gdshaderinc ---------------------

static func calm(p: float) -> float:
	return smoothstep(SHORE - 14.0, SHORE + 14.0, p)

## Signed distance to the nearest breaking roller (positive = already passed).
static func surge_d(x: float, p: float, t: float) -> float:
	return fposmod(p + t * SURGE_SPEED + sin(x * 0.09) * 5.0, SURGE_GAP) - SURGE_GAP * 0.5

static func surge_amp(x: float, p: float) -> float:
	return (0.35 + 1.55 * calm(p)) * (0.72 + 0.28 * sin(x * 0.13 + 1.7))

static func water(x: float, z: float, t: float) -> float:
	var p := -z
	var a := 0.12 + 0.3 * calm(p)
	var h := a * (sin(p * 0.33 + t * 1.5 + x * 0.12) * 0.6 + sin(x * 0.41 - t * 1.15 + p * 0.17) * 0.4)
	var d := surge_d(x, p, t)
	var w := 2.1 if d < 0.0 else 5.5
	return h + surge_amp(x, p) * exp(-(d * d) / (w * w))
