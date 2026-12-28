class_name ResortBots extends RefCounted
## What everyone nobody is playing gets up to at the resort. It only ever sets what a
## thumb could: where to push, and which buttons.
class Job:
	var kind := ""                     # fetch, haul, block (haul it onto den), raid (den), guard
	var food: ResortSim.Food = null
	var den := -1
	var t := 0.0                       # when it was taken on
var s: ResortSim
var jobs := {}                         # runner id: Job
var style := {}                        # team: "food" or "raid", for the tests
var blocked := {}                      # team: when it last went for a cake to block with
var hide := {}                         # runner id: [where, until when]
func _init(sim: ResortSim) -> void: s = sim

func _job(r: MatchSim.Runner, kind := "", food: ResortSim.Food = null, den := -1) -> Job: var j := Job.new(); j.kind = kind; j.food = food; j.den = den; j.t = s.time; jobs[r.id] = j; return j
func toward(r: MatchSim.Runner, p: Vector3) -> void: var d := Vector2(p.x - r.pos.x, r.pos.z - p.z); r.want = d.normalized() if d.length() > .12 else Vector2.ZERO
func dash(r: MatchSim.Runner) -> void: r.bsprint = r.bsprint or r.stamina > .6 or r.seen.get("dash", false) and r.stamina > .15; r.seen["dash"] = r.bsprint

## Down a hole and this far in. True once it is there.
func enter(r: MatchSim.Runner, d: ResortSim.Den, to := Burrow.MIDDLE) -> bool:
	var b := d.hole; var q := b.local(r.pos)
	if d.lid and r.below != d.id: _shut_out(r, d); return false
	if r.below == d.id:
		if absf(q.x - to) <= .25: r.want = Vector2.ZERO; return true
		toward(r, b.at(to)); return false
	if r.below >= 0: leave(r); return false
	if q.x > -2.4 and q.x < .3 and absf(q.y) < .45: toward(r, b.at(1.2))
	elif q.x < .3 and (b.at(-1.3) - r.pos).length() < 2.2: toward(r, b.at(-1.3))
	else: s.go(r, b.at(-1.6), .3)
	return false
func leave(r: MatchSim.Runner) -> void:
	var b := s.dens[r.below].hole; var q := b.local(r.pos)
	if s.dens[r.below].lid and q.x < 3.0 and q.x < Burrow.LENGTH: _clears(r); return
	if q.x > Burrow.LENGTH - .3: toward(r, b.at(minf(q.x - 1.5, Burrow.LENGTH - .5)))
	else: r.want = Vector2(-b.dir.x, b.dir.z)

## At something over a hole: heave if there are two of us, eat if not.
func _clears(r: MatchSim.Runner) -> void:
	r.want = Vector2.ZERO; var d := s.at_lid(r); if d == null: return
	r.input.use = s.runners.any(func(o): return o != r and s.team(o) == s.team(r) and s.at_lid(o) == d and (o.below == d.id) == (r.below == d.id))
func _shut_out(r: MatchSim.Runner, d: ResortSim.Den) -> void:
	if s.at_lid(r) == d: _clears(r)
	else: s.go(r, d.hole.at(-2.0), .3)

func plan(r: MatchSim.Runner) -> void:
	r.input.use = false
	if s.jaws.has(r.id): var a := s.runners[s.jaws[r.id]]; r.want = Vector2(r.pos.x - a.pos.x, a.pos.z - r.pos.z).normalized(); return
	if s.clamps.has(r.id): _drag(r); return
	var f := s.hauling(r); if f: _haul(r, f); return
	if _fights(r): return
	if r.below >= 0: _under(r); return
	if _reflex(r): return
	if s.carrying(r): enter(r, s._den(r)); r.bsprint = r.stamina > .5 or r.seen.get("dash", false) and r.stamina > .1; r.seen["dash"] = r.bsprint; return
	_work(r)

## Somebody to go for, or to be got off a partner.
func _fights(r: MatchSim.Runner) -> bool:
	if s.carrying(r): return false
	for m in s.mates(r):
		if not s.jaws.has(m.id) or m.pos.distance_to(r.pos) > 9.0 or m.below != r.below: continue
		if s.mate_in_jaws(r): r.want = Vector2.ZERO; r.input.roll = true
		else: toward(r, m.pos); r.bsprint = true
		return true
	var o := s.foe_for(r); if o == null or s.worry(r): return false
	if o.below == s._den(r).id or s.carrying(o) and r.stamina > .5 and s.rng.randf() < .2 + r.skill * .4: r.input.use = true; toward(r, o.pos); return true
	return false
## Out of the burrow, or into the pool, or wherever hurts.
func _drag(r: MatchSim.Runner) -> void:
	r.input.use = r.stamina > .08
	if r.below >= 0:
		r.want = Vector2.ZERO
		if s.dens[r.below].team == s.team(r): leave(r)
	else:
		var P := ResortGround.POOL; var c := Vector3(clampf(r.pos.x, P.x, P.z), 0, -clampf(-r.pos.z, P.y, P.w)); var to := c
		if c.distance_to(r.pos) > 14.0: for q in s.preds: if q.kind == MatchSim.K.CAT: to = q.pos
		toward(r, to)

func _under(r: MatchSim.Runner) -> void:
	var d := s.dens[r.below]; var x := d.hole.local(r.pos).x; var own := d.team == s.team(r); var j: Job = jobs.get(r.id)
	if s.carrying(r) and own: enter(r, d)
	elif not own and not s.carrying(r) and j and j.kind == "raid" and j.den == d.id and s.time - j.t < 60.0: _loots(r, d, j)
	elif own and j and j.kind == "guard" and s.time - j.t < 24.0: _guards(r, j)
	elif s._watched(d) and x > 2.2:
		r.want = Vector2.ZERO
		if x < 4.0: enter(r, d, 4.4)
	else: leave(r)
func _loots(r: MatchSim.Runner, d: ResortSim.Den, j: Job) -> void:
	if s.loot_for(r): r.want = Vector2.ZERO; r.bdig = .4; return
	var b: ResortSim.Food = null; for f in d.stash: if not f.deep and Tune.RESORT_FOOD[f.kind][3] < 2 and (b == null or f.worth > b.worth): b = f
	if b == null: j.kind = ""; leave(r); return
	var q := d.hole.local(r.pos); if q.x < Burrow.LENGTH: enter(r, d)
	else: var t := d.hole.local(b.pos); toward(r, d.hole.at(minf(t.x, Burrow.PILE - .3), t.y))
## Someone is down there who should not be.
func thief_in(d: ResortSim.Den) -> MatchSim.Runner:
	for o in s.runners: if o.below == d.id and o.st == MatchSim.S.RUN and s.team(o) != d.team: return o
	return null
func _guards(r: MatchSim.Runner, j: Job) -> void:
	var d := s._den(r); var o := thief_in(d)
	if o == null and j.den < 0: j.t = -99.0
	if o == null: enter(r, d); return
	if r.below == d.id: toward(r, o.pos) if d.hole.local(r.pos).x > Burrow.LENGTH else enter(r, d, d.hole.local(o.pos).x)
	else: enter(r, d)

## Things that kill come first.
func _reflex(r: MatchSim.Runner) -> bool:
	if r.st == MatchSim.S.SWIM: r.bsprint = true
	for g in s.guests:
		if g.broom > .4 and g.hit.distance_to(r.pos) < 3.4 * (.5 + r.skill): s.flee(r, g.hit); return true
		if g.seat >= 0 and g.up < 1.0: continue
		var d := r.pos - g.to; d.y = 0
		if g.t > Tune.RESORT_STEP_SECONDS * (1.0 - r.skill) * .8 and d.length() < 4.2 and not s._tucked(r.pos): s.flee(r, g.to); return true
	var c := r.pos - s.cart.pos; c.y = 0; var cf := Vector3(-sin(s.cart.yaw), 0, -cos(s.cart.yaw))
	if c.length() < 9.0 * (.4 + r.skill) and c.dot(cf) > -2.0 and absf(c.dot(cf.cross(Vector3.UP))) < 3.4: var n := cf.cross(Vector3.UP); r.want = Vector2(n.x, -n.z) * (1.0 if c.dot(n) >= 0 else -1.0); r.bsprint = true; return true
	var h: Array = hide.get(r.id, [])
	if h:
		if s.time > h[1] or s.worry(r) == null and h[1] - s.time < Tune.ARENA_HIDE_SECONDS * .7: hide.erase(r.id); r.seen["hid"] = s.time
		elif s.go(r, h[0], 1.0) or s.course.in_cover(r.pos) and s._tucked(r.pos): r.want = Vector2.ZERO; return true
		else: r.bsprint = true; return true
	var q := s.worry(r)
	if q and q.st != 4 and s.time - r.seen.get("hid", -99.0) > 5.0:
		var mine := s._den(r)
		if (mine.hole.mouth - r.pos).length() < 12.0 and (mine.hole.mouth - r.pos).length() < (mine.hole.mouth - q.pos).length(): enter(r, mine); r.bsprint = true; return true
		if q.kind == MatchSim.K.HAWK and s.course.sandy(r.pos.x, r.pos.z) and not s.carrying(r) and s.rng.randf() < r.skill * .5: r.bdig = 1.8; return true
		var b := Vector3.ZERO; var bd := 17.0
		for a in s.refuges:
			var d := a.distance_to(r.pos); if d < bd and d < a.distance_to(q.pos) + 2.0: bd = d; b = a
		if bd < 17.0 and s.rng.randf() < .3 + r.skill: hide[r.id] = [b, s.time + Tune.ARENA_HIDE_SECONDS + bd / 8.0]; s.go(r, b); r.bsprint = true; return true
		if q.kind == MatchSim.K.CAT: s.flee(r, q.pos); return true
		s._bot_rolls(r); r.bsprint = true
	if r.fear > 0 and r.st == MatchSim.S.RUN: s._hides(r); return r.fear_do < 3
	return false

# --- Work ---------------------------------------------------------------------------
func _good(r: MatchSim.Runner, f: ResortSim.Food) -> bool: return f != null and f.out and f.by < 0 and f.den < 0 and (f.hold.is_empty() or f.hold.any(func(id): return s.team(s.runners[id]) == s.team(r)))
func _work(r: MatchSim.Runner) -> void:
	var p := s.mates(r)[0]; var pf := s.hauling(p); var j: Job = jobs.get(r.id); var mine := s._den(r); var pj: Job = jobs.get(p.id)
	if pf and _good(r, pf) and (j == null or j.food != pf): j = _job(r, pj.kind if pj and pj.kind == "block" else "haul", pf, pj.den if pj else -1)          # a hand is wanted
	if j and j.kind == "guard":
		if s.time - j.t < 24.0: _guards(r, j); r.bsprint = r.stamina > .3; return
		j = null
	if thief_in(mine) and mine.hole.mouth.distance_to(r.pos) < 45.0 and (s.time - r.seen.get("guard", -99.0) > 12.0) and (not p.bot or p.st != MatchSim.S.RUN or p.pos.distance_to(mine.hole.mouth) >= r.pos.distance_to(mine.hole.mouth)): r.seen["guard"] = s.time; j = _job(r, "guard"); _guards(r, j); return
	if j == null or j.kind == "" or s.time - j.t > 60.0 or j.kind in ["haul", "fetch", "block"] and not _good(r, j.food) or j.kind == "raid" and s.dens[j.den].lid or j.kind == "fetch" and (s.tick + r.id * 11) % 160 < 5: j = _choose(r)
	if j.kind == "raid": enter(r, s.dens[j.den])
	elif j.food == null: s.go(r, Vector3(ResortGround.BUFFET.x + sin(r.id * 2.4) * 18.0, 0, -ResortGround.BUFFET.y - cos(r.id * 1.7) * 8.0), 3.0)
	elif j.kind != "fetch":
		if s.heavy_for(r) == j.food: r.want = Vector2.ZERO; r.input.roll = true
		else: s.go(r, j.food.pos, .4)
	else: s.go(r, j.food.pos, .2)
	dash(r)

func _haul(r: MatchSim.Runner, f: ResortSim.Food) -> void:
	r.want = Vector2.ZERO; var j: Job = jobs.get(r.id); if j == null or j.food != f: j = _job(r, "haul", f)
	if f.hold.size() < 2:
		var q := s.worry(r); var p := s.mates(r)[0]; if r.seen.get("held", [null])[0] != f or s.time - r.seen.held[2] > 1.0: r.seen["held"] = [f, s.time, s.time]
		r.seen.held[2] = s.time; var off := p.st != MatchSim.S.RUN or p.bot and s.carrying(p) or p.pos.distance_to(r.pos) > 60.0
		if s.time - r.seen.held[1] > (3.0 if off else 11.0) or q and q.target == r and q.pos.distance_to(r.pos) < 9.0: r.input.roll = true; r.seen["alone"] = s.time; _job(r)
		return
	if s.time - j.t > 80.0: r.input.roll = true; _job(r); return
	var d := s._den(r); if j.kind == "block": d = s.dens[j.den]
	if j.kind == "block" and not s.may_block(d) or f.kind == 4 and j.kind != "block": r.input.roll = true; _job(r); return
	var b := d.hole; var q := b.local(f.pos)
	if f.below >= 0 or q.x > -4.6 and q.x < 1.0 and absf(q.y) < .6: r.want = Vector2(b.dir.x, -b.dir.z)
	else: steer(r, f, b.at(-4.0))
## The way for the load, not for whoever has hold of it.
func steer(r: MatchSim.Runner, f: ResortSim.Food, to: Vector3) -> void:
	var at := r.pos; r.pos = f.pos; s.go(r, to, .2); r.pos = at
	if r.want.length() < .1: r.want = Vector2(to.x - f.pos.x, f.pos.z - to.z).normalized()      # no way through on the map: lean on it
	if s.time - r.seen.get("far", [0.0, Vector3.INF])[0] > 6.0:
		if f.pos.distance_to(r.seen.get("far", [0.0, Vector3.INF])[1]) < 1.5: r.input.roll = true; r.seen["alone"] = s.time; _job(r)
		r.seen["far"] = [s.time, f.pos]

## Both of us free, and somebody it would suit us to shut in: or ourselves, with the lead and no time left.
func _to_block(r: MatchSim.Runner, p: MatchSim.Runner) -> int:
	var t := s.team(r); var a := s.ahead(); var left := s.limit - s.time; if a < 0 or not p.bot or p.st != MatchSim.S.RUN or s.carrying(p) or s.time - blocked.get(t, -30.0) < Tune.BOT_BLOCKS_EVERY: return -1
	var d := s.dens[s.places[a]]; if not s.may_block(d) or left < 12.0: return -1
	return d.id if a == t and left < 45.0 or a != t and s.stash(a) > Tune.BOT_BLOCKS_AT * Tune.RESORT_STASH_FULL and s.stash(t) > s.stash(a) * .5 else -1
func _choose(r: MatchSim.Runner) -> Job:
	var way: String = style.get(s.team(r), ""); var held := s.stash(s.team(r)); var mate := s.mates(r)[0]
	if way == "":
		var d := _to_block(r, mate)
		if d >= 0:
			var c: ResortSim.Food = null; for f in s.foods: if f.kind == 4 and f.left > 2 and _good(r, f) and not jobs.values().any(func(q): return q.food == f and q.kind == "block" and s.time - q.t < 40.0) and (c == null or f.pos.distance_to(r.pos) < c.pos.distance_to(r.pos)): c = f
			if c and c.pos.distance_to(r.pos) < 95.0 and c.pos.distance_to(mate.pos) < 95.0: blocked[s.team(r)] = s.time; _job(mate, "block", c, d); return _job(r, "block", c, d)
		if s.ahead() == s.team(r) and s.limit - s.time < 50.0 and r.id % 2 == 0 and s._den(r).lid == null and s.home(r).distance_to(r.pos) < 40.0: var j := _job(r, "guard"); j.den = 0; return j
	var b: ResortSim.Food = null; var bs := -1.0; var bk := "fetch"; var rush := s.limit - s.time < 26.0; var p := s.mates(r)[0]
	for f in s.foods:
		if not _good(r, f) or s.dens.any(func(d): return d.lid == f): continue
		var k: Array = Tune.RESORT_FOOD[f.kind]; var away := f.pos.distance_to(r.pos); var worth := f.worth; var slow: float = k[2]; var kind := "fetch"
		if f.kind == 3:
			if p.st != MatchSim.S.RUN or s.carrying(p) or s.time - r.seen.get("alone", -99.0) < 20.0 or not p.bot and p.pos.distance_to(f.pos) > 14.0: continue
			away = maxf(away, p.pos.distance_to(f.pos)); worth *= .5; kind = "haul"
		elif f.kind >= 4: worth = Tune.FEAST_SLICE if f.kind == 5 else float(Tune.RESORT_FOOD[2][1]); slow = Tune.RESORT_FOOD[2][2]; away += 6.0
		if f.kind == 5: worth *= 2.0; away -= 6.0
		if f.kind == 3 and s.time - r.seen.get("alone", -99.0) < 20.0: continue
		var trip: float = (away + 1.0) / 7.5 + f.pos.distance_to(s.home(r)) / (7.5 * slow)
		if rush and trip > s.limit - s.time: continue
		var v: float = worth / (trip + 4.0) * (.6 + .8 * fmod(r.id * .37 + f.id * .61, 1.0)); if v > bs: bs = v; b = f; bk = kind
	if way != "food":
		var best := -1; var behind := (s.stash(s.ahead()) if s.ahead() >= 0 else 0.0) - held
		for d in s.dens:
			if d.team == s.team(r) or d.lid or rush: continue
			var top := 0.0; for f in d.stash: if not f.deep and Tune.RESORT_FOOD[f.kind][3] < 2: top = maxf(top, f.worth)
			if top <= 0: continue
			var w := top * (1.0 if d.team == s.ahead() else Tune.STOLEN_WORTH); var trip := (d.hole.mouth.distance_to(r.pos) + d.hole.mouth.distance_to(s.home(r))) / 6.8 + 2.0 * Burrow.MIDDLE / Tune.CRAWL_SPEED + Tune.STEAL_SECONDS
			var v := w / (trip + 4.0) * (.5 + .7 * fmod(r.id * .53 + d.id * .37 + s.tick * .013, 1.0)) * Tune.BOT_RAID_LIKES * (99.0 if way == "raid" else 1.0 if behind > Tune.BOT_RAIDS_BEHIND else .35)
			if v > bs: bs = v; best = d.id
		if best >= 0: return _job(r, "raid", null, best)
	return _job(r, bk, b)
