class_name MatchSim extends RefCounted
## Authoritative match rules at a fixed 30 Hz. Rendering reads it and never
## writes to it; players only touch `runners[i].input`. Bots fill every seat
## that has no human, so a server can run this file as is.

const DT := 1.0 / 30.0
const SEATS := 100

enum S { NEST, RUN, SWIM, HELD, DEAD, DONE }
enum K { SNAKE, HAWK, SHARK, EEL, SEALION, FALL, ARROW, BOULDER, DROWN, SHELL }
const KILLER := ["a racer snake", "a hawk", "a reef shark", "a moray eel", "a sea lion", "the drop", "the bow hunter", "a falling boulder", "the sea itself", "a shell"]

# Tuning ----------------------------------------------------------------
const JOG := 6.6
const SPRINT := 9.6
const SWIM := 5.2
const SWIM_FAST := 7.6
const LEAP_T := 0.42
const LEAP_COOL := 1.5
const BREATH := 9.0
# Breaking a grip, by predator: gain per tap, loss per second, seconds you have
const GRIP_TAP := [0.095, 0.066, 0.078, 0.10, 0.085]
const GRIP_LOSS := [0.16, 0.20, 0.20, 0.14, 0.18]
const GRIP_TIME := [2.9, 3.6, 2.8, 2.4, 2.6]
const GRIP_HURT := [0.18, 0.10, 0.42, 0.20, 0.25]
const REAR_T := 0.44       # a snake's tell: this long from rearing to impact
const LUNGE_T := 0.15
const BODY := 0.80         # how close two lizards can stand
const ARROW_EVERY := 10.0
const DRAW_T := 1.7        # warning between the hunter picking a spot and letting go
const FLY_T := 0.55
const VENT_GAP := 5.0
const N_BOULDER := 7
const N_SNAKE := 60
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
	var bump := 0.0            # time until the next shove can slow us
	var hurt := 0.0
	var hp := 1.0
	var peak := -99.0          # highest point since leaving the ground
	var struggle := 0.0
	var held_by: Pred = null
	var held_t := 0.0
	var place := 0
	var time := 0.0
	var killer := -1
	# bot brain
	var skill := 0.5
	var star := false          # a person's seat, even when a bot is driving it for a test
	var hush := 0.0            # a lull before something comes: nothing new picks on us
	var calm := 0.0            # seconds since the last fright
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

## The hunter on the cliffs. One arrow at a time, one every ten seconds.
class Hunter:
	var st := 0          # 0 watching, 1 drawing, 2 arrow in the air
	var t := 6.0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var aim := Vector3.ZERO
	var target: Runner = null
	var pal := false     # aiming at the player's brother
	var stand := 0

class Boulder:
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var r := 1.2
	var roll := 0.0
	var live := false
	var t := 0.0

var hunter := Hunter.new()
var boulders: Array[Boulder] = []
var herd: Herd                   # unnamed hatchlings round one player; not part of the 100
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
		r.id = i; r.bot = i >= humans; r.star = not r.bot
		r.name = "You" if i == 0 and humans > 0 else NAMES[i % NAMES.size()] + ("" if i < NAMES.size() else str(rng.randi_range(2, 99)))
		var a := i * 2.39996; var q := sqrt(i / float(SEATS))
		r.pos = Vector3(cos(a) * q * 17.0, 0, -(sin(a) * q * 6.0 - 1.0))
		r.pos.y = course.height(r.pos.x, r.pos.z) - 0.5
		r.prev = r.pos
		r.skill = clampf(rng.randfn(0.5, 0.22), 0.05, 0.98)
		r.lane = clampf(r.pos.x + rng.randf_range(-16, 16), -38, 38)
		runners.append(r)
	for i in N_BOULDER: var b := Boulder.new(); b.t = i * 1.3; boulders.append(b)
	hunter.pos = course.stands[0]
	_spawn_preds()

func _spawn_preds() -> void:
	var hide: Array[Course.Rock] = []
	for k in course.rocks:
		if k.cover and (-k.pos.z > 22.0 and -k.pos.z < Course.LAVA + 18.0 or -k.pos.z > Course.ROCK + 40.0 and -k.pos.z < Course.SUMMIT): hide.append(k)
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
		if r.st == S.DONE and time - r.time < 1.6:
			r.vel *= .955; r.pos += r.vel * DT; r.pos.y = course.height(r.pos.x, r.pos.z)
		if r.st == S.DEAD or r.st == S.DONE: continue
		if r.bot: _brain(r)
		_move(r)
		r.input.leap = false; r.input.mash = false
	_separate()
	_climbers = 0
	for r in runners: if r.st == S.RUN and -r.pos.z > Course.ROCK - 4.0: _climbers += 1
	for r in runners: r.hunted.fill(0)
	for q in preds:
		if q.target and q.st in [1, 2, 3, 5, 6]: q.target.hunted[q.kind] += 1
	for q in preds:
		q.prev = q.pos; q.pyaw = q.yaw; q.t -= DT
		match q.kind:
			K.SNAKE: _snake(q)
			K.HAWK: _hawk(q)
			K.SHARK: _shark(q)
			K.EEL: _eel(q)
			K.SEALION: _sealion(q)
	_hunter(); _boulders(); _vents()
	for r in runners: if r.star: _director(r)
	if herd: herd.step(self)
	if not over and alive - finished <= 0:
		over = true; ev("over", Vector3.ZERO)
	elif time > 230.0 and not over:
		over = true; ev("over", Vector3.ZERO)

static func dir_yaw(x: float, z: float) -> float: return atan2(-x, -z)

func _move(r: Runner) -> void:
	r.cool = maxf(0, r.cool - DT); r.safe = maxf(0, r.safe - DT)
	r.bump -= DT; r.stun = maxf(0, r.stun - DT); r.hurt = maxf(0, r.hurt - DT); r.hp = minf(1, r.hp + DT * .012)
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
	if wet and r.st == S.RUN and r.pos.y < sea + .3:
		_land(r, sea, true); if r.st == S.DEAD: return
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
	top *= lerpf(.82, 1.0, clampf(r.hp * 1.6, 0, 1))   # the badly hurt limp
	if not swim and ground < sea + .15 and p > Course.LAVA: top *= 0.8  # wading
	var want := Vector3(mv.x, 0, -mv.y) * top
	# Uphill costs speed
	if not swim:
		var n := course.normal(r.pos.x, r.pos.z)
		want *= clampf(1.0 + (n.x * mv.x - n.z * mv.y) * 0.55, 0.45, 1.15)
	var acc := 1.0 - exp(-DT * (4.0 if swim else 7.0 if mv.length() > .1 else 5.0))
	r.vel.x += (want.x - r.vel.x) * acc; r.vel.z += (want.z - r.vel.z) * acc
	if mv.length() > .1:
		r.yaw = lerp_angle(r.yaw, dir_yaw(mv.x, -mv.y), 1.0 - exp(-DT * (5.0 if swim else 10.0)))

	if swim:
		# You stay down until you choose to come up. Out of air, the sea takes you.
		r.under = i.dive
		if r.under and r.breath <= 0.0:
			r.hp -= DT * .26
			if r.hp <= 0: kill(r, K.DROWN); return
		r.breath = clampf(r.breath + (-DT / BREATH if r.under else DT / 2.5), 0, 1)
		var depth := 2.5 if r.under else 0.16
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
		var dx := r.pos.x - k.pos.x; var rr := k.r * 0.86 + 0.22
		if absf(dx) > rr: continue
		var dz := r.pos.z - k.pos.z; var d2 := dx * dx + dz * dz
		if d2 < rr * rr and r.pos.y < k.pos.y + k.h * 1.05:
			var l := sqrt(d2) + .0001
			r.pos.x = k.pos.x + dx / l * rr; r.pos.z = k.pos.z + dz / l * rr
	if not swim and r.leap <= 0:
		var push := course.trunk_hit(r.pos, .18)
		if push != Vector3.ZERO:
			r.pos += push; var pn := push.normalized(); r.vel -= pn * minf(r.vel.dot(pn), 0.0)
	ground = course.height(r.pos.x, r.pos.z)
	if not swim: r.peak = maxf(r.peak, r.pos.y)
	if r.pos.y <= ground and not swim:
		r.pos.y = ground; r.vel.y = maxf(r.vel.y, 0.0); _land(r, ground, false)
		if r.st == S.DEAD: return
	elif not swim and r.leap <= 0 and r.pos.y - ground < .5 and r.vel.y <= 0: r.pos.y = maxf(ground, r.pos.y - 9.0 * DT)
	elif swim: r.pos.y = maxf(r.pos.y, ground + .12)

	if -r.pos.z > Course.FINISH and r.st == S.RUN:
		r.st = S.DONE; finished += 1; r.place = finished; r.time = time; r.vel.y = 0
		ev("finish", r.pos, r.id, r.place)

## Falling hurts by height. Water forgives nearly all of it.
func _land(r: Runner, y: float, sea: bool) -> void:
	var drop := r.peak - y; r.peak = -99.0
	var dmg := clampf((drop - 6.0) / 60.0, 0, .22) if sea else clampf((drop - 2.6) / 15.0, 0, .85)
	if dmg <= 0: return
	r.hp -= dmg
	if not sea: r.stun = .25 + dmg * .8; r.vel = Vector3.ZERO
	ev("plunge" if sea else "land", r.pos, r.id, int(dmg * 100))
	if r.hp <= 0: kill(r, K.FALL)

func _held(r: Runner) -> void:
	r.held_t += DT
	if r.bot:
		if rng.randf() < DT * (1.2 + r.skill * 4.4): r.struggle += 0.1
	elif r.input.mash: r.struggle += GRIP_TAP[r.held_by.kind]
	r.struggle = maxf(0, r.struggle - DT * GRIP_LOSS[r.held_by.kind])
	r.pos = r.held_by.aim
	r.yaw += sin(time * 31.0 + r.id) * .25
	var limit: float = GRIP_TIME[r.held_by.kind]
	if r.struggle >= 1.0:
		var q := r.held_by
		r.st = S.RUN; r.held_by = null; r.safe = 2.6; r.stamina = maxf(r.stamina, .7); r.winded = false
		r.vel = Vector3(rng.randf_range(-3, 3), 4.5, -8.0); r.leap = .3; r.hurt = 10.0; r.peak = r.pos.y
		if q.kind == K.HAWK: r.vel = Vector3(q.vel.x * .5, 1.0, q.vel.z * .5); r.leap = 0.0   # let go in mid air
		r.hp = maxf(.04, r.hp - GRIP_HURT[q.kind])
		q.target = null; q.st = 9; q.t = 3.0
		if q.kind in [K.SHARK, K.SEALION]: q.st = 0; q.t = 7.0
		if r.hp <= .05: r.hp = .05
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

const PIN := .95        # room taken by a lizard with a snake round it
func pinned(r: Runner) -> bool:
	return (r.st == S.HELD or r.st == S.DEAD and time - r.time < 9.0) and r.held_by != null and r.held_by.kind == K.SNAKE

func _separate() -> void:
	# Bodies shoulder each other; a third of the pack is solved per tick
	var cells := {}
	for r in runners:
		if r.st != S.RUN and r.st != S.SWIM and not pinned(r): continue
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
					if o.st == S.HELD or o.st == S.DEAD:      # go round a kill, not through it
						if d < PIN: var k := (PIN - d) * .5 / (d + .01); r.pos.x += dx * k + (.02 if dx >= 0 else -.02); r.pos.z += dz * k
						continue
					if d < BODY and absf(r.pos.y - o.pos.y) < .7: _shoulder(r, o, dx, dz, d)

## Two bodies meet. The faster one ploughs in and loses speed; the slower one
## is shoved aside.
func _shoulder(r: Runner, o: Runner, dx: float, dz: float, d: float) -> void:
	var k := (BODY - d) * .5 / (d + .01)
	r.pos.x += dx * k; r.pos.z += dz * k; o.pos.x -= dx * k; o.pos.z -= dz * k
	var nx := dx / (d + .01); var nz := dz / (d + .01)
	var into := (o.vel.x - r.vel.x) * nx + (o.vel.z - r.vel.z) * nz
	if into > 2.5:
		r.vel.x += nx * into * .45; r.vel.z += nz * into * .45; o.vel.x -= nx * into * .45; o.vel.z -= nz * into * .45
		if r.bump <= 0 and o.bump <= 0: r.bump = .5; o.bump = .5; ev("bump", (r.pos + o.pos) * .5, r.id, o.id)

## Something heavy hits the sand: whoever is under it dies, whoever is near is
## thrown. x on the event says what it was.
func blast(at: Vector3, kill_r: float, hurt_r: float, dmg: float, kind: int, power := 1.0) -> void:
	ev("blast", at, -1, kind)
	for r in runners:
		if r.st != S.RUN and r.st != S.SWIM: continue
		var d := Vector3(r.pos.x - at.x, 0, r.pos.z - at.z); var l := d.length()
		if l > hurt_r or absf(r.pos.y - at.y) > 3.0 or r.under: continue
		if l < kill_r and r.safe <= 0: kill(r, kind); continue
		var k := 1.0 - l / hurt_r
		if r.safe <= 0:
			r.hp -= dmg * k
			if r.hp <= 0: kill(r, kind); continue
		d = d / (l + .1)
		r.vel = Vector3(d.x * 9.0, 0, d.z * 9.0) * (.35 + k) * power + Vector3(0, (2.0 + 5.0 * k) * power, 0); r.stun = maxf(r.stun, .25 + k * .5); r.pos.y += .08
		ev("thrown", r.pos, r.id, kind)
	if herd: herd.blast(at, kill_r, hurt_r, power)

func _hunter() -> void:
	var h := hunter; h.t -= DT
	match h.st:
		0:
			var lead := -_pack.z; var b := 1e9
			for i in course.stands.size():
				var d := absf(-course.stands[i].z - 26.0 - lead)
				if d < b: b = d; h.stand = i
			h.pos = course.stands[h.stand]
			if herd and herd.doomed(self): h.pal = true; h.st = 1; h.t = DRAW_T + .5; h.target = herd.focus; h.aim = herd.pal.pos; ev("draw", h.pos, -2); return
			if h.t > 0: return
			var best: Runner = null; var bs := -1.0
			for k in 14:
				var r := runners[rng.randi() % SEATS]
				if r.st != S.RUN or r.safe > 0 or r.hush > 0 or r.pos.distance_to(h.pos) > 118.0 or -r.pos.z < 26.0: continue
				var s := rng.randf() + (0.0 if r.bot else .45) - (.5 if course.in_cover(r.pos) else 0.0)
				if s > bs: bs = s; best = r
			if best == null: h.t = .6; return
			h.target = best; h.st = 1; h.t = DRAW_T; h.aim = best.pos; ev("draw", h.pos, best.id)
		1:
			var r := h.target
			if h.pal: h.aim = herd.pal.pos + herd.pal.vel * maxf(FLY_T + h.t, 0); h.aim.y = course.height(h.aim.x, h.aim.z)
			elif h.t > .5 and r.st == S.RUN:   # leads you, then commits
				var a := r.pos + Vector3(r.vel.x, 0, r.vel.z) * (FLY_T + .5) * .85
				h.aim = h.aim.lerp(a, .22); h.aim.y = course.height(h.aim.x, h.aim.z)
			h.yaw = dir_yaw(h.aim.x - h.pos.x, h.aim.z - h.pos.z)
			if h.t <= 0: h.st = 2; h.t = FLY_T; if h.pal: h.aim = herd.pal.pos + herd.pal.vel * FLY_T; h.aim.y = course.height(h.aim.x, h.aim.z)
			if h.st == 2: ev("loose", h.pos, r.id)
		2:
			if h.t <= 0:
				h.st = 0; h.t = ARROW_EVERY - DRAW_T - FLY_T
				var pal := h.pal; h.pal = false
				if pal: herd.focus.safe = maxf(herd.focus.safe, 1.6); herd.lose(self, h.aim)
				blast(h.aim, 1.9, 6.0, .55, K.ARROW, 1.25)
				if pal:   # thrown high, and back toward you
					var to := (herd.focus.pos + herd.focus.vel * .7 - h.aim).limit_length(5.0); herd.pal.st = Herd.H.DOWN; herd.pal.vel = Vector3(to.x * .8 + 1.0, 9.5, to.z * .8)

## Boulders come off the summit while there is anyone on the climb.
func _boulders() -> void:
	for b in boulders:
		b.prev = b.pos; b.t -= DT
		if not b.live:
			if b.t > 0 or _climbers == 0: continue
			b.live = true; b.r = rng.randf_range(.9, 1.6); b.vel = Vector3(rng.randf_range(-2, 2), 0, 5); b.t = 16.0
			var x := rng.randf_range(-34, 34); var z := -(Course.SUMMIT - rng.randf_range(0, 40)); b.pos = Vector3(x, course.height(x, z) + b.r, z); b.prev = b.pos
			ev("crack", b.pos); continue
		var n := course.normal(b.pos.x, b.pos.z)
		b.vel.x += n.x * 15.0 * DT; b.vel.z += (n.z * 15.0 + 2.2) * DT; b.vel.y -= 20.0 * DT
		b.vel.z = clampf(b.vel.z, 3.0, 12.5); b.vel.x = clampf(b.vel.x, -6, 6)
		for k: Course.Rock in course.rocks_near(-b.pos.z):
			var d := Vector2(b.pos.x - k.pos.x, b.pos.z - k.pos.z); var l := d.length() + .01
			if l < k.r * .8 + b.r * .8:
				b.pos.x += signf(d.x) * .35; b.vel.x = signf(d.x) * 5.0; b.vel.y = maxf(b.vel.y, 4.0)
		b.pos += b.vel * DT; b.roll += b.vel.z * DT / b.r
		var g := course.height(b.pos.x, b.pos.z) + b.r * .9
		if b.pos.y < g:
			if b.vel.y < -4.5: ev("knock", b.pos, -1, int(b.r * 10))
			b.pos.y = g; b.vel.y = absf(b.vel.y) * .35
		if b.t <= 0 or -b.pos.z < Course.ROCK + 1.0 or absf(b.pos.x) > Course.HALF_W + 2: b.live = false; b.t = rng.randf_range(.4, 2.2); ev("splash", b.pos); continue
		for r in runners:
			if r.st != S.RUN or r.safe > 0 or r.pos.y > b.pos.y + b.r * .7: continue
			var d := Vector2(r.pos.x - b.pos.x, r.pos.z - b.pos.z)
			if d.length_squared() < (b.r + .25) * (b.r + .25):
				r.hp -= .55; r.stun = .8; r.safe = 1.0; r.vel = Vector3(signf(d.x + .01) * 6.0, 4.0, 5.0); r.pos.y += .08
				ev("thrown", r.pos, r.id, K.BOULDER)
				if r.hp <= 0: kill(r, K.BOULDER)

## Blowholes: seawater forced up through the rock, on a beat you can learn.
func vent_phase(i: int) -> float: return fposmod(time + i * 1.7, VENT_GAP)

func _vents() -> void:
	if _climbers == 0: return
	for i in course.vents.size():
		var ph := vent_phase(i)
		if ph < DT: ev("vent", course.vents[i])
		if ph > .35: continue
		for r in runners:
			if r.st == S.RUN and r.safe <= 0 and r.vel.y < 5.0 and Vector2(r.pos.x - course.vents[i].x, r.pos.z - course.vents[i].z).length_squared() < 3.2:
				r.vel = Vector3(rng.randf_range(-4, 4), 11.0, rng.randf_range(-2, 5)); r.stun = .5; r.pos.y += .1; ev("thrown", r.pos, r.id, 90)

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
	var way := course.way(r.lane, p)
	var w := Vector2(clampf((way - r.pos.x) * (.06 if way == r.lane else .16), -.9, .9), 1.0)
	r.bsprint = r.stamina > .55 or (r.bsprint and r.stamina > .1)
	r.bdive = r.bdive and r.breath > .22 and rng.randf() < .8
	if r.st == S.RUN and course.trunk_hit(r.pos + Vector3(r.vel.x, 0, r.vel.z) * .22, .25) != Vector3.ZERO: r.bleap = true; if r.cool > .3: w.x += .9 if r.id % 2 else -.9
	if hunter.st > 0 and r.st == S.RUN:
		var a := Vector2(r.pos.x - hunter.aim.x, r.pos.z - hunter.aim.z); var al := a.length()
		if al < 6.0 and rng.randf() < .25 + r.skill * .7: w = Vector2(a.x, -a.y) / (al + .1); r.bsprint = true
	if _climbers and r.st == S.RUN and p > Course.ROCK:
		for b in boulders:
			var dz := r.pos.z - b.pos.z; var dx := r.pos.x - b.pos.x
			if b.live and dz > -1.0 and dz < 11.0 and absf(dx) < b.r + 1.3 and rng.randf() < .3 + r.skill * .7: w = Vector2(signf(dx + .01) * 1.2, .35)
	for k: Course.Rock in course.rocks_near(p + 2.5):
		var dp := -k.pos.z - p; var dx := k.pos.x - r.pos.x
		if dp > -k.r and dp < k.r + 3.5 and absf(dx) < k.r + .7:
			w.x += (-1.0 if dx > 0 else 1.0) * (1.5 if absf(dx) < k.r else .7)
	for q in preds:
		if absf(q.pos.z - r.pos.z) > 13.0: continue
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
				if q.st == (2 if q.kind == K.SHARK else 1) and q.target == r:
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

# --- Suspense -----------------------------------------------------------
## Fear needs quiet. For each real player: after a stretch of trouble, a lull
## in which nothing attacks, then one snake that shadows them before it turns.
func _director(r: Runner) -> void:
	if r.st != S.RUN: r.hush = 0.0; r.calm = 0.0; return
	var p := -r.pos.z
	if r.hush > 0:
		r.hush -= DT
		if r.hush <= 0: _stalk(r)
		return
	r.calm += DT
	if r.calm > 11.0 and threats(r).is_empty() and hunter.st == 0 and (p > 40.0 and p < Course.LAVA - 45.0 or p > Course.ROCK + 12.0 and p < Course.SUMMIT - 60.0):
		r.calm = 0.0; r.hush = rng.randf_range(4.2, 6.0); hunter.t = maxf(hunter.t, r.hush + 2.0); ev("hush", r.pos, r.id)

## Slips a snake in beside the player, from behind the nearest rock ahead.
func _stalk(r: Runner) -> void:
	var q: Pred = null; var bd := 1e9
	for o in preds:
		if o.kind != K.SNAKE or o.st != 0: continue
		var d := absf(o.pos.z - r.pos.z + 12.0); if d < bd: bd = d; q = o
	if q == null: return
	var side := -1.0 if r.pos.x > 0 else 1.0; var best: Course.Rock = null; bd = 1e9
	for k: Course.Rock in course.rocks:
		var ahead := r.pos.z - k.pos.z; if ahead < 9.0 or ahead > 26.0 or absf(k.pos.x - r.pos.x) < 4.0 or absf(k.pos.x - r.pos.x) > 16.0: continue
		var d := absf(ahead - 13.0) + absf(absf(k.pos.x - r.pos.x) - 7.0); if d < bd: bd = d; best = k
	if best: side = signf(best.pos.x - r.pos.x); q.pos = best.pos + Vector3(side * best.r, 0, 0)
	else: q.pos = r.pos + Vector3(side * 13.0, 0, -16.0)
	q.pos.x = clampf(q.pos.x, -Course.HALF_W, Course.HALF_W); q.pos.y = course.height(q.pos.x, q.pos.z); q.prev = q.pos; q.yaw = PI; q.pyaw = PI
	q.target = r; q.st = 6; q.t = 3.4; q.energy = 6.5; q.lost = 0.0; q.phase = side; ev("stalk", q.pos, r.id, q.id)
	# and more of them come pouring out of the rocks once it moves
	var pack := 2
	for o in preds:
		if pack == 0: break
		if o == q or o.kind != K.SNAKE or o.st != 0 or absf(o.pos.z - r.pos.z) > 70.0 or runners.any(func(x): return x != r and x.st == S.RUN and x.pos.distance_squared_to(o.pos) < 25.0): continue
		var s2 := side if pack == 1 else -side; var x := clampf(r.pos.x + s2 * rng.randf_range(6, 10), -Course.HALF_W, Course.HALF_W); var z := r.pos.z - 32.0 - pack * 4.0
		for k: Course.Rock in course.rocks_near(-z): if absf(k.pos.x - x) < 9.0: x = k.pos.x - s2 * k.r; z = k.pos.z; break
		o.pos = Vector3(x, course.height(x, z), z); o.prev = o.pos; o.yaw = PI; o.pyaw = PI; o.target = r; o.st = 1; o.t = 3.6 + pack * .5; o.energy = 4.5; o.lost = 0.0; o.phase = s2; pack -= 1

# --- Predators ----------------------------------------------------------
func _face(q: Pred, d: Vector3, k: float) -> void:
	if d.x * d.x + d.z * d.z > .001: q.yaw = lerp_angle(q.yaw, dir_yaw(d.x, d.z), 1.0 - exp(-DT * k))

## Racer snakes key on movement: hold still and they lose you, unless they
## are close enough to touch. They run to cut you off, not to follow you.
## States: 0 waiting, 1 alert, 2 chase, 3 rear and lunge, 4 wrapped round a
## catch, 5 gathering after a miss, 9 done for now.
func _snake(q: Pred) -> void:
	match q.st:
		0:
			if (tick + q.id) % 5: return
			var best := 1e9; var b: Runner = null
			for r in runners:
				if absf(r.pos.z - q.pos.z) > 12.3: continue
				if not catchable(r) or r.st != S.RUN or r.hunted[K.SNAKE] > 1 or r.hush > 0: continue
				var d := r.pos.distance_squared_to(q.pos)
				if d > 150.0: continue
				var spd := Vector2(r.vel.x, r.vel.z).length()
				if spd < 1.6 and d > 2.0: continue
				d *= rng.randf_range(.6, 1.4)
				if d < best: best = d; b = r
			if b and q.t <= 0:
				q.target = b; q.st = 1; q.t = .4; q.energy = rng.randf_range(4.0, 7.0); q.lost = 0; q.phase = -1.0 if rng.randf() < .5 else 1.0
				ev("hiss", q.pos, b.id); b.calm = 0.0
		1:
			_face(q, q.target.pos - q.pos, 9)
			if q.t <= 0: q.st = 2
		2:
			var r := q.target
			q.energy -= DT
			if r == null or not (r.st == S.RUN) or q.energy <= 0 or r.pos.y < .3 and -r.pos.z > Course.SHORE - 1.0:
				q.st = 0; q.t = 1.8; q.target = null; return
			var to := r.pos - q.pos; to.y = 0
			var l := to.length()
			q.lost = q.lost + DT if r.frozen > .12 and l > 1.5 else 0.0
			if q.lost > .55:
				ev("lost", q.pos, r.id); q.st = 0; q.t = 2.2; q.target = null; return
			# Aim ahead of the runner and to one side, closing in at the end
			var v := Vector3(r.vel.x, 0, r.vel.z); var vn := v.normalized()
			var goal := r.pos + v * clampf(l / 10.5, 0, .8) + Vector3(-vn.z, 0, vn.x) * q.phase * clampf(l - 2.0, 0, 1.7)
			_face(q, goal - q.pos, 7.5)
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			q.vel = f * lerpf(8.0, 10.9, clampf(q.energy / 4.0, 0, 1))
			_slide(q)
			if l < 2.7 and r.safe <= 0 and f.dot(to) > 0: q.st = 3; q.t = REAR_T; ev("windup", q.pos, r.id)
		3:
			var r := q.target
			if q.t > LUNGE_T:   # head up, swaying, still sliding with its prey
				q.aim = r.pos + r.vel * (q.t * .85)
				_face(q, q.aim - q.pos, 14)
				var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw)); var gap := Vector2(q.aim.x - q.pos.x, q.aim.z - q.pos.z).length()
				q.vel = f * clampf((gap - 1.3) * 7.0, 0, 10.0); _slide(q)
			else:
				var g := Vector3(q.aim.x, course.height(q.aim.x, q.aim.z), q.aim.z)
				q.pos = q.pos.move_toward(g, 17.0 * DT)
			if q.t <= 0:
				ev("strike", q.pos, r.id)
				if catchable(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.05 and absf(r.pos.y - q.pos.y) < 1.4:
					_grab(q, r); q.st = 4
				else:
					if r.leap > 0: ev("near", r.pos, r.id, K.SNAKE)
					q.st = 5; q.t = .6; q.energy -= 1.0
		4:
			if q.target == null or q.target.st != S.HELD: q.st = 9; q.t = 8.0; q.target = null
			else:
				q.aim = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * .35
				q.aim.y = course.height(q.aim.x, q.aim.z) + .06 + absf(sin(time * 17.0)) * .06
		5:
			if q.t <= 0: q.st = 2 if q.target else 0
		6:   # shadowing: level with its prey, off to one side, sliding in closer
			var r := q.target
			if r == null or r.st != S.RUN: q.st = 0; q.t = 2.0; q.target = null; return
			q.lost = q.lost + DT if r.frozen > .12 else 0.0
			if q.lost > .8: ev("lost", q.pos, r.id); q.st = 0; q.t = 5.0; q.target = null; return
			var near := lerpf(2.6, 6.2, clampf(q.t / 3.4, 0, 1)); var goal := r.pos + Vector3(q.phase * near, 0, -3.4 + r.vel.z * .25); var to := goal - q.pos
			_face(q, to + Vector3(0, 0, r.vel.z * .5), 6.0); var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			q.vel = f * clampf(to.length() * 2.2 + 3.0, 2.0, 12.5); _slide(q)
			if q.t <= 0: q.st = 2; r.calm = 0.0; ev("hiss", q.pos, r.id)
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
				if busy > 0.2 + alive * 0.048 * _pressure(): q.t = .4; return
				var r := _hawk_pick(q)
				if r == null: q.t = .5; return
				q.target = r; q.st = 1; q.t = 1.7 if r.star else .55; r.calm = 0.0; ev("screech", q.pos, r.id)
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
				if catchable(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.05 and absf(r.pos.y - q.pos.y) < 1.8 and not r.under:
					_grab(q, r); q.st = 4
				else:
					if -q.pos.z < Course.LAVA or -q.pos.z > Course.ROCK: blast(q.pos, 0.0, 2.6, .10, K.HAWK, .55)
					if r.leap > 0: ev("near", r.pos, r.id, K.HAWK)
					q.st = 3; q.t = 2.0
		3:  # climb away
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			_fly(q, q.pos + f * 14 + Vector3(0, 9, 0), 14.0, 2.5)
			if q.t <= 0: q.st = 0; q.t = rng.randf_range(0.9, 2.8)
		4:  # carrying
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			_fly(q, q.pos + f * 10 + Vector3(0, 6.5, 0), 9.5, 2.6)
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
var _climbers := 0

## How many are usually left when the pack has got this far. Matches that run
## ahead of or behind it get fewer or more hawks, so 5 to 10 make it.
const PACE := [[0, 100], [95, 92], [215, 69], [330, 54], [415, 42], [500, 30], [585, 19], [660, 10], [716, 6]]
func _pressure() -> float:
	var p := -_pack.z; var e := 6.0
	for i in PACE.size() - 1:
		if p < PACE[i + 1][0]: e = remap(maxf(p, 0), PACE[i][0], PACE[i + 1][0], PACE[i][1], PACE[i + 1][1]); break
	return clampf(1.0 + (alive - e) / e * 3.5, .15, 3.0)

func _hawk_pick(q: Pred) -> Runner:
	var best: Runner = null; var bs := -1.0; var sum := Vector3.ZERO; var n := 0
	for r in runners:
		if r.st != S.RUN: continue
		sum += r.pos; n += 1
		if r.safe > 0 or r.hunted[K.HAWK] > 0 or r.hush > 0: continue
		var s := rng.randf() + (.45 if r.frozen > .8 else 0.0) - r.pos.distance_to(q.pos) * .012
		if s > bs and not course.in_cover(r.pos): bs = s; best = r
	if n: _pack = _pack.lerp(sum / n, .6)
	return best

func _swim_to(q: Pred, goal: Vector3, spd: float, turn: float, crest := .22) -> void:
	var to := goal - q.pos
	_face(q, to, turn)
	var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
	q.vel = q.vel.lerp(Vector3(f.x * spd, clampf(to.y * 2.0, -5, 5), f.z * spd), 1.0 - exp(-DT * 5))
	q.pos += q.vel * DT
	var g := course.height(q.pos.x, q.pos.z) + .55
	if q.pos.y < g: q.pos.y = g
	var top := Course.water(q.pos.x, q.pos.z, time) - crest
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

## A shark shows itself first. 1: it circles in front of you with its fin up,
## closing. 2: it turns and charges. 4: it has you, and you can fight it.
func _shark(q: Pred) -> void:
	match q.st:
		0:
			_patrol(q, 4.0)
			if q.t <= 0 and (tick + q.id) % 6 == 0:
				var r := _prey(q, 21.0)
				if r: q.target = r; q.st = 1; q.t = rng.randf_range(2.2, 3.2); q.phase = -1.0 if q.pos.x < r.pos.x else 1.0; ev("shark", q.pos, r.id)
		1:
			var r := q.target
			if r.st != S.SWIM: q.st = 0; q.t = 1.8; q.target = null; return
			var a := q.t * 1.5 * q.phase
			var goal := r.pos + Vector3(sin(a) * 7.5, 0, -cos(a) * 6.0 - 2.0) + r.vel * .5
			goal.y = Course.water(q.pos.x, q.pos.z, time)
			_swim_to(q, goal, 9.0, 4.5, .30)
			if q.t <= 0: q.st = 2; q.t = 2.6; ev("charge", q.pos, r.id)
		2:
			var r := q.target
			if r.st != S.SWIM or q.t <= 0: q.st = 0; q.t = 2.6; q.target = null; return
			var l := r.pos.distance_to(q.pos)
			# Fast in a line but slow to turn: a late sidestep beats it
			_swim_to(q, r.pos + r.vel * .2, 10.8, 5.5 if l > 5 else 1.5)
			if l < 1.35:
				if catchable(r): _grab(q, r); q.st = 4; ev("bite", r.pos, r.id, K.SHARK)
				elif r.leap > 0: ev("near", r.pos, r.id, q.kind); q.st = 0; q.t = 2.8; q.target = null
		4: _thrash(q)

func _thrash(q: Pred) -> void:
	if q.target == null or q.target.st != S.HELD: q.st = 0; q.t = 5.0; q.target = null; return
	q.yaw += sin(time * 15.0) * .16
	q.pos.y = lerpf(q.pos.y, Course.water(q.pos.x, q.pos.z, time) - .75 + sin(time * 6.0) * .35, .1)
	q.aim = q.pos + Vector3(-sin(q.yaw), .02, -cos(q.yaw)) * (2.35 if q.kind == K.SHARK else 1.7)

func _eel(q: Pred) -> void:
	match q.st:
		0:
			q.pos = q.home
			if (tick + q.id) % 4: return
			var r := _prey(q, 3.6)
			if r and q.t <= 0: q.target = r; q.st = 1; q.t = .8; ev("hiss", q.pos, r.id)
		1:
			var r := q.target
			_face(q, r.pos - q.pos, 14)
			# Leans out with its jaws open, then goes
			q.pos = q.pos.lerp(q.home + (r.pos - q.home).normalized() * .9, .12) if q.t > .26 else q.pos.lerp(r.pos, .34)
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
					if r.hurt > 0: _grab(q, r); q.st = 4; ev("bite", r.pos, r.id, K.SEALION); return
					else:
						r.hurt = 12.0; r.hp = maxf(.05, r.hp - .3); r.stun = 1.1; r.safe = 1.2; r.vel = Vector3(rng.randf_range(-5, 5), 8.5, 9.0)
						ev("toss", r.pos, r.id); q.t = 3.2
					q.st = 0; q.target = null
				elif r.leap > 0: ev("near", r.pos, r.id, q.kind); q.st = 0; q.t = 2.4; q.target = null
		4: _thrash(q)

## Threats closing on one runner, for HUD warnings.
func threats(r: Runner) -> Array[Pred]:
	var o: Array[Pred] = []
	for q in preds:
		if q.target == r and (q.st in [1, 2, 3] or q.st in [5, 6] and q.kind == K.SNAKE): o.append(q)
	return o

func ranking(r: Runner) -> int:
	if r.st == S.DONE or r.st == S.DEAD: return r.place
	var n := finished + 1
	for o in runners:
		if o != r and o.st != S.DEAD and o.st != S.DONE and o.pos.z < r.pos.z: n += 1
	return n
