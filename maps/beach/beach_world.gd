class_name BeachWorld extends World
## The gauntlet's look: sand, lava, surf, sea cliffs, reef, the climb and its arch.
var beach: Course:
	get: return course as Course
var water: MeshInstance3D
var water_far: Mesh
var water_near: Mesh
var rays: MultiMeshInstance3D
var stage := Stage.new()
var main: Node3D
var fish: MultiMesh
var fish_node: Node3D
var war := 0.0
var _shade_tex: Texture2D
const SHADE_X := 96.0

func dress() -> void: _cliffs(); _water(height_map(), grid()); _rocks(); _pebbles(); _reef(); _rays()
func props(m: Node3D) -> void: main = m; add_child(stage); stage.build(m); _fish()
func soft(P: Vector3) -> bool: return -P.z < Course.LAVA - 6.0
func dust(P: Vector3) -> Color: return Fx.SAND if -P.z < Course.LAVA else Fx.FOAM if P.y < 2.0 and -P.z < Course.ROCK + 14.0 else Color(.34, .31, .25)
func grit(P: Vector3) -> Color: return Color(1.0, .86, .66) if -P.z < Course.LAVA else Color(.7, .68, .66)
func underfoot(P: Vector3) -> String: return "sand" if -P.z < Course.LAVA else "wet" if P.y < 1.1 or -P.z < Course.ROCK + 14.0 else "rock"
func beds(at: Vector3) -> Dictionary: var s := smoothstep(110.0, 285.0, -at.z); return {surf = .10 + s * .55, wind = .22, gulls = .20 + s * .16, scurry = .40 * (1.0 - s)}
func bow() -> Vector3: return stage.bow()
func muzzle(i: int) -> void: stage.fire(i)
func event(e: Dictionary, _mine: bool, _d: float) -> void:
	if e.t == "blast" and e.x == MatchSim.K.ARROW: stage.land(e.pos)

func _ground(m: ShaderMaterial) -> void:
	ground_mats.append(m)
	if gl:
		m.set_shader_parameter("rock_shade", _shade()); m.set_shader_parameter("shade_box", Vector4(-SHADE_X, -20, 2 * SHADE_X, 760))
	for k in ["sand", "sand_n", "lava", "lava_n", "reef", "foam", "caustic"]:
		m.set_shader_parameter(k, load(E + k + ".jpg"))

## Paints each rock's long afternoon shadow into a map the ground samples.
func _shade() -> Texture2D:
	if _shade_tex: return _shade_tex
	var W := 480; var H := 1536; var b := PackedByteArray(); b.resize(W * H)
	var ts: Vector3 = to_sun; var dn := -Vector2(ts.x, -ts.z).normalized(); var slope := Vector2(ts.x, ts.z).length() / ts.y
	var cast: Array = course.rocks.map(func(r): return [r.pos, r.h, r.r]); cast.append_array(course.roofs.map(func(q): return [q.pos, 1.2, 3.1]))
	for r in cast:
		var c := Vector2(r[0].x, -r[0].z); var L := minf(r[1] * 1.1 * slope, r[1] * 2.4); var R: float = r[2] * 1.05
		var lo := c - Vector2.ONE * (L + R); var hi := c + Vector2.ONE * (L + R)
		for y in range(maxi(0, int((lo.y + 20) / 760 * H)), mini(H, int((hi.y + 20) / 760 * H) + 1)):
			for x in range(maxi(0, int((lo.x + SHADE_X) / (2 * SHADE_X) * W)), mini(W, int((hi.x + SHADE_X) / (2 * SHADE_X) * W) + 1)):
				var q := Vector2(x / float(W) * 2 * SHADE_X - SHADE_X, y / float(H) * 760 - 20) - c
				var u := clampf(q.dot(dn) / L, 0, 1); var d := (q - dn * u * L).length() / (R * (1.0 - u * .45))
				b[y * W + x] = maxi(b[y * W + x], int(255 * smoothstep(1.12, .8, d) * (1.0 - u * .25)))
	_shade_tex = ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_L8, b)); return _shade_tex

func _water(tex: Texture2D, grid: Vector4) -> void:
	water_near = _fan(150); water_far = _fan(50)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("wn_tex", load(E + "water_n.jpg")); mat.set_shader_parameter("foam", load(E + "foam.jpg"))
	mat.set_shader_parameter("heights", tex); mat.set_shader_parameter("grid", grid)
	mat.set_shader_parameter("lift", 2.4)
	water = MeshInstance3D.new(); water.mesh = water_near; water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(water)

## Dense near the camera, reaching the horizon.
func _fan(n: int) -> Mesh:
	var V := PackedVector3Array(); var I := PackedInt32Array(); var ax := PackedFloat32Array()
	for i in n + 1:
		var u := (i / float(n)) * 2.0 - 1.0
		ax.append(signf(u) * (absf(u) * 46.0 + pow(absf(u), 7.0) * 1100.0))
	for z in ax: for x in ax: V.append(Vector3(x, 0, z))
	for j in n: for i in n:
		var a := j * (n + 1) + i
		I.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-1200, -5, -1200), Vector3(2400, 10, 2400)); return m

## Scanned sea cliffs down both sides and behind the nests, where the course put them.
func _cliffs() -> void:
	var src := [first_mesh("res://assets/rocks/coastal_cliff_02.glb"), first_mesh("res://assets/rocks/namaqualand_cliff_02.glb")]
	var mats := [rock_mat(src[0], Color(.40, .38, .36), .07, .7), rock_mat(src[1], Color(.36, .345, .33), .07, .7)]
	for m in mats: m.set_shader_parameter("grain_scale", .22)
	var lists: Array = [[] as Array[Transform3D], [] as Array[Transform3D]]
	for c in beach.cliffs:
		var bb: AABB = src[c.kind].mesh.get_aabb(); var b := Basis(Vector3.UP, c.yaw) * Basis.from_scale(c.scale)
		lists[c.kind].append(Transform3D(b, c.at - b * Vector3(bb.get_center().x, bb.position.y, bb.end.z)))
	for k in 2: _scatter(src[k].mesh, mats[k], lists[k])

func _pebbles() -> void:
	# Grit, shells and broken eggs: the small stuff that sells the scale
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var src := first_mesh("res://assets/rocks/namaqualand_boulder_05.glb")
	var st := SurfaceTool.new(); st.create_from(src.mesh, 0)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.mesh.surface_get_arrays(0))
	var ico := SphereMesh.new(); ico.radius = .5; ico.height = .7; ico.radial_segments = 7; ico.rings = 3
	var mat: StandardMaterial3D = src.mesh.surface_get_material(0).duplicate(); mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = linear
	mat.albedo_color = Color(1.1, 1.0, .9)
	for cell in 39 * 3:                      # small cells, so few are drawn at once
		var band := cell / 3
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = small_stone(); mm.instance_count = 95
		for i in 95:
			var p := lerpf(-6.0, Course.SHORE, (band + rng.randf()) / 24.0) if band < 24 else lerpf(Course.ROCK + 2, Course.FINISH + 20, (band - 24 + rng.randf()) / 15.0); var x := (cell % 3 - 1.5 + rng.randf()) / 1.5 * (Course.half(p) + 1.0)
			var s := .035 + .20 * pow(rng.randf(), 4.0)
			var b := Basis.from_euler(Vector3(rng.randf() * .6, rng.randf() * TAU, rng.randf() * .6)).scaled(Vector3(s * rng.randf_range(.7, 1.6), s * .7, s))
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, course.height(x, -p) + relief.t[posmod(roundi(-p / .1), 200) * 200 + posmod(roundi(x / .1), 200)] + s * .12, -p)))
			var g := rng.randf_range(.35, 1.0)
			mm.set_instance_color(i, Color(g, g * .93, g * .84) if rng.randf() < .8 else Color(1.5, 1.42, 1.3))
		_mmi(mm, mat, false).visibility_range_end = 24.0
		var far: MultiMesh = mm.duplicate(); far.mesh = small_stone(20); var o := _mmi(far, mat, false); o.visibility_range_begin = 24.0; o.visibility_range_end = 46.0
	# Hatched eggs round the nests
	var egg := SphereMesh.new(); egg.radius = .075; egg.height = .11; egg.is_hemisphere = true; egg.radial_segments = 14; egg.rings = 5
	var em := StandardMaterial3D.new(); em.albedo_color = Color(.78, .72, .62); em.roughness = .7; em.cull_mode = BaseMaterial3D.CULL_DISABLED
	em.backlight_enabled = true; em.backlight = Color(.16, .10, .06)
	var mm2 := MultiMesh.new(); mm2.transform_format = MultiMesh.TRANSFORM_3D; mm2.mesh = egg; mm2.instance_count = 150
	for i in 150:
		var a := rng.randf() * TAU; var q := sqrt(rng.randf()); var x := cos(a) * q * (Tune.NEST_HALF_WIDTH + 6.0); var z := sin(a) * q * 8.0
		var b := Basis.from_euler(Vector3(rng.randf_range(-2.4, 2.4), rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(.6, 1.0))
		mm2.set_instance_transform(i, Transform3D(b, Vector3(x, course.height(x, z) + .06, z)))
	_mmi(mm2, em).visibility_range_end = 70.0
	# Driftwood
	var log_ := first_mesh("res://assets/rocks/dead_tree_trunk_02.glb"); var lm: StandardMaterial3D = log_.mesh.surface_get_material(0).duplicate(); lm.albedo_color = Color(1.15, 1.05, .95)
	var lb := log_.mesh.get_aabb(); var ax := lb.size.max_axis_index()
	var logs: Array[Transform3D] = []
	for i in course.trunks.size():
		var t := course.trunks[i]; var f := Vector3(t.dir.x, 0, -t.dir.y); var e := Vector3(t.pos.x, 0, t.pos.z) + f * t.half; var w := Vector3(t.pos.x, 0, t.pos.z) - f * t.half
		e.y = course.height(e.x, e.z); w.y = course.height(w.x, w.z); f = (e - w).normalized(); var sd := f.cross(Vector3.UP).normalized(); var u := sd.cross(f)
		var th := 1.15 / maxf(lb.size.y, .01); var ln := t.half * 2.15 / lb.size[ax]
		var B := Basis(f * ln, u * th, sd * th) if ax == 0 else Basis(sd * th, u * th, -f * ln)
		logs.append(Transform3D(B, (e + w) * .5 + Vector3(0, .32, 0) - B * lb.get_center()))
	_scatter(log_.mesh, lm, logs)

func _reef() -> void:
	# Kelp and sea fans on the channel floors
	var rng := RandomNumberGenerator.new(); rng.seed = 8
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 9:                          # ruffled ribbons round a holdfast
		var a := blade * 2.4; var d := Vector3(cos(a), 0, sin(a)); var side := Vector3(-d.z, 0, d.x); var hgt := .45 + .55 * fmod(blade * .61, 1.0); var V: Array = []
		for s in 13:
			var u := s / 12.0; var w := .085 * sin(PI * pow(u * .92 + .06, .6)) * (.7 + .5 * hgt); var c := d * (.03 + u * u * .34 * (1.2 - hgt)) + Vector3(0, u * hgt, 0) + side * sin(u * 5.0 + blade) * .035
			for q in [-1.0, 0.0, 1.0]: V.append([c + side * w * q + d * (sin(u * 19.0 + q * 1.9 + blade) * .028 * absf(q)), u, (d + side * q * .6 + Vector3(0, .5, 0)).normalized()])
		for s in 12: for q in 2:
			var k := s * 3 + q
			for v in [k, k + 3, k + 1, k + 1, k + 3, k + 4]: st.set_normal(V[v][2]); st.set_uv(Vector2(absf(v % 3 - 1.0), V[v][1])); st.add_vertex(V[v][0])
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode cull_disabled;
#include "res://shaders/gamma.gdshaderinc"
global uniform float sim_time; varying float h; varying float r; varying float e;
void vertex(){ h=UV.y; e=UV.x; vec3 w=MODEL_MATRIX[3].xyz; r=fract(w.x*3.7+w.z*1.3);
float s=sin(sim_time*1.1+w.x*.4+w.z*.3+h*2.5)*.22*h*h; VERTEX.x+=s; VERTEX.z+=s*.6; }
void fragment(){ vec3 c=mix(vec3(.10,.13,.02),vec3(.34,.20,.04),r); ALBEDO=to_light(c*(.35+h)*(1.25-.45*(1.-e))); BACKLIGHT=to_light(c*.8); EMISSION=to_light(c*h*.5); ROUGHNESS=.6; }"""
	var mat := ShaderMaterial.new(); mat.shader = sh
	var plant := st.commit()
	for band in 12:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = plant; mm.instance_count = 100
		for i in 100:
			var p := lerpf(Course.SHORE + 3, Course.ROCK - 4, (band + rng.randf()) / 12.0)
			var x := roundf(rng.randf_range(-1, 1) * Course.half(p) / 9.0) * 9.0 + rng.randfn(0, 2.6); var y := course.height(x, -p)
			var s := rng.randf_range(.8, 2.6) if y < -2.4 else 0.001
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - .05, -p)))
		_mmi(mm, mat, false).visibility_range_end = 60.0
	var src := first_mesh("res://assets/rocks/coast_land_rocks_02.glb"); var bb := src.mesh.get_aabb(); var rm := rock_mat(src, Color(.42, .44, .36), 0.0, 0.0)   # outcrops on the channel floor
	var list: Array[Transform3D] = []
	for i in 46:
		var p := rng.randf_range(Course.SHORE + 6, Course.ROCK - 8); var x := rng.randf_range(-1, 1) * Course.half(p); var y := course.height(x, -p); var s := rng.randf_range(.45, 1.05)
		if y < -2.6: var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 1.3, s)); list.append(Transform3D(b, Vector3(x, y - .25, -p) - b * Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)))
	_scatter(src.mesh, rm, list, 55.0, 1 << 30, false)

func _rays() -> void:
	var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, -.5, 0)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/ray.gdshader")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = 18
	rays = _mmi(mm, mat, false); rays.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 200, 1800))

func _detail(c: Vector3, f: Vector3, half: float) -> void:
	super(c, f, half); var w := water_far if -c.z < Course.LAVA - 75.0 else water_near
	if water.mesh != w: water.mesh = w

func update(cam: Camera3D, t: float, dt: float) -> void:
	var c := cam.global_position; close = -c.z < Course.SHORE + 16.0 or -c.z > Course.ROCK - 22.0; super(cam, t, dt)
	water.position = Vector3(snappedf(c.x, 1.0), 0, snappedf(c.z, 1.0))
	rays.visible = under_k > .3
	if rays.visible:
		var r := cam.global_basis.x
		for i in 18:
			# World-anchored columns, wrapped around the camera
			var ox := fposmod(i * 7.31 - c.x, 34.0) - 17.0; var oz := fposmod(i * 11.7 - c.z, 30.0) - 15.0
			var top := Vector3(c.x + ox, .1, c.z + oz)
			var dn := Vector3(-.30, 1, .36).normalized()
			mm_set(rays.multimesh, i, Transform3D(Basis(r * (1.2 + fmod(i * .7, 1.9)), dn * 13.0, r.cross(dn)), top))

func live(dt: float) -> void:
	if -main.cam_pos.z > Course.LAVA + 30.0: return
	for i in 7:
		var p := 34.0 + i * 47.0; var x: float = [-62.0, 27.0, -20.0, 66.0, -38.0, 48.0, -70.0][i]; var d := absf(-main.cam_pos.z - p)
		if d < 120.0 and randf() < dt * 10.0:
			var P := Vector3(x, course.height(x, -p), -p); var far := d > 45.0
			main.fx.puff(P + main.fx.rnd(.6), Vector3(randf_range(1.0, 3.0), randf_range(5.0, 9.0), randf_range(-.6, .6)), Color(.20, .185, .17).lerp(Color(.50, .45, .38), clampf(d / 90.0, .1, .85)) * randf_range(.8, 1.25), .5, 2.45, -2.4, 7.0 if far else 5.0, 0)
			if randf() < .7: main.fx.puff(P + main.fx.rnd(.5), Vector3(0, 1.6, 0), Color(1.0, .52, .14), .55, .4, -2.0, .4, 0)
	war -= dt
	if war < 0 and main.g != main.G.DIG:
		war = randf_range(1.2, 3.4) if main.hushed < .1 else 3.0; var a := randf_range(-1.0, 1.0); var P: Vector3 = main.cam_pos + Vector3(sin(a) * 95.0, 0, -cos(a) * randf_range(60, 110)); P.x = clampf(P.x, -80, 80)
		if -P.z > Course.LAVA: return
		P.y = course.height(P.x, P.z); main.fx.mortar(P, 2.6, Color(.30, .26, .21)); main.fx.puff(P + Vector3(0, 1.5, 0), Vector3.ZERO, Color(1.0, .72, .35), 4.0, .22, 0, .6, 0); main.snd.at("boom", main.cam_pos + (P - main.cam_pos).limit_length(22.0), -7, .62)

func _fish() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var S := [-.5, -.47, -.40, -.28, -.12, .05, .20, .31, .37]; var H := [.004, .035, .080, .125, .150, .138, .092, .046, .030]
	var pt := func(i: int, j: int) -> Array: var a := j / 10.0 * TAU; var n := Vector3(sin(a), cos(a) * .45, 0).normalized(); return [Vector3(sin(a) * H[i] * .36, cos(a) * H[i], S[i]), n]
	var tri := func(v: Array) -> void: for q in v: st.set_normal(q[1]); st.set_uv(Vector2(0, q[0].y / .15)); st.add_vertex(q[0])
	for i in 8: for j in 10: tri.call([pt.call(i, j), pt.call(i + 1, j), pt.call(i, j + 1)]); tri.call([pt.call(i, j + 1), pt.call(i + 1, j), pt.call(i + 1, j + 1)])
	for f in [[[0, .03, .36], [0, .16, .50], [0, .02, .44]], [[0, -.03, .36], [0, .02, .44], [0, -.16, .50]], [[0, .03, .36], [0, .02, .44], [0, -.03, .36]], [[0, .13, -.20], [0, .215, -.06], [0, .14, .04]], [[0, .14, .04], [0, .215, -.06], [0, .165, .20]], [[0, .14, .04], [0, .165, .20], [0, .09, .20]], [[0, -.12, .02], [0, -.10, .18], [0, -.18, .12]], [[.045, -.03, -.24], [.12, -.08, -.10], [.05, -.07, -.18]], [[-.045, -.03, -.24], [-.12, -.08, -.10], [-.05, -.07, -.18]]]:
		tri.call(f.map(func(v): return [Vector3(v[0], v[1], v[2]), Vector3(1, .2, 0).normalized()]))
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode cull_disabled; global uniform float sim_time; varying float y;
#include "res://shaders/gamma.gdshaderinc"
void vertex(){ y=UV.y; VERTEX.x+=sin(sim_time*14.+VERTEX.z*6.+float(INSTANCE_ID))*.07*(VERTEX.z+.5); }
void fragment(){ ALBEDO=to_light(mix(vec3(.75,.8,.78),vec3(.10,.17,.2),smoothstep(-.2,.6,y))); METALLIC=.4; ROUGHNESS=.28; EMISSION=to_light(vec3(.04,.09,.08)); }"""
	var m := ShaderMaterial.new(); m.shader = sh
	fish = MultiMesh.new(); fish.transform_format = MultiMesh.TRANSFORM_3D; fish.mesh = st.commit(); fish.instance_count = 150
	var o := MultiMeshInstance3D.new(); fish_node = o; o.multimesh = fish; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o)

func draw(sim: MatchSim, al: float, sd: float, mk: int) -> int:
	stage.draw(sim, al, sd); var dt := sd
	var hu := sim.hunter
	if hu.st > 0 and mk < 48:   # where the arrow is going
		var u := 1.0 - hu.t / Tune.DRAW_SECONDS if hu.st == 1 else 1.0
		main.marks.set_instance_transform(mk, Transform3D(main.along(0, course.normal(hu.aim.x, hu.aim.z), lerpf(8.5, 5.5, u)), hu.aim + Vector3(0, .35, 0))); main.marks.set_instance_color(mk, Color(1, 0, 0, .35 + .65 * u * (.7 + .3 * sin(main.gt * 30.0)))); mk += 1
	main.pebble -= dt
	for b in sim.boulders:                   # the line a boulder is about to take, and the grit that runs ahead of it
		if b.path.is_empty() or b.gpos.distance_to(main.cam_pos) > 70.0: continue
		for k in range(b.path.size() - 1, 0, -6):
			if mk >= 95: break
			var A := Vector3(b.path[k].x, 0, b.path[k].z); A.y = course.height(A.x, A.z) + .26; var u := 1.0 - k / float(b.path.size())
			main.marks.set_instance_transform(mk, Transform3D(main.along(0, course.normal(A.x, A.z), b.r * 1.5), A)); main.marks.set_instance_color(mk, Color(0, 0, 0, .75 + .75 * u)); mk += 1
		if main.pebble <= 0:
			main.phys.debris(b.gpos - Vector3(0, b.r * .6, 0), 3, .55, Color(.95, .90, .82))
			for k in 2: main.fx.puff(b.gpos - Vector3(0, b.r * .7, 0) + main.fx.rnd(.6), Vector3(0, 1.6, 2.4) + main.fx.rnd(1.0), Color(.62, .55, .46), .7, 1.0, 0, 2.4, 0)
	if main.pebble <= 0: main.pebble = .09
	if hu.st == 1:                           # light off the bow, until he looses
		main.glint_t -= dt
		if randf() < dt * 7.0: var B := stage.bow(); main.fx.glint(B, clampf(B.distance_to(main.cam_pos) / 45.0, .5, 2.2) * (1.0 + .5 * float(main.glint_t > 0)))
	var shoal := 0
	if -main.cam_pos.z > Course.SHORE - 30 and -main.cam_pos.z < Course.ROCK + 20:
		var i := -1
		while i < 149:
			i += 1; var s := i / 25; var sp := 0.25 + s * .03; var a: float = main.gt * sp + s * 2.0
			var C := Vector3(sin(s * 2.4) * 24.0, -2.6 - s % 3, -(Course.SHORE + 20.0 + s * 25.0)) + Vector3(cos(a) * 9, sin(a * 1.3) * .8, sin(a) * 6)
			var o := Vector3(sin(i * 2.1) * 1.5, sin(i * 3.7) * .9, cos(i * 1.7) * 1.8)
			if i % 25 == 0 and not main._seen(C, 4.0): i += 24; continue
			fish.set_instance_transform(shoal, Transform3D(main.along(-a + PI + sin(main.gt + i) * .15, Vector3.UP, .34), C + o + Vector3(0, sin(main.gt * 2 + i) * .1, 0))); shoal += 1
	fish.visible_instance_count = shoal; fish_node.visible = shoal > 0
	return mk
