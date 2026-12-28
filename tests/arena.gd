extends SceneTree
## Whole matches of any map with nobody at the controls:
## godot --headless --path . -s tests/arena.gd -- <map> <matches> <first seed> [hunt]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var m := Maps.one(a[0]); var many := int(a[1]) if a.size() > 1 else 2; var s0 := int(a[2]) if a.size() > 2 else 1; var hunt := a.size() > 3
	var t0 := Time.get_ticks_msec(); var c := m.ground(); print("ground ", Time.get_ticks_msec() - t0, " ms"); var cost := 0; var ticks := 0; var bad := 0; var stuck := 0; var idle := 0.0; var by := {}; var evs := {}
	for n in many:
		t0 = Time.get_ticks_msec(); var s: MatchSim = m.rules(s0 + n, 0, c); if n == 0: print("rules ", Time.get_ticks_msec() - t0, " ms")
		if OS.get_environment("WX"): s.weather = Weather.new(OS.get_environment("WX"), s0 + n)
		if hunt: s.fly_hawk(HawkBot.new(1 + n % 2, s0 + n))
		var still := {}
		while not s.over and s.time < 400:
			var u := Time.get_ticks_usec(); s.step(); cost += Time.get_ticks_usec() - u; ticks += 1
			for e in s.events:
				evs[e.t] = evs.get(e.t, 0) + 1
				if e.t == "death": var k: String = MatchSim.K.keys()[e.x]; by[k] = by.get(k, 0) + 1
			s.events.clear()
			for r in s.runners:
				if not r.pos.is_finite() or absf(r.pos.x) > 200 or absf(r.pos.z) > 200 or r.pos.y < -30 and r.st != MatchSim.S.DEAD: bad += 1
				if s.tick % 30 == 0 and still.get(r.id, [0, 0])[1] == 15: print("STILL ", r.id, " side ", r.side, " at ", r.pos, " t ", snappedf(s.time, 1), " want ", r.want, " stun ", r.stun, " bury ", r.bury)
				if s.tick % 30 == 0 and r.st in [MatchSim.S.RUN, MatchSim.S.SWIM]: var w: Array = still.get(r.id, [r.pos, 0]); still[r.id] = [r.pos, w[1] + 1 if r.pos.distance_to(w[0]) < .4 and r.bury <= 0 else 0]; idle = maxf(idle, still[r.id][1])
		if s is ArenaSim: stuck += s.stuck
		var v := s.runners.map(func(r): return s.goal.score(s, r)); var sorted := v.duplicate(); sorted.sort(); sorted.reverse(); var w := s.goal.best(s)
		print("match ", s0 + n, "  %.0f s  alive %d  winner %s  scores " % [s.time, s.alive, w.name if w else "shared"], sorted.map(func(x): return snappedf(x, .1)), ("  hawk ate %d" % s.preds.filter(func(q): return q.body)[0].body.eaten) if hunt else "")
	print("deaths ", by, "\nevents ", evs, "\nout of place ", bad, "  freed ", stuck, "  longest stand-still %d s  %.2f ms a tick" % [idle, cost / 1000.0 / ticks]); quit()
