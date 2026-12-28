## Runs whole matches with no graphics and reports survival and causes of death.
## godot --headless --path . -s tests/balance.gd -- 6
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a else 4
	var base := int(a[1]) if a.size() > 1 else 1
	var tot := 0; var k := []; k.resize(MatchSim.K.size()); k.fill(0); var us := 0; var ticks := 0; var esc := 0; var grabs := 0
	for m in n:
		var s := BeachSim.new(base + m, 0, Course.new(11)); if OS.get_environment("WX"): s.weather = Weather.new(OS.get_environment("WX"), base + m)
		var t0 := Time.get_ticks_usec()
		var marks := {}
		if "herd" in a: s.herd = Herd.new(s.runners[0], s)
		while not s.over and s.tick < 30 * 340:
			s.step()
			for e in s.events:
				if e.t == "death": k[e.x] += 1
				if e.t == "escape": esc += 1
				if e.t == "grab": grabs += 1
			s.events.clear()
			if s.tick % 450 == 0: marks[int(s.time)] = s.alive
		us += Time.get_ticks_usec() - t0; ticks += s.tick
		tot += s.finished
		var ft: Array = s.runners.filter(func(r): return r.st == MatchSim.S.DONE).map(func(r): return r.time)
		var best := MatchSim.S.keys()
		print("match ", m, " survivors ", s.finished, " first ", snappedf(ft.min(), .1) if ft else -1, " last ", snappedf(ft.max(), .1) if ft else -1, " alive@t ", marks)
		assert(best.size() == 6)
	print("avg survivors %.1f | snake %d hawk %d shark %d eel %d sealion %d fall %d arrow %d boulder %d drown %d shell %d | grabs %d escapes %d | %.2f ms/tick" % [tot / float(n), k[0], k[1], k[2], k[3], k[4], k[5], k[6], k[7], k[8], k[9], grabs, esc, us / 1000.0 / ticks])
	print("weather ", OS.get_environment("WX"), " took ", k.slice(MatchSim.K.HAIL)); quit()
