class_name ArenaWorld extends World
## What the smaller arenas look like: four kinds of ground, props with their own
## textures, a crown on whoever is winning, and light that goes as time runs out.
var main: Node3D
var shade_map: Shade
var lay: ImageTexture
var lay_box: Vector4
var crown: MeshInstance3D
var beams: Array[MeshInstance3D] = []
var last_look := {}                 # the light when time is up; what is missing stays as it is
var _first := {}
var late := 0.0                     # 0 to 1 as time runs out
const PATCH := 72.0

# For a map to fill in
func floors() -> Array: return []                       # four of [texture path without .jpg, repeats a unit, tint, shiny]
func kinds(_x: float, _p: float) -> int: return 0       # which of them is here

func ground_shaders() -> Array: return ["res://shaders/arena_terrain.gdshader", "res://shaders/arena_patch.gdshader"]
func _ground(m: ShaderMaterial) -> void:
	ground_mats.append(m)
	if lay == null: _lay()
	m.set_shader_parameter("lay", lay); m.set_shader_parameter("lay_box", lay_box); m.set_shader_parameter("foam", load(E + "foam.jpg")); m.set_shader_parameter("caustic", load(E + "caustic.jpg"))
	var sc := Vector4.ZERO; var ti := []; var F := floors()
	for i in 4: m.set_shader_parameter("m%d" % i, load(F[i][0] + ".jpg")); m.set_shader_parameter("m%d_n" % i, load(F[i][0] + "_n.jpg")); sc[i] = F[i][1]; ti.append(Vector4(F[i][2].r, F[i][2].g, F[i][2].b, 0.0 if F[i][3] else 1.0))
	m.set_shader_parameter("m_scale", sc); m.set_shader_parameter("m_tint", Projection(ti[0], ti[1], ti[2], ti[3])); shaded(m)

func shaded(m: ShaderMaterial) -> void:
	if shade_map == null: shade_map = Shade.new(course.gx, -(course.gp + (course.np - 1) * course.cell), (course.nx - 1) * course.cell); add_child(shade_map); shade_map.gather(course)
	m.set_shader_parameter("still", shade_map.get_texture()); m.set_shader_parameter("still_box", shade_map.box())

func _lay() -> void:
	var n := 320; var w := (course.nx - 1) * course.cell; var z0 := -(course.gp + w); var b := PackedByteArray(); b.resize(n * n * 4)
	for j in n: for i in n:
		var x := course.gx + (i + .5) / n * w; var z := z0 + (j + .5) / n * w; var k := kinds(x, -z); var o := (j * n + i) * 4
		if k > 0: b[o + k - 1] = 255
		b[o + 3] = int(255 * course.lumps(x, z))
	lay = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, b)); lay_box = Vector4(course.gx, z0, 1.0 / w, 1.0 / w)

func props(m: Node3D) -> void: main = m; _first = look.duplicate()

# --- Things -------------------------------------------------------------------------
static var _parts := {}
## Every surface of a model as one mesh with its place baked in: [[mesh, material]...], and the size of it all.
static func parts(path: String) -> Array:
	if _parts.has(path): return _parts[path]
	var n: Node = load(path).instantiate(); var o := []; var bb := AABB(); var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var X := Transform3D.IDENTITY; var q: Node = mi
		while q is Node3D: X = q.transform * X; q = q.get_parent()
		for s in mi.mesh.get_surface_count():
			if (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var a := mi.mesh.surface_get_arrays(s)
			if a[1] == null: var st := SurfaceTool.new(); st.create_from(mi.mesh, s); st.generate_normals(); a = st.commit_to_arrays()
			var V: PackedVector3Array = a[0]; var N: PackedVector3Array = a[1]; var B := X.basis.inverse().transposed()
			for i in V.size(): V[i] = X * V[i]; N[i] = (B * N[i]).normalized()
			var U: Variant = a[Mesh.ARRAY_TEX_UV]
			if U == null or U.is_empty(): U = PackedVector2Array(); U.resize(V.size())
			var b := []; b.resize(Mesh.ARRAY_MAX); b[0] = V; b[1] = N; b[Mesh.ARRAY_TEX_UV] = U; b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); o.append([m, mi.mesh.surface_get_material(s)])
			bb = m.get_aabb() if first else bb.merge(m.get_aabb()); first = false
	n.free(); _parts[path] = [o, bb]; return _parts[path]

func prop_mat(src: BaseMaterial3D, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop.gdshader")
	if src:
		if src.albedo_texture: m.set_shader_parameter("base_tex", src.albedo_texture)
		if src.normal_enabled and src.normal_texture: m.set_shader_parameter("nor_tex", src.normal_texture)
		else: m.set_shader_parameter("bump", 0.0)
		if src.roughness_texture: m.set_shader_parameter("orm_tex", src.roughness_texture)
		m.set_shader_parameter("tint", src.albedo_color); m.set_shader_parameter("rough", src.roughness); m.set_shader_parameter("metal", src.metallic)
		if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: m.set_shader_parameter("cut", .5)
	else: m.set_shader_parameter("bump", 0.0)
	for k in p: m.set_shader_parameter(k, p[k])
	shaded(m); return m

## Copies of a model, each standing at a place, turned, and stretched to a size. An
## axis given as 0 keeps the shape of the one before it.
func put(path: String, list: Array, p := {}, far := 0.0, each := {}) -> void:
	if list.is_empty(): return
	var q := parts(path); var bb: AABB = q[1]; var X: Array[Transform3D] = []
	for l in list: X.append(stand(bb, l[0], l[1], l[2]))
	for i in q[0].size(): _scatter(q[0][i][0], prop_mat(q[0][i][1], p.merged(each.get(i, {}))), X, far)
static func stand(bb: AABB, at: Vector3, yaw: float, size: Vector3) -> Transform3D:
	var k := size / bb.size; var one := maxf(k.x, maxf(k.y, k.z)); for i in 3: if size[i] <= 0: k[i] = one
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(k); return Transform3D(b, at - b * Vector3(bb.get_center().x, bb.position.y, bb.get_center().z))

## A few copies of something that moves: set them each frame with show_at.
func movers(path: String, n: int, p := {}) -> Array:
	var o := []
	for s in parts(path)[0]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = s[0]; mm.instance_count = n; mm.visible_instance_count = 0; var q := _mmi(mm, prop_mat(s[1], p)); q.visible = false; q.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); o.append(q)
	return o
static func show_at(m: Array, X: Array) -> void:
	for q: MultiMeshInstance3D in m:
		q.visible = X.size() > 0; q.multimesh.visible_instance_count = X.size()
		for i in X.size(): q.multimesh.set_instance_transform(i, X[i])

func solid(mesh: Mesh, at: Transform3D, p: Dictionary) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = prop_mat(null, p); o.transform = at; add_child(o); return o

func beam(col: Color, r := 1.0, h := 60.0) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r * 1.25; c.bottom_radius = r; c.height = h; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 28; c.rings = 1
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/beam.gdshader"); m.set_shader_parameter("col", Vector3(col.r, col.g, col.b)); var o := MeshInstance3D.new(); o.mesh = c; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visible = false; add_child(o); beams.append(o); return o
static func shine(b: MeshInstance3D, at: Vector3, k: float) -> void:
	b.visible = k > .01; b.position = at + Vector3(0, (b.mesh as CylinderMesh).height * .5 - .5, 0); (b.material_override as ShaderMaterial).set_shader_parameter("k", k)

## Gold, eight points, a jewel under each.
static func _crown_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 48
	var ring := func(i: int, k: int) -> Vector3:
		var a := i * TAU / n; var u := absf(fposmod(i / 6.0, 1.0) - .5) * 2.0; var top := .34 + .42 * pow(u, 1.6); var r: float = [.50, .50, .56, .47, .46][k] + (.10 * u if k in [2, 3] else 0.0); return Vector3(cos(a) * r, [0.0, .12, top, top, 0.0][k], sin(a) * r)
	for i in n: for k in 4:
		var a: Vector3 = ring.call(i, k); var b: Vector3 = ring.call(i + 1, k); var c: Vector3 = ring.call(i, k + 1); var d: Vector3 = ring.call(i + 1, k + 1)
		for v in [a, c, b, b, c, d]: st.add_vertex(v)
	st.generate_normals(); return st.commit()

func _show_crown(al: float) -> void:
	var r := main.sim.goal.leader(main.sim) as MatchSim.Runner if main.g != main.G.MENU else null
	if crown == null:
		if r == null: return
		crown = MeshInstance3D.new(); crown.mesh = _crown_mesh(); var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, .72, .22); m.metallic = .85; m.roughness = .26; m.emission_enabled = true; m.emission = Color(1.0, .62, .15); m.emission_energy_multiplier = .55; m.cull_mode = BaseMaterial3D.CULL_DISABLED; crown.material_override = m; add_child(crown)
	crown.visible = r != null and r.st in [MatchSim.S.RUN, MatchSim.S.SWIM, MatchSim.S.HELD] and not r.hidden()
	if not crown.visible: return
	var P := r.prev.lerp(r.pos, al); var d := P.distance_to(main.cam_pos); var s := clampf(d * .045, .34 * r.size, 2.4)
	crown.transform = Transform3D(Basis(Vector3.UP, main.gt * 1.1).scaled(Vector3.ONE * s), P + Vector3(0, .62 * r.size + s * .35 + sin(main.gt * 2.6) * .05, 0))

func draw(_sim: MatchSim, al: float, _dt: float, mk: int) -> int: _show_crown(al); return mk

func update(cam: Camera3D, t: float, dt: float) -> void:
	if main and _first and main.sim:
		late = smoothstep(Tune.LIGHT_GOES_FROM, 1.0, t / maxf(main.sim.limit, 1.0)) if main.g != main.G.MENU else 0.0
		for k in last_look: look[k] = lerp(_first[k], last_look[k], late)
		sun_e = look.sun_e; amb_e = look.amb_e; env.background_energy_multiplier = look.sky_e
	super(cam, t, dt)
func leave() -> void: _parts.clear(); super()
