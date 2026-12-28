class_name HawkBody extends PredBody
## A hawk somebody is flying. Input: move.x turns, move.y makes a dive steeper or
## shallower, `dive` held folds the wings, `sprint` held flaps.
## q.st: 0 on the wing, 2 diving, 4 holding a lizard or eating it, 6 under water,
## 7 afloat, 8 down on the sand, 10 dead.

var stamina := 1.0
var spent := false
var pitch := 0.0               # up is positive
var speed := Tune.BIRD_GLIDE
var flapping := false
var eat := 0.0                 # seconds of this meal left
var lined := false             # this dive is on its way to a lizard
var wait := 0.0                # until it can fold its wings again
var hp := 1.0
var soak := 0.0                # seconds since it left the water that something can still reach it
var under_t := 0.0
var shot_at := -99.0           # when somebody last took aim at it
var killer := -1
var gone := false              # nothing left of it to see
var name := ""
# The round so far
var eaten := 0
var dives := 0
var misses := 0
var grabs := 0
var lost := 0

func eating() -> bool: return eat > 0

static func floor_at(sim: MatchSim, x: float, z: float) -> float:
	var g := sim.course.height(x, z); return maxf(g, sim.course.sea(x, z, sim.time)) if sim.course.has_sea(x, -z) else g

## Where its shadow falls. The sun is low and out to sea, so it trails far behind
## a bird that comes up from behind and runs ahead of one that comes in off the water.
static func shadow(sim: MatchSim, p: Vector3) -> Vector3:
	var u := sim.course.to_sun; var fall := Vector3(-u.x / u.y, 0, -u.z / u.y)      # how far a shadow lands for each metre up
	var h := p.y - floor_at(sim, p.x, p.z); var s := p
	for i in 2: s = p + fall * h; h = p.y - floor_at(sim, s.x, s.z)
	s.y = p.y - h; return s

func move(sim: MatchSim, q: MatchSim.Pred) -> void:
	var DT := MatchSim.DT; var i := q.input; wait = maxf(0, wait - DT); flapping = false
	if q.st == 10: _fall(sim, q); return
	hp = minf(1.0, hp + DT * Tune.BIRD_HEALS); soak = maxf(0, soak - DT)
	if q.st == 6 or q.st == 7: _swim(sim, q); return
	if q.st == 8:
		q.vel = Vector3.ZERO; q.pos.y = floor_at(sim, q.pos.x, q.pos.z) + .35
		if q.t <= 0: q.st = 0; pitch = .55; speed = Tune.BIRD_FLAP; stamina = maxf(stamina, Tune.BIRD_UP_AGAIN); spent = false; wait = .3
		else: _alarm(sim, q); return
	var v := q.target
	if q.st == 4 and v and v.st == MatchSim.S.DEAD and eat <= 0:
		eat = Tune.BIRD_EATS; eaten += sim.meal(v); sim.ev("eaten", q.pos, v.id, q.id)
	if q.st == 4 and q.extra:            # one of the crowd, pulled over somebody in its way
		q.extra.prev = q.extra.pos; q.extra.pos = q.aim
		if q.t <= 0:
			if q.extra.st == Herd.H.TAKEN and sim.herd: sim.herd._place(q.extra, sim)
			q.extra = null; q.st = 0; wait = .2
	elif q.st == 4 and eat > 0:
		eat -= DT
		if eat <= 0: q.target = null; q.st = 0; wait = .2
	elif q.st == 9 or q.st == 4 and (v == null or v.held_by != q): q.st = 0; q.target = null; wait = .5; lost += 1      # it got away
	var holds := q.st == 4; var h := q.pos.y - floor_at(sim, q.pos.x, q.pos.z)

	var down := i.dive and wait <= 0 and not holds
	if down and q.st != 2: q.st = 2; dives += 1; sim.ev("fold", q.pos)
	elif not down and q.st == 2: q.st = 0
	var help := _help(sim, q) if down else Vector2.ZERO
	if not holds:                        # whoever it is coming down on can tell
		var was_on := q.target; q.target = _on if down and lined else null
		if q.target: q.t = q.target.pos.distance_to(q.pos) / maxf(speed, 1.0)
		if q.target and was_on == null and not _cried: _cried = true; sim.ev("screech", q.pos, q.target.id, q.id)
	if not down: _cried = false
	var turn := (Tune.BIRD_TURN_DIVING if down else Tune.BIRD_TURN) * (.7 if holds else 1.0)
	q.yaw = wrapf(q.yaw - clampf(i.move.x, -1, 1) * turn * DT + help.x, -PI, PI)
	_stay(sim, q)

	var want: float; var top := Tune.BIRD_GLIDE * (.8 if holds else 1.0)
	if down:
		want = -Tune.BIRD_DIVE_ANGLE - i.move.y * Tune.BIRD_DIVE_BENDS + help.y; speed = minf(speed + Tune.BIRD_DIVE_GAINS * DT, Tune.BIRD_DIVE_SPEED)
	elif i.sprint and not spent and eat <= 0:
		flapping = true; stamina -= DT / Tune.BIRD_FLAP_SECONDS; want = Tune.BIRD_CLIMB_ANGLE * (Tune.BIRD_LOADED_CLIMB if holds else 1.0)
		if stamina <= 0: stamina = 0; spent = true; sim.ev("spent", q.pos)
		speed = move_toward(speed, Tune.BIRD_FLAP * (.8 if holds else 1.0), DT * 7.0)
	else:                                 # speed from a dive is traded back for height
		want = lerpf(-Tune.BIRD_SINKS, Tune.BIRD_CLIMB_ANGLE, smoothstep(top, Tune.BIRD_DIVE_SPEED * .8, speed)); speed = move_toward(speed, top, DT * (Tune.BIRD_SLOWS if speed > top else 5.0))
		stamina = minf(1, stamina + DT / Tune.BIRD_GLIDE_RESTS); if stamina > Tune.SPRINT_AGAIN_AT: spent = false
	if h > Tune.BIRD_CEILING - 4.0: want = minf(want, (Tune.BIRD_CEILING - h) * .12)
	if not down and h < Tune.BIRD_SKIMS + 1.5: want = maxf(want, (Tune.BIRD_SKIMS - h) * .5)
	pitch = lerpf(pitch, want, 1.0 - exp(-DT * (Tune.BIRD_TIPS_OVER if down else Tune.BIRD_PULLS_UP)))
	q.vel = Vector3(-sin(q.yaw) * cos(pitch), sin(pitch), -cos(q.yaw) * cos(pitch)) * speed
	var was := q.pos; q.pos += (q.vel + sim.weather.gust * Tune.WIND_ON_A_BIRD) * DT

	if q.st == 2 or speed > Tune.BIRD_STRIKES_AT and pitch < -.1:
		var r := _hit(sim, was, q.pos)
		if r: grabs += 1; q.pos.y = maxf(q.pos.y, r.pos.y + .5); speed = Tune.BIRD_GLIDE * .8; pitch = .25; sim.ev("swoop", r.pos, r.id); sim._take(q, r); _panic(sim, q.pos); q.aim = q.pos - Vector3(0, .42, 0); return
	h = q.pos.y - floor_at(sim, q.pos.x, q.pos.z)
	if h < .45 and (q.st == 2 or speed > Tune.BIRD_STRIKES_AT) and not holds and deep(sim, q.pos) > Tune.BIRD_DIVES_IN: _plunge(sim, q); return
	var rock := _rock(sim, was, q.pos); var fast := q.st == 2 or speed > Tune.BIRD_STRIKES_AT
	if (rock and fast or h < .45 and q.vel.y < -4.0) and not holds: _crash(sim, q)
	elif rock: q.pos = Vector3(q.pos.x, was.y + .45, q.pos.z); pitch = maxf(pitch, .3)      # up and over it
	elif h < .8: q.pos.y += minf(.8 - h, 6.0 * DT if soak > 0 else 9.0); pitch = maxf(pitch, 0.0)
	q.pos.y = maxf(q.pos.y, sim.course.height(q.pos.x, q.pos.z) + .3)
	q.aim = q.pos - Vector3(0, .42, 0)
	if q.st != 8: _alarm(sim, q)

## Off the edge of the beach the wind turns it round.
func _stay(sim: MatchSim, q: MatchSim.Pred) -> void:
	var p := -q.pos.z; var e := sim.course.ends(); var out := maxf(absf(q.pos.x) - sim.course.reach(p) - 6.0, maxf(e.x - p, p - e.y))
	if out <= 0: return
	var to := Vector2(-q.pos.x, -clampf(p, e.x + 44.0, e.y - 44.0) - q.pos.z)
	q.yaw = rotate_toward(q.yaw, MatchSim.dir_yaw(to.x, to.y), minf(out * .25, 3.0) * MatchSim.DT)

## A thumb is not a talon: a dive that is nearly right bends the last little way.
func _help(sim: MatchSim, q: MatchSim.Pred) -> Vector2:
	var best := Tune.BIRD_HELP_WITHIN; var o := Vector2.ZERO; lined = false
	for r in sim.runners:
		if absf(r.pos.z - q.pos.z) > 26.0 or not _open(r): continue
		var to := r.pos + r.vel * (r.pos.distance_to(q.pos) / maxf(speed, 1.0)) - q.pos; var l := to.length()
		if l > 26.0: continue
		var a := wrapf(MatchSim.dir_yaw(to.x, to.z) - q.yaw, -PI, PI); var b := asin(to.y / maxf(l, .1)) - pitch; var off := Vector2(a, b).length()
		if off < best: best = off; lined = true; _on = r; o = Vector2(clampf(a, -Tune.BIRD_HELP, Tune.BIRD_HELP) * MatchSim.DT * 4.0, b * .8)
	return o

var _on: MatchSim.Runner = null
var _cried := false

static func _open(r: MatchSim.Runner) -> bool:
	return (r.st == MatchSim.S.RUN or r.st == MatchSim.S.SWIM) and r.bury < Tune.BIRD_LOSES_AT and not r.under

## Whoever the talons went through on the way.
func _hit(sim: MatchSim, a: Vector3, b: Vector3, wet := false) -> MatchSim.Runner:
	var best := Tune.BIRD_REACH; var o: MatchSim.Runner = null
	for r in sim.runners:
		if absf(r.pos.z - b.z) > 4.0 or not (_open(r) or wet and r.st == MatchSim.S.SWIM) or not sim.catchable(r): continue
		var p := r.pos + Vector3(0, .35, 0); var d := Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if d < best and not (sim.course.roofed(r.pos) and a.y > r.pos.y + 1.6): best = d; o = r
	return o

func _rock(sim: MatchSim, a: Vector3, p: Vector3) -> bool:
	for k: Ground.Rock in sim.course.rocks_near(-p.z, p.x):
		var d := Vector2(p.x - k.pos.x, p.z - k.pos.z).length()
		if d < k.r and p.y < k.pos.y + k.h * sqrt(1.0 - d * d / (k.r * k.r)): return true
	if sim.course.blocks and sim.course.in_block(p, .1): return true
	for f in sim.course.roofs:
		if a.y > f.pos.y and p.y < f.pos.y + .7 and Ground._under(f, p.x, p.z, .2): return true
	return false

func _crash(sim: MatchSim, q: MatchSim.Pred) -> void:
	misses += 1; q.target = null; q.st = 8; q.t = Tune.BIRD_GROUNDED; q.vel = Vector3.ZERO; speed = 0.0; pitch = 0.0
	for n in 6:                          # off the rock it hit
		if not _rock(sim, q.pos + Vector3(0, 9, 0), q.pos): break
		q.pos += Vector3(sin(q.yaw), 0, cos(q.yaw)) * .8
	q.pos.y = floor_at(sim, q.pos.x, q.pos.z) + .35; sim.ev("crash", q.pos, -1, q.id)
	if sim.course.firm(-q.pos.z): sim.blast(q.pos, 0.0, 2.6, .10, MatchSim.K.HAWK, .55)
	_panic(sim, q.pos)

# --- The water ----------------------------------------------------------------
static func deep(sim: MatchSim, p: Vector3) -> float: return sim.course.sea(p.x, p.z, sim.time) - sim.course.height(p.x, p.z) if sim.course.has_sea(p.x, -p.z) else 0.0

## Can something in the sea get at it?
func wet(sim: MatchSim, q: MatchSim.Pred) -> bool: return q.st in [6, 7] or q.st in [0, 4] and soak > 0 and q.pos.y - floor_at(sim, q.pos.x, q.pos.z) < 1.1

func _plunge(sim: MatchSim, q: MatchSim.Pred) -> void:
	q.st = 6; q.target = null; under_t = 0.0; speed = maxf(speed * .55, Tune.BIRD_SWIMS); lined = false; sim.ev("bird_in", q.pos, -1, q.id); _panic(sim, q.pos)

## Down as long as the dive is held and its breath lasts, then up and off again.
func _swim(sim: MatchSim, q: MatchSim.Pred) -> void:
	var DT := MatchSim.DT; var top := sim.course.sea(q.pos.x, q.pos.z, sim.time); var i := q.input; soak = Tune.BIRD_WET_FOR; lined = false
	if q.st == 7:
		q.vel *= .92; q.pos += q.vel * DT; q.pos.y = lerpf(q.pos.y, sim.course.sea(q.pos.x, q.pos.z, sim.time) + .12, .3)
		if q.t <= 0: q.st = 0; pitch = .6; speed = Tune.BIRD_FLAP; stamina = maxf(stamina - .1, Tune.BIRD_UP_AGAIN); spent = false; wait = .4; sim.ev("bird_off", q.pos, -1, q.id)
		return
	under_t += DT; var stay := i.dive and under_t < Tune.BIRD_BREATH or under_t < .25
	speed = move_toward(speed, Tune.BIRD_SWIMS, DT * 16.0); var far := top - q.pos.y
	pitch = lerpf(pitch, (-.45 - i.move.y * .5 if far < Tune.BIRD_SINKS_TO else .05) if stay else .95, 1.0 - exp(-DT * 5.0))
	q.yaw = wrapf(q.yaw - clampf(i.move.x, -1, 1) * Tune.BIRD_TURN * 1.3 * DT, -PI, PI); _stay(sim, q)
	q.vel = Vector3(-sin(q.yaw) * cos(pitch), sin(pitch), -cos(q.yaw) * cos(pitch)) * speed
	var was := q.pos; q.pos += q.vel * DT; q.pos.y = maxf(q.pos.y, sim.course.height(q.pos.x, q.pos.z) + .45)
	if _rock(sim, was, q.pos): q.pos = Vector3(was.x, maxf(was.y, q.pos.y) + .1, was.z); pitch = maxf(pitch, .5)
	q.aim = q.pos - Vector3(0, .42, 0)
	var r := _hit(sim, was, q.pos, true)
	if r: grabs += 1; speed = Tune.BIRD_FLAP * .8; pitch = .6; sim.ev("swoop", r.pos, r.id); sim._take(q, r); return
	if not stay and q.pos.y > sim.course.sea(q.pos.x, q.pos.z, sim.time) - .15: q.st = 7; q.t = Tune.BIRD_SHAKES_OFF; q.vel *= Vector3(.4, 0, .4); sim.ev("bird_up", q.pos, -1, q.id)

# --- Being hunted -------------------------------------------------------------
func alive() -> bool: return killer < 0

func hurt(sim: MatchSim, q: MatchSim.Pred, how: float, kind: int) -> void:
	if q.st == 10: return
	hp -= how; stamina = maxf(0.0, stamina - Tune.BIRD_HURT_TIRES); eat = 0.0; sim.let_go(q); speed *= .7; pitch = -.35; wait = .5
	if q.st in [2, 4]: q.st = 0
	sim.ev("winged", q.pos, -1, q.id)
	if hp <= 0: die(sim, q, kind)

func die(sim: MatchSim, q: MatchSim.Pred, kind: int, all := false) -> void:
	if q.st == 10: return
	sim.let_go(q); q.st = 10; q.t = 0.0; killer = kind; gone = all; hp = 0.0; flapping = false; lined = false; q.vel *= .6; sim.ev("bird_dead", q.pos, -1, q.id)

## Shot out of the sky: down it comes, and there it lies.
func _fall(sim: MatchSim, q: MatchSim.Pred) -> void:
	var f := floor_at(sim, q.pos.x, q.pos.z) + .25
	if gone: return
	if q.pos.y > f: q.vel.y -= 16.0 * MatchSim.DT; q.vel *= .995; q.pos += q.vel * MatchSim.DT; q.phase += MatchSim.DT
	if q.pos.y <= f:
		if q.vel.y < -2.0: sim.ev("bird_lands", Vector3(q.pos.x, f, q.pos.z), -1, q.id)
		q.pos.y = f; q.vel = Vector3.ZERO

# --- Being noticed ------------------------------------------------------------
## Its shadow going over them, or the bird itself in front of them. One that comes
## up from behind, with the shadow trailing, is not noticed until it is too late.
func _alarm(sim: MatchSim, q: MatchSim.Pred) -> void:
	var s := shadow(sim, q.pos); var quick := 1.6 if q.st == 2 else 1.0
	for r in sim.runners:
		if (r.id + sim.tick) % 6 or r.st != MatchSim.S.RUN or r.bury > 0: continue
		var k := 0.0
		if Vector2(r.pos.x - s.x, r.pos.z - s.z).length() < Tune.BIRD_SHADOW_WIDTH: k = Tune.SHADOW_NOTICED
		var to := q.pos - r.pos; var l := to.length(); var far := Tune.BIRD_SEEN_WITHIN * quick
		if l < far and absf(wrapf(MatchSim.dir_yaw(to.x, to.z) - r.yaw, -PI, PI)) < Tune.LIZARD_LOOKS and sim.course.sight(q.pos, r.pos + Vector3(0, .3, 0)): k = maxf(k, Tune.BIRD_NOTICED * (1.0 - l / far) * 2.0)
		if k > 0 and sim.rng.randf() < k * (.35 + .65 * r.skill): scare(r)

static func scare(r: MatchSim.Runner) -> void:
	if r.fear <= 0: r.fear_do = 0
	r.fear = Tune.FEAR_LASTS

func _panic(sim: MatchSim, at: Vector3) -> void:
	for r in sim.runners:
		if r.st == MatchSim.S.RUN and r.pos.distance_to(at) < Tune.PANIC_WITHIN: scare(r)
