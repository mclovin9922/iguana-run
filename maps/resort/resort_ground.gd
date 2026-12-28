class_name ResortGround extends Ground
## A holiday resort, seven times too big. Sand at the burrows' end, a pool in the
## middle, lawns down the sides and the buffet on its terrace at the top.
const HALF := 64.0
const BUFFET := Vector2(0, 38)          # x and p of its middle
const TERRACE := Vector2(23, 11)        # half its size
const TERRACE_Y := 1.5
const POOL := Vector4(-20, -12, 20, 14)      # x0, p0, x1, p1
const WATER := -.35
const ARC := 79.0                       # every burrow is this far from the food

var dens: Array[Burrow] = []
var mouths: Array[Vector2] = []         # x and p, known before the ground is
var plates: Array = []                  # [where, which kind of food]
var loungers: Array = []                # [middle, yaw]
var parasols: Array = []
var planters: Array = []                # [middle, yaw, kind]
var tables: Array = []
var sprinklers: Array[Vector3] = []
var chairs: Array = []
var pots: Array = []
var walks: Array = []                   # loops the staff take
var cart_way := PackedVector2Array([Vector2(-24, -18), Vector2(24, -18), Vector2(24, 20.6), Vector2(-24, 20.6)])
var seats: Array = []                   # loungers with somebody on them
var panic := PackedVector2Array([Vector2(-43, -35.8), Vector2(43, -35.8), Vector2(43, -41.5), Vector2(-43, -41.5)])      # where they run
var cat_spots: Array[Vector3] = []

func _init() -> void:
	bare = true; to_sun = Vector3(.52, .72, .46).normalized()
	for i in Tune.RESORT_TEAMS: var a := lerpf(-.74, .74, i / maxf(Tune.RESORT_TEAMS - 1, 1)); mouths.append(BUFFET + Vector2(sin(a), -cos(a)) * ARC)
	grid(-72, -72, 144, 144, .8, _shape)
	for m in mouths: var d := (m - BUFFET).normalized(); dens.append(Burrow.new(_on(m.x, m.y), Vector3(d.x, 0, -d.y), height))
	# Lounging about. Low enough that only a lizard gets under one
	for x in [-31.0, -21.0, -11.0, 11.0, 21.0, 31.0]: _lounger(x, -28.0, 0.0)
	for p in [-8.0, 1.0, 10.0]: _lounger(-34.0, p, PI / 2); _lounger(34.0, p, -PI / 2)
	for a in [Vector2(-26, -31), Vector2(16, -31), Vector2(-39, 5), Vector2(39, 5), Vector2(-46, 40), Vector2(46, 40), Vector2(-30, 58), Vector2(30, 58)]: _parasol(a.x, a.y)
	for a in [Vector3(-12, 16.6, 0), Vector3(12, 16.6, 0), Vector3(-36, -15, .3), Vector3(36, -15, -.3), Vector3(-51, 21, 1.2), Vector3(35.5, 20, 0), Vector3(-52, 54, .3), Vector3(52, 54, -.3), Vector3(0, -33, 0), Vector3(-54, 6, PI / 2), Vector3(54.8, 6, PI / 2)]: _planter(a.x, a.y, a.z)
	for x in [-14.0, 0.0, 14.0]: _table(x, 38.0)
	for a in [Vector3(-38, 46, .7), Vector3(38, 47, -.6), Vector3(-39, 34, 2.4), Vector3(39, 35, 1.9)]: chairs.append([Vector3(a.x, height(a.x, -a.y), -a.y), a.z]); _legs(a.x, a.y, a.z, 1.55, 1.55, 3.0, .22); add_roof(a.x, 3.05 + height(a.x, -a.y), a.y, a.z, 0.0, 1.9, 1.9)
	for a in [Vector2(-28.5, -15), Vector2(28.5, -15), Vector2(-29, 17), Vector2(29, 17), Vector2(-8, 58), Vector2(8, 58), Vector2(-60, -32), Vector2(60, -32)]: pots.append(Vector3(a.x, height(a.x, -a.y), -a.y)); add_block(a.x, a.y, Vector2(1.35, 1.35), 2.6)
	for a in [Vector2(-47, -2), Vector2(-48, 30), Vector2(47, -2), Vector2(48, 30)]: sprinklers.append(Vector3(a.x, height(a.x, -a.y), -a.y)); add_block(a.x, a.y, Vector2(.55, .35), .8)
	for k in [0, 2, 3, 5]: seats.append(k)
	var R := RandomNumberGenerator.new(); R.seed = 4
	for i in 26:                          # stones and shells on the sand
		var a := R.randf_range(-1.0, 1.0); var d := R.randf_range(70.0, 92.0); var x := sin(a) * d; var p := BUFFET.y - cos(a) * d
		if absf(x) > 60 or p < -60 or _busy(x, p): continue
		add_rock(x, p, R.randf_range(.5, 1.5), R.randf_range(.35, 1.3), R.randi() % 4, R.randf() * TAU)
	# Food: the big things in the open middle, the small ones along the edge
	for k in 12: var x := lerpf(-20.5, 20.5, k / 11.0); plates.append([_on(x, 29.6 if k % 2 else 46.4), 0])
	for x in [-18.5, -9.5, -4.5, 4.5, 9.5, 18.5]: plates.append([_on(x, 38.0 + (2.4 if int(x) % 2 else -2.4)), 1])
	for x in [-14.0, 0.0, 14.0]: plates.append([_on(x, 38.0), 4])
	for x in [-21.0, 21.0]: plates.append([_on(x, 33.5), 3])
	walks = [PackedVector2Array([Vector2(-43.4, -37.8), Vector2(43.4, -37.8), Vector2(43.4, 25), Vector2(-43.4, 25)]), PackedVector2Array([Vector2(-31.5, 27), Vector2(31.5, 27), Vector2(31.5, 52.6), Vector2(-31.5, 52.6)]), PackedVector2Array([Vector2(58.8, -14), Vector2(58.8, 34), Vector2(50.8, 36), Vector2(50.8, -18)])]
	for a in [Vector2(-28, 28), Vector2(28, 28), Vector2(0, 19), Vector2(-40, -6), Vector2(40, -6), Vector2(0, -22), Vector2(-20, 52), Vector2(20, 52)]: cat_spots.append(_on(a.x, a.y))

func seat_at(i: int) -> Vector3: return loungers[seats[i]][0]
func _on(x: float, p: float) -> Vector3: return Vector3(x, height(x, -p), -p)
func _busy(x: float, p: float) -> bool: return in_block(_on(x, p), 2.0) or _from_mouth(x, p) < 3.0 or absf(Vector2(x, p).distance_to(BUFFET) - ARC) < 4.0

## Where something that stands on several feet has to sit so that none of them hangs in the air.
func _down(x: float, p: float, r: float) -> Vector3:
	var q := _on(x, p); for i in 8: q.y = minf(q.y, height(x + cos(i * PI / 4) * r, -(p + sin(i * PI / 4) * r)) + .05)
	return q
func _legs(x: float, p: float, yaw: float, hx: float, hp: float, h: float, w: float) -> void:
	for a in [Vector2(-hx, -hp), Vector2(hx, -hp), Vector2(-hx, hp), Vector2(hx, hp)]: var q: Vector2 = a.rotated(yaw); add_block(x + q.x, p + q.y, Vector2(w, w), h, yaw)
func _lounger(x: float, p: float, yaw: float) -> void:
	loungers.append([_down(x, p, 5.0), yaw]); add_roof(x, 2.05 + height(x, -p), p, yaw, 0.0, 2.2, 6.0)
	for a in [Vector3(-2, -5.7, .4), Vector3(2, -5.7, .4), Vector3(-2, 3.2, 1.1), Vector3(2, 3.2, 1.1)]: var q := Vector2(a.x, a.y).rotated(yaw); add_block(x + q.x, p + q.y, Vector2(.3, a.z), 2.0, yaw)
func _parasol(x: float, p: float) -> void:
	parasols.append(_down(x, p, 2.5))
	for a in [Vector2(2.5, 2.5), Vector2(-3.4, 1.0), Vector2(.75, -3.25)]: var d: Vector2 = a.rotated(x); add_block(x + d.x * .5, p + d.y * .5, Vector2(1.7, .13), .27, d.angle())
	add_block(x, p, Vector2(.35, .35), 14.0); add_roof(x, 12.0 + height(x, -p), p, 0.0, 8.4)
func _planter(x: float, p: float, yaw: float) -> void: planters.append([_on(x, p), yaw, planters.size() % 2]); add_block(x, p, Vector2(3.6, 1.5), 2.7, yaw)
func _table(x: float, p: float) -> void: tables.append(_on(x, p)); _legs(x, p, 0.0, 4.6, 2.5, 5.0, .35); add_roof(x, 5.0 + TERRACE_Y, p, 0.0, 0.0, 5.6, 3.3)

func cave(i: int) -> Burrow: return dens[i]
func cave_at(p: Vector3) -> int:
	for i in dens.size(): if dens[i].holds(p): return i
	return -1
## Metres from the nearest burrow, trench and hood and all.
func _from_mouth(x: float, p: float) -> float:
	var o := 99.0
	for m in mouths: var d := (m - BUFFET).normalized(); var q := Vector2(x, p) - m; var s := clampf(q.dot(d), 0.0, 4.6); o = minf(o, (q - d * s).length())
	return o

static func from_buffet(x: float, p: float) -> float: return Vector2(x, p).distance_to(BUFFET)
func _shape(x: float, p: float) -> float:
	var h := smoothstep(66.0, 74.0, from_buffet(x, p)) * (.35 + (.35 * sin(x * .21) * cos(p * .17) + .2 * sin(x * .5 + p * .33)) * smoothstep(2.0, 6.0, absf(from_buffet(x, p) - ARC)))
	for m in mouths:                  # sand thrown up over each burrow, a hood for its mouth
		var c := m + (m - BUFFET).normalized() * 3.5; var q := Vector2(x, p).distance_to(c) / 2.7
		if q < 1.0: h += 1.05 * (1.0 - smoothstep(.42, 1.0, q))
	var t := maxf(absf(x - BUFFET.x) - TERRACE.x, absf(p - BUFFET.y) - TERRACE.y); h += TERRACE_Y * (1.0 - smoothstep(0.0, 4.5, t))
	var d := minf(minf(x - POOL.x, POOL.z - x), minf(p - POOL.y, POOL.w - p)); h -= 3.6 * smoothstep(-.4, .9, d) * lerpf(.62, 1.0, smoothstep(POOL.y, POOL.w, p))
	return h

func sandy(x: float, z: float) -> bool: return from_buffet(x, -z) > 67.0
## Which ground this is, for its look and the sound of it: 0 stone, 1 sand, 2 grass, 3 boards.
func kind(x: float, p: float) -> int:
	if from_buffet(x, p) > 67.0: return 1
	if absf(x - BUFFET.x) < TERRACE.x + 4.5 and absf(p - BUFFET.y) < TERRACE.y + 4.5: return 3
	return 2 if absf(x) > 42.0 + sin(p * .11) * 2.0 or p > 56.5 else 0
func lumps(x: float, z: float) -> float:
	var k := kind(x, -z)
	if k != 1: return .55 if k == 2 else 0.0
	return smoothstep(1.2, 2.6, _from_mouth(x, -z)) if absf(from_buffet(x, -z) - ARC) < 8.0 else 1.0
func pooled(x: float, p: float) -> bool: return x > POOL.x and x < POOL.z and p > POOL.y and p < POOL.w
func has_sea(x: float, p: float) -> bool: return pooled(x, p)
func sea(_x: float, _z: float, _t: float) -> float: return WATER
func fence(q: Vector3) -> Vector3: return Vector3(clampf(q.x, -62.5, 62.5), q.y, clampf(q.z, -62.5, 62.5))
func reach(_p: float) -> float: return 60.0
func ends() -> Vector2: return Vector2(-60, 60)
func firm(p: float) -> bool: return p < -25.0
func perch() -> Vector3: return Vector3(0, 0, 40)
