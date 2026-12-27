extends SceneTree
## The crater: how long every start takes to every hill, that the hawk comes for a king who
## stays, that two on top score nothing, and that a butt throws someone off.
func _init() -> void:
	var c := CraterGround.new(); var worst := 0.0; var sum := 0.0; var n := 0
	for h in 3: for st in c.starts:
		var s := HillSim.new(3, 0, c); s.active = h; s.left = 99.0; var r := s.runners[0]; for o in s.runners: if o != r: o.st = MatchSim.S.DONE; o.time = -9.0
		r.pos = st; r.skill = .9; s.style[0] = 1.0; s.preds.clear()
		while not s.on_hill(r.pos) and s.time < 15.0: s.step()
		worst = maxf(worst, s.time); sum += s.time; n += 1
	print("start to hill: average %.1f s, slowest %.1f s of %d ways" % [sum / n, worst, n])
	var s := HillSim.new(5, 2, c); s.left = 99.0; var a := s.runners[0]; var b := s.runners[1]; for o in s.runners: if o.id > 1: o.st = MatchSim.S.DONE; o.time = -9.0
	a.pos = c.hills[s.active]; b.pos = c.starts[0]; var seen := ""
	while s.time < 40.0 and a.st == MatchSim.S.RUN: s.events.clear(); s.step(); for e in s.events: if e.t in ["notice", "screech", "swoop", "grab"]: seen += "%s %.1f  " % [e.t, s.time]
	s.events.clear(); print("alone on top, never moving: ", seen, " scored %.1f" % s.held.get(0, 0.0))
	s = HillSim.new(5, 2, c); s.left = 99.0; a = s.runners[0]; b = s.runners[1]; for o in s.runners: if o.id > 1: o.st = MatchSim.S.DONE; o.time = -9.0
	s.preds.clear(); a.pos = c.hills[s.active] + Vector3(-.9, 0, 0); b.pos = c.hills[s.active] + Vector3(.9, 0, 0); for i in 90: s.step()
	print("two on top for 3 s scored ", s.held); a.yaw = MatchSim.dir_yaw(1, 0); a.input.roll = true; for i in 40: s.step()
	print("after a butt: thrown %.1f m from the middle, off the top %s, the winner scored %.1f" % [Vector2(b.pos.x - c.hills[s.active].x, b.pos.z - c.hills[s.active].z).length(), not s.on_hill(b.pos), s.held.get(0, 0.0)])
	quit()
