class_name MatchSim extends RefCounted
## Authoritative match rules at a fixed 30 Hz. Rendering reads it and never
## writes to it; players only touch `runners[i].input`. Bots fill every seat
## that has no human, so a server can run this file as is.

const DT := 1.0 / 30.0
const SEATS := 100

enum S { NEST, RUN, SWIM, HELD, DEAD, DONE }
enum K { SNAKE, HAWK, SHARK, EEL, SEALION }
const KILLER := ["a racer snake", "a hawk", "a reef shark", "a moray eel", "a sea lion"]

# Tuning ----------------------------------------------------------------
const JOG := 6.6
const SPRINT := 9.6
const SWIM := 5.2
const SWIM_FAST := 7.6
const LEAP_T := 0.42
const LEAP_COOL := 1.5
const BREATH := 6.0
const N_SNAKE := 56
const N_HAWK := 22
const N_SHARK := 14
const N_SEALION := 11

class Inp:
	var move := Vector2.ZERO   # x right, y toward the sea; length 0..1
	var sprint := false
	var leap := false          # pressed this tick
	var freeze := false        # held
	var dive := false          # held
	var mash := false          # pressed this tick

class Runner:
	var id := 0
	var name := ""
	var bot := true
	var st: int = S.NEST
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var input := Inp.new()
	var dig := 0.0
	var stamina := 1.0
	var winded := false
	var breath := 1.0
	var under := false
	var frozen := 0.0          # seconds held still
	var leap := 0.0            # time left airborne
	var cool := 0.0
	var safe := 0.0            # grace after an escape
	var stun := 0.0
	var hurt := 0.0
	var struggle := 0.0
	var held_by: Pred = null
	var held_t := 0.0
	var place := 0
	var time := 0.0
	var killer := -1
	# bot brain
	var skill := 0.5
	var lane := 0.0
	var think := 0.0
	var want := Vector2(0, 1)
	var bfreeze := 0.0
	var bsprint := false
	var bleap := false
	var bdive := false
	var seen: Dictionary = {}
	var hunted := PackedInt32Array([0, 0, 0, 0, 0])   # predators of each kind on us
	var mark := 0.0            # best progress so far, for noticing we are stuck
	var mark_t := 0.0
	func alive() -> bool: return st != S.DEAD

class Pred:
	var id := 0
	var kind := 0
	var st := 0
	var t := 0.0
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var home := Vector3.ZERO
	var target: Runner = null
	var aim := Vector3.ZERO
	var energy := 0.0
	var lost := 0.0
	var phase := 0.0

var course: Course
var rng := RandomNumberGenerator.new()
var runners: Array[Runner] = []
var preds: Array[Pred] = []
var time := 0.0
var tick := 0
var finished := 0
var alive := SEATS
var events: Array[Dictionary] = []   # drained by the view (or sent to clients)
var over := false

const NAMES := ["Rango","Basil","Pebble","Dart","Mango","Ziggy","Olive","Kelp","Turbo","Pickle","Spike","Lava","Domino","Tank","Nacho","Saffron","Juno","Bandit","Clover","Rocket","Moss","Echo","Tiko","Gizmo","Salsa","Onyx","Reef","Biscuit","Cricket","Flint","Koa","Pippin","Sable","Tango","Umber","Vesper","Waffles","Yuzu","Zephyr","Coco","Dune","Ember","Fern","Ginger","Havoc","Indigo","Jinx","Kiwi","Lucky","Marble","Nori","Otis"]

func _init(seed_: int, humans := 1, course_: Course = null) -> void:
	rng.seed = seed_
	course = course_ if course_ else Course.new(seed_)
	for i in SEATS:
		var r := Runner.new()
		r.id = i; r.bot = i >= humans
		r.name = "You" if i == 0 and humans > 0 else NAMES[i % NAMES.size()] + ("" if i < NAMES.size() else str(rng.randi_range(2, 99)))
		var a := i * 2.39996; var q := sqrt(i / float(SEATS))
		r.pos = Vector3(cos(a) * q * 17.0, 0, -(sin(a) * q * 6.0 - 1.0))
		r.pos.y = course.height(r.pos.x, r.pos.z) - 0.5
		r.prev = r.pos
		r.skill = clampf(rng.randfn(0.5, 0.22), 0.05, 0.98)
		r.lane = clampf(r.pos.x + rng.randf_range(-16, 16), -38, 38)
		runners.append(r)
	_spawn_preds()

func _spawn_preds() -> void:
	var hide: Array[Course.Rock] = []
	for k in course.rocks:
		if k.cover and -k.pos.z > 22.0 and -k.pos.z < Course.LAVA + 18.0: hide.append(k)
	for i in N_SNAKE:
		var s := _pred(K.SNAKE)
		if hide.is_empty(): break
		var k := hide[(i * 7 + rng.randi() % 3) % hide.size()]
		var a := rng.randf() * TAU
		s.pos = Vector3(k.pos.x + cos(a) * (k.r + .3), 0, k.pos.z + sin(a) * (k.r + .3))
		s.pos.y = course.height(s.pos.x, s.pos.z); s.home = s.pos; s.yaw = a
	for i in N_HAWK:
		var h := _pred(K.HAWK)
		h.phase = rng.randf() * TAU
		h.t = 1.0 + i * 0.3
		h.pos = Vector3(rng.randf_range(-30, 30), 24, -40 - i * 8)
	for i in N_SHARK:
		var s := _pred(K.SHARK)
		var p := lerpf(Course.SHORE + 18.0, Course.ROCK - 14.0, (i + .5) / N_SHARK)
		s.home = Vector3(rng.randf_range(-30, 30), -2.4, -p); s.pos = s.home; s.phase = rng.randf() * TAU
	for d in course.dens:
		var e := _pred(K.EEL)
		e.pos = d; e.home = d; e.yaw = rng.randf() * TAU
	for i in N_SEALION:
		var s := _pred(K.SEALION)
		var p := lerpf(Course.SHORE + 26.0, Course.ROCK - 18.0, (i + .5) / N_SEALION)
		s.home = Vector3(rng.randf_range(-28, 28), -1.6, -p); s.pos = s.home; s.phase = rng.randf() * TAU
	for q in preds: q.prev = q.pos

func _pred(kind: int) -> Pred:
	var q := Pred.new(); q.id = preds.size(); q.kind = kind; preds.append(q); return q

func ev(type: String, pos: Vector3, who := -1, extra := 0) -> void:
	events.append({t = type, pos = pos, who = who, x = extra})

# ------------------------------------------------------------------------
func step() -> void:
	time += DT; tick += 1
	for r in runners:
		r.prev = r.pos; r.pyaw = r.yaw
		if r.st == S.DEAD or r.st == S.DONE: continue
		if r.bot: _brain(r)
		_move(r)
		r.input.leap = false; r.input.mash = false
	_separate()
	for r in runners: r.hunted.fill(0)
	for q in preds:
		if q.target and q.st in [1, 2, 3]: q.target.hunted[q.kind] += 1
	for q in preds:
		q.prev = q.pos; q.pyaw = q.yaw; q.t -= DT
		match q.kind:
			K.SNAKE: _snake(q)
			K.HAWK: _hawk(q)
			K.SHARK: _shark(q)
			K.EEL: _eel(q)
			K.SEALION: _sealion(q)
	if not over and alive - finished <= 0:
		over = true; ev("over", Vector3.ZERO)
	elif time > 150.0 and not over:
		over = true; ev("over", Vector3.ZERO)

static func dir_yaw(x: float, z: float) -> float: return atan2(-x, -z)

func _move(r: Runner) -> void:
	r.cool = maxf(0, r.cool - DT); r.safe = maxf(0, r.safe - DT)
	r.stun = maxf(0, r.stun - DT); r.hurt = maxf(0, r.hurt - DT)
	var i := r.input
	if r.st == S.NEST:
		if i.mash: r.dig += 0.085; ev("dig", r.pos, r.id)
		if r.dig >= 1.0:
			r.st = S.RUN; r.vel = Vector3(0, 5.0, -3.0); r.leap = LEAP_T; r.safe = 1.0
			ev("pop", r.pos, r.id)
		return
	if r.st == S.HELD:
		_held(r); return
	var p := -r.pos.z
	var ground := course.height(r.pos.x, r.pos.z)
	var sea := Course.water(r.pos.x, r.pos.z, time)
	var wet := p > Course.LAVA and sea - ground > 0.45
	if wet and r.st == S.RUN:
		r.st = S.SWIM; ev("splash", Vector3(r.pos.x, sea, r.pos.z), r.id)
	elif not wet and r.st == S.SWIM:
		r.st = S.RUN; r.under = false
	var swim := r.st == S.SWIM

	var mv := i.move.limit_length(1.0)
	var still := i.freeze and not swim
	if still or r.stun > 0: mv = Vector2.ZERO
	r.frozen = r.frozen + DT if mv.length() < 0.08 and r.leap <= 0 else 0.0

	# Stamina: empty means winded until a third is back
	var fast := i.sprint and mv.length() > 0.3 and not r.winded
	if fast:
		r.stamina -= DT / (5.5 if not swim else 4.5)
		if r.stamina <= 0: r.stamina = 0; r.winded = true
	else:
		r.stamina = minf(1, r.stamina + DT / (6.0 if mv.length() > .1 else 3.5))
		if r.stamina > 0.33: r.winded = false
	if i.leap and r.cool <= 0 and r.stun <= 0 and not still:
		r.leap = LEAP_T; r.cool = LEAP_COOL; r.stamina = maxf(0, r.stamina - 0.12)
		if mv.length() < .2: mv = Vector2(-sin(r.yaw), cos(r.yaw))
		if not swim: r.vel.y = 4.4
		ev("leap", r.pos, r.id)

	var top := (SWIM_FAST if fast else SWIM) if swim else (SPRINT if fast else JOG)
	if r.leap > 0:
		r.leap -= DT; top = 12.0 if not swim else 10.5
		if mv.length() < .2: mv = Vector2(-sin(r.yaw), cos(r.yaw))
		mv = mv.normalized()
	if not swim and ground < sea + .15 and p > Course.LAVA: top *= 0.8  # wading
	var want := Vector3(mv.x, 0, -mv.y) * top
	# Uphill costs speed
	if not swim:
		var n := course.normal(r.pos.x, r.pos.z)
		want *= clampf(1.0 + (n.x * mv.x - n.z * mv.y) * 0.55, 0.45, 1.15)
	var acc := 1.0 - exp(-DT * (4.0 if swim else 11.0))
	r.vel.x += (want.x - r.vel.x) * acc; r.vel.z += (want.z - r.vel.z) * acc
	if mv.length() > .1:
		r.yaw = lerp_angle(r.yaw, dir_yaw(mv.x, -mv.y), 1.0 - exp(-DT * (5.0 if swim else 10.0)))

	if swim:
		# Dive under rollers and sea lions, but only while breath lasts
		r.under = i.dive and r.breath > 0.02
		r.breath = clampf(r.breath + (-DT / BREATH if r.under else DT / 2.5), 0, 1)
		var depth := 2.1 if r.under else 0.16
		var ty := maxf(sea - depth, ground + 0.2)
		r.vel.y += ((ty - r.pos.y) * 5.0 - r.vel.y) * 0.35
		# A breaking roller throws surface swimmers back toward the beach
		var d := Course.surge_d(r.pos.x, p, time)
		if absf(d) < 2.4 and sea - r.pos.y < 1.2 and Course.calm(p) > .4:
			r.vel.z += 34.0 * DT * Course.calm(p); r.vel.x += sin(time * 9.0 + r.id) * 10.0 * DT
			if r.seen.get("surge", -9.0) < time - 2.5:
				r.seen["surge"] = time; r.stamina = maxf(0, r.stamina - .18); ev("surge", r.pos, r.id)
	else:
		r.breath = minf(1, r.breath + DT / 2.0)
		r.vel.y -= 16.0 * DT
	r.pos += r.vel * DT
	if absf(r.pos.x) > Course.HALF_W: r.pos.x = signf(r.pos.x) * Course.HALF_W
	r.pos.z = minf(r.pos.z, 12.0)
	for k: Course.Rock in course.rocks_near(-r.pos.z):
		var dx := r.pos.x - k.pos.x; var dz := r.pos.z - k.pos.z
		var rr := k.r * 0.86 + 0.22; var d2 := dx * dx + dz * dz
		if d2 < rr * rr and r.pos.y < k.pos.y + k.h * 1.05:
			var l := sqrt(d2) + .0001
			r.pos.x = k.pos.x + dx / l * rr; r.pos.z = k.pos.z + dz / l * rr
	ground = course.height(r.pos.x, r.pos.z)
	if r.pos.y <= ground and not swim: r.pos.y = ground; r.vel.y = maxf(r.vel.y, 0.0)
	elif not swim and r.leap <= 0 and r.pos.y - ground < .5 and r.vel.y <= 0: r.pos.y = maxf(ground, r.pos.y - 9.0 * DT)
	elif swim: r.pos.y = maxf(r.pos.y, ground + .12)

	if -r.pos.z > Course.FINISH and r.st == S.RUN:
		r.st = S.DONE; finished += 1; r.place = finished; r.time = time; r.vel = Vector3.ZERO
		ev("finish", r.pos, r.id, r.place)

func _held(r: Runner) -> void:
	r.held_t += DT
	if r.bot:
		if rng.randf() < DT * (1.2 + r.skill * 4.2): r.struggle += 0.1
	elif r.input.mash: r.struggle += 0.115
	r.struggle = maxf(0, r.struggle - DT * 0.10)
	r.pos = r.held_by.aim
	r.yaw += sin(time * 31.0 + r.id) * .25
	var limit: float = [2.6, 2.7, 0.8, 2.2, 2.0][r.held_by.kind]
	if r.struggle >= 1.0:
		var q := r.held_by
		r.st = S.RUN; r.held_by = null; r.safe = 2.6; r.stamina = maxf(r.stamina, .7); r.winded = false
		r.vel = Vector3(rng.randf_range(-3, 3), 4.5, -8.0); r.leap = .3; r.hurt = 10.0
		q.target = null; q.st = 9; q.t = 3.0
		ev("escape", r.pos, r.id, q.kind)
	elif r.held_t > limit:
		kill(r, r.held_by.kind)

func kill(r: Runner, kind: int) -> void:
	if r.st == S.DEAD or r.st == S.DONE: return
	r.st = S.DEAD; r.killer = kind; r.place = alive; r.time = time; alive -= 1
	ev("death", r.pos, r.id, kind)

func _grab(q: Pred, r: Runner) -> void:
	r.st = S.HELD; r.held_by = q; r.held_t = 0.0; r.struggle = 0.0 if r.bot else 0.12
	r.under = false; q.target = r; q.aim = r.pos
	ev("grab", r.pos, r.id, q.kind)

func catchable(r: Runner) -> bool:
	return (r.st == S.RUN or r.st == S.SWIM) and r.safe <= 0 and r.leap <= 0

func _separate() -> void:
	# Bodies shoulder each other; a third of the pack is solved per tick
	var cells := {}
	for r in runners:
		if r.st != S.RUN and r.st != S.SWIM: continue
		var c := Vector2i(int(floorf(r.pos.x)), int(floorf(r.pos.z)))
		if cells.has(c): cells[c].append(r)
		else: cells[c] = [r]
	for r in runners:
		if (r.id + tick) % 3 or (r.st != S.RUN and r.st != S.SWIM): continue
		var cx := int(floorf(r.pos.x)); var cz := int(floorf(r.pos.z))
		for ax in [-1, 0, 1]:
			for az in [-1, 0, 1]:
				for o: Runner in cells.get(Vector2i(cx + ax, cz + az), []):
					if o == r: continue
					var dx := r.pos.x - o.pos.x; var dz := r.pos.z - o.pos.z
					var d := sqrt(dx * dx + dz * dz)
					if d < .55:
						var k := (.55 - d) * .5 / (d + .01)
						r.pos.x += dx * k; r.pos.z += dz * k; o.pos.x -= dx * k; o.pos.z -= dz * k

# --- Bots ---------------------------------------------------------------
func _brain(r: Runner) -> void:
	var i := r.input
	if r.st == S.NEST:
		if time > .6 and rng.randf() < DT * (3.6 + r.skill * 4.0): i.mash = true
		return
	if r.st == S.HELD: return
	r.think -= DT
	r.bfreeze -= DT
	if r.think <= 0:
		r.think = rng.randf_range(.14, .3) + (1 - r.skill) * .2
		_think(r)
	i.move = r.want; i.sprint = r.bsprint; i.freeze = r.bfreeze > 0 and r.st == S.RUN
	i.dive = r.bdive
	if r.bleap: i.leap = true; r.bleap = false

func _think(r: Runner) -> void:
	var p := -r.pos.z
	if p > r.mark + 1.0: r.mark = p; r.mark_t = time
	elif time - r.mark_t > 2.5:   # wedged: back off sideways and hop
		r.mark_t = time; r.lane = clampf(r.pos.x + (14.0 if rng.randf() < .5 else -14.0), -38, 38); r.bleap = true; r.mark = p - 2.0
	if rng.randf() < .02: r.lane = clampf(r.lane + rng.randf_range(-12, 12), -38, 38)
	var w := Vector2(clampf((r.lane - r.pos.x) * .06, -.6, .6), 1.0)
	r.bsprint = r.stamina > .55 or (r.bsprint and r.stamina > .1)
	r.bdive = false
	for k: Course.Rock in course.rocks_near(p + 2.5):
		var dp := -k.pos.z - p; var dx := k.pos.x - r.pos.x
		if dp > -k.r and dp < k.r + 3.5 and absf(dx) < k.r + .7:
			w.x += (-1.0 if dx > 0 else 1.0) * (1.5 if absf(dx) < k.r else .7)
	for q in preds:
		var d := Vector2(q.pos.x - r.pos.x, q.pos.z - r.pos.z)
		var l := d.length()
		if l > 13: continue
		match q.kind:
			K.SNAKE:
				if q.st in [1, 2, 3] and l < 9:
					if q.target == r:
						r.bsprint = true
						if q.st == 3 and rng.randf() < r.skill * .75: r.bleap = true
						w -= Vector2(d.x, -d.y) / (l + .1) * .8
					elif l < 5 and rng.randf() < r.skill * .10 and r.bfreeze < -4: r.bfreeze = rng.randf_range(.7, 1.6)
					else: w.x -= signf(d.x) * .4
			K.HAWK:
				if q.st == 2 and q.target == r and rng.randf() < r.skill * .30:
					w.x += (1 if rng.randf() < .5 else -1) * 1.4
					if q.t < .4 and rng.randf() < r.skill: r.bleap = true
			K.SHARK, K.SEALION:
				if q.st == 1 and q.target == r:
					r.bsprint = true
					w.x -= signf(d.x) * .9
					if l < 4.5 and rng.randf() < r.skill * .5: r.bleap = true
					if q.kind == K.SEALION and rng.randf() < r.skill: r.bdive = true
			K.EEL:
				if l < 5: w.x -= signf(d.x) * .5 * r.skill
	if r.st == S.SWIM:
		var sd := Course.surge_d(r.pos.x, p, time)
		if sd > -9 and sd < 2.5 and r.breath > .25 and rng.randf() < .3 + r.skill * .7: r.bdive = true
	r.want = w.limit_length(1.0)
	if r.pos.x > 41 and r.want.x > 0 or r.pos.x < -41 and r.want.x < 0: r.want.x *= -.5

# --- Predators ----------------------------------------------------------
func _face(q: Pred, d: Vector3, k: float) -> void:
	if d.x * d.x + d.z * d.z > .001: q.yaw = lerp_angle(q.yaw, dir_yaw(d.x, d.z), 1.0 - exp(-DT * k))

## Racer snakes key on movement: hold still and they lose you, unless they
## are close enough to touch.
func _snake(q: Pred) -> void:
	match q.st:
		0:  # coiled by a rock
			if (tick + q.id) % 5: return
			var best := 1e9; var b: Runner = null
			for r in runners:
				if not catchable(r) or r.st != S.RUN or r.hunted[K.SNAKE] > 1: continue
				var d := r.pos.distance_squared_to(q.pos)
				if d > 100.0: continue
				var spd := Vector2(r.vel.x, r.vel.z).length()
				if spd < 1.6 and d > 2.0: continue
				d *= rng.randf_range(.6, 1.4)
				if d < best: best = d; b = r
			if b and q.t <= 0:
				q.target = b; q.st = 1; q.t = .35; q.energy = rng.randf_range(4.5, 7.5); q.lost = 0
				ev("hiss", q.pos, b.id)
		1:  # rearing up
			_face(q, q.target.pos - q.pos, 12)
			if q.t <= 0: q.st = 2
		2:  # chase
			var r := q.target
			q.energy -= DT
			if r == null or not (r.st == S.RUN) or q.energy <= 0 or -r.pos.z > Course.SHORE - 1.0:
				q.st = 0; q.t = 1.6; q.target = null; return
			var to := r.pos - q.pos; to.y = 0
			var l := to.length()
			q.lost = q.lost + DT if r.frozen > .12 and l > 1.5 else 0.0
			if q.lost > .55:
				ev("lost", q.pos, r.id); q.st = 0; q.t = 2.2; q.target = null; return
			_face(q, to + r.vel * .15, 9)
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			var side := Vector3(f.z, 0, -f.x) * sin(time * 9.0 + q.id) * 1.4
			q.vel = f * 8.7 + side
			_slide(q)
			if l < 2.3 and r.safe <= 0: q.st = 3; q.t = .30; q.aim = r.pos + r.vel * .22; ev("windup", q.pos, r.id)
		3:  # strike
			_face(q, q.aim - q.pos, 16)
			if q.t < .12: q.pos = q.pos.lerp(Vector3(q.aim.x, course.height(q.aim.x, q.aim.z), q.aim.z), .42)
			if q.t <= 0:
				ev("strike", q.pos, q.target.id if q.target else -1)
				var r := q.target
				if r and catchable(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.15:
					_grab(q, r); q.st = 4
				else: q.st = 2; q.t = 0; q.energy -= 1.1
		4:  # coiled round its catch
			if q.target == null or q.target.st != S.HELD: q.st = 9; q.t = 8.0; q.target = null
			else:
				q.aim = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * .35
				q.aim.y = course.height(q.aim.x, q.aim.z) + .06 + absf(sin(time * 17.0)) * .1
		9:
			if q.t <= 0: q.st = 0; q.t = .5

func _slide(q: Pred) -> void:
	q.pos += q.vel * DT
	for k: Course.Rock in course.rocks_near(-q.pos.z):
		var d := Vector2(q.pos.x - k.pos.x, q.pos.z - k.pos.z); var l := d.length() + .001
		if l < k.r * .9: q.pos.x = k.pos.x + d.x / l * k.r * .9; q.pos.z = k.pos.z + d.y / l * k.r * .9
	q.pos.y = course.height(q.pos.x, q.pos.z)

## Hawks pick from the open. Standing still draws them; rocks hide you.
func _hawk(q: Pred) -> void:
	match q.st:
		0:  # soar above the thick of the pack
			q.phase += DT * .5
			var c := _pack
			var goal := Vector3(c.x + cos(q.phase + q.id) * 17.0, 15.0 + sin(q.phase * .7 + q.id) * 3.0 + course.height(c.x, c.z), c.z + sin(q.phase + q.id) * 15.0)
			_fly(q, goal, 11.0, 1.8)
			if q.t <= 0 and time > 3.6:
				# Pressure follows the size of the pack: a frenzy early, picking off stragglers late
				var busy := 0
				for o in preds: if o.kind == K.HAWK and o.st in [1, 2, 4]: busy += 1
				if busy > 0.4 + alive * 0.096: q.t = .4; return
				var r := _hawk_pick(q)
				if r == null: q.t = .5; return
				q.target = r; q.st = 1; q.t = .55; ev("screech", q.pos, r.id)
		1:  # line up
			_fly(q, q.target.pos + Vector3(0, 13, 7), 13.0, 3.0)
			if q.t <= 0: q.st = 2; q.t = 1.15; q.aim = q.target.pos; q.home = q.pos
		2:  # stoop: the shadow tracks you, then commits
			var r := q.target
			if q.t > .34 and (r.st == S.RUN or r.st == S.SWIM):
				q.aim = r.pos + Vector3(r.vel.x, 0, r.vel.z) * q.t * .92
				if course.in_cover(r.pos): q.st = 3; q.t = 2.0; ev("balk", q.pos, r.id); return
			var u := 1.0 - q.t / 1.15; u = clampf(u * u * (3 - 2 * u), 0, 1)
			var np := q.home.lerp(q.aim + Vector3(0, .35, 0), u)
			q.vel = (np - q.pos) / DT; q.pos = np
			_face(q, q.vel, 14)
			if q.t <= 0:
				ev("swoop", q.pos, r.id)
				if catchable(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.05 and not r.under:
					_grab(q, r); q.st = 4
				else: q.st = 3; q.t = 2.0
		3:  # climb away
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			_fly(q, q.pos + f * 14 + Vector3(0, 9, 0), 14.0, 2.5)
			if q.t <= 0: q.st = 0; q.t = rng.randf_range(0.9, 2.8)
		4:  # carrying
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			_fly(q, q.pos + f * 10 + Vector3(0, 7.5, 0), 11.0, 3.0)
			q.aim = q.pos - Vector3(0, .42, 0)
			if q.target == null or q.target.st != S.HELD: q.st = 3; q.t = 3.0; q.target = null
		9:
			q.st = 3; q.t = 3.0

func _fly(q: Pred, goal: Vector3, spd: float, k: float) -> void:
	var v := (goal - q.pos).limit_length(1.0) * spd
	q.vel = q.vel.lerp(v, 1.0 - exp(-DT * k)); q.pos += q.vel * DT
	q.pos.y = maxf(q.pos.y, course.height(q.pos.x, q.pos.z) + 1.0)
	_face(q, q.vel, 5)

var _pack := Vector3(0, 0, -20)

func _hawk_pick(q: Pred) -> Runner:
	var best: Runner = null; var bs := -1.0; var sum := Vector3.ZERO; var n := 0
	for r in runners:
		if r.st != S.RUN: continue
		if -r.pos.z < Course.SHORE: sum += r.pos; n += 1
		if r.safe > 0 or r.hunted[K.HAWK] > 0: continue
		var s := rng.randf() + (.45 if r.frozen > .8 else 0.0) - r.pos.distance_to(q.pos) * .012
		if s > bs and not course.in_cover(r.pos): bs = s; best = r
	if n: _pack = _pack.lerp(sum / n, .6)
	return best

func _swim_to(q: Pred, goal: Vector3, spd: float, turn: float) -> void:
	var to := goal - q.pos
	_face(q, to, turn)
	var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
	q.vel = q.vel.lerp(Vector3(f.x * spd, clampf(to.y * 2.0, -5, 5), f.z * spd), 1.0 - exp(-DT * 5))
	q.pos += q.vel * DT
	var g := course.height(q.pos.x, q.pos.z) + .55
	if q.pos.y < g: q.pos.y = g
	var top := Course.water(q.pos.x, q.pos.z, time) - .22
	if q.pos.y > top: q.pos.y = top
	if g > -.5: q.pos += (q.home - q.pos).normalized() * 9.0 * DT

func _prey(q: Pred, reach: float) -> Runner:
	var best := reach * reach; var b: Runner = null
	for r in runners:
		if r.st != S.SWIM or r.safe > 0 or r.hunted[q.kind] > 0: continue
		var d := r.pos.distance_squared_to(q.pos)
		if r.under: d *= 1.5
		if r.input.sprint: d *= .75
		if d < best: best = d; b = r
	return b

func _patrol(q: Pred, spd: float) -> void:
	q.phase += DT * .35
	_swim_to(q, q.home + Vector3(cos(q.phase) * 14, sin(q.phase * 1.7) * .8, sin(q.phase) * 8), spd, 2.0)

func _shark(q: Pred) -> void:
	match q.st:
		0:
			_patrol(q, 4.0)
			if q.t <= 0 and (tick + q.id) % 6 == 0:
				var r := _prey(q, 17.0)
				if r: q.target = r; q.st = 1; q.t = 3.4; ev("shark", q.pos, r.id)
		1:
			var r := q.target
			if r.st != S.SWIM or q.t <= 0: q.st = 0; q.t = 1.8; q.target = null; return
			var l := r.pos.distance_to(q.pos)
			# Fast in a line but slow to turn: a late sidestep beats it
			_swim_to(q, r.pos + r.vel * .2, 10.6, 5.5 if l > 5 else 1.5)
			if l < 1.25:
				if catchable(r): q.aim = r.pos; ev("bite", r.pos, r.id, K.SHARK); kill(r, K.SHARK); q.st = 0; q.t = 3.2; q.target = null
				elif r.leap > 0: ev("near", r.pos, r.id); q.st = 0; q.t = 2.8; q.target = null

func _eel(q: Pred) -> void:
	match q.st:
		0:
			q.pos = q.home
			if (tick + q.id) % 4: return
			var r := _prey(q, 3.6)
			if r and q.t <= 0: q.target = r; q.st = 1; q.t = .3; ev("hiss", q.pos, r.id)
		1:
			var r := q.target
			_face(q, r.pos - q.pos, 14)
			q.pos = q.pos.lerp(r.pos, .28)
			if q.pos.distance_to(q.home) > 4.2: q.st = 9; q.t = 1.0; return
			if q.t <= 0:
				if catchable(r) and r.pos.distance_to(q.pos) < 1.3: _grab(q, r); q.st = 4
				else: q.st = 9; q.t = 1.6
		4:
			if q.target == null or q.target.st != S.HELD: q.st = 9; q.t = 7.0; q.target = null
			else: q.pos = q.pos.lerp(q.home, .05); q.aim = q.pos + Vector3(-sin(q.yaw), 0.05, -cos(q.yaw)) * .5
		9:
			q.pos = q.pos.lerp(q.home, .12)
			if q.t <= 0: q.st = 0; q.t = 1.0

## Sea lions toss you first. Get caught again while hurt and it is over.
func _sealion(q: Pred) -> void:
	match q.st:
		0:
			_patrol(q, 5.5)
			if q.t <= 0 and (tick + q.id) % 6 == 0:
				var r := _prey(q, 15.0)
				if r: q.target = r; q.st = 1; q.t = 3.6; ev("bark", q.pos, r.id)
		1:
			var r := q.target
			if r.st != S.SWIM or q.t <= 0: q.st = 0; q.t = 2.0; q.target = null; return
			var l := r.pos.distance_to(q.pos)
			_swim_to(q, r.pos + r.vel * .25, 9.2, 4.0 if l > 3.5 else 2.2)
			if l < 1.5:
				if catchable(r):
					if r.hurt > 0: ev("bite", r.pos, r.id, K.SEALION); kill(r, K.SEALION); q.t = 6.0
					else:
						r.hurt = 12.0; r.stun = 1.1; r.safe = 1.2; r.vel = Vector3(rng.randf_range(-5, 5), 8.5, 9.0)
						ev("toss", r.pos, r.id); q.t = 3.2
					q.st = 0; q.target = null
				elif r.leap > 0: ev("near", r.pos, r.id); q.st = 0; q.t = 2.4; q.target = null

## Threats closing on one runner, for HUD warnings.
func threats(r: Runner) -> Array[Pred]:
	var o: Array[Pred] = []
	for q in preds:
		if q.target == r and q.st in [1, 2, 3]: o.append(q)
	return o

func ranking(r: Runner) -> int:
	if r.st == S.DONE or r.st == S.DEAD: return r.place
	var n := finished + 1
	for o in runners:
		if o != r and o.st != S.DEAD and o.st != S.DONE and o.pos.z < r.pos.z: n += 1
	return n
