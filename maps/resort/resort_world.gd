class_name ResortWorld extends ArenaWorld
## A hotel's garden at lizard height.
const A := "res://maps/resort/art/"
var resort: ResortGround:
	get: return course as ResortGround
var home: MeshInstance3D
var food := []                      # one set of movers for each look a food can have
var cart := []
var cat: Node3D
var cat_play: AnimationPlayer
var cat_skel: Skeleton3D
var cat_head := -1
var staff: Array = []               # [node, player]
var stretch := 1.0                  # of the staff, to make their steps fit
var cat_feet := 0.0
var _low := 0.0
const FOODS := [["apple", "kiwi", "lime"], ["burger"], ["cake", "cake_2"]]
const WIDE := [.40, .80, 1.5]     # how wide each kind of food is

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 200.0, sky_e = 1.7, sand = Color(.50, .45, .38), sun = Color(1.0, .95, .86), sun_e = 1.75, amb = Color(.70, .78, .88), amb_e = 1.0, fog = Color(.74, .82, .88), fog_d = .0022, tone = 1.0}
	last_look = {sun = Color(1.0, .52, .24), sun_e = 1.25, amb = Color(.62, .50, .58), amb_e = .82, fog = Color(.86, .56, .38), fog_d = .0045, sky_e = 1.0}
func floors() -> Array: return [[A + "tiles", .10, Color(1.25, 1.18, 1.06), true], [E + "sand", .31, Color(1.75, 1.62, 1.42), false], [A + "grass", .22, Color(.95, 1.25, .62), false], [A + "deck", .10, Color(1.05, 1.02, .78), true]]
func kinds(x: float, p: float) -> int: return resort.kind(x, p)
func dust(P: Vector3) -> Color: return [Color(.55, .52, .47), Fx.SAND, Color(.22, .27, .12), Color(.40, .33, .26)][resort.kind(P.x, -P.z)]
func underfoot(P: Vector3) -> String: return "sand" if resort.kind(P.x, -P.z) in [1, 2] else "rock"
func beds(at: Vector3) -> Dictionary: return {surf = .05 + .10 * smoothstep(10.0, 50.0, at.z), wind = .12, gulls = .12, scurry = .12}

func _ground(m: ShaderMaterial) -> void:
	super(m); var P := ResortGround.POOL; m.set_shader_parameter("water", ResortGround.WATER); m.set_shader_parameter("pool", Vector4(P.x, -P.w, P.z, -P.y)); m.set_shader_parameter("rag", .22)

func dress() -> void:
	var c := resort; _rocks(false)
	put(A + "lounger.glb", c.loungers.map(func(l): return [l[0], l[1] + PI, Vector3(4.4, 0, 12.2)]), {tint = Vector4(.93, .94, .95, 1), rough = .45})
	put(A + "parasol.glb", c.parasols.map(func(a): return [a, a.x, Vector3(17.0, 14.0, 17.0)]), {}, 0.0, {0: {stripe = Vector3(.80, .10, .08)}})
	for k in 2: put(A + "planter_%d.glb" % (k + 1), c.planters.filter(func(a): return a[2] == k).map(func(a): return [a[0], a[1], Vector3(7.2, 2.9, 3.0)]))
	put(A + "chair.glb", c.chairs.map(func(a): return [a[0], a[1], Vector3(4.1, 0, 4.0)]), {tint = Vector4(.95, .95, .95, 1)})
	put(A + "pot_1.glb", c.pots.map(func(a): return [a, a.x, Vector3(0, 9.5, 0)]), {sway = .4})
	put(A + "pot_2.glb", c.planters.map(func(a): return [a[0] + Vector3(0, 1.5, 0), a[1], Vector3(5.2, 3.4, 2.2)]), {sway = .3})
	put(A + "sprinkler.glb", c.sprinklers.map(func(a): return [a, 0.0, Vector3(1.6, 0, 0)]))
	_buffet(); _pool(); _edge(); _burrows()
	for k in FOODS.size(): food.append(FOODS[k].map(func(n): return movers(A + n + ".glb", 24)))
	cart = movers(A + "cart.glb", 1); home = beam(Color(1.0, .78, .38), 1.3, 46.0)

## Tables under white cloths, and more to eat on top than anyone can carry.
func _buffet() -> void:
	var c := resort; var L := [[], [], [], [], []]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := 5.8; var hz := 3.5; var n := 120; var edge := []
	for i in n + 1:                         # round the edge of the top, then down in folds
		var u := i / float(n) * 4.0; var s := int(u) % 4; var f := u - int(u); var a: Vector2 = [Vector2(lerpf(-hx, hx, f), -hz), Vector2(hx, lerpf(-hz, hz, f)), Vector2(lerpf(hx, -hx, f), hz), Vector2(-hx, lerpf(hz, -hz, f))][s]
		var o: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][s]; var w := .16 + .13 * sin(i * 1.9) + .07 * sin(i * .7); edge.append([a, o, w, 2.0 + .22 * sin(i * .52) - 1.1 * pow(absf(f - .5) * 2.0, 10.0) * -1.0])
	for i in n:
		for k in 5:
			var q := func(j: int, r: int) -> Vector3: var e: Array = edge[j]; var y := r / 5.0; var p: Vector2 = e[0] + e[1] * (.04 + e[2] * smoothstep(0.0, 1.0, y) * 1.4); return Vector3(p.x, 5.12 - e[3] * y, p.y)
			for v in [q.call(i, k), q.call(i, k + 1), q.call(i + 1, k), q.call(i + 1, k), q.call(i, k + 1), q.call(i + 1, k + 1)]: st.set_uv(Vector2.ZERO); st.set_smooth_group(0); st.add_vertex(v)
	for v in [Vector3(-hx, 5.12, -hz), Vector3(hx, 5.12, -hz), Vector3(-hx, 5.12, hz), Vector3(-hx, 5.12, hz), Vector3(hx, 5.12, -hz), Vector3(hx, 5.12, hz)]: st.set_uv(Vector2.ZERO); st.set_smooth_group(1); st.add_vertex(v)
	st.index(); st.generate_normals(); var cloth := st.commit(); var X: Array[Transform3D] = []; var legs: Array[Transform3D] = []; var R := RandomNumberGenerator.new(); R.seed = 3
	for t in c.tables:
		X.append(Transform3D(Basis.IDENTITY, t))
		for a in [Vector3(-4.6, 0, -2.5), Vector3(4.6, 0, -2.5), Vector3(-4.6, 0, 2.5), Vector3(4.6, 0, 2.5)]: legs.append(Transform3D(Basis.IDENTITY, t + a + Vector3(0, 2.5, 0)))
		for i in 11: L[R.randi() % 5].append([t + Vector3(lerpf(-5.0, 5.0, i / 10.0), 5.12, R.randf_range(-2.4, 2.4)), R.randf() * TAU, Vector3(R.randf_range(1.2, 1.9), 0, 0)])
	_scatter(cloth, prop_mat(null, {tint = Vector4(.93, .92, .90, 1), rough = .9}), X)
	var leg := BoxMesh.new(); leg.size = Vector3(.68, 5.0, .68); _scatter(_plain(leg), prop_mat(null, {tint = Vector4(.30, .20, .13, 1), rough = .6}), legs)
	for i in 5: put(A + ["cake", "cake_2", "burger", "apple", "kiwi"][i] + ".glb", L[i])
	put(A + "plate.glb", c.plates.filter(func(a): return a[1] == 2).map(func(a): return [a[0] + Vector3(0, -.02, 0), 0.0, Vector3(2.5, 0, 0)]))

static func _plain(m: Mesh) -> Mesh: var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0)); return a

func _pool() -> void:
	var P := ResortGround.POOL; var q := PlaneMesh.new(); q.size = Vector2(P.z - P.x, P.w - P.y); q.subdivide_width = 1; var o := MeshInstance3D.new(); o.mesh = q; o.position = Vector3((P.x + P.z) * .5, ResortGround.WATER, -(P.y + P.w) * .5); var m := ShaderMaterial.new(); m.shader = load("res://shaders/pool.gdshader"); m.set_shader_parameter("wn_tex", load(E + "water_n.jpg")); shaded(m); o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)

## What you can see stops you: a white wall all round, palms behind it, and the hotel.
func _edge() -> void:
	var w := BoxMesh.new(); w.size = Vector3(130, 7, 1.6); var cap := BoxMesh.new(); cap.size = Vector3(130.6, .5, 2.2)
	for i in 4:
		var B := Basis(Vector3.UP, i * PI / 2); solid(w, Transform3D(B, B * Vector3(0, 2.6, -64.3)), {tint = Vector4(.88, .85, .79, 1), rough = .95}); solid(cap, Transform3D(B, B * Vector3(0, 6.2, -64.3)), {tint = Vector4(.72, .42, .30, 1)})
	var palm := _palm(); var X: Array[Transform3D] = []; var R := RandomNumberGenerator.new(); R.seed = 9
	for i in 34:
		var a := i * TAU / 34 + R.randf() * .1; var d := Vector2(cos(a), sin(a)); d *= (69.0 + R.randf() * 9.0) / maxf(absf(d.x), absf(d.y)); X.append(Transform3D(Basis(Vector3.UP, R.randf() * TAU).scaled(Vector3.ONE * R.randf_range(.85, 1.3)), Vector3(d.x, 0, d.y)))
	_scatter(palm[0], prop_mat(null, {tint = Vector4(.42, .35, .28, 1), sway = .15}), X); _scatter(palm[1], prop_mat(null, {tint = Vector4(.20, .36, .10, 1), sway = .15, rough = .55, cut = .01}), X)
	var sh := Shader.new(); sh.code = """shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
varying vec3 q; varying vec3 n;
void vertex(){ q=VERTEX; n=NORMAL; }
void fragment(){ vec2 u=vec2(abs(n.x)>.5?q.z:q.x,q.y)*.16; vec2 f=fract(u)-.5; vec3 a=vec3(.90,.86,.78);
float win=step(abs(f.x),.30)*step(abs(f.y),.30)*step(abs(n.y),.5); float rail=step(abs(f.y+.36),.05)*step(abs(n.y),.5); float h=fract(sin(dot(floor(u),vec2(12.9,78.2)))*43758.5);
a=mix(a,mix(vec3(.16,.24,.30),vec3(.85,.80,.70),step(.72,h)),win); a=mix(a,vec3(.60,.58,.55),rail); ALBEDO=to_light(a); ROUGHNESS=mix(.9,.15,win); }"""
	var hm := ShaderMaterial.new(); hm.shader = sh
	for b in [[Vector3(0, 0, -118), Vector3(120, 74, 26)], [Vector3(-82, 0, -104), Vector3(34, 100, 34)], [Vector3(84, 0, -108), Vector3(30, 88, 30)], [Vector3(-120, 0, -20), Vector3(24, 52, 90)]]: var x := BoxMesh.new(); x.size = b[1]; var o := MeshInstance3D.new(); o.mesh = x; o.position = b[0] + Vector3(0, b[1].y * .5 - 2, 0); o.material_override = hm; add_child(o)

## Trunk and crown of one palm.
static func _palm() -> Array:
	var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES); var c := func(y: float) -> Vector3: return Vector3(sin(y * .9) * 2.4, y * 22.0, 0)
	for i in 14: for k in 9:
		var pt := func(a: int, b: int) -> Vector3: var y := a / 14.0; var r := lerpf(.95, .5, y) + .10 * float(a % 2); return c.call(y) + Vector3(cos(b * TAU / 9), 0, sin(b * TAU / 9)) * r
		for v in [pt.call(i, k), pt.call(i + 1, k), pt.call(i, k + 1), pt.call(i, k + 1), pt.call(i + 1, k), pt.call(i + 1, k + 1)]: t.set_uv(Vector2.ZERO); t.add_vertex(v)
	t.index(); t.generate_normals(); var l := SurfaceTool.new(); l.begin(Mesh.PRIMITIVE_TRIANGLES); var top: Vector3 = c.call(1.0)
	for f in 17:
		var a := f * 2.4; var out := Vector3(cos(a), 0, sin(a)); var lift := .9 - .085 * f; var side := Vector3(-out.z, 0, out.x)
		var rib := func(u: float) -> Vector3: return top + out * u * 9.5 + Vector3(0, u * lift * 7.0 - u * u * 8.5, 0)
		for s in 15:
			var u := (s + 1) / 16.0; var p: Vector3 = rib.call(u); var q: Vector3 = rib.call(u + .035); var len_ := 3.3 * sin(PI * pow(u, .7)) + .3
			for d in [-1.0, 1.0]: var e: Vector3 = p + side * d * len_ + out * len_ * .55 - Vector3(0, len_ * .42, 0); for v in [p, q, e]: l.set_uv(Vector2.ZERO); l.set_normal((Vector3.UP + side * d * .4).normalized()); l.add_vertex(v)
	l.index(); return [t.commit(), l.commit()]

func _burrows() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)       # a ring of thrown-up sand
	var pt := func(a: int, k: int) -> Vector3: var an := a * TAU / 28; var r: float = [.55, .72, .98, 1.35, 1.9][k] * (1.0 + .07 * sin(a * 2.3)); return Vector3(cos(an) * r, [-.10, .20, .30, .15, -.12][k] * (1.0 + .3 * sin(a * 1.7 + k)), sin(an) * r)
	for a in 28: for k in 4:
		for v in [[a, k], [a + 1, k], [a, k + 1], [a, k + 1], [a + 1, k], [a + 1, k + 1]]: var q: Vector3 = pt.call(v[0] % 28, v[1]); st.set_uv(Vector2(q.x, q.z) * .4); st.add_vertex(q)
	st.index(); st.generate_normals(); var X: Array[Transform3D] = []; var H: Array[Transform3D] = []
	for b in resort.burrows: X.append(Transform3D(Basis(Vector3.UP, b.x), b)); H.append(Transform3D(Basis.IDENTITY, b + Vector3(0, .04, 0)))
	_scatter(st.commit(), prop_mat(null, {base_tex = load(E + "sand.jpg"), tint = Vector4(1.7, 1.55, 1.35, 1), rough = 1.0}), X)
	var d := CylinderMesh.new(); d.top_radius = .56; d.bottom_radius = .56; d.height = .02; d.radial_segments = 20; d.rings = 0; _scatter(_plain(d), prop_mat(null, {tint = Vector4(.035, .025, .02, 1), rough = 1.0}), H)

# --- What moves -----------------------------------------------------------------------
func props(m: Node3D) -> void:
	super(m); cat = load(A + "cat.glb").instantiate(); add_child(cat); cat_play = cat.find_children("*", "AnimationPlayer", true, false)[0]; cat_skel = cat.find_children("*", "Skeleton3D", true, false)[0]; cat_head = cat_skel.find_bone("Head_22"); cat.scale = Vector3.ONE * 1.15
	for q in cat.find_children("*", "MeshInstance3D", true, false): if q.skin == null: q.hide()
	for q in cat.find_children("*", "MeshInstance3D", true, false): for i in q.mesh.get_surface_count(): var cm: BaseMaterial3D = q.mesh.surface_get_material(i); if cm.resource_name == "SomaliTexture": var c2: BaseMaterial3D = cm.duplicate(); c2.albedo_color = Color(.62, .66, .70); c2.roughness = .9; q.set_surface_override_material(i, c2)
	for n in cat_play.get_animation_list(): cat_play.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	# Its own feet on the ground, and a tail it could carry
	var tail := cat_skel.find_bone("TailBase_11")
	for n in cat_play.get_animation_list():
		var a := cat_play.get_animation(n)
		for t in range(a.get_track_count() - 1, -1, -1): if a.track_get_type(t) == Animation.TYPE_SCALE_3D and String(a.track_get_path(t)).ends_with("TailBase_11"): a.remove_track(t)
	cat_skel.set_bone_pose_scale(tail, Vector3.ONE * .62); cat_play.play("WalkClean"); cat_play.seek(.1, true); var y := 9.0
	for b in ["Paw.L_32", "Foot.L_33", "Foot.R_34", "Paw.R_35", "Heel.L_2", "Heel.R_5"]: y = minf(y, (cat_skel.global_transform * cat_skel.get_bone_global_pose(cat_skel.find_bone(b))).origin.y / 1.15)
	cat_feet = y - .10
	for i in Tune.RESORT_GUESTS: _hire(i)

## One of the staff: the model has two people in it, so one of them stays in.
func _hire(i: int) -> void:
	var n: Node3D = load(A + "staff.glb").instantiate(); var hold := Node3D.new(); hold.add_child(n); add_child(hold); var sk := n.find_children("*", "Skeleton3D", true, false); var one: Skeleton3D = sk[i % 2]
	for q in n.find_children("*", "MeshInstance3D", true, false): if q.skin == null or not one.is_ancestor_of(q): q.hide()
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]; var nm := ap.get_animation_list()[0]; ap.get_animation(nm).loop_mode = Animation.LOOP_LINEAR; ap.play(nm); ap.pause()
	var hip := -1; var foot := [-1, -1]
	for b in one.get_bone_count():
		var s := one.get_bone_name(b)
		if s.contains("Hips"): hip = b
		elif s.contains("LeftFoot"): foot[0] = b
		elif s.contains("RightFoot"): foot[1] = b
	var place := func(b: int) -> Vector3: return n.transform.affine_inverse() * (hold.global_transform.affine_inverse() * one.global_transform * one.get_bone_global_pose(b)).origin
	var ln := ap.get_animation(nm).length; var best := -9.0; var when := 0.0; var gap := 0.0; var mid := Vector3.ZERO; var lat := 0.0
	for k in 32:
		ap.seek(ln * k / 32.0, true); var a: Vector3 = place.call(foot[0]); var b: Vector3 = place.call(foot[1]); mid += place.call(hip) / 32.0
		if a.z - b.z > best: best = a.z - b.z; when = k / 32.0; gap = best; lat = a.x - b.x
	n.position = -Vector3(mid.x, 0, mid.z); staff.append({node = hold, play = ap, name = nm, len = ln, when = when, size = Tune.RESORT_STEP_LENGTH / gap, skel = one, foot = foot, lat = lat})

func mouth(q: MatchSim.Pred, al: float) -> Vector3:
	if q.kind != MatchSim.K.CAT or cat_skel == null: return q.pos
	return cat_skel.global_transform * cat_skel.get_bone_global_pose(cat_head).origin + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * .80 - Vector3(0, .18, 0)

func draw(sim: MatchSim, al: float, dt: float, mk: int) -> int:
	mk = super(sim, al, dt, mk); var s := sim as ResortSim; var c := resort
	# Food: where it lies, or in somebody's mouth
	var L := FOODS.map(func(k): return k.map(func(_n): return []))
	for f in s.foods:
		if not f.out: continue
		var k: int = f.id % FOODS[f.kind].size(); var bb: AABB = parts(A + FOODS[f.kind][k] + ".glb")[1]; var w: float = WIDE[f.kind]
		if f.by >= 0:
			var r := s.runners[f.by]
			if r.st == MatchSim.S.NEST or r.st == MatchSim.S.DEAD: continue
			var P := r.prev.lerp(r.pos, al); var yaw := lerp_angle(r.pyaw, r.yaw, al); var fw := Vector3(-sin(yaw), 0, -cos(yaw)); var bob: float = sin(main.stride[r.id] * TAU * 2.0) * .03
			L[f.kind][k].append(stand(bb, P + (fw * .80 + Vector3(0, .02, 0) if f.kind == 0 else fw * .05 + Vector3(0, .30, 0)) + Vector3(0, bob, 0), yaw, Vector3(w, 0, 0)))
		else: L[f.kind][k].append(stand(bb, f.prev.lerp(f.pos, al) + Vector3(0, .03 + (.1 if f.kind == 2 and f.plate >= 0 else 0.0), 0), f.id * 1.7, Vector3(w, 0, 0)))
	for i in L.size(): for k in L[i].size(): show_at(food[i][k], L[i][k])
	var me: MatchSim.Runner = main.me
	shine(home, s.home(me) if me else Vector3.ZERO, (.95 if s.carrying(me) else .30) if me and me.st in [MatchSim.S.RUN, MatchSim.S.SWIM] else 0.0)
	# The cart
	var P := s.cart.prev.lerp(s.cart.pos, al); var yaw := lerp_angle(s.cart.pyaw, s.cart.yaw, al); show_at(cart, [stand(parts(A + "cart.glb")[1], P + Vector3(0, absf(sin(main.gt * 23.0)) * .03, 0), yaw + PI / 2, Vector3(5.3, 0, 3.5))])
	# Staff, placed so that the foot in the air comes down where the match says it will
	for i in s.guests.size():
		var g := s.guests[i]; var t := clampf((g.t - MatchSim.DT * (1.0 - al)) / Tune.RESORT_STEP_SECONDS, 0, 1); var q: Dictionary = staff[i]; var L0 := Tune.RESORT_STEP_LENGTH
		var a := ResortSim._along(g.way, g.at - L0 * (1.5 - t)); q.node.transform = Transform3D(Basis(Vector3.UP, a.z + PI).scaled(Vector3.ONE * q.size), Vector3(a.x, course.height(a.x, -a.y), -a.y))
		q.play.seek(fposmod(q.when + (.0 if g.foot == (0 if q.lat > 0 else 1) else .5) - .5 * (1.0 - t), 1.0) * q.len, true)
		if mk < 60: var u := smoothstep(.15, 1.0, t); marks_at(mk, g.to, g.tyaw, lerpf(3.6, 1.9, u), .25 + .75 * u); mk += 1
	for e in s.preds:
		if e.kind != MatchSim.K.CAT: continue
		var v := Vector2(e.vel.x, e.vel.z).length(); var Q := e.prev.lerp(e.pos, al); _low = lerpf(_low, 1.0 if e.st in [2, 4] else .35 if e.st == 3 else 0.0, 1.0 - exp(-dt * 9.0))
		var n := "WalkClean" if v > .4 else "SittingIdle" if e.st == 0 else "Idle"
		if cat_play.current_animation != n: cat_play.play(n, .25)
		cat_play.speed_scale = clampf(v / 2.6, .6, 4.2) if v > .4 else 1.0; var up: Vector3 = course.normal(Q.x, Q.z); var y := lerp_angle(e.pyaw, e.yaw, al)
		cat.transform = Transform3D(main.along(y, (up - Vector3(sin(y), 0, cos(y)) * .10 * _low).normalized(), 1.0) * Basis.from_scale(Vector3(1.15, 1.15 * (1.0 - .24 * _low), 1.15 * (1.0 + .10 * _low))), Q); cat.transform = cat.transform.translated_local(Vector3(0, -cat_feet, 0))
		if v > 7.0 and randf() < dt * 20.0: main.fx.burst(Q, 2, 1.6, dust(Q))
	for i in c.sprinklers.size():
		if s.spraying(i) < 0 or c.sprinklers[i].distance_to(main.cam_pos) > 60.0: continue
		for h in 2:
			var a := s.jet(i) + h * PI; var d := Vector3(cos(a), 0, -sin(a))
			for z in 2: main.fx.puff(c.sprinklers[i] + Vector3(0, .8, 0) + d * .3, d * randf_range(10.5, 13.5) + Vector3(0, randf_range(3.2, 5.0), 0), Color(.80, .90, .95), randf_range(.14, .3), .95, 9.0, 2.4, 0)
	return mk

func marks_at(mk: int, at: Vector3, yaw: float, size: float, k: float) -> void:
	var B: Basis = main.along(yaw, course.normal(at.x, at.z), size); B.x *= .62; main.marks.set_instance_transform(mk, Transform3D(B, at + Vector3(0, .20, 0))); main.marks.set_instance_color(mk, Color(0, 0, 0, k * 1.3))

func blobs(al: float) -> Array:
	var o := []; var s := main.sim as ResortSim
	if s == null or cat == null: return o
	for e in s.preds: if e.kind == MatchSim.K.CAT: for k in 3: var P := e.prev.lerp(e.pos, al) - Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * (k * .9 - .6); o.append([P.distance_squared_to(main.cam_pos) - 20.0, Vector4(P.x, P.z, 0, -.85)])
	for k in 2: var P := s.cart.prev.lerp(s.cart.pos, al) - Vector3(-sin(s.cart.yaw), 0, -cos(s.cart.yaw)) * (k * 2.4 - 1.2); o.append([P.distance_squared_to(main.cam_pos) - 30.0, Vector4(P.x, P.z, 0, -2.0)])
	return o

func event(e: Dictionary, mine: bool, d: float) -> void:
	var p: Vector3 = e.pos
	match e.t:
		"stomp": main.snd.at("boom", p, 2.0 if d < 30 else -6.0, .62); main.fx.burst(p, 12, 3.4, dust(p)); main.shake = maxf(main.shake, clampf(1.0 - d / 22.0, 0, 1) * .9); if d < 14.0: main.thump(70)
		"looming": if mine: main.thump(90); main.snd.at("whoosh", main._to(p), 4, .5)
		"rattle": if mine: main.thump(60)
		"stare": if mine: main.snd.at("yowl", main._to(p), 4, .75); main.thump(120)
		"pounce": main.snd.at("yowl", p, 3)
		"soaked": main.snd.at("splash", p, 1 if mine else -8, 1.3); main.fx.splash(p, 12, 3.0); if mine: main.shake = .5; main.thump(90)
		"pickup": main.snd.at("snap", p, 0 if mine else -12, 1.5); if mine: main.thump(40); main._own("yes" if randf() < .5 else "smirk", 0.0, .5)
		"spill": main.snd.at("thud", p, 1 if mine else -10, 1.4)
		"bank":
			main.snd.at("prize", p, 4 if mine else -12, 1.0 + e.x * .05); main.fx.burst(p, 10 + e.x * 3, 2.8, Color(1.0, .78, .30))
			for i in 4: main.fx.glint(p + main.fx.rnd(.8), .7)
			if mine: main.thump(120)
