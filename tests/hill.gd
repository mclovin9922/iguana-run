extends SceneTree
## The volcano. With no arguments, every rule on its own; with "play <matches> <first seed>",
## whole matches of bots, and what came of them.
var c := CraterGround.new()
var bad := 0
func say(ok: bool, what: String) -> void: print("ok    " if ok else "WRONG ", what); bad += int(not ok)

## A match with only the first n in it, standing about, and a slab afloat.
func few(n: int, seed_ := 3) -> HillSim:
	var s := HillSim.new(seed_, 8, c); s.phase = HillSim.P.FLOATS; s.left = 40.0; c.slab.on = true; c.slab.y = CraterGround.LAVA + Tune.SLAB_FREE; c.slab.at = Vector2(c.spots[s.spot].x, c.spots[s.spot].z); s.flow_t = -9999.0
	for r in s.runners: r.safe = 0.0; r.driver = null
	for r in s.runners: if r.id >= n: r.st = MatchSim.S.DONE; r.time = -9.0; r.pos = Vector3(0, -99, 0)
	return s
func on(s: HillSim, i: int, x := 0.0, z := 0.0) -> MatchSim.Runner: var r := s.runners[i]; r.pos = Vector3(c.slab.at.x + x, 0, c.slab.at.y + z); r.pos.y = c.height(r.pos.x, r.pos.z); r.prev = r.pos; r.vel = Vector3.ZERO; return r
func run(s: HillSim, secs: float) -> Array:
	var o := []
	for i in int(secs * 30): s.step(); o.append_array(s.events); s.events.clear()
	return o
func has(e: Array, t: String) -> bool: return e.any(func(x): return x.t == t)

func _init() -> void:
	var a := OS.get_cmdline_user_args(); if a and a[0] == "play": _play(int(a[1]), int(a[2])); quit(); return
	_ground(); _throne(); _score(); _fight(); _steal(); _heat(); _volcano()
	print("\n", "all as it should be" if bad == 0 else "%d WRONG" % bad); quit()

func _ground() -> void:
	var s := HillSim.new(1, 0, c); var worst := 0; var sum := 0
	for p in c.starts: var n := s.way_length(p, s.shore(0)); worst = maxi(worst, n); sum += n
	say(worst > 0 and worst < 62, "from the foot to the rim: %.1f s on average, %.1f s at worst, at a plain run" % [sum * 1.15 / c.starts.size() / Tune.RUN_SPEED, worst * 1.15 / Tune.RUN_SPEED])
	for i in 4:
		var t := HillSim.new(1, 0, c); for j in 4: if j != i: t._bar(j, true)
		say(c.starts.all(func(p): return t.nav.get_id_path(t._open_cell(p), t._open_cell(t.shore(0))).size() > 0), "with only way %d open, everyone can still get up" % i)
	say(c.highs.size() >= 6 and c.highs.all(func(p): return p.y > Tune.ERUPT_TOP + .3), "%d places to come back to stay above the eruption" % c.highs.size())
	# Straight at the cone: no way up but the ways up
	var r := HillSim.new(2, 8, c); var up := 0
	for k in 90:
		var an := k * TAU / 90; var w := r.runners[0]; var v := CraterGround.dir(an) * 19.0; w.pos = Vector3(v.x, 0, -v.y); w.pos.y = c.height(v.x, -v.y); w.st = MatchSim.S.RUN; w.safe = 9.0; var from := w.pos.y; if from > .8 or c.deadly(w.pos.x, w.pos.z): continue
		for i in 45: w.input.move = -CraterGround.dir(an); w.input.leap = i % 20 == 0; r.step()
		if w.st == MatchSim.S.RUN and w.pos.y > 4.0 and c.way_of(w.pos.x, w.pos.z).x < 0 and Vector2(w.pos.x, w.pos.z).length() < 16.0 and absf(wrapf(atan2(-w.pos.z, w.pos.x) - an, -PI, PI)) < .02: up += 1
	say(up == 0, "nobody can run straight up the cone (%d of 90 did)" % up)

func _throne() -> void:
	var L := []
	for n in 5:
		var s := few(maxi(n, 1)); for i in n: on(s, i, Tune.SLAB_RADIUS * .74, (i - (n - 1) * .5) * .95)
		var top := 0.0; var fell := 0
		for k in 105:
			for i in n: if s.runners[i].st == MatchSim.S.RUN: s.runners[i].stamina = 1.0
			s.step(); top = maxf(top, s.tilt())
		for i in n: fell += int(s.runners[i].st != MatchSim.S.RUN or not s.on_throne(s.runners[i]))
		L.append([snappedf(top, .1), fell])
	print("      lean and how many slid off, for 0 to 4 lizards at one edge: ", L)
	say(L[1][0] < 5.0 and L[1][1] == 0, "one barely moves it"); say(L[2][0] > Tune.SLAB_SLIPPERY, "two on one side make it slippery"); say(L[3][1] == 3 and L[4][1] == 4, "three or more slide off, all of them")
	var s := few(4); on(s, 0, 2.2, 0); on(s, 1, -2.2, 0); on(s, 2, 0, 2.2); on(s, 3, 0, -2.2); var t := 0.0; for i in 60: s.step(); t = maxf(t, s.tilt())
	say(t < 2.0, "four spread evenly leave it level (%.1f)" % t)
	s = HillSim.new(4, 8, c); var ph := []; var was := -1; var at := 0.0; var spots := []
	for i in 30 * 110:
		s.step(); s.events.clear()
		if s.phase != was: if was >= 0: ph.append([HillSim.P.keys()[was], snappedf(s.time - at, .1)])
		if s.phase != was: was = s.phase; at = s.time; if was == 0: spots.append(s.spot)
	print("      ", ph, "  spots ", spots); say(ph[1][1] + ph[2][1] + ph[3][1] > 44.0 and spots[0] != spots[1], "a slab lasts about %d s and the next comes up somewhere else" % int(ph[1][1] + ph[2][1] + ph[3][1]))

func _score() -> void:
	var s := few(2); var a := on(s, 0); s.runners[1].pos = c.starts[0]; run(s, 5.2); say(s.lit(a) == 1 and s.held[0] > 5.0, "alone for 5 s lights one group (%.1f)" % s.held[0])
	on(s, 1, 1.5, 0); var h: float = s.held[0]; run(s, 1.0); say(s.held[0] - h < .1 and s.held.get(1, 0.0) < .1, "with two on it nobody scores")
	s = few(2); on(s, 0); s.runners[1].pos = c.starts[0]; s.left = 9999.0; for i in 30 * 80: s.runners[0].stamina = 1.0; s.step(); if s.over: break
	say(not s.over and s.held[0] < Tune.HILL_TARGET, "one hold, however long, stops at %.1f s of %d" % [s.held[0], int(Tune.HILL_TARGET)])
	s = few(3); s.held = {0: 12.0, 1: 11.0, 2: 6.0}; on(s, 0); on(s, 1, 1.0, 0); s.runners[2].pos = c.starts[0]; s.time = Tune.HILL_SECONDS - .5; s.stays = true; s.erupts = 0.0; var e := run(s, 3.0); say(not s.over and has(e, "tie"), "level at the end: it goes on")
	s.runners[1].pos = c.highs[0]; s.runners[2].pos = c.highs[3]; run(s, 2.6); say(not s.over, "2.6 s alone does not settle it"); run(s, .8); say(s.over and s.winner == s.runners[0] and s.goal.place(s, s.runners[0]) == 1, "3 s alone does")
	s = few(3); s.held = {0: 12.0, 1: 11.0, 2: 6.0}; s.runners[0].pos = c.highs[0]; s.runners[1].pos = c.highs[2]; on(s, 2); s.time = Tune.HILL_SECONDS - .1; s.stays = true; s.erupts = 0.0; run(s, 3.6); say(not s.over, "someone who is not level cannot take it that way (%d groups)" % s.lit(s.runners[2]))
	s = few(3); s.held = {0: 16.0, 1: 11.0}; for i in 3: s.runners[i].pos = c.highs[i * 2]; s.time = Tune.HILL_SECONDS - .1; run(s, .3); say(s.over and s.winner == s.runners[0], "not level: the most lit spines win on time")

func _butt(s: HillSim, i: int, hold: float) -> void: s.runners[i].input.roll = true; s.runners[i].input.use = true; for k in int(hold * 30): s.step()
func _fight() -> void:
	var far := []
	for hold in [0.0, .9]:
		var s := few(2); var a := s.runners[0]; var b := s.runners[1]; for q in [[a, 0.0], [b, 1.6]]: q[0].pos = c.starts[2] + Vector3(c.starts[2].z, 0, -c.starts[2].x).normalized() * q[1]; q[0].pos.y = c.height(q[0].pos.x, q[0].pos.z); q[0].prev = q[0].pos
		var u := (b.pos - a.pos).normalized(); a.yaw = MatchSim.dir_yaw(u.x, u.z); a.input.roll = true; a.input.use = hold > 0; s.step(); for k in int(hold * 30): s.step()
		a.input.use = false; var x := b.pos; run(s, 1.2); far.append(b.pos.distance_to(x))
	say(far[0] > 1.5 and far[1] > far[0] * 1.6, "a tap throws %.1f m, a full charge %.1f m" % far)
	var s := few(1); var a := s.runners[0]; a.pos = Vector3(-24, c.height(-24, 9), 9); a.yaw = MatchSim.dir_yaw(0, 1); a.input.roll = true; a.input.use = true; s.step(); for k in 28: s.step()
	a.input.use = false; var z := a.pos.z; var e := run(s, 1.4); say(has(e, "skids") and a.pos.z - z > 7.0, "a charged miss slides on, %.1f m in all" % (a.pos.z - z))
	s = few(2); a = s.runners[0]; var b := s.runners[1]; for q in [[a, 0.0, 1], [b, 5.0, -1]]: q[0].pos = Vector3(-26.0 + q[1], 0, 7.0); q[0].pos.y = c.height(q[0].pos.x, 7.0); q[0].prev = q[0].pos; q[0].yaw = MatchSim.dir_yaw(q[2], 0); q[0].input.roll = true; q[0].input.use = true
	s.step(); for k in 28: s.step()
	a.input.use = false; b.input.use = false; e = run(s, .3); say(has(e, "clash") and a.vel.x < 0 and b.vel.x > 0, "two charges head to head throw both back")
	# Over the edge of the ledge, hanging on
	for how in ["nothing", "taps", "stomp"]:
		s = few(2); a = s.runners[0]; b = s.runners[1]; var v := CraterGround.dir(4.4); var P := v * 15.2; a.pos = Vector3(P.x, c.height(P.x, -P.y), -P.y); a.prev = a.pos; b.pos = Vector3(P.x * .93, 0, -P.y * .93); b.pos.y = c.height(b.pos.x, b.pos.z); b.prev = b.pos
		s._throw(a, Vector3(v.x, 0, -v.y), 9.0, 0.0, .3, b); e = []; var t := 0.0; var hung := 0.0
		for k in 30 * 4:
			if s.clings.has(0): hung += 1.0 / 30; a.input.mash = how == "taps" and k % 5 == 0
			if how == "stomp" and hung > .5 and s.clings.has(0): b.pos = s.clings[0][1]; b.pos.y = c.height(b.pos.x, b.pos.z); b.input.leap = true
			s.step(); e.append_array(s.events); s.events.clear(); t += 1.0 / 30
		say(has(e, "clings") and (has(e, "climbs") if how == "taps" else has(e, "lets_go") and not has(e, "climbs")) and (how != "stomp" or has(e, "stomp")) and (how != "nothing" or absf(hung - 2.0) < .1), "knocked off the ledge, %s: hung %.1f s and %s" % [how, hung, "climbed back" if has(e, "climbs") else "fell"])
	if not Tune.HILL_SNEEZE: return
	s = few(2); a = on(s, 0); b = on(s, 1, 1.6, 0); a.yaw = MatchSim.dir_yaw(1, 0); a.input.spit = true; e = run(s, .2); say(has(e, "blinded") and s.blind.has(1), "a sneeze blinds whoever is in front"); a.input.spit = true; e = run(s, .2); say(not has(e, "sneeze"), "and cannot be done again at once"); run(s, 1.0); say(not s.blind.has(1), "it wears off")

func _steal() -> void:
	var drop := func(s: HillSim, i: int): s.kill(s.runners[i], MatchSim.K.LAVA)
	var s := few(4); s.held = {0: 12.0, 1: 7.0, 2: 3.0}; for i in 4: s.runners[i].pos = c.highs[i * 2]
	s.shoved[0] = [1, s.time - 1.0]; drop.call(s, 0); s.step(); say(is_equal_approx(s.held[0], 12.0 - Tune.STEAL_WORTH) and is_equal_approx(s.held[1], 7.0 + Tune.STEAL_WORTH), "shoved in: %.1f s each way" % Tune.STEAL_WORTH)
	s.shoved[2] = [3, s.time]; drop.call(s, 2); s.step(); say(is_equal_approx(s.held[2], 3.0) and s.held.get(3, 0.0) == 0.0, "nothing lit, nothing taken")
	s = few(4); s.held = {0: 12.0, 1: 7.0}; for i in 4: s.runners[i].pos = c.highs[i * 2]
	s.shoved[0] = [1, s.time - 3.5]; s.slid[0] = [2, s.time]; drop.call(s, 0); s.step(); say(is_equal_approx(s.held.get(2, 0.0), Tune.STEAL_WORTH) and is_equal_approx(s.held[1], 7.0), "an old shove does not count, the one who tipped it does")
	s = few(4); s.held = {0: 12.0}; for i in 4: s.runners[i].pos = c.highs[i * 2]
	drop.call(s, 0); s.step(); say(is_equal_approx(s.held[0], 12.0), "nobody's doing: nothing lost")
	# All at once, in every order
	var same := true; var first := {}
	for o in [[0, 1, 2, 3], [3, 2, 1, 0], [2, 0, 3, 1]]:
		s = few(5); s.held = {0: 11.0, 1: 6.0, 2: 1.0, 3: 22.0, 4: 0.0}; for i in 5: s.runners[i].pos = c.highs[i]
		s.shoved = {0: [1, s.time], 1: [0, s.time], 2: [3, s.time], 3: [2, s.time]}; for i in o: drop.call(s, i)
		s.step(); var sum := 0.0; for v in s.held.values(): sum += v
		same = same and is_equal_approx(sum, 40.0); if first.is_empty(): first = s.held.duplicate()
		for k in first: same = same and is_equal_approx(first[k], s.held[k])
	say(same and is_equal_approx(first[0], 11.0) and is_equal_approx(first[2], 1.0 + Tune.STEAL_WORTH) and is_equal_approx(first[3], 22.0 - Tune.STEAL_WORTH), "four fall at once: the same in any order, none lost or made")
	s = few(3); s.held = {0: 38.0, 1: 8.0}; for i in 3: s.runners[i].pos = c.highs[i * 2]
	s.shoved[1] = [0, s.time]; drop.call(s, 1); s.step(); say(s.over and s.winner == s.runners[0] and s.ended == "stolen", "a steal that lights the eighth wins there and then")

func _heat() -> void:
	var s := few(1); var a := on(s, 0); s.stays = true; run(s, 3.0); say(s.fresh(a), "fresh at 3 s"); run(s, 2.0); say(not s.fresh(a) and not s.hot(a), "not at 5 s"); run(s, 10.5); say(s.hot(a), "scorched by 15.5 s"); run(s, 10.0); say(s.spent.has(0), "burnt out by 25.5 s")
	a.pos = c.pools[0]; var t := 0.0; while s.hot(a) and t < 40.0: s.step(); t += MatchSim.DT
	var pool := t; s.heat[0] = Tune.HEAT_SPENT; s.scorched[0] = true; a.pos = c.starts[1]; t = 0.0; while s.hot(a) and t < 60.0: s.step(); t += MatchSim.DT
	say(pool < 4.0 and t > pool * 5.0, "cools in %.1f s in a pool, %.1f s elsewhere" % [pool, t])
	say(c.in_pool(c.pools[3]), "and there is one up on the ledge")

func _volcano() -> void:
	var s := HillSim.new(6, 8, c); var least := 4; var shut := {}; var began := {}; var warned := 99.0
	for i in 30 * 200:
		s.step(); least = mini(least, range(4).filter(func(k): return c.streams[k] < 0).size())
		for e in s.events: if e.t == "stream": began[e.x] = s.time; shut[e.x] = shut.get(e.x, 0) + 1
		for e in s.events: if e.t == "pours": warned = minf(warned, s.time - began[e.x])
		s.events.clear()
	say(least >= 2, "never fewer than %d ways open; shut in 200 s: %s" % [least, shut]); say(warned >= 1.0, "%.1f s of warning before any lava" % warned)
	s = HillSim.new(7, 8, c); s.held[2] = 30.0; s.step(); say(s.erupts >= 0, "six lit groups set it off")
	s = HillSim.new(8, 8, c); s.time = Tune.ERUPT_AT; s.step(); say(s.erupts >= 0, "so do four minutes"); var warn := 0.0; var pose := s.spot
	for i in 30 * 58:
		s.step(); if c.flood > CraterGround.FLOOD_LOW + .01 and warn == 0: warn = s.erupts
	say(c.flood < CraterGround.TERRACE - .4 and c.flood > 5.0, "it stops at %.2f, below the ledge at %.2f; %.1f s of warning" % [c.flood, CraterGround.TERRACE, warn]); say(s.phase == HillSim.P.FLOATS and s.stays, "the slab stays")
	say(s.runners.all(func(r): return r.st == MatchSim.S.DEAD or r.pos.y > 5.3), "everybody left is above it")

var R0 := []
func _play(n: int, from: int) -> void:
	for m in n:
		var s := HillSim.new(from + m, 0, c); var lead := ""; var deaths := 0; var low := 4; var cuts := {}; var ticks := 0; var cost := 0; var spines := 0; var rocks := 0; var why := {}; var use_ := {free = 0, one = 0, more = 0, gone = 0}
		while not s.over:
			var hit := s.shoved.duplicate(); var tip := s.slid.duplicate(); var u := Time.get_ticks_usec(); s.step(); cost += Time.get_ticks_usec() - u; ticks += 1; low = mini(low, range(4).filter(func(k): return c.streams[k] < 0).size())
			for e in s.events:
				if e.t == "death": 
					deaths += 1; rocks += int(e.x == MatchSim.K.EMBER); var v := s.runners[e.who]; var P: Vector3 = v.pos; var d := Vector2(P.x, P.z).length()
					var w := "rock" if e.x == MatchSim.K.EMBER else "fell off the world" if e.x != MatchSim.K.LAVA else "shoved" if s.time - hit.get(v.id, [0, -99.0])[1] < 2.5 else "foot" if d > CraterGround.LAKE + 1.0 else "slab sank" if s.phase != HillSim.P.FLOATS else "tipped" if s.time - tip.get(v.id, [0, -99.0])[1] < 1.5 else "jump"; why[w] = why.get(w, 0) + 1
				if e.t in ["clings", "climbs", "kick", "butted", "tips"]: why[e.t] = why.get(e.t, 0) + 1
				if e.t == "spine": spines += 1
				if e.t == "erupts": var b := s.goal.best(s); lead = b.name if b else "nobody"
			for r in s.runners: var w := Vector2(r.pos.x, -r.pos.z).rotated(-CraterGround.SHORT); if absf(w.y) < 1.0 and w.x < 19.4 and w.x > 17.0 and r.pos.y > 3.0: cuts[str(r.id) + "/" + str(int(s.time / 8))] = true
			s.events.clear(); var up := s.runners.filter(func(q): return s.on_throne(q)).size(); use_["gone" if s.phase != HillSim.P.FLOATS else "free" if up == 0 else "one" if up == 1 else "more"] += 1
		for k in use_: use_[k] = roundi(100.0 * use_[k] / ticks)
		R0 = [why, use_]
		var R := s.report(); R["ahead at the eruption"] = lead; R["deaths"] = deaths; R["by rocks"] = rocks; R["ways open, least"] = low; R["short cuts"] = cuts.size(); R["ms a tick"] = snappedf(cost / 1000.0 / ticks, .01); print("MATCH ", from + m, " ", R, " WHY ", R0)
