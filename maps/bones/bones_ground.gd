class_name BonesGround extends Ground
## Nine rooms walled in with bones. Every wall between two rooms has a doorway that is
## always open, so there is no dead end anywhere. Four of them also have a crawlway too
## tight for anything risen, until somebody stays in it too long.
const HALF := 30.0
const STATUES := [Vector3(-15, -26.8, 2.4), Vector3(26.5, 15, .9), Vector3(15.5, 27, -.5)]     # x, p and which way each faces
const ROOM := 20.0
const THICK := .75
const TALL := 2.5
const DOOR := 2.6                       # half as wide as a doorway
const PERCH := .64                      # a leap gets you up; the risen cannot leap
class Tunnel:
	var pos := Vector3.ZERO
	var yaw := 0.0                      # which way it runs
	var plug: Block                     # what comes down
	const LONG := 2.7                   # half its length
	const WIDE := .85                   # and half its width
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
	t.plug = add_block(q.x, q.y, side * Tunnel.WIDE + run * Tunnel.LONG, 1.5); t.plug.on = false
	add_roof(q.x, t.pos.y + 1.35, q.y, yaw, 0.0, Tunnel.WIDE + .5, Tunnel.LONG); tunnels.append(t)

## The crawlway this spot is in, if any.
func crawl(q: Vector3, pad := 0.0) -> Tunnel:
	for t in tunnels:
		var d := Vector2(q.x - t.pos.x, t.pos.z - q.z).rotated(-t.yaw).abs(); if d.x < Tunnel.WIDE + pad and d.y < Tunnel.LONG + pad: return t
	return null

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
