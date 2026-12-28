extends Node3D
## Runs the match on this device, draws it, and feeds the player's input in.

const LEN := 1.95      # iguana length in world units
enum G { MENU, DIG, PLAY, DEAD, WON, FED }

var map: GameMap
var maps: Array[GameMap] = []
var course: Ground
var sim: MatchSim
var world: World
var fx: Fx
var snd: Sound
var hud: Hud
var cam := Camera3D.new()
var risen: Crowd              # lizards that have changed sides
var iguanas: Crowd; var hawks: Crowd; var snakes: Serpent; var sharks: Crowd; var eels: Serpent; var seals: Crowd
var marks: MultiMesh
var g: int = G.MENU
var acc := 0.0
var me: MatchSim.Runner
var watch: MatchSim.Runner
var bird: MatchSim.Pred       # the hawk you are flying, when it is not a lizard you are
var lean := 0.0               # how far over it is in a turn
var beat := 0.0
var most_was := 0
var cam_yaw := 0.0
var side_yaw := 0.0          # where the camera swings to when a snake has you
var cam_pos := Vector3(0, 6, 8)
var shake := 0.0
var gt := 0.0                 # free-running clock for ambience
var stride := PackedFloat32Array()
var bodies: Array[Serpent.Body] = []
var cine := Cine.new()
var ground_h: Callable
var rig := Rig.new()
var inset := Inset.new()
var replay := Replay.new()
var film := Film.new()
var since := 0.0              # seconds in the current state
var fresh := false            # only just out of the nest
var low := 0.0                # camera down in the sand with you, 0..1
var gasp := 0.0               # how spent you are, 0..1
var dread := 0.0              # 0..1, how close the nearest hunter is
var talk := 2.0
var phys := Phys.new()
var hushed := 0.0             # how deep in a lull we are, 0..1
var shock := 0.0              # after your brother: ears gone, world slow
var flashl := OmniLight3D.new()
var half := {}                # which way each near lizard last stepped
var shade := 0.0              # a hawk's shadow sliding over you
var far := 0.0                # how far you have got this run, metres
var was_best := 0.0           # the record before this run
var jolt := {}                # held lizards: how recently each one kicked
var grip_was := {}
var tails: Array = []         # bitten off: [position, velocity, yaw, age, vary]
var pebble := 0.0
var demo := {}                # test hooks: see _demo()

func _ready() -> void:
	get_window().size_changed.connect(_fit); _fit()
	_demo_args(); Save.keep = demo.is_empty(); Save.open(); if demo: Save.role = int(demo.get("role", "1")); Save.map = "beach" if not demo.has("map") else Save.map
	if demo.has("lowgore"): Save.gore = false; Save.apply()
	hud = Hud.new(); hud.main = self; add_child(hud); rig.main = self; rig.cam = cam; inset.main = self; replay.main = self; film.main = self; add_child(film); hud.add_child(inset)
	await get_tree().process_frame
	maps = Maps.all(); _put_up(demo.get("map", Save.map))
	fx = Fx.new(); add_child(fx)
	snd = Sound.new(); add_child(snd)
	cam.fov = 70; cam.near = .06; cam.far = 1500; add_child(cam); cam.make_current()
	iguanas = _crowd("lizard", 460, {rows = 2, wave_k = 7.5, desat = .45, contrast = 1.12, tint = Vector3(.33, .33, .345), tint_b = Vector3(.60, .47, .42), grips = 1.0, rough = .62, bump = 1.0, belly = .15}, true, 26 if world.gl else 60, 3 if world.gl else 12)
	hawks = _crowd("hawk", 76, {rows = 2, nfix = 1.0, near_fade = .9, tint = Vector3(1.05, 1.02, 1.0), tint_b = Vector3(1.4, 1.32, 1.24), rough = .78, belly = .2, desat = .2}, true, 20, 3 if world.gl else 8, 2.0)
	snakes = Serpent.new(); add_child(snakes); snakes.setup("snake", 60, 4.3, {racer = 1.0, rough = .58, mid_y = .02}); snakes.clear = _clear
	eels = Serpent.new(); add_child(eels); eels.setup("eel", 26, 3.6, {contrast = 1.1, tint = Vector3(1.0, .86, .62), tint_b = Vector3(1.25, 1.1, .8), rough = .3, jaw_z = 0.0, mid_y = .06})
	sharks = _crowd("shark", 24, {still = 1.0, near_fade = 1.9, wave_k = 5.2, wave_head = .12, rough = .35, desat = .55, contrast = 1.15, tint = Vector3(.62, .72, .80), tint_b = Vector3(.82, .90, .96), bump = 0.0}, false, 8, 2 if world.gl else 5, 1.7)
	seals = _crowd("seal", 16, {rows = 2, nfix = 1.0, near_fade = 1.2, wave_k = 5.0, wave_vertical = 1.0, wave_head = .25, rough = .34, bump = 0.0, tint = Vector3(1.25, 1.2, 1.15), tint_b = Vector3(1.75, 1.6, 1.45)}, false, 6, 2 if world.gl else 5, 1.6)
	for x in [iguanas, hawks, snakes, sharks, eels, seals]: (x.mat as ShaderMaterial).set_shader_parameter("glow", .05)
	_marks()
	stride.resize(100); cine.main = self
	var pb := World.first_mesh("res://assets/rocks/namaqualand_boulder_05.glb"); var pm: StandardMaterial3D = pb.mesh.surface_get_material(0).duplicate(); pm.vertex_color_use_as_albedo = true; pm.vertex_color_is_srgb = world.linear
	flashl.light_color = Color(1.0, .62, .28); flashl.omni_range = 26.0; flashl.light_energy = 0.0; add_child(flashl)
	add_child(phys); phys.setup(ground_h, World.small_stone(), pm); gale.main = self; add_child(gale); world.props(self); _strew()
	if OS.has_feature("mobile"): Engine.max_fps = 60      # smooth without cooking the phone
	_top = .85 if OS.has_feature("web") or OS.has_feature("mobile") else 1.0; _quality(_top)
	_menu()
	if demo: _demo()

## Builds a map. Whatever was up before goes first, so only one is ever in memory.
func _put_up(id: String) -> void:
	replay.reset()
	if world: remove_child(world); world.leave(); world = null; ground_h = Callable(); phys.h = Callable(); phys.solid = null; course = null; sim = null; me = null; watch = null; bird = null; bodies.clear()
	map = maps[0]
	for m in maps: if m.id == id: map = m
	course = map.ground(); world = map.world(); add_child(world); world.build(course); ground_h = world.relief.floor_h; phys.h = ground_h; phys.solid = course; fx_wet()

## The odds and ends of this map.
var loose := Loose.new()
func _strew() -> void:
	if loose.is_inside_tree(): remove_child(loose); loose.queue_free(); loose = Loose.new()
	add_child(loose); loose.lay(self, map.litter); phys.loose = loose

## Rolls the weather for a new match.
var gale := Gale.new()
var sky_was := ""
func _sky(seed_: int) -> void:
	var k: String = demo.get("sky", "CLEAR" if demo else Weather.pick(map.skies, sky_was)); sky_was = k
	sim.weather = Weather.new(k, seed_); gale.dress(k)

func fx_wet() -> void: if fx: fx.wet = sunk

## Pick another map from the title or the end card.
func change_map(id: String) -> void:
	if map.id == id: return
	Save.map = id; Save.store(); phys.clear(); inset.stop(); cine.stop(); rig.reset(); _put_up(id); world.props(self); _strew(); _quality(_q); _menu()

## Under the sea's skin, near enough.
func sunk(P: Vector3) -> bool: return course.has_sea(P.x, -P.z) and P.y < .4 or course.deadly(P.x, P.z)

## A knock you can feel.
func thump(ms: int) -> void: if not replay.on: Input.vibrate_handheld(ms)

func _crowd(n: String, cap: int, p: Dictionary, nm := true, near := 0, hero := 0, size := 1.0) -> Crowd:
	var c := Crowd.new(); add_child(c); c.setup(n, cap, p, nm, near, hero, size); return c

func _herd_n() -> int: return 85 if world.gl else Herd.N

func _fit() -> void:
	var s := get_window().size
	if s.y <= s.x or not OS.has_feature("web"): get_window().content_scale_size = Vector2i(1180, 560)
	else: get_window().content_scale_size = Vector2i(1180, 1180 * s.y / s.x)

func _marks() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(2, 2)
	marks = MultiMesh.new(); marks.transform_format = MultiMesh.TRANSFORM_3D; marks.use_colors = true; marks.mesh = p; marks.instance_count = 96
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/mark.gdshader")
	m.render_priority = 2      # over the water, which is see-through too
	var o := MultiMeshInstance3D.new(); o.multimesh = marks; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o)

# --- Flow ---------------------------------------------------------------
func _menu() -> void:
	replay.reset(); g = G.MENU; since = 0; sim = map.rules(randi() % 9999, 0, course); _sky(randi() % 9999)
	# Drop the title screen straight into a running stampede
	for i in 30 * 9: sim.step()
	_bodies(); snd.score("menu")
	sim.events.clear(); me = null; watch = null; bird = null; cam_pos = Vector3(0, 5, -20)

var again := false            # not the first run since opening the app: half dug out already
## Everything stops where it is.
var held := false
func hold(on: bool) -> void:
	if on == held or on and not g in [G.DIG, G.PLAY]: return
	held = on; hud.reset(); AudioServer.set_bus_mute(0, on); Input.stop_joy_vibration(0)
	if me: me.input = MatchSim.Inp.new()
	if bird: bird.input = MatchSim.Inp.new()

## Back to the title, from wherever you are.
func leave() -> void:
	hold(false); film.forget(); phys.clear(); flail.clear(); tails.clear(); inset.stop(); cine.stop(); rig.reset(); hud.reset(); world.relief.holes.clear(); world.tracks.wipe(); shock = 0; dread = 0; hushed = 0; shade = 0; low = 0; gasp = 0; _menu()

## Phone calls and other apps.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and OS.has_feature("mobile") and hud and sim: hold(true)

func play() -> void:
	hold(false)
	replay.reset(); film.forget(); snd.start(); thump(20); bird = null
	if _drawn(): _hunt(); return
	sim = map.rules(randi(), 1, course); _sky(randi() % 9999); me = sim.runners[0]; watch = me; sim.herd = map.herd(me, sim, _herd_n()); rig.reset(); inset.stop(); _bodies(); snd.score(""); cine.stop(); low = 0; gasp = 0; talk = 1.0; phys.clear(); shock = 0; world.relief.holes.clear(); world.tracks.wipe(); shade = 0; hushed = 0
	far = 0; was_best = Save.top(map.id); me.novice = not Save.caught; locked.clear(); jolt.clear(); grip_was.clear(); tails.clear(); flail.clear()
	if again: me.dig = .5
	again = true
	stride.fill(0); g = G.DIG; since = 0; cam_yaw = 0; acc = 0; hud.reset()
	cam_pos = me.pos + Vector3(0, .7, 1.8)

## Which animal this match makes you. On a map everybody shares it is the luck of
## the draw, but never a lizard too many times running. A server will decide later.
func _drawn() -> bool:
	if not map.lobby: return Save.hawk and map.hawk
	var up: bool = Save.role == 2 or Save.role == 0 and (Save.run_ >= Tune.LOBBY_LIZARDS_IN_A_ROW or randf() < Tune.LOBBY_BIRD_CHANCE)
	Save.run_ = 0 if up else Save.run_ + 1; Save.store(); return up

## The same beach, from above.
func _hunt(driver: Driver = null) -> void:
	sim = map.rules(randi(), 0, course); _sky(randi() % 9999); bird = sim.fly_hawk(driver); me = null; watch = null; rig.reset(); inset.stop(); _bodies(); snd.score("chase"); cine.stop(); low = 0; gasp = 0; talk = 1.0; phys.clear(); shock = 0; shade = 0; hushed = 0; dread = 0
	world.relief.holes.clear(); world.tracks.wipe(); locked.clear(); jolt.clear(); grip_was.clear(); tails.clear(); flail.clear(); stride.fill(0); fresh = false; lean = 0; beat = 0; most_was = int(Save.top(map.id, true))
	g = G.PLAY; since = 0; acc = 0; downed = -1.0; hud.reset(); cam_pos = bird.pos + Vector3(0, 2, 5).rotated(Vector3.UP, bird.yaw); rig.steer = bird.yaw

func _process(dt: float) -> void:
	if sim == null: return
	if film.busy: hud._process(0.0); return
	if held: hud.pad.queue_redraw(); return
	dt = minf(dt, .1); since += dt
	if replay.on:
		if not replay.step(dt): replay.stop(); film.heard()
		return
	_cue()
	gt += dt; shake = maxf(0, shake - dt * 2.2)
	if me and g != G.MENU: hud.feed(me.input, rig.steer)
	if bird and g == G.PLAY: hud.fly(bird.input)
	acc += dt; var n := 0
	while acc >= MatchSim.DT and n < 4:
		sim.step(); acc -= MatchSim.DT; n += 1
		if g in [G.PLAY, G.DEAD, G.FED, G.WON] and (me or bird): replay.tape.add(sim, bird.pos if bird else me.pos)
		_events()
		if me: _locks()
	if n == 4: acc = 0
	if g == G.MENU and (sim.over or since > 48): _menu()
	if downed >= 0.0 and g == G.PLAY:
		downed += dt
		if downed > Tune.BIRD_DOWN_FOR: _fed(false)
	if g == G.DIG and me.st != MatchSim.S.NEST:
		g = G.PLAY; since = 0; me.safe = 4.0; cam_yaw = 0
		if map.opening: fresh = true; cine.start()
		else: snd.score("chase"); cam_yaw = me.yaw
		rig.steer = cam_yaw; cam_pos = me.pos + Vector3(0, 1.0, 2.6).rotated(Vector3.UP, cam_yaw)
	if since > 1.0 and g == G.PLAY: fresh = false
	cine.step(dt)
	if sim.herd: sim.herd.focus = watch if watch else me
	elif watch: sim.herd = map.herd(watch, sim, _herd_n())
	if me and g == G.PLAY: far = maxf(far, sim.goal.score(sim, me))
	fx.t = sim.time; phys.step(dt); loose.step(dt)
	for q in phys.knocks: if q[0].distance_to(cam_pos) < 22.0: fx.burst(q[0], 3, 1.6); snd.at("thud", q[0], -8, 1.1)
	flashl.light_energy = move_toward(flashl.light_energy, 0.0, dt * 60.0); world.live(dt)
	shock = maxf(0, shock - dt); shade = maxf(0, shade - dt); hushed = move_toward(hushed, 1.0 if me and me.hush > 0 else 0.0, dt * .8)
	var al := clampf(acc / MatchSim.DT, 0, 1)
	_dread(dt)
	_camera(al, dt)
	world.update(cam, sim.time, dt); gale.shade(world, dt); _draw_all(al, dt); _beds(dt); _chatter(dt); snd.follow(dt, cam); _auto(dt)
	if n: replay.tape.see(self)

## Shows how it ended, once there is enough on the tape to see it land.
func _cue() -> void:
	if replay.ran or since < Tune.REPLAY_AFTER + .1: return
	if g == G.DEAD and replay.ready_for(me.id) or g == G.FED and replay.ready_best(): film.listen(); replay.start()
	elif g >= G.DEAD: replay.ran = true

var downed := -1.0            # seconds since you were shot down
## The hunt is over, one way or the other.
func _fed(well: bool) -> void:
	g = G.FED; since = 0; hud.ended(); snd.at("win" if well else "lose", cam_pos, 0); bird.input = MatchSim.Inp.new(); Save.beat(map.id, bird.body.eaten, true)

## Marks in the sand, one diagonal pair per half stride.
func _step(i: int, P: Vector3, yaw: float, up: Vector3, phase: float, size: float) -> void:
	var s := int(phase * 2.0) % 2
	if half.get(i, -1) == s: return
	half[i] = s
	if me and i == me.id and g == G.PLAY: snd.claw(world.underfoot(P), P, -9.0 + 7.0 * clampf(Vector2(me.vel.x, me.vel.z).length() / Tune.SPRINT_SPEED, 0, 1))
	if not world.soft(P): return
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var r := Vector3(-f.z, 0, f.x) * (1.0 if s else -1.0)
	var T := world.tracks
	T.stamp("paw", P + (f * .10 - r * .105) * size, .20 * size, .20 * size, yaw - .28 * (1.0 if s else -1.0)); T.stamp("paw", P + (f * -.05 + r * .125) * size, .25 * size, .28 * size, yaw + .40 * (1.0 if s else -1.0))
	T.drag(P - f * .22 * size, P - f * .62 * size, .07 * size, .8)

func _bodies() -> void:
	bodies.clear()
	for q in sim.preds:
		var b := Serpent.Body.new(); bodies.append(b)
		if q.kind == MatchSim.K.SNAKE and q.st == 0: Serpent.coil(b, q.pos, q.yaw, snakes.L, ground_h)

func _dread(dt: float) -> void:
	var d := 0.0
	if me and g == G.PLAY:
		for q in sim.stalkers(me): d = maxf(d, 1.0 - clampf((q.pos.distance_to(me.pos) - 1.5) / 11.0, 0, .9))
		for q in sim.threats(me): d = maxf(d, 1.0 - clampf((q.pos.distance_to(me.pos) - 1.5) / 11.0, 0, .9))
		if me.st == MatchSim.S.HELD: d = 1.0
	low = lerpf(low, me.bury if me and me.st == MatchSim.S.RUN and g == G.PLAY else 0.0, 1.0 - exp(-dt * 14.0)); gasp = lerpf(gasp, smoothstep(.62, .02, me.stamina) if me else 0.0, 1.0 - exp(-dt * 4.0))
	dread = lerpf(dread, d, 1.0 - exp(-dt * (6.0 if d > dread else 1.6)))

## Someone, somewhere in the crowd, losing it. Rare enough to mean something.
func _chatter(dt: float) -> void:
	talk -= dt
	if talk > 0 or g == G.DIG or g == G.MENU: return
	talk = randf_range(5.0, 11.0)
	if hushed > .1 or shock > 0: return
	var near: Array = sim.runners.filter(func(r): return r != me and r.st in [MatchSim.S.RUN, MatchSim.S.SWIM] and r.pos.distance_squared_to(cam_pos) < 196.0)
	if near.is_empty(): return
	var r: MatchSim.Runner = near.pick_random()
	var fear := false
	for q in sim.preds: fear = fear or q.target == r and q.st in [2, 3]
	if fear: snd.say("doom" if randf() < .3 else "panic", r, r.id, 1.0)
	elif randf() < .5: snd.say(["go", "warn", "shock"].pick_random() if d_near() else "go", r, r.id, -2.0)

func d_near() -> bool: return sim.preds.any(func(q): return q.pos.distance_squared_to(cam_pos) < 400.0)

## Whoever is close to it says something, unless somebody has just spoken.
func _word(kind: String, p: Vector3, db: float, quiet: float) -> void:
	if talk > 1.5 or g == G.MENU or g == G.DIG or replay.on: return
	var who: MatchSim.Runner = null; var bd := 260.0
	for r in sim.runners:
		if r == me or not r.st in [MatchSim.S.RUN, MatchSim.S.SWIM] or r.hidden(): continue
		var d := r.pos.distance_squared_to(cam_pos) + r.pos.distance_squared_to(p) * .2; if d < bd: bd = d; who = r
	if who: talk = quiet; snd.say(kind, who, who.id, db)
## The same, after it has had time to sink in.
func _later(t: float, kind: String, p: Vector3) -> void:
	var was := sim; get_tree().create_timer(t).timeout.connect(func(): if sim == was: _word(kind, p, 2.0, 3.5))
## Your own voice, some of the time.
func _own(kind: String, db: float, chance: float) -> void:
	if g == G.PLAY and me and not replay.on and randf() < chance: snd.say(kind, me, 0, db); talk = maxf(talk, 1.6)

## Trades render resolution for frame rate, so older phones stay smooth.
var _q := 1.0
var _slow := 0.0
func _quality(q: float) -> void:
	_q = clampf(q, .5, 1.0); get_viewport().scaling_3d_scale = _q
	if world: world.sun.directional_shadow_max_distance = 48.0 if _q > .7 else 28.0

var _was := 0.0              # frame time before the last cut in resolution
var _hold := 0.0             # wait before judging again
var _top := 1.0
func _auto(dt: float) -> void:
	_slow = lerpf(_slow, dt, .05); _hold -= dt
	if since < 2 or _hold > 0: return
	if _was > 0:             # did the last cut help? If not, the graphics chip is not what is slow
		if _slow > _was * .96: _quality(_q + .1); _hold = 25.0
		else: _hold = .6
		_was = 0.0
	elif _slow > 1.0 / 54.0 and _q > .5: _was = _slow; _quality(_q - .1); _hold = 1.4
	elif _slow < 1.0 / 58.5 and _q < _top: _quality(minf(_q + .05, _top)); _hold = 6.0

func _events() -> void:
	for e in sim.events:
		var p: Vector3 = e.pos; var mine: bool = me != null and e.who == me.id; var d := p.distance_to(cam_pos)
		if d > 75 and not mine and not replay.on and not e.t in ["death", "over", "gun_aim", "gun_shot", "gun_bow", "gun_lands", "bird_dead"]: continue
		match e.t:
			"dig":
				if mine: hud.kick(); snd.at("scratch", cam_pos, 2); thump(12)
			"pop":
				if mine: _later(1.2, "go", p)
				fx.burst(p + Vector3(0, .3, 0), 16, 3.2); snd.at("pop", p, 4 if mine else -6); if mine: shake = .8; thump(60)
			"splash": fx.splash(p, 9, 2.6); snd.at("splash", p, 0 if mine else -9)
			"hiss": snd.at("hiss", p, 3 if mine else -8)
			"windup":
				snd.at("hiss", p, 6 if mine else -7, 1.25)
				if mine: thump(60)
			"hush":
				if mine: snd.gone = me.hush + 1.6; shade = 3.0
			"stalk":
				if mine: snd.at("menace", _to(p), 3, .8)
			"brother":
				if g == G.PLAY and mine:
					shock = 5.0; snd.deaf = 4.2; snd.gone = 6.5; snd.say("caught", sim.herd.pal, 2, 6.0); phys.debris(p, 34, 1.3, Color(1, .9, .75))
					var mourn := me; get_tree().create_timer(1.7).timeout.connect(func(): if me == mourn and g == G.PLAY: snd.say("grief", me, 1, 9.0))
			"screech": snd.at("screech", p if not mine else _to(p), 3 if mine else -10)
			"leap":
				if mine and randf() < .4: snd.say("effort", me, 0, -3.0)
				if d < 25: fx.burst(p, 3, 1.2, Fx.SAND if p.y > .6 else Fx.FOAM); snd.at("whoosh", p, -4 if mine else -16)
			"swoop":
				fx.burst(p, 10, 2.4, world.dust(p)); fx.feathers(p); snd.at("thud", p, -2)
				if d < 6: shake = maxf(shake, .5)
			"strike":
				fx.burst(p, 9, 2.4); snd.at("snap", p, 0 if d < 6 else -8)
				if d < 5: shake = maxf(shake, .45)
			"grab":
				snd.at("crunch", p, 4 if mine else -6); fx.burst(p + Vector3(0, .2, 0), 8, 2.0, Fx.SAND if p.y > .4 else Fx.FOAM)
				var by: MatchSim.Pred = sim.runners[e.who].held_by; var hawk: bool = e.x == MatchSim.K.HAWK
				if not mine and d < 20 and shock <= 0: _later(1.0, "shock", p)
				if hawk and bird and by == bird: thump(150); shake = maxf(shake, .7)
				if hawk and d < 45 and talk < 1.5: snd.say("taken", by if by else sim.runners[e.who], e.who, 4.0); talk = 3.5
				elif mine or d < 16 and talk < 1.5: snd.say("caught", sim.runners[e.who], e.who, 3.0); talk = 3.0
				if mine: side_yaw = cam_yaw + (1.25 if randf() < .5 else -1.25); shake = 1.0; thump(200); if not Save.caught: Save.caught = true; Save.store()
			"blast":
				var ice: bool = e.x == MatchSim.K.HAIL; var bomb: bool = e.x in [MatchSim.K.SHELL, MatchSim.K.EMBER, MatchSim.K.BOLT]; var big: bool = e.x == MatchSim.K.ARROW or bomb or ice; var wet := p.y < .5 and course.has_sea(p.x, -p.z)
				if wet: fx.splash(p, 40, 7.0)
				else: fx.mortar(p, .45 if gale.kind == "ERUPTION" else 1.0 if ice else 1.45 if big else .85, world.dust(p))      # one after another up there: you must still see
				if ice: fx.burst(p + Vector3(0, .2, 0), 16, 6.0, Color(1.0, 1.08, 1.15))
				if e.x == MatchSim.K.BOLT: gale.bolt(p)
				phys.shove(p, 7.0 if big else 3.0, 1.2 if big else .7)
				if not wet and d < 60: phys.debris(p, 24 if big else 9, 1.0 if big else .65, world.grit(p) if not ice else Color(1.8, 2.0, 2.2))
				if bomb and not wet: fx.shell(p, 1.15 if gale.kind != "ERUPTION" else .5, world.dust(p) * .8); flashl.position = p + Vector3(0, 1.6, 0); flashl.light_energy = 7.0
				if big and not wet: world.crater(p, 1.5 if bomb else .9 if ice else 1.2, .42 if not ice else .25)
				else:
					fx.feathers(p)
					if not wet: world.tracks.stamp("bowl", p, 1.9, 1.9, randf() * TAU)
				snd.at("boom", p, 5 if ice else 9 if big else 1, 1.35 if ice else .9 if big else 1.25)
				var near := clampf(1.0 - d / (34.0 if big else 15.0), 0, 1); shake = maxf(shake, near * (1.7 if big else .9))
				if near > (.72 if big else .8): snd.deaf = .9 if big else .35; thump(260 if big else 90)
			"thrown":
				flail[e.who] = true; if mine: shake = maxf(shake, 1.1); snd.at("thud", p, 6)
				if d < 22: snd.say("hurt", sim.runners[e.who], e.who, 5.0 if mine else 1.0)
			"shell":
				if g == G.PLAY and me and p.distance_to(me.pos) < 9.0: thump(60)
				snd.at("whistle", p + Vector3(0, 6, 0), 5, randf_range(.94, 1.06))
				if d < 32: _word("warn", p, 2.0, 3.0)
			"falling":
				if g == G.PLAY and me and p.distance_to(me.pos) < 6.0: thump(50)
				if e.x == MatchSim.K.BOLT: snd.at("beam", p, 5, 1.6)
				elif d < 45: snd.at("whistle", p + Vector3(0, 6, 0), -2 if e.x == MatchSim.K.HAIL else 3, randf_range(1.15, 1.4) if e.x == MatchSim.K.HAIL else .9)
			"draw":
				snd.at("draw", p if not mine else cam_pos + (p - cam_pos).limit_length(9.0), 10 if mine else 4)
				if g == G.PLAY and me and (mine or sim.hunter.aim.distance_to(me.pos) < 12.0): thump(90); glint_t = 1.0
				if g == G.PLAY: talk = 2.6; if d < 130: var near := _nearest(); if near: snd.say("panic", near, e.who + 3, 0.0)
			"loose": snd.at("loose", cam_pos + (p - cam_pos).limit_length(12.0), 6)
			"bump":
				snd.at("thud", p, -5 if mine else -16, 1.6); fx.burst(p, 3, 1.4, Fx.SAND if p.y > .5 else Fx.FOAM)
				if mine: shake = maxf(shake, .38)
			"snatch":
				snd.at("crunch", p, -2)
				if talk < 1.5: snd.say("taken", sim.herd.all[e.x], e.x, 4.0); talk = randf_range(4.0, 6.5)
			"crack": snd.at("crack", p, 6)
			"knock": snd.at("thud", p, 2, .7); fx.burst(p, 6, 2.4, Color(.34, .30, .26)); shake = maxf(shake, clampf(.5 - d * .03, 0, .5))
			"vent": snd.at("vent", p, 2)
			"charge":
				if mine: snd.at("menace", _to(p), 6, 1.3); thump(150)
			"escape":
				if bird and e.x == MatchSim.K.HAWK and d < 9.0: buzz(MatchSim.K.HAWK)
				fx.burst(p, 12, 3.0, Fx.SAND if p.y > .4 else Fx.FOAM); snd.at("whoosh", p, 3 if mine else -8); if mine: shake = .5; _own("yes" if randf() < .6 else "shock", 1.0, .7)
				elif d < 14: _word("yes", p, 1.0, 3.0)
			"bite": snd.at("crunch", p, 5 if mine else -4); fx.splash(p, 14, 3.6); fx.blood(p, 7, 1.6); if d < 9: shake = maxf(shake, .7)
			"bark":
				snd.at("bark", p, 4 if mine else -8); snd.at("splash", p, 5 if mine else -6); fx.splash(p, 26 if d < 30 else 10, 5.0)
				if mine: thump(170); shake = maxf(shake, .4)
			"surge": if mine: shake = .8; snd.at("splash", p, 5); fx.splash(p, 16, 3.4)
			"near": if mine: _own("shock", 5.0, .35); snd.at("whoosh", p, 5, .7); fx.burst(p, 6, 2.0, Fx.SAND if p.y > .4 else Fx.FOAM)
			"balk": pass
			"lost": if mine: snd.at("hiss", p, -5, .7)
			"digin": snd.at("scratch", p, 3 if mine else -8, .85); fx.burst(p, 8, 1.8); if mine: thump(35)
			"under":
				snd.at("thud", p, -8 if mine else -18, .6); if mine: thump(20)
				if d < 12: world.tracks.stamp("mound", p, 1.25, 1.75, sim.runners[e.who].yaw)
			"burst":
				snd.at("pop", p, 3 if mine else -7); fx.burst(p + Vector3(0, .2, 0), 18, 3.4); phys.debris(p, 5, .35, Color(1, .88, .7))
				if d < 12: world.tracks.stamp("body", p, 1.2, 1.6, sim.runners[e.who].yaw)
				if mine: shake = maxf(shake, .6); thump(55); snd.say("gasp", me, 0, -4.0)
			"scrape":
				if d < 14: snd.at("scratch", p, 4 if mine else -10, 1.7); fx.burst(p, 3, 1.0, Color(.36, .33, .30)); if mine: thump(15)
			"buried_hit": if mine: shake = maxf(shake, .5 + e.x * .008); snd.at("thud", cam_pos, 5, .5); thump(140)
			"spent": if mine: thump(30)
			"notice": if mine: shade = 3.0
			"shark": if mine: snd.at("menace", _to(p), 4)
			"land":
				fx.burst(p, 14 if e.x > 20 else 6, 3.0); snd.at("thud", p, 6 if mine else -4)
				if e.x > 15 and d < 20: snd.say("hurt", sim.runners[e.who], e.who, 4.0 if mine else 0.0)
				if mine: shake = .4 + e.x * .012; thump(120)
			"plunge": fx.splash(p, 26, 5.0); snd.at("splash", p, 5 if mine else -3); if mine: shake = .6
			"beneath": if mine: snd.at("menace", _to(p), 5, .7); thump(220); shake = maxf(shake, .45); fx.bubbles(p, 14)
			"rumble": if mine: shake = maxf(shake, 1.0); thump(240); snd.at("crack", p, 7, .7); snd.at("thud", cam_pos, 4, .5)
			"tail":
				snd.at("snap", p, 6 if mine else -4); snd.at("crunch", p, 5 if mine else -5, 1.3); fx.blood(p, 7, 1.8)
				if d < 30: tails.append([p + Vector3(0, .2, 0), Vector3(randf_range(-2, 2), 3.4, randf_range(-1, 2)), sim.runners[e.who].yaw, 0.0, _coat(e.who)])
				if mine: shake = 1.0; thump(260); snd.say("hurt", me, 0, 5.0)
			"leg": snd.at("snap", p, 7 if mine else -6, .7); if mine: shake = 1.2; thump(320); snd.say("hurt", me, 0, 6.0)
			"lunge": if d < 25: snd.say("effort", sim.runners[e.who], e.who, -2.0 if mine else -6.0); snd.at("scratch", p, 4 if mine else -8, 1.3); fx.burst(p, 7, 2.2); if mine: thump(80)
			"roll":
				snd.at("scratch", p, 3 if d < 5 else -9, .8); fx.burst(p, 14, 2.6); world.tracks.stamp("body", p, 1.3, 1.5, sim.runners[e.who].yaw)
				if mine or me and e.x == me.id: shake = maxf(shake, .8); thump(110)
			"roll_ok": snd.at("whoosh", p, 5 if mine else -8, .8); if mine: thump(60); _own("smirk", 1.0, .8)
			"roll_miss": snd.at("thud", p, 2 if mine else -14, .7); if mine: thump(40); _own("curse", 1.0, .6)
			"grab_extra": snd.at("crunch", p, 5); fx.burst(p, 14, 2.6); shake = maxf(shake, .8); snd.say("caught" if sim.runners[e.who].pos.y < p.y - 3.0 else "taken", sim.herd.all[e.x], e.x, 4.0); thump(120)
			"fold": snd.at("whoosh", p, 0, .8)
			"crash":
				fx.mortar(p, 1.0, world.dust(p)); fx.feathers(p); snd.at("thud", p, 6); snd.at("crunch", p, -4); if e.x == _bid(): shake = 1.2; thump(260)
			"eaten":
				snd.at("screech", p, 2 if e.x == _bid() else -8)
				if e.x == _bid() and not replay.on: thump(120); replay.ate(e.who, bird.id)
			"gun_aim":
				var you: bool = e.x == _bid(); var gb := Vector3(p.x, p.y + 9.0, p.z); snd.at("draw" if sim.guns.any(func(m): return m.st == 1 and m.bow and m.pos == p) else "pump", _to(gb, 10.0) if you else gb, 9 if you else -4)
				if you: glint_t = 1.0; buzz(MatchSim.K.ARROW)
			"gun_shot": world.muzzle(e.x); snd.at("shot", cam_pos + (p - cam_pos).limit_length(16.0), 7)
			"gun_bow": snd.at("loose", cam_pos + (p - cam_pos).limit_length(12.0), 4)
			"gun_lands":
				if not sim.guns[e.x].bow: for k in 14: fx.puff(p + fx.rnd(1.6) - Vector3(0, .8, 0), fx.rnd(1.4), Color(.33, .31, .29) * randf_range(.7, 1.3), randf_range(.5, 1.1), randf_range(.8, 1.7), -.3, 1.7, 0)
				if d < 14: snd.at("whoosh", p, 6, 1.7); shake = maxf(shake, .5)
			"winged":
				for k in 4: fx.feathers(p)
				fx.blood(p, 10, 2.4); snd.at("thud", p, 6 if e.x == _bid() else -2, 1.3); snd.at("screech", p, 4 if e.x == _bid() else -4, 1.35)
				if e.x == _bid(): shake = 1.3; thump(300)
			"bird_dead":
				for k in 6: fx.feathers(p)
				if e.x == _bid(): downed = 0.0; thump(420); snd.score("")
			"bird_lands":
				if sunk(p): fx.splash(p, 30, 5.0); snd.at("splash", p, 3)
				else: fx.burst(p, 16, 3.0, world.dust(p)); snd.at("thud", p, 5); world.tracks.stamp("body", p, 1.6, 1.9, randf() * TAU)
				fx.feathers(p); if e.x == _bid(): shake = 1.0; thump(200)
			"bird_in":
				fx.splash(p, 46 if d < 40 else 16, 7.0); snd.at("splash", p, 7 if e.x == _bid() else -2); fx.bubbles(p - Vector3(0, 1, 0), 22)
				if e.x == _bid(): shake = .8; thump(120)
			"bird_up": fx.splash(p, 20, 3.6); snd.at("splash", p, 2 if e.x == _bid() else -6, 1.2)
			"bird_off": fx.splash(p, 22, 4.0); snd.at("whoosh", p, 3 if e.x == _bid() else -8, .9)
			"sea_bird":
				var it: MatchSim.Pred = null
				for q in sim.preds: if q.fowl and q.fowl.id == e.x: it = q
				if it and it.kind == MatchSim.K.SEALION: fx.splash(p, 26, 5.0); snd.at("bark", _to(p) if e.x == _bid() else p, 5 if e.x == _bid() else -8)
				elif e.x == _bid(): snd.at("menace", _to(p), 6)
				if it and e.x == _bid(): buzz(it.kind)
			"sea_rush": if e.x == _bid(): snd.at("menace", _to(p), 7, 1.3); thump(200)
			"over":
				if bird and g == G.PLAY:
					_fed(bird.st != 10)
				elif me and (g == G.PLAY or g == G.DEAD): _over()
			"finish":
				if mine:
					g = G.WON; since = 0; far = sim.goal.score(sim, me); _ended(); snd.at("win", cam_pos, 2); snd.say("yes", me, 0, 4.0); thump(300); hud.ended()
			"death":
				if e.x in KILLS and (d < 34 or mine): snd.at("kill_" + KILLS[e.x], p if not mine else _to(p, 3.0), 9 if mine else 1)
				if d < 40: fx.blood(p + Vector3(0, .2, 0), 5, 1.4)
				if not mine and e.x in [MatchSim.K.SHELL, MatchSim.K.ARROW, MatchSim.K.BOULDER, MatchSim.K.HAIL, MatchSim.K.BOLT, MatchSim.K.EMBER] and d < 24: _later(.9, "grief" if randf() < .4 else "shock", p)
				if mine and sim.mortal: g = G.DEAD; since = 0; far = maxf(far, sim.goal.score(sim, me)); _ended(); thump(350); snd.at("lose", cam_pos, 0); hud.ended()
			"back": phys.gone.erase(tag(sim.runners[e.who])); phys.rags.erase(tag(sim.runners[e.who])); if mine: rig.steer = me.yaw; cam_pos = me.pos + Vector3(0, 2, 0)
		world.event(e, mine, d)
	sim.events.clear()

var glint_t := 0.0
func _bid() -> int: return bird.id if bird else -9      # which of the hunters is you
func _ended() -> void: Save.beat(map.id, far)

## The match ran out with you still in it.
func _over() -> void:
	if g != G.PLAY: return
	g = G.WON; since = 0; far = maxf(far, sim.goal.score(sim, me)); _ended(); snd.at("win" if sim.goal.won(sim, me) else "lose", cam_pos, 2); thump(300); hud.ended()

## One tap against whatever has hold of you: a kick you can feel.
func tapped() -> void: jolt[me.id] = 1.0; shake = maxf(shake, .42); thump(18); snd.at("scratch", me.pos, -1, 1.5)

const KILLS := {MatchSim.K.HAIL: "boulder", MatchSim.K.BOLT: "arrow", MatchSim.K.EMBER: "arrow", MatchSim.K.LAVA: "boulder", MatchSim.K.HAWK: "hawk", MatchSim.K.SNAKE: "snake", MatchSim.K.SHARK: "shark", MatchSim.K.EEL: "eel", MatchSim.K.SEALION: "sealion", MatchSim.K.ARROW: "arrow", MatchSim.K.BOULDER: "boulder", MatchSim.K.CAT: "snake", MatchSim.K.FOOT: "boulder", MatchSim.K.CART: "boulder"}
## Each hunter knocks in its own pattern: buzz, gap, buzz... in milliseconds.
const KNOCKS := {MatchSim.K.ARROW: [40, 60, 90], MatchSim.K.HAWK: [45, 70, 45, 70, 45], MatchSim.K.SNAKE: [320], MatchSim.K.SHARK: [140, 260, 140], MatchSim.K.EEL: [60, 50, 60], MatchSim.K.SEALION: [220, 90, 90], MatchSim.K.CAT: [90, 60, 200]}
func buzz(kind: int) -> void:
	var a: Array = KNOCKS[kind]; var at := 0.0
	for i in range(0, a.size(), 2):
		if at == 0.0: thump(a[i])
		else: var ms: int = a[i]; get_tree().create_timer(at).timeout.connect(func(): thump(ms))
		at += (a[i] + (a[i + 1] if i + 1 < a.size() else 0)) * .001

## Something has just locked on to you. Felt, and in the water seen through its eyes.
var locked := {}
func _locks() -> void:
	for q in sim.preds:
		var on := q.target == me and me != null and sim.hunting(q) >= 2
		if on and not locked.has(q.id):
			locked[q.id] = true
			if g == G.PLAY: buzz(q.kind); if q.kind in [MatchSim.K.SHARK, MatchSim.K.SEALION]: inset.show_from(q)
		elif not on: locked.erase(q.id)

## Same direction, but near enough to hear properly.
func _to(p: Vector3, far_ := 7.0) -> Vector3: return cam_pos + (p - cam_pos).limit_length(far_)

func _pred(kind: int) -> MatchSim.Pred:
	for q in sim.preds: if q.kind == kind and q.target == watch: return q
	return null

func _nearest() -> Object:
	var b: Object = me; var bd := 1e9
	if sim.herd:
		for x in sim.herd.all: var d: float = x.pos.distance_squared_to(cam_pos); if d < bd and x.st == 0: bd = d; b = x
	elif me == null: for r in sim.runners: var l: float = r.pos.distance_squared_to(cam_pos); if l < bd and r.st == MatchSim.S.RUN: bd = l; b = r
	return b

var heard := {}
func _beds(_dt: float) -> void:
	var u := world.under_k; var v := {crowd = 0.0, riot = 0.0, surf = 0.0, wind = .22, gulls = 0.0, scurry = .3}; v.merge(world.beds(cam_pos), true)
	var play_ := g == G.PLAY
	for n in ["crowd", "riot"]: heard[n] = lerpf(heard.get(n, 0.0), v[n], .03); snd.bed(n, heard[n] * (1.0 - u))
	snd.bed("surf", v.surf * (1.0 - u * .8)); snd.bed("under", maxf(u * .9, low * .35)); var sky: Array = gale.beds(sim.weather); snd.bed("rain", sky[0] * (1.0 - u * .85)); snd.bed("wind", (v.wind + hushed * .25 + sky[1]) * (1.0 - u)); snd.bed("gulls", v.gulls * (1.0 - u) * (1.0 - hushed) if g != G.DIG else .03)
	var lock := 0.0
	if me and play_:
		for q in sim.threats(me): if sim.hunting(q) >= 2: lock = 1.0
		for q in sim.stalkers(me): if q.pos.distance_to(me.pos) < 11.0: lock = 1.0
		if sim.hunter.st == 1 and sim.hunter.aim.distance_to(me.pos) < 12.0 or me.st == MatchSim.S.HELD: lock = 1.0
	if bird and play_ and (bird.st == 4 and bird.target and bird.target.st == MatchSim.S.HELD or sim.bird_foes(bird)): lock = 1.0      # will it hold? Will it miss?
	snd.bed("pulse", maxf(maxf(snd.lock * Tune.HEARTBEAT_LEVEL, hushed * .6), .9 * float(shock > 0)) if play_ else 0.0); snd.pitch("pulse", 1.0 + dread * .45)
	# How spent you are, and nothing else
	snd.bed("breath", clampf(.05 + gasp * 1.05, 0, 1.0) * (1.0 - u) if play_ else 0.0); snd.pitch("breath", .92 + gasp * .40)
	snd.mood(1.0 if play_ else .75, maxf(u, maxf(low, world.muffled())), maxf(lock, world.mood() if play_ else 0.0)); snd.hunt(_hunters())
	if bird:
		var h := bird.pos.y - HawkBody.floor_at(sim, bird.pos.x, bird.pos.z); snd.bed("wind", (.16 + .75 * smoothstep(10.0, 26.0, bird.vel.length())) * (1.0 - u)); snd.bed("scurry", v.scurry * smoothstep(16.0, 2.0, h)); snd.bed("breath", 0.0); return
	snd.bed("scurry", (v.scurry * (1.0 - hushed * .75)) if g != G.DIG else .05)

## The hunters worth hearing: any that want you first, then the nearest.
func _hunters() -> Array:
	var o := []
	if g == G.DIG: return o
	for q in sim.preds:
		var d := q.pos.distance_to(cam_pos)
		if d > Tune.HUNTER_HEARD or q.kind == MatchSim.K.EEL and q.st == 0: continue
		if q == bird:                          # your own wings, when they are working
			if q.body.flapping: o.append([q.id, q.kind, 1, q.pos, false, -99.0])
			continue
		var s := sim.hunting(q); var you: bool = me != null and q.target == me and s > 0
		if s == 0 and d > (24.0 if q.kind == MatchSim.K.HAWK else 13.0): continue
		o.append([q.id, q.kind, s, _to(q.pos, 16.0) if you else q.pos, you, d - s * 8.0 - (60.0 if you else 0.0)])
	if me: for q in sim.stalkers(me): var d := q.pos.distance_to(cam_pos); o.append([2000 + q.id, MatchSim.K.RISEN, 2, q.pos, true, d - 40.0])
	for i in sim.boulders.size():
		var b := sim.boulders[i]
		if b.path.is_empty(): continue
		var P := b.pos if b.live else b.gpos; var d := P.distance_to(cam_pos)
		if d < Tune.HUNTER_HEARD: o.append([1000 + i, MatchSim.K.BOULDER, 2, P, d < 12.0, d - 20.0])
	o.sort_custom(func(a, b): return a[5] < b[5]); return o.slice(0, Tune.HUNTER_VOICES)

# --- Camera -------------------------------------------------------------
func _lead() -> MatchSim.Runner:
	if watch and watch.st != MatchSim.S.DEAD and watch.st != MatchSim.S.DONE: return watch
	var b: MatchSim.Runner = null; var bs := 1e9; var ref := watch.pos.z if watch else -9999.0
	for r in sim.runners:
		if r.st in [MatchSim.S.RUN, MatchSim.S.SWIM]:
			var s := absf(r.pos.z - ref) + absf(r.pos.x) * .3
			if s < bs: bs = s; b = r
	return b

var _sd := 0.0
const STRIDE := .43            # cycles a metre: what keeps a planted foot planted
const SINK := .022             # claws bite into the sand
func _camera(al: float, dt: float) -> void:
	if bird: rig.fly(bird, al, dt); return
	rig.update(al, dt); inset.step(dt, me)
	if rig.owner and Engine.get_process_frames() % 4 == 0: rig.fits = _in_view(rig.owner.pos, 1.02)

func _in_view(p: Vector3, k := 1.0) -> bool:
	if cam.is_position_behind(p): return false
	var s := get_viewport().get_visible_rect().size; var q := cam.unproject_position(p) / s * 2.0 - Vector2.ONE
	return absf(q.x) < k and absf(q.y) < k

# --- Drawing ------------------------------------------------------------
static func along(yaw: float, up: Vector3, s: float) -> Basis:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); f = (f - up * f.dot(up)).normalized()
	return Basis(f.cross(up), up, -f).scaled(Vector3.ONE * s)

## Could a body of radius r at P be on screen? Near ones always count where shadow maps are drawn.
var _fwd := Vector3.FORWARD
var _cone := 0.0
func _seen(P: Vector3, r: float) -> bool:
	var to := P - cam.position; var d := to.length()
	return d < r * 1.3 or to.dot(_fwd) + r * 1.4 > d * _cone or d < 16.0 and not world.gl

func _draw_all(al: float, dt: float) -> void:
	var c := cam_pos
	var vs := get_viewport().get_visible_rect().size; _fwd = -cam.global_basis.z; _cone = cos(minf(atan(tan(deg_to_rad(cam.fov) * .5) * sqrt(1.0 + pow(vs.x / maxf(vs.y, 1), 2.0))) + .06, 1.55))
	var sd := dt; _sd = sd
	iguanas.begin(); hawks.begin(); snakes.begin(); sharks.begin(); eels.begin(); seals.begin()
	if risen: risen.begin()
	for r in sim.runners:
		if r.st == MatchSim.S.NEST: continue
		var P := r.prev.lerp(r.pos, al); var yaw := lerp_angle(r.pyaw, r.yaw, al)
		var d := P.distance_to(c)
		iguanas.lit = sim.pips(r)
		if d > 130 or r.st in [MatchSim.S.RUN, MatchSim.S.SWIM, MatchSim.S.DONE] and not _seen(P, 1.6): continue
		var spd := Vector2(r.vel.x, r.vel.z).length()
		var up := Vector3.UP; var fr := 0.0; var wa := 0.0; var wp := 0.0; var sway := 0.0
		var i := r.id
		if r.below >= 0 and r.st == MatchSim.S.RUN:       # down a burrow
			var b := course.cave(r.below); var q := b.local(P); if r == watch and rig.head: continue
			if spd > .5: stride[i] = fposmod(stride[i] + spd * dt * STRIDE * (1.0 if r.vel.dot(Vector3(-sin(yaw), 0, -cos(yaw))) > 0 else -1.0), 1.0)
			iguanas.put(Transform3D(along(yaw, b.up(q.x), _size(i)), P), Color(stride[i] * 24.0 if spd > .5 else 25.0 + fmod(gt * 6.0 + i, 9.9), .045 if spd > .5 else 0.0, stride[i] * TAU, _coat(i)), d, 1.0 + _hurt(r)); continue
		if r.st == MatchSim.S.RUN and world.poses(r, P, yaw, d, dt): continue
		if r.st == MatchSim.S.RUN and r.bury > 0:
			if r.hidden(): continue                    # the mound marks the spot
			var N := course.normal(P.x, P.z); var size := LEN * (.92 + fmod(i * .381, .98) * .18); if d < 22.0: P.y = world.relief.stand(P, yaw, size)[0]
			if d < 30 and randf() < dt * 34.0: fx.kick(P + fx.rnd(.4) * Vector3(1, 0, 1), fx.rnd(1.4))
			iguanas.put(Transform3D(along(yaw + sin(gt * 21.0 + i) * .16, N, size), P - N * (.36 * r.bury)), Color(fposmod(gt * 3.2, 1.0) * 24.0, .11, gt * 24.0, _coat(i)), d, 1.0 + _hurt(r)); continue
		if r.st == MatchSim.S.HELD:
			if r.struggle > grip_was.get(i, 0.0) + .03: jolt[i] = 1.0
			grip_was[i] = r.struggle; jolt[i] = maxf(0.0, jolt.get(i, 0.0) - dt * 6.0)
		if r.st == MatchSim.S.DEAD:
			if r.held_by and _held(r, al, _coat(i), _size(i), d): continue
			if r.held_by and r.killer != MatchSim.K.SNAKE or sunk(P): continue      # carried off, or gone under
			var thrown := r.killer in [MatchSim.K.ARROW, MatchSim.K.BOULDER, MatchSim.K.SHELL, MatchSim.K.CART, MatchSim.K.HAIL, MatchSim.K.BOLT, MatchSim.K.EMBER]; var fling := Vector3.ZERO
			if thrown and not phys.rags.has(i) and not phys.gone.has(i):      # away from whatever hit it, and up
				var from := sim.culprit(r.killer, r); fling = P - from if from != Vector3.INF else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)); fling.y = 0
				fling = fling.normalized().rotated(Vector3.UP, randf_range(-.4, .4)) * randf_range(4.0, 7.0) + Vector3(0, randf_range(6.5, 9.5), 0)
			_limp(r, P, yaw, r.vel + fling, _coat(i), _hurt(r)); continue
		if r.st == MatchSim.S.SWIM:
			stride[i] += dt * (5.0 + spd * .9)
			fr = 5.0; wa = .13; wp = stride[i] + i
			var vy := clampf(r.vel.y * .12, -.6, .6); up = Vector3(sin(yaw) * vy, 1, cos(yaw) * vy).normalized()
			if d < 26 and not r.under and randf() < dt * 9: fx.puff(P + Vector3(0, .05, 0), fx.rnd(.6) + Vector3(0, .5, 0), Fx.FOAM, .22, .7, 2.0, 1.8, 0)
			elif r.under and d < 16 and randf() < dt * 7: fx.bubbles(P, 1)
		elif r.st == MatchSim.S.HELD:
			fr = 36.0 + fmod(gt * 22.0 + i, 13.0); wa = .10; wp = gt * 26.0
			up = Vector3(sin(gt * 13 + i) * .8, 1, cos(gt * 11 + i) * .5).normalized()
			if d < 25 and randf() < dt * 14: fx.kick(P, fx.rnd(1))
		elif spd > .6:
			stride[i] = fposmod(stride[i] + spd * dt * STRIDE, 1.0)
			fr = stride[i] * 24.0; wa = .045; wp = stride[i] * TAU
			var slack := smoothstep(.55, .05, r.stamina) if d < 40 else 0.0      # spent: it rolls, weaves and hangs its head
			if r.leg:                                  # three good legs: it drops on every other step
				var k := maxf(0.0, sin(wp)); sway += r.leg * (.10 + .20 * k); P.y -= .03 * k; yaw += sin(wp) * .07; wa += .03
			if slack > 0: wa += .05 * slack; yaw += sin(wp) * .13 * slack; sway += sin(wp + .7) * .16 * slack
			if r.noise > Tune.NOISE_RUN + .05 and r.leap <= 0 and d < 45 and world.soft(P) and randf() < dt * 26.0:      # a sprint throws up a plume
				var bk := Vector3(sin(yaw), 0, cos(yaw)); fx.puff(P + bk * .5 + Vector3(0, .08, 0), bk * 2.4 + fx.rnd(1.2) + Vector3(0, 1.7, 0), Fx.SAND * randf_range(.85, 1.25), randf_range(.28, .50), randf_range(.7, 1.2), 1.6, 2.6, 0); fx.kick(P, bk * 1.6)
			if r.leap <= 0:
				up = course.normal(P.x, P.z)
				if d < 30 and randf() < dt * spd * .85: fx.kick(P, Vector3(sin(yaw), 0, cos(yaw))) if not course.has_sea(P.x, -P.z) or P.y > .5 else fx.splash(P, 1, 1.2)
			else: up = Vector3(sin(yaw) * r.vel.y * .10, 1, cos(yaw) * r.vel.y * .10).normalized()
		else:
			fr = 25.0 + fmod(gt * 6.0 + i, 9.9); up = course.normal(P.x, P.z)
		var v := _coat(i); var size := _size(i) * r.size
		if r.side == 1 and risen == null:      # dead, dark, and lit from inside
			risen = _crowd("lizard", 24, {rows = 2, wave_k = 7.5, desat = .9, contrast = 1.5, tint = Vector3(.20, .62, .38), tint_b = Vector3(.55, 1.5, .85), rough = .5, bump = 1.4, belly = .3}, true, 10, 3 if world.gl else 8, 1.6); risen.begin()
			for m in risen.mats: m.set_shader_parameter("glow", .55)
		if r.held_by and r.st == MatchSim.S.HELD and _held(r, al, v, size, d): phys.rags.erase(i); flail.erase(i); continue
		if (r.drop > 0 or flail.has(i) or phys.rags.has(i)) and _flails(r, P, yaw, r.drop > 0 or flail.has(i) and r.stun > .28, r.st == MatchSim.S.SWIM, v, size, d, _hurt(r)): continue
		if r.roll_t > 0 or r.rolled_by:            # on its back with someone held over it, or being held there
			var gy: float = ground_h.call(P.x, P.z); var by := r if r.roll_t > 0 else r.rolled_by; var u := smoothstep(0.0, 1.0, by.roll_t / Tune.ROLL_SECONDS); var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
			var tip := Vector3.UP.rotated(fwd, PI * u * .96) if r.roll_t > 0 else Vector3.UP.rotated(fwd, sin(u * PI) * 1.2 + sin(gt * 17.0) * .16)
			P.y = gy + (.30 * u if r.roll_t > 0 else .24 * u + sin(u * PI) * .30)
			if d < 25 and randf() < dt * 20.0: fx.kick(P, fx.rnd(1.2))
			iguanas.put(Transform3D(along(yaw, tip, size), P), Color(36.0 + fmod(gt * 20.0 + i, 13.0), .05, gt * 20.0, v), d, 1.0 + _hurt(r)); continue
		if r.lunge_t > 0: up = (up + Vector3(sin(yaw), 0, cos(yaw)) * .35).normalized(); wa += .04       # head up, coming at someone
		if r.st == MatchSim.S.RUN or r.st == MatchSim.S.DONE:
			var air := P.y - course.height(P.x, P.z)
			if d < 22.0:
				var q := world.relief.stand(P, yaw, size); P.y = q[0] + maxf(0.0, air) - SINK
				if air < .10: up = (q[1] + Vector3(cos(yaw), 0, -sin(yaw)) * sway).normalized(); if d < 9.0 and spd > .6: _step(i, P, yaw, up, stride[i], size)
		(iguanas if r.side == 0 else risen).put(Transform3D(along(yaw, up, size), P), Color(fr, wa, wp, v), d, 1.0 + _hurt(r))
	iguanas.lit = -1
	for b in phys.laid:
		var d: float = b[0].origin.distance_to(c)
		if d < 80.0 and _seen(b[0].origin, 1.6): iguanas.put(b[0], Color(36.0 + b[5], b[1], b[2], b[3]), d + 2.0, 1.0 + b[4])
	for t in tails:                          # still twitching for a while
		t[3] += dt; var gy: float = ground_h.call(t[0].x, t[0].z); if gy < 0 and course.has_sea(t[0].x, -t[0].z): continue
		if t[0].y > gy - .06 or t[1].y > 0: t[1].y -= 16.0 * dt; t[0] += t[1] * dt; t[2] += dt * 5.0
		else: t[0].y = gy - .07
		var B := along(t[2], course.normal(t[0].x, t[0].z), LEN); iguanas.put(Transform3D(B, t[0] - B * Vector3(0, 0, .30)), Color(5.0, .10 * maxf(0.0, 1.0 - t[3] / 7.0), gt * 16.0, t[4]), t[0].distance_to(c), 65.0)
	var mk := 0
	for q in sim.preds:
		var P := q.prev.lerp(q.pos, al); var yaw := lerp_angle(q.pyaw, q.yaw, al); var d := P.distance_to(c)
		if d > 150: continue
		if q.kind != MatchSim.K.SNAKE and q.kind != MatchSim.K.EEL and q.st != 2 and not _seen(P, 6.0): continue
		var v := fmod(q.id * .287, .98)
		match q.kind:
			MatchSim.K.SNAKE:
				if d < 75: _snake(q, bodies[q.id], P, yaw, v, d, sd)
			MatchSim.K.HAWK when q.body: mk = _draw_bird(q, P, yaw, v, d, dt, mk)
			MatchSim.K.HAWK:
				var fr := wing(gt * 1.35 + q.id * .31, q.id, .92 if q.st == 0 else 0.0); var up := Vector3.UP; var bank := Vector3.ZERO
				var pitch := clampf(-q.vel.y * .055, -.7, 1.0)
				if q.st == 2: fr = 18.0 + .98 * smoothstep(.34, .06, q.t)      # stoop, then wings flung open and talons out
				elif q.st == 3: fr = 20.0 + fmod(gt * 26.0 + q.id * 5, 16.0)
				if q.st == 0: bank = (q.home - P) * Vector3(1, 0, 1) * .035      # leans into its circle
				up = (Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch) + bank).normalized()
				var hs := 2.25
				if q.st == 4 and q.extra: hs = Grip.HAWK * LEN; fr = 20.0 + fmod(gt * 26.0 + q.id * 5, 16.0)
				elif q.st == 4 and q.target: hs = Grip.HAWK * _size(q.target.id); fr = 19.0 + q.target.held_t / .12 if q.target.held_t < .12 else 20.0 + fmod(gt * 26.0 + q.id * 5, 16.0)
				hawks.put(Transform3D(along(yaw, up, hs), P), Color(fr, 0, 0, v), d)
				if q.st == 2 and mk < 30:
					var u := 1.0 - q.t / Tune.HAWK_STOOP; var s := lerpf(2.4, 1.0, u); var A := q.aim; A.y = maxf(course.height(A.x, A.z), 0.0) + .22
					var n := course.normal(A.x, A.z); var b := along(yaw, n, s)
					marks.set_instance_transform(mk, Transform3D(b, A)); marks.set_instance_color(mk, Color(1.0 if q.target == me and me else 0.0, 0, 0, .35 + u * .65)); mk += 1
			MatchSim.K.SHARK:
				sharks.put(Transform3D(along(yaw, Vector3(0, 1, 0), 5.0), P), Color(0, [.055, .06, .085, .085, .12, .075][SEA[q.st]], sim.time * [5.0, 7.0, 13.0, 13.0, 17.0, 10.0][SEA[q.st]] + q.id * 3, v), d)
				if q.st == 5 and q.target and mk < 40 and cam_pos.y > course.sea(cam_pos.x, cam_pos.z, sim.time) + .15:      # the shape beneath you
					var u := sin(PI * clampf(1.0 - q.t / Tune.SHARK_UNDER, 0, 1)); var fw := Vector3(-sin(yaw), 0, -cos(yaw))
					for w in [[1.5, .9, 1.3], [.6, 1.5, 1.5], [.5, 3.0, .7], [-.5, 1.3, 1.5], [-1.5, .8, 1.3], [-2.4, 1.3, .6]]:      # snout, body, fins, body, stem, tail: laid over the waves
						var W: Vector3 = P + fw * w[0]; W.y = course.sea(W.x, W.z, sim.time) + .16; var B := along(yaw, Vector3.UP, 1.0); B.x *= w[1]; B.z *= w[2]
						marks.set_instance_transform(mk, Transform3D(B, W)); marks.set_instance_color(mk, Color(0, 0, 0, .3 + .75 * u)); mk += 1
			MatchSim.K.EEL:
				if d < 16 and randf() < dt * (3.0 if q.st == 0 else 24.0): fx.bubbles(P, 1 if q.st == 0 else 3)      # its breath gives the hole away
				if d < 60 and _seen(P, 6.0): _eel(q, bodies[q.id], P, yaw, v, d, sd)
			MatchSim.K.SEALION:
				if q.st in [5, 7] and d < 45 and randf() < dt * 14.0:      # thrashing the surface white before it comes
					var W := Vector3(P.x, course.sea(P.x, P.z, sim.time) + .1, P.z) + fx.rnd(.7) * Vector3(1, 0, 1); fx.splash(W, 10, 6.5)
					for k in 2: fx.puff(W, Vector3(randf_range(-1.5, 1.5), 4.5, randf_range(-1.5, 1.5)), Fx.FOAM, .9, .9, 5.0, 2.2, 0)
				var pz := clampf(q.vel.y * .10, -.6, .6)
				seals.put(Transform3D(along(yaw, Vector3(sin(yaw) * pz, 1, cos(yaw) * pz).normalized(), 3.6), P), Color(fmod(gt * (9.0 if q.st == 0 else 21.0) + q.id * 3, 16.0), .022, gt * (3.5 if q.st == 0 else 8.2) + q.id, v), d)
	mk = _draw_herd(al, mk)
	if shade > 0 and me and mk < 46:        # one long pass of something overhead
		var u := 1.0 - shade / 3.0; var A := me.pos + Vector3(lerpf(9, -9, u), 0, lerpf(5, -9, u)); A.y = course.height(A.x, A.z) + .24
		marks.set_instance_transform(mk, Transform3D(along(.9, course.normal(A.x, A.z), 4.2), A)); marks.set_instance_color(mk, Color(0, 0, 0, .8)); mk += 1
	for q in sim.preds:                      # and one that is choosing you
		if q.kind == MatchSim.K.HAWK and q.st in [1, 5] and q.target == me and me and mk < 46:
			var a := gt * 2.3; var R := .6 + 2.2 * clampf((q.t + (Tune.HAWK_LOCK if q.st == 1 else 0.0)) / (Tune.HAWK_LOCK + Tune.HAWK_NOTICE), 0, 1); var A := me.pos + Vector3(cos(a) * R, 0, sin(a) * R - 1.0); A.y = course.height(A.x, A.z) + .24
			marks.set_instance_transform(mk, Transform3D(along(-a, course.normal(A.x, A.z), 2.6), A)); marks.set_instance_color(mk, Color(0, 0, 0, .75)); mk += 1
	if sim.herd: for s in sim.herd.shells:
		if s.t < 0 or mk > 45: continue
		var u := s.t / Herd.FALL; marks.set_instance_transform(mk, Transform3D(along(0, course.normal(s.at.x, s.at.z), lerpf(6.0, 2.6, u)), s.at + Vector3(0, .3, 0))); marks.set_instance_color(mk, Color(0, 0, 0, .15 + .85 * u)); mk += 1
		var F := s.at + Vector3(2.0, 34.0, -9.0) * (1.0 - u); if u > .3: fx.puff(F, Vector3(0, -14, 0), Color(.12, .11, .10), .34, .25, 0, .8, 0)
	mk = world.draw(sim, al, sd, mk)
	marks.visible_instance_count = mk
	if world.close and world.soft(c) and randf() < dt * 9.0: fx.haze(c, -cam.global_basis.z)
	mk = gale.draw(sim, sd, mk); marks.visible_instance_count = mk; loose.draw()
	cine.draw(sd)
	# Seabirds far off and high up, clear of the ones that hunt
	for i in 14:
		var a := gt * (.10 + .02 * (i % 5)) + i * 1.7; var R := 60.0 + (i * 13) % 60
		var P := Vector3(c.x + cos(a) * R, 46.0 + (i * 7) % 19 + sin(gt * .5 + i) * 2, minf(c.z, 0) - 130.0 + sin(a) * R)
		if _seen(P, 4.0): hawks.put(Transform3D(along(-a + PI, Vector3(cos(a) * -.35, 1, sin(a) * -.35).normalized(), 2.0), P), Color(wing(gt * 1.1 + i * .37, i, .7), 0, 0, fmod(i * .3, .98)), 99.0)
	for x in [iguanas, hawks, snakes, sharks, eels, seals]: x.end()
	if risen: risen.end()
	if world.gl: _shadows(al)

const SEA := [0, 1, 2, 3, 4, 5, 0, 1, 2, 4]      # after a bird it moves as it does after a lizard
## A hawk somebody flies, its shadow, where a dive is headed and, if it is yours, sand somebody has gone under.
func _draw_bird(q: MatchSim.Pred, P: Vector3, yaw: float, v: float, d: float, dt: float, mk: int) -> int:
	var b: HawkBody = q.body; var hs := 2.25; var fr := 17.0; var tired := smoothstep(.45, 0.0, b.stamina)
	var own := q == bird or replay.on and replay.by == q.id and replay.kind == MatchSim.K.HAWK
	if b.gone: return mk
	if not own: return _draw_rival(q, P, yaw, v, d, mk)
	lean = lerpf(lean, clampf(q.input.move.x, -1, 1) if q.st in [0, 2] and (g == G.PLAY or replay.on) else 0.0, 1.0 - exp(-dt * 5.0))
	beat += dt * (0.0 if not b.flapping else lerpf(2.7, 1.5, tired)); var pitch := clampf(-q.vel.y * .055, -.7, 1.0); var bank := Vector3(cos(yaw), 0, -sin(yaw)) * lean * .75
	if q.st in [6, 7, 10]: var w := _wet_or_dead(q, yaw); fr = w[0]; hawks.put(Transform3D(w[1].scaled_local(Vector3.ONE * hs), P), Color(fr, 0, 0, v), d); return mk
	elif q.st == 8: fr = 20.0 + fmod(gt * 11.0, 16.0) if fmod(gt, 1.1) < .55 else 17.0; pitch = .25 * sin(gt * 9.0); yaw += sin(gt * 5.0) * .25      # picking itself up
	elif q.st == 4 and q.target:
		hs = Grip.HAWK * _size(q.target.id); bank *= .3; fr = 19.0 + q.target.held_t / .12 if q.target.held_t < .12 else 20.0 + fmod((gt * lerpf(26.0, 15.0, tired)) if b.flapping else gt * 7.0, 16.0)
	elif q.st == 2:
		var h := P.y - HawkBody.floor_at(sim, P.x, P.z); fr = 18.0 + .98 * smoothstep(6.5, 1.5, h)
	elif b.flapping: fr = fmod(beat, 1.0) * 16.0; bank += Vector3(sin(gt * 9.0), 0, 0) * .16 * tired      # ragged when it is nearly spent
	hawks.put(Transform3D(along(yaw, (Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch) + bank).normalized(), hs), P), Color(fr, 0, 0, v), d)
	if q.st != 8:
		var A := HawkBody.shadow(sim, P); A.y += .24; var h := P.y - A.y; var n := course.normal(A.x, A.z) if not course.has_sea(A.x, -A.z) else Vector3.UP
		marks.set_instance_transform(mk, Transform3D(along(yaw, n, 2.6 + h * .03), A)); marks.set_instance_color(mk, Color(0, 0, 0, .85)); mk += 1
	if q.st == 2:
		var A := P; var f := q.vel.normalized()
		for i in 44:
			A += f; if A.y < HawkBody.floor_at(sim, A.x, A.z) + .25: break
		A.y = HawkBody.floor_at(sim, A.x, A.z) + .26
		marks.set_instance_transform(mk, Transform3D(along(yaw, course.normal(A.x, A.z) if not course.has_sea(A.x, -A.z) else Vector3.UP, 1.3), A)); marks.set_instance_color(mk, Color(1.0 if b.lined else 0.0, 0, 0, .8 if b.lined else .5)); mk += 1
	for r in sim.runners:                    # a small dark patch that stirs now and then
		if not r.hidden() or mk > 40 or r.pos.distance_to(cam_pos) > Tune.BURIED_SHOWS_WITHIN: continue
		var A := r.pos; A.y = course.height(A.x, A.z) + .2; marks.set_instance_transform(mk, Transform3D(along(r.yaw, course.normal(A.x, A.z), .62), A)); marks.set_instance_color(mk, Color(0, 0, 0, .42)); mk += 1
		if randf() < dt * 1.6: fx.puff(A, Vector3(randf_range(-.5, .5), 1.1, randf_range(-.5, .5)), Fx.SAND, .35, .9, 1.0, 2.0, 0)
	return mk

## Under water, afloat, or tumbling out of the sky: wing frame, and which way it lies.
func _wet_or_dead(q: MatchSim.Pred, yaw: float) -> Array:
	if q.st == 10:
		var low_ := q.vel.length() < .5; var u := Vector3.UP if low_ else Vector3.UP.rotated(Vector3(sin(q.id * 2.1), .3, cos(q.id * 2.1)).normalized(), q.phase * 9.0)
		if not low_ and randf() < .35: fx.feathers(q.pos)
		return [17.0 if low_ else 18.0 + .6 * absf(sin(gt * 9.0 + q.id)), Basis.looking_at(Vector3(-sin(yaw + q.phase * 4.0), 0, -cos(yaw + q.phase * 4.0)).normalized(), Vector3.RIGHT if low_ and q.id % 2 else Vector3.BACK if low_ and absf(cos(yaw + q.phase * 4.0)) < .7 else Vector3.UP).orthonormalized() if low_ else along(yaw + q.phase * 4.0, u, 1.0)]
	if q.st == 7: return [fmod(gt * 3.4 + q.id * .3, 1.0) * 16.0, along(yaw, Vector3(sin(gt * 2.0) * .1, 1, cos(gt * 2.3) * .1).normalized(), 1.0)]
	if randf() < .5: fx.bubbles(q.pos, 2)
	var f := q.vel.normalized() if q.vel.length() > .5 else Vector3(-sin(yaw), 0, -cos(yaw)); var up := (Vector3.UP - f * f.y); up = up.normalized() if up.length() > .1 else Vector3(sin(yaw), 0, cos(yaw))
	return [18.0 if f.y < -.1 else fmod(gt * 2.2 + q.id * .3, 1.0) * 16.0, along(yaw, up, 1.0)]

## Everyone else's: the same bird, without what only its flyer should see.
func _draw_rival(q: MatchSim.Pred, P: Vector3, yaw: float, v: float, d: float, mk: int) -> int:
	var b: HawkBody = q.body; var hs := 2.25; var fr := 17.0; var up := Vector3.UP; var fast := fmod(gt * 26.0 + q.id * 5, 16.0)
	if q.st in [6, 7, 10]: var w := _wet_or_dead(q, yaw); hawks.put(Transform3D(w[1].scaled_local(Vector3.ONE * hs), P), Color(w[0], 0, 0, v), d); return mk
	var pitch := clampf(-q.vel.y * .055, -.7, 1.0); var turn := clampf(-wrapf(q.yaw - q.pyaw, -PI, PI) / (Tune.BIRD_TURN * MatchSim.DT), -1, 1); up = (Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch) + Vector3(cos(yaw), 0, -sin(yaw)) * turn * .7).normalized()
	if q.st == 8: fr = 20.0 + fast; up = Vector3(sin(gt * 9.0) * .2, 1, 0).normalized()
	elif q.st == 4 and (q.target or q.extra): hs = Grip.HAWK * (_size(q.target.id) if q.target else LEN); fr = 20.0 + fast
	elif q.st == 2: fr = 18.0 + .98 * smoothstep(6.5, 1.5, P.y - HawkBody.floor_at(sim, P.x, P.z))
	elif b.flapping: fr = fmod(gt * 2.7 + q.id * .31, 1.0) * 16.0
	hawks.put(Transform3D(along(yaw, up, hs), P), Color(fr, 0, 0, v), d)
	if mk > 38 or d > 70.0: return mk
	if q.st != 8:
		var A := HawkBody.shadow(sim, P); A.y += .24; var h := P.y - A.y; var n := course.normal(A.x, A.z) if not course.has_sea(A.x, -A.z) else Vector3.UP
		marks.set_instance_transform(mk, Transform3D(along(yaw, n, 2.6 + h * .03), A)); marks.set_instance_color(mk, Color(0, 0, 0, .85)); mk += 1
	if q.st == 2 and q.target:
		var A := q.target.pos; A.y = HawkBody.floor_at(sim, A.x, A.z) + .24
		marks.set_instance_transform(mk, Transform3D(along(yaw, course.normal(A.x, A.z), lerpf(1.0, 2.4, clampf(q.t, 0, 1))), A)); marks.set_instance_color(mk, Color(1.0 if q.target == me and me else 0.0, 0, 0, .75)); mk += 1
	return mk

## Wingbeats, with glides in between that always start and end on a level wing.
static func wing(beats: float, id: int, lazy: float) -> float:
	return 17.0 if hash(int(beats / 2.0) * 31 + id) % 100 < lazy * 100.0 else fmod(beats, 1.0) * 16.0

## How dark this one is, and in whole numbers the colours of its team.
func _coat(id: int) -> float: return fmod(id * .381, .98) + 1.0 + sim.team(sim.runners[id]) + 16.0 * roundf(sim.baked(sim.runners[id]) * 7.0)
static func _size(id: int) -> float: return LEN * (.92 + fmod(id * .381, .98) * .18)

## How far a round thing at p must move sideways to be clear of the rocks.
func _clear(p: Vector3, pad: float) -> Vector3:
	var o := Vector3.ZERO
	for k: Ground.Rock in course.rocks_near(-p.z, p.x):
		var x := p.x - k.pos.x; var z := p.z - k.pos.z; var dd := x * x + z * z; var R := k.r * 1.25 + pad
		if dd > R * R: continue
		R = k.edge(x, z) + pad
		if dd < R * R and p.y < k.pos.y + k.h: var l := sqrt(dd) + .001; o += Vector3(x, 0, z) * ((R - l) / l)
	return o

## Injuries, as the creature shader reads them: added to the grip number.
static func _hurt(r: MatchSim.Runner) -> float: return 8.0 * ((0.0 if r.tail else 1.0) + (2.0 if r.leg < 0 else 4.0 if r.leg > 0 else 0.0))

## Something has hold of this one: lay it in the talons, on the coils or across the jaws.
func _held(r: MatchSim.Runner, al: float, v: float, size: float, d: float) -> bool:
	var q := r.held_by; var live := r.st == MatchSim.S.HELD
	if q.target != r and q.kind != MatchSim.K.SNAKE: return false
	return _in_grip(q, r.prev.lerp(r.pos, al), lerp_angle(r.pyaw, r.yaw, al), r.id, live, r.held_t, r.struggle if live else 0.0, jolt.get(r.id, 0.0) if live else 0.0, al, v, size, d, _hurt(r))

## slip: how nearly free, 0..1. kick: just now fought back, 0..1
func _in_grip(q: MatchSim.Pred, A: Vector3, ayaw: float, id: int, live: bool, held_t: float, slip: float, kick: float, al: float, v: float, size: float, d: float, flags: float) -> bool:
	var t := gt + id * .37 + kick * .20; var P := q.prev.lerp(q.pos, al); var yaw := lerp_angle(q.pyaw, q.yaw, al)
	var fr := Grip.frame(t if live else id * .37); var c := Color(fr, 0, 0, v)
	match q.kind:
		MatchSim.K.HAWK:
			var pitch := clampf(-q.vel.y * .055, -.7, 1.0)
			var X := Grip.talons(Transform3D(along(yaw, Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized(), Grip.HAWK * size), P)); var o := X * Vector3(0, Grip.AXIS, Grip.MID)
			X = Transform3D(Basis(X.basis.z.normalized(), sin(t * 23.0) * (.08 + .34 * kick) * float(live)) * Basis(X.basis.x.normalized(), -slip * .55 - kick * .18), Vector3.ZERO) * X.translated(-o); X.origin += o - Vector3(0, .13 * slip * slip + .03 * kick, 0)      # working its way down through the toes
			iguanas.put(X, c, d, 2.0 + smoothstep(0, .12, held_t) * (1.0 - .8 * slip) + flags); return true
		MatchSim.K.SNAKE:
			var b: Serpent.Body = bodies[q.id]
			if b.wrap < .02 and not live: return false
			A.y = 0; A += _clear(Vector3(A.x, course.height(A.x, A.z), A.z), .45); A.y = ground_h.call(A.x, A.z)
			var X := Grip.coiled(A, ayaw + sin(t * 27.0) * .22 * kick, course.normal(A.x, A.z), (sin(t * 5.3) * .42 + sin(t * 8.9) * .20 + kick * sin(t * 19.0) * .7) if live else .9, size)
			b.prey = X; iguanas.put(X, c, d, 4.0 + smoothstep(.55, 1.0, b.wrap) * (1.0 - .65 * slip) + flags)
			if d < 14.0 and Engine.get_process_frames() % 5 == 0: world.tracks.stamp("body", A, 1.0, 1.35, ayaw + randf_range(-.2, .2), .5)
			if live and d < 25 and randf() < _sd * (14 + 30.0 * kick): fx.kick(A, fx.rnd(1))
			return true
		_:   # held across the mouth
			if q.kind > MatchSim.K.SEALION: P = world.mouth(q, al)
			var k: float = {MatchSim.K.SHARK: 2.42, MatchSim.K.SEALION: 1.70}.get(q.kind, .10) + slip * .12; var f := Vector3(-sin(yaw), 0, -cos(yaw))
			var B := along(yaw + PI * .5 + kick * sin(t * 25.0) * .35, (Vector3.UP + f * sin(t * 9.0) * (.35 + .5 * kick) * float(live)).normalized(), size)
			iguanas.put(Transform3D(B, P + f * k - B * Vector3(0, Grip.AXIS, Grip.MID)), c, d, 7.0 - .7 * slip + flags); return true

## The same animal has the same tag in the match and on a tape of it.
static func tag(who: Object) -> int: return who.id if who is MatchSim.Runner else 10000 + who.id

## Blown over or dropped from the sky and still alive: limbs going, no say in where it lands.
var flail := {}               # who has been blown off their feet
func _flails(who: Object, P: Vector3, yaw: float, falling: bool, wet: bool, vary: float, size: float, d: float, flags: float) -> bool:
	var key := tag(who); var b: Phys.Rag = phys.rags.get(key)
	if not replay.on:
		if b and b.p[1].distance_to(P) > 5.0: phys.rags.erase(key); b = null; falling = false
		if b == null and not falling: flail.erase(key); return false
		if b == null: b = phys.rag(key, P, yaw, who.vel, size, vary, sim.time)
		var up := Vector3.UP if wet else course.normal(P.x, P.z)
		if falling: phys.pin(b, P, who.vel, P.y - ground_h.call(P.x, P.z) > .3, _sd); b.mend = 0.0
		elif phys.stand(b, P, yaw, up, _sd): phys.rags.erase(key); flail.erase(key); return false
	if b == null: return false
	var q := Phys.pose(b); iguanas.put(q[0], Color(36.0 + b.frame, q[1], q[2], vary), d, 1.0 + flags)
	return true

## A body nobody is driving any more.
func _limp(who: Object, P: Vector3, yaw: float, v: Vector3, vary: float, flags := 0.0) -> void:
	var key := tag(who)
	if phys.gone.has(key): return            # lying with the others by now
	if phys.rags.has(key): phys.rags[key].alive = false; phys.rags[key].mend = 0.0
	flail.erase(key); var b := phys.rag(key, P, yaw, v, LEN * (.92 + fmod(vary, 1.0) * .18), vary, sim.time); var q := Phys.pose(b)
	var bd := b.p[1].distance_to(cam_pos); iguanas.put(q[0], Color(36.0 + b.frame, q[1], q[2], vary), bd, 1.0 + flags)
	if b.still >= .7 and not replay.on: phys.lay(key, b, flags)
	if bd < 11.0 and b.still < .5 and Engine.get_process_frames() % 4 == 0 and b.p[1].y < ground_h.call(b.p[1].x, b.p[1].z) + .3: world.tracks.stamp("body", b.p[1], .62, 1.15, atan2(b.p[2].x - b.p[0].x, b.p[2].z - b.p[0].z), .7)

func _draw_herd(al: float, mk: int) -> int:
	if sim.herd == null: return mk
	var fr0 := cam.global_basis.z
	for e in sim.herd.all:
		if e.st != Herd.H.DOWN and not replay.on and (phys.gone.has(tag(e)) or phys.rags.has(tag(e)) and not phys.rags[tag(e)].alive): phys.gone.erase(tag(e)); phys.rags.erase(tag(e))
		if e.st == Herd.H.TAKEN: continue       # drawn with whatever took it
		var P := e.prev.lerp(e.pos, al)
		var to := P - cam_pos
		if to.dot(fr0) > 3.0 or not _seen(P, 1.6): continue
		var d := to.length(); var fr: float; var wa := .045; e.gait = fposmod(e.gait + Vector2(e.pos.x - e.prev.x, e.pos.z - e.prev.z).length() / MatchSim.DT * _sd * STRIDE, 1.0) if not replay.on else fposmod(e.gait + Vector2(e.pos.x - e.prev.x, e.pos.z - e.prev.z).length() * al * STRIDE, 1.0); var ph := e.gait; var wp := ph * TAU; var up := Vector3.UP
		if e.swim:
			fr = 5.0; wa = .13; wp = sim.time * 9.0 + e.id; if d < 22 and randf() < .10: fx.puff(P, fx.rnd(.6) + Vector3(0, .5, 0), Fx.FOAM, .22, .7, 2.0, 1.8, 0)
		elif e.st == Herd.H.DOWN:
			if P.y > -50.0: _limp(e, P, e.yaw, e.vel, fmod(e.id * .617, .98))
			continue
		elif e.st == Herd.H.RUN and (e.air > 1.0 or phys.rags.has(tag(e))) and _flails(e, P, e.yaw, e.air > 0, false, fmod(e.id * .617, .98), LEN * (.86 + fmod(e.id * .173, .22)), d + 2.5, 0.0): continue
		elif e.st == Herd.H.CARRIED and e.by >= 0 and e.by < sim.herd.strikes.size() and sim.herd.strikes[e.by].t >= 0:
			var hx := _strike(sim.herd.strikes[e.by], al); hx.basis = hx.basis * (Grip.HAWK * LEN / 2.25); iguanas.put(Grip.talons(hx), Color(Grip.frame(gt + e.id), 0, 0, fmod(e.id * .617, .98)), d + 2.5, 3.0); continue
		elif e.st == Herd.H.ROLLED:
			var u := smoothstep(0.0, 1.0, e.holder.roll_t / Tune.ROLL_SECONDS) if e.holder else 1.0; P.y = ground_h.call(P.x, P.z) + .24 * u + sin(u * PI) * .30
			fr = 36.0 + fmod(gt * 20.0 + e.id, 13.0); wp = gt * 20.0; up = Vector3.UP.rotated(Vector3(-sin(e.yaw), 0, -cos(e.yaw)), sin(u * PI) * 1.2 + sin(gt * 17.0) * .16)
		elif e.st != Herd.H.RUN: var live := e.st == Herd.H.CARRIED or e.t < 1.6; fr = 36.0 + fmod(sim.time * (22.0 if live else 0.0) + e.id, 13.0); wp = sim.time * 26.0; up = Vector3(sin(e.id + sim.time * 9.0 * float(live)) * .9, .7, .3).normalized()
		elif e.air > 0: fr = fposmod(ph, 1.0) * 24.0; up = Vector3(0, 1, -e.vel.y * .10).normalized()
		else:
			fr = fposmod(ph, 1.0) * 24.0
			if d < 20.0:
				var q := world.relief.stand(P, e.yaw, LEN); P.y = q[0] - SINK; up = q[1]; if d < 8.0: _step(1000 + e.id, P, e.yaw, up, ph, LEN)
				if randf() < .10: fx.kick(P, Vector3(0, 0, 1))
		iguanas.put(Transform3D(along(e.yaw, up, LEN * (.86 + fmod(e.id * .173, .22))), P), Color(fr, wa, wp, fmod(e.id * .617, .98)), d + 2.5)
	for q in sim.preds:
		if q.extra and q.extra.st == Herd.H.TAKEN: _in_grip(q, q.aim, q.yaw, q.extra.id, q.t > .8, 1.0, 0.0, 0.0, al, fmod(q.extra.id * .617, .98), LEN, q.pos.distance_to(cam_pos), 0.0)
	for i in sim.herd.strikes.size():
		var s: Herd.Strike = sim.herd.strikes[i]
		if s.t < 0: continue
		var X := _strike(s, al); var P := X.origin; var dive := s.t < Herd.DIVE
		hawks.put(X, Color(18.0 + .98 * smoothstep(.66, .97, s.t / Herd.DIVE) if dive else 20.0 + fmod(gt * 26.0 + i, 16.0), 0, 0, fmod(i * .3, .98)), P.distance_to(cam_pos))
		if dive and mk < 46: marks.set_instance_transform(mk, Transform3D(along(0, course.normal(s.aim.x, s.aim.z), lerpf(2.6, 1.1, s.t / Herd.DIVE)), s.aim + Vector3(0, .22, 0))); marks.set_instance_color(mk, Color(0, 0, 0, .3 + .7 * s.t)); mk += 1
	return mk

func _strike(s: Herd.Strike, al: float) -> Transform3D:
	var v := (s.pos - s.prev).normalized(); var yaw := atan2(-v.x, -v.z); var pitch := clampf(-v.y * 1.1, -.8, 1.0)
	return Transform3D(along(yaw, Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized(), 2.25), s.prev.lerp(s.pos, al))

func _snake(q: MatchSim.Pred, b: Serpent.Body, P: Vector3, yaw: float, v: float, d: float, dt: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	if b.trail.size() and b.trail[0].distance_to(P) > 4.0: b.seen = false; b.pts.clear()   # slipped in somewhere new
	if not b.seen: Serpent.coil(b, q.pos, q.yaw, snakes.L, ground_h)
	if q.st in [2, 3, 5, 6, 7]: snakes.follow(b, P, ground_h)
	var rearing := q.st == 3 and q.t > Tune.LUNGE_SECONDS
	var want := 1.0 if rearing else .55 if q.st == 1 else .24 if q.st == 0 else 0.0 if q.st == 3 else .13 if q.st == 2 else .34 if q.st == 7 and q.t > 0 else .05
	b.rear = lerpf(b.rear, want, 1.0 - exp(-dt * (13.0 if rearing else 26.0 if q.st == 3 else 6.0)))
	b.gape = move_toward(b.gape, 1.0 if q.st == 3 else .35 if q.st == 1 else .30 if q.st == 4 else 0.0, dt * (9.0 if q.st == 3 else 5.0))
	if q.st == 9 and q.t > 2.75: b.gape = 1.0      # the snap as it loses its hold
	if q.st == 4 and q.target: b.lunge = q.target.id
	var hold := q.st == 4 or q.st == 9 and q.t > .4 and b.wrap > .1 and sim.runners[int(b.lunge)].st == MatchSim.S.DEAD
	b.wrap = move_toward(b.wrap, 1.0 if hold else 0.0, dt * (3.2 if hold else 2.0))
	if q.st == 2 and d < 24 and randf() < dt * 12: fx.kick(b.pts[randi() % 20] if b.pts.size() else P, -f)
	if not _seen(P, 1.0) and not _seen(b.trail[b.trail.size() / 2], snakes.L * .55): b.pts.clear(); return      # still tracked, just not drawn
	snakes.put(b, P + Vector3(0, .07, 0), f, 1.0, v, d, dt, ground_h)
	if d < 13.0 and (Engine.get_process_frames() + q.id) % 4 == 0:      # the furrow it leaves
		for i in range(4, b.pts.size() - 1, 2): if b.pts[i].y < ground_h.call(b.pts[i].x, b.pts[i].z) + .12: world.tracks.drag(b.pts[i + 1], b.pts[i - 1], .24)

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
		if r.st in [MatchSim.S.NEST, MatchSim.S.DEAD, MatchSim.S.SWIM] or r.bury > .7 or r.below >= 0: continue
		var P := r.prev.lerp(r.pos, al); var d := P.distance_squared_to(cam_pos)
		if d < 900:
			var up := maxf(0, P.y - course.height(P.x, P.z)); l.append([d, Vector4(P.x + -world.to_sun.x * up * 2.3, P.z - world.to_sun.z * up * 2.3, lerp_angle(r.pyaw, r.yaw, al), 1.0)])
	if sim.herd: for e in sim.herd.all:
		var d := e.pos.distance_squared_to(cam_pos)
		if d < 190 and not e.swim: var up := maxf(0, e.pos.y - course.height(e.pos.x, e.pos.z)); l.append([d, Vector4(e.pos.x - world.to_sun.x * up * 2.3, e.pos.z - world.to_sun.z * up * 2.3, e.yaw, .95)])
	for q in sim.preds:
		if q.kind != MatchSim.K.SNAKE: continue
		var b := bodies[q.id].pts; var d := q.pos.distance_squared_to(cam_pos)
		if d < 260 and b.size() == Serpent.N: for k in 5: var S := b[2 + k * 6]; l.append([d + k, Vector4(S.x, S.z, 0, -.34)])
	l.append_array(world.blobs(al)); l.sort_custom(func(a, b): return a[0] < b[0])
	var a: Array[Vector4] = []; for i in mini(24, l.size()): a.append(l[i][1])
	var n := maxi(a.size(), 1); a.resize(24)
	for m in world.ground_mats: m.set_shader_parameter("casters", n); m.set_shader_parameter("caster", a)

# --- Screenshot and self-test hooks (godot -- --shot=beach) -------------
func _demo_args() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("="); demo[k[0]] = k[1] if k.size() > 1 else "1"
	if demo.has("teams"): Tune.RESORT_TEAMS = int(demo.teams)

func _demo() -> void:
	set_process(false); seed(3)
	var at: float = {menu = 9.0, dig = 1.2, pop = 4.0, beach = 6.5, beach2 = 14.0, gully = 14.0, open = 34.0, lava = 45.0, surf = 52.0, under = 56.0, isle = 62.0, climb = 84.0, end = 102.0, hawk = 6.0, dead = 9.0}.get(demo.shot, 8.0)
	if demo.has("t"): at = float(demo.t)
	if demo.shot != "menu":
		play(); sim = map.rules(int(demo.get("seed", "5")), 1, course); _sky(5); me = sim.runners[0]; watch = me; sim.herd = map.herd(me, sim, _herd_n())
		if demo.shot != "dig": me.bot = true; me.skill = 1.0; me.dig = .75
	else: sim = map.rules(5, 0, course); _sky(5)
	RenderingServer.render_loop_enabled = false
	if demo.shot == "cine": _demo_cine(); return
	if demo.shot == "hold": _demo_hold(); return
	if demo.shot == "bury": _demo_bury(); return
	if demo.shot == "roll": _demo_roll(); return
	if demo.shot == "warn": _demo_warn(); return
	if demo.shot == "frame": _demo_frame(); return
	if demo.shot == "hear": _demo_hear(); return
	Save.hawk = false
	if demo.shot == "arena": _demo_arena(); return
	if demo.shot == "wings": _demo_wings(); return
	if demo.shot == "hunt": _demo_hunt(); return
	if demo.shot == "sides":
		Save.hawk = demo.has("hawk"); _menu()
		for i in 60: _process(1.0 / 30.0)
		await _snap(0); get_tree().quit(); return
	if demo.shot == "over": _demo_over(); return
	if demo.shot == "attack": _demo_attack(); return
	if demo.shot == "arrow": _demo_arrow(); return
	if demo.shot == "face": _demo_face(); return
	if demo.shot == "event": _demo_event(); return
	if demo.shot == "fly": _demo_fly(); return
	if demo.shot == "replay": _demo_replay(); return
	if demo.shot == "maps": _demo_maps(); return
	if demo.shot == "pause": g = G.PLAY; since = 9; cine.stop(); for i in 90: sim.step(); sim.events.clear()
	if demo.shot == "pause": hold(not demo.has("off")); _camera(1.0, .03); _draw_all(1.0, .03); hud._process(.03); await _snap(0); if demo.has("leave"): leave(); print("left ", g, " held ", held)
	if demo.shot == "pause": get_tree().quit(); return
	if demo.shot == "litter": set_process(false); play(); sim.runners.clear(); sim.preds.clear(); sim.herd = null; sim.boulders.clear(); g = G.PLAY; since = 9; hud.visible = false
	if demo.shot == "litter":          # a few of each kind side by side, then a blast among them
		var o := Vector3(float(demo.get("x", "4")), 0, -float(demo.get("p", "16"))); for j in loose.bits.size(): if j % 7 == 0 or loose.names.size() < 3: var b := loose.bits[j]; b.p = o + Vector3(fmod(j * .377, 1.0) * 3.0 - 1.5, 1.2, -fmod(j * .613, 1.0) * 2.4); b.still = false
		cam_pos = o + Vector3(0, course.height(o.x, o.z) + .9, 1.9); cam.fov = 60; cam.look_at_from_position(cam_pos, o + Vector3(0, course.height(o.x, o.z) + .1, -1.0))
		for i in 120: loose.step(.033)
		loose.draw(); await _snap(0); phys.shove(o + Vector3(0, course.height(o.x, o.z), -1.0), 5.0, 1.0); for i in 12: loose.step(.033)
		loose.draw(); await _snap(1); get_tree().quit(); return
	if demo.shot == "audit": Audit.run(self); get_tree().quit(); return
	var want_state := {hawk = MatchSim.K.HAWK, snake = MatchSim.K.SNAKE}
	while sim.time < at:
		if demo.shot == "under": me.breath = 1.0; me.bdive = true; me.think = 1.0 if sim.time > at - 1.5 else me.think
		sim.step()
		if demo.shot == "dig": me.dig = float(demo.get("dig", ".5"))
		elif me.st != MatchSim.S.NEST and demo.shot != "dead" and not want_state.has(demo.shot): me.safe = 9.0
		if want_state.has(demo.shot) and me.st == MatchSim.S.HELD and me.held_by.kind == want_state[demo.shot] and me.held_t > float(demo.get("ht", ".9")): break
		_events(); fx.t = sim.time
		if sim.time > at - 5.0 or want_state.has(demo.shot):
			gt = sim.time
			if me and me.st != MatchSim.S.NEST and g == G.DIG: g = G.PLAY; since = 0
			since += MatchSim.DT; shake = 0; _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	if demo.has("credits"): g = G.MENU; hud.credits = demo.credits == "1"
	hud.pad.queue_redraw(); world.update(cam, sim.time, 1.0); gale.shade(world, 1.0)
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if demo.has("load"): await _load_report()
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()


## Where the drawing load goes, counted rather than rendered: --shot=<scene> --load=1
func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count(): var A := m.surface_get_arrays(s); t += (A[Mesh.ARRAY_INDEX].size() if A[Mesh.ARRAY_INDEX] else A[0].size()) / 3
	return t

func _load_report() -> void:
	print("LOAD ", demo.shot, " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vp := get_viewport().get_viewport_rid(); print("   prepass setting ", ProjectSettings.get_setting_with_override("rendering/driver/depth_prepass/enable"), "  visible/shadow/canvas tris ", [0, 1, 2].map(func(t): return RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)))
	if demo.load == "2":
		for m in find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree(): m.set_meta("was", 1); m.visible = false
		for k in [["Crowd"], ["Scatter"], ["Serpent"], ["world"]]:
			var on := find_children("*", "GeometryInstance3D", true, false).filter(func(m): var p: Node = m.get_parent(); return m.has_meta("was") and (p is Crowd if k[0] == "Crowd" else p is Scatter if k[0] == "Scatter" else p is Serpent if k[0] == "Serpent" else p == world))
			for m in on: m.visible = true
			var want := 0; for m in on: if m is MultiMeshInstance3D: want += _tris(m.multimesh.mesh) * (m.multimesh.instance_count if m.multimesh.visible_instance_count < 0 else m.multimesh.visible_instance_count)
			for i in 2: await get_tree().process_frame; await RenderingServer.frame_post_draw
			print("   ", k[0], " counted ", want, " engine ", RenderingServer.viewport_get_render_info(vp, 0, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
			for m in on: m.visible = false
	for f in [["sim.step", func(): sim.step()], ["draw_all", func(): _draw_all(1.0, .016)], ["loose", func(): loose.step(.016)], ["world.update", func(): world.update(cam, sim.time, .016); gale.shade(world, .016)]]:
		var t := Time.get_ticks_usec()
		for i in 40: f[1].call()
		print("   cpu ", f[0], " ms ", (Time.get_ticks_usec() - t) / 40000.0)
	for m in find_children("*", "MultiMeshInstance3D", true, false):
		if not m.is_visible_in_tree() or not m.multimesh: continue
		var mm: MultiMesh = m.multimesh; var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count; var t := _tris(mm.mesh)
		if m.visibility_range_end > 0 and m.get_aabb().get_center().distance_to(cam.global_position) > m.visibility_range_end: continue
		if n * t > 3000: print("   ", mm.mesh.resource_path.get_file() if mm.mesh.resource_path else m.get_parent().name, " ", n, " x ", t, " = ", n * t)
	var solid := 0; var own := {}
	for m in find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.is_visible_in_tree() and cam.is_position_in_frustum(m.global_transform * m.get_aabb().get_center()): var t := _tris(m.mesh); own[t] = own.get(t, 0) + 1
	print("   single meshes (full tris: count) ", own)

## The player caught by the nearest hunter of one kind: --shot=hold --kind=0 --t=.3,1 [--cam=x,y,z beside the prey, turning with it]
func _demo_hold() -> void:
	var kind := int(demo.get("kind", "0")); var ts := String(demo.get("t", ".25,.6,1.2,2")).split(","); var n := 0; var got := false; var got_t := 0.0
	while n < ts.size() and sim.time < 60:
		var q: MatchSim.Pred = null
		if not got and sim.time > 9.0 and me.st == MatchSim.S.RUN:
			if kind > 1: me.pos = Vector3(0, -1.5, -(Course.ISLE_A - 20.0)); me.prev = me.pos
			for p in sim.preds: if p.kind == kind and (q == null or p.pos.distance_squared_to(me.pos) < q.pos.distance_squared_to(me.pos)): q = p
			q.pos = me.pos + Vector3(0, .7 if kind == 1 else 0.0, .4); q.prev = q.pos; q.vel = Vector3.ZERO; q.home = q.pos if kind == 3 else q.home; me.grabs = int(demo.get("grabs", "0")); me.novice = demo.has("novice"); got = true; me.bot = false; got_t = sim.time
			if kind in [2, 4]: sim.strike_dead(me, kind, q); q.t = 4.0
			else: sim._grab(q, me)
		if got and me.st == MatchSim.S.HELD: me.struggle = float(demo.get("slip", ".2")); me.held_t = minf(me.held_t, 1.2)
		else: me.safe = 9.0; me.hp = 1.0
		sim.step(); _events(); fx.t = sim.time; gt = sim.time
		if sim.time < 7.0: continue
		if g != G.DEAD: g = G.PLAY; since = 9
		_camera(1.0, MatchSim.DT)
		if demo.has("cam"):
			var o := String(demo.cam).split_floats(","); var c := me.pos + Vector3(0, .1, 0); cam_pos = c + Vector3(o[0], o[1], o[2]).rotated(Vector3.UP, me.held_by.yaw if got and me.held_by else 0.0); cam_pos.y = maxf(cam_pos.y, course.height(cam_pos.x, cam_pos.z) + .2); cam.fov = 45; cam.look_at_from_position(cam_pos, c); hud.visible = false
		world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
		if got and sim.time - got_t >= float(ts[n]): await _snap(n); n += 1
	get_tree().quit()

func _snap(i: int) -> void:
	hud.pad.queue_redraw(); world.update(cam, sim.time, 1.0); gale.shade(world, 1.0); RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(demo.get("out", "user://shot.png")).replace(".png", "_%d.png" % i));
	if demo.has("sand"): world.tracks.get_texture().get_image().save_png(demo.sand)
	RenderingServer.render_loop_enabled = false

## The kills you come up to: --shot=cine --t=.4,1.1,3
func _demo_cine() -> void:
	me.st = MatchSim.S.RUN; me.dig = 1.0; g = G.PLAY; since = 0; me.bot = false; cine.start(); var n := 0; var t := 0.0
	for w in String(demo.get("t", "1.1")).split(","):
		while t < float(w): t += MatchSim.DT; me.safe = 9.0; me.input.move = Vector2(0, 1); sim.step(); _events(); gt = sim.time; fx.t = sim.time; _dread(MatchSim.DT); cine.step(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
		await _snap(n); n += 1
	get_tree().quit()

## Rolling one of the crowd over you: --shot=roll --t=.1,.3,.8 [--take=0 a snake, 1 a hawk, at .9]
func _demo_roll() -> void:
	var n := 0; var t := 0.0; me.st = MatchSim.S.RUN; me.dig = 1.0; g = G.PLAY; since = 9; me.bot = false; me.pos = Vector3(4, 0, -24); me.pos.y = course.height(4, -24); me.prev = me.pos; var took := false
	while t < 1.0: t += MatchSim.DT; me.safe = 9.0; me.input.move = Vector2(0, .5); sim.step(); sim.events.clear(); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	var e: Herd.Ex = sim.herd.all[9]; e.pos = me.pos + Vector3(.9, 0, -.3); e.prev = e.pos; e.st = Herd.H.RUN; e.air = 0; t = 0.0
	if demo.has("before"): hud._process(MatchSim.DT); me.input.move = Vector2.ZERO; _draw_all(1.0, MatchSim.DT); await _snap(9)
	me.input.roll = true
	for w in String(demo.get("t", ".1,.3,.8")).split(","):
		while t < float(w):
			t += MatchSim.DT; me.input.move = Vector2.ZERO
			if demo.has("take") and t > .9 and not took and me.roll_t > 0:
				took = true; var kind := int(demo.take)
				for q in sim.preds: if q.kind == kind: q.pos = me.pos + Vector3(0, .4 * kind, 0); q.prev = q.pos; q.target = me; sim._take(q, me); break
			sim.step(); _events(); gt = sim.time; fx.t = sim.time; phys.step(MatchSim.DT); loose.step(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		await _snap(n); n += 1
	get_tree().quit()

## A hawk on autopilot through the real frame loop, with a picture of each thing that happens to it.
## --shot=hunt --style=2 --seed=1 [--count: no pictures, just how well the camera did]
func _demo_hunt() -> void:
	Save.hawk = true; _hunt(HawkBot.new(int(demo.get("style", "2")), int(demo.get("seed", "1")))); var n := 0; var had := {}; var frames := 0; var seen := 0; var stuck := 0; var fast := 0.0; var snaps: bool = not demo.has("count"); var dives := 0; var aimed := 0
	while g == G.PLAY and frames < 30 * int(demo.get("secs", "190")):
		_process(1.0 / 30.0); frames += 1; var b: HawkBody = bird.body; var h := bird.pos.y - HawkBody.floor_at(sim, bird.pos.x, bird.pos.z)
		seen += int(_in_view(bird.pos)); stuck += int(rig.solid(cam.position)); fast = maxf(fast, b.speed)
		if demo.has("where") and (not _in_view(bird.pos) or rig.solid(cam.position)): print("lost p %.0f x %.1f half %.1f h %.1f st %d solid %s back %.2f" % [-bird.pos.z, bird.pos.x, Course.half(-bird.pos.z), h, bird.st, rig.solid(cam.position), cam.position.distance_to(bird.pos)])
		if bird.st == 2: dives += 1; aimed += int(_in_view(bird.pos + bird.vel.normalized() * 12.0, .5))
		var what := ""
		if bird.st == 0 and sim.time > 2.5: what = "glide"
		if b.flapping and bird.st == 0: what = "flap"
		if bird.st == 2 and h < 9.0 and b.lined: what = "dive"
		if bird.st == 4 and bird.target and bird.target.st == MatchSim.S.HELD: what = "caught" if bird.target.held_t > .3 else ""; if bird.target.held_t > 1.6: what = "carry"
		if b.eating(): what = "eat"
		if bird.st == 8 and bird.t < 1.6: what = "crash"
		if snaps and what and not had.has(what): had[what] = true; await _snap(n); print(n, " ", what); n += 1
		if frames % 200 == 0: await get_tree().process_frame
		if snaps and had.size() >= int(demo.get("want", "7")) and not demo.has("end"): break
	if snaps and demo.has("end"):
		for i in 30: _process(1.0 / 30.0)
		await _snap(n)
	print("frames %d  bird in view %d  dive target near the middle %d of %d  lens in scenery %d  top speed %.1f  eaten %d  over %s g %d" % [frames, seen, aimed, dives, stuck, fast, bird.body.eaten, sim.over, g])
	if demo.has("again"):
		var t0 := Time.get_ticks_usec(); play(); print("restart %.1f ms  eaten %d  g %d" % [(Time.get_ticks_usec() - t0) / 1000.0, bird.body.eaten, g]); Save.hawk = false; play(); print("lizard again  bird %s  me %s  g %d" % [bird, me != null, g])
	get_tree().quit()

## What a bird has to worry about, staged: --shot=wings --act=start|gun|bow|sea|shark|seal|end [--t=.5,1,2]
func _demo_wings() -> void:
	_hunt(); var act := String(demo.get("act", "start")); var n := 0; var t := 0.0; since = 9; var D := MatchSim.DT; var i := bird.input
	for q in sim.birds: if q != bird and act != "start" and act != "end": q.pos += Vector3(0, 0, 60)
	for m in sim.guns: m.t = 99.0
	if act in ["gun", "bow"]: sim.time = 20.0; bird.pos = Vector3(-20, 16, -190); bird.yaw = PI * .55; for m in sim.guns: m.t = 0.0 if m.bow == (act == "bow") and m.id != 1 else 99.0
	if act in ["sea", "shark", "seal"]:
		bird.pos = Vector3(4, 13, -436); bird.yaw = 0.0; rig.steer = 0.0
		if act != "sea": for q in sim.preds: if q.kind == (MatchSim.K.SHARK if act == "shark" else MatchSim.K.SEALION): q.pos = Vector3(10, -1.5, -458); q.prev = q.pos; q.home = q.pos; q.t = 0.0; break
	bird.prev = bird.pos; bird.pyaw = bird.yaw
	if act == "end":
		for k in 30 * int(demo.get("secs", "60")): sim.step(); sim.events.clear()
		bird.body.eaten = 4; if demo.has("dead"): bird.body.die(sim, bird, MatchSim.K.ARROW)
	for w in String(demo.get("t", ".5,1,2")).split(","):
		while t < float(w):
			t += D; i.dive = act in ["sea", "shark", "seal"] and t < float(demo.get("hold", "2.4")); i.sprint = false
			sim.step(); if act == "end" and t > .3 and g == G.PLAY: _fed(true)
			_events(); since += D; gt = sim.time; fx.t = sim.time; phys.step(D); loose.step(D); shake = maxf(0, shake - D * 2.2); _camera(1.0, D); world.update(cam, sim.time, D); gale.shade(world, D); if t < float(w): _draw_all(1.0, D)
		if demo.has("man"): var G0: Vector3 = sim.guns[int(demo.man)].pos; var W := G0 + Vector3(-9, 11.5, 9) if G0.x > 0 else G0 + Vector3(9, 11.5, 9); cam_pos = W; cam.fov = 60; cam.look_at_from_position(W, G0 + Vector3(0, 8.5, 0))
		print("t %.1f st %d hp %.2f h %.1f sea foes %d" % [t, bird.st, bird.body.hp, bird.pos.y, sim.bird_foes(bird).size()]); _draw_all(1.0, D); hud._process(D); await _snap(n); n += 1
	get_tree().quit()

## The end of a run, and how long the next one takes to start: --shot=over
func _demo_over() -> void:
	me.st = MatchSim.S.RUN; g = G.PLAY; me.bot = false; me.pos = Vector3(4, course.height(4, -40), -40); me.prev = me.pos; cam_pos = me.pos + Vector3(0, 1, 2); far = 212; was_best = 341; since = 9
	sim.kill(me, MatchSim.K.HAWK if demo.has("hawk") else MatchSim.K.ARROW); _events()
	for i in 30: since += MatchSim.DT; sim.step(); _events(); phys.step(MatchSim.DT); gt = sim.time; fx.t = sim.time; _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	await _snap(0); var t := Time.get_ticks_usec(); play(); print("restart takes ms ", (Time.get_ticks_usec() - t) / 1000.0, "  injuries ", me.grabs, me.tail, me.leg, me.roll_cool, " bodies ", phys.laid.size()); get_tree().quit()

## The warning each outright killer gives, from first sign to contact: --shot=warn --kind=2 shark, 4 sea lion, 7 boulder
func _demo_warn() -> void:
	var kind := int(demo.get("kind", "2")); var n := 0; var t := 0.0; me.st = MatchSim.S.RUN; me.dig = 1.0; g = G.PLAY; since = 9; me.bot = false; var p := Course.ROCK + 62.0 if kind == 7 else Course.ISLE_A - 22.0
	me.pos = Vector3(float(demo.get("x", "0")), 0, -p); me.pos.y = course.height(me.pos.x, -p) if kind == 7 else 0.0; me.prev = me.pos
	for r in sim.runners: if r != me: r.st = MatchSim.S.NEST; r.bot = false
	while t < 1.2: t += MatchSim.DT; me.safe = 9.0; me.input.move = Vector2(0, .5); sim.step(); sim.events.clear(); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	for q in sim.preds:
		if q.kind == kind and q.target == null: q.pos = me.pos + Vector3(5, -.4, -11); q.prev = q.pos; q.target = me; q.st = 1 if kind == 2 else 5; q.t = 1.9 if kind == 2 else Tune.SEALION_WARNS; q.phase = 1.0; sim.ev("shark" if kind == 2 else "bark", q.pos, me.id); break
	for b in sim.boulders: b.on = false; b.live = false; b.path.clear(); b.t = 99
	if kind == 7: var b := sim.boulders[0]; b.on = true; b.going = true; b.t = 16; b.r = 1.3; b.gvel = Vector3(0, 0, 6); b.gpos = me.pos + Vector3(.5, 1.5, -24.0); b.gpos.y = course.height(b.gpos.x, b.gpos.z) + 1.3
	rig.rest = 0.0
	t = 0.0
	for w in String(demo.get("t", ".3,1,1.6,2.2,2.6,3.2")).split(","):
		while t < float(w): t += MatchSim.DT; me.breath = 1; me.input.move = Vector2(0, .3); sim.step(); _events(); _locks(); gt = sim.time; fx.t = sim.time; phys.step(MatchSim.DT); _dread(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		await _snap(n); n += 1
	get_tree().quit()

## Whole matches with you as a bot: does the camera keep the right things in the
## picture, and out of the scenery? --shot=frame [--runs=2 --seed=1 --snap=3 (pictures, by kind)]
func _demo_frame() -> void:
	var by := {}; var all := 0; var inside := 0; var shut := 0; var wrong := 0; var look_bad := 0; var gaps := 1e9; var ended := -1.0; var had: MatchSim.Pred = null; var snaps := {}
	for k in int(demo.get("runs", "2")):
		seed(int(demo.get("seed", "1")) + k); play(); sim = map.rules(int(demo.get("seed", "1")) * 100 + k, 1, course); _sky(5); me = sim.runners[0]; watch = me; _bodies(); me.bot = true; g = G.PLAY; since = 9; ended = -1.0; had = null; rig.reset()
		while sim.time < 150.0 and me.st != MatchSim.S.DEAD and me.st != MatchSim.S.DONE:
			sim.step(); sim.events.clear(); gt = sim.time
			if me.st == MatchSim.S.NEST: continue
			if me.st == MatchSim.S.HELD: me.grabs = 0; me.struggle = 1.0
			g = G.PLAY; _dread(MatchSim.DT); _camera(1.0, MatchSim.DT); all += 1
			if rig.solid(cam.position): inside += 1; if demo.has("why") and inside % 4 == 1: print("IN eye solid ", rig.solid(me.pos + Vector3(0, .25, 0), .03), " st ", me.st, " p ", int(-me.pos.z), " bury %.1f pull %.2f y over ground %.2f" % [me.bury, rig._pull, cam.position.y - ground_h.call(cam.position.x, cam.position.z)])
			if rig._pull < .35:
				shut += 1
				if demo.has("why") and shut % 12 == 1: var L := me.pos + Vector3(0, .25, 0); print("SHUT at ", (me.pos).snappedf(.1), " to cam ", (cam_pos - me.pos).snappedf(.1), " eye solid ", rig.solid(L, .06), " ground ", snappedf(ground_h.call(me.pos.x, me.pos.z), .1), " trunk ", course.trunk_hit(L, .16) != Vector3.ZERO, " under ", me.under, " lift %.1f" % rig._lift)
			if rig.owner != had:
				if had == null and ended >= 0: gaps = minf(gaps, sim.time - ended)
				if rig.owner == null: ended = sim.time
				had = rig.owner
			var o := rig.owner
			if o == null: continue
			if o.target != me: wrong += 1
			var e: Array = by.get_or_add(o.kind, [0, 0, 0, 0, 0])
			if rig.frame < 1.0: continue
			var A := me.pos + Rig._dir(rig.steer) * 4.0; A.y = me.pos.y if me.st == MatchSim.S.SWIM else course.height(A.x, A.z)
			e[0] += 1; e[1] += int(_in_view(o.pos)); e[2] += int(_in_view(me.pos + Vector3(0, .15, 0))); e[3] += int(_in_view(A)); e[4] += int(o.pos.z > me.pos.z + 1.0)
			if demo.has("why") and not (_in_view(o.pos) and _in_view(me.pos + Vector3(0, .15, 0))) and e[0] % 4 == 0: print("OUT ", o.kind, " st ", o.st, " rel ", (o.pos - me.pos).snappedf(.1), " pull %.2f back %.1f/%.1f turn %.0f aim %.0f,%.0f free %.1f" % [rig._pull, rig._back, cam.position.distance_to(me.pos), rad_to_deg(rig._turn), rad_to_deg(rig._aim.x), rad_to_deg(rig._aim.y), rig.taken()])
			if demo.has("snap") and snaps.get(o.kind, 0) < int(demo.snap) and e[0] % 25 == 12: snaps[o.kind] = snaps.get(o.kind, 0) + 1; me.bot = true; world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); fx.t = sim.time; _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT); await _snap(o.kind * 10 + snaps[o.kind])
	print("frames ", all, "  lens in the scenery ", inside, "  squeezed right in ", shut, "  framed the wrong one ", wrong, "  shortest rest %.1f" % gaps)
	for k in by: var e: Array = by[k]; print(MatchSim.K.keys()[k], "  settled frames ", e[0], "  hunter in view %d%%  you %d%%  way ahead %d%%  (hunter behind you %d%%)" % [e[1] * 100 / maxi(1, e[0]), e[2] * 100 / maxi(1, e[0]), e[3] * 100 / maxi(1, e[0]), e[4] * 100 / maxi(1, e[0])])
	# Look all the way round while running: does the lizard keep its line?
	play(); me.st = MatchSim.S.RUN; g = G.PLAY; me.pos = Vector3(0, 0, -30); me.pos.y = course.height(0, -30); me.prev = me.pos; var yaw0 := 0.0; var drift := 0.0; var t := 0.0
	hud.stick = Vector2(0, -1); hud.stick_id = 1
	while t < 3.0:
		t += MatchSim.DT; me.safe = 9.0; hud.look_id = 2 if t > 1.0 and t < 2.0 else -1
		if hud.look_id == 2: rig.drag(Vector2(-24, 0), 640.0)
		hud.feed(me.input, rig.steer); sim.step(); sim.events.clear(); _camera(1.0, MatchSim.DT)
		if t < 1.0: yaw0 = me.yaw
		else: drift = maxf(drift, absf(wrapf(me.yaw - yaw0, -PI, PI)))
		if t > 1.98 and t < 2.02 or t > 2.52 and t < 2.56: print("t %.2f looking %.0f degrees round, lizard has turned at most %.1f" % [t, rad_to_deg(rig.look.x), rad_to_deg(drift)])
	get_tree().quit()

## Each hunter in turn, 8 m off: left, right, ahead, behind, 1.5 s each, over the real
## ambience. Record it with --write-movie and look at the two channels. --shot=hear
func _demo_hear() -> void:
	set_process(false); me.st = MatchSim.S.RUN; g = G.PLAY; me.pos = Vector3(0, course.height(0, -60), -60); me.prev = me.pos; watch = me
	cam_pos = me.pos + Vector3(0, 1, 2); cam.global_transform = Transform3D(Basis.IDENTITY, cam_pos); snd.start(); snd.score("chase"); cam_yaw = 0
	for kind in [1, 0, 2, 4, 3, 7]:
		for side in [Vector3(-8, 0, 0), Vector3(8, 0, 0), Vector3(0, 0, -8), Vector3(0, 0, 8)]:
			for f in 45:
				var dt := 1.0 / 30.0; snd.follow(dt, cam); snd.bed("surf", .2); snd.bed("wind", .22); snd.bed("gulls", .2); snd.bed("scurry", .4)
				var on := f < 38; snd.mood(1.0, 0.0, float(on)); snd.bed("pulse", snd.lock * Tune.HEARTBEAT_LEVEL)
				snd.hunt([[kind * 10 + int(side.x) + 100 + int(side.z) * 3, kind, 2, cam_pos + side, true]] if on else [])
				await get_tree().process_frame
	get_tree().quit()

## Going under, lying there and bursting out: --shot=bury --t=.3,.8,2,3.2 [--out3=1 to watch from outside]
func _demo_bury() -> void:
	var n := 0; var t := 0.0; me.st = MatchSim.S.RUN; me.dig = 1.0; g = G.PLAY; since = 9; me.bot = false; me.pos = Vector3(4, 0, -24); me.pos.y = course.height(4, -24); me.prev = me.pos
	while t < 1.0: t += MatchSim.DT; me.safe = 9.0; me.input.move = Vector2(0, .5); sim.step(); sim.events.clear(); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT)
	t = 0.0
	for w in String(demo.get("t", ".3,.8,2,3.2")).split(","):
		while t < float(w):
			t += MatchSim.DT; me.safe = 9.0; me.input.move = Vector2.ZERO; me.input.dig = t < 3.0; sim.step(); _events(); gt = sim.time; fx.t = sim.time; phys.step(MatchSim.DT); loose.step(MatchSim.DT); _dread(MatchSim.DT); _camera(1.0, MatchSim.DT)
			if demo.has("out3"): cam_pos = me.pos + Vector3(1.6, 1.0, 1.4); cam.look_at_from_position(cam_pos, me.pos)
			world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT); if demo.has("out3"): hud.gap = 0.0; hud.dig.visible = false
		await _snap(n); n += 1
	get_tree().quit()

## A contact sheet of one attack on the player: --shot=attack --kind=0 --t=<first..last offsets from the warning>
func _demo_attack() -> void:
	var kind := int(demo.get("kind", "0")); var n := 0; var t0 := -1.0; var ts := String(demo.get("t", "0,.2,.35,.5,.9,1.6")).split(",")
	while n < ts.size() and sim.time < 100:
		if kind in [2, 3, 4] and sim.time < 1.0 and me.st == MatchSim.S.RUN: me.pos = Vector3(0, 0, -(Course.ISLE_A + 13.0)); me.prev = me.pos
		if kind in [2, 3, 4]: me.hp = 1.0
		if kind >= MatchSim.K.CAT and t0 < 0 and sim.time > 2.5 and me.st == MatchSim.S.RUN and not demo.has("staged"): demo.staged = 1; me.bot = false; me.input = MatchSim.Inp.new(); me.vel = Vector3.ZERO; sim.stage(kind, me); me.pos.y = course.height(me.pos.x, me.pos.z); me.prev = me.pos
		if kind == 3 and t0 < 0 and sim.time > 1.5:
			for q in sim.preds: if q.kind == kind and q.st == 0: me.st = MatchSim.S.SWIM; me.pos = q.home + Vector3(1.2, 1.3, 1.6); me.prev = me.pos; q.t = 0; break
		sim.step(); _events(); fx.t = sim.time; gt = sim.time
		if me.st != MatchSim.S.NEST and g != G.PLAY and g != G.DEAD: g = G.PLAY; since = 9
		if me.st == MatchSim.S.HELD: me.struggle = 0
		me.bdig = 0; me.bleap = false
		for q in sim.preds:
			if q.target == me and q.kind != kind and t0 < 0: q.target = null; q.st = 0 if q.kind != MatchSim.K.HAWK else 3; q.t = 2.0
			if q.target == me and q.kind == kind and q.st == (3 if kind == 0 else 5 if kind == 4 else 1 if kind in [2, 3] else 2) and t0 < 0: t0 = sim.time
		_dread(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if t0 > 0 and sim.time - t0 >= float(ts[n]): await _snap(n); n += 1
	get_tree().quit()

## The course itself: --shot=fly --p=<progress> --x= --h=<height above ground> --yaw=<degrees> --pitch=
func _demo_fly() -> void:
	me.st = MatchSim.S.RUN; me.pos = Vector3(0, -50, 0); sim.herd = null; g = G.PLAY; hud.visible = false; var x := float(demo.get("x", "0")); var z := -float(demo.get("p", "20"))
	cam_pos = Vector3(x, course.height(x, z) + float(demo.get("h", "1.2")), z); cam.position = cam_pos; cam.rotation = Vector3(deg_to_rad(float(demo.get("pitch", "0"))), deg_to_rad(float(demo.get("yaw", "0"))), 0); _draw_all(1.0, .03); cam.position = cam_pos
	for i in 40: world.update(cam, sim.time, .05); gale.shade(world, .05)
	RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()

## Portrait of the hero lizard on the sand, for judging the model: --shot=face --view=0..2
func _demo_face() -> void:
	me.st = MatchSim.S.RUN; me.dig = 1.0; me.pos = Vector3(4, 0, -16); me.pos.y = course.height(4, -16); me.prev = me.pos; me.vel = Vector3(0, 0, -.5); me.yaw = 0; me.pyaw = 0; g = G.PLAY; sim.herd = null; gt = 2.0; me.leg = int(demo.get("leg", "0")); me.tail = not demo.has("notail")
	var v := int(demo.get("view", "0")); var o: Vector3 = [Vector3(1.0, .42, -1.35), Vector3(-1.3, .55, .1), Vector3(.35, .75, 1.7)][v]
	cam_pos = me.pos + o; cam.fov = 48; cam.look_at_from_position(cam_pos, me.pos + [Vector3(0, .22, -.45), Vector3(0, .15, 0), Vector3(0, .15, -.2)][v]); _draw_all(1.0, .03); hud.visible = false
	world.update(cam, sim.time, 1.0); gale.shade(world, 1.0); RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(demo.get("out", "user://shot.png")); get_tree().quit()

## Frames after a named event: --shot=event --name=brother --t=-.1,.3,1 [--slow=0]
func _demo_event() -> void:
	var n := 0; var ts := String(demo.get("t", "0,.4,1,2")).split(","); var t0 := -1.0; var skip := int(demo.get("skip", "0"))
	while n < ts.size() and sim.time < 120:
		sim.step(); me.safe = maxf(me.safe, .5); me.bdig = 0
		if me.st != MatchSim.S.NEST and g != G.PLAY and g != G.DEAD: g = G.PLAY; since = 9
		for e in sim.events: if e.t == demo.name and (e.who == me.id or demo.has("any")) and t0 < 0: skip -= 1; if skip < 0: t0 = sim.time
		_events(); fx.t = sim.time; gt = sim.time; phys.step(MatchSim.DT); world.live(MatchSim.DT); flashl.light_energy = maxf(0, flashl.light_energy - 2.0); _dread(MatchSim.DT); shade = maxf(0, shade - MatchSim.DT)
		if t0 > 0 or sim.time < .5 or int(sim.time * 30) % 3 == 0: _camera(1.0, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if t0 > 0 and sim.time - t0 >= float(ts[n]): await _snap(n); n += 1
	print("event ", demo.name, " at ", t0); get_tree().quit()

## The hunter picks the player: --shot=arrow --t=<seconds relative to impact>
func _demo_arrow() -> void:
	var n := 0; var ts := String(demo.get("t", "-.9,-.15,.25,.7")).split(","); var hit := -1.0; var go := float(demo.get("at", "26"))
	while n < ts.size() and sim.time < 90:
		var h := sim.hunter
		if h.st == 0: h.t = maxf(h.t, .5) if sim.time < go else h.t
		sim.step(); _events(); fx.t = sim.time; gt = sim.time; me.safe = 3.0
		if me.st != MatchSim.S.NEST and g != G.PLAY and g != G.DEAD: g = G.PLAY; since = 9
		if h.st == 1 and hit < 0: h.target = me; hit = sim.time + h.t + Tune.ARROW_FLIGHT
		if h.st == 1 and h.t < .5: h.aim = me.pos + Vector3(2.5, 0, -11); h.aim.y = course.height(h.aim.x, h.aim.z)
		_dread(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if hit > 0 and sim.time >= hit + float(ts[n]): await _snap(n); n += 1
	get_tree().quit()

## A real run, filmed: --shot=replay --kind=<killer> --t=<ticks from the kill> [--hunt=1] [--film=1]
## Also checks the tape against the match it came from.
func _demo_replay() -> void:
	var kind := int(demo.get("kind", "0")); var truth := {}; var ts := String(demo.get("t", "-60,-15,-3,3,14")).split(","); var dt := MatchSim.DT; var bird_ := demo.has("hunt"); set_process(false)
	if bird_: _hunt(HawkBot.new(2, int(demo.get("seed", "3"))))
	else: g = G.PLAY; since = 9; cine.stop()
	var secs := 0.0
	while secs < 170.0 and g == G.PLAY and not (bird_ and bird.body.eaten >= 1 and secs > 5.0 and bird.st != 4):
		secs += dt
		if me:
			if me.st == MatchSim.S.NEST: me.dig = 1.0
			if kind in [2, 3, 4] and secs < .2: me.pos = Vector3(0, 0, -(Course.ISLE_A + 13.0)); me.prev = me.pos
			if kind == 7 and secs < .2: me.pos = Vector3(0, 0, -(Course.ROCK + 40.0)); me.pos.y = course.height(0, me.pos.z); me.prev = me.pos
			me.safe = 0.0; me.grabs = maxi(me.grabs, 2) if me.st != MatchSim.S.HELD else me.grabs
			for q in sim.preds: if q.target == me and q.kind != kind: q.target = null; q.st = 3 if q.kind == MatchSim.K.HAWK else 0; q.t = 2.0
			if kind == 6 and sim.hunter.st > 0: sim.hunter.target = me; sim.hunter.aim = me.pos
			if kind == 7 and me.driver: for b in sim.boulders: if b.path.size() > 30 and me.driver: var W: Vector4 = b.path[30]; me.pos = Vector3(W.x, 0, W.z); me.pos.y = course.height(W.x, W.z); me.prev = me.pos; me.vel = Vector3.ZERO; me.driver = null; me.input = MatchSim.Inp.new()
			if kind != 0: me.bdig = 0
			if kind >= MatchSim.K.CAT and secs > 2.0 and me.driver:      # stand still where it is about to come
				me.driver = null; me.input = MatchSim.Inp.new(); me.vel = Vector3.ZERO; sim.stage(kind, me); me.pos.y = course.height(me.pos.x, me.pos.z); me.prev = me.pos
		_tick_demo(truth)
	for i in 40: _tick_demo(truth)
	print("ended by ", me.killer if me else -1, " after %.1f s, eaten " % secs, bird.body.eaten if bird else 0)
	var ok := replay.ready_best() if bird_ else replay.ready_for(me.id)
	if not ok: print("nothing to replay"); get_tree().quit(); return
	replay.start(); var n := 0; var worst := 0.0; var cmp := 0; var lost := 0; var seen := 0; var steps := 0; var inside := 0; var us := 0
	while replay.step(1.0 / 60.0):
		steps += 1; var f: Dictionary = replay.clip[int(replay.at)]; var T: Dictionary = truth[int(round(f.time * 30.0))]
		if absf(replay._pup.time - f.time) < .02:
			for id in f.r: worst = maxf(worst, T.r[id].distance_to(replay._pup.runners[id].pos)); cmp += 1
			for id in f.q: worst = maxf(worst, T.q[id].distance_to(replay._pup.preds[id].pos)); cmp += 1
		seen += int(not _in_view(replay._l)); inside += int(rig.solid(cam.global_position) and replay.kind != 6)
		if replay.at > 2 and _in_view(replay._pup.runners[replay.who].pos) == false: lost += 1
		if n < ts.size() and replay.at >= replay.hit + float(ts[n]): hud._process(dt); await _snap(n); n += 1
	replay.stop()
	print("REPLAY kind ", replay.kind, " hunter ", replay.by, " compared ", cmp, " worst error %.5f m  victim out of picture %d of %d  camera inside something %d  watched %.1f s" % [worst, lost, steps, inside, steps / 60.0])
	if demo.has("film"):
		RenderingServer.render_loop_enabled = true; film.want = true
		if demo.film == "sound":        # headless: hear it through at its own speed, keep the recording
			film.want = false; film.listen(); replay.start(); var was := Time.get_ticks_usec(); await get_tree().process_frame
			while true:
				var now := Time.get_ticks_usec(); if not replay.step((now - was) / 1e6): break
				was = now; await get_tree().process_frame
			replay.stop(); film.heard(); DirAccess.make_dir_recursive_absolute(Film.DIR); film._wav.save_to_wav(Film.DIR + "/sound.wav"); print("film sound ", film._wav.get_length()); get_tree().quit(); return
		film._make(); while film.busy: await get_tree().process_frame
		print("film frames ", DirAccess.get_files_at(Film.DIR).size())
	get_tree().quit()

func _tick_demo(truth: Dictionary) -> void:
	sim.step(); var T := {r = {}, q = {}}
	for r in sim.runners: T.r[r.id] = r.pos
	for q in sim.preds: T.q[q.id] = q.pos
	truth[int(round(sim.time * 30.0))] = T
	replay.tape.add(sim, bird.pos if bird else me.pos); _events(); fx.t = sim.time; gt = sim.time; phys.step(MatchSim.DT); loose.step(MatchSim.DT); _dread(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); replay.tape.see(self)

## Any map, played by a bot in your place: --shot=arena --map=resort --t=5,20 [--seed=1] [--look=x,y,z,tx,ty,tz] [--who=k]
func _demo_arena() -> void:
	set_process(false); play(); sim = map.rules(int(demo.get("seed", "5")), 1, course); _sky(5); me = sim.runners[0]; watch = me; me.bot = true; me.skill = .9; _bodies(); var n := 0; g = G.PLAY; since = 9; rig.steer = me.yaw; cam_pos = me.pos + Vector3(0, 1, 2)
	if demo.has("who"): watch = sim.runners[int(demo.who)]
	for t in String(demo.get("t", "6")).split(","):
		while sim.time < float(t) and not sim.over:
			if demo.has("drop") and sim.time > 3.0: var dv := String(demo.drop).split(","); demo.erase("drop"); me.pos = Vector3(float(dv[0]), float(dv[1]), float(dv[2])); me.prev = me.pos; me.peak = -99.0
			if demo.has("end") and sim.time > 3.0: demo.erase("end"); sim.limit = sim.time
			if demo.has("stage"): sim.show(String(demo.stage), me)
			sim.step(); replay.tape.add(sim, me.pos); _events(); fx.t = sim.time; since += MatchSim.DT
			if sim.time > float(t) - 3.0: gt = sim.time; phys.step(MatchSim.DT); loose.step(MatchSim.DT); _dread(MatchSim.DT); _camera(1.0, MatchSim.DT); world.update(cam, sim.time, MatchSim.DT); gale.shade(world, MatchSim.DT); _draw_all(1.0, MatchSim.DT); hud._process(MatchSim.DT)
		if demo.has("look"):
			var v := String(demo.look).split(","); var o := Vector3.ZERO
			if v.size() == 7: for q in sim.preds: if q.kind == int(v[6]): o = q.pos      # round the first of this kind of hunter
			if v.size() == 7 and int(v[6]) == 12: o = sim.cart.pos
			if v.size() == 7 and int(v[6]) == 14: o = sim.home(me)
			if v.size() == 7 and int(v[6]) == 13: for r in sim.runners: if r.side == 1 and r.st == MatchSim.S.RUN: o = r.pos
			if v.size() == 7 and int(v[6]) == 99 and sim.goal.leader(sim): o = sim.goal.leader(sim).pos
			if v.size() == 7 and int(v[6]) == 98: o = watch.pos
			var A := o + Vector3(float(v[0]), float(v[1]), float(v[2])); var B := o + Vector3(float(v[3]), float(v[4]), float(v[5]))
			if v.size() == 7 and int(v[6]) == 15: var h: Burrow = sim._den(me).hole; A = h.at(float(v[0]), float(v[1])) + Vector3(0, float(v[2]), 0); B = h.at(float(v[3]), float(v[4])) + Vector3(0, float(v[5]), 0)      # in, across, up
			cam_pos = A; cam.look_at_from_position(A, B); world.update(cam, sim.time, 1.0); gale.shade(world, 1.0); _draw_all(1.0, MatchSim.DT)
		await _snap(n); n += 1
	if demo.has("load"): RenderingServer.render_loop_enabled = true; await _load_report()
	get_tree().quit()

## Swaps maps back and forth and reports what is left behind: --shot=maps
func _demo_maps() -> void:
	set_process(false); _menu(); since = 1; for k in 30: _process(MatchSim.DT)
	await _snap(0)
	if demo.has("end"): play(); sim.runners[0].st = MatchSim.S.RUN; for k in 200: _process(MatchSim.DT)
	if demo.has("end"): sim.kill(me, 0); for k in 14: _process(MatchSim.DT)
	if demo.has("end"): replay.stop(); for k in 25: _process(MatchSim.DT)
	if demo.has("end"): replay.stop(); await _snap(1); get_tree().quit(); return
	for i in 8:
		change_map(maps[(i + 1) % maps.size()].id); since = 1; for k in 30: _process(MatchSim.DT)
		RenderingServer.render_loop_enabled = true; for k in 2: await get_tree().process_frame
		RenderingServer.render_loop_enabled = false
		print("MAP ", map.id, "  nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "  objects ", Performance.get_monitor(Performance.OBJECT_COUNT), "  memory %.1f MB  video %.1f MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
		if i < 2: play(); for k in 90: _process(MatchSim.DT)
		if i < 2: await _snap(i + 1)
	get_tree().quit()
