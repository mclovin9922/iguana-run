extends SceneTree
## Fingerprint of lizard mode: every position, state and event of whole matches.
## Same numbers before and after a change means it plays exactly the same.
## gd --headless --path . -s tests/same.gd -- <first seed> <matches>
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var s0 := int(a[0]) if a else 1; var n := int(a[1]) if a.size() > 1 else 2
	var course := Course.new(11)
	for k in n:
		var sim := MatchSim.new(s0 + k, 1, course); var me := sim.runners[0]; var h := 17; var inputs := RandomNumberGenerator.new(); inputs.seed = 99 + k
		sim.herd = Herd.new(me, sim, 60)
		while not sim.over and sim.time < 200.0:
			if sim.tick % 9 == 0:
				var i := me.input; i.move = Vector2(inputs.randf_range(-.5, .5), 1); i.sprint = inputs.randf() < .4; i.dig = inputs.randf() < .12 and me.st == MatchSim.S.RUN
				i.leap = inputs.randf() < .1; i.mash = inputs.randf() < .8; i.roll = inputs.randf() < .1; i.dive = inputs.randf() < .06
			sim.step()
			for r in sim.runners: h = hash([h, r.pos, r.vel, r.st, r.stamina, r.bury])
			for q in sim.preds: h = hash([h, q.pos, q.yaw, q.st])
			for x in sim.herd.all: h = hash([h, x.pos, x.st])
			for e in sim.events: h = hash([h, e.t, e.pos, e.who])
			sim.events.clear()
		print("seed %d  ticks %d  alive %d  me %d at %.2f  fingerprint %d" % [s0 + k, sim.tick, sim.alive, me.st, -me.pos.z, h])
	quit()
