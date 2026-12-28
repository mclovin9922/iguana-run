class_name HillSim extends ArenaSim
## King of the hill, on a volcano. The throne is a slab of rock afloat in the crater. Alone on
## it you score, and every five seconds light another group of your spines; two on it, and
## nobody does. It leans under whoever stands on it, and in the end it always goes under.

var crater: CraterGround:
	get: return course as CraterGround
var held := {}                  # runner id: seconds alone on the throne, all told
var winner: Runner
var king: Runner                # alone up there now
var reign := 0.0                # for this long without a break
var crowded := false
var after := {}                 # runner id: until it is back
var style := {}                 # runner id: how this bot goes about it
var tied: Array[int] = []       # who is level, once time is up

func _seat(humans: int) -> void:
	trick = "butt"; goal = HillGoal.new(); limit = Tune.HILL_SECONDS; mortal = false; var c := crater
	c.flood = CraterGround.FLOOD_LOW; c.slab.on = false; c.slab.r = Tune.SLAB_RADIUS; c.slab.lean = Vector2.ZERO; for i in 4: c.streams[i] = -1.0; c.stream_from[i] = 0.0
	var S := range(c.starts.size()); for i in range(S.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: int = S[i]; S[i] = S[j]; S[j] = t
	lay_ways(33.0); spot = rng.randi() % 3; phase = P.BUBBLES; left = Tune.SLAB_BUBBLES
	# Spread round the foot, whoever is where
	var step_ := c.starts.size() / float(Tune.HILL_SEATS); var turn := rng.randi() % c.starts.size(); var who := range(Tune.HILL_SEATS); for i in range(7, 0, -1): var j := rng.randi() % (i + 1); var t: int = who[i]; who[i] = who[j]; who[j] = t
	seat(Tune.HILL_SEATS, humans, func(i): var q: Vector3 = c.starts[(turn + int(who[i] * step_)) % c.starts.size()]; return [q, dir_yaw(-q.x, -q.z)])
	for r in runners: style[r.id] = rng.randf()

# --- Winning ------------------------------------------------------------------------
func lit(r: Runner) -> int: return mini(int(held.get(r.id, 0.0) / HillGoal.EACH + .0001), Tune.HILL_GROUPS)

func _count() -> void:
	var up := runners.filter(func(r): return on_throne(r)); var was := king
	king = up[0] if up.size() == 1 else null; if up.size() > 1 and not crowded: ev("contest", crater.spots[spot])
	crowded = up.size() > 1
	if king != was: reign = 0.0; if king: ev("king", king.pos, king.id)
	if king == null or winner: return
	var n := lit(king); held[king.id] = minf(held.get(king.id, 0.0) + DT, Tune.HILL_TARGET); reign += DT
	if lit(king) > n: ev("spine", king.pos, king.id, lit(king))

## Eight groups end it there and then. When time is up, so does having the most of them; and
## if that is shared, the first of those to hold the throne alone for a moment.
func _done() -> bool:
	if winner: return true
	var top := 0; for r in runners: top = maxi(top, lit(r))
	var best := runners.filter(func(r): return lit(r) == top)
	if top >= Tune.HILL_GROUPS:
		best.sort_custom(func(a, b): return a == king or b != king and a.id < b.id); winner = best[0]
	elif time >= Tune.HILL_SECONDS:
		limit = Tune.HILL_SECONDS + Tune.HILL_TIE_AT_MOST + 1.0
		if best.size() == 1: winner = best[0]
		else:
			if tied.is_empty(): ev("tie", crater.spots[spot])
			tied.assign(best.map(func(r): return r.id))
			if king and king.id in tied and reign >= Tune.HILL_TIE_HOLD: winner = king
			elif time > Tune.HILL_SECONDS + Tune.HILL_TIE_AT_MOST: best.sort_custom(func(a, b): return held.get(a.id, 0.0) > held.get(b.id, 0.0)); winner = best[0]
	if winner: ev("crowned", winner.pos, winner.id, lit(winner))
	return winner != null

# --- The throne ---------------------------------------------------------------------
enum P { BUBBLES, RISES, FLOATS, SINKS }
var spot := 0
var phase := P.BUBBLES
var left := 0.0                 # of this part of it
var stays := false              # this one is not going down again

func on_throne(r: Runner) -> bool:
	return r.st == S.RUN and phase in [P.FLOATS, P.SINKS] and crater.slab.over(r.pos.x, r.pos.z) and r.pos.y > crater.slab.height(r.pos.x, r.pos.z) - .4
func tilt() -> float: return rad_to_deg(atan(crater.slab.lean.length()))

func _float() -> void:
	var b := crater.slab; left -= DT; var low := CraterGround.LAVA - .5; var high := CraterGround.LAVA + Tune.SLAB_FREE
	match phase:
		P.BUBBLES: if left <= 0: phase = P.RISES; left = Tune.SLAB_RISES; b.on = true; b.at = Vector2(crater.spots[spot].x, crater.spots[spot].z); b.y = low; b.lean = Vector2.ZERO; ev("rises", crater.spots[spot], -1, spot)
		P.RISES:
			b.y = lerpf(high, low, maxf(left / Tune.SLAB_RISES, 0.0)); if left <= 0: phase = P.FLOATS; left = Tune.SLAB_SECONDS - Tune.SLAB_SINKS
		P.FLOATS:
			if stays: left = maxf(left, 1.0)
			b.y = high; if left <= 0: phase = P.SINKS; left = Tune.SLAB_SINKS; ev("cracks", crater.spots[spot], -1, spot)
		P.SINKS:
			b.y = lerpf(low, high, clampf(left / Tune.SLAB_SINKS * 1.7, 0, 1))
			if left <= 0: phase = P.BUBBLES; left = Tune.SLAB_BUBBLES; b.on = false; spot = (spot + 1 + rng.randi() % 2) % 3; ev("bubbles", crater.spots[spot], -1, spot)
	if b.on: _lean(b)

## Each lizard weighs the same and counts for as far out as it stands.
func weight(r: Runner) -> Vector2: return Vector2(r.pos.x - crater.slab.at.x, r.pos.z - crater.slab.at.y) / crater.slab.r
func _lean(b: CraterGround.Slab) -> void:
	var m := Vector2.ZERO; for r in runners: if r.st == S.RUN and b.over(r.pos.x, r.pos.z) and r.pos.y < b.height(r.pos.x, r.pos.z) + .3: m += weight(r)
	var l := m.length(); var T: Array = Tune.SLAB_TILTS; var i := mini(int(l), T.size() - 2); var deg := lerpf(T[i], T[i + 1], clampf(l - i, 0, 1))
	b.lean = b.lean.lerp(-m.normalized() * tan(deg_to_rad(deg)), 1.0 - exp(-DT * Tune.SLAB_TILT_RATE))

## Feet slip once it leans enough; past a point there is no walking back up it.
func _slips(r: Runner) -> void:
	var b := crater.slab; if not b.over(r.pos.x, r.pos.z) or r.pos.y > b.height(r.pos.x, r.pos.z) + .15: return
	var t := tilt(); if t < Tune.SLAB_SLIPPERY: return
	var k := (t - Tune.SLAB_SLIPPERY) / (Tune.SLAB_THROWS - Tune.SLAB_SLIPPERY); var d := -b.lean.normalized() * Tune.SLAB_SLIDE * k * DT; r.vel.x += d.x; r.vel.z += d.y

# --- Getting about --------------------------------------------------------------------
func _move(r: Runner) -> void: super(r)

func _arrive(r: Runner) -> void:
	_walls(r); if r.st != S.RUN: return
	_slips(r)
	if r.bot and r.leap > 0 and crater.slab.over(r.pos.x, r.pos.z): r.think = minf(r.think, .03)      # it looks where it lands
	if r.pos.y < crater.lava(r.pos.x, r.pos.z) + .02 or r.pos.y < floor_under(r.pos) + .1 and crater.in_stream(r.pos.x, r.pos.z): kill(r, K.LAVA)

## The cone and the sides of the ways are too steep to run up.
func _walls(r: Runner) -> void:
	var dx := r.pos.x - r.prev.x; var dz := r.pos.z - r.prev.z; var l := sqrt(dx * dx + dz * dz); if l < .001: return
	var g := floor_under(r.pos); if g - r.prev.y < maxf(.30, l * 1.7) or r.pos.y > g + .05: return
	var q := Vector3(r.pos.x, r.prev.y, r.prev.z); var u := Vector3(r.prev.x, r.prev.y, r.pos.z); var a := floor_under(q) - r.prev.y; var b := floor_under(u) - r.prev.y
	if a < .3 and absf(dx) > .001 and (a <= b or b >= .3): r.pos.x = q.x; r.pos.z = q.z
	elif b < .3 and absf(dz) > .001: r.pos.x = u.x; r.pos.z = u.z
	else: r.pos.x = r.prev.x; r.pos.z = r.prev.z
	r.pos.y = maxf(r.prev.y, floor_under(r.pos)); r.vel.x *= .6; r.vel.z *= .6

func kill(r: Runner, kind: int) -> void: super(r, K.LAVA if kind == K.FALL and crater.molten(r.pos.x, r.pos.z) else kind)
func _lost(r: Runner) -> void: after[r.id] = Tune.HILL_BACK_AFTER

func _hazards() -> void:
	_float(); _count()
	for k in after.keys():
		after[k] -= DT
		if after[k] <= 0: after.erase(k); var at := _way_back(); revive(runners[k], at, dir_yaw(-at.x, -at.z))

## Round the foot, as far from everybody as can be.
func _way_back() -> Vector3:
	var L := crater.starts; var b := L[0]; var bs := -1e9
	for s in L:
		if crater.deadly(s.x, s.z): continue
		var n := 30.0; for r in runners: if r.st == S.RUN: n = minf(n, r.pos.distance_to(s))
		if n + rng.randf() * 4.0 > bs: bs = n + rng.randf() * 4.0; b = s
	return b

# --- Bots -----------------------------------------------------------------------------
## The places on the rim a slab can be jumped to from: straight out from it, and a bit to each side.
func shore(i: int, off := 0.0) -> Vector3:
	var c := crater.spots[i]; var a := atan2(-c.z, c.x) + off; var v := CraterGround.dir(a) * (CraterGround.LAKE + 1.3); return Vector3(v.x, CraterGround.RIM, -v.y)

func _plan(r: Runner) -> void:
	var on := on_throne(r); var up := r.pos.y > CraterGround.TERRACE - .6
	if on: _reigns(r); return
	_climbs(r, up)

func _climbs(r: Runner, _up: bool) -> void:
	var b := crater.slab; var off: float = (style[r.id] - .5) * .7; var S := shore(spot, off); var flat := Vector2(b.at.x - r.pos.x, r.pos.z - b.at.y)
	if b.on and phase != P.SINKS and flat.length() < b.r + 3.1 and r.pos.y > CraterGround.LAVA + .5:      # near enough to jump
		var ready := r.cool <= 0 and r.stun <= 0 and b.y > CraterGround.LAVA + .4; var facing := Vector2(-sin(r.yaw), cos(r.yaw)).dot(flat.normalized())
		if ready and facing > .85: r.bleap = true; r.want = flat.normalized()
		else: r.want = flat.normalized() * (.12 if facing < .85 else .01)      # turn on the spot
		return
	if go(r, S, .7): r.want = flat.normalized() * .02
	r.bsprint = r.stamina > .4 or r.seen.get("dash", false) and r.stamina > .08; r.seen["dash"] = r.bsprint

func _reigns(r: Runner) -> void:
	var b := crater.slab; var c := Vector2(b.at.x - r.pos.x, r.pos.z - b.at.y)
	if phase == P.SINKS and left < Tune.SLAB_SINKS - .4 * (2.0 - r.skill): _leaves(r); return
	r.want = c * .5 - Vector2(r.vel.x, -r.vel.z) * .16; if r.want.length() < .3: r.want = Vector2.from_angle(time * 1.3 + r.id) * .3
	r.want = r.want.limit_length(1.0); r.bwalk = r.want.length() < .6

## Back over the lava to the rim, by the shortest way.
func _leaves(r: Runner) -> void:
	var v := Vector2(r.pos.x, -r.pos.z).normalized(); var s := shore(spot); r.want = (Vector2(s.x, -s.z).normalized() * 2.0 + v * .5).normalized(); r.bsprint = true
	var b := crater.slab; var ahead := Vector2(r.pos.x - b.at.x, b.at.y - r.pos.z).dot(r.want)
	if ahead > b.r - 1.3 and r.cool <= 0 and Vector2(-sin(r.yaw), cos(r.yaw)).dot(r.want) > .9: r.bleap = true

func stage(_kind: int, r: Runner) -> void: r.pos = crater.spots[spot]
func film() -> Variant: return [spot, phase, left, held.duplicate(), king.id if king else -1, crowded]
func show_film(a: Variant) -> void:
	if a != null: spot = a[0]; phase = a[1]; left = a[2]; held = a[3]; king = runners[a[4]] if a[4] >= 0 else null; crowded = a[5]
