class_name ResortSim extends ArenaSim
## Steal and return. Carry food home to your own burrow, past boots, the cat, the
## sprinklers, the cleaning cart and the hawks. One life; whoever has most at the end wins.

class Food:
	var id := 0
	var kind := 0
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var by := -1            # who has it
	var plate := -1         # where it belongs, or -1 once it has been taken
	var away := 0.0         # seconds until a fresh one, when this one has been eaten
	var out := true
## Someone enormous, walking a loop. One boot is down, the other on its way to `to`.
class Guest:
	var way: PackedVector2Array
	var at := 0.0           # along the loop
	var foot := 0           # which one is moving
	var t := 0.0
	var pos: Array = [Vector3.ZERO, Vector3.ZERO]
	var yaw: Array = [0.0, 0.0]
	var from := Vector3.ZERO
	var fyaw := 0.0
	var to := Vector3.ZERO
	var tyaw := 0.0
class Cart:
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var at := 0.0
	const HALF := Vector2(1.7, 2.6)

var resort: ResortGround:
	get: return course as ResortGround
var bank := {}                  # team: points safely home
var places := []                # team: which burrow is theirs
var after := {}                 # runner id: until it is back
var load_ := {}                 # runner id: the Food it has
var had := {}                   # runner id: it was carrying when it was caught
var foods: Array[Food] = []
var guests: Array[Guest] = []
var cart := Cart.new()
var plan := {}                  # runner id: what this bot is after
var hide := {}                  # runner id: [where, until when]
var refuges: Array[Vector3] = []

func _seat(humans: int) -> void:
	goal = ResortGoal.new(); limit = Tune.RESORT_SECONDS; mortal = false; var c := resort; places = range(c.burrows.size()); for i in range(places.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: int = places[i]; places[i] = places[j]; places[j] = t
	seat(c.burrows.size() * Tune.RESORT_TEAM_SIZE, humans, func(i): return _start(i))
	for i in c.plates.size(): var f := Food.new(); f.id = i; f.kind = c.plates[i][1]; f.plate = i; f.pos = c.plates[i][0]; f.prev = f.pos; foods.append(f)
	lay_ways(ResortGround.HALF)
	for l in c.loungers: refuges.append(l[0])
	for t in c.chairs: refuges.append(t[0])

# --- Teams ------------------------------------------------------------------------
func team(r: Runner) -> int: return r.id / Tune.RESORT_TEAM_SIZE
func teams() -> int: return runners.size() / Tune.RESORT_TEAM_SIZE
func mates(r: Runner) -> Array[Runner]: return runners.filter(func(o): return o != r and team(o) == team(r))
func home(r: Runner) -> Vector3: return resort.burrows[places[team(r)]]
func stash(t: int) -> float: return bank.get(t, 0.0)
## The team out in front, or -1 while nobody is.
func ahead() -> int:
	var b := -1; var bs := 0.0
	for t in teams(): if stash(t) > bs: bs = stash(t); b = t
	return b
func _start(id: int) -> Array:
	var b: Vector3 = resort.burrows[places[id / Tune.RESORT_TEAM_SIZE]]; var to := Vector3(ResortGround.BUFFET.x, 0, -ResortGround.BUFFET.y) - b; var yaw := dir_yaw(to.x, to.z)
	return [b + Vector3(cos(yaw), 0, -sin(yaw)) * (id % Tune.RESORT_TEAM_SIZE - .5) * 1.6, yaw]

func _spawn() -> void:
	for i in Tune.RESORT_HAWKS:
		var h := _pred(K.HAWK); h.phase = rng.randf() * TAU; h.face = 1.0 if i % 2 else -1.0; h.t = 9.0 + i * 3.0; _ring(h, 0.0); h.pos = _on_ring(h); h.prev = h.pos
	var q := _pred(K.CAT); q.pos = resort.cat_spots[0]; q.prev = q.pos; q.home = q.pos; q.aim = resort.cat_spots[2]; q.t = 2.0
	for i in Tune.RESORT_GUESTS:
		var g := Guest.new(); g.way = resort.walks[i % resort.walks.size()]; g.at = _length(g.way) * .37 * i; g.t = Tune.RESORT_STEP_SECONDS * (.3 + .3 * i)
		for k in 2: var a := _along(g.way, g.at - (1 - k) * Tune.RESORT_STEP_LENGTH); g.pos[k] = _foot(a, k); g.yaw[k] = a.z
		g.from = g.pos[0]; g.fyaw = g.yaw[0]; g.at += Tune.RESORT_STEP_LENGTH; var a := _along(g.way, g.at); g.to = _foot(a, 0); g.tyaw = a.z; guests.append(g)
	cart.at = 60.0; _push_cart(); cart.prev = cart.pos; cart.pyaw = cart.yaw

static func _length(w: PackedVector2Array) -> float:
	var l := 0.0; for i in w.size(): l += w[i].distance_to(w[(i + 1) % w.size()])
	return l
## x, p and heading this far round a loop, corners rounded off.
static func _along(w: PackedVector2Array, at: float) -> Vector3:
	var a := _point(w, at - 2.5); var b := _point(w, at + 2.5); var m := (a + b) * .5; return Vector3(m.x, m.y, dir_yaw(b.x - a.x, a.y - b.y))
static func _point(w: PackedVector2Array, at: float) -> Vector2:
	at = fposmod(at, _length(w))
	for i in w.size():
		var a := w[i]; var b := w[(i + 1) % w.size()]; var l := a.distance_to(b)
		if at <= l: return a.lerp(b, at / l)
		at -= l
	return w[0]
func _foot(a: Vector3, k: int) -> Vector3:
	var s := 1.5 if k else -1.5; var x := a.x + cos(a.z) * s; var z := -a.y - sin(a.z) * s; return Vector3(x, course.height(x, z), z)

# Everything here that a replay needs besides the animals
func film() -> Variant: return [foods.map(func(f): return [f.out, f.by, f.pos, f.prev, f.plate]), guests.map(func(g): return [g.at, g.foot, g.t, g.to, g.tyaw]), [cart.pos, cart.prev, cart.yaw, cart.pyaw], bank.duplicate()]
func show_film(a: Variant) -> void:
	if a == null: return
	while foods.size() < a[0].size(): var f := Food.new(); f.id = foods.size(); f.kind = resort.plates[f.id][1]; foods.append(f)
	while guests.size() < a[1].size(): var g := Guest.new(); g.way = resort.walks[guests.size() % resort.walks.size()]; guests.append(g)
	for i in foods.size(): var f := foods[i]; f.out = a[0][i][0]; f.by = a[0][i][1]; f.pos = a[0][i][2]; f.prev = a[0][i][3]; f.plate = a[0][i][4]
	for i in guests.size(): var g := guests[i]; g.at = a[1][i][0]; g.foot = a[1][i][1]; g.t = a[1][i][2]; g.to = a[1][i][3]; g.tyaw = a[1][i][4]
	cart.pos = a[2][0]; cart.prev = a[2][1]; cart.yaw = a[2][2]; cart.pyaw = a[2][3]; bank = a[3]

func _ring(q: Pred, _p: float) -> void: var x := rng.randf_range(-44, 44); var p := rng.randf_range(-44, 46); q.home = Vector3(x, course.height(x, -p), -p)
func _pressure() -> float:                   # a fixed number at once, however many are left
	return clampf((Tune.RESORT_HAWKS_AT_ONCE - .3) / maxf(alive * Tune.HAWKS_AT_ONCE, .01), 0.0, 40.0)
func _done() -> bool: return range(teams()).any(func(t): return stash(t) >= Tune.RESORT_STASH_FULL)

# --- Food -----------------------------------------------------------------------
func carrying(r: Runner) -> bool: return load_.has(r.id)
func meal(r: Runner) -> int: return 1 + (Tune.RESORT_CARRIER_BONUS if had.get(r.id, false) else 0)

func _arrive(r: Runner) -> void:
	var f: Food = load_.get(r.id)
	if f:
		r.slow = Tune.RESORT_FOOD[f.kind][2]
		if Vector2(r.pos.x - home(r).x, r.pos.z - home(r).z).length() < Tune.RESORT_HOME_REACH:
			var v: int = Tune.RESORT_FOOD[f.kind][1]; bank[team(r)] = stash(team(r)) + v; load_.erase(r.id); r.slow = 1.0; f.by = -1; f.out = false; f.away = Tune.RESORT_FOOD_BACK; ev("bank", r.pos, r.id, v)
	elif r.st == S.RUN and r.stun <= 0 and r.bury <= 0:
		for o in foods:
			if o.out and o.by < 0 and o.away <= 0 and absf(o.pos.x - r.pos.x) < 1.0 and absf(o.pos.z - r.pos.z) < 1.0 and absf(o.pos.y - r.pos.y) < 1.2: o.by = r.id; o.plate = -1; load_[r.id] = o; ev("pickup", o.pos, r.id, o.kind); break

func _let_go(r: Runner) -> void:
	var f: Food = load_.get(r.id); if f == null: return
	load_.erase(r.id); r.slow = 1.0; f.by = -1; f.away = .8; f.pos = course.shove(course.fence(r.pos), .5); f.pos.y = course.height(f.pos.x, f.pos.z); f.prev = f.pos; ev("spill", f.pos, r.id, f.kind)
	if course.pooled(f.pos.x, -f.pos.z): f.out = false; f.away = 2.0      # that one is ruined
func _lost(r: Runner) -> void: after[r.id] = Tune.RESORT_BACK_AFTER; had[r.id] = had.get(r.id, false) or carrying(r); _let_go(r)

func _hazards() -> void:
	for k in after.keys():
		after[k] -= DT
		if after[k] <= 0: after.erase(k); had.erase(k); var a := _start(k); a[0].y = course.height(a[0].x, a[0].z); revive(runners[k], a[0], a[1])
	for f in foods:
		f.prev = f.pos; f.away = maxf(0.0, f.away - DT)
		if f.by >= 0:
			var r := runners[f.by]; f.pos = r.pos
			if r.st == S.HELD: had[r.id] = true; _let_go(r)
			elif r.stun > .3 and r.vel.length() > 3.0: _let_go(r)
		elif not f.out and f.away <= 0: f.out = true; f.plate = f.id; f.pos = resort.plates[f.id][0]; f.prev = f.pos; ev("served", f.pos, -1, f.kind)
	for g in guests: _walk(g)
	cart.prev = cart.pos; cart.pyaw = cart.yaw; cart.at += Tune.RESORT_CART_SPEED * DT; _push_cart()
	for r in runners:
		if not r.st in [S.RUN, S.SWIM, S.HELD] or r.safe > 1.4: continue
		var d := Vector2(r.pos.x - cart.pos.x, cart.pos.z - r.pos.z).rotated(-cart.yaw)
		if absf(d.x) < Cart.HALF.x + .3 and absf(d.y) < Cart.HALF.y + .3 and r.pos.y < cart.pos.y + 1.5:
			if d.y > Cart.HALF.y - .7 and absf(d.x) < Cart.HALF.x: strike_dead(r, K.CART)      # under the front of it
			else: d.x = (Cart.HALF.x + .32) * signf(d.x); d = d.rotated(cart.yaw); r.pos.x = cart.pos.x + d.x; r.pos.z = cart.pos.z - d.y
		elif d.length() < 12.0 and time - r.warn[K.CART] > 4.0: r.warn[K.CART] = time; ev("rattle", cart.pos, r.id)
	for i in resort.sprinklers.size(): _spray(i)

func _push_cart() -> void: var a := _along(resort.cart_way, cart.at); cart.pos = Vector3(a.x, course.height(a.x, -a.y), -a.y); cart.yaw = a.z

## A step: the boot swings over, its shadow waiting where it will land.
func _walk(g: Guest) -> void:
	g.t += DT; var u := clampf(g.t / Tune.RESORT_STEP_SECONDS, 0, 1); var k := g.foot; var e := u * u * (3 - 2 * u)
	g.pos[k] = g.from.lerp(g.to, e) + Vector3(0, sin(u * PI) * 3.4, 0); g.yaw[k] = lerp_angle(g.fyaw, g.tyaw, e)
	for r in runners:
		if not r.st in [S.RUN, S.SWIM, S.HELD]: continue
		var d := Vector2(r.pos.x - g.to.x, g.to.z - r.pos.z).rotated(-g.tyaw)
		if d.length() < 7.0 and time - r.warn[K.FOOT] > 2.0: r.warn[K.FOOT] = time; ev("looming", g.to, r.id)
		if u >= .88 and absf(d.x) < Tune.RESORT_FOOT.x + .2 and absf(d.y) < Tune.RESORT_FOOT.y + .2 and r.safe <= 0 and r.pos.y < g.pos[k].y + .6 and g.pos[k].y - r.pos.y < .9 and not _tucked(r.pos): strike_dead(r, K.FOOT)
	if u >= 1.0:
		ev("stomp", g.to, -1, k); g.pos[k] = g.to; g.yaw[k] = g.tyaw; g.foot = 1 - k; g.t = 0.0; g.from = g.pos[1 - k]; g.fyaw = g.yaw[1 - k]
		g.at += Tune.RESORT_STEP_LENGTH; var a := _along(g.way, g.at); g.to = _foot(a, 1 - k); g.tyaw = a.z

## Under something too low for a cat, or a boot, to get at.
func _tucked(p: Vector3) -> bool: return course.roofs.any(func(q): return q.pos.y - p.y < Tune.CAT_LOW and p.y < q.pos.y and Ground._under(q, p.x, p.z, -.1))

func spraying(i: int) -> float: var t := fposmod(time + i * 2.3, Tune.RESORT_SPRINKLER_EVERY); return t / Tune.RESORT_SPRINKLER_RUNS if t < Tune.RESORT_SPRINKLER_RUNS else -1.0      # how far through, or -1
func jet(i: int) -> float: return fposmod(time + i * 2.3, Tune.RESORT_SPRINKLER_EVERY) * 1.9 + i
func _spray(i: int) -> void:
	if spraying(i) < 0: return
	var o := resort.sprinklers[i]
	for r in runners:
		if r.st != S.RUN or r.stun > 0 or r.bury > .5: continue
		var d := Vector2(r.pos.x - o.x, o.z - r.pos.z); var l := d.length(); if l > Tune.RESORT_SPRINKLER_REACH or l < .4: continue
		var a := absf(wrapf(d.angle() - jet(i), -PI / 2, PI / 2)); if a * l > 1.0: continue      # two jets, opposite each other
		d = d / l; r.vel = Vector3(d.x, .35, -d.y) * Tune.RESORT_SPRINKLER_PUSH; r.stun = .5; r.pos.y += .06; ev("soaked", r.pos, r.id)

# --- The cat ----------------------------------------------------------------------
## q.st: 0 strolling, 1 has noticed someone, 2 crouched and staring, 3 after them, 4 has one, 9 let go
func _hunter_of(q: Pred) -> void:
	var r := q.target
	match q.st:
		0:
			var to := q.aim - q.pos; to.y = 0
			if to.length() < 2.0:
				q.vel = Vector3.ZERO; if q.t <= 0: q.aim = resort.cat_spots[rng.randi() % resort.cat_spots.size()]; q.t = rng.randf_range(4.0, 9.0)
			elif q.t > 0 and q.vel == Vector3.ZERO: pass            # sitting a while
			else: _prowl(q, q.aim, Tune.CAT_WALKS); if q.t < -14.0: q.aim = q.pos
			if (tick + q.id) % 5 or q.energy > time: return
			var b: Runner = null; var bd := 1e9
			for o in runners:
				if o.st != S.RUN or o.safe > 0 or o.noise <= 0 or o.hidden() or _tucked(o.pos): continue
				var d := Vector2(o.pos.x - q.pos.x, o.pos.z - q.pos.z); var l := d.length() / (o.noise * (1.25 if carrying(o) else 1.0))
				if l < minf(bd, Tune.CAT_SIGHT) and (absf(wrapf(dir_yaw(d.x, d.y) - q.yaw, -PI, PI)) < Tune.CAT_CONE or l < 4.0) and course.sight(q.pos + Vector3(0, 1.6, 0), o.pos + Vector3(0, .3, 0)): bd = l; b = o
			if b: q.target = b; q.st = 2; q.t = Tune.CAT_STALKS; q.vel = Vector3.ZERO; ev("stare", q.pos, b.id)
		2:
			_face(q, r.pos - q.pos, 9.0)
			if r.st != S.RUN or r.hidden() or q.pos.distance_to(r.pos) > 26.0: _cat_quits(q)
			elif q.t <= 0: q.st = 3; q.t = Tune.CAT_TIRES; ev("pounce", q.pos, r.id)
		3:
			if r.st != S.RUN or r.hidden() or q.t <= 0 or _tucked(r.pos) or course.pooled(r.pos.x, -r.pos.z): _cat_quits(q); return
			_prowl(q, r.pos + r.vel * .18, Tune.CAT_FAST * (1.0 if q.t > 1.0 else .8))
			var jaw := q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * 1.3
			if minf(jaw.distance_to(r.pos), q.pos.distance_to(r.pos)) < Tune.CAT_REACH and catchable(r): _take(q, r); if r.st == S.HELD: q.t = 9.0
		4:
			q.vel = Vector3.ZERO; if r == null or r.held_by != q and r.st != S.DEAD or r.st == S.DEAD and time - r.time > 2.5: _cat_quits(q); return
			q.aim = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * 2.25 + Vector3(0, 2.3, 0)
		_: _cat_quits(q)
func _cat_quits(q: Pred) -> void: q.st = 0; q.target = null; q.energy = time + Tune.CAT_RESTS; q.t = 1.0; q.aim = resort.cat_spots[rng.randi() % resort.cat_spots.size()]; q.vel = Vector3.ZERO

func _prowl(q: Pred, to: Vector3, speed: float) -> void:
	var w: Array = _way.get(-1 - q.id, [])
	if w.is_empty() or time - w[3] > .5 or w[0].distance_to(to) > 6.0: w = [to, nav.get_id_path(_open_cell(q.pos), _open_cell(to), true), 0, time]; _way[-1 - q.id] = w
	var P: Array = w[1]; while w[2] < P.size() and Vector2(P[w[2]].x - q.pos.x, P[w[2]].y - q.pos.z).length() < 1.6: w[2] += 1
	var at := to if _clear_line(q.pos, Vector2i(roundi(to.x), roundi(to.z))) or w[2] >= P.size() else Vector3(P[w[2]].x, 0, P[w[2]].y)
	var d := at - q.pos; d.y = 0; q.vel = q.vel.lerp(d.normalized() * speed, .25); q.pos += q.vel * DT; q.pos = course.fence(course.shove(q.pos, .5)); q.pos.y = course.height(q.pos.x, q.pos.z); _face(q, q.vel, 8.0)

# --- Bots -------------------------------------------------------------------------
func _plan(r: Runner) -> void:
	if r.st == S.SWIM: r.bsprint = true
	# Things that kill outright come first
	for g in guests:
		var d := r.pos - g.to; d.y = 0
		if g.t > Tune.RESORT_STEP_SECONDS * (1.0 - r.skill) * .8 and d.length() < 4.2 and not _tucked(r.pos): flee(r, g.to); return
	var c := r.pos - cart.pos; c.y = 0; var cf := Vector3(-sin(cart.yaw), 0, -cos(cart.yaw))
	if c.length() < 9.0 * (.4 + r.skill) and c.dot(cf) > -2.0 and absf(c.dot(cf.cross(Vector3.UP))) < 3.4: var s := cf.cross(Vector3.UP); r.want = Vector2(s.x, -s.z) * (1.0 if c.dot(s) >= 0 else -1.0); r.bsprint = true; return
	var h: Array = hide.get(r.id, [])
	if h:
		if time > h[1] or worry(r) == null and h[1] - time < Tune.ARENA_HIDE_SECONDS * .5: hide.erase(r.id)
		elif go(r, h[0], 1.0) or course.in_cover(r.pos) and _tucked(r.pos): r.want = Vector2.ZERO; return
		else: r.bsprint = true; return
	var q := worry(r)
	if q and q.st != 4:
		if q.kind == K.HAWK and course.sandy(r.pos.x, r.pos.z) and not carrying(r) and rng.randf() < r.skill * .5: r.bdig = 1.8; return
		var b := Vector3.ZERO; var bd := 17.0
		for a in refuges:
			var d := a.distance_to(r.pos); if d < bd and d < a.distance_to(q.pos) + 2.0: bd = d; b = a
		if bd < 17.0 and rng.randf() < .3 + r.skill: hide[r.id] = [b, time + Tune.ARENA_HIDE_SECONDS + bd / 8.0]; go(r, b); r.bsprint = true; return
		if q.kind == K.CAT: flee(r, q.pos); return
		_bot_rolls(r); r.bsprint = true
	if r.fear > 0 and r.st == S.RUN: _hides(r); if r.fear_do < 3: return
	if carrying(r):
		go(r, home(r), .6); r.bsprint = r.bsprint or r.stamina > .5 or r.seen.get("dash", false) and r.stamina > .1; r.seen["dash"] = r.bsprint; return
	var f: Food = plan.get(r.id)
	if f == null or not f.out or f.by >= 0 or (tick + r.id * 11) % 160 < 5: f = _choose(r); plan[r.id] = f
	if f == null: go(r, Vector3(ResortGround.BUFFET.x + sin(r.id * 2.4) * 18.0, 0, -ResortGround.BUFFET.y - cos(r.id * 1.7) * 8.0), 3.0)
	else: go(r, f.pos, .2)
	r.bsprint = r.bsprint or r.stamina > .6 or r.seen.get("dash", false) and r.stamina > .15; r.seen["dash"] = r.bsprint

func _choose(r: Runner) -> Food:
	var b: Food = null; var bs := -1.0; var rush := limit - time < 26.0
	for f in foods:
		if not f.out or f.by >= 0: continue
		var k: Array = Tune.RESORT_FOOD[f.kind]; var trip: float = (f.pos.distance_to(r.pos) + 1.0) / 7.5 + f.pos.distance_to(home(r)) / (7.5 * k[2])
		if rush and trip > limit - time: continue
		var s: float = k[1] / (trip + 4.0) * (.6 + .8 * fmod(r.id * .37 + f.id * .61, 1.0)); if s > bs: bs = s; b = f
	return b

func stage(kind: int, r: Runner) -> void:
	if kind == K.CAT: var q: Pred = preds.filter(func(p): return p.kind == K.CAT)[0]; q.st = 0; q.energy = 0.0; q.target = null; r.pos = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * 8.0
	elif kind == K.FOOT: var g := guests[0]; r.pos = g.pos[1 - g.foot] * 1.0; r.pos = _foot(_along(g.way, g.at + Tune.RESORT_STEP_LENGTH * 2.0), g.foot)
	elif kind == K.CART: var a := _along(resort.cart_way, cart.at + 14.0); r.pos = Vector3(a.x, 0, -a.y)

func culprit(kind: int, r: Runner) -> Vector3:
	if kind == K.CART: return cart.pos
	var o := Vector3.INF
	if kind == K.FOOT: for g in guests: if g.to.distance_to(r.pos) < o.distance_to(r.pos) or o == Vector3.INF: o = g.to + Vector3(0, 1.0, 0)
	return o
