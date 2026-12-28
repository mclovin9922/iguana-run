class_name BonesWorld extends ArenaWorld
## A graveyard of giants under a big moon.
const A := "res://maps/bones/art/"
const BONE := Vector4(1.16, 1.05, .82, 1)
var yard: BonesGround:
	get: return course as BonesGround
var plugs: Array[MeshInstance3D] = []
var slabs: Array[MeshInstance3D] = []
var wall_of_fog: MeshInstance3D
var crowns: Array[MeshInstance3D] = []

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 170.0, sky_e = .42, sand = Color(.30, .29, .27), sun = Color(.56, .74, 1.0), sun_e = 1.7, amb = Color(.30, .44, .74), amb_e = 1.4, fog = Color(.055, .10, .17), fog_d = .014, tone = 1.15}
	last_look = {sun = Color(.62, 1.0, .72), sun_e = 1.25, amb = Color(.32, .62, .50), amb_e = 1.2, fog = Color(.06, .19, .13), fog_d = .022, sky_e = .28}
func floors() -> Array: return [[A + "soil", .24, Color(.50, .50, .54), false], [A + "mud", .17, Color(.62, .62, .66), true], [A + "slabs", .20, Color(.62, .64, .68), true], [A + "gravel", .22, Color(.80, .78, .80), true]]
func kinds(x: float, p: float) -> int: return yard.kind(x, p)
func dust(P: Vector3) -> Color: return Color(.32, .31, .29) if yard.kind(P.x, -P.z) < 2 else Color(.42, .42, .42)
func underfoot(P: Vector3) -> String: return "sand" if yard.kind(P.x, -P.z) == 0 else "rock"
func beds(_at_: Vector3) -> Dictionary: return {wind = .42, surf = 0.0, gulls = 0.0, scurry = .08}

func dress() -> void:
	_rocks(false); var R := RandomNumberGenerator.new(); R.seed = 21; var bone := {tint = BONE, rough = .72, base_tex = load(A + "bone.jpg")}
	# Walls: long bones laid one on another, with a rib standing up out of them here and there
	var logs: Array[Transform3D] = []; var ribs: Array[Transform3D] = []; var knobs: Array[Transform3D] = []; var cores: Array[Transform3D] = []
	for w in yard.walls:
		var a: Vector2 = w[0]; var b: Vector2 = w[1]; var l := a.distance_to(b); var u := (b - a) / l; var side := u.orthogonal(); var yaw := atan2(u.x, u.y); var outer := maxf(absf(a.x), absf(a.y)) > 30.2 and maxf(absf(b.x), absf(b.y)) > 30.2 and (absf(a.x - b.x) < .1 and absf(a.x) > 30 or absf(a.y - b.y) < .1 and absf(a.y) > 30)
		for row in (5 if outer else 4):
			var n := maxi(1, roundi(l / R.randf_range(3.4, 4.6))); var step := l / n
			for i in n: for s in ([-1, 1] if row < (4 if outer else 3) else [0]):
				var c: Vector2 = a + u * step * (i + .5) + side * s * (.42 - row * .07); var y := .40 + row * .60
				var B := Basis(Vector3.UP, -yaw + PI + R.randf_range(-.05, .05)) * Basis(Vector3.RIGHT, R.randf_range(-.03, .03)) * Basis(Vector3.BACK, R.randf() * TAU); var t := R.randf_range(.88, 1.12)
				logs.append(Transform3D(B * Basis.from_scale(Vector3(t, t, (step + .25) / 4.0)), Vector3(c.x, course.height(c.x, -c.y) + y, -c.y)))
		cores.append(Transform3D(Basis(Vector3.UP, -yaw + PI) * Basis.from_scale(Vector3(.60, 1.9 if not outer else 2.4, l)), Vector3((a.x + b.x) * .5, course.height((a.x + b.x) * .5, -(a.y + b.y) * .5) + (.8 if not outer else 1.1), -(a.y + b.y) * .5)))
		if l > 3.0:
			var n := int(l / (6.0 if outer else 5.0))
			for i in n: var c: Vector2 = a + u * l * (i + .5) / n; var k := R.randf_range(.8, 1.25) * (1.5 if outer else 1.0); var turn := yaw + (PI if (i % 2 == 0) != outer or false else 0.0); ribs.append(Transform3D(Basis(Vector3.UP, -turn).scaled(Vector3.ONE * k), Vector3(c.x, course.height(c.x, -c.y) - .2, -c.y)))
	for x in [-10, 10]: for p in [-10, 10]: knobs.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU), Vector3(x, course.height(x, -p) - .1, -p)))
	_scatter(BoxMesh.new(), prop_mat(null, {base_tex = load(A + "bone.jpg"), tint = Vector4(.50, .44, .34, 1), rough = 1.0}), cores); _scatter(_long_bone(4.0, .50), prop_mat(null, bone), logs); _scatter(_rib(), prop_mat(null, bone), ribs); _scatter(_spine(), prop_mat(null, bone), knobs)
	put(A + "skull.glb", [[yard.skull.pos + Vector3(0, -.7, 0), yard.skull.yaw, Vector3(0, 0, 7.6)]], {tint = Vector4(1.25, 1.2, 1.1, 1), rough = .7})
	put(A + "tomb.glb", yard.tombs.map(func(t): return [Vector3(t[0], course.height(t[0], -t[1]) - .1, -t[1]), t[2] + PI / 2, Vector3(0, t[3] + .1, 0)]), {rough = .9, tint = Vector4(1.1, 1.1, 1.12, 1)})
	put(A + "statue.glb", BonesGround.STATUES.map(func(t): return [Vector3(t.x, course.height(t.x, -t.y), -t.y), t.z, Vector3(0, 3.6, 0)]))
	put(A + "whale.glb", [[Vector3(-6, 1.0, -45), PI / 2, Vector3(0, 0, 46)]], {tint = Vector4(1.1, 1.05, .95, 1), bump = 0.0})
	put(A + "horse.glb", [[Vector3(-44, 1.5, 6), PI / 2, Vector3(0, 13, 0)], [Vector3(8, 1.5, 45), PI, Vector3(0, 12, 0)]], {tint = BONE, bump = 0.0})
	# The crawlways are ribcages. When one goes, this is what comes down
	var hoops: Array[Transform3D] = []; var heap := _heap(R)
	for t in yard.tunnels:
		for i in 6: hoops.append(Transform3D(Basis(Vector3.UP, t.yaw), t.pos + Vector3(0, -.05, (i - 2.5) * .98).rotated(Vector3.UP, t.yaw)))
		var o := solid(heap, Transform3D(Basis(Vector3.UP, t.yaw), t.pos), {tint = BONE * .9, rough = .85, base_tex = load(A + "bone.jpg")}); o.visible = false; plugs.append(o)
	_scatter(_hoop(), prop_mat(null, bone), hoops)
	var bm := BoxMesh.new(); bm.size = Vector3(3.0, BonesGround.PERCH, 2.4)
	for b in yard.perches: slabs.append(solid(_slab(R), Transform3D(Basis(Vector3.UP, b.yaw), b.pos), {tint = Vector4(1.25, 1.25, 1.25, 1), rough = .85, base_tex = load(A + "gravel.jpg")}))
	wall_of_fog = beam(Color(.25, 1.0, .55), 1.0, 16.0)

# --- Bones --------------------------------------------------------------------------
## A tube through points, with a radius at each.
static func _tube(st: SurfaceTool, P: PackedVector3Array, r: PackedFloat32Array, n := 9, tw := 0.0) -> void:
	var ring := []; var N := Vector3.RIGHT
	for i in P.size():
		var d := (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]).normalized(); if absf(d.dot(N)) > .9: N = Vector3.UP
		N = (N - d * N.dot(d)).normalized(); var B := d.cross(N); var o := PackedVector3Array()
		for k in n + 1: var a := k * TAU / n + tw; o.append(P[i] + (N * cos(a) + B * sin(a)) * r[i] * (1.0 + .10 * sin(a * 3.0 + i)))
		ring.append(o)
	var l := 0.0
	for i in P.size() - 1:
		var l2 := l + P[i].distance_to(P[i + 1])
		for k in n: for v in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]: st.set_uv(Vector2(v[1] / float(n) * 1.0, (l if v[0] == i else l2) * .30)); st.add_vertex(ring[v[0]][v[1]])
		l = l2
static func _done_mesh(st: SurfaceTool) -> Mesh: st.index(); st.generate_normals(); return st.commit()
## A smooth lump: rings from pole to pole, close together where it curves most.
static func _ball(st: SurfaceTool, c: Vector3, r: Vector3) -> void:
	var at := func(i: int, k: int) -> Vector3: var a := i * PI / 9; var b := k * TAU / 14; return Vector3(sin(a) * cos(b) * r.x, -cos(a) * r.y, sin(a) * sin(b) * r.z)
	for i in 9: for k in 14: for v in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
		var q: Vector3 = at.call(v[0], v[1]); st.set_uv(Vector2(v[1] / 14.0, v[0] / 9.0 * .5)); st.add_vertex(c + q)
static func _long_bone(l: float, r: float) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var P := PackedVector3Array(); var W := PackedFloat32Array()
	for i in 15: var u := i / 14.0; P.append(Vector3(.05 * sin(u * PI), 0, (u - .5) * l * .97)); W.append(r * (.74 + .20 * pow(absf(u - .5) * 2.0, 5.0)))
	_tube(st, P, W, 14)
	for e in [-1, 1]:          # two knuckles and the hollow between them
		_ball(st, Vector3(0, 0, e * l * .478), Vector3(r * .92, r * .80, r * .46))
		for s in [-1, 1]: _ball(st, Vector3(s * r * .46, .0, e * l * .492), Vector3(r * .60, r * .74, r * .62))
	return _done_mesh(st)
static func _rib() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var P := PackedVector3Array(); var W := PackedFloat32Array()
	for i in 13: var u := i / 12.0; var a := u * 2.25; P.append(Vector3(2.5 * (1.0 - cos(a)) - .1, 4.4 * sin(a), .3 * sin(u * 2.6))); W.append(lerpf(.30, .05, u * u))
	_tube(st, P, W, 12); return _done_mesh(st)
static func _hoop() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var P := PackedVector3Array(); var W := PackedFloat32Array()
	for i in 17: var a := lerpf(-.35, PI + .35, i / 16.0); P.append(Vector3(cos(a) * 1.12, .22 + sin(a) * 1.25, 0)); W.append(.13 - .03 * absf(i - 8) / 8.0)
	_tube(st, P, W, 8); return _done_mesh(st)
static func _spine() -> Mesh:       # a stack of vertebrae, where walls meet
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var y := .4 + i * .74; var r := 1.05 - i * .10; _tube(st, PackedVector3Array([Vector3(0, y - .34, 0), Vector3(0, y - .30, 0), Vector3(0, y, 0), Vector3(0, y + .30, 0), Vector3(0, y + .34, 0)]), PackedFloat32Array([.01, r, r * .78, r, .01]), 14)
		for k in 3: var a := k * TAU / 3 + i * .5; var d := Vector3(cos(a), .25, sin(a)); _tube(st, PackedVector3Array([d * r * .6 + Vector3(0, y, 0), d * r * 1.15 + Vector3(0, y, 0), d * r * 1.55 + Vector3(0, y + .1, 0)]), PackedFloat32Array([.26, .19, .05]), 7)
	return _done_mesh(st)
static func _heap(R: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 34:
		var c := Vector3(R.randf_range(-.8, .8), 0, R.randf_range(-2.6, 2.6)); c.y = R.randf() * 1.25 * (1.0 - absf(c.x) * .5); var d := Vector3(R.randf_range(-1, 1), R.randf_range(-.4, .4), R.randf_range(-1, 1)).normalized() * R.randf_range(.4, .9)
		_tube(st, PackedVector3Array([c - d, c - d * .6, c + d * .6, c + d]), PackedFloat32Array([.17, .11, .11, .17]), 7)
	return _done_mesh(st)
static func _slab(R: RandomNumberGenerator) -> Mesh:     # a table of cracked stone, chipped round the edge
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var h := BonesGround.PERCH
	for lv in [[0.0, .84, h * .72], [h * .72, 1.0, h]]:
		var o := PackedVector2Array()
		for i in 28: var a := i * TAU / 28; var v := Vector2(cos(a), sin(a)); v /= maxf(absf(v.x), absf(v.y)); o.append(v * Vector2(1.55, 1.25) * lv[1] * R.randf_range(.95, 1.0))
		for i in 28:
			var a := o[i]; var b := o[(i + 1) % 28]; var A0 := Vector3(a.x, lv[0], a.y); var A1 := Vector3(a.x * .985, lv[2], a.y * .985); var B0 := Vector3(b.x, lv[0], b.y); var B1 := Vector3(b.x * .985, lv[2], b.y * .985)
			for v in [A0, A1, B0, B0, A1, B1]: st.set_uv(Vector2(v.x + v.z, v.y) * .35); st.add_vertex(v)
			for v in [A1, Vector3(0, lv[2], 0), B1]: st.set_uv(Vector2(v.x, v.z) * .3 + Vector2(.1, .2)); st.add_vertex(v)
	st.generate_normals(); return st.commit()

# --- Each frame ---------------------------------------------------------------------
func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as InfectSim
	for i in yard.tunnels.size():
		var t := yard.tunnels[i]; var up: float = 1.0 if t.plug.on else 0.0; var o := plugs[i]; var y := move_toward(o.position.y - t.pos.y, 0.0 if up else 3.0, dt * 9.0); o.position.y = t.pos.y + y; o.visible = up > 0
	for i in yard.perches.size():
		var b := yard.perches[i]; var o := slabs[i]; var k: float = s.worn.get(b, 0.0); o.position = b.pos + (Vector3(sin(main.gt * 47 + i), 0, sin(main.gt * 53)) * .03 * smoothstep(.4, 1.0, k) if b.on else Vector3(0, -minf(3.0, -(o.position.y - b.pos.y) + dt * 3.0), 0))
	for t in s.worn: if s.worn[t] > .4 and randf() < dt * 22.0 * s.worn[t]: main.fx.puff(t.pos + Vector3(randf_range(-1, 1), 1.0 if t is BonesGround.Tunnel else .4, randf_range(-1, 1)), Vector3(0, -.6, 0), Color(.5, .48, .42), .14, .9, 1.0, 1.6, 0)
	var k := smoothstep(60.0, 46.0, s.fog.z)
	for m in ground_mats: m.set_shader_parameter("ring", Vector4(s.fog.x, s.fog.y, s.fog.z, k)); m.set_shader_parameter("ring_col", Vector3(.22, 1.0, .5))
	shine(wall_of_fog, Vector3(s.fog.x, 0, s.fog.y), k * .75); wall_of_fog.scale = Vector3(s.fog.z, 1, s.fog.z)
	if k > 0: for i in 2: var a := randf() * TAU; var q := Vector3(s.fog.x + cos(a) * s.fog.z, .3, s.fog.y + sin(a) * s.fog.z); if q.distance_to(main.cam_pos) < 26: main.fx.puff(q, Vector3(-cos(a) * .8, .5, -sin(a) * .8), Color(.16, .42, .28), 1.2, 2.2, -.05, 2.0, 0)
	for r in s.risen():               # embers of green off anything risen, so it can be told at a glance
		var P := r.prev.lerp(r.pos, al); if P.distance_to(main.cam_pos) < 40 and randf() < dt * (16.0 if r == s.alpha else 8.0): main.fx.puff(P + main.fx.rnd(.35) + Vector3(0, .35 * r.size, 0), Vector3(0, .9, 0) + main.fx.rnd(.3), Color(.35, 1.9, .75), .06 * r.size, .9, -.2, .3, 0)
	# Down to the last three, each of them wears it
	var L: Array[MatchSim.Runner] = []; if main.g != main.G.MENU: L = s.living()
	if L.size() > 3 or s.over and L.size() != 1: L = []
	while crowns.size() < 3: var c := MeshInstance3D.new(); c.mesh = _crown_mesh(); var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, .72, .22); m.metallic = .85; m.roughness = .26; m.emission_enabled = true; m.emission = Color(1.0, .62, .15); m.emission_energy_multiplier = .7; m.cull_mode = BaseMaterial3D.CULL_DISABLED; c.material_override = m; add_child(c); crowns.append(c)
	for i in 3:
		crowns[i].visible = i < L.size() and not L[i].hidden()
		if crowns[i].visible: var P: Vector3 = L[i].prev.lerp(L[i].pos, al); var z := clampf(P.distance_to(main.cam_pos) * .04, .30, 1.4); crowns[i].transform = Transform3D(Basis(Vector3.UP, main.gt * 1.1).scaled(Vector3.ONE * z), P + Vector3(0, .62 + z * .35, 0))
	return mk

func event(e: Dictionary, mine: bool, d: float) -> void:
	var p: Vector3 = e.pos
	match e.t:
		"leaps": main.snd.at("hiss", p, 4 if d < 14 else -4, .7); main.fx.burst(p, 5, 2.4, dust(p)); if mine: main.thump(35)
		"creaks": if d < 22: main.snd.at("snap", p, 2, .6); if mine: main.shake = maxf(main.shake, .3 + e.x * .4); main.thump(70 + int(e.x * 90))
		"caves", "crumbles":
			main.snd.at("crack", p, 6, .8); main.fx.burst(p, 18, 4.0, Color(.55, .52, .45)); if d < 14: main.shake = maxf(main.shake, .8)
			if mine: main.thump(220)
		"dugup": main.snd.at("scratch", p, 4); main.fx.burst(p, 12, 3.4, dust(p)); if mine: main.thump(180); main.shake = maxf(main.shake, .7)
		"back": main.fx.burst(p, 16, 3.6, dust(p)); main.snd.at("turn", p, 4 if mine else -5); if mine: main.thump(200)
		"fog": main.snd.at("toll", main._to(Vector3(p.x, 6, p.z), 8.0), 6); main.thump(160)
