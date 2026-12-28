class_name BurrowView extends RefCounted
## Builds what a burrow looks like from its numbers (sim/burrow.gd), so that walls
## seen and walls felt are the same ones.
static func _noise(p: Vector3) -> float: return sin(p.x * 2.3 + p.z * 1.7) * sin(p.y * 3.1 + p.x * 1.3) * .5 + sin(p.z * 4.7 + p.y * 2.9) * .25

static func _over(s: float, l: float) -> float: return Burrow.roof(s, l) - Burrow.sink(s)
static func inside(b: Burrow) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var H := Burrow.HALF; var J := Burrow.MIDDLE - sqrt(Burrow.ROOM * Burrow.ROOM - H * H)
	# A point on the skin: how far in, how far right, and how far up between floor and roof
	var put := func(s: float, l: float, u: float, day: float, wall: bool) -> void:
		var p := b.at(s, l); var top: float = b.surface.call(p.x, p.z) + .02 if s <= Burrow.TRENCH + .001 and day > 0 else p.y + Burrow.roof(s, l)
		var y := lerpf(p.y, top, u); var o := Vector3(p.x, y, p.z); var bulge := _noise(o) * .035
		if wall and u > 0 and u < 1 and s > Burrow.TRENCH: var q := Vector2(s - Burrow.MIDDLE, l); var out := (b.dir * q.x + b.right * q.y).normalized() if s > J else b.right * signf(l); o += out * (.06 * sin(u * PI) + bulge)
		var k := 1.0 if s <= .6 else exp(-(s - .6) / 1.9); var ao := .55 + .45 * smoothstep(0.0, .35, minf(u, 1.0 - u)) if u > 0 and u < 1 else .75
		var N := b.up(s)
		if wall: N = b.right * -signf(l) if s <= J + .01 else (b.dir * (Burrow.MIDDLE - s) - b.right * l).normalized()
		elif u > 0: var e := .12; N = (Vector3.DOWN + b.dir * (_over(s + e, l) - _over(s - e, l)) / (2 * e) + b.right * (_over(s, l + e) - _over(s, l - e)) / (2 * e)).normalized()
		st.set_normal(N); st.set_color(Color(k, ao, 0)); st.add_vertex(o)
	var quad := func(a: Array, c: Array, d: Array, e: Array) -> void: var w: bool = a[2] != d[2]; for v in [a, c, d, d, c, e]: put.call(v[0], v[1], v[2], v[3], w)
	# Tunnel
	var S := [0.0, .4, .8, 1.25, Burrow.TRENCH]; for i in 12: S.append(lerpf(Burrow.TRENCH, J, (i + 1) / 12.0))
	for i in S.size() - 1:
		var a: float = S[i]; var c: float = S[i + 1]; var open := 1.0 if c <= Burrow.TRENCH + .001 else 0.0
		for k in 6:
			var l0 := lerpf(-H, H, k / 6.0); var l1 := lerpf(-H, H, (k + 1) / 6.0); quad.call([a, l0, 0.0, open], [c, l0, 0.0, open], [a, l1, 0.0, open], [c, l1, 0.0, open])
			if open == 0.0: quad.call([a, l0, 1.0, 0.0], [c, l0, 1.0, 0.0], [a, l1, 1.0, 0.0], [c, l1, 1.0, 0.0])
		for side: float in [-H, H]: for k in 4: quad.call([a, side, k / 4.0, open], [c, side, k / 4.0, open], [a, side, (k + 1) / 4.0, open], [c, side, (k + 1) / 4.0, open])
	# Room: round, with a doorway
	var a0 := asin(H / Burrow.ROOM); var N := 30
	var at := func(i: int, r: float) -> Vector2: var g := lerpf(PI + a0, 3.0 * PI - a0, i / float(N)); return Vector2(Burrow.MIDDLE + cos(g) * r, sin(g) * r)
	for i in N:
		for k in 7:
			var r0 := Burrow.ROOM * sin(k / 7.0 * PI / 2); var r1 := Burrow.ROOM * sin((k + 1) / 7.0 * PI / 2); var p: Vector2 = at.call(i, r0); var q: Vector2 = at.call(i, r1); var m: Vector2 = at.call(i + 1, r0); var n: Vector2 = at.call(i + 1, r1)
			for u in [0.0, 1.0]: quad.call([p.x, p.y, u, 0.0], [q.x, q.y, u, 0.0], [m.x, m.y, u, 0.0], [n.x, n.y, u, 0.0])
		var p: Vector2 = at.call(i, Burrow.ROOM); var m: Vector2 = at.call(i + 1, Burrow.ROOM)
		for k in 3: quad.call([p.x, p.y, k / 3.0, 0.0], [m.x, m.y, k / 3.0, 0.0], [p.x, p.y, (k + 1) / 3.0, 0.0], [m.x, m.y, (k + 1) / 3.0, 0.0])
	for k in 7:                 # the slice between the doorway and the middle
		var r0 := Burrow.ROOM * sin(k / 7.0 * PI / 2); var r1 := Burrow.ROOM * sin((k + 1) / 7.0 * PI / 2); var p: Vector2 = at.call(0, r0); var q: Vector2 = at.call(0, r1); var m: Vector2 = at.call(N, r0); var n: Vector2 = at.call(N, r1)
		for u in [0.0, 1.0]: quad.call([p.x, p.y, u, 0.0], [q.x, q.y, u, 0.0], [m.x, m.y, u, 0.0], [n.x, n.y, u, 0.0])
	st.index(); return st.commit()

## The lip over the mouth and the sand thrown up along the sides, in daylight.
static func lip(b: Burrow) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var H := Burrow.HALF; var T := Burrow.TRENCH
	var add := func(p: Vector3) -> void: st.set_uv(Vector2(p.x + p.y * .7, p.z + p.y * .5) * .4); st.add_vertex(p)
	var quad := func(a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void: for v in [a, c, d, d, c, e]: add.call(v)
	var berm := func(i: int, k: int, side: float) -> Vector3:
		var s := i / 9.0 * (T + .25); var u := sin(minf(i / 9.0 * 1.25, 1.0) * PI / 2); var l: float = H + [-.02, .10, .28, .62][k] * (.75 + .25 * u) + _noise(Vector3(s * 3.0, side, k)) * .04; var p := b.mouth + b.dir * s + b.right * l * side
		p.y = b.surface.call(p.x, p.z) + [-.10, .17, .13, -.10][k] * u * (1.0 + _noise(Vector3(s * 5.0, k, side)) * .5); return p
	for side: float in [-1.0, 1.0]: for i in 9: for k in 3: quad.call(berm.call(i, k, side), berm.call(i + 1, k, side), berm.call(i, k + 1, side), berm.call(i + 1, k + 1, side))
	var arch := func(i: int, k: int) -> Vector3:       # under the arch, out over the lip and back down to the sand
		var l := lerpf(-H - .1, H + .1, i / 10.0); var c := 1.0 - pow(absf(i / 5.0 - 1.0), 2.0); var s: float = T + [.35, .0, -.16, .02, .75][k]; var p := b.mouth + b.dir * s + b.right * l
		var under := b.floor_at(T) + Burrow.roof(T, clampf(l, -H, H)); var top: float = b.surface.call(p.x, p.z)
		p.y = [under + .02, under - .01, lerpf(under, maxf(top, under), .55), maxf(top, under) + .12 + .10 * c, top - .08][k] + _noise(p * 2.0) * .03; return p
	for i in 10: for k in 4: quad.call(arch.call(i, k), arch.call(i + 1, k), arch.call(i, k + 1), arch.call(i + 1, k + 1))
	st.index(); st.generate_normals(); return st.commit()
