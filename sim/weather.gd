class_name Weather extends RefCounted
## What the sky is doing to a match: wind that leans on everybody, noise and murk that
## hide them, and things that come down out of it. The numbers are in Tune.WEATHER.
## It has its own dice, so a clear day plays exactly as if there were no weather.

class Strike:
	var t := -1.0                # seconds since its shadow showed; below 0, nothing here
	var at := Vector3.ZERO

var kind := "CLEAR"
var rule := {}
var rng := RandomNumberGenerator.new()
var gust := Vector3.ZERO         # push on anyone in the open, metres a second each second
var blow := 0.0                  # how hard it is blowing, 0 to 1
var turn := 0.0
var strikes: Array[Strike] = []
var next := Tune.WEATHER_FROM
var close := Tune.WEATHER_FROM + 2.0
var _lee := {}                   # runner id: out of the wind, looked at a few times a second

func _init(kind_ := "CLEAR", seed_ := 1) -> void:
	kind = kind_; rule = Tune.WEATHER[kind_]; rng.seed = seed_ * 31 + 7; turn = rng.randf() * TAU
	if rule.has("falls"): for i in 18: strikes.append(Strike.new())

func share(what: String) -> float: return rule.get(what, 1.0)

## One of those a map can have, not the same twice running.
static func pick(chances: Dictionary, last := "") -> String:
	var sum := 0.0; for k in chances: if k != last: sum += chances[k]
	var x := randf() * sum
	for k in chances:
		if k == last: continue
		x -= chances[k]; if x <= 0: return k
	return "CLEAR"

func step(sim: MatchSim) -> void:
	if kind == "CLEAR": return
	var t := sim.time; var w: float = rule.get("wind", 0.0)
	if w > 0:                     # builds and drops, with lulls you can use
		blow = smoothstep(.05, .85, sin(t * .62 + turn) * .62 + sin(t * 1.57 + turn * 2.0) * .38); var a := turn + sin(t * .11) * .7
		gust = Vector3(cos(a), 0, sin(a) * .55) * w * blow
	if rule.has("falls"): _fall(sim)

func _fall(sim: MatchSim) -> void:
	var F: Dictionary = rule.falls; next -= MatchSim.DT; close -= MatchSim.DT
	if next <= 0: next = F.every * 100.0 / maxf(sim.runners.size(), 8) * rng.randf_range(.5, 1.5); _aim(sim, F, false)
	if close <= 0: close = F.near * rng.randf_range(.5, 1.5); _aim(sim, F, true)
	for s in strikes:
		if s.t < 0: continue
		s.t += MatchSim.DT
		if s.t >= F.warns:
			s.t = -1.0; sim.blast(s.at, F.kills, F.throws, F.hurts, MatchSim.K[F.kind], F.power)

## Near somebody, never right on a person.
func _aim(sim: MatchSim, F: Dictionary, person: bool) -> void:
	var s: Strike = null; for o in strikes: if o.t < 0: s = o; break
	if s == null: return
	var all := sim.runners.filter(func(r): return r.star == person and r.st in [MatchSim.S.RUN, MatchSim.S.SWIM])
	if all.is_empty(): return
	var r: MatchSim.Runner = all[rng.randi() % all.size()]
	if r.hush > 0: return
	var a := rng.randf() * TAU; var d := rng.randf_range(Tune.WEATHER_MISSES_BY if r.star else 0.0, F.spread * (1.0 if r.star else .4))
	var p: Vector3 = r.pos + Vector3(r.vel.x, 0, r.vel.z) * float(F.warns) * .8 + Vector3(cos(a), 0, sin(a)) * d; p = sim.course.fence(p); p.y = sim.floor_under(p)
	if sim.course.has_sea(p.x, -p.z): p.y = maxf(p.y, sim.course.sea(p.x, p.z, sim.time))
	if sim.course.deadly(p.x, p.z): return
	s.t = 0.0; s.at = p; sim.ev("falling", p, r.id, MatchSim.K[F.kind])

## Behind a rock or under something the wind and the hail do not reach you.
func sheltered(sim: MatchSim, r: MatchSim.Runner) -> bool:
	if (sim.tick + r.id) % 6 == 0 or not _lee.has(r.id): _lee[r.id] = sim.course.in_cover(r.pos)
	return _lee[r.id]

func lean(sim: MatchSim, r: MatchSim.Runner) -> Vector3:
	if blow <= 0 or r.bury > .3 or sheltered(sim, r): return Vector3.ZERO
	return gust * (Tune.WIND_IN_THE_AIR if r.pos.y - sim.floor_under(r.pos) > .2 else 1.0)

## A bot gets out from under what is coming, the sharp ones sooner.
func dodge(r: MatchSim.Runner) -> void:
	if strikes.is_empty() or r.hidden() or r.st != MatchSim.S.RUN: return
	for s in strikes:
		if s.t < float(rule.falls.warns) * (1.0 - r.skill) * .9: continue
		var d := Vector2(r.pos.x - s.at.x, s.at.z - r.pos.z)
		if d.length() < float(rule.falls.throws) * .8: r.input.move = (d.normalized() * 1.5 + r.input.move).normalized(); r.input.sprint = true; r.input.dig = false; return

func film() -> Array: return [gust, blow, strikes.map(func(s): return [s.t, s.at])]
func show_film(a: Array) -> void:
	gust = a[0]; blow = a[1]; for i in strikes.size(): strikes[i].t = a[2][i][0]; strikes[i].at = a[2][i][1]
