class_name CraterGround extends Ground
## A volcano on a rock hanging in the sky. Round its foot, a ring of ash with pools to cool
## off in. Four ways wind up to the crater, and a fifth goes straight up over a pit of lava.
## In the crater, a lake of lava with one slab of rock afloat on it: the throne.
## Slab, lava and streams move. HillSim works them out and leaves them here, so feet,
## camera and shadows all go by the same numbers.
const LAKE := 8.6                       # shore of the lake
const LAVA := 6.2                       # its surface
const RIM := 7.0
const TERRACE := 6.05                   # the ledge round the outside of the rim
const BROW := 16.0                      # where the ledge ends and the ways up begin
const FOOT := 25.6                      # where they come down
const EDGE := 31.0                      # past this there is only sky
const WAYS := 4
const WAY_HALF := 1.9
const SHORT := 1.02                     # which way the short cut lies
const SHORT_HALF := .8
const GAP := Vector2(19.6, 21.3)        # and where it is broken through
const FROM_MIDDLE := 4.3                # each of the slab's three places, from the middle of the lake
const POOLS := [[2.59, 21.4, 2.1], [4.16, 21.4, 2.1], [5.73, 21.4, 2.1], [2.42, 14.3, 1.15]]      # direction, distance, size; the last is up on the ledge

## The slab, as it lies this moment.
class Slab:
	var on := false
	var at := Vector2.ZERO              # x and z of its middle
	var y := 0.0                        # and height
	var lean := Vector2.ZERO            # rise per metre along x and z
	var r := 2.9
	func over(x: float, z: float, pad := 0.0) -> bool: return on and Vector2(x - at.x, z - at.y).length_squared() < (r + pad) * (r + pad)
	func height(x: float, z: float) -> float: return y + (x - at.x) * lean.x + (z - at.y) * lean.y

var slab := Slab.new()
var flood := FLOOD_LOW                  # the lava round the foot
const FLOOD_LOW := -.55
var streams := PackedFloat32Array([-1, -1, -1, -1])      # how far down each way the lava has run, in metres from the brow; below 0, none
var stream_from := PackedFloat32Array([0, 0, 0, 0])       # and where its tail is, once it stops
var spots: Array[Vector3] = []          # where a slab can rise
var starts: Array[Vector3] = []
var highs: Array[Vector3] = []          # to come back to when the foot has gone under
var pools: Array[Vector3] = []

static func dir(a: float) -> Vector2: return Vector2(cos(a), sin(a))      # x and p
## The middle of a way up, as a direction, at this distance out: it winds.
static func way(i: int, d: float) -> float: return i * TAU / WAYS + log(clampf(d, BROW - 1.0, FOOT + 1.0) / BROW)
static func way_at(i: int, d: float) -> Vector3: var v := dir(way(i, d)) * d; return Vector3(v.x, 0, -v.y)

func _init() -> void:
	bare = true; to_sun = Vector3(-.62, .50, -.60).normalized()
	for i in 3: var v := dir(i * TAU / 3 + PI / 2) * FROM_MIDDLE; spots.append(Vector3(v.x, LAVA + Tune.SLAB_FREE, -v.y))
	grid(-36, -36, 72, 72, .5, _shape)
	for q in POOLS: var v := dir(q[0]) * float(q[1]); pools.append(Vector3(v.x, 0.0 if q[1] > 18.0 else TERRACE, -v.y))
	var R := RandomNumberGenerator.new(); R.seed = 12
	for i in WAYS:                        # boulders to break up the foot
		var a := i * TAU / WAYS
		for q in [[a - .16, 28.4, 1.5], [a + 1.30, 19.0, 1.25], [a + .80, 27.2, 1.15]]:
			var v := dir(q[0]) * float(q[1]); if _pit(v.x, v.y) or absf(wrapf(float(q[0]) - SHORT, -PI, PI)) < .22: continue
			add_rock(v.x, v.y, q[2], float(q[2]) * 1.15, R.randi() % 5, R.randf() * TAU)
	for a in [.35, 1.75, 3.35, 4.95]: var v := dir(a) * 13.7; add_rock(v.x, v.y, .8, .95, R.randi() % 5, R.randf() * TAU)      # and four on the ledge
	for i in 16:
		var a := i * TAU / 16 + .2; var v := dir(a) * 27.4; var P := Vector3(v.x, height(v.x, -v.y), -v.y)
		if absf(wrapf(a - SHORT, -PI, PI)) > .2 and not rocks.any(func(k): return k.pos.distance_to(P) < 2.6): starts.append(P)
	for i in 10:
		var a := i * TAU / 10 + .1; var v := dir(a) * 14.7; var P := Vector3(v.x, height(v.x, -v.y), -v.y)
		if not rocks.any(func(k): return k.pos.distance_to(P) < 1.9) and P.distance_to(pools[3]) > 1.6: highs.append(P)

## How far the cone's wall bulges out here, beyond the brow. Not where a way comes up.
static func bulge_at(a: float) -> float:
	var n := absf(wrapf(a - SHORT, -PI, PI)); for i in WAYS: n = minf(n, absf(wrapf(a - way(i, BROW + .6), -PI, PI)))
	return maxf(0.0, .55 + .75 * sin(a * 5.0 + 1.0) + .45 * sin(a * 11.0)) * smoothstep(.20, .42, n)

## The hollow under the short cut.
static func _pit(x: float, p: float) -> bool: var w := Vector2(x, p).rotated(-SHORT); return w.x > 17.4 and w.x < 24.4 and absf(w.y) < 3.3

func _shape(x: float, p: float) -> float:
	var v := Vector2(x, p); var d := v.length(); var a := v.angle()
	var h := .20 * sin(x * .37 + 1.0) * cos(p * .31) + .10 * sin(x * .9) * sin(p * .8) + .10
	h += 2.3 * smoothstep(EDGE - 1.7, EDGE - .5, d)                                             # the lip
	var w := v.rotated(-SHORT); var pit := smoothstep(17.2, 18.0, w.x) * smoothstep(24.6, 23.6, w.x) * smoothstep(3.4, 2.6, absf(w.y)); h = lerpf(h, -1.7, pit)
	for q in POOLS: if q[1] > 18.0: h = lerpf(h, -.36, smoothstep(float(q[2]) + .35, float(q[2]) - .55, v.distance_to(dir(q[0]) * float(q[1]))))
	var up := TERRACE + (RIM - TERRACE) * smoothstep(13.4, 11.6, d) + .12 * sin(a * 7.0 + d) * smoothstep(10.0, 13.0, d)
	h = lerpf(h, up, smoothstep(BROW + 1.1, BROW, d - bulge_at(a) + .28 * sin(a * 9.0) + .16 * sin(a * 23.0)))      # the cone
	for i in WAYS:
		if d < BROW - 1.2 or d > FOOT + .8: continue
		var off := absf(wrapf(a - way(i, d), -PI, PI)) * d * .71; var on := smoothstep(WAY_HALF + .75, WAY_HALF, off + .10 * sin(d * 2.1))
		h = maxf(h, lerpf(h, lerpf(.05, TERRACE, smoothstep(FOOT, BROW - .4, d) * .35 + .65 * clampf((FOOT - d) / (FOOT - BROW + .4), 0, 1)), on))
	if w.x > BROW - .5 and w.x < 27.2:                                                           # the short cut: up, a flat, a hole, a flat, up
		var s := smoothstep(SHORT_HALF + .55, SHORT_HALF, absf(w.y) + .06 * sin(w.x * 2.3)); var t := 3.6 * clampf((26.8 - w.x) / 4.6, 0, 1) + (TERRACE - 3.6) * clampf((19.2 - w.x) / 3.2, 0, 1)
		if w.x < GAP.x or w.x > GAP.y: h = maxf(h, lerpf(h, t, s))
	h = lerpf(LAVA - .9, h, smoothstep(LAKE - .4, LAKE + .5, d + .25 * sin(a * 5.0)))             # the lake
	var up_pool: Array = POOLS[3]; h -= .30 * smoothstep(float(up_pool[2]) + .3, float(up_pool[2]) - .4, v.distance_to(dir(up_pool[0]) * float(up_pool[1])))
	return lerpf(h, -26.0, smoothstep(EDGE, EDGE + 1.6, d + .5 * sin(a * 7.0) + .3 * sin(a * 17.0)))

func height(x: float, z: float) -> float:
	return slab.height(x, z) if slab.over(x, z) else super(x, z)

## The surface of whatever lava is here.
func lava(x: float, z: float) -> float: return LAVA if x * x + z * z < (LAKE + .9) * (LAKE + .9) else flood
## Which way up this is on, or -1, and how far below the brow.
func way_of(x: float, z: float) -> Vector2:
	var d := sqrt(x * x + z * z); if d < BROW - 1.0 or d > FOOT + .6: return Vector2(-1, 0)
	var a := atan2(-z, x)
	for i in WAYS: if absf(wrapf(a - way(i, d), -PI, PI)) * d * .71 < WAY_HALF + .25: return Vector2(i, d - BROW + 1.0)
	return Vector2(-1, 0)
func in_stream(x: float, z: float) -> bool:
	var w := way_of(x, z); var i := int(w.x); return i >= 0 and streams[i] >= 0 and w.y < streams[i] and w.y >= stream_from[i]
func molten(x: float, z: float) -> bool: return height(x, z) < lava(x, z) + .02 or in_stream(x, z)
func deadly(x: float, z: float) -> bool: return height(x, z) < -4.0 or molten(x, z)
func in_pool(p: Vector3) -> bool:
	for i in pools.size(): if Vector2(p.x - pools[i].x, p.z - pools[i].z).length() < float(POOLS[i][2]) and (i == 3 or flood < pools[i].y - .1): return true
	return false
## 0 burnt rock, 1 ash, 2 crust by the lava, 3 worn rock: the ways up
func kind(x: float, p: float) -> int:
	var d := Vector2(x, p).length(); if d < 10.6 or _pit(x, p): return 2
	if d < 24.8 and way_of(x, -p).x >= 0: return 3
	return 1 if d > 18.5 and d < EDGE - 1.8 and super.height(x, -p) < .8 else 0
func lumps(x: float, z: float) -> float: return 0.0 if slab.over(x, z, .1) else [.7, 1.0, .5, .35][kind(x, -z)]
func reach(_p: float) -> float: return 33.0
func ends() -> Vector2: return Vector2(-33, 33)
