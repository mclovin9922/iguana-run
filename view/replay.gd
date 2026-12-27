class_name Replay extends RefCounted
## Plays a tape back from the hunter's side. The only place in the game where time
## slows down. The match it came from waits, untouched, until this is over.
var main: Node3D
var tape := Tape.new()          # always running
var best: Dictionary = {}       # the hawk's finest kill so far: {frames, who, by, score}
var on := false
var ran := false                # already shown for this ending
var clip: Array = []            # the ticks being shown
var at := 0.0                   # where we are in them, in ticks
var hit := 0                    # the tick it happens on
var who := -1                   # the victim
var by := -1                    # the hunter, if it is an animal
var kind := -1
var rock := -1
var quiet := false              # no sound: frames for the shared film are being made
var _tick := -1
var _pup: MatchSim
var _was: Dictionary = {}       # how the real match looked, to go back to
var _c := Vector3.ZERO
var _l := Vector3.ZERO
var _f := Vector3.FORWARD
var _cut := true
var _wide := 0.0

func reset() -> void:
	if on: stop()
	tape.clear(); best = {}; ran = false; clip = []; _pup = null

## Finds the death on the tape and trims to what led up to it.
func ready_for(id: int) -> bool:
	var F := tape.frames
	for i in range(F.size() - 1, -1, -1):
		for e in F[i].ev: if e.t == "death" and e.who == id: return _trim(F, i, id, e.x)
	return false

func _trim(F: Array, i: int, id: int, k: int, pred := -1) -> bool:
	var a := maxi(0, i - int(Tune.REPLAY_SECONDS * 30)); clip = F.slice(a, mini(F.size(), i + int(Tune.REPLAY_AFTER * 30))); hit = i - a; who = id; kind = k; by = pred; rock = -1
	while clip and (not clip[0].r.has(id) or not clip[0].has("look")): clip.pop_front(); hit -= 1
	if hit < 5: clip = []; return false
	var P: Vector3 = clip[hit].r[id][0]; var bd := 14.0
	if by < 0 and (k <= MatchSim.K.SEALION or k == MatchSim.K.CAT):
		for j in range(hit, maxi(-1, hit - 90), -1):
			if clip[j].r.has(id) and clip[j].r[id][1] >= 0: by = clip[j].r[id][1]; break
			for q in clip[j].q: if clip[j].q[q][3][0] == k and clip[j].q[q][0] == id and by < 0: by = q
			if by >= 0: break
	if k == MatchSim.K.BOULDER:
		for j in clip[hit].b.size(): var b: Array = clip[hit].b[j][0]; var d: float = b[0].distance_to(P); if b[5] and d < bd: bd = d; rock = j
	return true

## A kill by the hawk somebody is flying. The best one is kept for the end.
func ate(id: int, bird: int) -> void:
	var F := tape.frames; var n := F.size() - 1; var g := n
	while g > 0 and F[g].r.has(id) and F[g].r[id][1] == bird: g -= 1
	if n - g < 3 or g < 20: return
	var q: Array = F[g].q[bird][3]; var fast: float = q[5].length(); var up: float = F[n].q[bird][3][3].y - F[g].r[id][0].y if F[g].r.has(id) else 0.0
	var s := fast + up * .5
	if s <= best.get("score", 0.0): return
	# From just before the strike; a long climb is cut out of the middle
	var part := F.slice(maxi(0, g - int(Tune.REPLAY_BIRD_BEFORE * 30)), n + 1); var h := mini(g, int(Tune.REPLAY_BIRD_BEFORE * 30))
	if n - g > 75: part = part.slice(0, h + 40) + part.slice(part.size() - 30)
	best = {frames = part, hit = h, who = id, by = bird, score = s}

func ready_best() -> bool:
	if best.is_empty(): return false
	clip = best.frames; hit = best.hit; who = best.who; by = best.by; kind = MatchSim.K.HAWK; rock = -1; return true

func start(silent := false) -> void:
	if clip.is_empty(): return
	var m := main; quiet = silent
	if not on:
		_was = {sim = m.sim, me = m.me, watch = m.watch, bird = m.bird, stride = m.stride, jolt = m.jolt, tails = m.tails, bodies = m.bodies, gt = m.gt, holes = m.world.relief.holes.duplicate(), rags = m.phys.rags, laid = m.phys.laid, gone = m.phys.gone,
			cam = m.cam_pos, beat = m.beat, lean = m.lean, cine = [m.cine.on, m.cine.ta, m.cine.tb, m.cine.bird, m.cine.o, m.cine.hit_a, m.cine.hit_b, m.cine.body], shock = m.shock, yaw = m.cam_yaw, step = m.half}
	if _pup == null or _pup.runners.size() != _was.sim.runners.size() or _pup.preds.size() != _was.sim.preds.size(): _pup = Tape.puppet(_was.sim)
	on = true; ran = true; at = 1.0; _tick = -1; _cut = true; m.fx.clear(); m.world.tracks.wipe(); m.phys.life.fill(0); m.world.replayed(true)
	var L: Dictionary = clip[0].look; m.phys.hold = true; _in()
	m.stride = L.stride.duplicate(); m.tails = L.tails.map(func(t): return t.duplicate()); m.half = {}; m.beat = L.beat; m.lean = L.lean; m.bodies = [] as Array[Serpent.Body]
	for i in _pup.preds.size(): m.bodies.append(Tape.copy(L.bodies[i]) if L.bodies.has(i) else Serpent.Body.new())
	m.cine.body = Serpent.Body.new(); _out()

func stop() -> void:
	if not on: return
	var m := main; on = false; quiet = false; m.fx.clear(); m.world.tracks.wipe(); m.phys.life.fill(0); m.phys.hold = false
	m.stride = _was.stride; m.jolt = _was.jolt; m.tails = _was.tails; m.bodies = _was.bodies; m.gt = _was.gt; m.world.relief.holes.assign(_was.holes); m.phys.rags = _was.rags; m.phys.laid = _was.laid; m.phys.gone = _was.gone; m.phys.acc = 0.0
	m.cam_pos = _was.cam; m.beat = _was.beat; m.lean = _was.lean; m.shake = 0.0; m.shock = _was.shock; m.cam_yaw = _was.yaw; m.half = _was.step; m.world.replayed(false)
	var c: Array = _was.cine; m.cine.on = c[0]; m.cine.ta = c[1]; m.cine.tb = c[2]; m.cine.bird = c[3]; m.cine.o = c[4]; m.cine.hit_a = c[5]; m.cine.hit_b = c[6]; m.cine.body = c[7]
	_was = {}

# While drawing, the puppet stands where the match does and nobody is "you".
func _in() -> void: main.sim = _pup; main.me = null; main.watch = null; main.bird = null
func _out() -> void: main.sim = _was.sim; main.me = _was.me; main.watch = _was.watch; main.bird = _was.bird

## How fast time runs: slow through the moment itself.
func rate() -> float:
	var s := (at - hit) / 30.0; return lerpf(1.0, Tune.REPLAY_SLOW, smoothstep(-Tune.REPLAY_SLOW_FROM - .15, -Tune.REPLAY_SLOW_FROM, s) * (1.0 - smoothstep(Tune.REPLAY_SLOW_TO, Tune.REPLAY_SLOW_TO + .2, s)))
func over() -> bool: return at >= clip.size() - 1.02

## Moves on by dt seconds of watching. False when there is no more.
func step(dt: float) -> bool:
	if over(): return false
	var m := main; var sd := dt * rate(); at = minf(at + sd * 30.0, clip.size() - 1.01); _in()
	var k := int(at); var al := at - k
	while _tick < k:
		_tick = maxi(_tick + 1, 1 if _tick < 0 else 0); Tape.pose(_pup, clip[_tick], 0.0); _pup.events = clip[_tick].ev.duplicate(); m.fx.t = _pup.time; m._events()
	Tape.pose(_pup, clip[k], al); var L: Dictionary = _look(k); var N: Dictionary = _look(mini(k + 1, clip.size() - 1))
	m.gt = lerpf(L.gt, N.gt, al) if N.gt - L.gt < .2 else L.gt; m.jolt = L.jolt.duplicate(); m.phys.laid = L.laid; m.phys.gone = L.gone; m.world.relief.holes.assign(L.holes); _rags(L.rags, N.rags, al)
	var c: Array = L.cine; m.cine.on = c[0]; m.cine.ta = c[1] + al / 30.0; m.cine.tb = c[2] + al / 30.0; m.cine.bird = c[3]; m.cine.o = c[4]; m.cine.hit_a = c[5]; m.cine.hit_b = c[6]
	m.fx.t = _pup.time; m.phys.step(sd); m.shake = maxf(0, m.shake - sd * 2.2); m.shock = 0.0; m.hushed = 0.0; m.shade = 0.0; m.low = 0.0; m.gasp = 0.0; m.dread = 0.0
	m.flashl.light_energy = move_toward(m.flashl.light_energy, 0.0, sd * 60.0)
	_camera(al, dt); m.world.update(m.cam, _pup.time, dt); m._draw_all(al, sd)
	if not quiet: m._beds(dt); m.snd.follow(dt, m.cam)
	_out(); return true

func _look(k: int) -> Dictionary:
	while k > 0 and not clip[k].has("look"): k -= 1
	return clip[k].look

func _rags(a: Dictionary, b: Dictionary, al: float) -> void:
	var o := {}
	for k in b:
		var q: Array = b[k]; var p: Array = a.get(k, q); var r := Phys.Rag.new(); r.p = PackedVector3Array([p[0][0].lerp(q[0][0], al), p[0][1].lerp(q[0][1], al), p[0][2].lerp(q[0][2], al)]); r.q = r.p
		r.up = p[1].slerp(q[1], al).normalized() if p[1].dot(q[1]) > -.99 else q[1]; r.size = q[2]; r.vary = q[3]; r.still = 0.0; r.born = q[5]; o[k] = r
	main.phys.rags = o

# --- The hunter's side ----------------------------------------------------
func _camera(al: float, dt: float) -> void:
	var m := main; var cam: Camera3D = m.cam; var V := _pup.runners[who].prev.lerp(_pup.runners[who].pos, al) if _pup.runners[who].st != MatchSim.S.NEST else _l; V.y += .2
	var vs: Vector2 = cam.get_viewport().get_visible_rect().size; var tall := vs.y > vs.x; var far := 1.35 if tall else 1.0; var fov := 72.0 if tall else 52.0; var c: Vector3; var eye := V; var look := V; var fast := 7.0; var s := (at - hit) / 30.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var q: MatchSim.Pred = _pup.preds[by] if by >= 0 else null; var K := q.prev.lerp(q.pos, al) if q else V
	if q and K.y < -400.0: q = null
	var other := _pup.culprit(kind, _pup.runners[who]) if q == null else Vector3.INF; var it := other != Vector3.INF and other.distance_to(V) < 40.0
	if it: K = other
	if q or rock >= 0 or it:
		if rock >= 0: var b := _pup.boulders[rock]; K = b.prev.lerp(b.pos, al) if b.live else b.gpos
		var f := V - K; f.y = 0
		if f.length() < .9: f = _f
		elif f.length() < 60.0: _f = _f.slerp(f.normalized(), 1.0 - exp(-dt * 6.0)).normalized() if not _cut and absf(_f.dot(f.normalized())) < .999 else f.normalized()
		f = _f; var side := Vector3(-f.z, 0, f.x)
		if q and q.st in [4, 9] or q and _pup.runners[who].held_by == q: f = f.rotated(Vector3.UP, clampf(s + .2, 0, 1.2) * .5); side = Vector3(-f.z, 0, f.x)
		match kind:
			MatchSim.K.SNAKE: c = K - f * 2.3 * far + side * .85 + Vector3(0, .85, 0); eye = K + Vector3(0, .35, 0); look = K.lerp(V, .75)
			MatchSim.K.HAWK, MatchSim.K.FALL:
				var g := (V - K).normalized() if K.distance_to(V) > 2.0 else f; c = K - g * 2.8 * far + Vector3(0, .9, 0) + side * 1.7; eye = K + Vector3(0, .3, 0); look = K.lerp(V, .7); fast = 11.0
			MatchSim.K.EEL: c = K - f * 1.6 * far + side * .7 + Vector3(0, .6, 0); eye = K + Vector3(0, .3, 0); look = K.lerp(V, .8)
			MatchSim.K.CAT: c = K - f * 2.6 * far + side * 1.8 + Vector3(0, 5.6, 0); eye = K + Vector3(0, 4.2, 0); look = K.lerp(V, .85)
			MatchSim.K.CART: c = V + f * 2.2 * far + side * 3.4 + Vector3(0, 1.1, 0); eye = V + Vector3(0, .5, 0); look = V.lerp(K, .22)
			MatchSim.K.FOOT: c = V - f * 4.0 * far + side * 4.6 + Vector3(0, 2.8, 0); eye = V + Vector3(0, .6, 0); look = K.lerp(V, .85)
			MatchSim.K.BOULDER: c = K - f * 4.4 * far + side * 3.0 + Vector3(0, 3.6, 0); eye = K + Vector3(0, 2.0, 0); look = K.lerp(V, .6)
			_: c = K - f * 4.6 * far + side * 1.1 + Vector3(0, 1.0, 0); eye = K + Vector3(0, .5, 0); look = K.lerp(V, .7)
		if q and q.kind == MatchSim.K.HAWK and K.distance_to(V) > 26.0: c = V + (K - V).normalized() * 9.0 * far; eye = V; look = V      # still a speck: wait beside the victim
	elif kind == MatchSim.K.ARROW and m.world.bow() != Vector3.ZERO:
		var B: Vector3 = m.world.bow(); var d := (V - B).normalized(); c = B + d * .8 + Vector3(0, .12, 0); fov = clampf(rad_to_deg(2.0 * atan(4.2 * far / maxf(B.distance_to(V), 1.0))), 6.0, 60.0); eye = c; fast = 20.0
	else:
		var a := 2.4 + s * .28; c = V + Vector3(sin(a) * 3.2 * far, 1.7, cos(a) * 3.2 * far)
	var sea: float = m.course.sea(c.x, c.z, _pup.time) if m.course.has_sea(c.x, -c.z) else -99.0
	if sea > -90.0:
		if kind in [MatchSim.K.SHARK, MatchSim.K.SEALION, MatchSim.K.EEL, MatchSim.K.DROWN]: c.y = minf(c.y, sea - .55); look.y = minf(look.y, sea - .3)
		elif c.y < sea + .35: c.y = sea + .35
	if kind != MatchSim.K.ARROW: c.y = maxf(c.y, m.ground_h.call(c.x, c.z) + .3)
	if _cut or c.distance_to(_c) > 14.0: _c = c; _l = look; _cut = false
	var k := 1.0 - exp(-dt * fast); _c = _c.lerp(c, k); _l = _l.lerp(look, 1.0 - exp(-dt * 12.0)); var lens := _c
	if kind != MatchSim.K.ARROW:
		for i in 8:
			if not m.rig.solid(eye, .06): break
			eye.y += .15
		lens = eye.lerp(_c, m.rig.open(eye, _c))
		for i in 8:
			if not m.rig.solid(lens, .05): break
			lens = lens.lerp(eye, .22)
	_wide = fov if kind == MatchSim.K.ARROW else lerpf(_wide if _wide else fov, fov - 10.0 * smoothstep(-Tune.REPLAY_SLOW_FROM, .1, s), k)
	var sh: float = m.shake * m.shake * .10; var gt: float = m.gt; var o := Vector3(sin(gt * 47), sin(gt * 53 + 1), sin(gt * 41 + 2)) * sh
	if lens.distance_to(_l) < .05: _l = lens + _f
	cam.fov = _wide; m.cam_pos = lens; cam.look_at_from_position(lens, _l + o); m.cam_yaw = cam.global_rotation.y
