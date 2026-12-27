extends SceneTree
## Which way of playing works? The same lizards, equally sharp, spread over the
## same matches, each group held to one style. Also reports how the pack uses
## the beach, and anyone left stuck.
## godot --headless --path . -s tests/styles.gd -- <matches> <seed>
const STYLE := ["sprint held down", "never sprint or dig", "sprint in bursts", "bursts, creeping and digging"]
class Trial extends BeachSim:
	func _brain(r: Runner) -> void:
		r.skill = .65; super._brain(r); var i := r.input; var k := r.id % 4
		if r.st == S.NEST or r.st == S.HELD: return
		if k == 0: i.sprint = true
		if k == 1: i.sprint = false
		if k < 3: r.bdig = minf(r.bdig, 0.0); i.dig = false; if r.bwalk: i.move = r.want
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a else 2; var base := int(a[1]) if a.size() > 1 else 1; var c := Course.new(11)
	var surf := [0, 0, 0, 0]; var home := [0, 0, 0, 0]; var t_surf := [0.0, 0.0, 0.0, 0.0]; var digs := 0; var band := [0, 0, 0, 0, 0]; var seat := [0, 0, 0, 0]; var ate := [{}, {}, {}, {}]
	for m in n:
		var s := Trial.new(base + m, 0, c); var got := {}
		for r in s.runners: seat[r.id % 4] += 1
		while not s.over and s.time < 200.0:
			s.step()
			for e in s.events:
				if e.t == "digin": digs += 1
				if e.t == "death": var d: Dictionary = ate[e.who % 4]; var w: String = MatchSim.K.keys()[e.x]; d[w] = d.get(w, 0) + 1
			s.events.clear()
			if s.tick % 15 == 0:
				for r in s.runners:
					if r.st == MatchSim.S.RUN and -r.pos.z < Course.LAVA: band[clampi(int((r.pos.x / Tune.HALF_WIDTH + 1.0) * 2.5), 0, 4)] += 1
					if -r.pos.z > Course.LAVA and not got.has(r.id) and r.alive(): got[r.id] = 1; surf[r.id % 4] += 1; t_surf[r.id % 4] += s.time
		for r in s.runners:
			if r.st == MatchSim.S.DONE: home[r.id % 4] += 1
			elif r.alive(): print("  STUCK seed ", base + m, " id ", r.id, " st ", r.st, " at ", r.pos, " want ", r.want, " vel ", r.vel, " bury ", r.bury, " under ", r.under)
	for k in 4: print("%-30s reached the lava %d%% (%.0f s)  finished %d of %d  %s" % [STYLE[k], 100.0 * surf[k] / seat[k], t_surf[k] / maxf(surf[k], 1), home[k], seat[k], ate[k]])
	var all := 0; for b in band: all += b
	print("digs a match ", digs / n, "   share of the beach used, left to right: ", band.map(func(b): return "%d%%" % (100.0 * b / all))); quit()
