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
# Kept only to be written down afterwards
var own := {}                   # runner id: seconds it held the throne itself
var run_ := {}                  # and of this visit
var longest := {}               # and of its best one
var took := {}                  # groups stolen
var ended := ""                 # what settled it

## What to write down about a match, for tuning.
func report() -> Dictionary:
	if winner == null: return {}
	var w := winner.id; return {seconds = snappedf(time, .1), ended = ended, winner = winner.name, held = snappedf(own.get(w, 0.0), .1), longest = snappedf(longest.get(w, 0.0), .1), stole = took.get(w, 0), groups = lit(winner), erupted = snappedf(time - erupts, .1) if erupts >= 0 else -1.0}

func _seat(humans: int) -> void:
	trick = "butt"; spare = "sneeze" if Tune.HILL_SNEEZE else "none"; goal = HillGoal.new(); limit = Tune.HILL_SECONDS; mortal = false; var c := crater
	c.flood = CraterGround.FLOOD_LOW; c.slab.on = false; c.slab.r = Tune.SLAB_RADIUS; c.slab.lean = Vector2.ZERO; for i in 4: c.streams[i] = -1.0; c.stream_from[i] = 0.0
	var S := range(c.starts.size()); for i in range(S.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: int = S[i]; S[i] = S[j]; S[j] = t
	flow_t = -Tune.STREAM_FIRST; lay_ways(33.0); spot = rng.randi() % 3; phase = P.BUBBLES; left = Tune.SLAB_BUBBLES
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
	if spent.has(king.id): reign += DT; return
	var n := lit(king); held[king.id] = held.get(king.id, 0.0) + DT; reign += DT; own[king.id] = own.get(king.id, 0.0) + DT; run_[king.id] = run_.get(king.id, 0.0) + DT; longest[king.id] = maxf(longest.get(king.id, 0.0), run_[king.id])
	if lit(king) > n: ev("spine", king.pos, king.id, lit(king))

## Eight groups end it there and then. When time is up, so does having the most of them; and
## if that is shared, the first of those to hold the throne alone for a moment.
func _done() -> bool:
	if winner: return true
	var top := 0; for r in runners: top = maxi(top, lit(r))
	var best := runners.filter(func(r): return lit(r) == top)
	if top >= Tune.HILL_GROUPS:
		best.sort_custom(func(a, b): return a == king or b != king and a.id < b.id); winner = best[0]; ended = "held" if winner == king else "stolen"
	elif time >= Tune.HILL_SECONDS:
		limit = Tune.HILL_SECONDS + Tune.HILL_TIE_AT_MOST + 1.0
		if best.size() == 1: winner = best[0]; ended = "time" if tied.is_empty() else "tie, by a steal"
		else:
			if tied.is_empty(): ev("tie", crater.spots[spot]); reign = 0.0
			tied.assign(best.map(func(r): return r.id))
			if king and king.id in tied and reign >= Tune.HILL_TIE_HOLD: winner = king; ended = "tie"
			elif time > Tune.HILL_SECONDS + Tune.HILL_TIE_AT_MOST: best.sort_custom(func(a, b): return held.get(a.id, 0.0) > held.get(b.id, 0.0)); winner = best[0]; ended = "tie, never settled"
	if winner: ev("crowned", winner.pos, winner.id, lit(winner))
	return winner != null

# --- The throne ---------------------------------------------------------------------
enum P { BUBBLES, RISES, FLOATS, SINKS }
var spot := 0
var phase := P.BUBBLES
var left := 0.0                 # of this part of it
var stays := false              # this one is not going down again

func on_throne(r: Runner) -> bool:
	return r.st == S.RUN and not clings.has(r.id) and phase in [P.FLOATS, P.SINKS] and crater.slab.over(r.pos.x, r.pos.z) and r.pos.y > crater.slab.height(r.pos.x, r.pos.z) - .4
## For the camera: where the throne is, whether you are holding it, and who is coming for it.
var _foe := {}
func zone(r: Runner) -> Dictionary:
	if r.st != S.RUN or clings.has(r.id): return {}
	var b := crater.slab; var c := crater.spots[spot]; var held_ := on_throne(r) or b.over(r.pos.x, r.pos.z) and r.pos.y > b.y - .3
	var d := Vector2(r.pos.x, r.pos.z).length(); var near := smoothstep(CraterGround.BROW + 1.0, CraterGround.BROW - 1.5, d) if r.pos.y > CraterGround.TERRACE - .6 else 0.0
	var best: Runner = null; var bd := 11.0; var was: int = _foe.get(r.id, -1)
	if held_:
		for o in runners:
			if o == r or o.st != S.RUN or clings.has(o.id) or o.pos.y < CraterGround.TERRACE - .5: continue
			var k := Vector2(o.pos.x - c.x, o.pos.z - c.z).length() - (2.5 if on_throne(o) else 0.0) - (1.5 if o.id == was else 0.0); if k < bd: bd = k; best = o
	_foe[r.id] = best.id if best else -1; return {at = c, held = held_, near = near, foe = best}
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
	_blames(b, m)
	b.lean = b.lean.lerp(-m.normalized() * tan(deg_to_rad(deg)), 1.0 - exp(-DT * Tune.SLAB_TILT_RATE))

## Feet slip once it leans enough; past a point there is no walking back up it.
func _slips(r: Runner) -> void:
	var b := crater.slab; if not b.over(r.pos.x, r.pos.z) or r.pos.y > b.height(r.pos.x, r.pos.z) + .15: return
	var t := tilt(); if t < Tune.SLAB_SLIPPERY: return
	var k := (t - Tune.SLAB_SLIPPERY) / (Tune.SLAB_THROWS - Tune.SLAB_SLIPPERY); var d := -b.lean.normalized() * Tune.SLAB_SLIDE * k * DT; r.vel.x += d.x; r.vel.z += d.y

## Who, more than anyone, is putting it over: noted for everyone whose feet have gone.
func _blames(b: CraterGround.Slab, m: Vector2) -> void:
	if tilt() < Tune.SLAB_SLIPPERY or m.length() < .01: return
	var by: Runner = null; var most := .05; var L := []
	for r in runners:
		if r.st != S.RUN or not b.over(r.pos.x, r.pos.z) or r.pos.y > b.height(r.pos.x, r.pos.z) + .3: continue
		L.append(r); var k := weight(r).dot(m.normalized()); if k > most: most = k; by = r
	for r in L: if by: slid[r.id] = [by.id, time]

# --- Stealing spines --------------------------------------------------------------------
var fallen: Array[Runner] = []  # into the lava, this tick
var slid := {}                  # runner id: [who tipped it, when]

## The last to shove it, if that was just now; else whoever tipped the slab most. -1, nobody.
func culprit_of(r: Runner) -> int:
	var a: Array = shoved.get(r.id, [-1, -99.0]); if time - a[1] <= Tune.STEAL_SHOVE_COUNTS: return a[0]
	a = slid.get(r.id, [-1, -99.0]); return a[0] if time - a[1] <= Tune.STEAL_TILT_COUNTS and a[0] != r.id else -1

## Everyone who fell this tick is settled at once, by what they had before any of it: the
## order they are looked at in changes nothing, and no group is lost or made on the way.
func _steals() -> void:
	if fallen.is_empty(): return
	var had := {}; for r in fallen: had[r.id] = held.get(r.id, 0.0) if lit(r) > 0 else 0.0
	for r in fallen:
		var by := culprit_of(r); shoved.erase(r.id); slid.erase(r.id)
		if by < 0 or had[r.id] <= 0 or winner: continue
		var n := minf(Tune.STEAL_WORTH if erupts < 0 else Tune.STEAL_WORTH_LATE, had[r.id]); held[r.id] = held[r.id] - n; held[by] = held.get(by, 0.0) + n; took[by] = took.get(by, 0) + 1; ev("steals", r.pos, by, r.id)
	fallen.clear()

# --- The volcano ------------------------------------------------------------------------
var flows: Array[int] = []      # the ways lava is coming down, or about to
var flow_t := 0.0               # since it began to rumble; below 0, until it does
var _dry := {}                  # way: its cells on the bots' map

func _flows() -> void:
	var c := crater; var was := flow_t; flow_t += DT
	if flows.is_empty():
		if flow_t < 0 or erupts >= 0: flow_t = minf(flow_t, 0.0); return
		flow_t = 0.0; flows.append(rng.randi() % 4); if rng.randf() < Tune.STREAM_TWO: flows.append((flows[0] + 1 + rng.randi() % 3) % 4)
		for i in flows: ev("stream", CraterGround.way_at(i, CraterGround.BROW) + Vector3(0, CraterGround.TERRACE, 0), -1, i); _bar(i, true)
	elif was < Tune.STREAM_WARNS and flow_t >= Tune.STREAM_WARNS: for i in flows: ev("pours", CraterGround.way_at(i, CraterGround.BROW) + Vector3(0, CraterGround.TERRACE, 0), -1, i)
	var long := CraterGround.FOOT - CraterGround.BROW + 1.6; var u := flow_t - Tune.STREAM_WARNS
	for i in flows: c.streams[i] = minf(u * Tune.STREAM_SPEED, long) if u >= 0 else -1.0; c.stream_from[i] = maxf(0.0, (u - Tune.STREAM_LASTS) * Tune.STREAM_SPEED)
	if u > Tune.STREAM_LASTS + long / Tune.STREAM_SPEED:
		for i in flows: c.streams[i] = -1.0; c.stream_from[i] = 0.0; _bar(i, false)
		flows.clear(); flow_t = -Tune.STREAM_EVERY * rng.randf_range(.7, 1.3)
func stream_glow() -> float: return 0.0 if flows.is_empty() else smoothstep(0.0, .8, flow_t) if flow_t < Tune.STREAM_WARNS else 1.0
func open_ways() -> int: return 4 - flows.size()

## Marks one way shut, or open again, for bots looking for a way up.
func _bar(i: int, shut: bool) -> void:
	if not _dry.has(i):
		var L: Array[Vector2i] = []; for z in range(-28, 29): for x in range(-28, 29): if int(crater.way_of(x, z).x) == i and not nav.is_point_solid(Vector2i(x, z)): L.append(Vector2i(x, z))
		_dry[i] = L
	for q in _dry[i]: nav.set_point_solid(q, shut or crater.height(q.x, q.y) < crater.flood + .2)
	_way.clear()

# --- The eruption -------------------------------------------------------------------------
var erupts := -1.0              # seconds since it began; below 0, not yet
var _low: Array = []            # the bots' map from the bottom up: [height, cell], for the lava to swallow

func _erupts() -> void:
	if erupts < 0:
		if time < Tune.ERUPT_AT and not runners.any(func(r): return lit(r) >= Tune.ERUPT_LIT): return
		erupts = 0.0; stays = true; if phase == P.SINKS and left > 1.8: phase = P.FLOATS; left = 1.0
		weather = Weather.new("ERUPTION", int(rng.randi() % 9999)); weather.next = Tune.ERUPT_WARNS; weather.close = Tune.ERUPT_WARNS + 3.0; ev("erupts", Vector3(0, CraterGround.LAVA, 0))
		for z in range(-32, 33): for x in range(-32, 33): var q := Vector2i(x, z); if not nav.is_point_solid(q): _low.append([course.height(x, z), q])
		_low.sort_custom(func(a, b): return a[0] > b[0]); return
	erupts += DT; var u := clampf((erupts - Tune.ERUPT_WARNS) / Tune.ERUPT_RISES, 0, 1); crater.flood = lerpf(CraterGround.FLOOD_LOW, Tune.ERUPT_TOP, u)
	while _low and _low.back()[0] < crater.flood + .25: nav.set_point_solid(_low.pop_back()[1], true)

# --- Heat -------------------------------------------------------------------------------
var heat := {}                  # runner id: seconds' worth
var sat := {}                   # runner id: how long it has been up there this time
var scorched := {}              # runner id: over the top, until it has cooled
var spent := {}                 # and right through: nothing lights up any more

func pips(r: Runner) -> int: return lit(r)
func baked(r: Runner) -> float: return smoothstep(Tune.HEAT_HOT * .45, Tune.HEAT_HOT + 2.0, heat.get(r.id, 0.0)) if r.st != S.DEAD else 1.0 if r.killer == K.LAVA else 0.0
func blinded(r: Runner) -> float: return clampf(blind.get(r.id, 0.0) / Tune.SNEEZE_BLINDS, 0, 1)
func hot(r: Runner) -> bool: return scorched.has(r.id)
func fresh(r: Runner) -> bool: return sat.get(r.id, 99.0) < Tune.HEAT_FRESH and on_throne(r)
func _warms() -> void:
	for r in runners:
		var h: float = heat.get(r.id, 0.0)
		if r.st == S.DEAD: heat[r.id] = 0.0; sat.erase(r.id); run_.erase(r.id); scorched.erase(r.id); spent.erase(r.id); continue
		if on_throne(r):
			sat[r.id] = sat.get(r.id, 0.0) + DT; h = minf(h + DT, Tune.HEAT_SPENT)
			if h >= Tune.HEAT_HOT and not scorched.has(r.id): scorched[r.id] = true; ev("scorched", r.pos, r.id)
			if h >= Tune.HEAT_SPENT and not spent.has(r.id): spent[r.id] = true; ev("spent_up", r.pos, r.id)
		else:
			if r.pos.y <= floor_under(r.pos) + .05: sat.erase(r.id); run_.erase(r.id)
			if crater.in_pool(r.pos): if h > 1.0 and tick % 12 == r.id: ev("sizzles", r.pos, r.id)
			h = maxf(0.0, h - DT * (Tune.HEAT_POOL_COOLS if crater.in_pool(r.pos) else Tune.HEAT_AWAY_COOLS if Vector2(r.pos.x, r.pos.z).length() > CraterGround.LAKE + 3.2 else 0.0))
			if h <= Tune.HEAT_COOLED and scorched.has(r.id): scorched.erase(r.id); spent.erase(r.id); ev("cooled", r.pos, r.id)
		heat[r.id] = h

# --- Getting about --------------------------------------------------------------------
func _move(r: Runner) -> void:
	if clings.has(r.id): _hangs(r); return
	if blind.has(r.id): blind[r.id] -= DT; if blind[r.id] <= 0: blind.erase(r.id)
	r.slow = (Tune.BUTT_WIND_SPEED if wind.has(r.id) else 1.0) * (Tune.HEAT_SPEED if hot(r) else 1.0)
	_winds(r)
	if glide.has(r.id): r.input.move = Vector2.ZERO; r.input.sprint = false
	if r.input.leap and _stomps(r): r.input.leap = false
	if r.input.leap and save_me(r): _kicks(r)
	if r.input.spit: _sneezes(r)
	super(r)

# --- Fighting -------------------------------------------------------------------------
var wind := {}                  # runner id: seconds it has been winding up
var butt := {}                  # runner id: [seconds of the lunge left, how hard]
var glide := {}                 # runner id: [seconds of sliding left, which way]
var cool := {}                  # runner id: until the next one
var shoved := {}                # runner id: [by whom, when]
var clings := {}                # runner id: [seconds left, the edge, outward, taps so far 0 to 1, is it the slab's]
var blind := {}                 # runner id: seconds of it left
var spat := {}                  # runner id: until the next sneeze

var kicked := {}                # runner id: until it can save itself like this again
var snagged := {}               # runner id: until claws can find an edge like that again
var blows := {}                 # runner id: how hard it was last hit, 0 to 1

## Thrown clear of everything, with nothing under you: one kick at the air, back the way you came.
func save_me(r: Runner) -> bool:
	if r.st != S.RUN or clings.has(r.id) or kicked.get(r.id, 0.0) > 0 or time - shoved.get(r.id, [0, -99.0])[1] > Tune.KICK_WITHIN: return false
	return r.pos.y > floor_under(r.pos) + .25 and crater.lava(r.pos.x, r.pos.z) > floor_under(r.pos) - .1
func _kicks(r: Runner) -> void:
	r.input.leap = false; kicked[r.id] = Tune.KICK_COOLDOWN; var d := Vector2(r.pos.x, r.pos.z).length(); var b := crater.slab; var to := Vector2.ZERO
	if d > CraterGround.LAKE + 1.0: to = -Vector2(r.pos.x, r.pos.z)
	else:
		var away := Vector2(b.at.x - r.pos.x, b.at.y - r.pos.z); to = away if b.on and away.length() - b.r < CraterGround.LAKE + .8 - d else Vector2(r.pos.x, r.pos.z)
	to = to.normalized() * Tune.KICK_SPEED; r.vel = Vector3(to.x, Tune.KICK_UP, to.y); r.stun = 0.0; r.yaw = dir_yaw(to.x, to.y); r.peak = -99.0; ev("kick", r.pos, r.id)

func tapping(r: Runner) -> bool: return clings.has(r.id) or super(r)
func can_trick(r: Runner) -> bool: return cool.get(r.id, 0.0) <= 0 and r.st == S.RUN and r.stun <= 0 and not clings.has(r.id) and not glide.has(r.id)
func _trick(_r: Runner) -> void: pass
func charge(r: Runner) -> float: return clampf(wind.get(r.id, 0.0) / Tune.BUTT_CHARGE, 0, 1)

func _winds(r: Runner) -> void:
	if r.input.roll and not wind.has(r.id) and can_trick(r): wind[r.id] = 0.0; ev("wind", r.pos, r.id)
	if not wind.has(r.id): return
	if r.stun > 0: wind.erase(r.id); return
	if r.input.use and wind[r.id] < Tune.BUTT_HOLD:
		var was := charge(r); wind[r.id] += DT; if was < 1.0 and charge(r) >= 1.0: ev("primed", r.pos, r.id)
		return
	var k := charge(r) if wind[r.id] > .15 else 0.0; wind.erase(r.id)
	var best := deg_to_rad(Tune.BUTT_HELP); var turn := 0.0
	for o in runners:
		if o == r or o.st != S.RUN or o.safe > 0 or clings.has(o.id) or absf(o.pos.y - r.pos.y) > 1.0: continue
		var to := o.pos + o.vel * .10 - r.pos; if Vector2(to.x, to.z).length() > lerpf(3.2, 5.4, k): continue
		var a := wrapf(dir_yaw(to.x, to.z) - r.yaw, -PI, PI); if absf(a) < best: best = absf(a); turn = a
	r.yaw += turn
	butt[r.id] = [lerpf(Tune.BUTT_SECONDS[0], Tune.BUTT_SECONDS[1], k), k]; cool[r.id] = lerpf(Tune.BUTT_COOLDOWN[0], Tune.BUTT_COOLDOWN[1], k); r.leap = 0.0; ev("butt", r.pos, r.id, int(k * 100))

func _lunges(r: Runner) -> void:
	if glide.has(r.id):
		var g: Array = glide[r.id]; g[0] -= DT; g[1] *= exp(-DT * 2.4); r.vel.x = g[1].x; r.vel.z = g[1].z; if g[0] <= 0 or r.stun > 0: glide.erase(r.id)
	if not butt.has(r.id): return
	var B: Array = butt[r.id]; var k: float = B[1]; var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw)); var v := lerpf(Tune.BUTT_SPEED[0], Tune.BUTT_SPEED[1], k); B[0] -= DT; r.vel.x = f.x * v; r.vel.z = f.z * v
	for o in runners:
		if o == r or o.st != S.RUN or o.safe > 0 or o.leap > 0 or clings.has(o.id): continue      # leap and it goes under you
		var d := o.pos - r.pos; if absf(d.y) > 1.0: continue
		d.y = 0; if d.length() > Tune.BUTT_REACH or d.normalized().dot(f) < .35: continue
		butt.erase(r.id); var u := Vector3(-sin(o.yaw), 0, -cos(o.yaw))
		if k >= Tune.BUTT_CHARGED and butt.has(o.id) and butt[o.id][1] >= Tune.BUTT_CHARGED and u.dot(f) < -.5:
			butt.erase(o.id); _throw(r, -f, Tune.CLASH_THROWS, Tune.BUTT_LIFTS[0], Tune.CLASH_STUN, o); _throw(o, f, Tune.CLASH_THROWS, Tune.BUTT_LIFTS[0], Tune.CLASH_STUN, r); ev("clash", (r.pos + o.pos) * .5, r.id, o.id); return
		var away := (f * .75 + d.normalized() * .25).normalized(); var hard := lerpf(Tune.BUTT_THROWS[0], Tune.BUTT_THROWS[1], k) * (Tune.HEAT_FRESH_BUTT if fresh(r) else 1.0) * (Tune.HEAT_THROWN if hot(o) else 1.0)
		_throw(o, away, hard, lerpf(Tune.BUTT_LIFTS[0], Tune.BUTT_LIFTS[1], k), lerpf(Tune.BUTT_STUN[0], Tune.BUTT_STUN[1], k), r); r.vel = -f * 2.5; blows[o.id] = k; ev("butted", (r.pos + o.pos) * .5, o.id, r.id); return
	if B[0] <= 0:
		butt.erase(r.id); if k >= Tune.BUTT_CHARGED: glide[r.id] = [Tune.BUTT_SLIDES, Vector3(r.vel.x, 0, r.vel.z)]; ev("skids", r.pos, r.id)
		else: r.vel.x *= .5; r.vel.z *= .5

func _throw(o: Runner, way: Vector3, hard: float, lift: float, stun: float, by: Runner) -> void:
	o.vel = way * hard + Vector3(0, lift, 0); o.stun = stun; o.pos.y += .08; o.bury = 0.0; butt.erase(o.id); wind.erase(o.id); glide.erase(o.id); shoved[o.id] = [by.id, time]

## Over an edge, but not so fast that it cannot catch hold.
func _catches(r: Runner) -> bool:
	if not shoved.has(r.id) or time - shoved[r.id][1] > 1.5 or r.leap > 0 or r.st != S.RUN: return false
	var was := crater.slab.over(r.prev.x, r.prev.z); var g := floor_under(r.prev); if r.prev.y > g + 1.0 or g - floor_under(r.pos) < 1.0 or crater.lava(r.prev.x, r.prev.z) > g - .1: return false
	if Vector2(r.vel.x, r.vel.z).length() > Tune.CLING_SPEED or was and tilt() > Tune.SLAB_THROWS: return false
	var out := Vector3(r.pos.x - r.prev.x, 0, r.pos.z - r.prev.z).normalized(); clings[r.id] = [Tune.CLING_SECONDS, Vector3(r.prev.x, g, r.prev.z), out, 0.0, was]
	r.vel = Vector3.ZERO; r.stun = 0.0; r.peak = -99.0; r.leap = 0.0; wind.erase(r.id); ev("clings", r.pos, r.id); return true

## Coming down just short of an edge, by a poor jump or a poor shove: claws find it, once in a while.
func _snags(r: Runner) -> bool:
	if r.vel.y > 0 or clings.has(r.id) or snagged.get(r.id, 0.0) > 0 or r.pos.y > CraterGround.LAVA + .55 or r.pos.y < CraterGround.LAVA - .3: return false
	var d := Vector2(r.pos.x, r.pos.z).length(); if d > CraterGround.LAKE + .4: return false
	var b := crater.slab; var u := Vector2(r.pos.x - b.at.x, r.pos.z - b.at.y); if b.over(r.pos.x, r.pos.z) or not crater.molten(r.pos.x, r.pos.z): return false
	var gap := u.length() - b.r; var slab_: bool = b.on and phase != P.SINKS and gap < CraterGround.LAKE + .35 - d; if not slab_: gap = CraterGround.LAKE + .35 - d
	if gap > (Tune.SNAG_WITHIN if time - shoved.get(r.id, [0, -99.0])[1] > 1.5 else Tune.SNAG_WITHIN * .6): return false
	var out := Vector3(u.x, 0, u.y).normalized() if slab_ else -Vector3(r.pos.x, 0, r.pos.z).normalized(); var at := Vector3(b.at.x, 0, b.at.y) + out * (b.r - .12) if slab_ else -out * (CraterGround.LAKE + .75)
	at.y = floor_under(at); snagged[r.id] = Tune.SNAG_AGAIN; clings[r.id] = [Tune.CLING_SECONDS, at, out, 0.0, slab_]; r.vel = Vector3.ZERO; r.stun = 0.0; r.peak = -99.0; r.leap = 0.0; wind.erase(r.id); ev("clings", r.pos, r.id); return true

func _hangs(r: Runner) -> void:
	var C: Array = clings[r.id]; var at: Vector3 = C[1]; var out: Vector3 = C[2]; _mends(r); C[0] -= DT
	if C[4]: at.y = floor_under(at)
	r.vel = Vector3.ZERO; r.pos = at + out * .42 + Vector3(0, -.62, 0); r.yaw = lerp_angle(r.yaw, dir_yaw(-out.x, -out.z), .35); r.input.roll = false
	if r.input.mash: C[3] += 1.0 / Tune.CLING_TAPS; ev("claws", r.pos, r.id)
	if C[3] >= 1.0:
		clings.erase(r.id); r.pos = at - out * .55; r.pos.y = floor_under(r.pos); r.vel = -out * 3.0; r.safe = .9; shoved.erase(r.id); ev("climbs", r.pos, r.id)
	elif C[0] <= 0 or r.pos.y < crater.lava(r.pos.x, r.pos.z) or C[4] and not crater.slab.over(at.x, at.z, .2) or not C[4] and crater.molten(at.x, at.z): _falls(r)

func _falls(r: Runner) -> void: var out: Vector3 = clings[r.id][2]; clings.erase(r.id); r.pos += out * .35; r.vel = out * 2.5; r.stun = .8; r.peak = r.pos.y; ev("lets_go", r.pos, r.id)

## A leap beside somebody hanging there comes down on their claws.
func hanging_by(r: Runner) -> Runner:
	for id in clings: if id != r.id and clings[id][1].distance_to(r.pos) < Tune.STOMP_REACH: return runners[id]
	return null
func _stomps(r: Runner) -> bool:
	if r.stun > 0 or r.cool > 0: return false
	var o := hanging_by(r); if o == null: return false
	shoved[o.id] = [r.id, time]; ev("stomp", clings[o.id][1], o.id, r.id); _falls(o); r.cool = .6; r.vel.y = 2.4; r.pos.y += .05; return true

func can_spare(r: Runner) -> bool: return Tune.HILL_SNEEZE and spat.get(r.id, 0.0) <= 0 and r.stun <= 0
func _sneezes(r: Runner) -> void:
	if not can_spare(r): return
	spat[r.id] = Tune.SNEEZE_COOLDOWN; ev("sneeze", r.pos, r.id); var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw))
	for o in runners:
		if o == r or o.st != S.RUN: continue
		var d := o.pos - r.pos; if d.length() > Tune.SNEEZE_REACH or d.normalized().dot(f) < .55: continue
		blind[o.id] = Tune.SNEEZE_BLINDS; wind.erase(o.id); ev("blinded", o.pos, o.id, r.id)

func _arrive(r: Runner) -> void:
	if r.st != S.RUN: return
	_lunges(r); if _catches(r) or _snags(r): return
	_walls(r)
	_slips(r)
	if r.bot and r.leap > 0 and crater.slab.over(r.pos.x, r.pos.z): r.think = minf(r.think, .03)      # it looks where it lands
	if r.pos.y < crater.lava(r.pos.x, r.pos.z) + .02 or r.pos.y < floor_under(r.pos) + .1 and crater.in_stream(r.pos.x, r.pos.z): kill(r, K.LAVA)

## The cone and the sides of the ways are too steep to run up.
func _walls(r: Runner) -> void:
	var dx := r.pos.x - r.prev.x; var dz := r.pos.z - r.prev.z; var l := sqrt(dx * dx + dz * dz); if l < .001: return
	var g := floor_under(r.pos); if g - r.prev.y < maxf(.06, l * 1.5) or r.pos.y > g + .05: return
	var q := Vector3(r.pos.x, r.prev.y, r.prev.z); var u := Vector3(r.prev.x, r.prev.y, r.pos.z); var a := floor_under(q) - r.prev.y; var b := floor_under(u) - r.prev.y
	if a < .3 and absf(dx) > .001 and (a <= b or b >= .3): r.pos.x = q.x; r.pos.z = q.z
	elif b < .3 and absf(dz) > .001: r.pos.x = u.x; r.pos.z = u.z
	else: r.pos.x = r.prev.x; r.pos.z = r.prev.z
	r.pos.y = maxf(r.prev.y, floor_under(r.pos)); r.vel.x *= .6; r.vel.z *= .6

func kill(r: Runner, kind: int) -> void: super(r, K.LAVA if kind == K.FALL and crater.molten(r.pos.x, r.pos.z) else kind)
func _lost(r: Runner) -> void:
	after[r.id] = Tune.HILL_BACK_AFTER; if r.killer == K.LAVA: fallen.append(r)
	for D in [wind, butt, glide, clings, blind]: D.erase(r.id)
func _land(r: Runner, y: float, sea: bool) -> void: r.hp = 1.0; super(r, y, sea)      # a fall off the cone winds you, no worse

func _hazards() -> void:
	for D in [cool, spat, kicked, snagged]: for k in D: D[k] = maxf(0.0, D[k] - DT)
	_float(); _warms(); _count(); _steals(); _flows(); _erupts()
	for k in after.keys():
		after[k] -= DT
		if after[k] <= 0: after.erase(k); var at := _way_back(); revive(runners[k], at, dir_yaw(-at.x, -at.z))

## Round the foot, or on the ledge once that has gone under, as far from everybody as can be.
func _way_back() -> Vector3:
	var L := crater.starts if erupts < 0 else crater.highs; var b := L[0]; var bs := -1e9
	for s in L:
		if crater.deadly(s.x, s.z): continue
		var n := 30.0; for r in runners: if r.st == S.RUN: n = minf(n, r.pos.distance_to(s))
		if n + rng.randf() * 4.0 > bs: bs = n + rng.randf() * 4.0; b = s
	return b

# --- Bots -----------------------------------------------------------------------------
## The places on the rim a slab can be jumped to from: straight out from it, and a bit to each side.
func shore(i: int, off := 0.0) -> Vector3:
	var c := crater.spots[i]; var a := atan2(-c.z, c.x) + off; var v := CraterGround.dir(a) * (CraterGround.LAKE + 1.3); return Vector3(v.x, CraterGround.RIM, -v.y)

func _brain(r: Runner) -> void:
	if clings.has(r.id): r.input.mash = rng.randf() < DT * lerpf(Tune.BOT_TAPS_MIN, Tune.BOT_TAPS_MAX, r.skill); return
	super(r); r.input.spit = false
	if save_me(r): r.input.leap = rng.randf() < DT * (.6 + r.skill * 5.0); return
	if blind.has(r.id): r.input.move = Vector2.from_angle(r.id * 2.1 + time * 2.5) * .5; r.input.use = false; return
	if hanging_by(r) and rng.randf() < DT * (1.0 + r.skill * 5.0): r.input.leap = true
	_swings(r)

## Winds up on whoever it has in mind, and lets go when they line up.
func _swings(r: Runner) -> void:
	var o := foe(r); var i := r.input
	if o == null: i.use = false; return      # lets go of nothing in particular: a tap
	var to := Vector2(o.pos.x + o.vel.x * .12 - r.pos.x, r.pos.z - o.pos.z - o.vel.z * .12); var d := to.length(); var face := Vector2(-sin(r.yaw), cos(r.yaw)).dot(to.normalized())
	if d < Tune.SNEEZE_REACH * .85 and face > .75 and can_spare(r) and not blind.has(o.id) and (wind.has(o.id) or on_throne(o)) and rng.randf() < DT * 2.5 * r.skill: i.spit = true
	var far := r.pos + Vector3(to.x, 0, -to.y).normalized() * 5.2; var safe := not course.deadly(far.x, far.z) or r.skill < .30
	if wind.has(r.id):
		i.move = to.normalized() * (1.0 if d > 1.6 else .3); i.sprint = false
		var ready: bool = wind[r.id] >= (Tune.BUTT_CHARGE * (.55 + .5 * r.skill) if safe else .1); i.use = not (ready and face > .92 and d < (4.6 if safe else 1.9) or wind[r.id] > Tune.BUTT_HOLD * .9)
	elif can_trick(r) and face > .6 and d < (4.6 if safe else 1.8) and rng.randf() < DT * (1.2 + r.skill * 3.6): i.roll = true; i.use = true

## Whoever is in its way: on the throne, anyone near enough; off it, whoever is up there or beside the same jump.
func foe(r: Runner) -> Runner:
	if r.st != S.RUN or r.stun > 0 or r.leap > 0: return null
	var b: Runner = null; var bd := 4.6; var on := on_throne(r)
	for o in runners:
		if o == r or o.st != S.RUN or o.safe > 0 or clings.has(o.id) or absf(o.pos.y - r.pos.y) > .9: continue
		var d := o.pos.distance_to(r.pos); if d >= bd: continue
		if on == on_throne(o) and (on or r.pos.y > CraterGround.TERRACE - .3 and (d < 3.2 or lit(o) > lit(r))): bd = d; b = o
	return b

func _plan(r: Runner) -> void:
	var on := on_throne(r); var up := r.pos.y > CraterGround.TERRACE - .6
	var o := foe(r); if o and wind.has(r.id): return
	if on: _reigns(r); return
	if erupts >= 0 and not up: if go(r, shore(spot, (style[r.id] - .5) * 3.0), 1.0): pass; r.bsprint = true; return
	if not up and erupts < 0 and _short(r): return
	# Too hot to hold it: into the nearest water, and stay there until it is out of the bones
	var h: float = heat.get(r.id, 0.0)
	if hot(r) or h > 9.0 and king != null and king != r and style[r.id] > .35 or h > 1.5 and crater.in_pool(r.pos) and king != null:
		var b := crater.pools[3]; var bd := 1e9
		for i in 4: if i == 3 or crater.flood < -.4: var d := r.pos.distance_to(crater.pools[i]) + (0.0 if up == (i == 3) else 14.0); if d < bd: bd = d; b = crater.pools[i]
		if go(r, b, .6): r.want = Vector2.ZERO
		return
	if o and rng.randf() < .4 + r.skill * .4 and can_trick(r): var d := Vector2(o.pos.x - r.pos.x, r.pos.z - o.pos.z); r.want = d.normalized(); return
	_climbs(r, up)

## The straight way up, for the bold: run at it, and jump the hole.
func _short(r: Runner) -> bool:
	if style[r.id] > Tune.BOT_SHORT_CUT or r.skill < .4 or hot(r): return false
	var w := Vector2(r.pos.x, -r.pos.z).rotated(-CraterGround.SHORT); if w.x < 15.5 or absf(w.y) > 14.0: return false
	var d := CraterGround.dir(CraterGround.SHORT)
	if absf(w.y) > .9 or w.x > 27.6:
		if w.x < 24.8 and absf(w.y) < 3.4: return false
		var f := d * 27.0; if not go(r, Vector3(f.x, 0, -f.y), .5): return true
	if w.x > 24.0 and r.cool > 0: r.want = Vector2.ZERO; return true      # no run at it without a jump in hand
	r.want = Vector2(-1.0, -clampf(w.y * .8, -.6, .6)).normalized().rotated(CraterGround.SHORT); r.bsprint = true; r.think = .03
	if w.x < CraterGround.GAP.y + .75 and w.x > CraterGround.GAP.y - .1: r.bleap = true
	return true

func others(r: Runner) -> int: return runners.filter(func(o): return o != r and on_throne(o)).size()

func _climbs(r: Runner, _up: bool) -> void:
	var b := crater.slab; var off: float = (style[r.id] - .5) * .7; var S := shore(spot, off); var flat := Vector2(b.at.x - r.pos.x, r.pos.z - b.at.y)
	if b.on and phase != P.SINKS and not (others(r) >= (2 if style[r.id] < .35 else 1)) and flat.length() < b.r + 3.1 and r.pos.y > CraterGround.LAVA + .5:      # near enough to jump
		var ready := r.cool <= 0 and r.stun <= 0 and b.y > CraterGround.LAVA + .4; var facing := Vector2(-sin(r.yaw), cos(r.yaw)).dot(flat.normalized())
		if ready and facing > .85: r.bleap = true; r.want = flat.normalized()
		else: r.want = flat.normalized() * (.12 if facing < .85 else .01)      # turn on the spot
		return
	var there := others(r)
	if there >= (2 if style[r.id] < .35 else 1): S = shore(spot, off + .75 * signf(off + .001))      # let them sort it out first
	if go(r, S, .7): r.want = flat.normalized() * .02
	r.bsprint = r.stamina > .4 or r.seen.get("dash", false) and r.stamina > .08; r.seen["dash"] = r.bsprint

func _reigns(r: Runner) -> void:
	var b := crater.slab; var c := Vector2(b.at.x - r.pos.x, r.pos.z - b.at.y); var with := runners.filter(func(o): return o != r and on_throne(o))
	if phase == P.SINKS and left < Tune.SLAB_SINKS - .4 * (2.0 - r.skill): _leaves(r); return
	if spent.has(r.id) or hot(r) and with.size() > 0 and r.skill > .45: _leaves(r); return
	# Two more on it already: run to the low side, let it go over, and be gone before it does
	if with.size() >= 2 and r.skill > .45 and not wind.has(r.id):
		if tilt() > Tune.SLAB_SLIPPERY * 1.3 and r.cool <= 0: _leaves(r); return
		var m := Vector2.ZERO; for o in with: m += weight(o)
		var to := b.at + m.normalized() * b.r * .72 if m.length() > .2 else b.at + Vector2.from_angle(r.id) * b.r * .72
		if m.dot(weight(r)) >= 0 or r.pos.distance_to(Vector3(to.x, r.pos.y, to.y)) > .5:
			r.want = Vector2(to.x - r.pos.x, r.pos.z - to.y).limit_length(1.0); if time - r.seen.get("tips", -9.0) > 5.0: r.seen["tips"] = time; ev("tips", r.pos, r.id)
			return
	if with.size() == 1 and can_trick(r):
		var o: Runner = with[0]; r.want = Vector2(o.pos.x - r.pos.x, r.pos.z - o.pos.z).normalized() * (1.0 if o.pos.distance_to(r.pos) > 1.4 else .2); return
	r.want = c * .5 - Vector2(r.vel.x, -r.vel.z) * .16; if r.want.length() < .3: r.want = Vector2.from_angle(time * 1.3 + r.id) * .3
	r.want = r.want.limit_length(1.0); r.bwalk = r.want.length() < .6

## Back over the lava to the rim, by the shortest way.
func _leaves(r: Runner) -> void:
	var v := Vector2(r.pos.x, -r.pos.z).normalized(); var s := shore(spot); r.want = (Vector2(s.x, -s.z).normalized() * 2.0 + v * .5).normalized(); r.bsprint = true
	var b := crater.slab; var ahead := Vector2(r.pos.x - b.at.x, b.at.y - r.pos.z).dot(r.want)
	if ahead > b.r - 1.3 and r.cool <= 0 and Vector2(-sin(r.yaw), cos(r.yaw)).dot(r.want) > .9: r.bleap = true

func stage(_kind: int, r: Runner) -> void: r.pos = crater.spots[spot]

## Sets things up for pictures: "erupt", "stream", "lit:n" for everyone, "throne", "hot", "cling".
func show(what: String, r: Runner) -> void:
	var a := what.split(":"); if time > .06: return
	match a[0]:
		"erupt": time = Tune.ERUPT_AT; phase = P.FLOATS; left = 9.0; crater.slab.on = true; crater.slab.at = Vector2(crater.spots[spot].x, crater.spots[spot].z)
		"stream": flow_t = 0.0
		"lit": for o in runners: held[o.id] = HillGoal.EACH * (int(a[1]) if a.size() > 1 else o.id)
		"line": for o in runners: o.pos = Vector3(-10.5 - (o.id % 2) * 1.2, 0, -5.0 + o.id * 1.3); o.pos.y = course.height(o.pos.x, o.pos.z); o.prev = o.pos; o.driver = null; held[o.id] = HillGoal.EACH * o.id; heat[o.id] = Tune.HEAT_SPENT * (o.id % 2)
		"edge":
			for o in runners:
				var e := CraterGround.dir(4.1 + o.id * .09) * 15.6; o.pos = Vector3(e.x, course.height(e.x * .98, -e.y * .98), -e.y); o.prev = o.pos; o.driver = null; held[o.id] = HillGoal.EACH * 3
				if o.id % 2: clings[o.id] = [9.0, o.pos, Vector3(e.x, 0, -e.y).normalized(), 0.0, false]
				elif o.id > 3: wind[o.id] = .85; o.input.use = true
		"hold", "rim":      # you on the throne and three coming; or you going round, and someone else on it
			phase = P.FLOATS; left = 40.0; var b := crater.slab; b.on = true; b.at = Vector2(crater.spots[spot].x, crater.spots[spot].z); b.y = CraterGround.LAVA + Tune.SLAB_FREE
			for o in runners: var k := o.id if a[0] == "hold" else (o.id + 1) % 8; var q := Vector3(b.at.x, b.y, b.at.y) if k == 0 else shore(spot, (k - 2) * .5); o.pos = q; o.pos.y = maxf(course.height(q.x, q.z), q.y if k == 0 else 0.0); o.prev = o.pos; o.yaw = dir_yaw(b.at.x - q.x, b.at.y - q.z) + (PI * .5 if o == r else 0.0); held[o.id] = HillGoal.EACH * (o.id % 4 + 2.4)
			crowded = false
		"hit":      # yours, wound right up, about to land
			phase = P.FLOATS; left = 40.0; var b := crater.slab; b.on = true; b.at = Vector2(crater.spots[spot].x, crater.spots[spot].z); b.y = CraterGround.LAVA + Tune.SLAB_FREE; var i := 0
			for o in runners:
				o.safe = 0.0; o.driver = null; o.pos = Vector3(b.at.x + [0.0, 1.9][i], b.y, b.at.y) if i < 2 else crater.starts[i]; o.prev = o.pos; o.yaw = dir_yaw(1, 0); i += 1
			wind[r.id] = Tune.BUTT_CHARGE; r.input.use = false
		"hot": heat[r.id] = Tune.HEAT_HOT; scorched[r.id] = true
func film() -> Variant: var b := crater.slab; return [spot, phase, left, held.duplicate(), king.id if king else -1, crowded, scorched.duplicate(), wind.duplicate(), clings.duplicate(true), heat.duplicate(), [b.on, b.at, b.y, b.lean], crater.flood, crater.streams.duplicate(), crater.stream_from.duplicate(), erupts, flows.duplicate(), flow_t]
func show_film(a: Variant) -> void:
	if a != null: spot = a[0]; phase = a[1]; left = a[2]; held = a[3]; king = runners[a[4]] if a[4] >= 0 else null; crowded = a[5]; scorched = a[6]; wind = a[7]; clings = a[8]; heat = a[9]; var b := crater.slab; b.on = a[10][0]; b.at = a[10][1]; b.y = a[10][2]; b.lean = a[10][3]; crater.flood = a[11]; crater.streams = a[12]; crater.stream_from = a[13]; erupts = a[14]; flows = a[15]; flow_t = a[16]
