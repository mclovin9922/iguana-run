extends SceneTree
## Packet 2's promises, checked over whole matches and by hand-made cases.
## godot --headless --path . -s tests/grabs.gd -- <matches> <seed>
var bad := 0
func no(why: String) -> void: bad += 1; print("  FAIL ", why)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a else 1; var base := int(a[1]) if a.size() > 1 else 1; var c := Course.new(11)
	var S := MatchSim.S; var K := MatchSim.K; var last := [9e9, 9e9, 9e9]; var tally := {}; var fin := 0; var hurt_fin := 0
	for m in n:
		var s := BeachSim.new(base + m, 0, c); s.herd = Herd.new(s.runners[0], s); var draw := -99.0; var rolled := {}; var spot := {}
		while not s.over and s.time < 330.0:
			var was := s.runners.map(func(r): return [r.st, r.grabs, r.held_by.kind if r.held_by else -1])
			s.step()
			for b in s.boulders: for q in b.path.slice(-1): spot[Vector3i(b.get_instance_id() % 100000, roundi(q.x * 4), roundi(q.z * 4))] = s.time
			for e in s.events:
				tally[e.t] = tally.get(e.t, 0) + 1
				if e.t == "draw": draw = s.time
				if e.t == "escape" and (e.x in [K.SHARK, K.SEALION, K.ARROW, K.BOULDER] or was[e.who][1] >= 3): no("escaped %s on grab %d" % [K.keys()[e.x], was[e.who][1]])
				if e.t == "death":
					var r: MatchSim.Runner = s.runners[e.who]
					if e.x in [K.SHARK, K.SEALION]: last[0 if e.x == K.SHARK else 1] = minf(last[0 if e.x == K.SHARK else 1], s.time - r.warn[e.x])
					if e.x == K.BOULDER: last[2] = minf(last[2], s.time - r.warn[e.x])
					if e.x == K.ARROW and s.time - draw < 1.0: no("arrow with no warning")
					if e.x in [K.SHARK, K.SEALION, K.ARROW, K.BOULDER] and -r.pos.z < Tune.OPENING: no("instant killer in the opening")
			s.events.clear()
			for r in s.runners:
				if r.grabs >= 3 and r.st != S.DEAD: no("alive on grab %d" % r.grabs)
				var stuck := r.roll_t > 0 or r.rolled_by != null
				rolled[r.id] = rolled.get(r.id, 0) + 1 if stuck and r.st == S.RUN else 0
				if rolled[r.id] > 60: no("stuck in a roll: %d" % r.id); rolled[r.id] = -9999
		for r in s.runners:
			if r.st == S.DONE: fin += 1; hurt_fin += int(r.leg != 0 or not r.tail)
			elif r.alive() and r.st != S.NEST: print("  left behind: ", r.id, " st ", S.keys()[r.st], " at ", r.pos)
	print("matches ", n, "  finished ", fin, " (", hurt_fin, " of them injured)  shortest warning: shark %.2f  sea lion %.2f  boulder %.2f" % last)
	for w in last: if w < 1.0: no("warning under a second: %.2f" % w)
	print("grab %d escape %d tail %d leg %d lunge %d roll %d ok %d miss %d" % ["grab", "escape", "tail", "leg", "lunge", "roll", "roll_ok", "roll_miss"].map(func(k): return tally.get(k, 0)))
	if n == 0: cases(c)
	print("FAILURES " if bad else "all held ", bad); quit()

func pair(c: Course, herd := false) -> MatchSim:
	var s := BeachSim.new(5, 1, c)
	for r in s.runners: r.st = MatchSim.S.DEAD
	s.preds = s.preds.filter(func(q): return q.kind == MatchSim.K.SNAKE).slice(0, 1); s.hunter.t = 999
	for i in 2: var r := s.runners[i]; r.st = MatchSim.S.RUN; r.bot = false; r.pos = Vector3(i * .9, 0, -30); r.pos.y = c.height(r.pos.x, -30); r.prev = r.pos; r.vel = Vector3.ZERO
	s.alive = 2; s.preds[0].t = 999
	if herd: s.herd = Herd.new(s.runners[0], s, 2); s.herd.barrage = 999; s.herd.next = 999
	return s

func cases(c: Course) -> void:
	var S := MatchSim.S; var K := MatchSim.K
	# a snake striking at each moment of a roll
	for at in [.1, .3, .45, .55, .9, 1.4, 1.7]:
		var s := pair(c); var me := s.runners[0]; var o := s.runners[1]; var q := s.preds[0]; me.input.roll = true; s.step()
		while me.roll_t > 0 and me.roll_t < at: s.step()
		q.pos = me.pos; q.t = 0.0; q.st = 3; q.target = me; q.aim = me.pos; s._snake(q); var got := "me" if me.st == S.HELD else "them" if o.st == S.HELD else "nobody"
		var want := "me" if at < Tune.ROLL_SECONDS or at > Tune.ROLL_SECONDS + Tune.ROLL_COVER else "them"
		if got != want: no("strike %.2f s into a roll took %s, not %s" % [at, got, want])
		for k in 150: s.step()
		for r in [me, o]: if r.roll_t > 0 or r.rolled_by or r.mate: no("roll never ended, strike at %.2f" % at)
	# one of them dies, or both are taken, part way
	for who in [0, 1, 2]:
		for at in [.2, .8]:
			var s := pair(c); var me := s.runners[0]; var o := s.runners[1]; me.input.roll = true; s.step()
			while me.roll_t < at: s.step()
			if who == 2: s._grab(s.preds[0], me); var q2 := s._pred(K.HAWK); s._grab(q2, o)
			else: s.strike_dead([me, o][who], K.ARROW)
			for k in 40: s.step()
			for r in [me, o]: if r.roll_t > 0 or r.rolled_by or r.mate: no("left hanging: case %d at %.1f" % [who, at])
			if who < 2:
				var left: MatchSim.Runner = [o, me][who]; var z := left.pos.z
				for k in 60: left.input.move = Vector2(0, 1); s.step()
				if left.pos.z > z - 4.0: no("survivor cannot move, case %d" % who)
	# rolling one of the crowd
	var h := pair(c, true); var m := h.runners[0]; h.runners[1].pos.x = 30.0; var e: Herd.Ex = h.herd.all[1]; e.pos = m.pos + Vector3(.8, 0, 0); e.st = Herd.H.RUN; h._start_roll(m)
	if not m.mate is Herd.Ex: no("cannot reach one of the crowd")
	while m.roll_t > 0 and m.roll_t < .7: h.step()
	var qq := h.preds[0]; qq.pos = m.pos; qq.t = 0.0; qq.st = 3; qq.target = m; qq.aim = m.pos; h._snake(qq)
	if qq.extra != e or m.st != S.RUN: no("snake did not take the one from the crowd")
	for k in 120: h.step()
	if qq.extra: no("snake never lets go of it")
	# the four cannot be shrugged off: grace, leaping, buried, held, rolling
	for how in ["safe", "leap", "buried", "held", "rolling"]:
		for kind in [K.ARROW, K.BOULDER]:
			var s := pair(c); var me := s.runners[0]; me.safe = 9.0 if how == "safe" else 0.0; me.leap = .3 if how == "leap" else 0.0; me.bury = 1.0 if how == "buried" else 0.0
			if how == "held": s._grab(s.preds[0], me)
			if how == "rolling": s._start_roll(me)
			if kind == K.ARROW: s.blast(me.pos, Tune.ARROW_KILLS, Tune.ARROW_THROWS, .25, K.ARROW)
			else: var b := s.boulders[0]; b.on = true; b.going = false; b.live = true; b.path = [Vector4(me.pos.x, me.pos.y + 1.0, me.pos.z, 0)]; s._boulders()
			if me.st != S.DEAD: no("%s survived while %s" % [K.keys()[kind], how])
	# crippled, alone, all the way
	for w in [[1, false], [-1, false], [0, true]]:
		var s := pair(c); var me := s.runners[0]; s.runners[1].st = S.DEAD; me.bot = true; me.skill = .6; me.leg = w[0]; me.tail = w[1]; me.lane = 0.0; s.preds.clear()
		while me.st in [S.RUN, S.SWIM] and s.time < 300.0: me.hp = maxf(me.hp, .3); s.step()
		print("  leg ", w[0], " tail ", w[1], " alone: ", S.keys()[me.st], " in %.0f s" % s.time)
		if me.st != S.DONE: no("injured lizard cannot finish")
