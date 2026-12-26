class_name World extends Node3D
## Everything that does not move by itself: terrain, sea, rocks, sky and light.

var course: Course
var env: Environment
var sun: DirectionalLight3D
var near_patch: Node3D
var tracks: Tracks
var tiles: Array = []          # of the patch: [centre x, centre z, the same tile at three finenesses]
var chunks: Array = []         # of the terrain: [middle progress, the same strip at three finenesses]
var scatters: Array[Scatter] = []
var water_far: Mesh
var water_near: Mesh
var _tick := 0
var relief: Relief
var patch_mat: ShaderMaterial
var terra_mat: ShaderMaterial
var water: MeshInstance3D
var rays: MultiMeshInstance3D
var under_k := 0.0
var ground: PackedFloat32Array   # the drawn heights: as the course has them, but kept low where a cliff stands
var gl := false              # browser renderer: no shadow maps, the ground shader draws shadows
var ground_mats: Array[ShaderMaterial] = []
var sun_e := 2.5
var amb_e := 0.85
var _sky_mat: PanoramaSkyMaterial

const E := "res://assets/env/"
const ROCKS := ["namaqualand_boulder_04", "coast_rocks_05", "namaqualand_boulder_02", "namaqualand_boulder_05", "namaqualand_boulder_04"]

func build(c: Course) -> void:
	course = c
	gl = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if gl: sun_e = 1.55; amb_e = 1.0
	_cliffs()
	var tex := ImageTexture.create_from_image(Image.create_from_data(Course.NX, Course.NP, false, Image.FORMAT_RF, ground.to_byte_array()))
	var grid := Vector4(Course.X0, Course.P0, Course.CELL, 16.0)
	_light()
	var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/terrain.gdshader"); _ground(tm)
	_terrain(tm)
	var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/patch.gdshader"); _ground(pm)
	pm.set_shader_parameter("heights", tex); pm.set_shader_parameter("grid", grid)
	near_patch = Node3D.new()
	relief = Relief.new(c); pm.set_shader_parameter("relief", relief.tex); patch_mat = pm; terra_mat = tm
	_patch(pm); tracks = Tracks.new(); add_child(tracks); pm.set_shader_parameter("tracks", tracks.get_texture())
	add_child(near_patch)
	_water(tex, grid)
	_rocks()
	_pebbles()
	_reef()
	_rays()

## 80,000 triangles of sand round the camera: 10 cm squares close up, wider at the rim.
## The sand under your feet, in 8 m tiles. Only those in view are drawn, and only
## the nearest keep every 10 cm step.
func _patch(pm: Material) -> void:
	for j in 4: for i in 4:
		var lv := []
		for step in [.1, .2, .4]:
			var V := PackedVector3Array(); var I := PackedInt32Array(); var n := roundi(8.0 / step) + 1; var o := Vector3(i * 8.0 - 16.0, 0, j * 8.0 - 16.0)
			for y in n: for x in n: V.append(o + Vector3(x * step, 0, y * step))
			for y in n - 1: for x in n - 1: var k := y * n + x; I.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
			var q := []; q.resize(Mesh.ARRAY_MAX); q[0] = V; q[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
			var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = pm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false
			mi.custom_aabb = AABB(o + Vector3(0, -20, 0), Vector3(8, 60, 8)); near_patch.add_child(mi); lv.append(mi)
		tiles.append([i * 8.0 - 12.0, j * 8.0 - 12.0, lv])

func crater(p: Vector3, r: float, depth: float) -> void:
	relief.dig(p, r, depth); var h: Array[Vector4] = relief.holes.duplicate(); var n := h.size(); h.resize(Relief.MAXC)
	patch_mat.set_shader_parameter("holes", n); patch_mat.set_shader_parameter("hole", h)

func _ground(m: ShaderMaterial) -> void:
	ground_mats.append(m)
	if gl:
		m.set_shader_parameter("rock_shade", _shade()); m.set_shader_parameter("shade_box", Vector4(-50, -20, 100, 760))
	for k in ["sand", "sand_n", "lava", "lava_n", "reef", "foam", "caustic"]:
		m.set_shader_parameter(k, load(E + k + ".jpg"))

var _shade_tex: Texture2D
## Paints each rock's long afternoon shadow into a map the ground samples.
func _shade() -> Texture2D:
	if _shade_tex: return _shade_tex
	var W := 256; var H := 1536; var b := PackedByteArray(); b.resize(W * H)
	var ts: Vector3 = to_sun; var dn := -Vector2(ts.x, -ts.z).normalized(); var slope := Vector2(ts.x, ts.z).length() / ts.y
	for r in course.rocks:
		var c := Vector2(r.pos.x, -r.pos.z); var L := minf(r.h * 1.1 * slope, r.h * 2.4); var R := r.r * 1.05
		var lo := c - Vector2.ONE * (L + R); var hi := c + Vector2.ONE * (L + R)
		for y in range(maxi(0, int((lo.y + 20) / 760 * H)), mini(H, int((hi.y + 20) / 760 * H) + 1)):
			for x in range(maxi(0, int((lo.x + 50) / 100 * W)), mini(W, int((hi.x + 50) / 100 * W) + 1)):
				var q := Vector2(x / float(W) * 100 - 50, y / float(H) * 760 - 20) - c
				var u := clampf(q.dot(dn) / L, 0, 1); var d := (q - dn * u * L).length() / (R * (1.0 - u * .45))
				b[y * W + x] = maxi(b[y * W + x], int(255 * smoothstep(1.12, .8, d) * (1.0 - u * .25)))
	_shade_tex = ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_L8, b)); return _shade_tex

const to_sun := Vector3(0.40923, 0.35837, -0.83907)
func _light() -> void:
	env = Environment.new()
	_sky_mat = PanoramaSkyMaterial.new(); _sky_mat.panorama = load(E + "sky.hdr")
	var sky := Sky.new(); sky.sky_material = _sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky; env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 1.0
	env.sky_rotation = Vector3(0, deg_to_rad(16), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0; env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 1.0
	env.fog_enabled = true; env.fog_light_color = Color(0.60, 0.53, 0.45); env.fog_density = 0.0032
	env.fog_sun_scatter = 0.25; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.0
	env.glow_enabled = not gl; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = .98
	if gl:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.74, .72, .74)
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 5.0; env.tonemap_exposure = 1.05; env.adjustment_enabled = false; env.background_energy_multiplier = 1.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, -to_sun)
	sun.light_color = Color(1.0, 0.86, 0.72); sun.light_energy = sun_e
	sun.shadow_enabled = not gl; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0; sun.directional_shadow_split_1 = 0.22
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.4; sun.shadow_opacity = 0.92
	add_child(sun)
	RenderingServer.global_shader_parameter_set("sun_dir", to_sun)

## Strips of terrain, each at three finenesses. A short skirt hides the seam
## where a fine strip meets a coarse one.
func _terrain(mat: Material) -> void:
	var step := 40; var h := ground; var nx := Course.NX
	for c0 in range(0, Course.NP - 1, step):
		var c1 := mini(c0 + step, Course.NP - 1); var lv := []
		for s in [1, 2, 4]:
			var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var w := (nx - 1) / int(s) + 1; var rows := [c0]
			for j in range(c0, c1 + 1, s): rows.append(j)
			if rows[-1] != c1: rows.append(c1)
			rows.append(c1)
			for r in rows.size():
				var j: int = rows[r]; var drop := .7 if r == 0 or r == rows.size() - 1 else 0.0
				for i in range(0, nx, s):
					var k := j * nx + i; V.append(Vector3(Course.X0 + i * Course.CELL, h[k] - drop, -(Course.P0 + j * Course.CELL)))
					var l := h[k - 1] if i > 0 else h[k]; var q := h[k + 1] if i < nx - 1 else h[k]; var d := h[k - nx] if j > 0 else h[k]; var u := h[k + nx] if j < Course.NP - 1 else h[k]
					N.append(Vector3(l - q, 2.0 * Course.CELL, u - d).normalized())
			for r in rows.size() - 1: for i in w - 1: var a := r * w + i; I.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
			var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_INDEX] = I
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.visible = false; add_child(mi); lv.append(mi)
		chunks.append([Course.P0 + (c0 + c1) * .5 * Course.CELL, lv])

func _scatter(mesh: Mesh, mat: Material, list: Array[Transform3D], far := 0.0, cap := 1 << 30, shadow := true) -> Scatter:
	var o := Scatter.make(mesh, mat, list, far, cap, shadow); o.keep = 0.0 if gl else 24.0; scatters.append(o); add_child(o); return o

## Picks how much of everything to draw from here. Cheap, but not needed every frame.
func _detail(c: Vector3, f: Vector3, half: float) -> void:
	for t in tiles:
		var dx := maxf(absf(near_patch.position.x + t[0] - c.x) - 4.0, 0); var dz := maxf(absf(near_patch.position.z + t[1] - c.z) - 4.0, 0); var d := sqrt(dx * dx + dz * dz); var want := 0 if d < 5.0 else 1 if d < 12.0 else 2
		for k in 3: t[2][k].visible = k == want
	for t in chunks:
		var d := absf(-c.z - t[0]) - 16.0; var want := 0 if d < 26.0 else 1 if d < 85.0 else 2
		for k in 3: t[1][k].visible = k == want
	for x in scatters: x.update(c, f, half)
	var w := water_far if -c.z < Course.LAVA - 75.0 else water_near
	if water.mesh != w: water.mesh = w

func _water(tex: Texture2D, grid: Vector4) -> void:
	water_near = _fan(150); water_far = _fan(50)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("wn_tex", load(E + "water_n.jpg")); mat.set_shader_parameter("foam", load(E + "foam.jpg"))
	mat.set_shader_parameter("heights", tex); mat.set_shader_parameter("grid", grid)
	mat.set_shader_parameter("lift", 2.4 if gl else 1.0)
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

static func first_mesh(path: String) -> MeshInstance3D:
	var n: Node = load(path).instantiate()
	return n.find_children("*", "MeshInstance3D", true, false)[0] if not n is MeshInstance3D else n

## The scan's own maps, darkened to Galapagos basalt, in the rock shader.
func rock_mat(src: MeshInstance3D, tint: Color, foot := .10, dust := .5) -> ShaderMaterial:
	var o: StandardMaterial3D = src.mesh.surface_get_material(0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/rock.gdshader"); var bb := src.mesh.get_aabb()
	var q := {base_tex = o.albedo_texture, nor_tex = o.normal_texture, grain = load(E + "lava.jpg"), grain_n = load(E + "lava_n.jpg"), noise = load(E + "foam.jpg"), tint = Vector3(tint.r, tint.g, tint.b) * (1.5 if gl else 1.0), foot = foot, dust = dust, y0 = bb.position.y, y1 = bb.end.y}
	for k in q: m.set_shader_parameter(k, q[k])
	return m

func _rocks() -> void:
	for kind in ROCKS.size():
		var src := first_mesh("res://assets/rocks/%s.glb" % ROCKS[kind]); var bb := src.mesh.get_aabb()
		var mat := rock_mat(src, [Color(.24, .235, .235), Color(.19, .195, .21), Color(.21, .21, .21), Color(.22, .22, .22), Color(.17, .17, .18)][kind])
		var list: Array[Transform3D] = []
		for r: Course.Rock in course.rocks:
			if r.kind != kind: continue
			var s := Vector3(2.15 * r.r / bb.size.x, 1.25 * r.h / bb.size.y, 2.15 * r.r / bb.size.z); var b := Basis(Vector3.UP, r.yaw) * Basis().scaled(s)
			list.append(Transform3D(b, r.pos - b * Vector3(bb.get_center().x, bb.position.y + bb.size.y * .06, bb.get_center().z)))
		_scatter(src.mesh, mat, list)

## Scanned sea cliffs down both sides, left open round the hunter's ledges.
func _cliffs() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var src := [first_mesh("res://assets/rocks/coastal_cliff_02.glb"), first_mesh("res://assets/rocks/namaqualand_cliff_02.glb")]
	var mats := [rock_mat(src[0], Color(.40, .38, .36), .07, .7), rock_mat(src[1], Color(.36, .345, .33), .07, .7)]
	for m in mats: m.set_shader_parameter("grain_scale", .22)
	var lists: Array = [[] as Array[Transform3D], [] as Array[Transform3D]]
	ground = course.heights.duplicate(); var low := PackedFloat32Array(); low.resize(Course.NP * 2)
	for side in [-1.0, 1.0]:
		var p := -52.0; var i := 0 if side < 0 else 1
		while p < 735.0:
			var k := i % 2; i += 1; var bb: AABB = src[k].mesh.get_aabb(); var s: float = [1.95, 2.75][k] * rng.randf_range(.92, 1.12); var len_ := bb.size.x * s; var mid := p + len_ * .46
			if course.stands.any(func(q): return signf(q.x) == side and absf(-q.z - mid) < len_ * .5 + 7.0): p += 4.0; continue
			p += len_ * .86
			var y := 1e9
			for q in 13: y = minf(y, course.height(side * 45.0, -mid + len_ * (q / 12.0 - .5)))
			y -= 1.4
			var b := Basis(Vector3.UP, -side * PI / 2 + rng.randf_range(-.07, .07)) * Basis.from_scale(Vector3(s, s * rng.randf_range(1.0, 1.25), s))
			lists[k].append(Transform3D(b, Vector3(side * [46.6, 45.2][k], y, -mid) - b * Vector3(bb.get_center().x, bb.position.y, bb.end.z)))
			for j in Course.NP: var d := absf(Course.P0 + j * Course.CELL - mid) - len_ * .5; low[j * 2 + int(side > 0)] = maxf(low[j * 2 + int(side > 0)], smoothstep(1.0, -3.0, d))
	for k in 2: _scatter(src[k].mesh, mats[k], lists[k])
	for j in Course.NP: for i in Course.NX:
		var x := Course.X0 + i * Course.CELL; var w := smoothstep(43.0, 46.0, absf(x)) * low[j * 2 + int(x > 0)]
		if w > 0.0: var k := j * Course.NX + i; ground[k] = lerpf(ground[k], minf(ground[k], course.height(signf(x) * 44.0, -(Course.P0 + j * Course.CELL)) + maxf(0, absf(x) - 49.0) * 1.3), w)

func _mmi(mm: MultiMesh, mat: Material, shadow := true) -> MultiMeshInstance3D:
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat
	if not shadow: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o); return o

static var _stone := {}
## A scanned rock cut down to pebble size.
static func small_stone(least := 90) -> Mesh:
	if _stone.has(least): return _stone[least]
	var a := first_mesh("res://assets/rocks/namaqualand_boulder_05.glb").mesh.surface_get_arrays(0); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60, 60, [])
	var V: PackedVector3Array = a[0]; var bb := AABB(V[0], Vector3.ZERO); for v in V: bb = bb.expand(v)
	for i in V.size(): V[i] = (V[i] - bb.get_center()) / bb.size
	a[0] = V
	for l in im.get_surface_lod_count(0):
		var I := im.get_surface_lod_indices(0, l); if I.size() >= 3 * least: a[Mesh.ARRAY_INDEX] = I
	var re := {}; var I2 := PackedInt32Array(); var keep := PackedInt32Array()
	for i in a[Mesh.ARRAY_INDEX]:
		if not re.has(i): re[i] = keep.size(); keep.append(i)
		I2.append(re[i])
	var b := []; b.resize(Mesh.ARRAY_MAX); var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var u2 := PackedVector2Array()
	for i in keep: v2.append(a[0][i]); n2.append(a[1][i]); u2.append(a[Mesh.ARRAY_TEX_UV][i])
	b[0] = v2; b[1] = n2; b[Mesh.ARRAY_TEX_UV] = u2; b[Mesh.ARRAY_INDEX] = I2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); _stone[least] = m; return m

func _pebbles() -> void:
	# Grit, shells and broken eggs: the small stuff that sells the scale
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var src := first_mesh("res://assets/rocks/namaqualand_boulder_05.glb")
	var st := SurfaceTool.new(); st.create_from(src.mesh, 0)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.mesh.surface_get_arrays(0))
	var ico := SphereMesh.new(); ico.radius = .5; ico.height = .7; ico.radial_segments = 7; ico.rings = 3
	var mat: StandardMaterial3D = src.mesh.surface_get_material(0).duplicate(); mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.1, 1.0, .9)
	for band in 39:                          # short strips, so few are drawn at once
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = small_stone(); mm.instance_count = 140
		for i in 140:
			var p := lerpf(-6.0, Course.SHORE, (band + rng.randf()) / 24.0) if band < 24 else lerpf(Course.ROCK + 2, Course.FINISH + 20, (band - 24 + rng.randf()) / 15.0); var x := rng.randf_range(-44, 44)
			var s := .035 + .20 * pow(rng.randf(), 4.0)
			var b := Basis.from_euler(Vector3(rng.randf() * .6, rng.randf() * TAU, rng.randf() * .6)).scaled(Vector3(s * rng.randf_range(.7, 1.6), s * .7, s))
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, course.height(x, -p) + relief.t[posmod(roundi(-p / .1), 200) * 200 + posmod(roundi(x / .1), 200)] + s * .12, -p)))
			var g := rng.randf_range(.35, 1.0)
			mm.set_instance_color(i, Color(g, g * .93, g * .84) if rng.randf() < .8 else Color(1.5, 1.42, 1.3))
		_mmi(mm, mat, false).visibility_range_end = 24.0
		var far: MultiMesh = mm.duplicate(); far.mesh = small_stone(20); var o := _mmi(far, mat, false); o.visibility_range_begin = 24.0; o.visibility_range_end = 54.0
	# Hatched eggs round the nests
	var egg := SphereMesh.new(); egg.radius = .075; egg.height = .11; egg.is_hemisphere = true; egg.radial_segments = 14; egg.rings = 5
	var em := StandardMaterial3D.new(); em.albedo_color = Color(.78, .72, .62); em.roughness = .7; em.cull_mode = BaseMaterial3D.CULL_DISABLED
	em.backlight_enabled = true; em.backlight = Color(.16, .10, .06)
	var mm2 := MultiMesh.new(); mm2.transform_format = MultiMesh.TRANSFORM_3D; mm2.mesh = egg; mm2.instance_count = 90
	for i in 90:
		var a := rng.randf() * TAU; var q := sqrt(rng.randf()); var x := cos(a) * q * 27.0; var z := sin(a) * q * 8.0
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
global uniform float sim_time; varying float h; varying float r; varying float e;
void vertex(){ h=UV.y; e=UV.x; vec3 w=MODEL_MATRIX[3].xyz; r=fract(w.x*3.7+w.z*1.3);
float s=sin(sim_time*1.1+w.x*.4+w.z*.3+h*2.5)*.22*h*h; VERTEX.x+=s; VERTEX.z+=s*.6; }
void fragment(){ vec3 c=mix(vec3(.10,.13,.02),vec3(.34,.20,.04),r); ALBEDO=c*(.35+h)*(1.25-.45*(1.-e)); BACKLIGHT=c*.8; EMISSION=c*h*.5; ROUGHNESS=.6; }"""
	var mat := ShaderMaterial.new(); mat.shader = sh
	var plant := st.commit()
	for band in 12:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = plant; mm.instance_count = 65
		for i in 65:
			var p := lerpf(Course.SHORE + 3, Course.ROCK - 4, (band + rng.randf()) / 12.0)
			var x := roundf(rng.randf_range(-44, 44) / 9.0) * 9.0 + rng.randfn(0, 2.6); var y := course.height(x, -p)
			var s := rng.randf_range(.8, 2.6) if y < -2.4 else 0.001
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - .05, -p)))
		_mmi(mm, mat, false).visibility_range_end = 60.0
	var src := first_mesh("res://assets/rocks/coast_land_rocks_02.glb"); var bb := src.mesh.get_aabb(); var rm := rock_mat(src, Color(.42, .44, .36), 0.0, 0.0)   # outcrops on the channel floor
	var list: Array[Transform3D] = []
	for i in 34:
		var p := rng.randf_range(Course.SHORE + 6, Course.ROCK - 8); var x := rng.randf_range(-44, 44); var y := course.height(x, -p); var s := rng.randf_range(.45, 1.05)
		if y < -2.6: var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 1.3, s)); list.append(Transform3D(b, Vector3(x, y - .25, -p) - b * Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)))
	_scatter(src.mesh, rm, list, 55.0, 1 << 30, false)

func _rays() -> void:
	var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, -.5, 0)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/ray.gdshader")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = 18
	rays = _mmi(mm, mat, false); rays.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 200, 1800))

var _seen_at := Vector3(1e6, 0, 0)
var _seen_f := Vector3.ZERO
func update(cam: Camera3D, t: float, dt: float) -> void:
	RenderingServer.global_shader_parameter_set("sim_time", t); Grip.now = t
	var c := cam.global_position; var f := -cam.global_basis.z; f.y = 0; f = f.normalized()
	var g := c + f * 9.0
	near_patch.position = Vector3(snappedf(g.x, .4), 0, snappedf(g.z, .4))
	relief.centre = Vector2(near_patch.position.x, near_patch.position.z) if near_patch.visible else Vector2(0, 9999); terra_mat.set_shader_parameter("cut", Vector3(relief.centre.x, relief.centre.y, 16.0))
	near_patch.visible = -c.z < Course.SHORE + 16.0 or -c.z > Course.ROCK - 22.0
	if -c.z < Course.LAVA + 12.0: tracks.follow(c + f * 6.0); patch_mat.set_shader_parameter("track_box", Vector3(tracks.at.x, tracks.at.y, 1.0))
	_tick += 1
	if _tick % 4 == 1 or _tick < 4 or c.distance_squared_to(_seen_at) > 9.0 or f.dot(_seen_f) < .97:
		_seen_at = c; _seen_f = f; var v := cam.get_viewport().get_visible_rect().size
		_detail(c, f, cos(minf(atan(tan(deg_to_rad(cam.fov) * .5) * v.x / maxf(v.y, 1)) + .30, 1.5)))
	water.position = Vector3(snappedf(c.x, 1.0), 0, snappedf(c.z, 1.0))
	var sub := -c.z > Course.LAVA and c.y < Course.water(c.x, c.z, t)
	under_k = move_toward(under_k, 1.0 if sub else 0.0, dt * 9.0)
	env.fog_light_color = Color(0.60, 0.53, 0.45).lerp(Color(0.012, 0.15, 0.155) if not gl else Color(.05, .43, .41), under_k)
	env.fog_density = lerpf(0.0032, 0.052, under_k); env.fog_sun_scatter = lerpf(.25, .08, under_k)
	env.fog_sky_affect = under_k
	env.ambient_light_energy = lerpf(amb_e, amb_e * (.65 if not gl else 1.5), under_k)
	if gl: env.ambient_light_color = Color(.74, .72, .74).lerp(Color(.45, 1.0, .92), under_k)
	sun.light_color = Color(1.0, .86, .72).lerp(Color(.35, .95, .85), under_k); sun.light_energy = lerpf(sun_e, sun_e * .6, under_k)
	rays.visible = under_k > .3
	if rays.visible:
		var r := cam.global_basis.x
		for i in 18:
			# World-anchored columns, wrapped around the camera
			var ox := fposmod(i * 7.31 - c.x, 34.0) - 17.0; var oz := fposmod(i * 11.7 - c.z, 30.0) - 15.0
			var top := Vector3(c.x + ox, .1, c.z + oz)
			var dn := Vector3(-.30, 1, .36).normalized()
			mm_set(rays.multimesh, i, Transform3D(Basis(r * (1.2 + fmod(i * .7, 1.9)), dn * 13.0, r.cross(dn)), top))

static func mm_set(mm: MultiMesh, i: int, x: Transform3D) -> void: mm.set_instance_transform(i, x)
