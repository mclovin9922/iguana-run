extends SceneTree
## Cost of each part of a simulation tick: godot --headless --path . -s tests/bench.gd
func _init() -> void:
	var sim := BeachSim.new(5, 1, Course.new(11)); var me: MatchSim.Runner = sim.runners[0]; me.bot = true; me.skill = 1.0
	sim.herd = Herd.new(me, sim, 85)
	for at in [12.0, 45.0, 60.0, 85.0]:
		while sim.time < at: sim.step(); sim.events.clear(); me.safe = 9.0; me.hp = 1.0
		var out := "t=%d  " % at
		var parts := {
			brain = func(): for r in sim.runners: if r.st != MatchSim.S.DEAD and r.bot: sim._brain(r),
			move = func(): for r in sim.runners: if r.st != MatchSim.S.DEAD and r.st != MatchSim.S.DONE: sim._move(r),
			separate = func(): sim._separate(),
			snakes = func(): for q in sim.preds: if q.kind == 0: sim._snake(q),
			hawks = func(): for q in sim.preds: if q.kind == 1: sim._hawk(q),
			sea = func(): for q in sim.preds: if q.kind == 2: sim._shark(q) elif q.kind == 3: sim._eel(q) elif q.kind == 4: sim._sealion(q),
			herd = func(): sim.herd.step(sim)}
		var t0 := Time.get_ticks_usec(); for i in 60: sim.step(); sim.events.clear()
		out += "STEP %.2f ms  " % ((Time.get_ticks_usec() - t0) / 60000.0)
		for k in parts:
			var t := Time.get_ticks_usec(); for i in 30: sim.tick += 1; parts[k].call(); sim.events.clear()
			out += "%s %.2f  " % [k, (Time.get_ticks_usec() - t) / 30000.0]
		print(out)
	quit()
