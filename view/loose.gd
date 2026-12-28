class_name Loose extends Node3D
## Things lying about that get kicked, blown and thrown: driftwood, bottles, small bones,
## stones. They are only for show. Nobody in the match is slowed or blocked by one.

class Bit:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var b := Basis()
	var w := Vector3.ZERO            # spin
	var k := 0                       # which kind
	var size := 1.0
	var still := true
	var quiet := 0.0

# name: [radius it rolls on, how easily it moves, is it long, sound pitch]
const KINDS := {stick = [.055, 1.0, true, 1.5], nut = [.15, .75, false, .9], shell = [.06, 1.3, false, 2.0], bottle = [.075, 1.0, true, 1.9], ball = [.34, 2.2, false, .8], lime = [.075, 1.3, false, 1.5], cup = [.08, 1.5, true, 1.7], bone = [.07, 1.0, true, 1.4], stone = [.10, .7, false, 1.2]}
const NEAR := 26.0
var main: Node3D
var bits: Array[Bit] = []
var names: Array[String] = []
var mms: Array[MultiMesh] = []
var cells := {}

## list: how many of each kind, for a map to say.
func lay(m: Node3D, list: Dictionary) -> void:
	main = m; var c: Ground = m.course; var R := RandomNumberGenerator.new(); R.seed = 77; var e := c.ends()
	for n in list:
		var k := names.size(); names.append(n); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _mesh(n); mm.instance_count = 48; mm.visible_instance_count = 0; mms.append(mm)
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); o.material_override = _mat(n); add_child(o)
		var left: int = list[n]; var tries := 0
		while left > 0 and tries < 4000:
			tries += 1; var p := R.randf_range(maxf(e.x, -90.0), e.y); var x := R.randf_range(-1, 1) * minf(c.reach(p) - 3.0, 90.0); var q := Vector3(x, c.height(x, -p), -p)
			if c.deadly(x, -p) or c.fence(q).distance_squared_to(q) > .01 or c.has_sea(x, p) and q.y < 1.0 or c.blocks and c.in_block(q, .5) or c.push(q + Vector3(0, .1, 0), .3) != q + Vector3(0, .1, 0): continue
			var b := Bit.new(); b.k = k; b.size = R.randf_range(.8, 1.25); b.p = q + Vector3(0, KINDS[n][0] * b.size, 0); b.b = Basis(Vector3.UP, R.randf() * TAU); if not KINDS[n][2]: b.b = b.b * Basis(Vector3.RIGHT, R.randf() * TAU) if n != "shell" else b.b
			bits.append(b); left -= 1

func shove(p: Vector3, radius: float, power: float) -> void:
	for b in bits:
		var d := b.p - p; var l := d.length(); if l > radius: continue
		var k: float = (1.0 - l / radius) * power * KINDS[names[b.k]][1]; b.v += (d / (l + .2) * 8.0 + Vector3(0, 6.5, 0)) * k * randf_range(.6, 1.3); b.w = main.fx.rnd(14.0) * k; b.still = false; b.quiet = 0.0

func step(dt: float) -> void:
	if dt <= 0 or bits.is_empty(): return
	dt = minf(dt, .034); var c: Vector3 = main.cam_pos; var sim: MatchSim = main.sim; var near: Array[Bit] = []; var push: Array = []
	for b in bits: if b.p.distance_squared_to(c) < NEAR * NEAR: near.append(b)
	if near.is_empty(): return
	for r in sim.runners: if r.st in [MatchSim.S.RUN, MatchSim.S.SWIM] and r.pos.distance_squared_to(c) < 900.0: push.append([r.pos, r.vel, .42 * r.size])
	if sim.herd: for x in sim.herd.all: if x.st == Herd.H.RUN and x.pos.distance_squared_to(c) < 900.0: push.append([x.pos, x.vel, .42])
	for q in sim.preds: if q.pos.distance_squared_to(c) < 900.0 and q.kind != MatchSim.K.HAWK: push.append([q.pos, q.vel, .5])
	var g := sim.weather.gust
	for b in near:
		var K: Array = KINDS[names[b.k]]; var rad: float = K[0] * b.size
		for o in push:
			var dx: float = b.p.x - o[0].x; var dz: float = b.p.z - o[0].z; var R: float = o[2] + rad; var d2 := dx * dx + dz * dz
			if d2 > R * R or absf(b.p.y - o[0].y) > .9: continue
			var l := sqrt(d2) + .001; var n := Vector3(dx / l, 0, dz / l); var into: float = (o[1] - b.v).dot(n); b.p += n * (R - l) * .6
			if into > .4: b.v += n * into * 1.05 * minf(K[1], 1.4) + Vector3(0, minf(into * .30, 2.6), 0); b.w = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * into * 1.8; b.still = false; b.quiet = 0.0
			if into > 3.0 and b.p.distance_to(c) < 12.0: main.snd.at("thud", b.p, -13, K[3])
		if b.still and g.length() * float(K[1]) < 11.0: continue
		if b.still: b.still = false; b.quiet = 0.0
		b.v += (Vector3(0, -15.0, 0) + g * .30 * float(K[1])) * dt; b.p += b.v * dt; if b.w.length() > .01: b.b = Basis(b.w.normalized(), b.w.length() * dt) * b.b
		var y: float = main.ground_h.call(b.p.x, b.p.z) + rad; var on := false
		if b.p.y < y:
			var n: Vector3 = main.course.normal(b.p.x, b.p.z); var into := b.v.dot(n); on = true; b.p.y = y
			if into < 0: b.v -= n * into * (1.35 if into < -2.0 else 1.0)
			var drag := exp(-dt * (1.4 if names[b.k] == "ball" else 3.4)); b.v *= drag
			if K[2]:                          # long things roll about their length and lie flat
				var a := b.b.z; var flat := (a - n * a.dot(n)).normalized(); b.b = Basis(Quaternion(a, a.lerp(flat, .18).normalized())) * b.b; b.w = flat * b.v.dot(flat.cross(n)) / rad * -1.0
			elif names[b.k] != "shell": b.w = n.cross(b.v) / rad
			else: b.w *= .8
		var o := (main.course as Ground).push(b.p, rad)
		if o != b.p: var n := (o - b.p).normalized(); b.v -= n * minf(b.v.dot(n), 0.0) * 1.4; b.p = o; on = on or n.y > .5
		b.quiet = b.quiet + dt if on and b.v.length() < .25 else 0.0
		if b.quiet > .4: b.still = true; b.v = Vector3.ZERO; b.w = Vector3.ZERO; b.b = b.b.orthonormalized()

func draw() -> void:
	var n := PackedInt32Array(); n.resize(mms.size()); var c: Vector3 = main.cam_pos; var f: Vector3 = main.cam.global_basis.z
	for b in bits:
		var d := b.p - c; if d.length_squared() > 2500.0 or d.dot(f) > 1.0 or n[b.k] >= 48: continue
		mms[b.k].set_instance_transform(n[b.k], Transform3D(b.b.scaled(Vector3.ONE * b.size), b.p)); mms[b.k].set_instance_color(n[b.k], Color.WHITE); n[b.k] += 1
	for i in mms.size(): mms[i].visible_instance_count = n[i]; (get_child(i) as Node3D).visible = n[i] > 0

# --- What they are made of -------------------------------------------------------
static func _mat(n: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = {bottle = .12, ball = .35, lime = .4, cup = .5}.get(n, .9); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if n == "bottle": m.metallic = .15
	if n in ["stick", "nut", "bone", "stone"]: m.albedo_texture = load("res://maps/bones/art/%s.jpg" % ("bone" if n == "bone" else "soil" if n == "nut" else "gravel" if n == "stone" else "bone")); m.uv1_scale = Vector3(1, 1, 1) * (.6 if n == "stone" else 1.0)
	return m

## Turned on a lathe about z: [[radius, z, colour], ...]
static func _turn(P: Array, n := 14, bend := 0.0, rough := 0.0) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var R := RandomNumberGenerator.new(); R.seed = 5; var ring := []
	for q in P:
		var o := []; for k in n: var a := k * TAU / n; var r: float = q[0] * (1.0 + R.randf_range(-rough, rough)); o.append(Vector3(cos(a) * r + bend * sin(q[1] * 5.0), sin(a) * r, q[1]))
		o.append(o[0]); ring.append(o)
	for i in P.size() - 1: for k in n: for v in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]: st.set_color(P[v[0]][2]); st.set_uv(Vector2(v[1] / float(n), P[v[0]][1] * 1.4)); st.add_vertex(ring[v[0]][v[1]])
	st.index(); st.generate_normals(); return st.commit()
static func _round(r: float, col: Callable, n := 18, rows := 11, tall := 1.0) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows: for k in n:
		for v in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
			var a: float = v[0] * PI / rows; var b: float = v[1] * TAU / n; st.set_color(col.call((k + .5) / n, (i + .5) / rows)); st.set_uv(Vector2(v[1] / float(n), v[0] / float(rows))); var d := Vector3(sin(a) * cos(b), cos(a) * tall, sin(a) * sin(b)); st.set_normal(d.normalized()); st.add_vertex(d * r)
	return st.commit()
static func _mesh(n: String) -> Mesh:
	var W := Color.WHITE
	match n:
		"stick": var c := Color(.62, .54, .45); return _turn([[.012, -.52, c], [.045, -.46, c], [.058, -.2, c], [.05, .1, c * .9], [.042, .36, c], [.01, .50, c * .8]], 11, .03, .07)
		"nut": return _round(.15, func(_a, _b): return Color(.62, .42, .26), 16, 11, 1.12)
		"shell": var a := Color(.95, .80, .68); var b := Color(.80, .52, .42); return _turn([[.004, -.10, b], [.022, -.07, a], [.030, -.055, b], [.045, -.02, a], [.055, -.01, b], [.072, .03, a], [.066, .07, b], [.03, .10, a], [.004, .11, b]], 12, .03, .05)
		"bottle": var g := Color(.10, .34, .20); var l := Color(.90, .86, .74); return _turn([[.004, -.21, g], [.07, -.21, g], [.075, -.18, g], [.076, -.10, l], [.076, .02, l], [.075, .05, g], [.03, .13, g], [.026, .21, g], [.031, .215, W * .8], [.031, .235, W * .8], [.002, .236, W * .8]], 16)
		"ball": return _round(.34, func(a, _b): return [Color(.92, .16, .12), W, Color(.10, .36, .80), W, Color(.98, .78, .12), W][int(a * 6.0) % 6], 24, 14)
		"lime": return _round(.075, func(_a, b): return Color(.36, .56, .10) if b > .08 and b < .92 else Color(.5, .45, .2), 14, 9, 1.15)
		"cup": var r := Color(.86, .12, .10); return _turn([[.002, -.10, r], [.055, -.10, r], [.075, .09, r], [.082, .10, W], [.075, .10, W], [.053, -.09, W], [.002, -.09, W]], 16)
		"bone": return BonesWorld._long_bone(.78, .075)
	var a := (World.small_stone() as ArrayMesh).surface_get_arrays(0); var V: PackedVector3Array = a[0]; for i in V.size(): V[i] *= .24
	a[0] = V; var C := PackedColorArray(); C.resize(V.size()); C.fill(Color(.9, .86, .82)); a[Mesh.ARRAY_COLOR] = C; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
