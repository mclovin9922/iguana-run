extends SceneTree
## The graveyard. No arguments: every rule, one at a time.
## -- still <matches> <first seed>: one lizard that never moves at all, among bots. How long it lasts.
## -- play <matches> <first seed>: whole rounds with nobody at the controls, one line each.
const S := MatchSim.S
var c := BonesGround.new()
var bad := 0
func ok(what: String, yes: bool, more: Variant = "") -> void:
	if not yes: bad += 1
	print("ok    " if yes else "WRONG ", what, "  ", more)

## A round with everybody parked out of the way and nobody thinking.
func still() -> InfectSim:
	var s := InfectSim.new(5, 0, c); s.time = 6.0
	for r in s.runners: r.bot = false; r.side = 0; r.stun = 0.0; r.safe = 0.0; r.pos = c.starts[r.id * 3]; r.prev = r.pos
	return s
func run(s: InfectSim, secs: float, each := Callable()) -> Dictionary:
	var n := {}
	for i in int(secs * 30):
		if each.is_valid(): each.call()
		s.step()
		for e in s.events: n[e.t] = n.get(e.t, 0) + 1
		s.events.clear()
	return n
## Runner n as a snake, `off` metres from the lizard v, facing it.
func snake(s: InfectSim, n: int, v: int, off := Vector3(0, 0, 1.6)) -> MatchSim.Runner:
	var r := s.runners[n]; r.side = 1; r.pos = s.runners[v].pos + off; r.pos.y = c.height(r.pos.x, r.pos.z); r.prev = r.pos; r.yaw = MatchSim.dir_yaw(-off.x, -off.z); return r
func hold(s: InfectSim, n: int, v: int) -> void:
	var r := snake(s, n, v, Vector3(0, 0, 1.0) if n % 2 else Vector3(1.0, 0, 0))
	if s.runners[v].st == S.HELD: s._joins(r, s.runners[v])
	else: s._grab(s.preds[n], s.runners[v])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() and a[0] == "still": _still(int(a[1]), int(a[2]), a.size() > 3); quit(); return
	if a.size() and a[0] == "play": _play(int(a[1]), int(a[2])); quit(); return
	var SPOT := c.rooms[1] + Vector3(0, 0, 7.5); SPOT.y = c.height(SPOT.x, SPOT.z)
	var s := still(); var v := s.runners[0]
	# 1 the round
	s = InfectSim.new(9, 0, c); ok("ten seats, one snake", s.runners.size() == 10 and s.runners.filter(func(r): return r.side == 1).size() == 1)
	var firsts := {}; for k in 12: firsts[InfectSim.new(k, 0, c).first.id] = 1
	ok("the first snake is anybody", firsts.size() > 4, firsts.size())
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); s.kill(v, MatchSim.K.SNAKE); var t0 := s.time; var came := 0.0
	while v.side == 0 and s.time < t0 + 9: s.step(); came = s.time - t0
	ok("eaten, then back as a snake", v.side == 1 and absf(came - 3.0) < .2, snappedf(came, .1))
	ok("out of a hole, unseen", c.holes.any(func(h): return h.distance_to(v.pos) < .5) and s.living().all(func(o): return not c.sight(o.pos + Vector3(0, .5, 0), v.pos + Vector3(0, .5, 0))))
	s = still(); s.time = s.limit - .1; s.ring = 9; run(s, .5); ok("sunrise: everyone left wins", s.over and s.living().size() == 10 and s.goal.won(s, s.runners[3]))
	# 2 the snake
	var far := {}
	for sprint in [false, true]: for sec in [1.5, 9.0]:
		s = still(); v = snake(s, 0, 0, Vector3.ZERO); c.next = 1e5; c.hold = 1e5; v.input.sprint = sprint; var w := [0.0]
		run(s, sec, func(): v.input.move = Vector2.from_angle(s.time * .6); w[0] += v.vel.length() / 30.0); far[[sprint, sec]] = w[0]
	s = still(); v = s.runners[0]; var lz := 0.0; var lz9 := 0.0; v.input.sprint = true
	for i in 270: v.input.move = Vector2.from_angle(s.time * .6); s.step(); lz9 += Vector2(v.vel.x, v.vel.z).length() / 30.0; lz = lz9 if i < 45 else lz
	ok("quicker over a short burst", far[[true, 1.5]] > lz * .98, [snappedf(far[[true, 1.5]], .1), snappedf(lz, .1)]); ok("slower over a long chase", far[[true, 9.0]] < lz9, [snappedf(far[[true, 9.0]], .1), snappedf(lz9, .1)])
	var through := [0, 0]
	for side in 2: for k in c.cracks:
		s = still(); v = s.runners[0]; v.side = side; var w: Vector2 = k[1]; var q: Vector2 = k[0] - w * 2.4; v.pos = Vector3(q.x, 0, -q.y); v.pos.y = c.height(v.pos.x, v.pos.z); v.yaw = MatchSim.dir_yaw(w.x, -w.y)
		run(s, 1.5, func(): v.input.move = w); var d := (Vector2(v.pos.x, -v.pos.z) - (k[0] as Vector2)).dot(w); through[side] += int(d > 1.0)
	ok("cracks let snakes through and no lizard", through[0] == 0 and through[1] == c.cracks.size() and c.cracks.size() >= 4, through)
	s = still(); v = s.runners[0]; v.pos = SPOT; var q1 := snake(s, 1, 0, Vector3(0, 0, 3.0)); s.step(); q1.input.roll = true; q1.input.use = true; run(s, .7); ok("holding coils it", s.coil.has(1)); q1.input.use = false; var ev := run(s, .6); ok("letting go springs and bites", v.st == S.HELD, ev)
	s = still(); q1 = snake(s, 1, 0, Vector3.ZERO); q1.pos = SPOT; q1.input.roll = true; q1.input.use = true; run(s, .4); q1.input.use = false; run(s, .35); var st := q1.stun; ok("a miss leaves it stretched out", st > .8, snappedf(st, .01))
	s = still(); v = s.runners[0]; v.pos = SPOT; q1 = snake(s, 1, 0, Vector3(0, 0, 3.0)); s.step(); q1.input.roll = true; q1.input.use = true; run(s, .6); q1.input.use = false; v.input.leap = true; v.input.move = Vector2(0, -1); run(s, .6); ok("a leap clears it", v.st == S.RUN)
	# 3 holds
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); t0 = s.time; while v.st == S.HELD: s.step()
	ok("one snake eats in about 3 s", absf(s.time - t0 - 3.0) < .15 and v.st == S.DEAD, snappedf(s.time - t0, .01))
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); run(s, .5); hold(s, 2, 0); t0 = s.time; while v.st == S.HELD: v.input.mash = true; s.step()
	ok("two eat in about 1 s whatever you do", absf(s.time - t0 - 1.0) < .1 and v.st == S.DEAD, snappedf(s.time - t0, .01)); ok("both are credited", s.eaten.get(1) == 1 and s.eaten.get(2) == 1)
	var need := []
	s = still(); v = s.runners[0]
	for k in 3:
		v.pos = SPOT; v.safe = 0.0; s.runners[1].stun = 0.0; hold(s, 1, 0); var taps := 0
		for i in 80:
			if v.st != S.HELD: break
			if i % 3 == 0: v.input.mash = true; taps += 1
			s.step()
		need.append(taps)
	ok("each escape is harder than the last", need[0] < need[1] and need[1] < need[2], need); ok("safe for 2 s after", v.safe > 1.8 or v.st == S.DEAD, v.safe)
	# 4 rescues
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); var f := s.runners[3]; f.pos = SPOT + Vector3(-1.0, 0, .4); s.step(); ok("a friend beside it can bite", s.trick_of(f) == "bite"); f.input.roll = true; s.step(); var rooted := s.stuck_in.has(3); s.step()
	ok("it lets go, stunned", v.st == S.RUN and s.runners[1].stun > 1.3, snappedf(s.runners[1].stun, .01)); ok("the friend is rooted a moment", rooted)
	run(s, .6); ok("and only a moment", not s.stuck_in.has(3))
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); hold(s, 2, 0); f = s.runners[3]; f.pos = SPOT + Vector3(-.8, 0, .4); s.step(); f.input.roll = true; s.step(); s.step(); ok("two snakes: one bite is not enough", v.st == S.HELD and s.holders(v).size() == 1)
	run(s, .55); f.input.roll = true; s.step(); s.step(); ok("two bites are", v.st == S.RUN)
	s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); f = s.runners[3]; f.pos = SPOT + Vector3(0, 0, 2.6); f.yaw = 0.0; f.input.spit = true; s.step(); s.step(); ok("a sneeze frees too", v.st == S.RUN and s.blind.has(1))
	s = still(); v = s.runners[0]; v.pos = SPOT; f = s.runners[3]; f.pos = SPOT + Vector3(.7, 0, 0); v.input.roll = true; run(s, Tune.ROLL_SECONDS + .1); snake(s, 1, 0, Vector3(0, 0, 1.0)); s._take(s.preds[1], v); ok("bite and roll: it takes the other one", v.st == S.RUN and f.st == S.HELD)
	# Everything in one tick, in any order
	var freed := 0; var n := 0
	for k in 24:
		s = still(); v = s.runners[0]; v.pos = SPOT; hold(s, 1, 0); hold(s, 2, 0); var w := s.runners[4]; w.pos = SPOT + Vector3(4, 0, 0); hold(s, 5, 4); f = s.runners[3]; f.pos = SPOT + Vector3(-.8, 0, .4); s.step()
		var A := [func(): f.input.roll = true, func(): s.kill(v, MatchSim.K.FALL), func(): s._eat(w, s.holders(w)), func(): s.kill(s.runners[1], MatchSim.K.FALL)]
		if k % 6 == 1: A[1] = func(): s.kill(f, MatchSim.K.FALL)
		if k % 6 == 2: A[3] = func(): s._sneezes(f)
		if k % 6 == 3: A[1] = func(): s._joins(snake(s, 6, 0), v)
		for i in 4: A[(i + k) % 4].call(); if k % 2: s.step()
		run(s, 8.0); for r in s.runners: n += 1; if r.st == S.HELD and s.holders(r).is_empty() or r.st == S.DEAD or r.side == 1 and r.stun > 0 or r.side == 1 and s.grip.has(r.id) and s.runners[s.grip[r.id]].st != S.HELD: freed += 1; print("      left: case ", k, " seat ", r.id, " st ", r.st, " side ", r.side, " stun ", r.stun, " held by ", s.holders(r), " after ", s.after)
	ok("grabs, a rescue and a death at once leave nobody stuck", freed == 0, [freed, n])
	# 5 vision
	s = still(); v = s.runners[0]; v.pos = SPOT; q1 = snake(s, 1, 0, Vector3(0, 0, -6.5)); var seen := []
	for sp in [0.0, .4, 1.0, 1.1]: v.pos = SPOT; run(s, 1.5, func(): v.input.move = Vector2.from_angle(s.time * 3.0) * minf(sp, 1.0); v.input.sprint = sp > 1.0; q1.pos = v.pos + Vector3(0, 0, -6.5)); seen.append(snappedf(s.senses(q1, v), .01))
	ok("still, walking, running, sprinting: brighter each time", seen[0] < .04 and seen[0] < seen[1] and seen[1] < seen[2] and seen[2] < seen[3], seen)
	s = still(); v = s.runners[0]; v.pos = SPOT; q1 = snake(s, 1, 0, Vector3(0, 0, 3.0)); ok("always seen up close", s.senses(q1, v) == 1.0); v.bury = 1.0; ok("dug in, not even then", s.senses(q1, v) == 0.0); q1.pos = v.pos + Vector3(.4, 0, 0); ok("unless it is right over you", s.senses(q1, v) == 1.0)
	s = still(); s.runners[0].pos = c.stacks[0]; s.runners[0].input.sprint = true; s.runners[0].pos.x += .8; ev = run(s, .8, func(): s.runners[0].input.move = Vector2(-1, 0)); ok("knocked bones fall and light up", ev.has("clatter") and s.flares.size() > 0)
	s = still(); v = s.runners[0]; v.pos = SPOT; ev = run(s, 8.0); ok("eight seconds of keeping still is safe", not ev.has("heart")); ev = run(s, 7.0); ok("after that its heart shows", ev.get("heart", 0) >= 2, ev)
	# 6 holes
	ok("ten holes, six bones", c.holes.size() == 10 and s.lids.size() == 6)
	s = still(); q1 = s.runners[0]; q1.side = 1; q1.pos = c.holes[7]; s.step(); q1.input.leap = true; s.step(); ok("into a hole", s.under.has(0)); run(s, .5, func(): q1.input.move = Vector2(1, 0)); q1.input.move = Vector2.ZERO; var to: int = s.under[0][1]; q1.input.leap = true; ev = run(s, .1); t0 = s.time; while s.under.has(0): s.step()
	ok("out of the one it chose, 2 s later", q1.pos.distance_to(c.holes[to]) < .3 and absf(s.time - t0 - 1.9) < .2 and ev.has("trickle"), snappedf(s.time - t0, .1))
	for k in 6: s = still(); v = s.runners[0]; v.pos = c.lids[k] + (c.lids[k] - c.holes[k]).normalized() * .7; s.step(); v.input.roll = true; v.input.use = true; ev = run(s, 2.2); if not ev.has("lid"): ok("bone %d goes over" % k, false, v.pos)
	ok("a bone over a hole", s.lid_on(5) != null); q1 = s.runners[1]; q1.side = 1; q1.pos = c.holes[8]; s.step(); s.under[1] = [8, 5, 1, 2.0, 0.0]; t0 = s.time; ev = {}; while s.under.has(1) and s.time < t0 + 12: ev.merge(run(s, .04), true)
	ok("broken from below in 5 s", absf(s.time - t0 - 7.0) < .3 and ev.has("pounds") and s.lid_on(5) == null, snappedf(s.time - t0, .1))
	# 7 no camping
	s = still(); s._snake_map = true; var no := 0; var all := 0; s.nav = s._wide
	for x in range(-29, 30): for z in range(-29, 30):
		if s._slim.is_point_solid(Vector2i(x, z)): continue
		all += 1; if s.way_length(c.holes[7], Vector3(x, 0, z)) == 0 and Vector3(x, 0, z).distance_to(c.holes[7]) > 1.5 or s._wide.is_point_solid(Vector2i(x, z)): no += 1
	ok("wherever a lizard can stand a snake can go", no == 0, [no, all])
	var hit := 0
	for b in c.perches: s = still(); v = s.runners[0]; v.pos = b.pos + Vector3(0, b.h, 0); q1 = snake(s, 1, 0, Vector3(1.6, 0, 1.6)); s.step(); q1.input.roll = true; q1.input.use = true; run(s, .6); q1.input.use = false; run(s, .5); hit += int(v.st != S.RUN)
	ok("and up on a slab is no safer", hit == c.perches.size(), hit)
	s = still(); s.time = s.limit - 62.0; v = s.runners[0]; v.pos = c.rooms[0]; s.runners[1].pos = Vector3(0, 0, 9); var warned := 0.0; s.ring = 0; c.next = 99.0; c.hold = 99.0
	s.time = s.limit - 67.0
	while v.st != S.DEAD and s.time < s.limit:
		s.step(); for e in s.events: if e.t == "groans" and not warned: warned = s.time
		s.events.clear()
	ok("the outer map goes, 6 s after it groans", v.st == S.DEAD and absf(s.time - warned - 6.0) < .2, snappedf(s.time - warned, .1)); run(s, 60.0); ok("the middle never does", s.runners[1].st != S.DEAD)
	ok("holes left at the end", c.holes.filter(func(h): return Vector2(h.x, h.z).length() < c.hold).size() == 4)
	print("all as it should be" if bad == 0 else "%d WRONG" % bad); quit()

func _play(many: int, seed_: int) -> void:
	for n in many:
		var s := InfectSim.new(seed_ + n, 0, c); var u := Time.get_ticks_usec(); var ticks := 0; var by := {}; var early := [0, 0]; var late := [0, 0]; var lens := []
		while not s.over:
			s.step(); ticks += 1
			for e in s.events:
				var L: Array = early if s.runners.filter(func(r): return r.side == 1).size() < 5 else late
				if e.t == "grab": L[1] += 1
				if e.t == "death" and s.runners[e.who].side == 0: lens.append(int(s.time)); by[MatchSim.K.keys()[e.x]] = by.get(MatchSim.K.keys()[e.x], 0) + 1
				if e.t == "death" and e.x == MatchSim.K.SNAKE: L[0] += 1
			s.events.clear()
		print("ROUND ", seed_ + n, " ", s.report(), " eaten of grabbed, early ", early, " late ", late, " deaths ", by, " at ", lens, " freed ", s.stuck, "  %.2f ms a tick" % ((Time.get_ticks_usec() - u) / 1000.0 / ticks))

func _still(many: int, seed_: int, dug: bool) -> void:
	var won := 0; var ends := []
	for n in many:
		var s := InfectSim.new(seed_ + n, 0, c); var v: MatchSim.Runner = s.runners[0] if s.first != s.runners[0] else s.runners[1]; v.bot = false
		while not s.over and v.st != S.DEAD: v.input.dig = dug; s.step(); s.events.clear()
		ends.append(int(s.time)); won += int(v.st != S.DEAD)
	print("DUG IN" if dug else "STILL", " lasted ", ends, " won ", won, " of ", many)
