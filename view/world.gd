class_name World extends Node3D
## Everything that does not move by itself: terrain, sea, rocks, sky and light.

var course: Ground
var to_sun: Vector3:
	get: return course.to_sun
var env: Environment
var sun: DirectionalLight3D
var near_patch: Node3D
var tracks: Tracks
var tiles: Array = []          # of the patch: [centre x, centre z, the same tile at three finenesses]
var chunks: Array = []         # of the terrain: [middle, half its size, the same tile at three finenesses]
var scatters: Array[Scatter] = []
var _tick := 0
var relief: Relief
var patch_mat: ShaderMaterial
var terra_mat: ShaderMaterial
var under_k := 0.0
var gl := true               # no shadow maps: the ground shader draws shadows, on phones as in the browser
var linear := false          # phone renderer: vertex colours need converting, see gamma.gdshaderinc
var ground_mats: Array[ShaderMaterial] = []
var sun_e := 2.5
var amb_e := 0.85
var _sky_mat: PanoramaSkyMaterial

const E := "res://assets/env/"
const ROCKS := ["namaqualand_boulder_04", "coast_rocks_05", "namaqualand_boulder_02", "namaqualand_boulder_05", "namaqualand_boulder_04"]

# What a map can change about its light
var look := {sky = E + "sky.hdr", sky_turn = 16.0, sky_e = 1.0, sun = Color(1.0, .86, .72), sun_e = 1.55, amb = Color(.74, .72, .74), amb_e = 1.0, fog = Color(.60, .53, .45), fog_d = .0032, tone = 1.05}
var birds := true                   # seabirds wheeling high up
var close := true                   # draw the fine sand here?

## Puts the map up. Maps add their own things in dress().
func build(c: Ground) -> void:
	Fx.SAND = look.get("sand", Color(.43, .345, .24)); course = c; linear = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	sun_e = look.sun_e; amb_e = look.amb_e; _light(); relief = Relief.new(c); near_patch = Node3D.new(); tracks = Tracks.new(); tracks.soft = soft
	var tm := ShaderMaterial.new(); tm.shader = load(ground_shaders()[0]); _ground(tm); _terrain(tm); terra_mat = tm
	var pm := ShaderMaterial.new(); pm.shader = load(ground_shaders()[1]); _ground(pm); patch_mat = pm
	pm.set_shader_parameter("heights", height_map()); pm.set_shader_parameter("grid", grid()); pm.set_shader_parameter("relief", relief.tex)
	_patch(pm); add_child(tracks); pm.set_shader_parameter("tracks", tracks.get_texture()); add_child(near_patch); dress()

var _hm: ImageTexture
func height_map() -> ImageTexture:
	if _hm == null: _hm = ImageTexture.create_from_image(Image.create_from_data(course.nx, course.np, false, Image.FORMAT_RF, course.heights.to_byte_array()))
	return _hm
func grid() -> Vector4: return Vector4(course.gx, course.gp, course.cell, 16.0)

# For a map to fill in ---------------------------------------------------------
func ground_shaders() -> Array: return ["res://shaders/terrain.gdshader", "res://shaders/patch.gdshader"]
func _ground(m: ShaderMaterial) -> void: ground_mats.append(m)       # its textures
func dress() -> void: _rocks()
func props(_main: Node3D) -> void: pass                    # once everything else exists
func draw(_sim: MatchSim, _al: float, _dt: float, mk: int) -> int: return mk      # what moves here besides animals; mk counts ground marks used
func live(_dt: float) -> void: pass                        # smoke, far-off trouble
func poses(_r: MatchSim.Runner, _P: Vector3, _yaw: float, _d: float, _dt: float) -> bool: return false      # draws a lizard doing something only done here
func event(_e: Dictionary, _mine: bool, _d: float) -> void: pass                  # something only this map does
func soft(P: Vector3) -> bool: return course.sandy(P.x, P.z)       # takes a print
func dust(_P: Vector3) -> Color: return Fx.SAND            # what gets kicked up
func grit(_P: Vector3) -> Color: return Color(1.0, .86, .66)       # and thrown out by a blast
func underfoot(P: Vector3) -> String: return "sand" if course.sandy(P.x, P.z) else "rock"
func beds(_at: Vector3) -> Dictionary: return {}           # how loud each background sound is
func mood() -> float: return 0.0      # how worked up the place itself is, for the drums
## The nearest place for the camera that is not inside a big animal.
var tension := 0.0                  # 0 to 1: something of yours is wound up; the picture draws in
func clear_of(p: Vector3) -> Vector3: return p
func muffled() -> float: return 0.0                       # under the ground
func blobs(_al: float) -> Array: return []                 # round shadows of big moving things: [nearness, (x, z, 0, -size)]
func mouth(q: MatchSim.Pred, _al: float) -> Vector3: return q.pos       # where a hunter only this map has holds its catch
func muzzle(_i: int) -> void: pass                    # a gun has just gone off
func bow() -> Vector3: return Vector3.ZERO                   # where a hunter's glint comes from
func replayed(_on: bool) -> void: pass                     # a replay starts or ends: put back what only this map keeps

## Lets go of everything, the shared leftovers included.
func leave() -> void: Scatter._made.clear(); _stone.clear(); queue_free()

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

func _light() -> void:
	env = Environment.new()
	_sky_mat = PanoramaSkyMaterial.new(); _sky_mat.panorama = load(look.sky)
	var sky := Sky.new(); sky.sky_material = _sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky; env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = look.sky_e
	env.sky_rotation = Vector3(0, deg_to_rad(look.sky_turn), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = look.amb; env.ambient_light_energy = amb_e
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 5.0; env.tonemap_exposure = look.tone      # the same on phones and in the browser
	env.fog_enabled = true; env.fog_light_color = look.fog; env.fog_density = look.fog_d
	env.fog_sun_scatter = 0.25; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.0
	env.glow_enabled = look.get("bloom", false) and RenderingServer.get_current_rendering_method() == "mobile"; env.glow_hdr_threshold = 1.0; env.glow_intensity = .55; env.glow_strength = .95; env.glow_bloom = 0.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, -to_sun)
	sun.light_color = look.sun; sun.light_energy = sun_e
	sun.shadow_enabled = not gl; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0; sun.directional_shadow_split_1 = 0.22
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.4; sun.shadow_opacity = 0.92
	add_child(sun)
	RenderingServer.global_shader_parameter_set("sun_dir", to_sun)

## Tiles of terrain, each at three finenesses. A short skirt hides the seam
## where a fine tile meets a coarse one.
func _terrain(mat: Material) -> void:
	var step := 40; var h := course.heights; var nx := course.nx
	for c0 in range(0, course.np - 1, step): for a0 in range(0, nx - 1, 97):
		var c1 := mini(c0 + step, course.np - 1); var a1 := mini(a0 + 97, nx - 1); if nx - 1 - a1 < 20: a1 = nx - 1
		if a1 - a0 < 20: continue
		var lv := []
		for s in [1, 2, 4]:
			var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var rows := _marks(c0, c1, s); var cols := _marks(a0, a1, s); var w := cols.size()
			for r in rows.size():
				var j: int = rows[r]
				for c in w:
					var i: int = cols[c]; var drop := .7 if r == 0 or r == rows.size() - 1 or c == 0 or c == w - 1 else 0.0
					var k := j * nx + i; V.append(Vector3(course.gx + i * course.cell, h[k] - drop, -(course.gp + j * course.cell)))
					var l := h[k - 1] if i > 0 else h[k]; var q := h[k + 1] if i < nx - 1 else h[k]; var d := h[k - nx] if j > 0 else h[k]; var u := h[k + nx] if j < course.np - 1 else h[k]
					N.append(Vector3(l - q, 2.0 * course.cell, u - d).normalized())
			for r in rows.size() - 1: for i in w - 1: var a := r * w + i; if V[a].y > -24.0 or V[a + 1].y > -24.0 or V[a + w].y > -24.0 or V[a + w + 1].y > -24.0: I.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
			if I.is_empty(): I = PackedInt32Array([0, 0, 0])      # nothing but sky here
			var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_INDEX] = I
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.visible = false; add_child(mi); lv.append(mi)
		chunks.append([Vector2(course.gx + (a0 + a1) * .5 * course.cell, -(course.gp + (c0 + c1) * .5 * course.cell)), Vector2(a1 - a0, c1 - c0) * .5 * course.cell, lv])

## Grid lines from a to b, with both ends doubled for the skirt.
static func _marks(a: int, b: int, s: int) -> Array:
	var o := [a]; for j in range(a, b + 1, s): o.append(j)
	if o[-1] != b: o.append(b)
	o.append(b); return o

func _scatter(mesh: Mesh, mat: Material, list: Array[Transform3D], far := 0.0, cap := 1 << 30, shadow := true) -> Scatter:
	var o := Scatter.make(mesh, mat, list, far, cap, shadow); o.keep = 0.0 if gl else 24.0; scatters.append(o); add_child(o); return o

## Picks how much of everything to draw from here. Cheap, but not needed every frame.
func _detail(c: Vector3, f: Vector3, half: float) -> void:
	for t in tiles:
		var dx := maxf(absf(near_patch.position.x + t[0] - c.x) - 4.0, 0); var dz := maxf(absf(near_patch.position.z + t[1] - c.z) - 4.0, 0); var d := sqrt(dx * dx + dz * dz); var want := 0 if d < 5.0 else 1 if d < 12.0 else 2
		for k in 3: t[2][k].visible = k == want
	for t in chunks:
		var d := Vector2(maxf(absf(c.x - t[0].x) - t[1].x, 0), maxf(absf(c.z - t[0].y) - t[1].y, 0)).length(); var want := 0 if d < 24.0 else 1 if d < 75.0 else 2
		for k in 3: t[2][k].visible = k == want
	for x in scatters: x.update(c, f, half)

static func first_mesh(path: String) -> MeshInstance3D:
	var n: Node = load(path).instantiate()
	return n.find_children("*", "MeshInstance3D", true, false)[0] if not n is MeshInstance3D else n

## The scan's own maps, darkened to Galapagos basalt, in the rock shader.
func rock_mat(src: MeshInstance3D, tint: Color, foot := .10, dust := .5) -> ShaderMaterial:
	var o: StandardMaterial3D = src.mesh.surface_get_material(0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/rock.gdshader"); var bb := src.mesh.get_aabb()
	var q := {base_tex = o.albedo_texture, nor_tex = o.normal_texture, grain = load(E + "lava.jpg"), grain_n = load(E + "lava_n.jpg"), noise = load(E + "foam.jpg"), tint = Vector3(tint.r, tint.g, tint.b) * (1.5 if gl else 1.0), foot = foot, dust = dust, y0 = bb.position.y, y1 = bb.end.y}
	for k in q: m.set_shader_parameter(k, q[k])
	return m

func _rocks(slabs := true) -> void:
	for kind in ROCKS.size():
		var src := first_mesh("res://assets/rocks/%s.glb" % ROCKS[kind]); var bb := src.mesh.get_aabb()
		var mat := rock_mat(src, [Color(.24, .235, .235), Color(.19, .195, .21), Color(.21, .21, .21), Color(.22, .22, .22), Color(.17, .17, .18)][kind])
		var list: Array[Transform3D] = []
		for r: Ground.Rock in course.rocks:
			if r.kind != kind: continue
			var s := Vector3(2.15 * r.r / bb.size.x, 1.25 * r.h / bb.size.y, 2.15 * r.r / bb.size.z); var b := Basis(Vector3.UP, r.yaw) * Basis().scaled(s)
			list.append(Transform3D(b, r.pos - b * Vector3(bb.get_center().x, bb.position.y + bb.size.y * .06, bb.get_center().z)))
		if kind == 2 and slabs:      # flat slabs for the overhangs, resting on their two boulders
			for q in course.roofs:
				var s := Vector3(2.15 * q.long / bb.size.x, 1.0 / bb.size.y, 2.3 * q.deep / bb.size.z); var b := Basis(Vector3.UP, q.yaw) * Basis(Vector3.FORWARD, .05) * Basis().scaled(s)
				list.append(Transform3D(b, q.pos - b * Vector3(bb.get_center().x, bb.position.y + bb.size.y * .12, bb.get_center().z)))
		_scatter(src.mesh, mat, list)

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

var _seen_at := Vector3(1e6, 0, 0)
var _seen_f := Vector3.ZERO
func update(cam: Camera3D, t: float, dt: float) -> void:
	RenderingServer.global_shader_parameter_set("sim_time", t); Grip.now = t
	var c := cam.global_position; var f := -cam.global_basis.z; f.y = 0; f = f.normalized()
	var g := c + f * 9.0
	near_patch.position = Vector3(snappedf(g.x, .4), 0, snappedf(g.z, .4))
	relief.centre = Vector2(near_patch.position.x, near_patch.position.z) if near_patch.visible else Vector2(0, 9999); terra_mat.set_shader_parameter("cut", Vector3(relief.centre.x, relief.centre.y, 16.0))
	near_patch.visible = close
	if soft(c + f * 6.0) or soft(c): tracks.follow(c + f * 6.0); patch_mat.set_shader_parameter("track_box", Vector3(tracks.at.x, tracks.at.y, 1.0))
	_tick += 1
	if _tick % 4 == 1 or _tick < 4 or c.distance_squared_to(_seen_at) > 9.0 or f.dot(_seen_f) < .97:
		_seen_at = c; _seen_f = f; var v := cam.get_viewport().get_visible_rect().size
		_detail(c, f, cos(minf(atan(tan(deg_to_rad(cam.fov) * .5) * v.x / maxf(v.y, 1)) + .30, 1.5)))
	var sub := course.has_sea(c.x, -c.z) and c.y < course.sea(c.x, c.z, t); under_k = move_toward(under_k, 1.0 if sub else 0.0, dt * 9.0)
	env.fog_light_color = look.fog.lerp(Color(.05, .43, .41), under_k)
	env.fog_density = lerpf(look.fog_d, 0.052, under_k); env.fog_sun_scatter = lerpf(.25, .08, under_k)
	env.fog_sky_affect = under_k
	env.ambient_light_energy = lerpf(amb_e, amb_e * 1.5, under_k)
	env.ambient_light_color = look.amb.lerp(Color(.45, 1.0, .92), under_k)
	env.background_energy_multiplier = look.sky_e
	sun.light_color = look.sun.lerp(Color(.35, .95, .85), under_k); sun.light_energy = lerpf(sun_e, sun_e * .6, under_k)

static func mm_set(mm: MultiMesh, i: int, x: Transform3D) -> void: mm.set_instance_transform(i, x)
