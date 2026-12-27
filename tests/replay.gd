extends SceneTree
## Replays must be the match, not something like it. Runs matches with the tape
## going, then puts every frame of it into an empty match and compares that with
## what was really there: gd --headless --path . -s tests/replay.gd -- <seed> <matches>
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var s0 := int(a[0]) if a else 1; var many := int(a[1]) if a.size() > 1 else 2
	var frames := 0; var wrong := 0; var cost := 0; var ticks := 0; var stepcost := 0; var deaths := 0
	for n in many:
		var c := Course.new(11); var sim := BeachSim.new(s0 + n, 0, c); sim.runners[0].star = true; var tape := Tape.new(); var truth := {}
		if (s0 + n) % 2 == 0: sim.fly_hawk(HawkBot.new(2, s0 + n))
		for i in 30 * 100:
			var t0 := Time.get_ticks_usec(); sim.step(); var t1 := Time.get_ticks_usec(); tape.add(sim, sim.runners[0].pos); cost += Time.get_ticks_usec() - t1; stepcost += t1 - t0; ticks += 1
			truth[sim.tick] = _all(sim); truth.erase(sim.tick - 400); for e in sim.events: deaths += int(e.t == "death"); 
			sim.events.clear()
			if i % 300 == 299:
				var pup := tape.puppet(sim)
				for f in tape.frames:
					tape.pose(pup, f, 0.0); var T: Dictionary = truth[int(round(f.time * 30.0))]; frames += 1
					for id in f.r: wrong += int(_r(pup.runners[id]) != T.r[id])
					for id in f.q: wrong += int(_q(pup.preds[id]) != T.q[id])
			if sim.over: break
	print("REPLAY frames compared ", frames, "  differences ", wrong, "  deaths ", deaths, "  recording costs %.0f us a tick, a tick of the match %.0f" % [float(cost) / ticks, float(stepcost) / ticks]); quit(int(wrong > 0))

func _r(r: MatchSim.Runner) -> Array: return [r.st, r.pos, r.yaw, r.bury, r.tail, r.leg, r.under, r.killer, r.roll_t, r.stun > 0]
func _q(q: MatchSim.Pred) -> Array: return [q.st, q.pos, q.yaw, q.target.id if q.target else -1]
func _all(sim: MatchSim) -> Dictionary:
	var o := {r = {}, q = {}}
	for r in sim.runners: o.r[r.id] = _r(r)
	for q in sim.preds: o.q[q.id] = _q(q)
	return o
