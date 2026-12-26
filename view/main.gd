extends Node3D
## Runs the match on this device, draws it, and feeds the player's input in.

const MAP_SEED := 11
const LEN := 1.8      # iguana length in world units
enum G { MENU, DIG, CINE, PLAY, DEAD, WON }

var course: Course
var sim: MatchSim
var world: World
var fx: Fx
var snd: Sound
var hud: Hud
var cam := Camera3D.new()
var iguanas: Crowd; var hawks: Crowd; var snakes: Serpent; var sharks: Crowd; var eels: Serpent; var seals: Crowd
var marks: MultiMesh
var fish: MultiMesh
var g: int = G.MENU
var acc := 0.0
var me: MatchSim.Runner
var watch: MatchSim.Runner
var cam_yaw := 0.0
var side_yaw := 0.0          # where the camera swings to when a snake has you
var cam_pos := Vector3(0, 6, 8)
var shake := 0.0
var gt := 0.0                 # free-running clock for ambience
var stride := PackedFloat32Array()
var bodies: Array[Serpent.Body] = []
var cine := Cine.new()
var ground_h: Callable
var stage := Stage.new()
var look_q: MatchSim.Pred = null   # something the camera is glancing at
var look_t := 0.0
var part := -1                # which stretch of the course we last announced
var since := 0.0              # seconds in the current state
var slow_t := 0.0             # slow motion left, in real seconds
var slow_k := 1.0
var rate := 1.0               # how fast the match runs right now
var tease := 0.0              # wait before the next slow-motion bystander shot
var dread := 0.0              # 0..1, how close the nearest hunter is
var talk := 2.0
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
	iguanas = _crowd("lizard", 460, {rows = 2, wave_k = 7.5, desat = .35, contrast = .95, tint = Vector3(.62, .58, .54), tint_b = Vector3(1.15, .98, .78), rough = .58, bump = .9, belly = .35}, true, 26 if world.gl else 60, 3 if world.gl else 12)
	hawks = _crowd("hawk", 76, {rows = 2, tint = Vector3(.30, .20, .13), tint_b = Vector3(.50, .36, .24), contrast = 1.9, rough = .75, belly = .6})
	ground_h = course.height
	snakes = Serpent.new(); add_child(snakes); snakes.setup("snake", 60, 4.3, {contrast = 1.05, tint = Vector3(1.25, 1.08, .88), tint_b = Vector3(1.55, 1.32, 1.05), rough = .36})
	eels = Serpent.new(); add_child(eels); eels.setup("eel", 26, 3.6, {contrast = 1.1, tint = Vector3(1.0, .86, .62), tint_b = Vector3(1.25, 1.1, .8), rough = .3, jaw_z = 0.0, mid_y = .05})
	sharks = _crowd("shark", 24, {rows = 3, near_fade = 1.9, wave_k = 5.2, wave_head = .12, rough = .35, desat = .55, contrast = 1.15, tint = Vector3(.62, .72, .80), tint_b = Vector3(.82, .90, .96), bump = 0.0}, false)
	seals = _crowd("seal", 16, {rows = 1, near_fade = 2.6, wave_k = 5.0, wave_vertical = 1.0, wave_head = .25, rough = .3, tint = Vector3(.50, .38, .29), tint_b = Vector3(.75, .58, .45), contrast = 1.15})
	if world.gl: for x in [iguanas, hawks, snakes, sharks, eels, seals]: (x.mat as ShaderMaterial).set_shader_parameter("glow", .05)
	_marks(); _fish()
	stride.resize(100); cine.main = self
	add_child(stage); stage.build(self)
	_quality(.85 if OS.has_feature("web") or OS.has_feature("mobile") else 1.0)
	_menu()
	if demo: _demo()

func _crowd(n: String, cap: int, p: Dictionary, nm := true, near := 0, hero := 0) -> Crowd:
	var c := Crowd.new(); add_child(c); c.setup(n, cap, p, nm, near, hero); return c

func _herd_n() -> int: return 170 if world.gl else Herd.N

func _fit() -> void:
	var s := get_window().size
	get_window().content_scale_size = Vector2i(640, 1160) if s.y > s.x else Vector2i(1180, 560)

func _marks() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(2, 2)
	marks = MultiMesh.new(); marks.transform_format = MultiMesh.TRANSFORM_3D; marks.use_colors = true; marks.mesh = p; marks.instance_count = 48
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
	_bodies(); snd.score("menu")
	sim.events.clear(); me = null; watch = null; cam_pos = Vector3(0, 5, -20)

func play() -> void:
	snd.start(); Input.vibrate_handheld(20)
	sim = MatchSim.new(randi(), 1, course); me = sim.runners[0]; watch = me; sim.herd = Herd.new(me, sim, _herd_n()); part = -1; look_t = 0; _bodies(); snd.score(""); slow_t = 0; tease = 6.0; talk = 1.0
	stride.fill(0); g = G.DIG; since = 0; cam_yaw = 0; acc = 0; hud.reset()
	cam_pos = me.pos + Vector3(0, .7, 1.8)

func _process(dt: float) -> void:
	if sim == null: return
	dt = minf(dt, .1); since += dt; gt += dt; shake = maxf(0, shake - dt * 2.2)
	slow_t = maxf(0, slow_t - dt); tease -= dt
	rate = move_toward(rate, .10 if g == G.CINE else slow_k if slow_t > 0 else 1.0, dt * (9.0 if slow_t > 0 or g == G.CINE else 3.5))
	if me and g != G.MENU: hud.feed(me.input, cam_yaw)
	acc += dt * rate; var n := 0
	while acc >= MatchSim.DT and n < 4:
		sim.step(); acc -= MatchSim.DT; n += 1; _events()
	if n == 4: acc = 0
	if g == G.MENU and (sim.over or since > 48): _menu()
	if g == G.DIG and me.st != MatchSim.S.NEST: g = G.CINE; since = 0; cine.start()
	if g == G.CINE:
		me.safe = 2.5
		if cine.done(): g = G.PLAY; since = 0; rate = 1.0; cam_yaw = 0; cam_pos = me.pos + Vector3(0, 1.0, 2.6)
	if sim.herd: sim.herd.focus = watch if watch else me
	elif watch: sim.herd = Herd.new(watch, sim, _herd_n())
	_place()
	fx.t = sim.time
	var al := clampf(acc / MatchSim.DT, 0, 1)
	_dread(dt)
	if g == G.CINE: cine.step(dt)
	else: _camera(al, dt)
	world.update(cam, sim.time, dt); _draw_all(al, dt); _beds(dt); _chatter(dt); snd.follow(dt, cam); _auto(dt)

const PARTS := [["GET TO THE GREEN SUMMIT", "through the stone arch"], ["THE GULLIES", "find the gaps"], ["OPEN GROUND", "there is a hunter on the cliffs"], ["THE SURF", "you choose when to dive and when to come up"], ["THE CLIMB", "watch for boulders and blowholes"], ["LAST STRETCH", "through the arch"]]
func _place() -> void:
	if me == null or g != G.PLAY: return
	var p := -me.pos.z; var n := 0
	for q in [82.0, Course.OPEN - 6.0, Course.LAVA + 12.0, Course.ROCK + 2.0, Course.SUMMIT - 12.0]: if p > q: n += 1
	if n > part: part = n; hud.title(PARTS[n][0], PARTS[n][1])

## Slow motion is for one player on one device. An online match would keep the
## opening shots and drop the rest.
func slow(t: float, k: float) -> void: slow_t = t; slow_k = k

func _bodies() -> void:
	bodies.clear()
	for q in sim.preds:
		var b := Serpent.Body.new(); bodies.append(b)
		if q.kind == MatchSim.K.SNAKE and q.st == 0: Serpent.coil(b, q.pos, q.yaw, snakes.L, ground_h)

func _dread(dt: float) -> void:
	var d := 0.0
	if me and g == G.PLAY:
		for q in sim.threats(me): d = maxf(d, 1.0 - clampf((q.pos.distance_to(me.pos) - 1.5) / 11.0, 0, .9))
		if me.st == MatchSim.S.HELD: d = 1.0
	dread = lerpf(dread, d, 1.0 - exp(-dt * (6.0 if d > dread else 1.6)))

## Lizards have opinions about all this.
func _chatter(dt: float) -> void:
	talk -= dt * rate
	if talk > 0 or g == G.DIG or g == G.CINE or g == G.MENU: return
	talk = randf_range(1.6, 3.6)
	var near: Array = sim.runners.filter(func(r): return r != me and r.st in [MatchSim.S.RUN, MatchSim.S.SWIM] and r.pos.distance_squared_to(cam_pos) < 196.0)
	if near.is_empty(): return
	var r: MatchSim.Runner = near.pick_random()
	var kind := "swim" if r.st == MatchSim.S.SWIM else "run"
	for q in sim.preds:
		if q.target == r and q.st in [1, 2, 3] and q.kind == MatchSim.K.SNAKE: kind = "snake"
	snd.say(kind, r, r.id)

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
			"windup":
				snd.at("hiss", p, 6 if mine else -7, 1.25)
				if mine: slow(.34, .38); Input.vibrate_handheld(40)
			"screech": snd.at("screech", p if not mine else cam_pos + Vector3(0, 5, 0), 2 if mine else -10)
			"leap": if d < 25: fx.burst(p, 3, 1.2, Fx.SAND if p.y > .6 else Fx.FOAM); snd.at("whoosh", p, -4 if mine else -16)
			"swoop":
				fx.burst(p, 10, 2.4, Fx.SAND if -p.z < Course.LAVA else Fx.FOAM); fx.feathers(p); snd.at("thud", p, -2)
				if d < 6: shake = maxf(shake, .5)
			"strike":
				fx.burst(p, 9, 2.4); snd.at("snap", p, 0 if d < 6 else -8)
				if d < 5: shake = maxf(shake, .45)
			"grab":
				snd.at("crunch", p, 4 if mine else -6); fx.burst(p + Vector3(0, .2, 0), 8, 2.0, Fx.SAND if p.y > .4 else Fx.FOAM)
				var by: MatchSim.Pred = sim.runners[e.who].held_by; var hawk: bool = e.x == MatchSim.K.HAWK
				if hawk and d < 45: snd.say("nooo", by if by else sim.runners[e.who], e.who, 4.0)
				elif d < 14 and randf() < .7: snd.say("caught", sim.runners[e.who], e.who, 2.0)
				if mine: side_yaw = cam_yaw + (1.25 if randf() < .5 else -1.25); shake = 1.0; slow(.55, .22); Input.vibrate_handheld(200)
				elif g == G.PLAY and tease <= 0 and d < 8.5 and dread < .3 and cam.is_position_in_frustum(p): slow(.7, .20); tease = 14.0
			"blast":
				var big: bool = e.x == MatchSim.K.ARROW; var wet := p.y < .5 and -p.z > Course.LAVA
				if wet: fx.splash(p, 40, 7.0)
				else: fx.mortar(p, 1.45 if big else .85, Fx.SAND if -p.z < Course.LAVA else Color(.34, .31, .25))
				if big: stage.land(p)
				else: fx.feathers(p)
				snd.at("boom", p, 9 if big else 1, .9 if big else 1.25)
				var near := clampf(1.0 - d / (34.0 if big else 15.0), 0, 1); shake = maxf(shake, near * (1.7 if big else .9))
				if near > (.72 if big else .8): snd.deaf = .9 if big else .35; Input.vibrate_handheld(260 if big else 90)
				if big and near > .55 and g == G.PLAY and me.st != MatchSim.S.DEAD: slow(.5, .28)
			"thrown": if mine: shake = maxf(shake, 1.1); hud.flash("KNOCKED FLYING"); snd.at("thud", p, 6); snd.say("ow", me, 0, 3.0)
			"draw":
				snd.at("draw", p if not mine else cam_pos + (p - cam_pos).limit_length(9.0), 10 if mine else 4)
				if g == G.PLAY: hud.arrow = 1.7 + .55; talk = 1.4; snd.say("arrow", me if randf() < .3 else _nearest(), e.who, 3.0)
			"loose": snd.at("loose", cam_pos + (p - cam_pos).limit_length(12.0), 6)
			"bump":
				snd.at("thud", p, -5 if mine else -16, 1.6); fx.burst(p, 3, 1.4, Fx.SAND if p.y > .5 else Fx.FOAM)
				if mine: shake = maxf(shake, .38); if randf() < .4: snd.say("bump", _nearest(), e.who, 1.0)
			"snatch": snd.say("nooo", sim.herd.all[e.x], e.x, 4.0); snd.at("crunch", p, -2)
			"crack": snd.at("crack", p, 6)
			"knock": snd.at("thud", p, 2, .7); fx.burst(p, 6, 2.4, Color(.34, .30, .26)); shake = maxf(shake, clampf(.5 - d * .03, 0, .5))
			"vent": snd.at("vent", p, 2)
			"charge":
				if mine: look_q = _pred(MatchSim.K.SHARK); look_t = 1.1; slow(.8, .35); snd.at("menace", cam_pos, 6, 1.3); Input.vibrate_handheld(150)
			"escape": fx.burst(p, 12, 3.0, Fx.SAND if p.y > .4 else Fx.FOAM); snd.at("whoosh", p, 3 if mine else -8); if mine: hud.flash("BROKE FREE"); shake = .5
			"bite": snd.at("crunch", p, 5 if mine else -4); fx.splash(p, 14, 3.6); fx.burst(p, 7, 1.6, Color(.36, .03, .02)); if d < 9: shake = maxf(shake, .7)
			"toss": snd.at("bark", p, 3); fx.splash(p, 18, 4.4); if mine: hud.flash("TOSSED! STAY AWAY FROM IT"); shake = 1.0; Input.vibrate_handheld(150)
			"bark": snd.at("bark", p, 0 if mine else -8)
			"surge": if mine: shake = .8; snd.at("splash", p, 5); fx.splash(p, 16, 3.4); hud.flash("DIVE UNDER THE BREAKERS")
			"near": if mine: hud.flash("DODGED"); snd.at("whoosh", p, 5, .7); slow(.42, .25); fx.burst(p, 6, 2.0, Fx.SAND if p.y > .4 else Fx.FOAM)
			"balk": if mine: hud.flash("COVER! IT CAN'T REACH YOU")
			"lost": if mine: hud.flash("IT LOST YOU")
			"shark": if mine: snd.at("menace", cam_pos, 4); hud.flash("SOMETHING IS CIRCLING"); snd.say("shark", _nearest(), 3, 3.0); look_q = _pred(MatchSim.K.SHARK); look_t = 1.0
			"land":
				fx.burst(p, 14 if e.x > 20 else 6, 3.0); snd.at("thud", p, 6 if mine else -4)
				if e.x > 15 and d < 20: snd.say("ow", sim.runners[e.who], e.who)
				if mine: shake = .4 + e.x * .012; hud.flash("HARD LANDING" if e.x > 25 else "OOF"); Input.vibrate_handheld(120)
			"plunge": fx.splash(p, 26, 5.0); snd.at("splash", p, 5 if mine else -3); if mine: shake = .6
			"finish":
				if mine:
					g = G.WON; since = 0; snd.say("win", me, 0, 4.0); snd.at("win", cam_pos, 2); Input.vibrate_handheld(300); hud.ended()
				elif g != G.MENU: hud.log_("%s made it  #%d" % [sim.runners[e.who].name, e.x], Color(.62, .92, .72))
			"death":
				if d < 40: fx.burst(p + Vector3(0, .2, 0), 5, 1.4, Color(.40, .05, .03))
				if g != G.MENU: hud.log_("%s  ·  %s" % [sim.runners[e.who].name, MatchSim.KILLER[e.x].trim_prefix("a ")], Color(1, .45, .35) if mine else Color(1, 1, 1, .85))
				if mine: g = G.DEAD; since = 0; slow(.9, .25); snd.at("lose", cam_pos, 0); hud.ended()
	sim.events.clear()

func _pred(kind: int) -> MatchSim.Pred:
	for q in sim.preds: if q.kind == kind and q.target == watch: return q
	return null

func _nearest() -> Object:
	var b: Object = me; var bd := 1e9
	if sim.herd: for x in sim.herd.all: var d: float = x.pos.distance_squared_to(cam_pos); if d < bd and x.st == 0: bd = d; b = x
	return b

func _beds(_dt: float) -> void:
	var sea := smoothstep(110.0, 285.0, -cam_pos.z); var u := world.under_k
	var play_ := g == G.PLAY
	snd.bed("surf", (.10 + sea * .55) * (1.0 - u * .8)); snd.bed("wind", .22 * (1.0 - u)); snd.bed("under", u * .9)
	snd.bed("pulse", dread * dread * 1.1 if play_ else 0.0); snd.bed("slide", _slide_v() if play_ else 0.0)
	snd.mood(1.0 if play_ or g == G.CINE else .75, u, rate, dread)
	snd.bed("scurry", (.55 * (1.0 - sea)) if g != G.DIG else .05)

## Dry scales on sand, as loud as the nearest snake that is hunting anyone.
func _slide_v() -> float:
	var v := 0.0
	for q in sim.preds:
		if q.kind == MatchSim.K.SNAKE and q.st in [2, 3]: v = maxf(v, 1.0 - q.pos.distance_to(cam_pos) / 11.0)
	return clampf(v, 0, 1) * .9

# --- Camera -------------------------------------------------------------
func _lead() -> MatchSim.Runner:
	if watch and watch.st != MatchSim.S.DEAD and watch.st != MatchSim.S.DONE: return watch
	var b: MatchSim.Runner = null; var bs := 1e9; var ref := watch.pos.z if watch else -9999.0
	for r in sim.runners:
		if r.st in [MatchSim.S.RUN, MatchSim.S.SWIM]:
			var s := absf(r.pos.z - ref) + absf(r.pos.x) * .3
			if s < bs: bs = s; b = r
	return b

var _at := Vector3.ZERO
func _camera(al: float, dt: float) -> void:
	var r := watch
	var gone := r == null or r.st == MatchSim.S.DEAD
	if g == G.MENU and gone or g == G.DEAD and since > 3.2 and gone: watch = _lead(); r = watch
	if r == null: return
	var P := r.prev.lerp(r.pos, al)
	var held := r.st == MatchSim.S.HELD or r.st == MatchSim.S.DEAD
	var air := (held and r.killer in [-1, MatchSim.K.HAWK] or r.st == MatchSim.S.RUN) and P.y - course.height(P.x, P.z) > 1.9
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
	var coiled := held and (r.held_by != null and r.held_by.kind == MatchSim.K.SNAKE or r.killer == MatchSim.K.SNAKE)
	if g == G.WON: want = r.yaw + PI * .8 + since * .12
	if (coiled or held and r.held_by != null and r.held_by.kind in [MatchSim.K.SHARK, MatchSim.K.SEALION]) and r == me: want = side_yaw
	cam_yaw = lerp_angle(cam_yaw, want, 1.0 - exp(-dt * (2.0 if not held else 1.1 if coiled else .5)))
	var swim := r.st == MatchSim.S.SWIM
	var back := 2.05; var up := .74; var look := .40
	var jaws := held and r.held_by != null and r.held_by.kind in [MatchSim.K.SHARK, MatchSim.K.SEALION]
	if swim: back = 2.3; up = .80 if not r.under else .35; look = .3 if not r.under else .1
	if g == G.MENU: back = 3.0; up = .62
	if coiled: back = 2.3; up = .75
	if jaws: back = 4.2; up = 1.0
	if air: back = 2.2; up = 1.7; look = -.6
	if g == G.DEAD: back += minf(since, 3) * .7; up += minf(since, 3) * .3
	if g == G.PLAY and not swim and not held: back += dread * .45; up += dread * .10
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
	cam.fov = lerpf(cam.fov, (54.0 if not tall else 72.0) + clampf(spd - 6, 0, 6) * 2.4 + dread * 6.0 - (9.0 if slow_t > 0 else 0.0), 1.0 - exp(-dt * 4))
	var at := P + f * (2.6 if not air else .1) + Vector3(0, look, 0)
	if held or g == G.WON: at = P + Vector3(0, .2, 0)
	if look_t > 0 and look_q and look_q.target == r:   # glance at what is coming, without letting go of the way ahead
		look_t -= dt; at = at.lerp(look_q.pos + (at - look_q.pos) * .0, .55 * smoothstep(0.0, .35, look_t) * float((look_q.pos - cam_pos).dot(f) > -1.0))
	_at = _at.lerp(at, 1.0 - exp(-dt * 14.0)) if _at.distance_to(at) < 9.0 else at; at = _at
	var bob := sin(gt * 19.0) * .018 * clampf(spd / 8.0, 0, 1) if r.st == MatchSim.S.RUN else 0.0
	var sh := maxf(shake * shake, dread * .10 + .02 * clampf(spd / 9.0, 0, 1))
	var o := Vector3(sin(gt * 47), sin(gt * 53 + 1), sin(gt * 41 + 2)) * sh * .13
	cam.look_at_from_position(cam_pos + o + Vector3(0, bob, 0), at + o * 1.6)
	cam.rotate_object_local(Vector3.BACK, sin(gt * 43) * sh * .04 + clampf(-r.vel.dot(cam.global_basis.x) * .008, -.07, .07) + (sin(gt * 3.1) * .22 if air else 0.0))

# --- Drawing ------------------------------------------------------------
static func along(yaw: float, up: Vector3, s: float) -> Basis:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); f = (f - up * f.dot(up)).normalized()
	return Basis(f.cross(up), up, -f).scaled(Vector3.ONE * s)

func _draw_all(al: float, dt: float) -> void:
	var c := cam_pos
	var sd := dt * rate
	iguanas.begin(); hawks.begin(); snakes.begin(); sharks.begin(); eels.begin(); seals.begin()
	for r in sim.runners:
		if r.st == MatchSim.S.NEST: continue
		if r.st == MatchSim.S.DEAD and (not r.killer in [MatchSim.K.SNAKE, MatchSim.K.FALL, MatchSim.K.ARROW, MatchSim.K.BOULDER] or sim.time - r.time > 9.0) and not (r.killer == MatchSim.K.HAWK and r.held_by and r.held_by.target == r): continue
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
			if r.killer == MatchSim.K.HAWK and r.held_by: P = r.held_by.prev.lerp(r.held_by.pos, al) - Vector3(0, .62, 0)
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
		iguanas.put(Transform3D(along(yaw, up, LEN * (.92 + v * .18)), P + Vector3(0, .075, 0)), Color(fr, wa, wp, v), d)
	var mk := 0
	for q in sim.preds:
		var P := q.prev.lerp(q.pos, al); var yaw := lerp_angle(q.pyaw, q.yaw, al); var d := P.distance_to(c)
		if d > 150: continue
		var v := fmod(q.id * .287, .98)
		match q.kind:
			MatchSim.K.SNAKE:
				if d < 75: _snake(q, bodies[q.id], P, yaw, v, d, sd)
			MatchSim.K.HAWK:
				var fr := fmod(gt * 22.0 + q.id * 5, 16.0); var up := Vector3.UP
				var pitch := clampf(-q.vel.y * .055, -.7, 1.0)
				if q.st == 2 and q.t > .3: fr = 3.0
				elif q.st == 0 and fmod(gt * .3 + q.id * .37, 1.0) < .6: fr = 6.0
				up = Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized()
				hawks.put(Transform3D(along(yaw, up, 2.25), P), Color(fr, 0, 0, v), d)
				if q.st == 2 and mk < 30:
					var u := 1.0 - q.t / 1.15; var s := lerpf(2.4, 1.0, u); var A := q.aim; A.y = maxf(course.height(A.x, A.z), 0.0) + .22
					var n := course.normal(A.x, A.z); var b := along(yaw, n, s)
					marks.set_instance_transform(mk, Transform3D(b, A)); marks.set_instance_color(mk, Color(1.0 if q.target == me else 0.0, 0, 0, .35 + u * .65)); mk += 1
			MatchSim.K.SHARK:
				sharks.put(Transform3D(along(yaw, Vector3(0, 1, 0), 5.0), P), Color(0, [.055, .06, .085, .085, .12][q.st], sim.time * [5.0, 7.0, 13.0, 13.0, 17.0][q.st] + q.id * 3, v), d)
			MatchSim.K.EEL:
				if d < 60: _eel(q, bodies[q.id], P, yaw, v, d, sd)
			MatchSim.K.SEALION:
				var pz := clampf(q.vel.y * .10, -.6, .6)
				seals.put(Transform3D(along(yaw, Vector3(sin(yaw) * pz, 1, cos(yaw) * pz).normalized(), 3.6), P), Color(0, .055, gt * (6.0 if q.st == 0 else 14.0) + q.id, v), d)
	mk = _draw_herd(al, mk); stage.draw(sim, al, sd)
	var hu := sim.hunter
	if hu.st > 0 and mk < 48:   # where the arrow is going
		var u := 1.0 - hu.t / MatchSim.DRAW_T if hu.st == 1 else 1.0
		marks.set_instance_transform(mk, Transform3D(along(0, course.normal(hu.aim.x, hu.aim.z), lerpf(8.5, 5.5, u)), hu.aim + Vector3(0, .35, 0))); marks.set_instance_color(mk, Color(1, 0, 0, .35 + .65 * u * (.7 + .3 * sin(gt * 30.0)))); mk += 1
	marks.visible_instance_count = mk
	if -c.z < Course.SHORE and randf() < dt * rate * 9.0: fx.haze(c, -cam.global_basis.z)
	if g == G.CINE: cine.draw(sd)
	# More birds wheeling in the distance than the rules need
	for i in 34:
		var a := gt * (.10 + .02 * (i % 5)) + i * 1.7; var R := 26.0 + (i * 13) % 60
		var P := Vector3(cos(a) * R, 17.0 + (i * 7) % 19 + sin(gt * .5 + i) * 2, minf(c.z, 0) - 45.0 + sin(a) * R)
		hawks.put(Transform3D(along(-a + PI, Vector3(cos(a) * -.35, 1, sin(a) * -.35).normalized(), 2.0), P), Color(6.0 if (i + int(gt * .4)) % 3 else fmod(gt * 18.0 + i, 16.0), 0, 0, fmod(i * .3, .98)), 99.0)
	for x in [iguanas, hawks, snakes, sharks, eels, seals]: x.end()
	if world.gl: _shadows(al)
	if -c.z > Course.SHORE - 30:
		for i in 150:
			var s := i / 25; var sp := 0.25 + s * .03; var a := gt * sp + s * 2.0
			var C := Vector3(sin(s * 2.4) * 24.0, -2.6 - s % 3, -(Course.SHORE + 20.0 + s * 25.0)) + Vector3(cos(a) * 9, sin(a * 1.3) * .8, sin(a) * 6)
			var o := Vector3(sin(i * 2.1) * 1.5, sin(i * 3.7) * .9, cos(i * 1.7) * 1.8)
			fish.set_instance_transform(i, Transform3D(along(-a + PI + sin(gt + i) * .15, Vector3.UP, .34), C + o + Vector3(0, sin(gt * 2 + i) * .1, 0)))

func _draw_herd(al: float, mk: int) -> int:
	if sim.herd == null: return mk
	var fr0 := cam.global_basis.z
	for e in sim.herd.all:
		var P := e.prev.lerp(e.pos, al); var to := P - cam_pos
		if to.dot(fr0) > 3.0: continue            # behind the lens
		var d := to.length(); var fr: float; var wa := .045; var ph := sim.time * e.speed * .60 + e.id * .37; var wp := ph * TAU; var up := Vector3.UP
		if e.swim: fr = 5.0; wa = .13; wp = sim.time * 9.0 + e.id; if d < 22 and randf() < .10: fx.puff(P, fx.rnd(.6) + Vector3(0, .5, 0), Fx.FOAM, .22, .7, 2.0, 1.8, 0)
		elif e.st != Herd.H.RUN: var live := e.st == Herd.H.CARRIED or e.t < 1.6; fr = 36.0 + fmod(sim.time * (22.0 if live else 0.0) + e.id, 13.0); wp = sim.time * 26.0; up = Vector3(sin(e.id + sim.time * 9.0 * float(live)) * .9, .7, .3).normalized()
		elif e.air > 0: fr = fposmod(ph, 1.0) * 24.0; up = Vector3(0, 1, -e.vel.y * .10).normalized()
		else:
			fr = fposmod(ph, 1.0) * 24.0
			if d < 24.0: up = course.normal(P.x, P.z); if randf() < .10: fx.kick(P, Vector3(0, 0, 1))
		iguanas.put(Transform3D(along(e.yaw, up, LEN * (.86 + fmod(e.id * .173, .22))), P + Vector3(0, .07, 0)), Color(fr, wa, wp, fmod(e.id * .617, .98)), d + 2.5)
	for i in sim.herd.strikes.size():
		var s: Herd.Strike = sim.herd.strikes[i]
		if s.t < 0: continue
		var P := s.prev.lerp(s.pos, al); var v := (s.pos - s.prev).normalized(); var yaw := atan2(-v.x, -v.z); var dive := s.t < Herd.DIVE; var pitch := clampf(-v.y * 1.1, -.8, 1.0)
		hawks.put(Transform3D(along(yaw, Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized(), 2.25), P), Color(3.0 if dive and s.t < .75 else fmod(gt * 26.0 + i, 16.0), 0, 0, fmod(i * .3, .98)), P.distance_to(cam_pos))
		if dive and mk < 46: marks.set_instance_transform(mk, Transform3D(along(0, course.normal(s.aim.x, s.aim.z), lerpf(2.6, 1.1, s.t / Herd.DIVE)), s.aim + Vector3(0, .22, 0))); marks.set_instance_color(mk, Color(0, 0, 0, .3 + .7 * s.t)); mk += 1
	return mk

func _snake(q: MatchSim.Pred, b: Serpent.Body, P: Vector3, yaw: float, v: float, d: float, dt: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	if not b.seen: Serpent.coil(b, q.pos, q.yaw, snakes.L, ground_h)
	if q.st in [2, 3, 5]: snakes.follow(b, P, ground_h)
	var rearing := q.st == 3 and q.t > MatchSim.LUNGE_T
	var want := 1.0 if rearing else .55 if q.st == 1 else .24 if q.st == 0 else 0.0 if q.st == 3 else .13 if q.st == 2 else .05
	b.rear = lerpf(b.rear, want, 1.0 - exp(-dt * (13.0 if rearing else 26.0 if q.st == 3 else 6.0)))
	b.gape = move_toward(b.gape, 1.0 if q.st == 3 else .35 if q.st == 1 else 0.0, dt * (9.0 if q.st == 3 else 5.0))
	if q.st == 4 and q.target: b.prey = q.target.prev.lerp(q.target.pos, 1.0); b.prey_yaw = q.target.yaw; b.lunge = q.target.id
	var hold := q.st == 4 or q.st == 9 and q.t > .4 and b.wrap > .1 and sim.runners[int(b.lunge)].st == MatchSim.S.DEAD
	b.wrap = move_toward(b.wrap, 1.0 if hold else 0.0, dt * (3.2 if hold else 2.0))
	if q.st == 2 and d < 24 and randf() < dt * 12: fx.kick(b.pts[randi() % 20] if b.pts.size() else P, -f)
	snakes.put(b, P + Vector3(0, .07, 0), f, 1.0, v, d, dt, ground_h)

## Morays stay rooted: the tail is always down the hole.
func _eel(q: MatchSim.Pred, b: Serpent.Body, P: Vector3, yaw: float, v: float, d: float, dt: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var den := q.home + Vector3(0, -.35, 0)
	var head := P + (f * .75 + Vector3(0, .25 + sin(gt * 1.3 + q.id) * .08, 0) if q.st == 0 else Vector3.ZERO)
	b.trail.clear(); var l := maxf(head.distance_to(den), .01); var s := 0.0; var side := Vector3(-f.z, 0, f.x)
	while s < eels.L + .5:
		var p := head.lerp(den, s / l) if s < l else den + Vector3(0, l - s, 0)
		b.trail.append(p + side * sin(s * 3.0 - gt * (2.0 if q.st == 0 else 9.0)) * .14 * minf(s, 1.0) * clampf(l - s, 0, 1)); s += Serpent.STEP
	eels.put(b, head, f, 1.35, v, d, dt, ground_h, true)

## Browser build: hand the nearest bodies to the ground shader as shadow casters.
func _shadows(al: float) -> void:
	var l: Array = []
	for r in sim.runners:
		if r.st in [MatchSim.S.NEST, MatchSim.S.DEAD, MatchSim.S.SWIM]: continue
		var P := r.prev.lerp(r.pos, al); var d := P.distance_squared_to(cam_pos)
		if d < 900:
			var up := maxf(0, P.y - course.height(P.x, P.z)); l.append([d, Vector4(P.x + -World.to_sun.x * up * 2.3, P.z - World.to_sun.z * up * 2.3, .42, 1.0)])
	if sim.herd: for e in sim.herd.all:
		var d := e.pos.distance_squared_to(cam_pos)
		if d < 190 and not e.swim: var up := maxf(0, e.pos.y - course.height(e.pos.x, e.pos.z)); l.append([d, Vector4(e.pos.x - World.to_sun.x * up * 2.3, e.pos.z - World.to_sun.z * up * 2.3, .42, 1.0)])
	for q in sim.preds:
		if q.kind != MatchSim.K.SNAKE: continue
		var b := bodies[q.id].pts; var d := q.pos.distance_squared_to(cam_pos)
		if d < 260 and b.size() == Serpent.N: for k in 5: var S := b[2 + k * 6]; l.append([d + k, Vector4(S.x, S.z, .26, .55)])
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
	var at: float = {menu = 9.0, dig = 1.2, pop = 4.0, beach = 6.5, beach2 = 14.0, gully = 14.0, open = 34.0, lava = 45.0, surf = 52.0, under = 56.0, isle = 62.0, climb = 84.0, end = 102.0, hawk = 6.0, dead = 9.0}.get(demo.shot, 8.0)
	if demo.has("t"): at = float(demo.t)
	if demo.shot != "menu":
		play(); sim = MatchSim.new(int(demo.get("seed", "5")), 1, course); me = sim.runners[0]; watch = me; sim.herd = Herd.new(me, sim, _herd_n())
		if demo.shot != "dig": me.bot = true; me.skill = 1.0; me.dig = .75
	else: sim = MatchSim.new(5, 0, course)
	RenderingServer.render_loop_enabled = false
	if demo.shot == "cine": _demo_cine(); return
	if demo.shot == "attack": _demo_attack(); return
	if demo.shot == "arrow": _demo_arrow(); return
	if demo.shot == "face": _demo_face(); return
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
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()


func _snap(i: int) -> void:
	hud.pad.queue_redraw(); world.update(cam, sim.time, 1.0); RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(demo.get("out", "user://shot.png")).replace(".png", "_%d.png" % i)); RenderingServer.render_loop_enabled = false

## Several frames of the opening shots: --shot=cine --t=.4,1.1,3
func _demo_cine() -> void:
	me.bot = false; me.st = MatchSim.S.RUN; me.dig = 1.0; g = G.CINE; since = 0; cine.start(); rate = .1; hud.bars = 1.0
	var n := 0
	for w in String(demo.get("t", "1.1")).split(","):
		while since < float(w):
			since += .02; cine.step(.02); acc += .002
			while acc >= MatchSim.DT: sim.step(); acc -= MatchSim.DT; sim.events.clear()
			fx.t = sim.time + since * .3; _draw_all(0, .02)
		await _snap(n); n += 1
	get_tree().quit()

## A contact sheet of one attack on the player: --shot=attack --kind=0 --t=<first..last offsets from the warning>
func _demo_attack() -> void:
	var kind := int(demo.get("kind", "0")); var n := 0; var t0 := -1.0; var ts := String(demo.get("t", "0,.2,.35,.5,.9,1.6")).split(",")
	while n < ts.size() and sim.time < 100:
		if kind in [2, 3, 4] and sim.time < 1.0 and me.st == MatchSim.S.RUN: me.pos = Vector3(0, 0, -(Course.ISLE_A + 13.0)); me.prev = me.pos
		if kind in [2, 3, 4]: me.hp = 1.0
		sim.step(); _events(); fx.t = sim.time; gt = sim.time; rate = 1.0; slow_t = 0
		if me.st != MatchSim.S.NEST and g != G.PLAY and g != G.DEAD: g = G.PLAY; since = 9
		if me.st == MatchSim.S.HELD: me.struggle = 0
		me.bfreeze = 0; me.bleap = false
		for q in sim.preds:
			if q.target == me and q.kind != kind and t0 < 0: q.target = null; q.st = 0 if q.kind != MatchSim.K.HAWK else 3; q.t = 2.0
			if q.target == me and q.kind == kind and q.st == (3 if kind == 0 else 1 if kind in [2, 4] else 2) and t0 < 0: t0 = sim.time
		_dread(MatchSim.DT); _camera(1.0, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if t0 > 0 and sim.time - t0 >= float(ts[n]): await _snap(n); n += 1
	get_tree().quit()

## Portrait of the hero lizard on the sand, for judging the model: --shot=face --view=0..2
func _demo_face() -> void:
	me.st = MatchSim.S.RUN; me.dig = 1.0; me.pos = Vector3(4, 0, -16); me.pos.y = course.height(4, -16); me.prev = me.pos; me.vel = Vector3(0, 0, -.5); me.yaw = 0; me.pyaw = 0; g = G.PLAY; sim.herd = null; gt = 2.0
	var v := int(demo.get("view", "0")); var o: Vector3 = [Vector3(1.0, .42, -1.35), Vector3(-1.3, .55, .1), Vector3(.35, .75, 1.7)][v]
	cam_pos = me.pos + o; cam.fov = 48; cam.look_at_from_position(cam_pos, me.pos + [Vector3(0, .22, -.45), Vector3(0, .15, 0), Vector3(0, .15, -.2)][v]); _draw_all(1.0, .03); hud.visible = false
	world.update(cam, sim.time, 1.0); RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()

## The hunter picks the player: --shot=arrow --t=<seconds relative to impact>
func _demo_arrow() -> void:
	var n := 0; var ts := String(demo.get("t", "-.9,-.15,.25,.7")).split(","); var hit := -1.0; var go := float(demo.get("at", "26"))
	while n < ts.size() and sim.time < 90:
		var h := sim.hunter
		if h.st == 0: h.t = maxf(h.t, .5) if sim.time < go else h.t
		sim.step(); _events(); fx.t = sim.time; gt = sim.time; rate = 1.0; slow_t = 0; me.safe = 3.0
		if me.st != MatchSim.S.NEST and g != G.PLAY and g != G.DEAD: g = G.PLAY; since = 9
		if h.st == 1 and hit < 0: h.target = me; hit = sim.time + h.t + MatchSim.FLY_T
		if h.st == 1 and h.t < .5: h.aim = me.pos + Vector3(2.5, 0, -11); h.aim.y = course.height(h.aim.x, h.aim.z)
		_dread(MatchSim.DT); _camera(1.0, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if hit > 0 and sim.time >= hit + float(ts[n]): await _snap(n); n += 1
	get_tree().quit()
