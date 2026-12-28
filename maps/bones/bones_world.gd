class_name BonesWorld extends ArenaWorld
## A graveyard of giants under a big moon.
const A := "res://maps/bones/art/"
const BONE := Vector4(1.16, 1.05, .82, 1)
var yard: BonesGround:
	get: return course as BonesGround
var tops: Array[MeshInstance3D] = []          # the loose bones
var heaps: Array[MeshInstance3D] = []         # stacks, leaning
var down_ := {}                               # stack: 0 standing to 1 on the ground
var stirs: MultiMesh
var dawn: MeshInstance3D
var brink: MeshInstance3D
var deep: MeshInstance3D                      # the dark under where the ground was
var cave := Vector4(1e6, 1e6, 0, 1e6)
var sense := 0.0

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 170.0, sky_e = .42, sand = Color(.30, .29, .27), sun = Color(.56, .74, 1.0), sun_e = 1.7, amb = Color(.30, .44, .74), amb_e = 1.4, fog = Color(.055, .10, .17), fog_d = .014, tone = 1.15}
	last_look = {}
func floors() -> Array: return [[A + "soil", .24, Color(.50, .50, .54), false], [A + "mud", .17, Color(.62, .62, .66), false], [A + "slabs", .20, Color(.62, .64, .68), false], [A + "gravel", .22, Color(.80, .78, .80), false]]
func kinds(x: float, p: float) -> int: return yard.kind(x, p)
func dust(P: Vector3) -> Color: return Color(.32, .31, .29) if yard.kind(P.x, -P.z) < 2 else Color(.42, .42, .42)
func underfoot(P: Vector3) -> String: return "sand" if yard.kind(P.x, -P.z) == 0 else "rock"
func beds(_at_: Vector3) -> Dictionary: return {wind = .42, surf = 0.0, gulls = 0.0, scurry = .08}

func ground_shaders() -> Array: return ["res://shaders/bones_terrain.gdshader", "res://shaders/bones_patch.gdshader"]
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
	# The low ways through are ribcages
	var hoops: Array[Transform3D] = []
	for t in yard.tunnels: for i in 6: hoops.append(Transform3D(Basis(Vector3.UP, t.yaw), t.pos + Vector3(0, -.05, (i - 2.5) * .98).rotated(Vector3.UP, t.yaw)))
	# A crack: the wall goes on over the top of it, with a tusk either side
	var over: Array[Transform3D] = []; var core: Array[Transform3D] = []; var tusks: Array[Transform3D] = []
	for c in yard.cracks:
		var q: Vector2 = c[0]; var w: Vector2 = c[1]; var o := w.orthogonal(); var yaw := atan2(o.x, o.y); var y := course.height(q.x, -q.y)
		for row in 3: for s in ([-1, 1] if row < 2 else [0]): var m: Vector2 = q + w * s * (.36 - row * .07); over.append(Transform3D(Basis(Vector3.UP, -yaw + PI) * Basis(Vector3.BACK, R.randf() * TAU) * Basis.from_scale(Vector3(1, 1, .48)), Vector3(m.x, y + 1.05 + row * .60, -m.y)))
		core.append(Transform3D(Basis(Vector3.UP, -yaw + PI) * Basis.from_scale(Vector3(.60, 1.35, 1.5)), Vector3(q.x, y + 1.30, -q.y)))
		for s in [-1, 1]: for e in [-1, 1]: var m: Vector2 = q + o * s * (BonesGround.CRACK + .10) + w * e * .82; tusks.append(Transform3D(Basis(Vector3.UP, -atan2(o.y * -s, o.x * -s)).scaled(Vector3(.20, .19, .3)), Vector3(m.x, y - .05, -m.y)))
	_scatter(_hoop(), prop_mat(null, bone), hoops); _scatter(_long_bone(4.0, .50), prop_mat(null, bone), over); _scatter(BoxMesh.new(), prop_mat(null, {base_tex = load(A + "bone.jpg"), tint = Vector4(.50, .44, .34, 1), rough = 1.0}), core); _scatter(_rib(), prop_mat(null, bone), tusks)
	for b in yard.perches: solid(_slab(R), Transform3D(Basis(Vector3.UP, b.yaw), b.pos), {tint = Vector4(1.25, 1.25, 1.25, 1), rough = .85, base_tex = load(A + "gravel.jpg")})
	# Holes: black, with the earth they came out of thrown up round them
	var rims: Array[Transform3D] = []; var pits: Array[Transform3D] = []
	for h in yard.holes: var B := along_ground(h, R.randf() * TAU); rims.append(Transform3D(B, h - Vector3(0, .05, 0))); pits.append(Transform3D(B, h + Vector3(0, .035, 0)))
	_scatter(_rim(R), prop_mat(null, {base_tex = load(A + "soil.jpg"), tint = Vector4(.60, .56, .52, 1), rough = 1.0}), rims)
	var dm := CylinderMesh.new(); dm.top_radius = .62; dm.bottom_radius = .62; dm.height = .01; dm.radial_segments = 24; _scatter(dm, prop_mat(null, {tint = Vector4(.004, .003, .003, 1), rough = 1.0}), pits)
	for k in BonesGround.LIDS: tops.append(solid(_blade(), Transform3D(Basis(), yard.lids[k]), {tint = BONE * 1.08, rough = .7, base_tex = load(A + "bone.jpg")}))
	var st := _stack()
	for k in yard.stacks: heaps.append(solid(st, Transform3D(Basis(Vector3.UP, R.randf() * TAU), k), {tint = BONE, rough = .75, base_tex = load(A + "bone.jpg")}))
	stirs = MultiMesh.new(); stirs.transform_format = MultiMesh.TRANSFORM_3D; stirs.use_colors = true; var pm := PlaneMesh.new(); pm.size = Vector2(2, 2); stirs.mesh = pm; stirs.instance_count = 40; stirs.visible_instance_count = 0
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/stir.gdshader"); var so := _mmi(stirs, sm); so.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120)); so.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var qm := QuadMesh.new(); qm.size = Vector2(330, 110); dawn = MeshInstance3D.new(); dawn.mesh = qm; var um := ShaderMaterial.new(); um.shader = load("res://shaders/sunup.gdshader"); dawn.material_override = um; dawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; dawn.position = SUNUP * 130.0 + Vector3(0, 14, 0); dawn.rotation.y = atan2(-SUNUP.x, -SUNUP.z); add_child(dawn)
	# Where the ground stops: earth going down into the dark
	var cm := CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = .93; cm.height = 9.0; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 96; cm.rings = 6
	brink = solid(cm, Transform3D(Basis(), Vector3(0, -4.75, 0)), {tint = Vector4(.55, .50, .46, 1), rough = 1.0, base_tex = load(A + "soil.jpg")}); brink.visible = false
	var fm := CylinderMesh.new(); fm.top_radius = .4; fm.bottom_radius = 400.0; fm.height = .1; fm.radial_segments = 32; fm.rings = 1; deep = MeshInstance3D.new(); deep.mesh = fm; var pit := StandardMaterial3D.new(); pit.albedo_color = Color(.012, .010, .010); pit.roughness = 1.0; pit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pit.disable_fog = true; deep.material_override = pit; deep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; deep.position.y = -8.5; deep.visible = false; add_child(deep)
const SUNUP := Vector3(-.55, 0, -.83)

static func along_ground(_h: Vector3, yaw: float) -> Basis: return Basis(Vector3.UP, yaw)
## Earth heaped round a hole, uneven.
static func _rim(R: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 26; var ring := []
	for lv in [[.50, -.16], [.60, .10], [.82, .19], [1.12, .10], [1.45, -.03]]:
		var o := PackedVector3Array()
		for i in n: var a := i * TAU / n; var j := 1.0 + .10 * sin(a * 3.0 + lv[0] * 4.0) + R.randf_range(-.05, .05); o.append(Vector3(cos(a) * lv[0] * j, lv[1] * (1.0 + .35 * sin(a * 2.0 + 1.0)), sin(a) * lv[0] * j))
		ring.append(o)
	for k in 4: for i in n: for v in [[k, i], [k + 1, i], [k, i + 1], [k, i + 1], [k + 1, i], [k + 1, i + 1]]: var q: Vector3 = ring[v[0]][v[1] % n]; st.set_uv(Vector2(q.x, q.z) * .5); st.add_vertex(q)
	return _done_mesh(st)
## A shoulder blade, big enough to cover one.
static func _blade() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _ball(st, Vector3(0, .13, 0), Vector3(.92, .10, .74)); _tube(st, PackedVector3Array([Vector3(-.80, .20, .05), Vector3(-.2, .30, .0), Vector3(.5, .27, -.05), Vector3(1.15, .20, -.02), Vector3(1.3, .18, 0)]), PackedFloat32Array([.03, .09, .12, .15, .03]), 9); _ball(st, Vector3(1.22, .19, 0), Vector3(.17, .15, .20)); return _done_mesh(st)
## Long bones leaning together.
static func _stack() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6: var a := i * TAU / 6; var f := Vector3(cos(a) * .62, 0, sin(a) * .62); var t := Vector3(cos(a + 2.6) * .16, 1.7 + .12 * sin(i * 2.0), sin(a + 2.6) * .16); _tube(st, PackedVector3Array([f, f.lerp(t, .06), f.lerp(t, .5), f.lerp(t, .94), t]), PackedFloat32Array([.05, .11, .06, .10, .05]), 8); _ball(st, t, Vector3(.10, .09, .10))
	return _done_mesh(st)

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
## The night, by how much of it has gone: sun, ambient light, haze, and how strong each is.
const NIGHT := [
	[0.0, Color(.56, .74, 1.0), 1.7, Color(.30, .44, .74), 1.4, Color(.055, .10, .17), .014, .42],
	[.45, Color(.60, .72, 1.0), 1.5, Color(.32, .42, .72), 1.3, Color(.07, .11, .20), .013, .50],
	[.72, Color(.80, .70, .86), 1.4, Color(.48, .44, .66), 1.4, Color(.20, .16, .25), .012, .80],
	[.90, Color(1.0, .68, .48), 1.9, Color(.72, .54, .56), 1.6, Color(.46, .27, .24), .011, .95],
	[1.0, Color(1.0, .80, .56), 2.7, Color(.92, .74, .62), 1.8, Color(.78, .50, .34), .010, 1.15]]
func update(cam: Camera3D, t: float, dt: float) -> void:
	var u := 0.0; if main and main.sim and main.g != main.G.MENU: u = clampf(t / maxf(main.sim.limit, 1.0), 0, 1)
	var a: Array = NIGHT[0]; var b: Array = NIGHT[0]
	for n in NIGHT:
		b = n; if n[0] >= u: break
		a = n
	var k: float = clampf((u - a[0]) / maxf(b[0] - a[0], .001), 0, 1); var dim := 1.0 - .62 * sense
	look.sun = (a[1] as Color).lerp(b[1], k); look.sun_e = lerpf(a[2], b[2], k) * dim; look.amb = (a[3] as Color).lerp(b[3], k).lerp(Color(.40, .44, .50), sense * .7); look.amb_e = lerpf(a[4], b[4], k) * dim; look.fog = (a[5] as Color).lerp(b[5], k) * lerpf(1.0, .40, sense); look.fog_d = lerpf(a[6], b[6], k); look.sky_e = lerpf(a[7], b[7], k) * lerpf(1.0, .35, sense)
	if dawn: var m: ShaderMaterial = dawn.material_override; m.set_shader_parameter("k", smoothstep(.40, 1.0, u) * lerpf(1.0, .5, sense)); m.set_shader_parameter("high", lerpf(-.34, -.02, smoothstep(.62, 1.0, u)))
	super(cam, t, dt)

func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as InfectSim; var fx: Fx = main.fx; var me: MatchSim.Runner = main.me
	# Bones that move
	for k in s.lids.size():
		var l := s.lids[k]; var h := yard.holes[k]; var P := l.at(h); var way := h - l.rest; P.y = course.height(P.x, P.z) + .16 * smoothstep(.55, 1.0, l.u); var o := tops[k]; var fly := maxf(0.0, l.wait - (Tune.LID_BACK_AFTER - .7)) / .7
		if fly > 0: P = l.rest.lerp(h, fly) + Vector3(0, sin(fly * PI) * 1.8, 0)      # thrown off, back to where it lay
		o.transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, fly * TAU), P + Vector3(sin(main.gt * 60.0 + k), 0, 0) * (.03 if s.under.values().any(func(u): return u[2] == 2 and u[1] == k) else 0.0))
	for k in heaps.size():
		var f := move_toward(down_.get(k, 0.0), float(s.fallen.has(k)), dt * (2.6 if s.fallen.has(k) else .6)); down_[k] = f; heaps[k].scale = Vector3(1.0 + .55 * f, maxf(.10, 1.0 - .90 * f * f), 1.0 + .55 * f)
	# Sand running into a hole that something is on its way up
	var due := s.under.values().filter(func(u): return u[2] > 0).map(func(u): return u[1]) + s.up_from.values()
	for h in due: var P := yard.holes[h]; if P.distance_to(main.cam_pos) < 40 and randf() < dt * 40.0: var a := randf() * TAU; fx.puff(P + Vector3(cos(a) * .9, .22, sin(a) * .9), Vector3(-cos(a) * 1.1, .15, -sin(a) * 1.1), dust(P) * 1.5, .10, .7, .8, 1.8, 0)
	# The ground going
	var left := s.limit - s.time; var R := Vector4(1e6, 1e6, 0, 1e6)
	if yard.next < 90:
		var i := s.ring - 1; var since: float = Tune.CAVE_RINGS[i][0] - left if i >= 0 else 0.0
		R = Vector4((Tune.CAVE_RINGS[i - 1][1] if since < 2.5 else yard.hold) if i > 0 or i == 0 and since >= 2.5 else 1e6, yard.hold if i >= 0 else 1e6, minf(60.0, 9.0 * since * since) if i >= 0 else 0.0, yard.next)
		if yard.next < yard.hold: for n in 3: var a := randf() * TAU; var q := Vector3(cos(a), 0, sin(a)) * (yard.next + randf() * 5.0); q.y = course.height(q.x, q.z); if q.distance_to(main.cam_pos) < 34 and randf() < dt * 60.0: fx.puff(q, Vector3(0, 1.6, 0) + fx.rnd(.8), dust(q) * 1.2, .5, 1.4, .8, 2.4, 0)
	if R != cave: cave = R; RenderingServer.global_shader_parameter_set("cave_in", R)
	brink.visible = yard.hold < 90; deep.visible = brink.visible
	if brink.visible and brink.scale.x != yard.hold - .45: brink.scale = Vector3(yard.hold - .45, 1, yard.hold - .45); main.loose.bits = main.loose.bits.filter(func(b): return not yard.deadly(b.p.x, b.p.z))
	var warn := 1.0 if yard.next < yard.hold else 0.0
	for m in ground_mats: m.set_shader_parameter("ring", Vector4(0, 0, yard.next, warn * (.55 + .45 * sin(main.gt * 9.0)))); m.set_shader_parameter("ring_col", Vector3(1.0, .62, .30))
	# Movement, to something that sees nothing else
	var hunts: bool = me != null and main.g == main.G.PLAY and me.side == 1; s.eye = me if hunts else null; sense = move_toward(sense, float(hunts), dt * 1.8); RenderingServer.global_shader_parameter_set("sense", sense)
	var n := 0
	if hunts:
		for r in s.runners:
			if r.side == 1 or r.st == MatchSim.S.DEAD: continue
			var h := s.senses(me, r) * maxf(s.heat[r.id], .10); if h < .03 or n >= 38: continue
			var P := r.prev.lerp(r.pos, al); stirs.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * lerpf(.35, 1.25, h)), Vector3(P.x, P.y + .28, P.z))); stirs.set_instance_color(n, Color(h, r.id * .37, 0)); n += 1
		for f in s.flares:
			if n >= 38 or f[0].distance_to(me.pos) > Tune.SENSE_FAR * f[1]: continue
			var h: float = f[1] * clampf(f[2] / f[3] * 1.6, 0, 1); stirs.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * lerpf(.4, 1.5, h)), f[0] + Vector3(0, 3.1 if InfectSim.carries(f) else .45, 0))); stirs.set_instance_color(n, Color(h, .5, 0)); n += 1
	if s.under.has(me.id if me else -1) and s.under[me.id][2] == 0: stirs.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * 1.7), yard.holes[s.under[me.id][1]] + Vector3(0, .3, 0))); stirs.set_instance_color(n, Color(1, 0, 0)); n += 1
	stirs.visible_instance_count = n
	# Little signs on the lizards
	for r in s.runners: if s.blind.has(r.id) and randf() < dt * 26.0: fx.puff(r.pos + Vector3(0, .3, 0), fx.rnd(.9), Color(1.1, 1.1, 1.08), .07, .5, 2.0, .6, 0)
	return mk

func leave() -> void:
	RenderingServer.global_shader_parameter_set("cave_in", Vector4(1e6, 1e6, 0, 1e6)); RenderingServer.global_shader_parameter_set("sense", 0.0); super()

func event(e: Dictionary, mine: bool, d: float) -> void:
	var p: Vector3 = e.pos; var snd: Node = main.snd; var fx: Fx = main.fx; var me: MatchSim.Runner = main.me; var felt := me != null and me.st == MatchSim.S.RUN and me.pos.distance_to(p) < Tune.HOLE_FELT
	match e.t:
		"heart":
			if mine: snd.at("thud", p, 4, .55); main.thump(45); main.get_tree().create_timer(.22).timeout.connect(func(): main.thump(70)); main.shake = maxf(main.shake, .10)
		"coils": snd.at("hiss", p, 5 if d < 14 else -4, .9); if mine: main.thump(25)
		"springs": snd.at("whoosh", p, 3 if d < 12 else -6, .8); fx.burst(p, 7, 2.6, dust(p)); if mine: main.thump(40); main.shake = maxf(main.shake, .25)
		"misses": snd.at("snap", p, 0 if d < 12 else -8, 1.2); fx.burst(p, 6, 1.8, dust(p)); if mine: main.thump(90)
		"joins": snd.at("crunch", p, 5 if mine else -2, .8); if mine: main.thump(320); main.shake = maxf(main.shake, .8)
		"rescue": snd.at("crunch", p, 3, 1.3); snd.at("yowl", p, -6, 1.5); fx.burst(p, 12, 3.0, dust(p)); if mine: main.thump(110); main._own("yes", 1.0, .5)
		"sneeze": snd.at("sneeze", p, 5 if mine else -1); var y: float = main.sim.runners[e.who].yaw; for k in 26: var a := y + randf_range(-.5, .5); fx.puff(p + Vector3(-sin(y) * .7, .25, -cos(y) * .7), Vector3(-sin(a), randf_range(-.1, .35), -cos(a)) * randf_range(3.0, 7.0), Color(1.1, 1.1, 1.08), .10, .6, 3.0, 1.4, 0)
		"blinded": if mine: main.thump(180)
		"clatter": snd.at("crack", p, 5, 1.3); snd.at("snap", p, 3, .7); fx.burst(p + Vector3(0, .4, 0), 14, 3.0, Color(.55, .52, .45)); if mine: main.thump(120)
		"dives": snd.at("scratch", p, 0, .8); fx.burst(p, 10, 2.4, dust(p)); if mine: main.thump(70)
		"picks": if mine: main.thump(12)
		"trickle":
			snd.at("hiss", p, -7 if d < 25 else -16, 1.5); if felt and me.side == 0: main.thump(60); main.get_tree().create_timer(.25).timeout.connect(func(): main.thump(60))
		"emerges":
			snd.at("scratch", p, 3); if mine and main.sim.lasted.get(e.who, 0.0) > main.sim.time - 4.0: snd.at("turn", p, 2)
			fx.burst(p, 16, 3.6, dust(p)); if mine: main.thump(120); main.rig.steer = me.yaw; main.cam_pos = p + Vector3(0, 2, 0)
		"pounds": snd.at("thud", p, 6, .8); fx.burst(p, 5, 1.6, dust(p)); if mine or felt: main.thump(80); main.shake = maxf(main.shake, .25)
		"bursts": snd.at("crack", p, 8, .8); snd.at("boom", p, -4, 1.5); fx.burst(p, 26, 5.0, Color(.55, .52, .45)); if mine or felt: main.thump(220); main.shake = maxf(main.shake, .7)
		"shoves": snd.at("slide", p, 2, .8)
		"lid": snd.at("thud", p, 5, 1.2); fx.burst(p, 12, 2.4, dust(p)); if mine: main.thump(140)
		"groans": snd.at("rumble", main._to(me.pos if me else p, 1.0), 6, .8); main.thump(400); main.shake = maxf(main.shake, .6)
		"caves": snd.at("boom", main._to(Vector3(0, 0, 0), 5.0), 6, .6); snd.at("rumble", main._to(p, 4.0), 8); main.thump(600); main.shake = maxf(main.shake, 1.2)
		"over":
			var r: Dictionary = main.sim.report(); print("INFECTION ", JSON.stringify(r)); _note(r)

## One line a round, for tuning.
func _note(d: Dictionary) -> void:
	var at := "user://infection.jsonl"; var f := FileAccess.open(at, FileAccess.READ_WRITE if FileAccess.file_exists(at) else FileAccess.WRITE); if f: f.seek_end(); f.store_line(JSON.stringify(d)); f.close()
