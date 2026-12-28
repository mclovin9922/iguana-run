class_name HawkBody extends PredBody
## A hawk somebody is flying. Input: move.x turns, move.y makes a dive steeper or
## shallower, `dive` held folds the wings, `sprint` held flaps.
## q.st: 0 on the wing, 2 diving, 4 holding a lizard or eating it, 8 down on the sand.

var stamina := 1.0
var spent := false
var pitch := 0.0               # up is positive
var speed := Tune.BIRD_GLIDE
var flapping := false
var eat := 0.0                 # seconds of this meal left
var lined := false             # this dive is on its way to a lizard
var wait := 0.0                # until it can fold its wings again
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
	if q.st == 8:
		q.vel = Vector3.ZERO; q.pos.y = floor_at(sim, q.pos.x, q.pos.z) + .35
		if q.t <= 0: q.st = 0; pitch = .55; speed = Tune.BIRD_FLAP; stamina = maxf(stamina, Tune.BIRD_UP_AGAIN); spent = false; wait = .3
		else: _alarm(sim, q); return
	var v := q.target
	if q.st == 4 and v and v.st == MatchSim.S.DEAD and eat <= 0:
		eat = Tune.BIRD_EATS; eaten += sim.meal(v); sim.ev("eaten", q.pos, v.id, eaten)
	if q.st == 4 and eat > 0:
		eat -= DT
		if eat <= 0: q.target = null; q.st = 0; wait = .2
	elif q.st == 9 or q.st == 4 and (v == null or v.held_by != q): q.st = 0; q.target = null; wait = .5; lost += 1      # it got away
	var holds := q.st == 4; var h := q.pos.y - floor_at(sim, q.pos.x, q.pos.z)

	var down := i.dive and wait <= 0 and not holds
	if down and q.st != 2: q.st = 2; dives += 1; sim.ev("fold", q.pos)
	elif not down and q.st == 2: q.st = 0
	var help := _help(sim, q) if down else Vector2.ZERO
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
	var rock := _rock(sim, was, q.pos); var fast := q.st == 2 or speed > Tune.BIRD_STRIKES_AT
	if (rock and fast or h < .45 and q.vel.y < -4.0) and not holds: _crash(sim, q)
	elif rock: q.pos = Vector3(q.pos.x, was.y + .45, q.pos.z); pitch = maxf(pitch, .3)      # up and over it
	elif h < .8: q.pos.y += .8 - h; pitch = maxf(pitch, 0.0)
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
		if off < best: best = off; lined = true; o = Vector2(clampf(a, -Tune.BIRD_HELP, Tune.BIRD_HELP) * MatchSim.DT * 4.0, b * .8)
	return o

static func _open(r: MatchSim.Runner) -> bool:
	return (r.st == MatchSim.S.RUN or r.st == MatchSim.S.SWIM) and r.bury < Tune.BIRD_LOSES_AT and not r.under

## Whoever the talons went through on the way.
func _hit(sim: MatchSim, a: Vector3, b: Vector3) -> MatchSim.Runner:
	var best := Tune.BIRD_REACH; var o: MatchSim.Runner = null
	for r in sim.runners:
		if absf(r.pos.z - b.z) > 4.0 or not _open(r) or not sim.catchable(r): continue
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
	misses += 1; q.st = 8; q.t = Tune.BIRD_GROUNDED; q.vel = Vector3.ZERO; speed = 0.0; pitch = 0.0
	for n in 6:                          # off the rock it hit
		if not _rock(sim, q.pos + Vector3(0, 9, 0), q.pos): break
		q.pos += Vector3(sin(q.yaw), 0, cos(q.yaw)) * .8
	q.pos.y = floor_at(sim, q.pos.x, q.pos.z) + .35; sim.ev("crash", q.pos)
	if sim.course.firm(-q.pos.z): sim.blast(q.pos, 0.0, 2.6, .10, MatchSim.K.HAWK, .55)
	_panic(sim, q.pos)

# --- Being noticed ------------------------------------------------------------
## Its shadow going over them, or the bird itself in front of them. One that comes
## up from behind, with the shadow trailing, is not noticed until it is too late.
func _alarm(sim: MatchSim, q: MatchSim.Pred) -> void:
	var s := shadow(sim, q.pos); var quick := 1.6 if q.st == 2 else 1.0
	for r in sim.runners:
		if r.fear > 0: r.fear -= MatchSim.DT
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
