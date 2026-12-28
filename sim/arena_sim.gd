class_name ArenaSim extends MatchSim
## What the smaller arenas share: bots that find their way round anything, get
## out of the way of whatever is after them, and never stay stuck.

var nav := AStarGrid2D.new()
var _way := {}                 # runner id: [where to, waypoints, next one, when it was worked out]
var _watch := {}               # runner id: [where it was, seconds without getting anywhere]
var stuck := 0                 # times a bot had to be freed, for the tests
var half := 60.0               # the arena reaches this far from its middle



func seat(n: int, humans: int, at: Callable) -> void:
	for i in n:
		var r := Runner.new(); r.id = i; r.bot = i >= humans; r.star = not r.bot; r.name = "You" if i == 0 and humans > 0 else NAMES[(i * 7 + int(rng.seed)) % NAMES.size()]
		r.skill = clampf(rng.randfn(.55, .2), .1, .98); r.st = S.RUN; r.safe = 2.0; runners.append(r)
		var a: Array = at.call(i); r.pos = a[0]; r.pos.y = course.height(r.pos.x, r.pos.z); r.prev = r.pos; r.yaw = a[1]; r.pyaw = r.yaw

# --- Finding the way ------------------------------------------------------------
func lay_ways(reach: float) -> void:
	half = reach; var n := int(reach) * 2 + 1
	nav.region = Rect2i(-int(reach), -int(reach), n, n); nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE; nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE; nav.update()
	relay(nav.region)

## Works part of the grid out again, after something in it has moved.
func relay(area: Rect2i) -> void:
	area = area.intersection(nav.region)
	for z in range(area.position.y, area.end.y): for x in range(area.position.x, area.end.x):
		var c := Vector2i(x, z); nav.set_point_solid(c, _closed(x, z)); nav.set_point_weight_scale(c, _cost(x, z))

func _closed(x: float, z: float) -> bool:
	var h := course.height(x, z); var q := Vector3(x, h, z)
	if course.deadly(x, z) or course.fence(q).distance_squared_to(q) > .01: return true
	if course.blocks and course.in_block(q, .34): return true
	for k: Ground.Rock in course.rocks_near(-z, x): if Vector2(x - k.pos.x, z - k.pos.z).length() < k.r * 1.05 + .4: return true
	var s := maxf(absf(course.height(x + .5, z) - course.height(x - .5, z)), absf(course.height(x, z + .5) - course.height(x, z - .5)))
	return s > 1.5
func _cost(x: float, z: float) -> float:
	var near := 1.0
	for o in [[1.4, 0.0], [-1.4, 0.0], [0.0, 1.4], [0.0, -1.4]]: if course.deadly(x + o[0], z + o[1]): near += 1.5
	var s := absf(course.height(x + .5, z) - course.height(x - .5, z)) + absf(course.height(x, z + .5) - course.height(x, z - .5))
	return near + s * 1.2

func _open_cell(p: Vector3) -> Vector2i:
	var c := Vector2i(clampi(roundi(p.x), nav.region.position.x, nav.region.end.x - 1), clampi(roundi(p.z), nav.region.position.y, nav.region.end.y - 1))
	if not nav.is_point_solid(c): return c
	for k in range(1, 6):
		var b := c; var bd := 1e9
		for j in range(-k, k + 1): for i in range(-k, k + 1):
			if maxi(absi(i), absi(j)) != k: continue
			var q := c + Vector2i(i, j); if not nav.is_in_boundsv(q) or nav.is_point_solid(q): continue
			var d := Vector2(q.x - p.x, q.y - p.z).length_squared(); if d < bd: bd = d; b = q
		if bd < 1e8: return b
	return c

## Points a bot toward somewhere, round whatever is between. True once it is there.
func go(r: Runner, to: Vector3, near := 1.2) -> bool:
	var flat := Vector2(to.x - r.pos.x, to.z - r.pos.z)
	if flat.length() < near: r.want = Vector2.ZERO; return true
	var w: Array = _way.get(r.id, [])
	if w.is_empty() or w[0].distance_to(to) > 1.5 or time - w[3] > 1.6 or w[2] >= w[1].size():
		w = [to, nav.get_id_path(_open_cell(r.pos), _open_cell(to), true), 0, time]; _way[r.id] = w
	var P: Array = w[1]
	while w[2] < P.size() and Vector2(P[w[2]].x - r.pos.x, P[w[2]].y - r.pos.z).length() < 1.1: w[2] += 1
	# Straight for the furthest one there is a clear line to
	var at := Vector2(to.x, to.z)
	if w[2] < P.size():
		var i: int = w[2]
		while i + 1 < P.size() and i < w[2] + 7 and _clear_line(r.pos, P[i + 1]): i += 1
		if i < P.size() - 1 or not _clear_line(r.pos, Vector2i(roundi(to.x), roundi(to.z))): at = Vector2(P[i])
	r.want = Vector2(at.x - r.pos.x, r.pos.z - at.y).normalized(); return false

func _clear_line(a: Vector3, b: Vector2i) -> bool:
	var A := Vector2(a.x, a.z); var B := Vector2(b); var n := int(A.distance_to(B) / .6) + 1
	for i in range(1, n + 1):
		var q := A.lerp(B, i / float(n)); if nav.is_point_solid(Vector2i(roundi(q.x), roundi(q.y))): return false
	return true

func way_length(a: Vector3, b: Vector3) -> int: return nav.get_id_path(_open_cell(a), _open_cell(b)).size()

# --- Bots -----------------------------------------------------------------------
func _think(r: Runner) -> void:
	r.think = minf(r.think, .16)
	if r.back > 0: r.back -= .16; return            # working loose
	r.bsprint = false; r.bwalk = false; r.bdive = false; _plan(r)
	var w: Array = _watch.get(r.id, [r.pos, time])
	if r.want.length() < .1 or r.bury > 0 or r.pos.distance_to(w[0]) > .8: _watch[r.id] = [r.pos, time]
	elif time - w[1] > 2.2:
		stuck += 1; _way.erase(r.id); _watch[r.id] = [r.pos, time]; r.back = .5; r.want = Vector2.from_angle(rng.randf() * TAU); r.bleap = true

func _plan(_r: Runner) -> void: pass          # what each arena's bots are up to

## The nearest thing that wants this one and is close enough to matter.
func worry(r: Runner) -> Pred:
	var b: Pred = null; var bd := Tune.ARENA_THREAT_WITHIN * (.6 + r.skill * .7)
	for q in threats(r):
		var d := Vector2(q.pos.x - r.pos.x, q.pos.z - r.pos.z).length(); if q.kind == K.HAWK: d *= .5
		if d < bd: bd = d; b = q
	return b

## Away from a point, but never into something.
func flee(r: Runner, from: Vector3) -> void:
	var away := Vector2(r.pos.x - from.x, from.z - r.pos.z).normalized(); var best := -9.0; var o := away
	for i in 8:
		var v := away.rotated(i * TAU / 8); var q := r.pos + Vector3(v.x, 0, -v.y) * 5.0; if not _clear_line(r.pos, Vector2i(clampi(roundi(q.x), -int(half), int(half)), clampi(roundi(q.z), -int(half), int(half)))): continue
		var s := v.dot(away); if s > best: best = s; o = v
	r.want = o; r.bsprint = true
