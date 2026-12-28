class_name Tape extends RefCounted
## The last few seconds of the match as it was: where every animal nearby stood and
## what it was doing, tick by tick, and everything that happened. Playing a tape
## puts those numbers back; nothing is worked out again, so nothing can differ.
const R := ["st", "pos", "prev", "vel", "yaw", "pyaw", "leap", "bury", "stamina", "noise", "tail", "leg", "under", "struggle", "held_t", "killer", "roll_t", "lunge_t", "stun", "below"]
const E := ["st", "pos", "prev", "vel", "yaw", "t", "gait", "swim", "air", "by"]
const Q := ["kind", "st", "t", "pos", "prev", "vel", "yaw", "pyaw", "home", "aim", "phase", "face", "energy"]
const B := ["pos", "prev", "vel", "r", "roll", "live", "going", "on", "gpos", "t"]
const NEAR := 60.0

var frames: Array = []
var keep := 7.0                 # seconds

static func grab(o: Object, names: Array) -> Array:
	var a := []; a.resize(names.size())
	for i in names.size(): a[i] = o.get(names[i])
	return a
static func put(o: Object, names: Array, a: Array) -> void:
	for i in names.size(): o.set(names[i], a[i])

func clear() -> void: frames.clear()

## One tick, just stepped. Call before its events are thrown away.
func add(sim: MatchSim, at: Vector3) -> void:
	var f := {time = sim.time, ev = sim.events.duplicate(), r = {}, q = {}, e = {}, b = [], s = []}; var far := NEAR * NEAR
	for r in sim.runners:
		if r.st == MatchSim.S.NEST or r.pos.distance_squared_to(at) > far: continue
		var a := [r.pos, r.held_by.id if r.held_by else -1, r.rolled_by.id if r.rolled_by else -1, [r.mate is Herd.Ex, r.mate.id] if r.mate else null]; a.append(grab(r, R)); f.r[r.id] = a
	for q in sim.preds:
		if q.pos.distance_squared_to(at) > far * 2.0 and q.target == null: continue
		var b: HawkBody = q.body as HawkBody
		f.q[q.id] = [q.target.id if q.target else -1, q.extra.id if q.extra else -1, [b.stamina, b.flapping, b.lined, q.input.move.x, b.gone] if b else null, grab(q, Q)]
	if sim.herd:
		for e in sim.herd.all: if e.pos.distance_squared_to(at) < far: f.e[e.id] = [e.holder.id if e.holder else -1, grab(e, E)]
		for s in sim.herd.strikes: f.s.append([s.t, s.aim, s.pos, s.prev])
		f.fall = sim.herd.shells.map(func(s): return [s.t, s.at])
	for b in sim.boulders: f.b.append([grab(b, B), b.path.duplicate() if b.on and b.gpos.distance_squared_to(at) < far * 2.0 else []])
	var h := sim.hunter; f.h = [h.st, h.t, h.pos, h.yaw, h.aim, h.stand]; f.more = sim.film(); f.sky = sim.weather.film()
	frames.append(f)
	while frames.size() > keep * 30.0: frames.pop_front()

## How it looked, added to the newest tick once it has been drawn.
func see(m: Node3D) -> void:
	if frames.is_empty(): return
	var f: Dictionary = frames.back(); var ph: Phys = m.phys; var rg := {}
	for k in ph.rags: var r: Phys.Rag = ph.rags[k]; rg[k] = [r.p.duplicate(), r.up, r.size, r.vary, r.still, r.born, r.frame]
	f.look = {gt = m.gt, stride = m.stride.duplicate(), jolt = m.jolt.duplicate(), rags = rg, laid = ph.laid.duplicate(), gone = ph.gone.duplicate(), holes = m.world.relief.holes.duplicate(), beat = m.beat, lean = m.lean,
		tails = m.tails.map(func(t): return t.duplicate()), cine = [m.cine.on, m.cine.ta, m.cine.tb, m.cine.bird, m.cine.o, m.cine.hit_a, m.cine.hit_b], bodies = _bodies(m)}

static func _bodies(m: Node3D) -> Dictionary:
	var o := {}
	for i in m.bodies.size(): if m.bodies[i].seen: o[i] = copy(m.bodies[i])
	return o
static func copy(b: Serpent.Body) -> Serpent.Body:
	var o := Serpent.Body.new(); o.trail = b.trail.duplicate(); o.pts = b.pts.duplicate(); o.dist = b.dist; o.gape = b.gape; o.rear = b.rear; o.wrap = b.wrap; o.lunge = b.lunge; o.prey = b.prey; o.out = b.out; o.seen = b.seen; return o

## A stand-in match that only ever holds what was recorded.
static func puppet(sim: MatchSim) -> MatchSim:
	var s: MatchSim = sim.get_script().new(-1, 0, sim.course); s.weather = Weather.new(sim.weather.kind)
	for i in sim.runners.size(): var r := MatchSim.Runner.new(); r.id = i; r.name = sim.runners[i].name; s.runners.append(r)
	for i in sim.preds.size(): var q := MatchSim.Pred.new(); q.id = i; q.kind = sim.preds[i].kind; q.body = HawkBody.new() if sim.preds[i].body else null; s.preds.append(q)
	for i in sim.boulders.size(): s.boulders.append(MatchSim.Boulder.new())
	if sim.herd:
		s.herd = Herd.new(null, s, 0)
		for i in sim.herd.all.size(): var e := Herd.Ex.new(); e.id = i; s.herd.all.append(e)
		for i in sim.herd.strikes.size(): s.herd.strikes.append(Herd.Strike.new())
		for i in sim.herd.shells.size(): s.herd.shells.append(Herd.Shell.new())
	return s

static func pose(s: MatchSim, f: Dictionary, al: float) -> void:
	s.time = f.time - MatchSim.DT * (1.0 - al); s.events = f.ev
	for r in s.runners:
		var a: Variant = f.r.get(r.id)
		if a == null: r.st = MatchSim.S.NEST; r.pos = Vector3(0, -500, 0); r.prev = r.pos; continue
		put(r, R, a[4]); r.held_by = s.preds[a[1]] if a[1] >= 0 else null; r.rolled_by = s.runners[a[2]] if a[2] >= 0 else null
		r.mate = null if a[3] == null else s.herd.all[a[3][1]] if a[3][0] and s.herd else s.runners[a[3][1]]
	for q in s.preds:
		var a: Variant = f.q.get(q.id)
		if a == null: q.st = 0; q.pos = Vector3(0, -500, 0); q.prev = q.pos; q.target = null; q.extra = null; continue
		put(q, Q, a[3]); q.target = s.runners[a[0]] if a[0] >= 0 else null; q.extra = s.herd.all[a[1]] if a[1] >= 0 and s.herd else null
		if a[2]: var b: HawkBody = q.body; b.stamina = a[2][0]; b.flapping = a[2][1]; b.lined = a[2][2]; q.input.move.x = a[2][3]; b.gone = a[2][4]
	if s.herd:
		for e in s.herd.all:
			var a: Variant = f.e.get(e.id)
			if a == null: e.st = Herd.H.TAKEN; continue
			put(e, E, a[1]); e.holder = s.runners[a[0]] if a[0] >= 0 else null
		for i in f.s.size(): var k: Herd.Strike = s.herd.strikes[i]; var a: Array = f.s[i]; k.t = a[0]; k.aim = a[1]; k.pos = a[2]; k.prev = a[3]
		for i in f.fall.size(): s.herd.shells[i].t = f.fall[i][0]; s.herd.shells[i].at = f.fall[i][1]
	for i in f.b.size(): put(s.boulders[i], B, f.b[i][0]); s.boulders[i].path.assign(f.b[i][1])
	var h := s.hunter; h.st = f.h[0]; h.t = f.h[1]; h.pos = f.h[2]; h.yaw = f.h[3]; h.aim = f.h[4]; h.stand = f.h[5]
	s.show_film(f.more); s.weather.show_film(f.sky)
