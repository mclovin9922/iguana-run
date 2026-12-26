class_name Course extends RefCounted
## The level: terrain heights, rocks and waves. No rendering in here, so a
## headless server and the client compute exactly the same world from a seed.
## Progress `p` runs from the nests (0) to the feeding rock, and world z = -p.

const HALF_W := 44.0
const LAVA := 236.0      # beach turns to jagged lava
const SHORE := 268.0     # last dry step
const ISLE_A := 318.0
const ISLE_B := 378.0
const ROCK := 428.0      # the feeding rock begins
const FINISH := 436.0
const SURGE_GAP := 58.0
const SURGE_SPEED := 9.0

const CELL := 0.8
const X0 := -72.0
const P0 := -48.0
const NX := 181
const NP := 681

class Rock:
	var pos: Vector3
	var r: float       # collision radius
	var h: float
	var kind: int
	var yaw: float
	var cover: bool    # big enough that hawks cannot dive beside it

var rocks: Array[Rock] = []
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
	h = lerpf(h, 1.3 + rid * 1.5 + smoothstep(ROCK + 14.0, ROCK + 50.0, p) * 13.0, smoothstep(ROCK - 6.0, ROCK + 3.0, p))
	# Cliff walls funnel everyone in
	h += smoothstep(HALF_W, HALF_W + 13.0, absf(x) + n * 4.0) * (9.0 + rid * 6.0 + (6.0 if p > SHORE else 0.0))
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
	# Clusters on the beach, denser toward the lava
	for c in 34:
		var p := lerpf(20.0, LAVA + 22.0, pow(rng.randf(), 0.8))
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
	for k in 24:
		var p: float = [ISLE_A, ISLE_B, SHORE + 6.0, ROCK - 6.0][k % 4] + rng.randf_range(-3, 3)
		var x := rng.randf_range(-36.0, 36.0)
		dens.append(Vector3(x, minf(height(x, -p) + 0.3, -0.7), -p))

func _rock(rng: RandomNumberGenerator, x: float, p: float, r: float) -> void:
	if p < 13.0 or absf(x) > HALF_W + 2.0: return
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
