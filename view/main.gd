extends Node3D
## Runs the match on this device, draws it, and feeds the player's input in.

const MAP_SEED := 11
const LEN := 1.8      # iguana length in world units
enum G { MENU, DIG, PLAY, DEAD, WON }

var course: Course
var sim: MatchSim
var world: World
var fx: Fx
var snd: Sound
var hud: Hud
var cam := Camera3D.new()
var iguanas: Crowd; var hawks: Crowd; var snakes: Crowd; var sharks: Crowd; var eels: Crowd; var seals: Crowd
var marks: MultiMesh
var fish: MultiMesh
var g: int = G.MENU
var acc := 0.0
var me: MatchSim.Runner
var watch: MatchSim.Runner
var cam_yaw := 0.0
var cam_pos := Vector3(0, 6, 8)
var shake := 0.0
var gt := 0.0                 # free-running clock for ambience
var stride := PackedFloat32Array()
var slither := PackedFloat32Array()
var since := 0.0              # seconds in the current state
var hit_stop := 0.0
var demo := {}                # test hooks: see _demo()

func _ready() -> void:
	get_window().size_changed.connect(_fit); _fit()
	_demo_args()
	hud = Hud.new(); hud.main = self; add_child(hud)
	await get_tree().process_frame
	course = Course.new(MAP_SEED)
	world = World.new(); add_child(world); world.build(course)
	fx = Fx.new(); add_child(fx)
	snd = Sound.new(); add_child(snd)
	cam.fov = 70; cam.near = .06; cam.far = 1500; add_child(cam); cam.make_current()
	iguanas = _crowd("lizard", 100, {rows = 2, wave_k = 7.5, desat = .55, contrast = .92, tint = Vector3(.40, .37, .34), tint_b = Vector3(.86, .72, .55), rough = .62, bump = .55, belly = .35})
	hawks = _crowd("hawk", 70, {rows = 2, tint = Vector3(.30, .20, .13), tint_b = Vector3(.50, .36, .24), contrast = 1.9, rough = .75, belly = .6})
	snakes = _crowd("snake", 70, {rows = 2, wave_k = 15.0, wave_head = .55, contrast = 1.1, tint = Vector3(1.15, 1.0, .82), tint_b = Vector3(1.35, 1.2, 1.0), rough = .38, bump = 0.0}, false)
	sharks = _crowd("shark", 24, {rows = 3, rough = .35, tint = Vector3(.72, .80, .86), tint_b = Vector3(.9, .95, 1.0), bump = 0.0}, false)
	eels = _crowd("eel", 30, {rows = 3, rough = .3, tint = Vector3(.75, .52, .12), tint_b = Vector3(1.0, .78, .25), contrast = 1.3})
	seals = _crowd("seal", 16, {rows = 1, wave_k = 5.0, wave_vertical = 1.0, wave_head = .25, rough = .3, tint = Vector3(.50, .38, .29), tint_b = Vector3(.75, .58, .45), contrast = 1.15})
	if world.gl: for x: Crowd in [iguanas, hawks, snakes, sharks, eels, seals]: x.mat.set_shader_parameter("glow", .05)
	_marks(); _fish()
	stride.resize(100); slither.resize(200)
	_quality(.85 if OS.has_feature("web") or OS.has_feature("mobile") else 1.0)
	_menu()
	if demo: _demo()

func _crowd(n: String, cap: int, p: Dictionary, nm := true) -> Crowd:
	var c := Crowd.new(); add_child(c); c.setup(n, cap, p, nm); return c

func _fit() -> void:
	var s := get_window().size
	get_window().content_scale_size = Vector2i(640, 1160) if s.y > s.x else Vector2i(1180, 560)

func _marks() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(2, 2)
	marks = MultiMesh.new(); marks.transform_format = MultiMesh.TRANSFORM_3D; marks.use_colors = true; marks.mesh = p; marks.instance_count = 24
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/mark.gdshader")
	var o := MultiMeshInstance3D.new(); o.multimesh = marks; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o)

func _fish() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [[-.5, .0], [-.32, .11], [-.05, .15], [.2, .09], [.36, .025], [.5, .13]]
	for i in 5:
		for s in [-1.0, 1.0]:
			var a: Array = prof[i]; var b: Array = prof[i + 1]; var wa: float = a[1] * .38 * s; var wb: float = b[1] * .38 * s if i < 4 else 0.0
			var v := [Vector3(0, a[1], a[0]), Vector3(0, b[1], b[0]), Vector3(wa, 0, a[0]), Vector3(wb, 0, b[0]), Vector3(0, -a[1], a[0]), Vector3(0, -b[1], b[0])]
			for q in [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5]:
				st.set_normal(Vector3(s, v[q].y * 5, 0).normalized()); st.set_uv(Vector2(0, v[q].y / .15)); st.add_vertex(v[q])
	var sh := Shader.new()
	sh.code = """shader_type spatial; render_mode cull_disabled; global uniform float sim_time; varying float y;
void vertex(){ y=UV.y; VERTEX.x+=sin(sim_time*14.+VERTEX.z*6.+float(INSTANCE_ID))*.07*(VERTEX.z+.5); }
void fragment(){ ALBEDO=mix(vec3(.75,.8,.78),vec3(.10,.17,.2),smoothstep(-.2,.6,y)); METALLIC=.4; ROUGHNESS=.28; EMISSION=vec3(.04,.09,.08); }"""
	var m := ShaderMaterial.new(); m.shader = sh
	fish = MultiMesh.new(); fish.transform_format = MultiMesh.TRANSFORM_3D; fish.mesh = st.commit(); fish.instance_count = 150
	var o := MultiMeshInstance3D.new(); o.multimesh = fish; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o)

# --- Flow ---------------------------------------------------------------
func _menu() -> void:
	g = G.MENU; since = 0; sim = MatchSim.new(randi() % 9999, 0, course)
	# Drop the title screen straight into a running stampede
	for i in 30 * 9: sim.step()
	sim.events.clear(); me = null; watch = null; cam_pos = Vector3(0, 5, -20)

func play() -> void:
	snd.start(); Input.vibrate_handheld(20)
	sim = MatchSim.new(randi(), 1, course); me = sim.runners[0]; watch = me
	stride.fill(0); g = G.DIG; since = 0; cam_yaw = 0; acc = 0; hud.reset()
	cam_pos = me.pos + Vector3(0, .7, 1.8)

func _process(dt: float) -> void:
	if sim == null: return
	dt = minf(dt, .1); since += dt; gt += dt; shake = maxf(0, shake - dt * 2.2)
	var k := .35 if hit_stop > 0 else 1.0; hit_stop = maxf(0, hit_stop - dt)
	if me and g != G.MENU: hud.feed(me.input, cam_yaw)
	acc += dt * k; var n := 0
	while acc >= MatchSim.DT and n < 4:
		sim.step(); acc -= MatchSim.DT; n += 1; _events()
	if n == 4: acc = 0
	if g == G.MENU and (sim.over or since > 48): _menu()
	if g == G.DIG and me.st != MatchSim.S.NEST: g = G.PLAY; since = 0
	fx.t = sim.time
	var al := clampf(acc / MatchSim.DT, 0, 1)
	_camera(al, dt); world.update(cam, sim.time, dt); _draw_all(al, dt); _beds(dt); _auto(dt)

## Trades render resolution for frame rate, so older phones stay smooth.
var _q := 1.0
var _slow := 0.0
func _quality(q: float) -> void:
	_q = clampf(q, .5, 1.0); get_viewport().scaling_3d_scale = _q
	if world: world.sun.directional_shadow_max_distance = 48.0 if _q > .7 else 28.0

func _auto(dt: float) -> void:
	_slow = lerpf(_slow, dt, .04)
	if since > 2 and fmod(since, 1.0) < dt:
		if _slow > 1.0 / 42.0 and _q > .5: _quality(_q - .1)
		elif _slow < 1.0 / 57.0 and _q < .85: _quality(_q + .05)

func _events() -> void:
	for e in sim.events:
		var p: Vector3 = e.pos; var mine: bool = me != null and e.who == me.id; var d := p.distance_to(cam_pos)
		if d > 75 and not mine and e.t != "death": continue
		match e.t:
			"dig":
				if mine: hud.kick(); snd.at("scratch", cam_pos, 2); Input.vibrate_handheld(12)
			"pop": fx.burst(p + Vector3(0, .3, 0), 16, 3.2); snd.at("pop", p, 4 if mine else -6); if mine: shake = .8; Input.vibrate_handheld(60)
			"splash": fx.splash(p, 9, 2.6); snd.at("splash", p, 0 if mine else -9)
			"hiss": snd.at("hiss", p, 3 if mine else -8)
			"screech": snd.at("screech", p if not mine else cam_pos + Vector3(0, 5, 0), 2 if mine else -10)
			"leap": if d < 25: fx.burst(p, 3, 1.2, Fx.SAND if p.y > .6 else Fx.FOAM); snd.at("whoosh", p, -4 if mine else -16)
			"swoop":
				fx.burst(p, 10, 2.4, Fx.SAND if -p.z < Course.LAVA else Fx.FOAM); fx.feathers(p); snd.at("thud", p, -2)
				if d < 6: shake = maxf(shake, .5)
			"strike": fx.burst(p, 4, 1.6); if d < 5: shake = maxf(shake, .3)
			"grab":
				snd.at("crunch", p, 4 if mine else -6); fx.burst(p + Vector3(0, .2, 0), 8, 2.0, Fx.SAND if p.y > .4 else Fx.FOAM)
				if mine: shake = 1.0; hit_stop = .35; Input.vibrate_handheld(200)
			"escape": fx.burst(p, 12, 3.0, Fx.SAND if p.y > .4 else Fx.FOAM); snd.at("whoosh", p, 3 if mine else -8); if mine: hud.flash("BROKE FREE"); shake = .5
			"bite": snd.at("crunch", p, 5 if mine else -4); fx.splash(p, 14, 3.6); fx.burst(p, 7, 1.6, Color(.36, .03, .02)); if d < 9: shake = maxf(shake, .7)
			"toss": snd.at("bark", p, 3); fx.splash(p, 18, 4.4); if mine: hud.flash("TOSSED! STAY AWAY FROM IT"); shake = 1.0; Input.vibrate_handheld(150)
			"bark": snd.at("bark", p, 0 if mine else -8)
			"surge": if mine: shake = .8; snd.at("splash", p, 5); fx.splash(p, 16, 3.4); hud.flash("DIVE UNDER THE BREAKERS")
			"near": if mine: hud.flash("DODGED"); snd.at("whoosh", p, 4)
			"balk": if mine: hud.flash("COVER! IT CAN'T REACH YOU")
			"lost": if mine: hud.flash("IT LOST YOU")
			"shark": if mine: snd.at("thud", cam_pos, 6)
			"finish":
				if mine:
					g = G.WON; since = 0; snd.at("win", cam_pos, 4); Input.vibrate_handheld(300); hud.ended()
				elif g != G.MENU: hud.log_("%s made it  #%d" % [sim.runners[e.who].name, e.x], Color(.62, .92, .72))
			"death":
				if d < 40: fx.burst(p + Vector3(0, .2, 0), 5, 1.4, Color(.40, .05, .03))
				if g != G.MENU: hud.log_("%s  ·  %s" % [sim.runners[e.who].name, MatchSim.KILLER[e.x].trim_prefix("a ")], Color(1, .45, .35) if mine else Color(1, 1, 1, .85))
				if mine: g = G.DEAD; since = 0; snd.at("lose", cam_pos, 4); hud.ended()
	sim.events.clear()

func _beds(_dt: float) -> void:
	var sea := smoothstep(110.0, 285.0, -cam_pos.z); var u := world.under_k
	var play_ := g == G.PLAY
	snd.bed("surf", (.10 + sea * .55) * (1.0 - u * .8)); snd.bed("wind", .22 * (1.0 - u)); snd.bed("under", u * .9)
	snd.bed("drums", (.42 if play_ else .16) * (1.0 - u * .55) if g != G.DIG else .0)
	snd.bed("scurry", (.30 * clampf(sim.alive / 60.0, .15, 1.0) * (1.0 - sea)) if g != G.DIG else .05)

# --- Camera -------------------------------------------------------------
func _lead() -> MatchSim.Runner:
	if watch and watch.st != MatchSim.S.DEAD and watch.st != MatchSim.S.DONE: return watch
	var b: MatchSim.Runner = null; var bs := 1e9; var ref := watch.pos.z if watch else -9999.0
	for r in sim.runners:
		if r.st in [MatchSim.S.RUN, MatchSim.S.SWIM]:
			var s := absf(r.pos.z - ref) + absf(r.pos.x) * .3
			if s < bs: bs = s; b = r
	return b

func _camera(al: float, dt: float) -> void:
	var r := watch
	var gone := r == null or r.st == MatchSim.S.DEAD
	if g == G.MENU and gone or g == G.DEAD and since > 3.2 and gone: watch = _lead(); r = watch
	if r == null: return
	var P := r.prev.lerp(r.pos, al)
	var held := r.st == MatchSim.S.HELD or r.st == MatchSim.S.DEAD
	var air := held and r.killer in [-1, MatchSim.K.HAWK] and P.y - course.height(P.x, P.z) > 1.2
	var port := get_viewport().get_visible_rect().size; var tall := port.y > port.x
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	if g == G.DIG:
		# Looking up out of the hole
		cam_pos = P + Vector3(0, .55, .25)
		cam.fov = 78 if not tall else 88
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(lerpf(1.15, .55, me.dig), sin(gt * .9) * .05, 0)), cam_pos)
		cam.translate(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * hud.kick_t * .03)
		return
	var want := clampf(wrapf(r.yaw, -PI, PI), -1.25, 1.25) * .75
	if g == G.WON: want = r.yaw + PI * .8 + since * .12
	cam_yaw = lerp_angle(cam_yaw, want, 1.0 - exp(-dt * (2.0 if not held else .5)))
	var swim := r.st == MatchSim.S.SWIM
	var back := 2.05; var up := .74; var look := .40
	if swim: back = 2.3; up = .80 if not r.under else .35; look = .3 if not r.under else .1
	if g == G.MENU: back = 3.0; up = .62
	if air: back = 2.2; up = 1.7; look = -.6
	if g == G.DEAD: back += minf(since, 3) * .7; up += minf(since, 3) * .3
	if tall: back *= 1.12; up *= 1.15
	var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var tgt := P - f * back + Vector3(0, up, 0)
	cam_pos.x = lerpf(cam_pos.x, tgt.x, 1.0 - exp(-dt * 13)); cam_pos.z = lerpf(cam_pos.z, tgt.z, 1.0 - exp(-dt * 13))
	cam_pos.y = lerpf(cam_pos.y, tgt.y, 1.0 - exp(-dt * 8))
	if cam_pos.distance_to(tgt) > 12: cam_pos = tgt
	cam_pos.y = maxf(cam_pos.y, course.height(cam_pos.x, cam_pos.z) + .30)
	for q: Course.Rock in course.rocks_near(-cam_pos.z):
		var d := Vector2(cam_pos.x - q.pos.x, cam_pos.z - q.pos.z).length()
		if d < q.r * 1.05: cam_pos.y = maxf(cam_pos.y, q.pos.y + q.h * 1.15 * sqrt(maxf(0, 1.1 - d * d / (q.r * q.r * 1.1))) + .25)
	# Never sit exactly on the waterline: it is either above or below
	if swim or -cam_pos.z > Course.LAVA:
		var w := Course.water(cam_pos.x, cam_pos.z, sim.time)
		if r.under: cam_pos.y = minf(cam_pos.y, w - .35)
		elif absf(cam_pos.y - w) < .28: cam_pos.y = w + .28
	var spd := Vector2(r.vel.x, r.vel.z).length()
	cam.fov = lerpf(cam.fov, (54.0 if not tall else 72.0) + clampf(spd - 6, 0, 6) * 2.4, 1.0 - exp(-dt * 4))
	var at := P + f * (2.6 if not air else .1) + Vector3(0, look, 0)
	if held or g == G.WON: at = P + Vector3(0, .2, 0)
	var bob := sin(gt * 19.0) * .012 * clampf(spd / 8.0, 0, 1) if r.st == MatchSim.S.RUN else 0.0
	var sh := shake * shake
	var o := Vector3(sin(gt * 47), sin(gt * 53 + 1), sin(gt * 41 + 2)) * sh * .13
	cam.look_at_from_position(cam_pos + o + Vector3(0, bob, 0), at + o * 1.6)
	cam.rotate_object_local(Vector3.BACK, sin(gt * 43) * sh * .04 + clampf(-r.vel.dot(cam.global_basis.x) * .008, -.07, .07) + (sin(gt * 3.1) * .22 if air else 0.0))

# --- Drawing ------------------------------------------------------------
static func along(yaw: float, up: Vector3, s: float) -> Basis:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); f = (f - up * f.dot(up)).normalized()
	return Basis(f.cross(up), up, -f).scaled(Vector3.ONE * s)

func _draw_all(al: float, dt: float) -> void:
	var c := cam_pos
	iguanas.begin(); hawks.begin(); snakes.begin(); sharks.begin(); eels.begin(); seals.begin()
	for r in sim.runners:
		if r.st == MatchSim.S.NEST: continue
		if r.st == MatchSim.S.DEAD and (r.killer != MatchSim.K.SNAKE or sim.time - r.time > 9.0) and not (r.killer == MatchSim.K.HAWK and r.held_by and r.held_by.target == r): continue
		var P := r.prev.lerp(r.pos, al); var yaw := lerp_angle(r.pyaw, r.yaw, al)
		var d := P.distance_to(c)
		if d > 130: continue
		var spd := Vector2(r.vel.x, r.vel.z).length()
		var up := Vector3.UP; var fr := 0.0; var wa := 0.0; var wp := 0.0
		var i := r.id
		if r.st == MatchSim.S.SWIM:
			stride[i] += dt * (5.0 + spd * .9)
			fr = 5.0; wa = .13; wp = stride[i] + i
			var vy := clampf(r.vel.y * .12, -.6, .6); up = Vector3(sin(yaw) * vy, 1, cos(yaw) * vy).normalized()
			if d < 26 and not r.under and randf() < dt * 9: fx.puff(P + Vector3(0, .05, 0), fx.rnd(.6) + Vector3(0, .5, 0), Fx.FOAM, .22, .7, 2.0, 1.8, 0)
			elif r.under and d < 16 and randf() < dt * 7: fx.bubbles(P, 1)
		elif r.st == MatchSim.S.HELD or r.st == MatchSim.S.DEAD:
			fr = 36.0 + fmod(gt * (22.0 if r.st == MatchSim.S.HELD else 0.0) + i, 13.0); wa = .10 if r.st == MatchSim.S.HELD else .05; wp = gt * 26.0
			up = Vector3(sin(gt * 13 + i) * .8, 1, cos(gt * 11 + i) * .5).normalized() if r.st == MatchSim.S.HELD else Vector3(.9, .4, 0)
			if r.killer == MatchSim.K.HAWK and r.held_by: P = r.held_by.prev.lerp(r.held_by.pos, al) - Vector3(0, .42, 0)
			if r.st == MatchSim.S.HELD and d < 25 and randf() < dt * 14: fx.kick(P, fx.rnd(1))
		elif spd > .6:
			stride[i] = fposmod(stride[i] + spd * dt * .60, 1.0)
			fr = stride[i] * 24.0; wa = .045; wp = stride[i] * TAU
			if r.leap <= 0:
				up = course.normal(P.x, P.z)
				if d < 30 and randf() < dt * spd * .85: fx.kick(P, Vector3(sin(yaw), 0, cos(yaw))) if P.y > .5 or -P.z < Course.LAVA else fx.splash(P, 1, 1.2)
			else: up = Vector3(sin(yaw) * r.vel.y * .10, 1, cos(yaw) * r.vel.y * .10).normalized()
		else:
			fr = 25.0 + fmod(gt * 6.0 + i, 9.9); up = course.normal(P.x, P.z)
		var v := fmod(i * .381, .98)
		iguanas.put(Transform3D(along(yaw, up, LEN * (.92 + v * .18)), P + Vector3(0, .03, 0)), Color(fr, wa, wp, v), d)
	var mk := 0
	for q in sim.preds:
		var P := q.prev.lerp(q.pos, al); var yaw := lerp_angle(q.pyaw, q.yaw, al); var d := P.distance_to(c)
		if d > 150: continue
		var v := fmod(q.id * .287, .98)
		match q.kind:
			MatchSim.K.SNAKE:
				var amp := .15; var lift := 0.0
				if q.st == 2: slither[q.id] += dt * 21.0; amp = .062
				elif q.st == 1: lift = 7.0
				elif q.st == 3: lift = 8.0 if q.t > .12 else 1.0; amp = .10 if q.t > .12 else .02
				elif q.st == 4: slither[q.id] += dt * 9.0; amp = .16; lift = 6.0
				if q.st == 2 and d < 24 and randf() < dt * 8: fx.kick(P, Vector3(sin(yaw), 0, cos(yaw)))
				var f := Vector3(-sin(yaw), 0, -cos(yaw))
				snakes.put(Transform3D(along(yaw, course.normal(P.x, P.z), 3.9) * Basis.from_scale(Vector3(1.4, 1.5, 1.0)), P - f * 1.75 + Vector3(0, .09, 0)), Color(0, amp, slither[q.id], floorf(lift) + v), d)
			MatchSim.K.HAWK:
				var fr := fmod(gt * 22.0 + q.id * 5, 16.0); var up := Vector3.UP
				var pitch := clampf(-q.vel.y * .055, -.7, 1.0)
				if q.st == 2 and q.t > .3: fr = 3.0
				elif q.st == 0 and fmod(gt * .3 + q.id * .37, 1.0) < .6: fr = 6.0
				up = Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized()
				hawks.put(Transform3D(along(yaw, up, 2.25), P), Color(fr, 0, 0, v), d)
				if q.st == 2 and mk < 24:
					var u := 1.0 - q.t / 1.15; var s := lerpf(2.4, 1.0, u); var A := q.aim; A.y = maxf(course.height(A.x, A.z), 0.0) + .22
					var n := course.normal(A.x, A.z); var b := along(yaw, n, s)
					marks.set_instance_transform(mk, Transform3D(b, A)); marks.set_instance_color(mk, Color(1.0 if q.target == me else 0.0, 0, 0, .35 + u * .65)); mk += 1
			MatchSim.K.SHARK:
				sharks.put(Transform3D(along(yaw, Vector3(0, 1, 0), 5.0), P), Color(fmod(gt * (13.0 if q.st == 0 else 30.0) + q.id * 3, 24.0), .02, 0, v), d)
			MatchSim.K.EEL:
				eels.put(Transform3D(along(yaw, Vector3.UP, 3.4), P + Vector3(sin(yaw), 0, cos(yaw)) * 1.2), Color(fmod(gt * (7.0 if q.st == 0 else 24.0) + q.id * 3, 20.0), 0, 0, v), d)
			MatchSim.K.SEALION:
				var pz := clampf(q.vel.y * .10, -.6, .6)
				seals.put(Transform3D(along(yaw, Vector3(sin(yaw) * pz, 1, cos(yaw) * pz).normalized(), 3.6), P), Color(0, .055, gt * (6.0 if q.st == 0 else 14.0) + q.id, v), d)
	marks.visible_instance_count = mk
	# More birds wheeling in the distance than the rules need
	for i in 34:
		var a := gt * (.10 + .02 * (i % 5)) + i * 1.7; var R := 26.0 + (i * 13) % 60
		var P := Vector3(cos(a) * R, 17.0 + (i * 7) % 19 + sin(gt * .5 + i) * 2, minf(c.z, 0) - 45.0 + sin(a) * R)
		hawks.put(Transform3D(along(-a + PI, Vector3(cos(a) * -.35, 1, sin(a) * -.35).normalized(), 2.0), P), Color(6.0 if (i + int(gt * .4)) % 3 else fmod(gt * 18.0 + i, 16.0), 0, 0, fmod(i * .3, .98)), 99.0)
	for x: Crowd in [iguanas, hawks, snakes, sharks, eels, seals]: x.end()
	if world.gl: _shadows(al)
	if -c.z > Course.SHORE - 30:
		for i in 150:
			var s := i / 25; var sp := 0.25 + s * .03; var a := gt * sp + s * 2.0
			var C := Vector3(sin(s * 2.4) * 24.0, -2.6 - s % 3, -(Course.SHORE + 20.0 + s * 25.0)) + Vector3(cos(a) * 9, sin(a * 1.3) * .8, sin(a) * 6)
			var o := Vector3(sin(i * 2.1) * 1.5, sin(i * 3.7) * .9, cos(i * 1.7) * 1.8)
			fish.set_instance_transform(i, Transform3D(along(-a + PI + sin(gt + i) * .15, Vector3.UP, .34), C + o + Vector3(0, sin(gt * 2 + i) * .1, 0)))

## Browser build: hand the nearest bodies to the ground shader as shadow casters.
func _shadows(al: float) -> void:
	var l: Array = []
	for r in sim.runners:
		if r.st in [MatchSim.S.NEST, MatchSim.S.DEAD, MatchSim.S.SWIM]: continue
		var P := r.prev.lerp(r.pos, al); var d := P.distance_squared_to(cam_pos)
		if d < 900:
			var up := maxf(0, P.y - course.height(P.x, P.z)); l.append([d, Vector4(P.x + -World.to_sun.x * up * 2.3, P.z - World.to_sun.z * up * 2.3, .42, 1.0)])
	for q in sim.preds:
		if q.kind != MatchSim.K.SNAKE: continue
		var P := q.prev.lerp(q.pos, al); var d := P.distance_squared_to(cam_pos); var f := Vector3(sin(q.yaw), 0, cos(q.yaw))
		if d < 500: for k in 3: var S := P + f * (k * 1.1 + .4); l.append([d + k, Vector4(S.x, S.z, .55, .6)])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var a: Array[Vector4] = []; for i in mini(24, l.size()): a.append(l[i][1])
	var n := maxi(a.size(), 1); a.resize(24)
	for m in world.ground_mats: m.set_shader_parameter("casters", n); m.set_shader_parameter("caster", a)

# --- Screenshot and self-test hooks (godot -- --shot=beach) -------------
func _demo_args() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("="); demo[k[0]] = k[1] if k.size() > 1 else "1"

func _demo() -> void:
	set_process(false); seed(3)
	var at: float = {menu = 9.0, dig = 1.2, pop = 4.0, beach = 6.5, beach2 = 14.0, lava = 34.0, surf = 40.0, under = 44.0, isle = 47.0, rock = 62.0, end = 62.0, hawk = 6.0, dead = 9.0}.get(demo.shot, 8.0)
	if demo.has("t"): at = float(demo.t)
	if demo.shot != "menu":
		play(); sim = MatchSim.new(int(demo.get("seed", "5")), 1, course); me = sim.runners[0]; watch = me
		if demo.shot != "dig": me.bot = true; me.skill = 1.0; me.dig = .75
	else: sim = MatchSim.new(5, 0, course)
	RenderingServer.render_loop_enabled = false
	var want_state := {hawk = MatchSim.K.HAWK, snake = MatchSim.K.SNAKE}
	while sim.time < at:
		if demo.shot == "under": me.breath = 1.0; me.bdive = true; me.think = 1.0 if sim.time > at - 1.5 else me.think
		sim.step()
		if demo.shot == "dig": me.dig = float(demo.get("dig", ".5"))
		elif me.st != MatchSim.S.NEST and demo.shot != "dead" and not want_state.has(demo.shot): me.safe = 9.0
		if want_state.has(demo.shot) and me.st == MatchSim.S.HELD and me.held_by.kind == want_state[demo.shot] and me.held_t > float(demo.get("ht", ".9")): break
		_events(); fx.t = sim.time
		if sim.time > at - 1.5 or want_state.has(demo.shot):
			gt = sim.time
			if me and me.st != MatchSim.S.NEST and g == G.DIG: g = G.PLAY; since = 0
			since += MatchSim.DT; shake = 0; _camera(1.0, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	hud.pad.queue_redraw(); world.update(cam, sim.time, 1.0)
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()
