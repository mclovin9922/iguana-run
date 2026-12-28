class_name HawkBot extends Driver
## Flies a hawk with the same stick and buttons a person has. `style` 0 dives at
## whatever is below, over and over; 1 picks a lizard but is slow and shaky, about
## like somebody new to it; 2 picks well and stays behind them.
var style := 1
var rng := RandomNumberGenerator.new()
var prey: MatchSim.Runner = null
var t := 0.0                   # until it looks again
var off := Vector2.ZERO        # how far wrong its aim is just now
var turn := 0.0
var fold := 0.0
var jink := 0.0
var high := false              # climbing until it has height to work with

func _init(style_ := 1, seed_ := 1) -> void: style = style_; rng.seed = seed_

func think(sim: MatchSim, animal: RefCounted) -> void:
	var q: MatchSim.Pred = animal; var b: HawkBody = q.body; var i := q.input; var h := q.pos.y - HawkBody.floor_at(sim, q.pos.x, q.pos.z)
	t -= MatchSim.DT; i.dive = false; i.sprint = false; i.move = Vector2.ZERO
	if q.st == 8 or q.st == 10: prey = null; return
	if q.st == 6 or q.st == 7:           # in after a swimmer; out again as soon as it is missed
		i.dive = prey != null and prey.st == MatchSim.S.SWIM and prey.pos.distance_to(q.pos) < 5.0 and b.under_t < 1.2
		if i.dive: i.move = Vector2(clampf(_toward(q, prey.pos), -1, 1), clampf(q.pos.y - prey.pos.y, -1, 1))
		return
	for m in sim.guns:                   # it hears the clack, and swerves if it is quick enough
		if m.st == 1 and m.bird == q:
			if jink == 0.0: jink = (-1.0 if rng.randf() < .5 else 1.0) if rng.randf() < Tune.BOT_BIRD_DODGES[style] else .001
			if m.t < Tune.GUN_COMMITS + .12 and absf(jink) > .5: i.move.x = jink; i.sprint = q.st == 4 and not b.eating(); return
			break
	if not sim.guns.any(func(m): return m.bird == q): jink = 0.0
	if q.st == 4 and not b.eating(): i.sprint = true; return
	if h < 9.0: high = true
	elif h > (17.0 if style else 13.0): high = false
	i.sprint = high and q.st != 2
	if style == 0:
		# Heads for the thick of them and drops, whatever is there
		if t <= 0: t = .5; prey = _pick(sim, q, false)
		if prey: i.move.x = _toward(q, prey.pos)
		fold = fold - MatchSim.DT
		if q.st == 2 or not high and fold <= 0: i.dive = true; i.move = Vector2.ZERO; fold = 1.2
		return
	if t <= 0:
		t = .28 if style == 1 else .1; off = Vector2(rng.randfn(0, 1), rng.randfn(0, 1)) * (.11 if style == 1 else .03)
		if prey and (not HawkBody._open(prey) or prey.st == MatchSim.S.SWIM and prey.under or sim.course.in_cover(prey.pos) and style == 2 or prey.pos.distance_to(q.pos) > 60.0): prey = null
		if prey == null or q.st != 2 and rng.randf() < .12: prey = _pick(sim, q, style == 2)
		if prey:
			var at := _lead(q, b, prey); turn = _toward(q, at) + off.x * 3.0
	if prey == null: i.move.x = _toward(q, sim.goal.crowd(sim)); return
	i.move.x = clampf(turn, -1, 1)
	var at := _lead(q, b, prey); var flat := Vector2(at.x - q.pos.x, at.z - q.pos.z).length(); var down := atan2(q.pos.y - at.y, flat) + off.y
	if q.st == 2:
		i.dive = true; i.move.y = clampf((down - Tune.BIRD_DIVE_ANGLE) / Tune.BIRD_DIVE_BENDS, -1, 1)
		if absf(_toward(q, at)) > (2.4 if style == 1 else 1.2) and h > 7.0: i.dive = false      # lost it: pull out while there is room
	elif b.stamina > (.25 if style == 1 else .45) and h > 7.5 and down > Tune.BIRD_DIVE_ANGLE - .22 and down < Tune.BIRD_DIVE_ANGLE + .30 and absf(_toward(q, at)) < (.8 if style == 1 else .45): i.dive = true

func _toward(q: MatchSim.Pred, p: Vector3) -> float: return -wrapf(MatchSim.dir_yaw(p.x - q.pos.x, p.z - q.pos.z) - q.yaw, -PI, PI) * 2.4
func _lead(q: MatchSim.Pred, b: HawkBody, r: MatchSim.Runner) -> Vector3: return r.pos + r.vel * Vector3(1, 0, 1) * (r.pos.distance_to(q.pos) / maxf(b.speed + 5.0, 14.0)) * (1.0 if style == 2 else .8)

func _pick(sim: MatchSim, q: MatchSim.Pred, choosy: bool) -> MatchSim.Runner:
	var o: MatchSim.Runner = null; var best := 1e9
	for r in sim.runners:
		if not HawkBody._open(r): continue
		var d := Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length()
		if d > 90.0: continue
		var s := absf(d - 14.0) + absf(_toward(q, r.pos)) * 7.0
		if choosy: s += 14.0 * float(r.fear > 0) + 30.0 * float(sim.course.in_cover(r.pos)) + 12.0 * float(r.safe > 0) + 10.0 * maxf(0.0, cos(r.yaw - q.yaw + PI))
		if s < best: best = s; o = r
	return o
