class_name ResortWorld extends ArenaWorld
## A hotel's garden at lizard height.
const A := "res://maps/resort/art/"
var resort: ResortGround:
	get: return course as ResortGround
var home: MeshInstance3D
var slices := []                    # look: the six wedges of that cake
var food := []                      # one set of movers for each look a food can have
var cart := []
var cat: Node3D
var cat_play: AnimationPlayer
var cat_skel: Skeleton3D
var cat_head := -1
var brooms := []
var tray: MeshInstance3D
var tiers: Array[MeshInstance3D] = []
var cheer := 0.0                     # seconds of clapping left
var staff: Array = []               # [node, player]
var stretch := 1.0                  # of the staff, to make their steps fit
var cat_feet := 0.0
var _low := 0.0
const FOODS := [["apple", "kiwi", "lime"], ["burger"], ["cake", "cake_2"], ["lobster"], ["cake", "cake_2"], ["cake"]]      # by kind; slices and whole cakes are cut from the same two
const HOARD := 45                 # of one look at once: only the stash you are in is drawn

func _init() -> void:
	look = {sky = A + "sky.hdr", sky_turn = 200.0, sky_e = 1.7, sand = Color(.50, .45, .38), sun = Color(1.0, .95, .86), sun_e = 1.75, amb = Color(.70, .78, .88), amb_e = 1.0, fog = Color(.74, .82, .88), fog_d = .0022, tone = 1.0}
	last_look = {sun = Color(1.0, .52, .24), sun_e = 1.25, amb = Color(.62, .50, .58), amb_e = .82, fog = Color(.86, .56, .38), fog_d = .0045, sky_e = 1.0}
func floors() -> Array: return [[A + "tiles", .10, Color(1.25, 1.18, 1.06), true], [E + "sand", .31, Color(1.75, 1.62, 1.42), false], [A + "grass", .22, Color(.95, 1.25, .62), false], [A + "deck", .10, Color(1.05, 1.02, .78), true]]
func kinds(x: float, p: float) -> int: return resort.kind(x, p)
func dust(P: Vector3) -> Color: return [Color(.55, .52, .47), Fx.SAND, Color(.22, .27, .12), Color(.40, .33, .26)][resort.kind(P.x, -P.z)]
func underfoot(P: Vector3) -> String: return "sand" if resort.kind(P.x, -P.z) in [1, 2] else "rock"
func mood() -> float: return [0.0, .22, .85][(main.sim as ResortSim).upset]
func beds(at: Vector3) -> Dictionary: return {crowd = [.10, .16, .05][(main.sim as ResortSim).upset], riot = [0.0, 0.0, .45][(main.sim as ResortSim).upset], surf = .05 + .10 * smoothstep(10.0, 50.0, at.z), wind = .12, gulls = .12, scurry = .12}

func _ground(m: ShaderMaterial) -> void:
	super(m); var P := ResortGround.POOL; m.set_shader_parameter("water", ResortGround.WATER); m.set_shader_parameter("pool", Vector4(P.x, -P.w, P.z, -P.y)); m.set_shader_parameter("rag", .22)
	var a: Array[Vector4] = []; for b in resort.dens: a.append(Vector4(b.mouth.x, b.mouth.z, b.dir.x, b.dir.z))
	m.set_shader_parameter("pits", a.size()); a.resize(8); m.set_shader_parameter("den_at", a); m.set_shader_parameter("pit_size", Vector2(Burrow.TRENCH, Burrow.HALF))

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
	for k in FOODS.size(): food.append([] if k in [2, 4, 5] else FOODS[k].map(func(n): return movers(A + n + ".glb", HOARD)))
	for n in FOODS[4]: slices.append(_cut(A + n + ".glb"))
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
	put(A + "plate.glb", c.plates.filter(func(a): return a[1] == 4).map(func(a): return [a[0] + Vector3(0, -.02, 0), 0.0, Vector3(2.5, 0, 0)]))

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

func ground_shaders() -> Array: return ["res://maps/resort/shaders/resort_terrain.gdshader", "res://maps/resort/shaders/resort_patch.gdshader"]
var holes: Array[ShaderMaterial] = []
func _burrows() -> void:
	var sh := load("res://maps/resort/shaders/burrow.gdshader"); var lip := prop_mat(null, {base_tex = load(E + "sand.jpg"), tint = Vector4(1.75, 1.62, 1.42, 1), rough = 1.0})
	for b in resort.dens:
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("sand", load(E + "sand.jpg")); m.set_shader_parameter("sand_n", load(E + "sand_n.jpg")); holes.append(m)
		var o := MeshInstance3D.new(); o.mesh = BurrowView.inside(b); o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
		o = MeshInstance3D.new(); o.mesh = BurrowView.lip(b); o.material_override = lip; add_child(o)

## How far down a burrow the camera is, and which one.
var inside := -1
var den_k := 0.0
func update(cam: Camera3D, t: float, dt: float) -> void:
	super(cam, t, dt); var c := cam.global_position; inside = resort.cave_at(c); var deep := 0.0
	if inside >= 0: deep = smoothstep(-.2, 3.2, resort.dens[inside].local(c).x)
	den_k = lerpf(den_k, deep, 1.0 - exp(-dt * 7.0)); var day: float = clampf(look.sun_e / 1.75, .45, 1.0)
	for i in holes.size(): holes[i].set_shader_parameter("day", day); holes[i].set_shader_parameter("mine", 1.0 if i == inside else 0.0)
	if den_k > .005:
		sun.light_energy *= lerpf(1.0, .10, den_k); sun.light_color = sun.light_color.lerp(Color(1.0, .74, .48), den_k); env.ambient_light_energy *= lerpf(1.0, .55, den_k); env.ambient_light_color = env.ambient_light_color.lerp(Color(1.0, .74, .50), den_k); env.fog_density *= 1.0 - den_k
func muffled() -> float: return den_k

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
	for i in Tune.RESORT_GUESTS + mini(Tune.RESORT_LOUNGERS, resort.seats.size()): _hire(i)
	brooms = movers(A + "broom.glb", Tune.RESORT_GUESTS); var w := CylinderMesh.new(); w.top_radius = 3.5; w.bottom_radius = 3.5; w.height = .22; w.radial_segments = 48
	tray = solid(w, Transform3D.IDENTITY, {tint = Vector4(.86, .86, .88, 1), rough = .25, metal = .8}); tray.hide()
	for t in 3: var c := CylinderMesh.new(); c.top_radius = [2.95, 2.0, 1.18][t]; c.bottom_radius = c.top_radius * 1.02; c.height = .56; c.radial_segments = 40; tiers.append(solid(c, Transform3D.IDENTITY, {tint = Vector4(.95, .88, .80, 1), rough = .7})); tiers[t].hide()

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
	var L := FOODS.map(func(k): return k.map(func(_n): return [])); var W := slices.map(func(k): return k.map(func(_n): return []))
	for f in s.foods:
		if not f.out: continue
		var k: int = f.look % FOODS[f.kind].size(); var bb: AABB = parts(A + FOODS[f.kind][k] + ".glb")[1]; var w: float = Tune.RESORT_FOOD_SIZE[f.kind]
		if f.kind >= 3:
			var P := f.prev.lerp(f.pos, al); var yaw := lerp_angle(f.pyaw, f.yaw, al)
			if f.kind == 3:
				if f.den < 0 or f.den == inside: L[3][0].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (w / 35.85)), P + Vector3(0, .02 + .05 * f.hold.size(), 0)) * Transform3D(Basis.IDENTITY, -bb.get_center() * Vector3(1, 0, 1)))
			else: _cake(W[k], f, P, yaw, bb)
			continue
		if f.den >= 0 and f.den != inside or f.kind != 2 and L[f.kind][k].size() >= HOARD: continue
		if f.kind == 2:
			var P := f.prev.lerp(f.pos, al); var yaw := f.yaw; var u := clampf((s.time - f.set_t) / .35, 0, 1); if u < 1.0: P = f.from.lerp(f.pos, u) + Vector3(0, sin(u * PI) * .35, 0)
			if f.by >= 0: var r := s.runners[f.by]; yaw = lerp_angle(r.pyaw, r.yaw, al) - PI / 2; P = r.prev.lerp(r.pos, al) + Vector3(-sin(yaw + PI / 2), 0, -cos(yaw + PI / 2)) * .62 + Vector3(0, .22 + sin(main.stride[r.id] * TAU * 2.0) * .03, 0)
			_wedge(W[k], f.id % 6, P, yaw, 1.45 / bb.size.x); continue
		if f.by >= 0:
			var r := s.runners[f.by]
			if r.st == MatchSim.S.NEST or r.st == MatchSim.S.DEAD: continue
			var P := r.prev.lerp(r.pos, al); var yaw := lerp_angle(r.pyaw, r.yaw, al); var fw := Vector3(-sin(yaw), 0, -cos(yaw)); var bob: float = sin(main.stride[r.id] * TAU * 2.0) * .03
			L[f.kind][k].append(stand(bb, P + (fw * .80 + Vector3(0, .02, 0) if f.kind == 0 else fw * .05 + Vector3(0, .30, 0)) + Vector3(0, bob, 0), yaw, Vector3(w, 0, 0)))
		else:
			var P := f.prev.lerp(f.pos, al); var u := clampf((s.time - f.set_t) / .35, 0, 1); if u < 1.0: P = f.from.lerp(f.pos, u) + Vector3(0, sin(u * PI) * .35, 0)      # set down on the heap
			L[f.kind][k].append(stand(bb, P + Vector3(0, .03 + (.1 if f.kind == 2 and f.plate >= 0 else 0.0) if f.den < 0 else 0.0, 0), f.yaw, Vector3(w, 0, 0)))
	# Nearly full: it shows at the mouth
	for i in s.full.size():
		var n := int(clampf((s.full[i] - Tune.STASH_SHOWS_AT) / (1.0 - Tune.STASH_SHOWS_AT), 0, 1) * 9.0) + (2 if s.full[i] >= Tune.STASH_SHOWS_AT else 0); var b := c.dens[i]; if b.mouth.distance_to(main.cam_pos) > 60.0: continue
		for q in n: var z := q % 2 * 2 - 1; var k := (q * 7 + i) % 3; var P := b.mouth + b.dir * (.35 + .27 * (q / 2)) + b.right * z * (.86 + .13 * (q % 3)); P.y = course.height(P.x, P.z) + .06; if L[0][k].size() < HOARD: L[0][k].append(stand(parts(A + FOODS[0][k] + ".glb")[1], P, q * 2.1, Vector3(.42, 0, 0)))
	for i in L.size(): if food[i]: for k in L[i].size(): show_at(food[i][k], L[i][k])
	for i in W.size(): for k in 6: show_at(slices[i][k], W[i][k])
	var me: MatchSim.Runner = main.me
	shine(home, s.home(me) if me else Vector3.ZERO, (.95 if s.carrying(me) else .30) if me and me.st in [MatchSim.S.RUN, MatchSim.S.SWIM] else 0.0)
	# The cart
	var P := s.cart.prev.lerp(s.cart.pos, al); var yaw := lerp_angle(s.cart.pyaw, s.cart.yaw, al); show_at(cart, [stand(parts(A + "cart.glb")[1], P + Vector3(0, absf(sin(main.gt * 23.0)) * .03, 0), yaw + PI / 2, Vector3(5.3, 0, 3.5))])
	# Staff, placed so that the foot in the air comes down where the match says it will
	cheer = maxf(0.0, cheer - dt); var B := []
	for i in mini(s.guests.size(), staff.size()):
		var g := s.guests[i]; var ln := g.pace(); var t := clampf((g.t - MatchSim.DT * (1.0 - al)) / ln, 0, 1); var q: Dictionary = staff[i]; var L0 := Tune.RESORT_STEP_LENGTH
		var a := ResortSim._along(g.way, g.at - L0 * (1.5 - t)); var P1 := Vector3(a.x, course.height(a.x, -a.y), -a.y); var walk := Transform3D(Basis(Vector3.UP, a.z + PI).scaled(Vector3.ONE * q.size), P1)
		q.play.seek(fposmod(q.when + (.0 if g.foot == (0 if q.lat > 0 else 1) else .5) - .5 * (1.0 - t), 1.0) * q.len, true)
		if g.seat >= 0 and g.up < 1.0: _lounge(q, g, walk); continue
		q.node.transform = walk; q.node.scale.y *= 1.0
		if g.broom > 0.0:
			var to := g.hit - P1; q.node.transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)).scaled(Vector3.ONE * q.size), P1); B.append(_swing(q, g, P1))
			if mk < 60: main.marks.set_instance_transform(mk, Transform3D(main.along(0.0, course.normal(g.hit.x, g.hit.z), Tune.BROOM_REACH), g.hit + Vector3(0, .2, 0))); main.marks.set_instance_color(mk, Color(0, 0, 0, clampf(1.5 - g.broom, 0, 1) * 1.1)); mk += 1
		else:
			if s.upset > 0: _turns(q, a.z, P1)
			if mk < 60: var u := smoothstep(.15, 1.0, t); marks_at(mk, g.to, g.tyaw, lerpf(3.6, 1.9, u), .25 + .75 * u); mk += 1
	show_at(brooms, B)
	tray.visible = s.feast != null and s.feast.out
	for k in 3: tiers[k].visible = tray.visible and s.feast.left > k * 6
	if tray.visible:
		tray.position = s.feast.prev.lerp(s.feast.pos, al) + Vector3(0, .34, 0)
		for k in 3: tiers[k].position = tray.position + Vector3(0, .37 + k * .95, 0)
	for e in s.preds:
		if e.kind != MatchSim.K.CAT: continue
		var v := Vector2(e.vel.x, e.vel.z).length(); var Q := e.prev.lerp(e.pos, al); _low = lerpf(_low, 1.0 if e.st in [2, 4, 5] else 1.45 if e.st == 6 else .35 if e.st == 3 else 0.0, 1.0 - exp(-dt * 9.0))
		var n := "WalkClean" if v > .4 else "SittingIdle" if e.st in [0, 6] else "Idle"
		if cat_play.current_animation != n or not cat_play.is_playing(): cat_play.play(n, .25)
		cat_play.speed_scale = clampf(v / 2.6, .6, 4.2) if v > .4 else 1.0; var up: Vector3 = course.normal(Q.x, Q.z); var y := lerp_angle(e.pyaw, e.yaw, al)
		cat.transform = Transform3D(main.along(y, (up - Vector3(sin(y), 0, cos(y)) * .10 * _low).normalized(), 1.0) * Basis.from_scale(Vector3(1.15, 1.15 * (1.0 - .24 * _low), 1.15 * (1.0 + .10 * _low))), Q); cat.transform = cat.transform.translated_local(Vector3(0, -cat_feet, 0))
		if e.st == 5 and v < .4:
			# one arm down the hole, feeling about
			cat_play.pause(); cat_play.seek(fposmod(main.gt * .4, 2.0), true); var b: Burrow = c.dens[int(e.phase)]; var paw := cat_skel.find_bone("Paw.L_32"); var from := cat_skel.global_transform * cat_skel.get_bone_global_pose(paw).origin
			var to := b.at(lerpf(-.1, Tune.CAT_PAW_IN - .3, e.face), .22 * sin(main.gt * 7.0) * e.face) + Vector3(0, .20 + .22 * sin(e.face * PI), 0); to = from.lerp(to, smoothstep(0.0, .25, e.face + .12))
			for k in ["UpperArm.L_25", "Arm.L_24"]: aim(cat_skel, cat_skel.find_bone(k), from, to); from = to
			place(cat_skel, paw, to)
		if v > 7.0 and randf() < dt * 20.0: main.fx.burst(Q, 2, 1.6, dust(Q))
	for i in c.sprinklers.size():
		if s.spraying(i) < 0 or c.sprinklers[i].distance_to(main.cam_pos) > 60.0: continue
		for h in 2:
			var a := s.jet(i) + h * PI; var d := Vector3(cos(a), 0, -sin(a))
			for z in 2: main.fx.puff(c.sprinklers[i] + Vector3(0, .8, 0) + d * .3, d * randf_range(10.5, 13.5) + Vector3(0, randf_range(3.2, 5.0), 0), Color(.80, .90, .95), randf_range(.14, .3), .95, 9.0, 2.4, 0)
	return mk

# --- People -------------------------------------------------------------------------
static func bone(sk: Skeleton3D, s: String) -> int:
	for b in sk.get_bone_count(): if s in sk.get_bone_name(b).replace("mixamorig", ""): return b
	return -1
static func joint(sk: Skeleton3D, s: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(bone(sk, s)).origin
## Both bones of an arm or a leg: the middle joint toward one place, the end toward another.
static func bend(sk: Skeleton3D, limb: Array, mid: Vector3, end: Vector3) -> void:
	aim(sk, bone(sk, limb[0]), joint(sk, limb[1]), mid); aim(sk, bone(sk, limb[1]), joint(sk, limb[2]), end)
func _nose(P: Vector3) -> Vector3:            # what everybody is staring at
	var b := Vector3.INF; for r in main.sim.runners: if r.st == MatchSim.S.RUN and r.below < 0 and (b == Vector3.INF or r.pos.distance_to(P) < b.distance_to(P)): b = r.pos
	return b
func _turns(q: Dictionary, yaw: float, P: Vector3) -> void:
	var to := _nose(P); if to == Vector3.INF or to.distance_to(P) > 34.0: q.look = lerpf(q.get("look", 0.0), 0.0, .1)
	else: q.look = lerpf(q.get("look", 0.0), clampf(wrapf(MatchSim.dir_yaw(to.x - P.x, to.z - P.z) - yaw, -PI, PI), -1.25, 1.25), .1)
	var sk: Skeleton3D = q.skel; var h := bone(sk, "Head"); sk.set_bone_pose_rotation(h, sk.get_bone_pose_rotation(h) * Quaternion(Vector3.UP, q.look) * Quaternion(Vector3.RIGHT, .35 * absf(signf(q.look))))
## Flat out on a lounger, feet to the pool; on the way up or down it is somewhere in between.
func _lounge(q: Dictionary, g: ResortSim.Guest, walk: Transform3D) -> void:
	var l: Array = resort.loungers[resort.seats[g.seat]]; var B := Basis(Vector3.UP, l[1] + PI); var k := smoothstep(0.0, 1.0, g.up); var sk: Skeleton3D = q.skel; var s := main.sim as ResortSim
	var stand_ := Transform3D(B.scaled(Vector3.ONE * q.size), l[0]); q.node.transform = stand_; var hip: Vector3 = joint(sk, "Hips") - q.node.position; var at: Vector3 = l[0] + B * Vector3(0, 3.0, LIE.x)
	var lie := Basis(B.x, -LIE.y); var T := Transform3D(lie * stand_.basis, at - lie * hip); q.node.transform = T.interpolate_with(walk, k) if k > 0 else T
	if k > .5: return
	var up := Vector3.UP; var fw := B * Vector3(0, 0, 1); var side := B.x
	for z in [1.0, -1.0]:
		var n := "Left" if z > 0 else "Right"; var H := joint(sk, n + "UpLeg"); var len1 := H.distance_to(joint(sk, n + "Leg")); var len2 := joint(sk, n + "Leg").distance_to(joint(sk, n + "Foot"))
		bend(sk, [n + "UpLeg", n + "Leg", n + "Foot"], H + (fw + up * (.55 if z > 0 else .12)).normalized() * len1, H + (fw * (len1 * .87 + len2 * (.83 if z > 0 else 1.1)) - up * (.25 if z > 0 else .1)))
		var S := joint(sk, n + "Arm"); var out: Vector3 = side * (signf((S - H).dot(side)) if absf((S - H).dot(side)) > .1 else signf((S - at).dot(side))); var clap := cheer > 0.0
		if clap: bend(sk, [n + "Arm", n + "ForeArm", n + "Hand"], S + out * 1.5 + up * 1.5, S + out * (.3 + .9 * absf(sin(main.gt * 11.0 + g.seat))) + up * 4.0 + fw * 1.5)
		else: bend(sk, [n + "Arm", n + "ForeArm", n + "Hand"], S + out * 1.0 - up * 1.6 + fw * 1.4, S + out * .9 - up * 1.9 + fw * 4.0)
	if s.upset > 0: _turns(q, l[1], at)
const LIE := Vector2(.6, .95)          # where on it the hips go, and how far back they lean
## Broom up, then down on it.
func _swing(q: Dictionary, g: ResortSim.Guest, P: Vector3) -> Transform3D:
	var fw := (g.hit - P).normalized(); var u := clampf((Tune.BROOM_WARN + .45 - g.broom) / Tune.BROOM_WARN, 0, 1); var h := smoothstep(0.0, .5, u) * (1.0 - smoothstep(.86, 1.0, u)) * 12.0 if g.broom > .45 else .5 * smoothstep(.2, 0.0, g.broom)
	var hold := P + Vector3(0, 10.2 + h * .12, 0) + fw * 2.4; var end := g.hit + Vector3(0, .3 + h, 0); var ax := (hold - end).normalized(); var sk: Skeleton3D = q.skel
	for n in ["Right", "Left"]: var to := hold + ax * (1.0 if n == "Left" else -.8); bend(sk, [n + "Arm", n + "ForeArm", n + "Hand"], to, to)
	var bb: AABB = parts(A + "broom.glb")[1]; var side := ax.cross(Vector3.UP).normalized(); return Transform3D(Basis(ax, side.cross(ax).normalized(), side).scaled(Vector3.ONE * 14.0 / bb.size.x), end) * Transform3D(Basis.IDENTITY, -Vector3(bb.position.x, bb.get_center().y, bb.get_center().z))

# --- Cake ---------------------------------------------------------------------------
## A cake in six wedges, with sponge and cream where the knife went.
func _cut(path: String) -> Array:
	var P: Array = parts(path); var bb: AABB = P[1]; var c := bb.get_center(); var R := bb.size.x * .5; var O := []
	var top := PackedFloat32Array(); top.resize(54); top.fill(0.0)
	var S := []; for k in 6: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); S.append(st)
	var a: Array = P[0][0][0].surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for v in V: var q := v - c; var w := int(fposmod(atan2(q.z, q.x) + PI / 6, TAU) / (TAU / 6)) % 6; var b := w * 9 + mini(int(Vector2(q.x, q.z).length() / R * 9.0), 8); top[b] = maxf(top[b], v.y)
	for t in range(0, I.size(), 3):
		var m := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0 - c; var st: SurfaceTool = S[int(fposmod(atan2(m.z, m.x), TAU) / (TAU / 6)) % 6]
		for j in 3: st.set_normal(N[I[t + j]]); st.set_uv(U[I[t + j]]); st.add_vertex(V[I[t + j]])
	for k in 6:
		var out: ArrayMesh = S[k].commit(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in 2:
			var e := (k + side) % 6; var d := Vector3(cos(e * TAU / 6), 0, sin(e * TAU / 6)); var n := Vector3(sin(e * TAU / 6), 0, -cos(e * TAU / 6)) * (1.0 if side == 0 else -1.0)
			for i in 8:
				var r0 := i / 8.5 * R; var r1 := (i + 1) / 8.5 * R; var h0: float = top[e * 9 + i] * .90; var h1: float = top[e * 9 + mini(i + 1, 8)] * .90; var o := Vector3(c.x, bb.position.y, c.z)
				var q := [o + d * r0, o + d * r1, o + d * r1 + Vector3(0, h1, 0), o + d * r0 + Vector3(0, h0, 0)]; var uv := [Vector2(r0, 0), Vector2(r1, 0), Vector2(r1, h1), Vector2(r0, h0)]
				for j in ([0, 2, 1, 0, 3, 2] if side == 0 else [0, 1, 2, 0, 2, 3]): st.set_normal(n); st.set_uv(uv[j] / R); st.add_vertex(q[j])
		var M := []
		for z in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = out if z == 0 else st.commit(); mm.instance_count = HOARD; mm.visible_instance_count = 0
			var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = (P[0][0][1] if z == 0 else _sponge()); o.custom_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 60, 180)); add_child(o); M.append(o)
		O.append(M)
	return O
func _sponge() -> ShaderMaterial:
	var sh := Shader.new(); sh.code = """shader_type spatial; render_mode cull_disabled;
#include "res://shaders/gamma.gdshaderinc"
void fragment(){ float h=fract(sin(dot(floor(UV*70.0),vec2(12.9,78.2)))*43758.5); float g=fract(sin(dot(floor(UV*23.0),vec2(39.3,11.1)))*24634.6); vec3 a=mix(vec3(.80,.60,.33),vec3(.93,.76,.47),h*.5+g*.5);
float y=UV.y+sin(UV.x*17.0)*.006; float c=smoothstep(.03,.02,abs(y-.20))+smoothstep(.03,.02,abs(y-.40)); a=mix(a,vec3(.97,.94,.88),min(c,1.0)); a=mix(a,vec3(.72,.10,.12),smoothstep(.012,.006,abs(y-.235))*.9); ALBEDO=to_light(a); ROUGHNESS=.85; }"""
	var m := ShaderMaterial.new(); m.shader = sh; return m
func _wedge(W: Array, k: int, at: Vector3, yaw: float, z: float) -> void:      # lying by itself, its middle over `at`, its point along yaw
	var m := (k + .5) * TAU / 6; W[k].append(Transform3D(Basis(Vector3.UP, yaw + m).scaled(Vector3.ONE * z), at) * Transform3D(Basis.IDENTITY, -Vector3(cos(m), 0, sin(m)) * .075))
## A whole one, less what has been eaten. The big one has three tiers.
func _cake(W: Array, f: ResortSim.Food, P: Vector3, yaw: float, bb: AABB) -> void:
	var z: float = Tune.RESORT_FOOD_SIZE[f.kind] / bb.size.x
	if f.kind == 4:
		var y := .10 if f.plate >= 0 else .02
		for k in f.left: _slab(W, k, P + Vector3(0, y, 0), yaw, z, z * 1.15)
		return
	for k in f.left:
		var t: int = k / 6; var q: float = z * [1.0, .68, .40][t]; _slab(W, k % 6, P + Vector3(0, .98 + t * .95, 0), yaw + t * .5, q, .50 / bb.size.y)
func _slab(W: Array, k: int, P: Vector3, yaw: float, z: float, y: float) -> void: W[k].append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(z, y, z)), P))

## Turns a bone so that what was at `from` lies toward `to`. Both in the world.
static func aim(sk: Skeleton3D, b: int, from: Vector3, to: Vector3) -> void:
	var I := sk.global_transform.affine_inverse(); var G := sk.get_bone_global_pose(b); var u := (I * from - G.origin).normalized(); var v := (I * to - G.origin).normalized(); if u.length() < .5 or v.length() < .5: return
	var p := sk.get_bone_parent(b); var P := sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY; var N := Basis(Quaternion(u, v)) * G.basis; sk.set_bone_pose_rotation(b, (P.basis.orthonormalized().inverse() * N.orthonormalized()).get_rotation_quaternion())
static func place(sk: Skeleton3D, b: int, at: Vector3) -> void:
	var p := sk.get_bone_parent(b); var P := sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY; sk.set_bone_pose_position(b, P.affine_inverse() * (sk.global_transform.affine_inverse() * at))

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
		"paw": main.snd.at("scratch", main._to(p, 3.0) if mine else p, 5 if mine else -4, .7); main.fx.burst(p, 5, 1.5); if mine or den_k > .3 and d < 12.0: main.thump(110)
		"inside": main.snd.at("slide", p, -4 if mine else -14, 1.4)
		"outside": main.snd.at("claw_sand1", p, -4 if mine else -16, 1.2)
		"stomp" when den_k > .3:              # overhead: a thump through the sand, and some of it comes down
			if d < 45.0:
				main.snd.at("boom", main._to(p, 6.0), 3.0 - d * .28, .55); main.shake = maxf(main.shake, clampf(1.0 - d / 30.0, 0, 1) * .8); main.thump(40)
				for i in int(clampf(26.0 - d * .6, 2, 26)): var q: Vector3 = main.cam_pos + main.cam.global_basis.z * -randf_range(.6, 2.6) + main.fx.rnd(1.0); if resort.cave_at(q) >= 0: main.fx.puff(q + Vector3(0, .5, 0), Vector3(0, -.2, 0), Color(.36, .28, .19), randf_range(.02, .07), 1.0, 7.0, 1.2, 1)
		"stomp": main.snd.at("boom", p, 2.0 if d < 30 else -6.0, .62); main.fx.burst(p, 12, 3.4, dust(p)); main.shake = maxf(main.shake, clampf(1.0 - d / 22.0, 0, 1) * .9); if d < 14.0: main.thump(70)
		"looming": if mine: main.thump(90); main.snd.at("whoosh", main._to(p), 4, .5)
		"rattle": if mine: main.thump(60)
		"stare": if mine: main.snd.at("yowl", main._to(p), 4, .75); main.thump(120)
		"pounce": main.snd.at("yowl", p, 3)
		"soaked": main.snd.at("splash", p, 1 if mine else -8, 1.3); main.fx.splash(p, 12, 3.0); if mine: main.shake = .5; main.thump(90)
		"bite": main.snd.at("crunch", p, 2 if mine else -9, 1.35); main.fx.burst(p, 7, 1.6, Color(.86, .70, .45)); if mine: main.thump(60)
		"block": main.snd.at("thud", p, 6 if d < 14.0 else -4, .6); main.fx.burst(p, 10, 2.4, dust(p)); if d < 14.0: main.shake = .5; if den_k > .3 and resort.cave_at(main.me.pos) == e.x or main.sim._den(main.me).id == e.x: main.thump(180)
		"cleared": main.snd.at("slide", p, 2 if d < 14.0 else -8, 1.0); main.fx.burst(p, 8, 2.0, Color(.86, .70, .45))
		"collapse": main.snd.at("crunch", p, 3 if d < 14.0 else -8, .7); main.fx.burst(p, 26, 3.4, Color(.86, .70, .45))
		"theft":
			var at: Vector3 = resort.dens[e.x].mouth; var ours: bool = main.me != null and main.sim._den(main.me).id == e.x and not mine      # wherever you are, you hear them at it, and which way home is
			if mine: main.thump(30)
			if mine or den_k > .3 and d < 14.0:
				main.snd.at("scratch", p, 3, .9); for i in 5: main.fx.kick(p, main.fx.rnd(.7))
			elif ours: main.snd.at("scratch", main._to(at, 9.0), 6, .8); main.thump(160)
		"stolen": main.snd.at("snap", p, 0 if mine else -12, 1.2); if mine: main.thump(60); main._own("smirk", 0.0, .8)
		"mood":
			if e.x > int(e.who): main.snd.at("gasp_all", main._to(p, 12.0), 2 if e.x == 1 else 6); if e.x == 2: main.snd.at("panic_all", main._to(p, 16.0), 6); main.thump(200)
		"raise": if mine: main.snd.at("whoosh", main._to(p), 5, .7); main.thump(90)
		"broom": main.snd.at("thud", p, 6 if d < 20.0 else -4, .7); main.fx.burst(p, 16, 4.0, dust(p)); main.shake = maxf(main.shake, clampf(1.0 - d / 16.0, 0, 1) * .8)
		"flung": main.fx.burst(p, 9, 2.8, dust(p)); if mine: main.snd.at("thud", p, 3); main.shake = .7; main.thump(170); main._own("hurt", 0.0, 1.0)
		"wakes": main.snd.at("yowl", p, 0, 1.15)
		"feast": cheer = 7.0; main.snd.at("fanfare", main._to(p, 8.0), 5); main.snd.at("cheer_all", main._to(p, 14.0), 5); main.thump(260)
		"served" when p.y > -.5 and p.distance_to(Vector3(0, 0, -19.5)) < 1.0: cheer = 5.0; main.snd.at("cheer_all", main._to(p, 14.0), 3, 1.05); for i in 20: main.fx.glint(p + Vector3(0, 2.5, 0) + main.fx.rnd(3.0), .5)
		"clamp":
			var got: bool = main.me != null and e.x == main.me.id; main.snd.at("crunch", p, 4 if mine or got else -8, 1.15); main.fx.burst(p, 8, 2.0, dust(p))
			if mine or got: main.shake = maxf(main.shake, .4); main.thump(140)
			if got: main._own("caught", 0.0, 1.0)
			elif mine: main._own("effort", 0.0, .8)
		"unclamp": main.fx.burst(p, 6, 1.8, dust(p)); if mine or main.me and e.x == main.me.id: main.snd.at("thud", p, 1, 1.2); main.thump(70)
		"bitten": main.snd.at("snap", p, 2 if d < 14.0 else -10, .8); main.fx.blood(p) if main.fx.has_method("blood") else main.fx.burst(p, 6, 1.6)
		"grip": main.snd.at("claw_wet0", p, 2 if mine else -10, .8); if mine: main.thump(70)
		"ungrip": main.snd.at("thud", p, -3 if mine else -14, 1.1)
		"pickup": main.snd.at("snap", p, 0 if mine else -12, 1.5); if mine: main.thump(40); main._own("yes" if randf() < .5 else "smirk", 0.0, .5)
		"spill": main.snd.at("thud", p, 1 if mine else -10, 1.4)
		"bank":
			main.snd.at("prize", p, 4 if mine else -16, 1.0 + e.x * .05); main.snd.at("thud", p, -4 if mine else -20, 1.5)
			if p.distance_to(main.cam_pos) < 8.0: for i in 6: main.fx.kick(p, main.fx.rnd(.7))
			if mine: for i in 2: main.fx.glint(p + main.fx.rnd(.4), .35)
			if mine: main.thump(120)

const CAT_LONG := 2.2      # half the length of the cat, and how wide and tall it stands
const CAT_WIDE := 1.35
const CAT_TALL := 4.4       # its middle is half way up
func clear_of(p: Vector3) -> Vector3:
	var o := cat.position; if not cat.visible or absf(p.y - o.y) > CAT_TALL * .55: return p
	var f := cat.global_basis.z.normalized(); var k := clampf((p - o).dot(f), -CAT_LONG, CAT_LONG); var c := o + f * k; var d := Vector3(p.x - c.x, 0, p.z - c.z); var n := d.length()
	if n >= CAT_WIDE: return p
	d = d / n if n > .01 else Vector3(f.z, 0, -f.x)
	return Vector3(c.x, p.y, c.z) + d * CAT_WIDE
