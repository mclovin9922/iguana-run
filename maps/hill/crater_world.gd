class_name CraterWorld extends ArenaWorld
## A volcano on a rock hanging in the evening sky.
const A := "res://maps/hill/art/"
var rim: CraterGround:
	get: return course as CraterGround
var lake: ShaderMaterial
var sea_: MeshInstance3D            # the lava round the foot
var falls: MeshInstance3D           # and where it pours off the edge
var runs: Array[MeshInstance3D] = []
var slab: MeshInstance3D
var slab_mat: ShaderMaterial
var fire: OmniLight3D

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 84.0, sky_e = .85, sand = Color(.30, .27, .26), sun = Color(1.0, .80, .60), sun_e = 1.75, amb = Color(.70, .66, .78), amb_e = 1.25, fog = Color(.50, .42, .46), fog_d = .0035, tone = 1.1}
	last_look = {sun = Color(1.0, .46, .26), sun_e = 1.05, amb = Color(.52, .44, .62), amb_e = 1.0, fog = Color(.40, .18, .20), fog_d = .007, sky_e = .45}
func floors() -> Array: return [[A + "burnt", .16, Color(1.12, .98, .94), true], [E + "sand", .30, Color(.98, .92, .92), false], [A + "rock", .20, Color(.62, .40, .34), true], [A + "rock", .17, Color(1.35, 1.22, 1.08), true]]
func kinds(x: float, p: float) -> int: return rim.kind(x, p)
func dust(P: Vector3) -> Color: return [Color(.30, .26, .25), Fx.SAND, Color(.24, .16, .13), Color(.42, .37, .33)][rim.kind(P.x, -P.z)]
func soft(P: Vector3) -> bool: return rim.kind(P.x, -P.z) == 1
func underfoot(P: Vector3) -> String: return "wet" if rim.in_pool(P) else "sand" if rim.kind(P.x, -P.z) == 1 else "rock"
func beds(_at_: Vector3) -> Dictionary: return {wind = .5, surf = .10, scurry = .10}

func _lava(mesh: Mesh, kind := 0) -> MeshInstance3D:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/lava.gdshader"); m.set_shader_parameter("foam", load(E + "foam.jpg")); m.set_shader_parameter("crust", load(A + "rock.jpg")); m.set_shader_parameter("kind", kind); m.set_shader_parameter("wide", CraterGround.WAY_HALF)
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o
static func _disc(r: float, n := 40) -> CylinderMesh: var d := CylinderMesh.new(); d.top_radius = r; d.bottom_radius = r; d.height = .02; d.radial_segments = n; d.rings = 0; d.cap_bottom = false; return d

func dress() -> void:
	_rocks(false); var o := _lava(_disc(CraterGround.LAKE + 1.2)); o.position.y = CraterGround.LAVA; lake = o.material_override
	sea_ = _lava(_disc(CraterGround.EDGE + 1.4, 64)); sea_.position.y = CraterGround.FLOOD_LOW
	falls = _lava(_skirt(CraterGround.EDGE + 1.4, 34.0), 1); falls.visible = false
	for i in 4: var s := _lava(_run(i), 2); s.visible = false; runs.append(s)
	slab_mat = ShaderMaterial.new(); slab_mat.shader = load("res://shaders/slab.gdshader"); slab_mat.set_shader_parameter("foam", load(E + "foam.jpg")); slab_mat.set_shader_parameter("base_tex", load(A + "rock.jpg")); slab_mat.set_shader_parameter("nor_tex", load(A + "rock_n.jpg")); slab_mat.set_shader_parameter("lava_y", CraterGround.LAVA); ground_mats.append(slab_mat)
	slab = MeshInstance3D.new(); slab.mesh = _slab(Tune.SLAB_RADIUS); slab.material_override = slab_mat; slab.visible = false; add_child(slab)
	fire = OmniLight3D.new(); fire.light_color = Color(1.0, .45, .14); fire.light_energy = 2.2; fire.omni_range = 17.0; fire.omni_attenuation = 1.2; fire.position = Vector3(0, CraterGround.LAVA + 1.6, 0); add_child(fire)
	for i in rim.pools.size():
		var d := _disc(float(CraterGround.POOLS[i][2]) + .3, 26); var w := MeshInstance3D.new(); w.mesh = d; w.position = rim.pools[i] - Vector3(0, .07, 0); var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/pool.gdshader"); pm.set_shader_parameter("wn_tex", load(E + "water_n.jpg")); shaded(pm); w.material_override = pm; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(w)
	var m := prop_mat(null, {base_tex = load(A + "burnt.jpg"), tint = Vector4(1.0, .88, .84, 1), rough = .95})
	_scatter(_islet(34.6, 52.0, 48, 5), m, [Transform3D(Basis.IDENTITY, Vector3(0, -23.5, 0))])
	var small := _islet(8.0, 5.5, 26, 9, 1.0); var X: Array[Transform3D] = []; var R := RandomNumberGenerator.new(); R.seed = 6
	for i in 13: var a := i * TAU / 13 + R.randf() * .3; var l := R.randf_range(50, 98); X.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3.ONE * R.randf_range(.5, 1.7)), Vector3(cos(a) * l, R.randf_range(-26, -7), sin(a) * l)))
	_scatter(small, m, X)

static func _skirt(r: float, deep: float) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 64
	for i in n: for v in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]: var a: float = (i + v[0]) * TAU / n; var u: float = v[1]; st.set_uv(Vector2((i + v[0]) * TAU * r / n, u)); st.add_vertex(Vector3(cos(a) * (r + u * 1.2), -u * deep, sin(a) * (r + u * 1.2)))
	return st.commit()

## A strip laid over one of the ways up, for lava to come down.
func _run(i: int) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var W := CraterGround.WAY_HALF + .2; var rows := 38; var cols := 8; var from := CraterGround.BROW - 1.0; var long := CraterGround.FOOT + 1.6 - from
	for j in rows + 1: for k in cols + 1:
		var d := from + long * j / rows; var a := CraterGround.way(i, d) + (k / float(cols) * 2.0 - 1.0) * W / (d * .71); var v := CraterGround.dir(a) * d
		st.set_uv(Vector2((k / float(cols) * 2.0 - 1.0) * W, d - from)); st.add_vertex(Vector3(v.x, rim.height(v.x, -v.y) + .17, -v.y))
	for j in rows: for k in cols: var q := j * (cols + 1) + k; for z in [q, q + 1, q + cols + 1, q + 1, q + cols + 2, q + cols + 1]: st.add_index(z)
	st.generate_normals(); return st.commit()

## A broken-edged raft of rock, its top at 0.
static func _slab(r: float) -> Mesh:
	var N := FastNoiseLite.new(); N.seed = 3; N.frequency = .55; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 44
	var pt := func(i: int, k: int) -> Vector3:
		var a := (i % n) * TAU / n; var u := Vector3(cos(a), 0, sin(a)); var e := r + .10 + .16 * N.get_noise_2d(u.x * 4.0, u.z * 4.0); return [Vector3.ZERO, u * (e - .10), u * e + Vector3(0, -.12, 0), u * (e + .10 * N.get_noise_2d(u.z * 9.0, u.x * 9.0)) + Vector3(0, -.55, 0), u * e * .80 + Vector3(0, -1.3, 0)][k]
	for i in n:
		st.set_smooth_group(0); for v in [pt.call(i, 0), pt.call(i, 1), pt.call(i + 1, 1)]: st.add_vertex(v)
		st.set_smooth_group(1)
		for k in range(1, 4): for v in [[i, k], [i, k + 1], [i + 1, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: st.add_vertex(pt.call(v[0], v[1]))
	st.generate_normals(); return st.commit()

## The underside of a floating rock: broad at the top, ragged, coming to points.
static func _islet(r: float, deep: float, n: int, seed_: int, cap := 0.0) -> Mesh:
	var N := FastNoiseLite.new(); N.seed = seed_; N.frequency = .9 / r * 3.0; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := 12
	var pt := func(i: int, k: int) -> Vector3:
		var a := i * TAU / n; var u := k / float(rows); var q := Vector3(cos(a) * r, -u * deep, sin(a) * r); var f := pow(1.0 - u, .72) * (1.0 + .34 * N.get_noise_3dv(q) * minf(u * 6.0, 1.0)) if k < rows else 0.0
		return Vector3(q.x * f, q.y * (1.0 + .3 * N.get_noise_2d(q.x * 1.7, q.z * 1.7)), q.z * f)
	for i in n:
		for k in rows:
			for v in [[i, k], [i, k + 1], [i + 1, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: var q: Vector3 = pt.call(v[0] % n, v[1]); st.set_uv(Vector2(v[0] * 14.0 / n * r / 12.0, q.y * .10)); st.add_vertex(q)
		if cap > 0: for v in [Vector3(0, cap, 0), pt.call(i, 0), pt.call((i + 1) % n, 0)]: st.set_uv(Vector2(v.x, v.z) * .12); st.add_vertex(v)
	st.index(); st.generate_normals(); return st.commit()

func _spark(p: Vector3, up := 3.0) -> void: main.fx.puff(p, Vector3(randf_range(-.6, .6), randf_range(.5, 1.4) * up, randf_range(-.6, .6)), Color(2.2, .85, .25), randf_range(.03, .07), randf_range(1.0, 2.4), -.3, .3, 0)
func _smoke(p: Vector3, size := 1.0, col := Color(.20, .16, .16)) -> void: main.fx.puff(p, Vector3(.3, 1.3, .2), col, size, 3.2, -.1, 2.6, 0)

func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as HillSim; _throne(s, dt)
	if randf() < dt * 14.0: var a := randf() * TAU; var l := sqrt(randf()) * 8.0; _spark(Vector3(cos(a) * l, CraterGround.LAVA + .1, sin(a) * l))
	if randf() < dt * 3.0: var a := randf() * TAU; _smoke(Vector3(cos(a) * 7.0, CraterGround.LAVA + .2, sin(a) * 7.0))
	sea_.position.y = rim.flood; var wide := smoothstep(.9, 1.35, rim.flood); sea_.scale = Vector3(1, 1, 1) * Vector3(lerpf(.90, 1.0, wide), 1, lerpf(.90, 1.0, wide)); falls.visible = wide > .5; falls.position.y = rim.flood + .02
	fire.light_energy = 2.0 + .35 * sin(main.gt * 2.1) + .2 * sin(main.gt * 7.3)
	return mk

func _throne(s: HillSim, dt: float) -> void:
	var b := rim.slab; var at := rim.spots[s.spot]; slab.visible = b.on
	var boil := 1.0 if s.phase == HillSim.P.BUBBLES else .8 if s.phase == HillSim.P.RISES else smoothstep(2.0, 0.0, s.left) if s.phase == HillSim.P.SINKS else 0.0
	lake.set_shader_parameter("boil", Vector4(at.x, at.z, b.r + .6, boil))
	if boil > .1 and randf() < dt * 34.0 * boil:
		var a := randf() * TAU; var l := sqrt(randf()) * b.r; var P := Vector3(at.x + cos(a) * l, CraterGround.LAVA + .05, at.z + sin(a) * l); main.fx.puff(P, Vector3(0, .5, 0), Color(1.7, .55, .12), randf_range(.18, .5), .35, 0, 1.6, 0); _spark(P, 5.0)
	if not b.on: return
	var n := Vector3(-b.lean.x, 1, -b.lean.y).normalized(); var x := Vector3.RIGHT.slide(n).normalized(); var crack := 0.0
	if s.phase == HillSim.P.SINKS: crack = smoothstep(Tune.SLAB_SINKS, Tune.SLAB_SINKS - 1.2, s.left)
	slab.transform = Transform3D(Basis(x, n, x.cross(n)) * Basis(Vector3.UP, s.spot * 1.9), Vector3(b.at.x, b.y, b.at.y) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * .02 * crack); slab_mat.set_shader_parameter("crack", crack)
	if crack > .1 and randf() < dt * 20.0: var a := randf() * TAU; var l := sqrt(randf()) * b.r; var P := Vector3(b.at.x + cos(a) * l, b.y, b.at.y + sin(a) * l); _smoke(P, .35, Color(.35, .30, .28)); _spark(P)

func event(e: Dictionary, mine: bool, d: float) -> void:
	var p: Vector3 = e.pos; var s := main.sim as HillSim; var snd: Node = main.snd; var hears: bool = main.me != null and s.on_throne(main.me)
	match e.t:
		"bubbles": snd.at("beam", main._to(p, 9.0), 2, .6); main.thump(40)
		"rises": snd.at("boom", p, 2, .6); main.fx.burst(p, 20, 6.0, Color(1.6, .55, .14))
		"cracks": snd.at("crack", p, 7 if hears else 2, .7); if hears: main.thump(220); main.shake = maxf(main.shake, .6)
		"king": if mine: main._own("yes", 2.0, .7); snd.at("prize", main._to(p), 0, .8); main.thump(50)
		"contest": if hears: snd.at("hiss", main._to(p), -4); main.thump(40)
		"spine": snd.at("prize", p, 4 if mine else -6, .8 + e.x * .09); if mine: main.thump(80)
		"tie": snd.at("toll", main._to(p), 5); main.thump(160)
		"crowned": snd.at("beam", p, 6, .8); main.shake = maxf(main.shake, .8)
		"back": main.fx.burst(p, 8, 2.4, dust(p))
