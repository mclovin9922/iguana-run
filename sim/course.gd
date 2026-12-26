class_name Course extends RefCounted
## The level: terrain heights, rocks and waves. No rendering in here, so a
## headless server and the client compute exactly the same world from a seed.
## Progress `p` runs from the nests (0) to the feeding rock, and world z = -p.

const HALF_W := 44.0
const OPEN := 206.0      # the gullies end and the hunter's open ground begins
const LAVA := 340.0      # beach turns to jagged lava
const SHORE := 372.0     # last dry step
const ISLE_A := 422.0
const ISLE_B := 482.0
const ROCK := 532.0      # out of the water: the climb begins
const SUMMIT := 688.0    # the climb levels off into green pasture
const FINISH := 716.0    # the stone arch
const WALLS := [92.0, 140.0, 186.0, 590.0, 640.0]   # boulder walls with a few gaps
const SURGE_GAP := 58.0
const SURGE_SPEED := 9.0

const CELL := 0.8
const X0 := -72.0
const P0 := -48.0
const NX := 181
const NP := 1101

class Rock:
	var pos: Vector3
	var r: float       # collision radius
	var h: float
	var kind: int
	var yaw: float
	var cover: bool    # big enough that hawks cannot dive beside it

## A fallen trunk: leap it or go round.
class Trunk:
	var pos: Vector3
	var dir: Vector2     # along the trunk, in x and p
	var half: float
	var h := 0.55

var rocks: Array[Rock] = []
var trunks: Array[Trunk] = []
var gaps: Array = []              # per wall, the x of each way through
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
	_place_rocks(rng)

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
	h += smoothstep(HALF_W, HALF_W + 13.0, absf(x) + n * 4.0) * (9.0 + rid * 6.0 + (6.0 if p > SHORE and p < ROCK else 0.0))
	return h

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
	# Walls of boulders. The pack has to squeeze through the gaps.
	for w in WALLS:
		var g := [rng.randf_range(-34, -20), rng.randf_range(-7, 7), rng.randf_range(20, 34)]; gaps.append(g)
		var x := -HALF_W - 1.0
		while x < HALF_W + 1.0:
			var rr := rng.randf_range(2.0, 2.9); x += rr * .82
			if g.all(func(q): return absf(q - x) > 3.6 + rr * .8): _rock(rng, x, w + rng.randf_range(-1.6, 1.6) + sin(x * .13 + w) * 3.0, rr)
			x += rr * .82
	# Clusters on the beach, sparse where the hunter has his view
	for c in 40:
		var p := lerpf(20.0, LAVA + 22.0, pow(rng.randf(), 0.8))
		if p > OPEN and p < LAVA - 14.0 and c % 3: continue
		var x := rng.randf_range(-HALF_W, HALF_W)
		var big := rng.randf_range(1.5, 3.1)
		_rock(rng, x, p, big)
		for k in rng.randi_range(1, 4):
			var a := rng.randf() * TAU
			_rock(rng, x + cos(a) * big * 1.7, p + sin(a) * big * 1.7, rng.randf_range(0.45, 1.3))
	for c in 26:
		_rock(rng, rng.randf_range(-HALF_W, HALF_W), rng.randf_range(LAVA, SHORE), rng.randf_range(0.7, 2.0))
	for c in [ISLE_A, ISLE_B]:
		for k in 9:
			_rock(rng, rng.randf_range(-HALF_W, HALF_W), c + rng.randf_range(-5, 5), rng.randf_range(0.8, 2.2))
	for k in 24:
		_rock(rng, rng.randf_range(-HALF_W, HALF_W), rng.randf_range(SHORE + 12.0, ROCK - 12.0), rng.randf_range(0.8, 2.6))
	for k in 30:
		_rock(rng, rng.randf_range(-HALF_W, HALF_W), rng.randf_range(ROCK + 8.0, SUMMIT - 6.0), rng.randf_range(0.6, 2.1))
	for k in 24:
		var t := Trunk.new(); var p := rng.randf_range(32.0, LAVA - 12.0) if k < 18 else rng.randf_range(ROCK + 22.0, SUMMIT - 14.0)
		if _by_wall(p, 11.0): continue
		var a := rng.randf_range(-.45, .45); t.dir = Vector2(cos(a), sin(a)); t.half = rng.randf_range(3.2, 6.0)
		var x := rng.randf_range(-34, 34); t.pos = Vector3(x, height(x, -p), -p); trunks.append(t)
	for k in 9:
		var p := ROCK + 14.0 + k * 5.0; var x := rng.randf_range(-34, 34); vents.append(Vector3(x, height(x, -p), -p))
	for q in [Vector2(56, 292), Vector2(-56, 208), Vector2(55, 604), Vector2(-55, 676)]:
		stands.append(Vector3(q.x, height(q.x, -q.y) - .3, -q.y))
	for k in 24:
		var p: float = [ISLE_A, ISLE_B, SHORE + 6.0, ROCK - 6.0][k % 4] + rng.randf_range(-3, 3)
		var x := rng.randf_range(-36.0, 36.0)
		dens.append(Vector3(x, minf(height(x, -p) + 0.3, -0.7), -p))

func _by_wall(p: float, d: float) -> bool: return WALLS.any(func(w): return absf(w - p) < d)

func _rock(rng: RandomNumberGenerator, x: float, p: float, r: float) -> void:
	if p < 13.0 or absf(x) > HALF_W + 2.0: return
	for i in gaps.size(): if absf(p - WALLS[i]) < 12.0 and gaps[i].any(func(q): return absf(q - x) < r + 3.2): return
	var k := Rock.new()
	k.r = r; k.h = r * rng.randf_range(0.75, 1.15)
	k.pos = Vector3(x, height(x, -p) - r * 0.18, -p)
	k.kind = rng.randi() % 5; k.yaw = rng.randf() * TAU
	k.cover = r > 1.45
	rocks.append(k)
	var b := int(floorf(p / 8.0))
	for q in [b - 1, b, b + 1]:
		if not buckets.has(q): buckets[q] = []
		buckets[q].append(k)

func rocks_near(p: float) -> Array:
	return buckets.get(int(floorf(p / 8.0)), [])

## Where to steer to get through the next wall, or `x` when there is none near.
func way(x: float, p: float) -> float:
	for i in WALLS.size():
		var d: float = WALLS[i] - p
		if d < -3.0 or d > 34.0: continue
		var b := x; var bd := 1e9
		for g in gaps[i]: if absf(g - x) < bd: bd = absf(g - x); b = g
		return b + clampf(x - b, -2.2, 2.2)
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
	for k: Rock in rocks_near(-pos.z):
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
