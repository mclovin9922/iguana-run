class_name InfectSim extends ArenaSim
## One is already risen. Whoever it catches gets up again on its side. The last one alive wins.

var bones: BonesGround:
	get: return course as BonesGround
var lasted := {}                # runner id: when it was caught
var caught := {}                # runner id: how many it has caught since
var after := {}                 # runner id: until it gets up again
var alpha: Runner
var lunge := {}                 # runner id: seconds left of one
var cool := {}
var smell := {}                 # runner id of someone buried: how long the risen have been standing over it
var shut := {}                  # tunnel or perch: until it is whole again
var worn := {}                  # and how much of it has gone
var fog := Vector3(0, 0, 60)    # x, z and how far out it still is
var _slim: AStarGrid2D          # ways for a lizard
var _wide: AStarGrid2D          # and for something that does not fit a crawlway
var _refuge := {}               # runner id: [where, until, what it is]
var _big := false

func _seat(humans: int) -> void:
	trick = "butt"; goal = InfectGoal.new(); limit = Tune.INFECT_SECONDS; mortal = false; var c := bones; var S: Array = c.starts.duplicate(); var first := rng.randi() % Tune.INFECT_SEATS; var den := [0, 2, 6, 8][rng.randi() % 4] as int
	S = S.filter(func(p): return p.distance_to(c.rooms[den]) > 15.0)
	for i in range(S.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: Vector3 = S[i]; S[i] = S[j]; S[j] = t
	seat(Tune.INFECT_SEATS, humans, func(i): var p: Vector3 = c.rooms[den] + Vector3(2.4, 0, 2.4) if i == first else S[i]; return [p, dir_yaw(-p.x, -p.z)])
	alpha = runners[first]; _turn(alpha, true); alpha.stun = Tune.INFECT_HEAD_START; lasted[alpha.id] = 0.0
	_big = true; lay_ways(31.0); _wide = nav; nav = AStarGrid2D.new(); _big = false; lay_ways(31.0); _slim = nav
	var e: Vector3 = c.rooms[[1, 3, 4, 5, 7][rng.randi() % 5]]; fog = Vector3(e.x, e.z, 60.0)
func _spawn() -> void: alive -= 1
func _closed(x: float, z: float) -> bool: return _big and bones.crawl(Vector3(x, 0, z), .3) != null or super(x, z)
func _patch(at: Vector3) -> void:
	var a := Rect2i(int(at.x) - 5, int(at.z) - 5, 11, 11); var k := nav; nav = _wide; _big = true; relay(a); nav = _slim; _big = false; relay(a); nav = k; _way.clear()

func _turn(r: Runner, first: bool) -> void: r.side = 1; r.size = Tune.INFECT_FIRST_SIZE if first else Tune.INFECT_NEW_SIZE; r.slow = Tune.INFECT_FIRST_SPEED if first else Tune.INFECT_NEW_SPEED; r.safe = 0.0
func living() -> Array[Runner]: return runners.filter(func(r): return r.side == 0 and r.st != S.DEAD)
func risen() -> Array[Runner]: return runners.filter(func(r): return r.side == 1 and r.st == S.RUN)
func stalkers(r: Runner) -> Array[Runner]:
	if r.side == 1: return []
	return risen().filter(func(q): return q.pos.distance_to(r.pos) < Tune.INFECT_FELT_WITHIN)
func _done() -> bool: return living().size() <= 1

# --- Lunging ------------------------------------------------------------------------
func can_trick(r: Runner) -> bool: return r.side == 1 and cool.get(r.id, 0.0) <= 0 and r.st == S.RUN and r.stun <= 0
func _trick(r: Runner) -> void:
	if not can_trick(r): return
	lunge[r.id] = Tune.INFECT_LUNGE_SECONDS; cool[r.id] = Tune.INFECT_LUNGE_COOLDOWN if r == alpha else Tune.INFECT_LUNGE_COOLDOWN_NEW; ev("leaps", r.pos, r.id)
	for o in living(): if o.bot and o.pos.distance_to(r.pos) < 5.0 and rng.randf() < o.skill * Tune.BOT_SIDESTEPS: o.bleap = true

func _arrive(r: Runner) -> void:
	if r.side == 1 and r.pos.y - course.height(r.pos.x, r.pos.z) < .1: r.leap = 0.0
	if r.side == 0:
		var t := bones.crawl(r.pos); if t: _wear(t, r, Tune.TUNNEL_HOLDS)
		for b in bones.perches: if b.on and _up_on(b, r.pos): _wear(b, r, Tune.PERCH_HOLDS)
		return
	r.input.dig = false; var c := bones.crawl(r.pos, .35)       # too big to follow you in there
	if c: var d := Vector2(r.pos.x - c.pos.x, c.pos.z - r.pos.z).rotated(-c.yaw); d.y = (1.0 if d.y > 0 else -1.0) * (BonesGround.Tunnel.LONG + .36); d = d.rotated(c.yaw); r.pos.x = c.pos.x + d.x; r.pos.z = c.pos.z - d.y
	if not lunge.has(r.id): return
	var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw)); var v := Tune.INFECT_LUNGE_SPEED if r == alpha else Tune.INFECT_LUNGE_SPEED_NEW; lunge[r.id] -= DT; r.vel.x = f.x * v; r.vel.z = f.z * v
	for o in runners:
		if o.side == 1 or o.st != S.RUN or o.safe > 0 or o.bury > .8: continue
		var d := o.pos - r.pos; if absf(d.y) > .42: continue
		d.y = 0; if d.length() > Tune.INFECT_LUNGE_REACH or d.length() > .5 and d.normalized().dot(f) < .4 or not course.sight(r.pos + Vector3(0, .3, 0), o.pos + Vector3(0, .3, 0)): continue
		caught[r.id] = caught.get(r.id, 0) + 1; lunge.erase(r.id); r.vel *= .1; r.stun = Tune.INFECT_FEEDS; _by[o.id] = r.id; kill(o, K.RISEN); return
	if lunge[r.id] <= 0: lunge.erase(r.id); r.vel *= .35
var _by := {}
func culprit(kind: int, r: Runner) -> Vector3: return runners[_by[r.id]].pos if kind == K.RISEN and _by.has(r.id) else Vector3.INF

func _up_on(b: Ground.Block, q: Vector3) -> bool:
	if q.y < b.pos.y + b.h - .15: return false
	var d := Vector2(q.x - b.pos.x, b.pos.z - q.z).rotated(-b.yaw).abs(); return d.x < b.half.x + .15 and d.y < b.half.y + .15

## A good hiding place only lasts so long with somebody in it.
func _wear(k: Object, r: Runner, holds: float) -> void:
	var a: float = worn.get(k, 0.0); worn[k] = a + DT / holds
	for m in [.45, .75]: if a < m and worn[k] >= m: ev("creaks", k.pos, r.id, m)
	if worn[k] < 1.0: return
	worn.erase(k); shut[k] = Tune.HIDING_BACK_AFTER
	if k is BonesGround.Tunnel:
		for o in runners:            # out of whichever end is nearer
			if bones.crawl(o.pos) != k or o.st != S.RUN: continue
			var d := Vector2(o.pos.x - k.pos.x, k.pos.z - o.pos.z).rotated(-k.yaw); d = Vector2(0, (1.0 if d.y > 0 else -1.0) * (BonesGround.Tunnel.LONG + .5)).rotated(k.yaw); o.pos.x = k.pos.x + d.x; o.pos.z = k.pos.z - d.y; o.pos.y = course.height(o.pos.x, o.pos.z); o.stun = .35; o.bury = 0.0
		k.plug.on = true; ev("caves", k.pos, r.id)
	else: k.on = false; ev("crumbles", k.pos, r.id)
	_patch(k.pos)

# --- The round ----------------------------------------------------------------------
func _lost(r: Runner) -> void:
	if not lasted.has(r.id): lasted[r.id] = time
	after[r.id] = Tune.INFECT_BACK_AFTER; lunge.erase(r.id); _refuge.erase(r.id)

func _hazards() -> void:
	for q in risen(): if q.input.sprint and q.stamina > 0: q.stamina = maxf(0.0, q.stamina - DT * Tune.INFECT_TIRES)
	for k in cool: cool[k] = maxf(0.0, cool[k] - DT)
	for k in worn.keys(): worn[k] -= DT * .06; if worn[k] <= 0: worn.erase(k)
	for k in shut.keys():
		shut[k] -= DT
		if shut[k] > 0 or runners.any(func(o): return o.st == S.RUN and o.pos.distance_to(k.pos) < 4.0): continue
		shut.erase(k); if k is BonesGround.Tunnel: k.plug.on = false
		else: k.on = true
		_patch(k.pos)
	for k in after.keys():
		after[k] -= DT
		if after[k] > 0 or over: continue
		after.erase(k); var r := runners[k]; var at := _way_back(r); revive(r, at, dir_yaw(-at.x, -at.z)); _turn(r, r == alpha); alive -= 1; r.stun = .5
	# Buried is hidden, but not from something standing on you
	var R := risen()
	for r in runners:
		if r.side == 1 or r.st != S.RUN: continue
		if r.bury > .6 and R.any(func(q): return q.pos.distance_to(r.pos) < Tune.INFECT_SMELLS_WITHIN):
			smell[r.id] = smell.get(r.id, 0.0) + DT; if smell[r.id] > Tune.INFECT_SMELLS_AFTER: smell[r.id] = 0.0; r.bury = 0.0; r.bury_t = 0.0; r.bdig = 0.0; r.stun = .3; ev("dugup", r.pos, r.id)
		else: smell[r.id] = maxf(0.0, smell.get(r.id, 0.0) - DT * .5)
		if out(r.pos) > 0:
			r.hp -= DT / Tune.FOG_KILLS_IN; if r.hp <= 0: kill(r, K.FOG)
		elif r.hp < 1: r.hp = minf(1.0, r.hp + DT * .1)
	var u := (time - (limit - Tune.FOG_SECONDS)) / Tune.FOG_SECONDS
	if u > 0: if fog.z >= 60.0: ev("fog", Vector3(fog.x, 0, fog.y), -1)
	fog.z = 60.0 if u <= 0 else lerpf(Tune.FOG_FROM, Tune.FOG_TO, minf(u * 1.12, 1.0))
## How far out into the fog this is.
func out(p: Vector3) -> float: return Vector2(p.x - fog.x, p.z - fog.y).length() - fog.z

## Out of everybody's sight, and not close.
func _way_back(_r: Runner) -> Vector3:
	var b := bones.starts[0]; var bs := -1e9; var L := living()
	for s in bones.starts:
		var n := 60.0; var seen := false
		for o in L: n = minf(n, o.pos.distance_to(s)); seen = seen or course.sight(o.pos + Vector3(0, .5, 0), s + Vector3(0, .5, 0))
		var v := minf(n, 22.0) - (30.0 if seen else 0.0) - (60.0 if n < Tune.INFECT_BACK_FROM else 0.0) + rng.randf() * 3.0
		if v > bs: bs = v; b = s
	return b

# --- Bots ---------------------------------------------------------------------------
func _plan(r: Runner) -> void:
	nav = _wide if r.side == 1 else _slim
	if r.side == 1: _hunt(r)
	else: _survive(r)
	nav = _slim

func _hunt(r: Runner) -> void:
	var b: Runner = null; var bs := 1e9
	for o in living():
		var d := o.pos.distance_to(r.pos); if o.hidden() and d > 3.0: continue
		if d > Tune.INFECT_HEARS_WITHIN and not course.sight(r.pos + Vector3(0, .5, 0), o.pos + Vector3(0, .5, 0)): continue
		if bones.crawl(o.pos): d += 8.0
		if _refuge.get(-r.id - 1, -1) == o.id: d -= 4.0
		# They do not all pile onto the same one
		for q in risen(): if q != r and _refuge.get(-q.id - 1, -1) == o.id and q.pos.distance_to(o.pos) < d: d += 5.0
		if d < bs: bs = d; b = o
	if b == null: go(r, bones.rooms[int(time / 6.0 + r.id * 2.6) % 9] + Vector3(3.5, 0, 0), 3.0); return      # nobody in sight: go round the rooms
	_refuge[-r.id - 1] = b.id; var d := r.pos.distance_to(b.pos); var to := b.pos + Vector3(b.vel.x, 0, b.vel.z) * minf(d * .05, .5)
	if d < 6.5 and course.sight(r.pos + Vector3(0, .3, 0), b.pos + Vector3(0, .3, 0)) and (d < 2.5 or _clear_line(r.pos, Vector2i(roundi(b.pos.x), roundi(b.pos.z)))):
		r.want = Vector2(to.x - r.pos.x, r.pos.z - to.z).normalized(); if d < Tune.INFECT_LUNGE_REACH + 2.4 and can_trick(r) and Vector2(-sin(r.yaw), cos(r.yaw)).dot(r.want) > .92 and rng.randf() < .3 + r.skill * .5: r.input.roll = true
	else: go(r, to, .8)
	r.bsprint = d < 11.0 and (r.stamina > .7 or r.seen.get("dash", false) and r.stamina > .15); r.seen["dash"] = r.bsprint

func _survive(r: Runner) -> void:
	var c: Runner = null; var cd := 20.0 * (.7 + r.skill * .5)
	for q in risen(): var d := q.pos.distance_to(r.pos); if d < cd and (d < 5.0 or course.sight(q.pos + Vector3(0, .5, 0), r.pos + Vector3(0, .5, 0))): cd = d; c = q
	var f: Array = _refuge.get(r.id, []); var late := out(r.pos) > -5.0 and fog.z < 60.0
	if late: go(r, Vector3(fog.x, 0, fog.y), maxf(fog.z * .4, 1.0)); r.bsprint = out(r.pos) > -1.5; if c == null or out(r.pos) > -1.0: return
	# Tucked away already, and it still holds
	if f and f[2] == "in":
		var k: Object = f[3]; var here: bool = bones.crawl(r.pos) == k if k is BonesGround.Tunnel else k.on and _up_on(k, r.pos)
		if here and worn.get(k, 0.0) < .55 + r.skill * .35 and (c or time < f[1]):
			r.want = Vector2(k.pos.x - r.pos.x, r.pos.z - k.pos.z).limit_length(1.0); if r.want.length() < .5: r.want = Vector2.ZERO
		else: _refuge.erase(r.id)
		if _refuge.has(r.id): return
	if c == null:
		if f and f[2] != "away" and time < f[1]: _into(r, f); return
		if r.bury > 0 or r.bdig > 0: r.want = Vector2.ZERO; return
		if rng.randf() < .03 and risen().all(func(q): return q.pos.distance_to(r.pos) > 13.0) and course.sandy(r.pos.x, r.pos.z) and not late: r.bdig = rng.randf_range(Tune.BOT_DIG_MIN, Tune.BOT_DIG_MAX) * 1.5; r.want = Vector2.ZERO; return
		if f.is_empty() or time > f[1]: f = [_safest(r), time + rng.randf_range(4.0, 8.0), "away"]; _refuge[r.id] = f
		if go(r, f[0], 3.0): r.want = Vector2.from_angle(time * .7 + r.id) * .3; r.bwalk = true
		r.bwalk = r.stamina < .6; return
	if r.bury > .6 and (smell.get(r.id, 0.0) < Tune.INFECT_SMELLS_AFTER * r.skill or cd > 3.0): r.want = Vector2.ZERO; r.bdig = maxf(r.bdig, .5); return      # lie still, it may not know
	# Something is coming
	r.bdig = 0.0
	if f.is_empty() or f[2] == "away" and time > f[1] or f[2] != "away" and time > f[1]:
		f = []; var bd := 13.0
		if rng.randf() < .45 + r.skill * .5:
			for t in bones.tunnels: if not t.plug.on and worn.get(t, 0.0) < .3: var d := t.pos.distance_to(r.pos); if d < bd and d < t.pos.distance_to(c.pos): bd = d; f = [t.pos, time + 3.5, "crawl", t]
			for b in bones.perches: if b.on and worn.get(b, 0.0) < .3: var d := b.pos.distance_to(r.pos) + 1.0; if d < bd and d < b.pos.distance_to(c.pos): bd = d; f = [b.pos, time + 3.0, "climb", b]
		if f.is_empty(): f = [_safest(r), time + rng.randf_range(1.2, 2.2), "away"]
		_refuge[r.id] = f
	if cd < 3.6 and lunge.has(c.id) and rng.randf() < r.skill: r.bleap = true
	r.bsprint = cd < 10.0 and (r.stamina > .3 or r.seen.get("dash", false) and r.stamina > .03); r.seen["dash"] = r.bsprint
	if f[2] != "away": _into(r, f); return
	if go(r, f[0], 2.0): f[1] = 0.0
	if cd < 4.5 and r.want.dot(Vector2(c.pos.x - r.pos.x, r.pos.z - c.pos.z).normalized()) > .3: var k := r.bsprint; flee(r, c.pos); r.bsprint = k

## Where to start running from, to get up on one.
func _run_up(r: Runner, k: Ground.Block) -> Vector3:
	var b := Vector3.INF; var bd := 1e9
	for i in 10:
		var a := i * TAU / 10; var p := k.pos + Vector3(cos(a), 0, sin(a)) * 3.7; var d := p.distance_to(r.pos)
		if d < bd and _clear_near(p, k.pos) and not nav.is_point_solid(Vector2i(roundi(p.x), roundi(p.z))): bd = d; b = p
	return b
func _clear_near(a: Vector3, b: Vector3) -> bool: return course.sight(a + Vector3(0, 1.0, 0), b + Vector3(0, 1.0, 0))
func _into(r: Runner, f: Array) -> void:
	var k: Object = f[3]
	if k is BonesGround.Tunnel:
		if bones.crawl(r.pos) == k: f[2] = "in"; f[1] = time + 2.5; return
		go(r, k.pos, .3)
	else:
		if _up_on(k, r.pos): f[2] = "in"; f[1] = time + 2.5; return
		var d := Vector2(k.pos.x - r.pos.x, r.pos.z - k.pos.z)
		if _refuge.has(r.id) and f.size() < 5: f.append(_run_up(r, k))
		var up: Vector3 = f[4]; if up == Vector3.INF: _refuge[r.id] = [_safest(r), time + 2.0, "away"]; go(r, _refuge[r.id][0], 1.0); return
		if d.length() < 4.6 and r.pos.y - course.height(r.pos.x, r.pos.z) < .3 and _clear_near(r.pos, k.pos):
			r.want = d.normalized(); if d.length() > 2.4 and d.length() < 4.0 and Vector2(-sin(r.yaw), cos(r.yaw)).dot(r.want) > .93: r.bleap = true
		elif go(r, up, .7): r.want = d.normalized()

## The room furthest from anything risen that can be reached without running into it.
func _safest(r: Runner) -> Vector3:
	var b := bones.rooms[0]; var bs := -1e9; var R := risen()
	for i in 9:
		var at := bones.rooms[i] + Vector3(3.0, 0, 5.5) * (1.0 if (i + r.id) % 2 else -1.0); if fog.z < 60 and out(at) > -2.0: continue
		var n := 60.0; for q in R: n = minf(n, q.pos.distance_to(at))
		var d := at.distance_to(r.pos); var v := minf(n, 30.0) - d * .45 + rng.randf() * 4.0; var way := Vector2(at.x - r.pos.x, at.z - r.pos.z).normalized()
		for q in R: var o := Vector2(q.pos.x - r.pos.x, q.pos.z - r.pos.z); if o.length() < 14.0 and o.normalized().dot(way) > .5: v -= 14.0
		if d < 4.0: v -= 8.0
		if v > bs: bs = v; var c := _open_cell(at); b = Vector3(c.x, 0, c.y)
	return b if bs > -1e8 else Vector3(fog.x, 0, fog.y)

func stage(_kind: int, r: Runner) -> void: r.side = 0; r.pos = alpha.pos + Vector3(-sin(alpha.yaw), 0, -cos(alpha.yaw)) * 3.0; alpha.stun = 0.0
func film() -> Variant: return [fog, runners.map(func(r): return r.side), bones.tunnels.map(func(t): return t.plug.on), bones.perches.map(func(b): return b.on)]
func show_film(a: Variant) -> void: if a != null: fog = a[0]; for i in runners.size(): if runners[i].side != a[1][i]: _turn(runners[i], runners[i] == alpha)
