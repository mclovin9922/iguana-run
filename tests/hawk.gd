## A hawk flown three ways, whole rounds with no graphics: diving blind, picking
## targets clumsily, picking them well.
## gd --headless --path . -s tests/hawk.gd -- <style 0-2> <rounds> <first seed>
extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var style := int(a[0]) if a else 1; var n := int(a[1]) if a.size() > 1 else 4; var s0 := int(a[2]) if a.size() > 2 else 1
	var course := Course.new(11); var tot := {eaten = 0, dives = 0, misses = 0, grabs = 0, lost = 0}; var each := []; var secs := 0.0; var bad := 0; var did := [0, 0, 0, 0]; var safe := 0; var us := 0; var ticks := 0; var rolls := 0; var others := 0
	for k in n:
		var sim := BeachSim.new(s0 + k, 0, course); var q := sim.fly_hawk(HawkBot.new(style, s0 + k)); var b: HawkBody = q.body; var stuck := 0.0; var was := q.pos; var t0 := Time.get_ticks_usec(); var fr := {}
		while not sim.over and sim.tick < 30 * 200:
			sim.step()
			stuck = stuck + MatchSim.DT if q.pos.distance_to(was) < .02 and not q.st in [6, 7, 8, 10] else 0.0; was = q.pos
			if stuck > 1.0 or not q.pos.is_finite() or q.st != 10 and sim.course.height(q.pos.x, q.pos.z) > q.pos.y + .1: bad += 1
			for r in sim.runners:
				if r.fear_do and r.fear > 0 and fr.get(r.id, 0) != r.fear_do: did[r.fear_do] += 1
				fr[r.id] = r.fear_do if r.fear > 0 else 0
			for e in sim.events:
				if e.t == "roll_ok": rolls += 1
				if e.t == "death" and e.x != MatchSim.K.HAWK: others += 1
			sim.events.clear()
		us += Time.get_ticks_usec() - t0; ticks += sim.tick
		for f in tot: tot[f] += b.get(f)
		each.append(b.eaten); secs += sim.time; safe += sim.finished
	print("style %d  eaten %s avg %.1f  dives %.1f  grabs %.1f  missed %.1f  got away %.1f  | round %.0f s  reached safety %.1f  killed by others %.1f  | dug %d hid %d bolted %d rolled %d  | bad ticks %d  %.2f ms/tick" % [style, each, tot.eaten / float(n), tot.dives / float(n), tot.grabs / float(n), tot.misses / float(n), tot.lost / float(n), secs / n, safe / float(n), others / float(n), did[1], did[2], did[3], rolls, bad, us / 1000.0 / ticks])
	quit()
