class_name HillSim extends ArenaSim
## King of the hill. Alone on the lit hill, you score. Two up there, nobody does.
## The light moves on, a headbutt clears the top, and a hawk comes for whoever stays too long.

var crater: CraterGround:
	get: return course as CraterGround
var held := {}                  # runner id: seconds
var active := 0                 # which hill is lit
var turn := 1                   # which way round it goes
var left := 0.0                 # until it moves
var king: Runner                # alone up there now
var reign := 0.0                # for this long without a break
var crowded := false
var butt := {}                  # runner id: seconds left of a charge
var cool := {}                  # runner id: until the next one
var after := {}                 # runner id: until it is back
var style := {}                 # runner id: how this bot goes about it

func _seat(humans: int) -> void:
	trick = "butt"; goal = HillGoal.new(); limit = Tune.HILL_SECONDS; mortal = false; active = rng.randi() % 3; turn = 1 if rng.randf() < .5 else -1; left = Tune.HILL_MOVES
	var c := crater; var far: Array = c.starts.duplicate(); far.sort_custom(func(a, b): return a.distance_to(c.hills[active]) > b.distance_to(c.hills[active])); var S: Array = far.slice(0, 8)
	for i in range(S.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: Vector3 = S[i]; S[i] = S[j]; S[j] = t
	seat(Tune.HILL_SEATS, humans, func(i): return [S[i % 8], dir_yaw(-S[i % 8].x, -S[i % 8].z)])
	lay_ways(33.0)
	for r in runners: style[r.id] = rng.randf()

func _spawn() -> void: var h := _pred(K.HAWK); h.phase = rng.randf() * TAU; h.face = 1.0; h.t = 6.0; _ring(h, 0.0); h.pos = _on_ring(h); h.prev = h.pos
func _ring(q: Pred, _p: float) -> void: q.home = crater.hills[active]
func _hawk_strays(q: Pred) -> bool: return q.home != crater.hills[active]
func _hawk_pick(_q: Pred) -> Runner:
	return king if king and reign > Tune.HILL_BIRD_AFTER and king.st == S.RUN and king.safe <= 0 else null
func _done() -> bool: return held.values().any(func(v): return v >= Tune.HILL_TARGET)

func on_hill(p: Vector3, i := -1) -> bool:
	var h := crater.hills[active if i < 0 else i]; return Vector2(p.x - h.x, p.z - h.z).length() < CraterGround.TOP and p.y > h.y - .7

# --- Headbutt -----------------------------------------------------------------------
func can_trick(r: Runner) -> bool: return cool.get(r.id, 0.0) <= 0 and r.st == S.RUN and r.stun <= 0 and r.bury <= 0
func _trick(r: Runner) -> void:
	if not can_trick(r): return
	butt[r.id] = Tune.BUTT_SECONDS; cool[r.id] = Tune.BUTT_COOLDOWN; r.leap = 0.0; ev("butt", r.pos, r.id)
	for o in runners: if o.bot and o != r and o.pos.distance_to(r.pos) < 4.0 and rng.randf() < o.skill * .35: o.bleap = true

func _arrive(r: Runner) -> void:
	if not butt.has(r.id): return
	var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw)); butt[r.id] -= DT; r.vel.x = f.x * Tune.BUTT_SPEED; r.vel.z = f.z * Tune.BUTT_SPEED
	for o in runners:
		if o == r or o.st != S.RUN or o.safe > 0 or o.bury > .6 or o.leap > 0: continue      # leap and it goes under you
		var d := o.pos - r.pos; if absf(d.y) > 1.0: continue
		d.y = 0; if d.length() > Tune.BUTT_REACH or d.normalized().dot(f) < .35: continue
		var away := (f * .75 + d.normalized() * .25).normalized(); o.vel = away * Tune.BUTT_THROWS + Vector3(0, Tune.BUTT_LIFTS, 0); o.stun = Tune.BUTT_STUN; o.pos.y += .08; o.bury = 0.0; butt.erase(o.id)
		butt.erase(r.id); r.vel = -f * 2.5; ev("butted", (r.pos + o.pos) * .5, o.id, r.id); return
	if butt[r.id] <= 0: butt.erase(r.id); r.vel *= .5

# --- The hill -----------------------------------------------------------------------
func _lost(r: Runner) -> void: after[r.id] = Tune.HILL_BACK_AFTER; butt.erase(r.id)

func _hazards() -> void:
	for k in cool: cool[k] = maxf(0.0, cool[k] - DT)
	left -= DT
	if left <= 0: active = posmod(active + turn, 3); left += Tune.HILL_MOVES; ev("moves", crater.hills[active], -1, active)
	var up := runners.filter(func(r): return r.st == S.RUN and on_hill(r.pos)); var was := king
	king = up[0] if up.size() == 1 else null; if up.size() > 1 and not crowded: ev("contest", crater.hills[active])
	crowded = up.size() > 1
	if king and king != was: reign = 0.0; ev("king", king.pos, king.id)
	if king:
		var a: float = held.get(king.id, 0.0); held[king.id] = a + DT; reign += DT; if int(a) != int(a + DT): ev("point", king.pos, king.id, int(a + DT))
	for k in after.keys():
		after[k] -= DT
		if after[k] <= 0: after.erase(k); var at := _way_back(); revive(runners[k], at, dir_yaw(crater.hills[active].x - at.x, crater.hills[active].z - at.z))

## Far from the lit hill, and from everybody.
func _way_back() -> Vector3:
	var b := crater.starts[0]; var bs := -1e9
	for s in crater.starts:
		var d := s.distance_to(crater.hills[active]); if d < Tune.HILL_BACK_FROM: continue
		var n := 30.0; for r in runners: if r.st == S.RUN: n = minf(n, r.pos.distance_to(s))
		if n + rng.randf() * 4.0 > bs: bs = n + rng.randf() * 4.0; b = s
	return b

# --- Bots --------------------------------------------------------------------------
func _plan(r: Runner) -> void:
	var next := posmod(active + turn, 3); var h := crater.hills[active]; var mine := on_hill(r.pos)
	if left < 1.5 + style[r.id] * 5.0 * r.skill and not (mine and king == r and left > 1.0): h = crater.hills[next]; mine = false
	var q := worry(r)
	if q and q.kind == K.HAWK and q.st in [2, 5] and rng.randf() < .25 + r.skill: flee(r, q.pos if q.st == 2 else h); return
	# Anyone in the way of, or on, the hill gets it in the ribs
	var o: Runner = null; var bd := 4.2
	for k in runners:
		if k == r or k.st != S.RUN or k.safe > 0 or absf(k.pos.y - r.pos.y) > .9: continue
		var d := k.pos.distance_to(r.pos); if d < bd and (mine and on_hill(k.pos) or on_hill(k.pos) and r.pos.distance_to(h) < 6.0 or d < 1.6 and k == goal.best(self)): bd = d; o = k
	if o and cool.get(r.id, 0.0) <= 0 and r.stun <= 0:
		var d := Vector2(o.pos.x + o.vel.x * .12 - r.pos.x, r.pos.z - o.pos.z - o.vel.z * .12); var ahead := r.pos + Vector3(d.x, 0, -d.y).normalized() * 3.4
		if not course.deadly(ahead.x, ahead.z) or r.skill < .35:
			r.want = d.normalized(); if bd < 2.5 and Vector2(-sin(r.yaw), cos(r.yaw)).dot(r.want) > .93 and rng.randf() < .35 + r.skill * .6: r.input.roll = true
			r.bsprint = not mine; return
	if mine:       # hold the middle, and keep turning to whoever is nearest
		var c := Vector2(h.x - r.pos.x, r.pos.z - h.z); r.want = c.normalized() * minf(1.0, c.length() * .6) if c.length() > .7 else Vector2.from_angle(time * 1.3 + r.id) * .5; r.bwalk = true; return
	# Only so many go in at once. The others circle below and pick their moment
	var before := 0
	for k in runners: if k != r and k.st == S.RUN and k.pos.distance_to(h) < r.pos.distance_to(h): before += 1
	if before >= Tune.HILL_BOTS_AT_ONCE and left > 6.0 and style[r.id] + .25 * sin(time * .4 + r.id * 2.0) < .85:
		var a := atan2(-(r.pos.z - h.z), r.pos.x - h.x) + .5 * (1.0 if r.id % 2 else -1.0); var w := h + Vector3(cos(a), 0, -sin(a)) * 10.5; var c := _open_cell(w); go(r, Vector3(c.x, 0, c.y), 1.5); return
	go(r, h, .5); r.bsprint = r.stamina > .4 or r.seen.get("dash", false) and r.stamina > .08; r.seen["dash"] = r.bsprint

# A narrow way with a drop either side is for the bold
func _cost(x: float, z: float) -> float: return super(x, z)

func stage(_kind: int, r: Runner) -> void: r.pos = crater.hills[active]
func film() -> Variant: return [active, left, held.duplicate(), king.id if king else -1, crowded]
func show_film(a: Variant) -> void:
	if a != null: active = a[0]; left = a[1]; held = a[2]; king = runners[a[3]] if a[3] >= 0 else null; crowded = a[4]
