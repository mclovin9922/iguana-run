## Whole beach matches with everybody in them: who lives, what the birds eat, what gets the birds.
## gd --headless --path . -s tests/lobby.gd -- <matches> <first seed>
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a else 2; var s0 := int(a[1]) if a.size() > 1 else 1; var course := Course.new(11); var bad := 0
	for k in n:
		var sim := BeachSim.new(s0 + k, 0, course); var c := {}; var us := Time.get_ticks_usec(); var why := []; why.resize(MatchSim.K.size()); why.fill(0); var aim := {}; var early := 0; var soon := 9.0; var smell := {}
		while not sim.over and sim.tick < 30 * 340:
			sim.step()
			for e in sim.events:
				c[e.t] = c.get(e.t, 0) + 1
				if e.t == "death": why[e.x] += 1
				if e.t == "gun_aim": aim[e.x] = sim.time
				if e.t == "sea_bird": smell[e.x] = sim.time
				if e.t == "bird_dead":
					var kind: int = sim.preds[e.x].body.killer; var t0: float = (aim if kind == MatchSim.K.ARROW else smell).get(e.x, -9.0); soon = minf(soon, sim.time - t0)
			for q in sim.birds:
				if not q.pos.is_finite() or q.st in [0, 2, 4] and q.pos.y < sim.course.height(q.pos.x, q.pos.z) - .1: bad += 1
			sim.events.clear()
		var b := func(s): return c.get(s, 0)
		print("seed %d  %.0f s  survived %d  birds ate %s alive %d  | took: hawk %d snake %d shark %d sealion %d eel %d arrow %d boulder %d fall %d | aimed %d fired %d+%d winged %d birds dead %d  into the water %d noticed %d  shortest warning %.1f  bad %d  %.2f ms/tick" % [s0 + k, sim.time, sim.finished, sim.birds.map(func(q): return q.body.eaten), sim.birds.filter(func(q): return q.st != 10).size(), why[0 if MatchSim.K.HAWK == 0 else MatchSim.K.HAWK], why[MatchSim.K.SNAKE], why[MatchSim.K.SHARK], why[MatchSim.K.SEALION], why[MatchSim.K.EEL], why[MatchSim.K.ARROW], why[MatchSim.K.BOULDER], why[MatchSim.K.FALL], b.call("gun_aim"), b.call("gun_shot"), b.call("gun_bow"), b.call("winged"), b.call("bird_dead"), b.call("bird_in"), b.call("sea_bird"), soon, bad, (Time.get_ticks_usec() - us) / 1000.0 / sim.tick])
	quit()
