extends SceneTree
## godot --headless --path . -s tests/resort.gd -- trap
##   every way to be shut in, held or loaded down, and how long until it is over
## godot --headless --path . -s tests/resort.gd -- play <seed> [teams] [style per team: food, raid, any]
##   one match of bots: what they did, how long anybody was ever stuck, and what each tick cost
const RUN := MatchSim.S.RUN
## godot --headless --path . -s tests/resort.gd -- pays <first seed> <how many> <food or behind>
##   what stealing is worth: one team at nothing else, and one team that starts well behind
var bad := 0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "trap": _trap()
	elif a[0] == "pays": _pays(int(a[1]), int(a[2]))
	else: _play(int(a[1]), int(a[2]) if a.size() > 2 else 4, a[3].split(",") if a.size() > 3 else PackedStringArray())
	quit(1 if bad else 0)
func ok(what: String, v: Variant, good: bool) -> void: print("ok   " if good else "BAD  ", what, "  ", v); if not good: bad += 1

func fresh() -> ResortSim:
	var m := Maps.one("resort"); var s: ResortSim = m.rules(3, 8, m.ground())
	for r in s.runners: r.bot = false; r.driver = null; r.input = MatchSim.Inp.new()
	s.preds.clear(); s.guests.clear(); s.cart.at = 60.0; return s
func lid(s: ResortSim, d: ResortSim.Den) -> ResortSim.Food: var f: ResortSim.Food = s.foods.filter(func(o): return o.kind == 4 and o.left == 6)[0]; s._block(d, f); return f
func put(s: ResortSim, r: MatchSim.Runner, d: ResortSim.Den, x: float, y := 0.0) -> void: r.below = d.id if x > 0 else -1; r.pos = d.hole.at(x, y); r.prev = r.pos; r.safe = 0.0; r.stun = 0.0
func until(s: ResortSim, f: Callable, most := 40.0) -> float:
	var t0 := s.time
	while s.time - t0 < most: s.step(); s.events.clear(); if f.call(): return s.time - t0
	return 99.0

func _trap() -> void:
	var s := fresh(); var d := s.dens[0]; var o := s.runners.filter(func(r): return s.team(r) == d.team); var x := s.runners.filter(func(r): return s.team(r) != d.team)
	for r in s.runners: put(s, r, s._den(r), 8.0, (r.id % 2 - .5) * 1.6)
	var open := func(): return d.lid == null
	lid(s, d); ok("nobody touches it: it falls in after", until(s, open), absf(s.time - Tune.BLOCK_SECONDS) < .5); ok("not again for a while", s.may_block(d), not s.may_block(d))
	ok("and then it can be", until(s, func(): return s.may_block(d)), s.may_block(d))
	lid(s, d); put(s, o[0], d, 2.2); ok("one eating from inside", until(s, open), absf(d.lid_t - 6.0) < .8)
	until(s, func(): return s.may_block(d)); lid(s, d); put(s, o[0], d, 2.2); put(s, o[1], d, 2.5); ok("two eating from inside", until(s, open), absf(d.lid_t - 3.0) < .6)
	until(s, func(): return s.may_block(d)); lid(s, d); put(s, o[0], d, -1.6); put(s, o[1], d, 8.0); ok("one eating from outside", until(s, open), absf(d.lid_t - 6.0) < .8)
	until(s, func(): return s.may_block(d)); lid(s, d); put(s, o[0], d, 2.2); put(s, o[1], d, 2.5); for r in o: r.input.use = true
	ok("two pushing from inside", until(s, open), d.lid_t < 1.4); for r in o: r.input.use = false
	# everything at once: shut in, food in the mouth, and somebody's teeth in the neck
	until(s, func(): return s.may_block(d)); lid(s, d); put(s, o[0], d, 4.0); put(s, x[0], d, 3.0); put(s, o[1], s._den(o[1]), 8.0, 1.5); x[0].yaw = MatchSim.dir_yaw(d.hole.dir.x, d.hole.dir.z)
	s._picks(o[0], s._make(1, o[0].pos)); x[0].input.use = true; s.step(); ok("clamped on to", s.jaws.has(o[0].id), s.jaws.has(o[0].id))
	var t := until(s, func(): return not s.jaws.has(o[0].id)); ok("let go of after", t, t <= Tune.DRAG_SECONDS + .1); x[0].input.use = false
	ok("and cannot be had again at once", s.foe_for(x[0]), s.foe_for(x[0]) != o[0]); o[0].input.move = Vector2(-d.hole.dir.x, d.hole.dir.z)
	ok("both out in the end", until(s, func(): return o[0].below < 0), o[0].below < 0); o[0].input.move = Vector2.ZERO
	# a partner's bite
	for r in s.runners: s.rest.clear(); s.spared.clear()
	for r in [x[0], o[0], o[1]]: r.below = -1; r.stun = 0.0; r.stamina = 1.0; r.winded = false; r.safe = 0.0
	s._let_go(o[0]); s._let_go(x[0]); x[0].pos = Vector3(0, 0, 16.0); x[0].yaw = 0.0; o[0].pos = Vector3(0, 0, 15.0); o[1].pos = Vector3(1.0, 0, 15.2); x[0].input.use = true; s.step(); var had := s.jaws.has(o[0].id); o[1].input.roll = true; s.step(); o[1].input.roll = false
	ok("a partner's bite ends it", [had, s.jaws.has(o[0].id)], had and not s.jaws.has(o[0].id)); x[0].input.use = false
	# hauling when everything goes wrong
	var L: ResortSim.Food = s.foods.filter(func(f): return f.kind == 3)[0]; for i in 2: o[i].pos = L.pos + Vector3(i * 1.6 - .8, 0, 1.2); o[i].stun = 0.0; o[i].below = -1; s._grips(o[i], L)
	s.kill(o[0], MatchSim.K.FOOT); s.step(); ok("one dies: the other is still free to let go", L.hold, L.hold.size() == 1); o[1].input.roll = true; s.step(); o[1].input.roll = false; ok("and does", s.hauls.size(), s.hauls.is_empty())
	ok("home again after", until(s, func(): return o[0].st == RUN), o[0].st == RUN and o[0].below == s._den(o[0]).id)
	# down the hole with it, and the hole shut behind
	for i in 2: put(s, o[i], d, -1.0 - i); s._grips(o[i], L)
	L.pos = d.hole.at(-2.0); L.yaw = MatchSim.dir_yaw(d.hole.dir.x, d.hole.dir.z); for r in o: r.input.move = Vector2(d.hole.dir.x, -d.hole.dir.z)
	ok("a lobster goes down", until(s, func(): return L.den == d.id), L.den == d.id and s.stash(d.team) > 8.0); for r in o: r.input.move = Vector2.ZERO
	ok("thieves cannot shift it", s.dens[0].stash.size(), s.loot_for(x[0]) != L)

func _play(seed_: int, teams: int, style: PackedStringArray) -> void:
	Tune.RESORT_TEAMS = teams; var m := Maps.one("resort"); var s: ResortSim = m.rules(seed_, 0, m.ground()); for i in style.size(): if style[i] != "any": s.bots.style[i] = style[i]
	var E := {}; var mood := [0, 0, 0]; var shut := {}; var worst := 0.0; var out := 0; var us := 0; var still := {}; var at := {}; var long := 0.0; var who := ""
	while not s.over:
		var t0 := Time.get_ticks_usec(); s.step(); us += Time.get_ticks_usec() - t0; mood[s.upset] += 1
		for e in s.events: E[e.t] = E.get(e.t, 0) + 1
		s.events.clear()
		for r in s.runners:
			if r.st != RUN: shut.erase(r.id); still.erase(r.id); continue
			if r.below >= 0 and s.dens[r.below].lid: shut[r.id] = shut.get(r.id, 0.0) + MatchSim.DT; worst = maxf(worst, shut[r.id])
			else: shut.erase(r.id)
			if r.pos.distance_to(at.get(r.id, Vector3.INF)) > 1.2: at[r.id] = r.pos; still[r.id] = 0.0
			still[r.id] = still.get(r.id, 0.0) + MatchSim.DT
			if still[r.id] > long: long = still[r.id]; var j: ResortBots.Job = s.bots.jobs.get(r.id); who = "%d below %d job %s" % [r.id, r.below, j.kind if j else "-"]
			if absf(r.pos.x) > 90 or absf(r.pos.z) > 90 or r.below >= 0 and s.dens[r.below].hole.local(r.pos).x < -.2: out += 1
	var K := {}; for k in ["death", "stolen", "block", "cleared", "collapse", "clamp", "bitten", "bite", "broom", "flung"]: K[k] = E.get(k, 0)
	var n := float(mood[0] + mood[1] + mood[2])
	print("seed %d  teams %d  %3.0f s  stash %s  calm/wary/chaos %.0f/%.0f/%.0f%%  %.2f ms a tick" % [seed_, teams, s.time, range(s.teams()).map(func(t): return roundi(s.stash(t))), mood[0] / n * 100, mood[1] / n * 100, mood[2] / n * 100, us / 1000.0 / s.tick], "  ", K)
	if worst > Tune.BLOCK_SECONDS + .2 or out or long > 25.0: bad += 1; print("BAD")
	print("   longest shut in %.1f s, longest in one place %.1f s (%s), out of place %d" % [worst, long, who, out], "  ", s.bots.style if style else "")

func _pays(s0: int, n: int) -> void:
	var a := OS.get_cmdline_user_args()
	for k in (["food", "raid"] if a[3] == "food" else ["behind, food", "behind, any"]):
		var mine := 0.0; var them := 0.0; var wins := 0
		for q in n:
			var m := Maps.one("resort"); var s: ResortSim = m.rules(s0 + q, 0, m.ground()); var way: String = k.split(", ")[-1]; if way != "any": s.bots.style[0] = way
			for t in range(1, s.teams()): if k in ["food", "raid"]: s.bots.style[t] = "food"
			if "behind" in k: for t in range(1, s.teams()): for i in 6: var r := s.runners[t * 2]; var f := s._make(1, r.pos); s.load_[r.id] = f; s._place(r, s._den(r))
			while not s.over: s.step(); s.events.clear()
			mine += s.stash(0); var top := 0.0; for t in range(1, s.teams()): them += s.stash(t) / (s.teams() - 1); top = maxf(top, s.stash(t))
			if s.stash(0) > top: wins += 1
		print("PAYS %-13s seeds %d-%d  this team %.1f  the others %.1f  won %d of %d" % [k, s0, s0 + n - 1, mine / n, them / n, wins, n])
