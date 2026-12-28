class_name CraterWorld extends ArenaWorld
## A crater hanging in the evening sky.
const A := "res://maps/hill/art/"
var rim: CraterGround:
	get: return course as CraterGround
var ray: MeshInstance3D
var _at := Vector3.ZERO             # the middle of the light on the ground, sliding from hill to hill
var _col := Color(1.0, .80, .42)

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 84.0, sky_e = .85, sand = Color(.30, .27, .26), sun = Color(1.0, .80, .60), sun_e = 1.75, amb = Color(.70, .66, .78), amb_e = 1.25, fog = Color(.50, .42, .46), fog_d = .0035, tone = 1.1}
	last_look = {sun = Color(1.0, .46, .26), sun_e = 1.05, amb = Color(.52, .44, .62), amb_e = 1.0, fog = Color(.40, .18, .20), fog_d = .007, sky_e = .45}
func floors() -> Array: return [[A + "burnt", .16, Color(1.55, 1.38, 1.30), true], [E + "sand", .30, Color(.98, .92, .92), false], [A + "rock", .20, Color(.62, .40, .34), true], [A + "rock", .17, Color(1.35, 1.22, 1.08), true]]
func kinds(x: float, p: float) -> int: return rim.kind(x, p)
func dust(P: Vector3) -> Color: return [Color(.30, .26, .25), Fx.SAND, Color(.24, .16, .13), Color(.42, .37, .33)][rim.kind(P.x, -P.z)]
func underfoot(P: Vector3) -> String: return "sand" if rim.kind(P.x, -P.z) == 1 else "rock"
func beds(_at_: Vector3) -> Dictionary: return {wind = .5, surf = .10, scurry = .10}

func dress() -> void:
	_rocks(false)
	var d := CylinderMesh.new(); d.top_radius = CraterGround.LAKE + 1.4; d.bottom_radius = d.top_radius; d.height = .05; d.radial_segments = 40; d.rings = 0
	var lm := ShaderMaterial.new(); lm.shader = load("res://shaders/lava.gdshader"); lm.set_shader_parameter("foam", load(E + "foam.jpg")); lm.set_shader_parameter("crust", load(A + "rock.jpg"))
	var o := MeshInstance3D.new(); o.mesh = d; o.position.y = CraterGround.LAVA; o.material_override = lm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
	var m := prop_mat(null, {base_tex = load(A + "burnt.jpg"), tint = Vector4(1.0, .88, .84, 1), rough = .95})
	_scatter(_islet(31.6, 52.0, 48, 5), m, [Transform3D(Basis.IDENTITY, Vector3(0, -23.5, 0))])
	var small := _islet(8.0, 5.5, 26, 9, 1.0); var X: Array[Transform3D] = []; var R := RandomNumberGenerator.new(); R.seed = 6
	for i in 13: var a := i * TAU / 13 + R.randf() * .3; var l := R.randf_range(46, 95); X.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3.ONE * R.randf_range(.5, 1.7)), Vector3(cos(a) * l, R.randf_range(-26, -7), sin(a) * l)))
	_scatter(small, m, X); ray = beam(_col, CraterGround.TOP, 90.0)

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

func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as HillSim; var h := rim.hills[s.active]
	if _at == Vector3.ZERO: _at = h
	_at = _at.lerp(h, 1.0 - exp(-dt * 3.2)); var going := smoothstep(4.0, .5, s.left) * (.5 + .5 * sin(main.gt * 9.0))      # it flickers before it moves on
	var c := Color(1.0, .50, .28) if s.crowded else Color(1.0, .92, .62) if s.king else Color(1.0, .74, .34); _col = _col.lerp(c, 1.0 - exp(-dt * 6.0)); var k := (1.0 if s.king else .72) * (1.0 - .6 * going)
	shine(ray, _at, k * 2.4); (ray.material_override as ShaderMaterial).set_shader_parameter("col", Vector3(_col.r, _col.g, _col.b))
	for m in ground_mats: m.set_shader_parameter("spot", Vector4(_at.x, _at.z, CraterGround.TOP, k * .8)); m.set_shader_parameter("spot_col", Vector3(_col.r, _col.g, _col.b))
	if randf() < dt * 14.0:                       # sparks off the lake
		var a := randf() * TAU; var l := sqrt(randf()) * 7.0; main.fx.puff(Vector3(cos(a) * l, CraterGround.LAVA + .1, sin(a) * l), Vector3(randf_range(-.6, .6), randf_range(1.6, 4.2), randf_range(-.6, .6)), Color(2.2, .85, .25), randf_range(.03, .07), randf_range(1.0, 2.4), -.3, .3, 0)
	if randf() < dt * 3.0: var a := randf() * TAU; main.fx.puff(Vector3(cos(a) * 6.0, .2, sin(a) * 6.0), Vector3(.3, 1.3, .2), Color(.20, .16, .16), 1.0, 3.2, -.1, 2.6, 0)
	return mk

func event(e: Dictionary, mine: bool, d: float) -> void:
	var p: Vector3 = e.pos; var s := main.sim as HillSim
	match e.t:
		"butt":
			main.snd.say("effort", main.sim.runners[e.who], e.who, -1.0 if mine else -5.0); main.snd.at("whoosh", p, 2 if mine else -6, 1.25); main.fx.burst(p, 4, 2.2, dust(p)); if mine: main.thump(35)
		"butted":
			main.snd.at("butt", p, 6 if d < 30 else -4); main.fx.burst(p, 8, 3.0, dust(p)); main.jolt[e.who] = 1.0
			if mine or main.me and e.x == main.me.id: main.shake = maxf(main.shake, .9 if mine else .5); main.thump(160 if mine else 70)
			elif d < 10: main.shake = maxf(main.shake, .2)
		"moves": main.snd.at("beam", main._to(p, 6.0), 4); main.thump(60)
		"king": if mine: main._own("yes", 2.0, .7); main.snd.at("prize", main._to(p), 0, .8); main.thump(50)
		"contest": if main.me and s.on_hill(main.me.pos): main.snd.at("hiss", main._to(p), -4); main.thump(40)
		"point": if mine: main.snd.at("prize", p, -13, .9 + minf(e.x, 45) * .014)
		"back": main.fx.burst(p, 8, 2.4, dust(p))
