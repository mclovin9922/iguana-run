class_name Stage extends Node3D
## The set pieces: the hunter and his arrows, rockfall, blowholes, and the
## green summit with its arch, which has to read as the finish from far below.

const MAN := 12.5            # a grown human, to the same scale as a hatchling
var main: Node3D
var man: Node3D
var arrows: MultiMesh        # 0 is in flight, the rest stay where they landed
var stuck := 0
var stones: MultiMesh
var stones_node: Node3D
var mans_yaw := 0.0
var beams: Array[MeshInstance3D] = []

func build(m: Node3D) -> void:
	main = m; var c: Course = m.course
	man = load("res://assets/people/archer.glb").instantiate(); man.scale = Vector3.ONE * MAN; add_child(man)
	for mi: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var t: StandardMaterial3D = mi.mesh.surface_get_material(i).duplicate(); t.cull_mode = BaseMaterial3D.CULL_DISABLED
			t.rim_enabled = not m.world.gl; t.rim = .35; mi.set_surface_override_material(i, t)
	arrows = _mm(_arrow(), _plain(Color(.20, .13, .08), .7), 15)      # the last is for birds
	for i in Tune.GUNS + 1: _gunner(i == Tune.GUNS)
	var rs := World.first_mesh("res://assets/rocks/namaqualand_boulder_04.glb"); stones = _mm(Scatter.levels(rs.mesh, 1 << 30)[1], m.world.rock_mat(rs, Color(.34, .32, .30), 0.0, 0.0), Tune.N_BOULDER); stones_node = get_child(-1); _bb = rs.mesh.get_aabb()
	_arch(c, Scatter.levels(rs.mesh, 1 << 30)[0], m.world.rock_mat(rs, Color(.40, .37, .34), 0.0, .35)); _grass(c); _vent_rims(c)

## The others up there: the same build of man, two of them with shotguns.
var gunners: Array[Node3D] = []
var turned: PackedFloat32Array = []
func _gunner(bow_: bool) -> void:
	var o := man.duplicate(); add_child(o); gunners.append(o); turned.append(0.0)
	if bow_: return
	var gone := StandardMaterial3D.new(); gone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gone.albedo_color = Color(0, 0, 0, 0)
	for mi: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		for i in [4, 5]: if i < mi.mesh.get_surface_count(): mi.set_surface_override_material(i, gone)      # no quiver, no bow
	var iron := _plain(Color(.07, .07, .08), .35); iron.metallic = .8; var wood := _plain(Color(.23, .11, .05), .5); var g := Node3D.new(); o.add_child(g); g.position = Vector3(-.030, .850, .05)
	for q in [[Vector3(0, .012, .36), .0085, .46, iron], [Vector3(0, -.008, .33), .0075, .38, iron], [Vector3(0, -.010, .31), .0135, .13, wood]]:      # barrel, tube, the grip that slides
		var c := CylinderMesh.new(); c.top_radius = q[1]; c.bottom_radius = q[1]; c.height = q[2]; c.radial_segments = 14; c.rings = 0; _part(g, c, q[3], q[0], Vector3(PI / 2, 0, 0))
	for q in [[Vector3(0, .0, .10), Vector3(.022, .040, .11), iron, 0.0], [Vector3(0, -.022, -.01), Vector3(.020, .036, .14), wood, -.16], [Vector3(0, -.036, -.09), Vector3(.022, .062, .06), wood, -.1], [Vector3(0, .026, .575), Vector3(.004, .008, .006), iron, 0.0]]:
		var c := BoxMesh.new(); c.size = q[1]; _part(g, c, q[2], q[0], Vector3(q[3], 0, 0))
func _part(g: Node3D, m: Mesh, mat: Material, p: Vector3, r: Vector3) -> void:
	var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.position = p; o.rotation = r; g.add_child(o)

func barrel(i: int) -> Vector3: return gunners[i].global_transform * Vector3(-.030, .862, .65)

## Flame, smoke, and the shot itself going by.
func fire(i: int) -> void:
	var B := barrel(i); var m: Gunner = main.sim.guns[i]; var d := (m.aim - B).normalized(); var fx: Fx = main.fx; var far := B.distance_to(m.aim)
	fx.glint(B, 2.4); for k in 5: fx.puff(B + d * k * .5, d * 9.0, Color(1.0, .62, .2), .9, .12, 0, 1.4, 0)
	for k in 18: fx.puff(B + d, d * randf_range(3.0, 16.0) + fx.rnd(1.2), Color(.62, .60, .57) * randf_range(.8, 1.2), randf_range(.6, 1.3), randf_range(1.0, 2.4), -.3, 2.0, 0)
	for k in 26: var to := (m.aim + fx.rnd(Tune.GUN_SHOT_WIDTH * .8) - Vector3(0, 1, 0) - B).normalized(); fx.puff(B + to * 2.0, to * far / Tune.GUN_SHOT_FLIGHT, Color(1.0, .84, .5), .16, Tune.GUN_SHOT_FLIGHT * 1.15, 0, 0.0, 1)

func _gunners(sim: MatchSim, al: float, dt: float) -> void:
	var flies := false
	for i in gunners.size():
		var o := gunners[i]; if i >= sim.guns.size(): o.visible = false; continue
		var m := sim.guns[i]; o.visible = main.cam_pos.distance_to(m.pos) < 230.0 and (m.stand >= 0 or m.st > 0) and sim.hunter.pos.distance_to(m.pos) > 2.0
		if o.position.distance_to(m.pos) > .5: o.position = m.pos; turned[i] = m.yaw
		turned[i] = lerp_angle(turned[i], m.yaw if m.st > 0 else m.yaw + sin(main.gt * .4 + i) * .3, 1.0 - exp(-dt * 6.0)); var up := atan2(m.aim.y - m.pos.y - 10.5, Vector2(m.aim.x - m.pos.x, m.aim.z - m.pos.z).length()) if m.st > 0 else -.15
		o.rotation = Vector3(0, turned[i] + PI, 0); o.rotate_object_local(Vector3.RIGHT, -up * .75)
		if m.st == 1 and randf() < dt * 7.0: main.fx.glint(barrel(i), clampf(barrel(i).distance_to(main.cam_pos) / 45.0, .5, 2.2) * (1.6 if m.bird == main.bird and main.bird else 1.0))
		if m.bow and m.st == 2:
			flies = true; var a := m.pos + Gunner.UP; var u := clampf(1.0 - (m.t - al * MatchSim.DT) / m.flight(), 0, 1); var d := (m.aim - a).normalized(); var p := a.lerp(m.aim, u)
			arrows.set_instance_transform(14, Transform3D(Basis.looking_at(d), p)); main.fx.puff(p, Vector3.ZERO, Color(.8, .76, .7), .22, .5, 0, 1.5, 0)
	if not flies: arrows.set_instance_transform(14, Transform3D(Basis().scaled(Vector3.ONE * .0001), Vector3(0, -90, 0)))

var _bb: AABB
func _plain(c: Color, r: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.vertex_color_use_as_albedo = false; return m

func _mm(mesh: Mesh, mat: Material, n: int) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * .0001), Vector3(0, -90, 0)))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o); return mm

## Points along -Z, tip at the origin.
func _arrow() -> Mesh:
	var st := SurfaceTool.new(); var L := 5.6
	var shaft := CylinderMesh.new(); shaft.top_radius = .05; shaft.bottom_radius = .05; shaft.height = L; shaft.radial_segments = 8; shaft.rings = 0
	var head := CylinderMesh.new(); head.top_radius = 0.0; head.bottom_radius = .15; head.height = .55; head.radial_segments = 4; head.rings = 0
	var R := Basis(Vector3.RIGHT, -PI / 2)
	st.append_from(shaft, 0, Transform3D(R, Vector3(0, 0, L * .5 + .3))); st.append_from(head, 0, Transform3D(R, Vector3(0, 0, .27)))
	var am := st.commit(); st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:   # feathers: thin blades lying along the shaft
		var o := Vector3(cos(i * TAU / 3 + .5), sin(i * TAU / 3 + .5), 0); var z0 := L - .95; var z1 := L + .15; var nn := o.cross(Vector3.BACK)
		for t in [[o * .04 + Vector3(0, 0, z0), o * .24 + Vector3(0, 0, z0 + .4), o * .04 + Vector3(0, 0, z1)], [o * .24 + Vector3(0, 0, z0 + .4), o * .26 + Vector3(0, 0, z1 + .1), o * .04 + Vector3(0, 0, z1)]]:
			for f in 2: for v in ([0, 1, 2] if f == 0 else [2, 1, 0]): st.set_normal(nn if f == 0 else -nn); st.set_uv(Vector2.ZERO); st.add_vertex(t[v])
	return st.commit(am)

func _arch(c: Course, rock: Mesh, rm: Material) -> void:
	# Weathered boulders piled into two legs with long slabs across them, dark against the sky
	var g := func(x: float, p: float) -> float: return c.height(x, -p)
	var P := Course.FINISH; var bb := rock.get_aabb(); var rng := RandomNumberGenerator.new(); rng.seed = 41
	var parts := []      # where, how big, which way round
	for side: float in [-1.0, 1.0]:
		var y: float = g.call(side * 11.8, P) - 1.2
		for k in 5:
			var w := 6.8 - k * .45 + rng.randf_range(-.4, .4); var h := 4.4 - k * .22
			parts.append([Vector3(side * (11.8 - k * .32) + rng.randf_range(-.3, .3), y + h * .5, -P + rng.randf_range(-.4, .4)), Vector3(w, h * 1.45, w * .95), Vector3(rng.randf_range(-.16, .16), rng.randf_range(0, TAU), rng.randf_range(-.14, .14))]); y += h * .86
		for k in 4:
			var a := 14.5 + k * 3.2; parts.append([Vector3(side * a, g.call(side * a, P - 2 + k * 2) + .6, -P + 3 - k * 2.2), Vector3(5.6 - k * .8, 4.4 - k * .7, 5.4 - k * .6), Vector3(rng.randf_range(-.3, .3), rng.randf_range(0, TAU), 0)])
	var top: float = maxf(g.call(-11.8, P), g.call(11.8, P)) + 16.6
	for q in [[-7.4, 0.0, 17.5, 5.0], [7.6, .5, 17.0, 5.2], [0.4, .7, 16.0, 4.6]]: parts.append([Vector3(q[0], top + q[1], -P + q[0] * .05), Vector3(q[2], q[3], 6.4), Vector3(.06, q[0] * .02, -q[0] * .006)])
	for q in parts:
		var m := MeshInstance3D.new(); m.mesh = rock; m.material_override = rm
		var b := Basis.from_euler(q[2]) * Basis.from_scale(Vector3(q[1].x / bb.size.x, q[1].y / bb.size.y, q[1].z / bb.size.z))
		m.transform = Transform3D(b, q[0] - b * bb.get_center()); add_child(m)
	# Light pouring through it
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/gamma.gdshaderinc"
global uniform float sim_time; varying float d;
void vertex(){ d=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz); }
void fragment(){ float s=sin(UV.x*3.14159); float e=pow(1.-UV.y,.6)*0.+pow(UV.y,1.4); ALBEDO=to_light(vec3(1.,.80,.45)); ALPHA=s*s*e*(.13+.03*sin(sim_time*1.3+UV.x*9.))*smoothstep(7.,30.,d); }"""
	for i in 3:
		var q := QuadMesh.new(); q.size = Vector2(24.0 - i * 6.0, 95.0); var m := MeshInstance3D.new(); m.mesh = q; var mt := ShaderMaterial.new(); mt.shader = sh; m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.position = Vector3(0, g.call(0, P) + 44.0, -P - 3.0 - i * 2.0); add_child(m); beams.append(m)

func _grass(c: Course) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := k * 2.4; var o := Vector3(cos(a), 0, sin(a)) * (.05 + .035 * k); var lean := Vector3(cos(a + .6), 0, sin(a + .6)) * (.10 + .02 * (k % 4)); var h := .30 + .07 * (k % 5); var w := Vector3(-sin(a), 0, cos(a)) * .022
		var mid := o + lean * .4 + Vector3(0, h * .6, 0); var tip := o + lean * 1.4 + Vector3(0, h, 0)
		for v in [[o - w, 0.0], [mid - w * .7, .6], [o + w, 0.0], [o + w, 0.0], [mid - w * .7, .6], [mid + w * .7, .6], [mid - w * .7, .6], [tip, 1.0], [mid + w * .7, .6]]:
			st.set_normal((Vector3.UP + lean).normalized()); st.set_uv(Vector2(0, v[1])); st.add_vertex(v[0])
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode cull_disabled; global uniform float sim_time; varying float h; varying float r;
#include "res://shaders/gamma.gdshaderinc"
void vertex(){ h=UV.y; vec3 w=MODEL_MATRIX[3].xyz; r=fract(w.x*1.7+w.z*2.3); VERTEX.x+=sin(sim_time*2.2+w.x*.5+w.z*.3)*.10*h*h; NORMAL=vec3(0.,1.,0.); }
void fragment(){ vec3 c=mix(vec3(.16,.26,.04),vec3(.44,.44,.12),r*r); ALBEDO=to_light(c*(.35+.9*h)); ROUGHNESS=.95; SPECULAR=.1; BACKLIGHT=to_light(c*.7); if(!FRONT_FACING) NORMAL=-NORMAL; }"""
	var mat := ShaderMaterial.new(); mat.shader = sh; var rng := RandomNumberGenerator.new(); rng.seed = 12; var mesh := st.commit()
	for band in 5:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = 900
		for i in 900:
			var p := lerpf(Course.SUMMIT - 42.0, Course.FINISH + 38.0, (band + rng.randf()) / 5.0); var x := rng.randf_range(-1, 1) * Course.half(p)
			var k := smoothstep(Course.SUMMIT - 46.0, Course.SUMMIT + 4.0, p); var s := rng.randf_range(.7, 1.7) if rng.randf() < k else .001
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, c.height(x, -p) - .02, -p)))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visibility_range_end = 85.0; add_child(o)

func _vent_rims(c: Course) -> void:
	# A dark throat ringed with broken lava, so it reads as a hole in the rock
	var src := World.first_mesh("res://assets/rocks/namaqualand_boulder_04.glb"); var bb := src.mesh.get_aabb(); var rng := RandomNumberGenerator.new(); rng.seed = 8
	var list: Array[Transform3D] = []
	var disc := CylinderMesh.new(); disc.top_radius = .8; disc.bottom_radius = .8; disc.height = .04; disc.radial_segments = 20
	var hole := _mm(disc, _plain(Color(.012, .012, .014), .5), c.vents.size())
	for i in c.vents.size():
		var u := World_up(c.normal(c.vents[i].x, c.vents[i].z)); hole.set_instance_transform(i, Transform3D(u, c.vents[i] + u.y * .10))
		for k in 9:
			var a := k / 9.0 * TAU + rng.randf_range(-.12, .12); var s := rng.randf_range(.55, .85) / bb.size.x; var b := u * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.6, 1.1), s))
			list.append(Transform3D(b, c.vents[i] + u * Vector3(cos(a), .06, sin(a)) * .95 - b * bb.get_center()))
	main.world._scatter(src.mesh, main.world.rock_mat(src, Color(.17, .17, .18), 0.0, 0.0), list, 90.0, 900)

static func World_up(n: Vector3) -> Basis:
	var x := n.cross(Vector3.FORWARD).normalized(); return Basis(x, n, x.cross(n))

func bow() -> Vector3: return man.position + Vector3(sin(man.rotation.y) * 4.5, MAN * .84, cos(man.rotation.y) * 4.5)

func land(aim: Vector3) -> void:
	var d := (aim - bow()).normalized(); stuck = stuck % 13 + 1
	arrows.set_instance_transform(stuck, Transform3D(Basis.looking_at((d + Vector3(0, -.25, 0)).normalized()), aim + d * .8))

func draw(sim: MatchSim, al: float, dt: float) -> void:
	_gunners(sim, al, dt); var h := sim.hunter; var on: bool = main.cam_pos.distance_to(h.pos) < 230.0; man.visible = on
	if on:
		if man.position.distance_to(h.pos) > .5: man.position = h.pos; mans_yaw = MatchSim.dir_yaw(main.cam_pos.x - h.pos.x, main.cam_pos.z - h.pos.z)
		var want := h.yaw if h.st > 0 else MatchSim.dir_yaw(main.cam_pos.x - h.pos.x, main.cam_pos.z - h.pos.z) + sin(main.gt * .4) * .3
		mans_yaw = lerp_angle(mans_yaw, want, 1.0 - exp(-dt * 4.0)); man.rotation = Vector3(0, mans_yaw + PI, 0)
		var dip := atan2(h.pos.y + MAN * .84 - h.aim.y, Vector2(h.aim.x - h.pos.x, h.aim.z - h.pos.z).length()) if h.st > 0 else .1
		man.rotation = Vector3(0, mans_yaw + PI, 0); man.rotate_object_local(Vector3.RIGHT, dip * .55)
	if h.st == 2:
		var u := clampf(1.0 - (h.t - al * MatchSim.DT) / Tune.ARROW_FLIGHT, 0, 1); var a := bow(); var p := a.lerp(h.aim, u) + Vector3(0, sin(u * PI) * 3.0, 0); var q := a.lerp(h.aim, u + .02) + Vector3(0, sin((u + .02) * PI) * 3.0, 0)
		arrows.set_instance_transform(0, Transform3D(Basis.looking_at(q - p), p)); main.fx.puff(p, Vector3.ZERO, Color(.8, .76, .7), .22, .5, 0, 1.5, 0)
	else: arrows.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * .0001), Vector3(0, -90, 0)))
	var live := 0
	for i in sim.boulders.size():
		var b := sim.boulders[i]
		if not b.live: continue
		var s := b.r * 2.1; var B := Basis(Vector3.RIGHT, b.roll) * Basis(Vector3.FORWARD, i * 1.1) * Basis.from_scale(Vector3(s / _bb.size.x, s / _bb.size.y, s / _bb.size.z))
		stones.set_instance_transform(live, Transform3D(B, b.prev.lerp(b.pos, al) - B * _bb.get_center())); live += 1
		if randf() < dt * 16: main.fx.puff(b.pos - Vector3(0, b.r * .7, 0), main.fx.rnd(1.2), Color(.34, .30, .26), .6, .9, 1.0, 2.2, 0)
	stones.visible_instance_count = live; stones_node.visible = live > 0
	for m in beams: m.rotation.y = atan2(main.cam_pos.x - m.position.x, main.cam_pos.z - m.position.z)
	if sim._climbers or -main.cam_pos.z > Course.ROCK - 25:
		for i in main.course.vents.size():
			var ph := sim.vent_phase(i); var P: Vector3 = main.course.vents[i]
			if ph < .7 and randf() < dt * 60: main.fx.puff(P, Vector3(randf_range(-.8, .8), randf_range(9, 16), randf_range(-.8, .8)), Fx.FOAM, randf_range(.4, .9), randf_range(.6, 1.2), 13.0, 1.8, 0 if randf() < .6 else 1)
			elif ph > Tune.VENT_GAP - 1.0 and randf() < dt * 14: main.fx.puff(P, Vector3(0, 1.6, 0), Fx.FOAM, .3, .6, 0, 2.0, 0)   # hisses before it blows
	# The colony is already up there, sunning itself
	if -main.cam_pos.z > Course.ROCK - 10:
		for i in 46:
			var a := i * 2.4; var x := cos(a) * (6.0 + i * .75); var z := -(Course.FINISH + 7.0 + absf(sin(a)) * i * .55); var P := Vector3(x, main.course.height(x, z) + .03, z)
			main.iguanas.put(Transform3D(main.along(a * 1.7, main.course.normal(x, z), main.LEN * (1.0 + fmod(i * .37, .9))), P), Color(25.0 + fmod(main.gt * 4.0 + i, 9.9), 0, 0, fmod(i * .381, .98)), P.distance_to(main.cam_pos) + 5.0)
