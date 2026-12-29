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
	look = {sky = A + "sky.hdr", sky_turn = 84.0, sky_e = 1.5, sand = Color(.27, .26, .27), sun = Color(1.0, .62, .42), sun_e = 1.9, amb = Color(.56, .60, .78), amb_e = 1.5, fog = Color(.20, .13, .15), fog_d = .004, tone = 1.25, bloom = true}
	last_look = {sun = Color(1.0, .42, .24), sun_e = 1.4, amb = Color(.62, .44, .50), amb_e = 1.3, fog = Color(.34, .12, .08), fog_d = .008, sky_e = 1.0}
func floors() -> Array: return [[A + "burnt", .20, Color(.80, .80, .88), false], [A + "ash", .16, Color(.50, .52, .58), false], [A + "crust", .24, Color(.36, .36, .40), false], [A + "basalt", .24, Color(1.05, .98, .92), false]]
func kinds(x: float, p: float) -> int: return rim.kind(x, p)
func dust(P: Vector3) -> Color: return [Color(.52, .45, .42), Color(.56, .52, .50), Color(.46, .36, .32), Color(.74, .64, .57)][rim.kind(P.x, -P.z)]
func soft(P: Vector3) -> bool: return rim.kind(P.x, -P.z) == 1
func underfoot(P: Vector3) -> String: return "wet" if rim.in_pool(P) else "sand" if rim.kind(P.x, -P.z) == 1 else "rock"
func beds(_at_: Vector3) -> Dictionary: return {wind = .5, surf = .10, scurry = .10}

func _lava(mesh: Mesh, kind := 0) -> MeshInstance3D:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/lava.gdshader"); m.set_shader_parameter("foam", load(E + "foam.jpg")); m.set_shader_parameter("crust", load(A + "burnt.jpg")); m.set_shader_parameter("kind", kind); m.set_shader_parameter("wide", CraterGround.WAY_HALF)
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o
static func _disc(r: float, n := 40) -> CylinderMesh: var d := CylinderMesh.new(); d.top_radius = r; d.bottom_radius = r; d.height = .02; d.radial_segments = n; d.rings = 0; d.cap_bottom = false; return d

func dress() -> void:
	_rocks(false); var o := _lava(_disc(CraterGround.LAKE + 1.2)); o.position.y = CraterGround.LAVA; lake = o.material_override; lake.set_shader_parameter("shore", CraterGround.LAKE + .3)
	sea_ = _lava(_disc(CraterGround.EDGE + 1.4, 64)); sea_.position.y = CraterGround.FLOOD_LOW
	falls = _lava(_skirt(CraterGround.EDGE + 1.4, 34.0), 1); falls.visible = false
	for i in 4: var s := _lava(_run(i), 2); s.visible = false; runs.append(s)
	slab_mat = ShaderMaterial.new(); slab_mat.shader = load("res://shaders/slab.gdshader"); slab_mat.set_shader_parameter("foam", load(E + "foam.jpg")); slab_mat.set_shader_parameter("base_tex", load(A + "basalt.jpg")); slab_mat.set_shader_parameter("nor_tex", load(A + "basalt_n.jpg")); slab_mat.set_shader_parameter("lava_y", CraterGround.LAVA); slab_mat.set_shader_parameter("r", Tune.SLAB_RADIUS); ground_mats.append(slab_mat)
	slab = MeshInstance3D.new(); slab.mesh = _slab(Tune.SLAB_RADIUS); slab.material_override = slab_mat; slab.visible = false; add_child(slab)
	fire = OmniLight3D.new(); fire.light_color = Color(1.0, .45, .14); fire.light_energy = 3.4; fire.omni_range = 21.0; fire.omni_attenuation = 1.0; fire.position = Vector3(0, CraterGround.LAVA + 1.6, 0); add_child(fire)
	beacon = beam(Color(1.0, .66, .24), 1.7, 90.0); over_ = OmniLight3D.new(); over_.omni_range = 7.5; over_.omni_attenuation = .9; add_child(over_); _columns(); _cairns()
	for m in ground_mats: if m != slab_mat: m.set_shader_parameter("hearth", Vector4(0, 0, 15.5, 1.0))
	for i in rim.pools.size():
		var d := _disc(float(CraterGround.POOLS[i][2]) + .3, 26); var w := MeshInstance3D.new(); w.mesh = d; w.position = rim.pools[i] - Vector3(0, .07, 0); var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/spring.gdshader"); pm.set_shader_parameter("wn_tex", load(E + "water_n.jpg")); pm.set_shader_parameter("foam", load(E + "foam.jpg")); pm.set_shader_parameter("r", d.top_radius); w.material_override = pm; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(w)
	var m := prop_mat(null, {base_tex = load(A + "basalt.jpg"), tint = Vector4(.62, .56, .58, 1), rough = .95})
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
		st.set_uv(Vector2((k / float(cols) * 2.0 - 1.0) * W, d - from)); st.add_vertex(Vector3(v.x, rim.height(v.x, -v.y) + .30, -v.y))
	for j in rows: for k in cols: var q := j * (cols + 1) + k; for z in [q, q + 1, q + cols + 1, q + 1, q + cols + 2, q + cols + 1]: st.add_index(z)
	st.generate_normals(); return st.commit()

## One six-sided column of basalt, its top at `top`, worn at the edges.
static func _hex(st: SurfaceTool, c: Vector2, r: float, top: float, foot: float, turn := 0.0, lean := Vector2.ZERO) -> void:
	var P := func(i: int, k: int) -> Vector3:
		var a := turn + (i % 6) * TAU / 6; var q: Vector2 = c + Vector2(cos(a), sin(a)) * r * float([.88, 1.0, 1.0][k]); var y: float = [top, top - r * .10, foot][k]; return Vector3(q.x, y + (0.0 if k == 2 else (q - c).dot(lean)), q.y)
	st.set_smooth_group(-1)
	for i in 6:
		for v in [Vector3(c.x, top, c.y), P.call(i, 0), P.call(i + 1, 0)]: st.set_uv(Vector2(v.x, v.z) * .30); st.add_vertex(v)
		for k in 2:
			for v in [[i, k], [i, k + 1], [i + 1, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: var q: Vector3 = P.call(v[0], v[1]); st.set_uv(Vector2((v[0] + c.x * 3.0) * r * .30, q.y * .30)); st.add_vertex(q)
static func _column() -> Mesh: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _hex(st, Vector2.ZERO, 1.0, 0.0, -9.0); st.generate_normals(); st.index(); return st.commit()

## A raft of them, its top at 0: broken off at the edge, hanging down into the fire.
static func _slab(r: float) -> Mesh:
	var R := RandomNumberGenerator.new(); R.seed = 3; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var s := .33; var n := int(r / s) + 2
	for j in range(-n, n + 1): for i in range(-n, n + 1):
		var c := Vector2((i + .5 * (absi(j) % 2)) * s * 1.732, j * s * 1.5); var d := c.length(); if d > r + .02 + R.randf_range(-.22, .24): continue
		var out := smoothstep(r - .8, r, d); _hex(st, c, s * .985, -R.randf_range(0, .035) - out * R.randf_range(0, .06), -R.randf_range(1.5, 2.4) + out * R.randf_range(0, .8), PI / 6, Vector2(R.randf_range(-.05, .05), R.randf_range(-.05, .05)))
	st.generate_normals(); return st.commit()

## Basalt round everything that ends in a drop: the cone's wall, the shore of the lake, and a
## broken crown of it along the edge of the world.
func _columns() -> void:
	var R := RandomNumberGenerator.new(); R.seed = 8; var N := FastNoiseLite.new(); N.seed = 2; N.frequency = .16; var X: Array[Transform3D] = []; var far: Array[Transform3D] = []
	var put_ := func(L: Array[Transform3D], a: float, d: float, top: float, r: float) -> void: L.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3(r, 1, r)), Vector3(cos(a) * d, top, -sin(a) * d)))
	for row in 3:
		var a := 0.0
		while a < TAU:
			var r := R.randf_range(.34, .52); var d: float = CraterGround.BROW + CraterGround.bulge_at(a) - .28 * sin(a * 9.0) - .16 * sin(a * 23.0) + [.42, .92, 1.42][row] + R.randf_range(-.08, .08); var v := CraterGround.dir(a) * d
			var shut := absf(Vector2(v.x, v.y).rotated(-CraterGround.SHORT).y) > CraterGround.SHORT_HALF + .9 or cos(a - CraterGround.SHORT) < 0
			for i in 4: shut = shut and absf(wrapf(a - CraterGround.way(i, d), -PI, PI)) * d > CraterGround.WAY_HALF + 1.1
			if shut: put_.call(X, a, d, CraterGround.TERRACE - [R.randf_range(.12, .45), R.randf_range(.5, 1.6) + 1.3 * absf(N.get_noise_1d(a * 40.0)), R.randf_range(2.0, 5.2)][row], r)
			a += r * 1.62 / d
	for row in 2:
		var a := 0.0
		while a < TAU: var r := R.randf_range(.24, .40); var d: float = CraterGround.LAKE - .25 * sin(a * 5.0) + [.34, -.18][row] + R.randf_range(-.06, .06); put_.call(X, a, d, [CraterGround.RIM - R.randf_range(.06, .22), CraterGround.LAVA + R.randf_range(-.02, .42)][row], r); a += r * 1.7 / d
	for row in 3:
		var a := 0.0
		while a < TAU:
			var r := R.randf_range(.5, .95); var d: float = CraterGround.EDGE + [.35, 1.35, 2.5][row] - .5 * sin(a * 7.0) + R.randf_range(-.2, .2); var k := N.get_noise_2d(cos(a) * 22.0, sin(a) * 22.0) + .25 * N.get_noise_2d(cos(a) * 90.0, sin(a) * 90.0)
			put_.call(far, a, d, [2.3, 3.0, 2.4][row] + maxf(-1.2, k * 13.0) * [.35, .85, 1.0][row] + R.randf_range(-.45, .45), r); a += r * 1.7 / d
	var m := prop_mat(null, {base_tex = load(A + "burnt.jpg"), nor_tex = load(A + "burnt_n.jpg"), bump = 1.3, tint = Vector4(.62, .60, .66, 1), rough = .78}); _scatter(_column(), m, X); _scatter(_column(), m, far)

## Fires in heaps of stone, a pair at the foot of each way and a pair at the top: this way up.
var cairns := []                    # [which way, where]
func _cairns() -> void:
	var X: Array[Transform3D] = []; var R := RandomNumberGenerator.new(); R.seed = 5
	for i in 4: for d: float in [CraterGround.FOOT + .7, CraterGround.BROW - .7]: for s: float in [-1.0, 1.0]:
		var a := CraterGround.way(i, d) + s * (CraterGround.WAY_HALF + .75) / (d * (.71 if d > 20 else 1.0)); var v := CraterGround.dir(a) * d; var P := Vector3(v.x, rim.height(v.x, -v.y), -v.y); cairns.append([i, P + Vector3(0, .62, 0)])
		for k in 7: var u := k * TAU / 6; var c := Vector3(cos(u) * .27, .08, sin(u) * .27) if k < 6 else Vector3(0, .30, 0); X.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3(.42, .40, .38) * R.randf_range(.85, 1.2)), P + c))
	for i in rim.pools.size():
		var r := float(CraterGround.POOLS[i][2]); var n := int(r * 13)
		for k in n: var u := k * TAU / n + R.randf_range(-.1, .1); var q := rim.pools[i] + Vector3(cos(u), 0, sin(u)) * (r + R.randf_range(.02, .34)); q.y = rim.height(q.x, q.z) + .03; X.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3(1, .7, .9) * R.randf_range(.16, .46)), q))
	_scatter(small_stone(120), prop_mat(null, {base_tex = load(A + "basalt.jpg"), tint = Vector4(.7, .64, .66, 1)}), X)

var over_: OmniLight3D               # what shows you who is on the throne
var beacon: MeshInstance3D
var _mood := Color(1, .66, .24)
var _call := 0.0
## A pillar of firelight over the throne, from wherever you are: gold and beating while it is
## free, steady for whoever has it, red and broken while it is fought over.
func _calls(s: HillSim, dt: float) -> void:
	var at := rim.spots[s.spot]; var there := s.phase in [HillSim.P.FLOATS, HillSim.P.RISES]; var free := there and s.king == null and not s.crowded; var mine: bool = s.king != null and s.king == main.me
	var want := Color(1.0, .12, .04) if s.crowded else Color(1.0, .64, .16) if free or mine or not there else Color(1.0, .36, .08); _mood = _mood.lerp(want, 1.0 - exp(-dt * 7.0)); _call = lerpf(_call, float(free), 1.0 - exp(-dt * 5.0))
	(beacon.material_override as ShaderMaterial).set_shader_parameter("col", Vector3(_mood.r, _mood.g, _mood.b))
	var near := smoothstep(4.0, 15.0, Vector2(main.cam_pos.x - at.x, main.cam_pos.z - at.z).length()); var t: float = main.gt
	shine(beacon, Vector3(at.x, CraterGround.LAVA, at.z), near * ((.75 + .5 * pow(.5 + .5 * sin(t * 3.2), 2.0)) if free or not there else (.55 + .6 * float(fmod(t * 3.0, 1.0) > .45)) if s.crowded else .95) * 1.9)
	slab_mat.set_shader_parameter("call", _call); slab_mat.set_shader_parameter("strife", float(s.crowded)); slab_mat.set_shader_parameter("fire", Vector3(_mood.r, _mood.g, _mood.b)); slab_mat.set_shader_parameter("fill", s.held.get(s.king.id, 0.0) / HillGoal.EACH if s.king else 0.0)
	if there and randf() < dt * 26.0: var a := randf() * TAU; var u := Vector3(cos(a), 0, sin(a)); main.fx.puff(Vector3(at.x, CraterGround.LAVA + .3, at.z) + u * (Tune.SLAB_RADIUS + .25), Vector3(-u.z, 0, u.x) * 1.1 + Vector3(0, randf_range(2.5, 5.5), 0) - u * .5, Color(2.4 * _mood.r, 2.4 * _mood.g, 2.4 * _mood.b), randf_range(.03, .07), randf_range(1.4, 2.6), -.2, .2, 0)
	over_.position = Vector3(at.x, CraterGround.LAVA + 4.4, at.z); over_.light_energy = 2.6 * float(there); over_.light_color = _mood.lerp(Color(1, .86, .70), .55)
	for c in cairns:
		var P: Vector3 = c[1]; if P.distance_squared_to(main.cam_pos) > 1600.0 or P.y < rim.flood + .3: continue
		if c[0] in s.flows:
			if randf() < dt * 3.0: _smoke(P, .3)
		elif randf() < dt * 15.0: main.fx.puff(P + Vector3(randf_range(-.10, .10), 0, randf_range(-.10, .10)), Vector3(randf_range(-.15, .15), randf_range(.7, 1.5), randf_range(-.15, .15)), Color(2.2, .95, .22), randf_range(.16, .30), randf_range(.35, .6), -.6, -.35, 0)
func clear_of(p: Vector3) -> Vector3: var d := Vector2(p.x, p.z).length(); return p if d < CraterGround.EDGE - .9 else Vector3(p.x, p.y, p.z) * Vector3((CraterGround.EDGE - .9) / d, 1, (CraterGround.EDGE - .9) / d)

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

func props(m: Node3D) -> void: super(m); _light_up(Vector3(1.0, .50, .22) * 1.5, .06); if m.iguanas.crest == null: m.iguanas.wear_crests()
func _light_up(edge: Vector3, glow: float) -> void: for x in main.iguanas.mats: x.set_shader_parameter("edge_lit", edge); x.set_shader_parameter("glow", glow)
func leave() -> void: _light_up(Vector3.ZERO, .05); super()

func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as HillSim; _throne(s, dt); _molten(s, dt); _bodies(s, al, dt)
	if randf() < dt * 14.0: var a := randf() * TAU; var l := sqrt(randf()) * 8.0; _spark(Vector3(cos(a) * l, CraterGround.LAVA + .1, sin(a) * l))
	if randf() < dt * 3.0: var a := randf() * TAU; _smoke(Vector3(cos(a) * 7.0, CraterGround.LAVA + .2, sin(a) * 7.0))
	sea_.position.y = rim.flood; var wide := smoothstep(.9, 1.35, rim.flood); sea_.scale = Vector3(1, 1, 1) * Vector3(lerpf(.90, 1.0, wide), 1, lerpf(.90, 1.0, wide)); falls.visible = wide > .5; falls.position.y = rim.flood + .02
	fire.light_energy = 3.4 + .45 * sin(main.gt * 2.1) + .25 * sin(main.gt * 7.3)
	for m in ground_mats: if m != slab_mat: m.set_shader_parameter("hot_y", rim.flood if s.erupts >= 0 else -99.0)
	_calls(s, dt)
	return mk

## Lava down the ways, and what comes up from below.
func _molten(s: HillSim, dt: float) -> void:
	var c := rim; var glow := s.stream_glow()
	for i in 4:
		runs[i].visible = i in s.flows; if not runs[i].visible: continue
		var m: ShaderMaterial = runs[i].material_override; m.set_shader_parameter("run", c.streams[i]); m.set_shader_parameter("tail", c.stream_from[i]); m.set_shader_parameter("warn", glow if c.streams[i] < 0 or c.stream_from[i] <= 0 else 0.0)
		var from := CraterGround.BROW - 1.0; var top := CraterGround.way_at(i, from); var P := Vector3(top.x, c.height(top.x, top.z) + .2, top.z)
		if c.streams[i] < 0:
			if randf() < dt * 16.0: var d := from + randf() * 10.0; var q := CraterGround.way_at(i, d); _smoke(Vector3(q.x + randf_range(-1.5, 1.5), c.height(q.x, q.z) + .1, q.z), .5, Color(.42, .36, .34))
		elif c.stream_from[i] < c.streams[i]:
			var d := from + c.streams[i]; var q := CraterGround.way_at(i, d); if randf() < dt * 18.0: var e := Vector3(q.x + randf_range(-1.4, 1.4), c.height(q.x, q.z) + .25, q.z + randf_range(-1.4, 1.4)); _spark(e, 3.5); if randf() < .4: _smoke(e, .5)
			if randf() < dt * 5.0: _spark(P, 4.0)
	if s.erupts >= 0:
		var k := smoothstep(0.0, 2.5, s.erupts); if randf() < dt * 60.0 * k: for q_ in 3: var a := randf() * TAU; main.fx.puff(Vector3(cos(a) * 2.5, CraterGround.LAVA + .2, sin(a) * 2.5), Vector3(cos(a) * randf() * 3.4, randf_range(7, 15) * k, sin(a) * randf() * 3.4), Color(2.4, .62, .10), randf_range(.05, .17), randf_range(1.2, 2.2), 8.0, .1, 0)
		if randf() < dt * 5.0: var a := randf() * TAU; var l := randf_range(9, 34); var q := Vector3(cos(a) * l, 0, sin(a) * l); if c.height(q.x, q.z) < c.flood: q.y = c.flood + .1; _smoke(q, 1.3); _spark(q, 4.0)
		if s.erupts < 5.0: main.shake = maxf(main.shake, .20 * k)
		fire.light_energy += 1.6 * k; fire.omni_range = 21.0 + 9.0 * k

var _beat := 0
## Heat rising off whoever has sat up there too long, steam where they cool, salt in the eyes.
func _bodies(s: HillSim, al: float, dt: float) -> void:
	# Winding up: the picture draws in, and the phone beats faster in your hand
	var wound: float = s.charge(main.me) if main.me and s.wind.has(main.me.id) else 0.0; tension = lerpf(tension, wound, 1.0 - exp(-dt * 12.0))
	var step_ := int(wound * 4.0); if step_ > _beat and step_ < 4: main.thump(14 + 14 * step_)
	_beat = step_
	for i in rim.pools.size(): if (i == 3 or rim.flood < 0) and randf() < dt * .9: var q := rim.pools[i]; main.fx.puff(q + Vector3(randf_range(-1, 1), .1, randf_range(-1, 1)), Vector3(.1, .7, 0), Color(.85, .87, .90), .35, 2.2, -.05, 1.6, 0)
	for r in s.runners:
		if r.st != MatchSim.S.RUN: continue
		var P := r.prev.lerp(r.pos, al); if P.distance_to(main.cam_pos) > 40.0: continue
		var h: float = s.heat.get(r.id, 0.0); var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw)); var k := smoothstep(Tune.HEAT_HOT * .55, Tune.HEAT_SPENT, h)
		if k > 0 and randf() < dt * (4.0 + 20.0 * k): main.fx.puff(P + f * randf_range(-.6, .5) + Vector3(0, .32, 0), Vector3(randf_range(-.2, .2), 1.3, randf_range(-.2, .2)), Color(.62, .61, .62), randf_range(.07, .15), randf_range(.5, 1.1), -.2, 3.2, 0)
		if s.hot(r) and rim.in_pool(r.pos) and randf() < dt * 30.0: main.fx.puff(P + main.fx.rnd(.5), Vector3(0, 2.0, 0), Color(.95, .95, .97), .4, 1.2, -.2, 2.2, 0)
		if s.blind.has(r.id) and randf() < dt * 26.0: main.fx.puff(P + f * .75 + Vector3(0, .22, 0), main.fx.rnd(.9), Color(1.1, 1.1, 1.08), .07, .5, 2.0, .6, 0)
		if s.butt.has(r.id) and randf() < dt * 40.0: main.fx.kick(P, -f * 2.0)
		if s.glide.has(r.id): main.fx.kick(P, -f * 2.6)
	# The winner's back catches fire from tail to head
	if s.winner and s.winner.st == MatchSim.S.RUN and flame < 1.6:
		flame += dt; var w := s.winner; var f := Vector3(-sin(w.yaw), 0, -cos(w.yaw)); var u := minf(flame / .5, 1.0)
		for k in 3: var z := lerpf(-.62, .62, randf() * u); main.fx.puff(w.pos + f * z + Vector3(0, .34, 0), Vector3(randf_range(-.4, .4), randf_range(2.2, 4.6), randf_range(-.4, .4)), Color(2.4, 1.05, .22) if randf() < .7 else Color(2.4, 1.9, .9), randf_range(.16, .34), randf_range(.35, .7), -1.0, -.4, 0)
	elif s.winner == null: flame = 0.0
var flame := 9.0

## Hanging from an edge by the claws; wound up for a butt; and going in head down.
func poses(r: MatchSim.Runner, P: Vector3, yaw: float, d: float, dt: float) -> bool:
	var s := main.sim as HillSim; if s == null: return false
	var i := r.id; var size: float = main._size(i) * r.size; var f := Vector3(-sin(yaw), 0, -cos(yaw)); var gt: float = main.gt
	if s.clings.has(i):
		main.jolt[i] = maxf(0.0, main.jolt.get(i, 0.0) - dt * 5.0); var j: float = main.jolt[i]; var up := (-f * .94 + Vector3.UP * .34 + f.cross(Vector3.UP) * sin(gt * 9.0 + i) * .12).normalized()
		main.iguanas.put(Transform3D(main.along(yaw, up, size), P + Vector3(0, .10 * j - .12 * float(s.clings[i][0] < .6) * absf(sin(gt * 20.0)), 0)), Color(36.0 + fmod(gt * (9.0 + 26.0 * j) + i, 13.0), .06 + .06 * j, gt * 13.0, main._coat(i)), d, 1.0); if randf() < dt * 14.0: main.fx.kick(P + Vector3(0, .6, 0), f); return true
	var c := s.charge(r) if s.wind.has(i) else -1.0
	if c < 0 and not s.butt.has(i): return false
	var spd := Vector2(r.vel.x, r.vel.z).length(); main.stride[i] = fposmod(main.stride[i] + spd * dt * main.STRIDE, 1.0); var n := rim.normal(P.x, P.z); if rim.slab.on and rim.slab.over(P.x, P.z): n = Vector3(-rim.slab.lean.x, 1, -rim.slab.lean.y).normalized()
	var fr: float = main.stride[i] * 24.0
	if c >= 0: main.iguanas.put(Transform3D(main.along(yaw, (n - f * .30 * c + f.cross(Vector3.UP) * sin(gt * 38.0) * .05 * c).normalized(), size), P - f * .22 * c + Vector3(0, .03 * c, 0)), Color(fr if spd > .5 else 25.0 + fmod(gt * 14.0 + i, 9.9), .02 + .07 * c, gt * (8.0 + 18.0 * c), main._coat(i)), d, 1.0)
	else: main.iguanas.put(Transform3D(main.along(yaw, (n + f * .22).normalized(), size), P + Vector3(0, .05, 0)), Color(fr, .02, 0, main._coat(i)), d, 1.0)
	return true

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
		"bubbles": snd.at("beam", main._to(p, 9.0), 2, .6); snd.at("bubbles", p, 4); main.thump(40)
		"rises": snd.at("boom", p, 2, .6); main.fx.burst(p, 20, 6.0, Color(1.6, .55, .14))
		"cracks": snd.at("crack", p, 7 if hears else 2, .7); if hears: main.thump(220); main.shake = maxf(main.shake, .6)
		"king": if mine: main._own("yes", 2.0, .7); snd.at("prize", main._to(p), 0, .8); main.thump(50)
		"contest": if hears: snd.at("hiss", main._to(p), -4); main.thump(40)
		"spine": snd.at("prize", p, 4 if mine else -6, .8 + e.x * .09); if mine: main.thump(80)
		"tie": snd.at("toll", main._to(p), 5); main.thump(160)
		"crowned": snd.at("beam", p, 6, .8); main.shake = maxf(main.shake, .8)
		"back": main.fx.burst(p, 8, 2.4, dust(p))
		"wind": if mine: main.thump(15); if d < 12: snd.at("scratch", p, -4, .7)
		"butt": snd.at("whoosh", p, 1.0 if mine else -5.0, 1.2 - e.x * .004); if mine: main.thump(20 + int(e.x * .5)); if randf() < .5: snd.say("effort", main.me, 0, -2.0)
		"primed":
			if mine: main.thump(70); snd.at("snap" if snd.streams.has("snap") else "scratch", p, 2, .7)
			for k in 10: var a := k * TAU / 10; main.fx.puff(p + Vector3(cos(a), .15, sin(a)) * 1.1, Vector3(-cos(a), .35, -sin(a)) * 3.2, Color(2.2, 1.3, .5), .05, .28, 0, 0, 0)
		"butted":
			var k: float = s.blows.get(e.who, 0.0); var o: MatchSim.Runner = s.runners[e.who]; var v := Vector3(o.vel.x, 0, o.vel.z).normalized(); var gave: bool = main.me != null and e.x == main.me.id
			snd.at("butt_big" if k > .5 else "butt", p, (9 if mine or gave else 4) if d < 30 else -4, lerpf(1.1, .9, k)); main.fx.burst(p, 10 + int(16 * k), 3.5 + 3.0 * k, dust(p)); main.jolt[e.who] = 1.0
			for q in 8 + int(18 * k): var a := randf() * TAU; var u := Vector3(cos(a), 0, sin(a)); main.fx.puff(p + Vector3(0, .22, 0), (v * 1.4 + u * .8 + Vector3(0, randf_range(.1, .9), 0)) * randf_range(3, 9 + 6 * k), Color(2.4, 1.5, .7), randf_range(.02, .05), randf_range(.18, .4), 6.0, 0, 0)
			for q in 16: var a := q * TAU / 16; var u := Vector3(cos(a), .06, sin(a)); main.fx.puff(p + u * .3, u * (4.0 + 5.0 * k), dust(p) * 1.5, .16 + .14 * k, .32, 5.0, 1.8, 0)      # a ring of it off the ground
			if mine or gave: main.thump(int((150 if mine else 90) + 170 * k)); main.shake = maxf(main.shake, (.9 if mine else .55) + .8 * k); main.rig.punch(v * (.16 + .42 * k) * (1.0 if mine else .8))
			if mine: main._own("curse", 1.0, .25)
		"kick": main.fx.burst(p, 14, 4.0, Color(.6, .55, .5)); snd.at("whoosh", p, 4 if mine else -4, .8); if mine: main.thump(110); snd.say("effort", main.me, 0, 2.0)
		"clash": snd.at("clash", p, 7); main.fx.burst(p, 16, 5.0, Color(1.6, 1.2, .7)); if mine or main.me and e.x == main.me.id: main.thump(320); main.shake = maxf(main.shake, 1.7); main.rig.punch((main.me.vel * Vector3(1, 0, 1)).normalized() * .5); snd.at("butt_big", p, 6, .8)
		"skids": snd.at("slide", p, 0 if mine else -8, 1.3)
		"clings": snd.at("scratch", p, 5 if mine else -2, .8); if mine: main.thump(130); snd.say("shock", main.me, 0, 2.0)
		"claws": if d < 14 and not mine: snd.at("scratch", p, -8, 1.4)
		"climbs": if mine: main.thump(60); main._own("effort", 0.0, .8); Save.caught = true; Save.store()
		"stomp": snd.at("butt", p, 4, 1.3); main.fx.burst(p, 8, 2.6, dust(p)); if mine: main.thump(200)
		"lets_go": if mine: snd.say("hurt", main.me, 0, 2.0)
		"sneeze": snd.at("sneeze", p, 5 if mine else -1); var y: float = main.sim.runners[e.who].yaw; for k in 26: var a := y + randf_range(-.5, .5); main.fx.puff(p + Vector3(-sin(y) * .7, .25, -cos(y) * .7), Vector3(-sin(a), randf_range(-.1, .35), -cos(a)) * randf_range(3.0, 8.5), Color(1.15, 1.15, 1.12), randf_range(.03, .10), randf_range(.3, .6), 5.0, 1.0, 0)
		"blinded": if mine: main.thump(180); main._own("curse", 1.0, .6)
		"steals":
			snd.at("steal", p if not mine else main._to(p), 7 if mine else -2); var to: Vector3 = s.runners[e.who].pos + Vector3(0, .4, 0)      # the fire goes from one to the other
			for k in 60: var u := k / 59.0; main.fx.puff(p.lerp(to, u) + Vector3(0, sin(u * PI) * 2.2, 0), main.fx.rnd(.5), Color(2.3, .95, .20), randf_range(.04, .09), .45 + .6 * u, -.4, -.2, 0)
			if mine: main.thump(120); main._own("smirk", 1.0, .5)
			elif main.me and e.x == main.me.id: main.thump(320)
		"scorched": snd.at("sizzle", p, 3 if mine else -6, .8); if mine: main.thump(90); main._own("hurt", 0.0, .7)
		"spent_up": if mine: main.thump(260); snd.at("sizzle", p, 5, .6)
		"sizzles": if d < 20: snd.at("sizzle", p, 0 if mine else -8, 1.2)
		"stream": snd.at("rumble", main._to(p, 16.0), 4); if d < 24: main.shake = maxf(main.shake, .5); main.thump(240)
		"pours": snd.at("rumble", p, 5, 1.3); main.fx.burst(p, 24, 6.0, Color(1.8, .6, .14))
		"erupts": main.gale.dress("ERUPTION"); snd.at("erupt", main._to(p, 9.0), 9); main.shake = 2.2; main.thump(600); main._later(1.4, "shock", p); main._later(4.0, "go", p)
		"over": if s.winner: snd.at("erupt", p, 2, 1.6); print("KING OF THE HILL ", JSON.stringify(s.report())); _note(s.report())

## One line a match, for tuning.
func _note(d: Dictionary) -> void:
	var at := "user://king_of_the_hill.jsonl"; var f := FileAccess.open(at, FileAccess.READ_WRITE if FileAccess.file_exists(at) else FileAccess.WRITE); if f: f.seek_end(); f.store_line(JSON.stringify(d)); f.close()
