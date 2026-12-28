class_name BonesGround extends Ground
## Nine rooms walled in with bones. Every wall between two rooms has a doorway, so there
## is no dead end anywhere. Some also have a low way through under ribs, and some a crack
## that only a snake fits. Nothing a lizard can get to is out of a snake's reach.
const HALF := 30.0
const STATUES := [Vector3(-15, -26.8, 2.4), Vector3(26.5, 15, .9), Vector3(15.5, 27, -.5)]     # x, p and which way each faces
const ROOM := 20.0
const THICK := .75
const TALL := 2.5
const DOOR := 2.6                       # half as wide as a doorway
const PERCH := .64                      # a leap gets a lizard up; a snake just climbs
class Tunnel:                           # a way through under a row of ribs
	var pos := Vector3.ZERO
	var yaw := 0.0                      # which way it runs
	const LONG := 2.7                   # half its length
	const WIDE := .85                   # and half its width
const CRACK := .36                      # half as wide as a gap only a snake gets through
const CRACK_LONG := 1.7
const CRACK_TALL := .55
var cracks: Array = []                  # [middle (x, p), the way through it]
var holes: Array[Vector3] = []          # the first LIDS of them can be covered; the last four never cave in
const LIDS := 6
var lids: Array[Vector3] = []           # where the bone that fits each one lies
var stacks: Array[Vector3] = []         # bones leaning together, ready to come down
var hold := 99.0                        # this far from the middle the ground still stands
var next := 99.0                        # and how far it will once the warning is over
var walls: Array = []                   # [from, to] in x and p, for the bones to be stacked along
var doors: Array[Vector2] = []
var tunnels: Array[Tunnel] = []
var perches: Array[Block] = []
var rooms: Array[Vector3] = []
var starts: Array[Vector3] = []
var tombs: Array = []                   # [x, p, yaw, size]
var skull: Block

func _init() -> void:
	bare = true; to_sun = Vector3(.42, .62, -.66).normalized(); grid(-46, -46, 92, 92, .8, _shape)
	for j in 3: for i in 3: rooms.append(_at((i - 1) * ROOM, (j - 1) * ROOM))
	var n := 0
	for along in 2: for w in 2: for s in 3:       # walls between rooms: which way, which of the two, which third
		var c := (s - 1) * ROOM; var off := (w * 2 - 1) * ROOM * .5; var door: float = [-4.6, 4.6, 0.0, 4.6, -4.6, 0.0][(n * 5 + along) % 6]; var tun := INF
		if s != 1 and w == (s / 2 + along) % 2: tun = -door if door else 5.2
		var P := func(u: float) -> Vector2: return Vector2(c + u, off) if along == 0 else Vector2(off, c + u)
		doors.append(P.call(door)); var gaps := [[door - DOOR, door + DOOR]]
		if tun != INF: gaps.append([tun - Tunnel.WIDE, tun + Tunnel.WIDE]); _tunnel(P.call(tun), 0.0 if along == 0 else PI / 2)
		if n % 2 == 0:
			for k in [7, -7, 6, -6, 3, -3, 0]:
				if absf(k - door) < DOOR + 1.6 or tun != INF and absf(k - tun) < 2.6: continue
				var q: Vector2 = P.call(float(k)); cracks.append([q, Vector2(0, 1) if along == 0 else Vector2(1, 0)]); gaps.append([k - CRACK, k + CRACK]); break
		gaps.sort_custom(func(a, b): return a[0] < b[0]); var u := -ROOM * .5 + THICK
		for g in gaps + [[ROOM * .5 - THICK, 0.0]]:
			if g[0] - u > .3: _wall(P.call(u), P.call(g[0]))
			u = g[1]
		n += 1
	for x in [-10, 10]: for p in [-10, 10]: var b := add_block(x, p, Vector2(1.15, 1.15), TALL + .8)
	for s in [-1, 1]: walls.append([Vector2(-HALF - .5, s * (HALF + .7)), Vector2(HALF + .5, s * (HALF + .7))]); walls.append([Vector2(s * (HALF + .7), -HALF - .5), Vector2(s * (HALF + .7), HALF + .5)])
	skull = add_block(0, 0, Vector2(2.1, 3.0), 3.0, .4)
	# Round something in the middle of every room there is always a way round
	var R := RandomNumberGenerator.new(); R.seed = 8
	for k in 9:
		if k == 4: continue
		var c := rooms[k]; var a := R.randf() * TAU
		if k % 2: for i in 3: var v := Vector2.from_angle(a + i * TAU / 3) * 4.4; _tomb(c.x + v.x, -c.z + v.y, R.randf() * TAU, R.randf_range(1.5, 2.0))
		else:
			_tomb(c.x + cos(a) * 3.6, -c.z + sin(a) * 3.6, a, 1.9); _tomb(c.x + cos(a + 2.4) * 4.6, -c.z + sin(a + 2.4) * 4.6, a + 1.0, 1.7)
			add_rock(c.x + cos(a - 1.7) * 4.8, -c.z + sin(a - 1.7) * 4.8, 1.3, 1.5, R.randi() % 5, a)
		if k in [0, 2, 6, 8, 1, 7]: perches.append(add_block(c.x, -c.z, Vector2(1.5, 1.2), PERCH, a + .6))
	for t in STATUES: add_block(t.x, t.y, Vector2(.62, .62), 3.4, t.z)
	for r in rooms: for i in 4: var a := i * TAU / 4 + PI / 4; starts.append(_at(r.x + cos(a) * 9.2, -r.z + sin(a) * 9.2))
	_burrows()

## Ten ways down, six bones to put over them, and stacks to knock into.
func _burrows() -> void:
	for k in [0, 2, 3, 5, 6, 8]:
		var c := rooms[k]; var h := _free(c, 2.2, 1.7, 1.0 + k); holes.append(h); lids.append(_free(h, 2.6, 1.0, 2.0 + k * 1.7, h))
	for v in [Vector2(6.2, 6.4), Vector2(-6.4, 6.2), Vector2(-6.2, -6.4), Vector2(6.4, -6.2)]: holes.append(_at(v.x, v.y))
	for k in 9:
		if k != 4: stacks.append(_free(rooms[k], 5.8, 1.1, k * 2.3))
## The nearest clear spot round c, starting `far` out and looking round from angle a.
func _free(c: Vector3, far: float, pad: float, a: float, seen_from := Vector3.INF) -> Vector3:
	for ring in 5: for i in 16:
		var v := Vector2.from_angle(a + i * TAU / 16) * (far + ring * .7); var q := _at(c.x + v.x, -c.z + v.y)
		if in_block(q, pad) or rocks.any(func(k): return Vector2(k.pos.x - q.x, k.pos.z - q.z).length() < k.r * 1.2 + pad): continue
		if holes.any(func(h): return h.distance_to(q) < 2.2) or lids.any(func(h): return h.distance_to(q) < 2.6): continue
		if seen_from != Vector3.INF and not sight(seen_from + Vector3(0, .3, 0), q + Vector3(0, .3, 0)): continue
		return q
	return _at(c.x + far, -c.z)

func _at(x: float, p: float) -> Vector3: return Vector3(x, height(x, -p), -p)
func _shape(x: float, p: float) -> float:
	var out := maxf(absf(x), absf(p)) - HALF - 1.5
	return .16 * sin(x * .23 + .7) * cos(p * .27) + .05 * sin(x * .8) * sin(p * .7) + (smoothstep(0.0, 13.0, out) * (3.4 + 1.6 * sin(x * .21) * cos(p * .17)) if out > 0 else 0.0)
func _wall(a: Vector2, b: Vector2) -> void:
	var m := (a + b) * .5; var d := (b - a).abs() * .5; walls.append([a, b]); add_block(m.x, m.y, Vector2(maxf(d.x, THICK), maxf(d.y, THICK)), TALL)
func _tomb(x: float, p: float, yaw: float, s: float) -> void: tombs.append([x, p, yaw, s]); add_block(x, p, Vector2(s * .42, .30), s, yaw)
func _tunnel(q: Vector2, yaw: float) -> void:
	var t := Tunnel.new(); t.pos = _at(q.x, q.y); t.yaw = yaw; var side := Vector2(1, 0) if yaw == 0.0 else Vector2(0, 1); var run := side.orthogonal().abs()
	for s in [-1, 1]: for e in [-1, 1]: var c: Vector2 = q + side * s * (Tunnel.WIDE + .45) + run * e * (THICK + (Tunnel.LONG - THICK) * .5); add_block(c.x, c.y, (side * .45 + run * (Tunnel.LONG - THICK) * .5), 1.6)
	add_roof(q.x, t.pos.y + 1.35, q.y, yaw, 0.0, Tunnel.WIDE + .5, Tunnel.LONG); tunnels.append(t)

## The crack this spot is in, if any.
func crack(q: Vector3, pad := 0.0) -> Array:
	for c in cracks:
		var d := Vector2(q.x, -q.z) - (c[0] as Vector2); var w: Vector2 = c[1]
		if absf(d.dot(w)) < CRACK_LONG and absf(d.dot(w.orthogonal())) < CRACK + pad: return c
	return []
func bulge(q: Vector3) -> float: return 0.0 if crack(q, .3) else .34
func ceiling(x: float, z: float) -> float: return height(x, z) + CRACK_TALL if crack(Vector3(x, 0, z), .3) else 1e6
func deadly(x: float, z: float) -> bool: return x * x + z * z > hold * hold

func sandy(x: float, z: float) -> bool: return kind(x, -z) == 0
## 0 grave soil, 1 dry mud where feet have been, 2 flagstones, 3 gravel along the walls
func kind(x: float, p: float) -> int:
	if maxf(absf(x), absf(p)) > HALF - 1.4: return 3
	if absf(x) < 8.6 and absf(p) < 8.6: return 2
	for d in doors: if d.distance_to(Vector2(x, p)) < 3.8 + .7 * sin(x * 2.0 + p): return 1
	if minf(absf(absf(x) - 10), absf(absf(p) - 10)) < 1.7: return 3
	return 0
func lumps(x: float, z: float) -> float: return [1.0, .5, .1, .7][kind(x, -z)]
func fence(q: Vector3) -> Vector3: q.x = clampf(q.x, -HALF, HALF); q.z = clampf(q.z, -HALF, HALF); return q
func reach(_p: float) -> float: return HALF
func ends() -> Vector2: return Vector2(-HALF, HALF)
