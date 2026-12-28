class_name InfectSim extends ArenaSim
## One of them is a snake. Whoever it eats comes back as another. The last lizard
## wins, or every lizard still there when the sun comes up.
##
## Seat n is runner n, lizard or snake, and preds[n] is the body it wears as a snake.

class Lid:                      # a loose bone, and the one hole it fits
	var rest := Vector3.ZERO
	var hole := 0
	var u := 0.0                # 0 where it lay, 1 over the hole
	var wait := 0.0
	var on: bool:
		get: return u >= 1.0
	func at(h: Vector3) -> Vector3: return rest.lerp(h, u)

var bones: BonesGround:
	get: return course as BonesGround
var lasted := {}                # runner id: when it was eaten
var eaten := {}                 # runner id: how many it had a mouth in
var after := {}                 # runner id: until it is back, as a snake
var up_from := {}               # and the hole it will use
var first: Runner
var grip := {}                  # snake: the lizard it has hold of. Nothing else says who holds whom
var crush := {}                 # lizard: seconds with two or more on it
var coil := {}                  # snake: seconds coiled
var strike := {}                # snake: [seconds left, how hard]
var cool := {}
var feeds := {}                 # snake: seconds of swallowing left
var blind := {}
var spat := {}
var under := {}                 # snake: [hole in, hole out, 0 choosing 1 on the way 2 breaking through, seconds left]
var stuck_in := {}              # lizard that has just bitten: seconds rooted
var push := {}                  # lizard: which Lid it is moving
var lids: Array[Lid] = []
var heat := PackedFloat32Array()     # how brightly each moves
var flares: Array = []          # [where, how bright, seconds left, seconds in all]
var fallen := {}                # stack: until it is standing again
var ring := 0                   # cave-ins so far
var note := {escapes = 0, pile_ons = 0, rescues = 0, hole_trips = 0, blocks = 0, broken = 0, betrayals = 0, sneezes = 0, strikes = 0, grabs = 0}
var _was_dug := {}
var den := {}                   # lizard: [where it settled, seconds to the next beat, seconds there]
var _slim: AStarGrid2D          # ways for a lizard
var _wide: AStarGrid2D          # and for a snake
var _snake_map := false
var _mind := {}                 # what a bot is up to: [what, until, where or whom]
var _tried := {}                # lizard: the last one it thought about rescuing

func _seat(humans: int) -> void:
	sneezes = true; trick = "roll"; goal = InfectGoal.new(); limit = Tune.INFECT_SECONDS; mortal = false; var c := bones; c.hold = 99.0; c.next = 99.0
	var S: Array = c.starts.duplicate(); var one := rng.randi() % Tune.INFECT_SEATS; var den := rng.randi() % BonesGround.LIDS
	S = S.filter(func(p): return p.distance_to(c.holes[den]) > 15.0)
	for i in range(S.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: Vector3 = S[i]; S[i] = S[j]; S[j] = t
	seat(Tune.INFECT_SEATS, humans, func(i): var p: Vector3 = c.holes[den] if i == one else S[i]; return [p, dir_yaw(-p.x, -p.z)])
	heat.resize(runners.size()); heat.fill(Tune.HEAT_STILL); first = runners[one]; first.side = 1; first.safe = 0.0; first.stun = Tune.INFECT_HEAD_START; lasted[first.id] = 0.0
	for i in BonesGround.LIDS: var l := Lid.new(); l.rest = c.lids[i]; l.hole = i; lids.append(l)
	_snake_map = true; lay_ways(31.0); _wide = nav; nav = AStarGrid2D.new(); _snake_map = false; lay_ways(31.0); _slim = nav
func _spawn() -> void:
	alive -= 1
	for r in runners: var q := _pred(K.SNAKE); q.body = SnakeBody.new(); q.pos = Vector3(r.pos.x, -500, r.pos.z); q.prev = q.pos; wear(q)
func _closed(x: float, z: float) -> bool:
	var q := Vector3(x, 0, z); if bones.crack(q, .2): return not _snake_map
	if _snake_map and bones.perches.any(func(b): return _on(b, q, .4)): return false
	return super(x, z)

func wound(r: Runner) -> float: return clampf(coil.get(r.id, 0.0) / Tune.STRIKE_COILS, 0, 1)
func way_down(r: Runner) -> int: return hole_for(r) if r.side == 1 else -1
func peek(r: Runner) -> Vector3:
	if under.has(r.id): return bones.holes[under[r.id][1]]
	return bones.holes[up_from[r.id]] if up_from.has(r.id) else Vector3.INF
## Through a snake's eyes: how plainly each lizard shows.
var eye: Runner = null
func baked(r: Runner) -> float: return sqrt(senses(eye, r)) if eye and r.side == 0 else 0.0
func living() -> Array[Runner]: return runners.filter(func(r): return r.side == 0 and r.st != S.DEAD)
func snakes() -> Array[Runner]: return runners.filter(func(r): return r.side == 1 and r.st == S.RUN)
func _done() -> bool: return living().size() <= 1
func strong(r: Runner) -> bool: return r == first and runners.filter(func(o): return o.side == 1).size() < Tune.SNAKE_FIRST_UNTIL
func holders(v: Runner) -> Array: return grip.keys().filter(func(k): return grip[k] == v.id)
func buried(r: Runner) -> bool: return r.bury > .6

# --- Every tick, whoever it is --------------------------------------------------------
func _brain(r: Runner) -> void:
	r.input.use = false; r.input.spit = false
	if r.side == 1 and under.has(r.id): _picks(r); return
	super(r)
	if r.side == 1: _swings(r)
	elif r.st == S.RUN: _wits(r)

func _move(r: Runner) -> void:
	if r.side == 1: _slither(r); return
	if r.st == S.RUN:
		if r.input.spit: _sneezes(r)
		if stuck_in.has(r.id):
			stuck_in[r.id] -= DT; r.vel = Vector3.ZERO; if stuck_in[r.id] <= 0: stuck_in.erase(r.id)
			return
		if push.has(r.id) and _shoves(r): return
	super(r)

func can_trick(r: Runner) -> bool:
	if r.st != S.RUN or r.stun > 0: return false
	if r.side == 1: return not under.has(r.id) and not grip.has(r.id) and not strike.has(r.id) and cool.get(r.id, 0.0) <= 0 and not feeds.has(r.id)
	return not stuck_in.has(r.id) and not push.has(r.id) and (biteable(r) != null or lid_for(r) >= 0 or super(r))
func trick_of(r: Runner) -> String: return "strike" if r.side == 1 else "bite" if biteable(r) else "push" if lid_for(r) >= 0 else "roll"
func _trick(r: Runner) -> void:
	if not can_trick(r): return
	var q := biteable(r); var l := lid_for(r)
	if q: _bites(r, q)
	elif l >= 0: push[r.id] = l; ev("shoves", r.pos, r.id)
	else: note.betrayals += 1; super(r)

# --- Being a snake --------------------------------------------------------------------
func _slither(r: Runner) -> void:
	_mends(r); var i := r.input; var id := r.id
	if feeds.has(id): feeds[id] -= DT; if feeds[id] <= 0: feeds.erase(id)
	if blind.has(id): blind[id] -= DT; if blind[id] <= 0: blind.erase(id)
	cool[id] = maxf(0.0, cool.get(id, 0.0) - DT); r.input.dig = false; r.bury = 0.0; r.under = false
	if under.has(id): _tunnels(r); return
	if grip.has(id):
		var v := runners[grip[id]]; coil.erase(id); strike.erase(id); r.vel = Vector3.ZERO; r.yaw = lerp_angle(r.yaw, dir_yaw(v.pos.x - r.pos.x, v.pos.z - r.pos.z), .2); return
	if strike.has(id): _springs(r); return
	if r.stun > 0 or feeds.has(id): coil.erase(id); r.vel *= .55; return
	if i.roll and not coil.has(id) and can_trick(r) and not blind.has(id): coil[id] = 0.0; ev("coils", r.pos, id)
	if coil.has(id):
		if i.use: coil[id] += DT
		else:
			var k := clampf(coil[id] / Tune.STRIKE_COILS, 0, 1); coil.erase(id); strike[id] = [Tune.STRIKE_SECONDS, k]; note.strikes += 1; ev("springs", r.pos, id, int(k * 100)); _dodges(r); return
	elif i.leap and hole_for(r) >= 0: _dives(r, hole_for(r)); return
	var mv := i.move.limit_length(1.0); if blind.has(id): mv = Vector2.from_angle(id * 2.1 + time * 5.0) * .4
	var l := mv.length(); var fast := i.sprint and l > .3 and not r.winded and not coil.has(id)
	if fast: r.stamina -= DT / Tune.SNAKE_BURST_SECONDS; if r.stamina <= 0: r.stamina = 0.0; r.winded = true
	if not fast: r.stamina = minf(1.0, r.stamina + DT / Tune.SNAKE_BURST_REFILL); if r.stamina > Tune.SPRINT_AGAIN_AT: r.winded = false
	if l > .1:
		var turn := wrapf(dir_yaw(mv.x, -mv.y) - r.yaw, -PI, PI); var most := (7.0 if coil.has(id) else Tune.SNAKE_TURNS_FAST if fast else Tune.SNAKE_TURNS) * DT; r.yaw += clampf(turn, -most, most)
		if absf(turn) > 1.4: l *= .55      # it has to come round first
	var top := (.9 if coil.has(id) else (lerpf(Tune.SNAKE_CRAWL, Tune.SNAKE_BURST, clampf(r.stamina / .25, 0, 1)) if fast else Tune.SNAKE_CRAWL) * l) * (Tune.SNAKE_FIRST_FASTER if strong(r) else 1.0)
	var v := lerpf(Vector2(r.vel.x, r.vel.z).length(), top, 1.0 - exp(-DT * 7.0)); r.vel = Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * v; r.noise = 1.0; _glide(r)

## Along the ground, up over slabs, through cracks, round everything else.
func _glide(r: Runner) -> void:
	r.pos += r.vel * DT; r.pos = course.fence(r.pos); var c := bones.crack(r.pos, .5)
	if c:
		var w: Vector2 = c[1]; var o := w.orthogonal(); var d := Vector2(r.pos.x, -r.pos.z) - (c[0] as Vector2); var u := d.dot(w); var s := d.dot(o)
		if absf(u) < BonesGround.THICK + .4: s = clampf(s, -.18, .18)
		var at: Vector2 = c[0] + w * u + o * s; r.pos.x = at.x; r.pos.z = -at.y
	for k: Ground.Rock in course.rocks_near(-r.pos.z, r.pos.x):
		var d := Vector2(r.pos.x - k.pos.x, r.pos.z - k.pos.z); var l := d.length() + .001; if l > k.r * 1.25 + .15: continue
		var e := k.edge(d.x, d.y) + .15; if l < e: r.pos.x = k.pos.x + d.x / l * e; r.pos.z = k.pos.z + d.y / l * e
	var y := course.height(r.pos.x, r.pos.z); for b in bones.perches: if _on(b, r.pos, .12): y = maxf(y, b.pos.y + b.h)
	if not c: var q := course.shove(Vector3(r.pos.x, y + .7, r.pos.z), .16); r.pos.x = q.x; r.pos.z = q.z
	r.pos.y = move_toward(r.pos.y, y, DT * 5.0); r.peak = r.pos.y
func _on(b: Ground.Block, q: Vector3, pad := .1) -> bool:
	var d := Vector2(q.x - b.pos.x, b.pos.z - q.z).rotated(-b.yaw).abs(); return d.x < b.half.x + pad and d.y < b.half.y + pad

func _springs(r: Runner) -> void:
	var s: Array = strike[r.id]; s[0] -= DT; var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw)); r.vel = f * lerpf(Tune.STRIKE_SPEED[0], Tune.STRIKE_SPEED[1], s[1]); _glide(r)
	var reach := Tune.STRIKE_REACH * (Tune.SNAKE_FIRST_REACHES if strong(r) else 1.0)
	for o in runners:
		if o.side == 1 or not o.st in [S.RUN, S.HELD] or o.st == S.RUN and (o.safe > 0 or over_it(o) and o.pos.y - r.pos.y > Tune.LEAP_CLEARS): continue
		var d := o.pos - r.pos; if absf(d.y) > 1.0: continue
		d.y = 0; if d.length() > reach or d.length() > .5 and d.normalized().dot(f) < .35 or not course.sight(r.pos + Vector3(0, .3, 0), o.pos + Vector3(0, .3, 0)): continue
		if buried(o) and d.length() > Tune.SENSE_OVER: continue
		strike.erase(r.id); cool[r.id] = Tune.STRIKE_COOLDOWN; r.vel = Vector3.ZERO
		if o.st == S.HELD: _joins(r, o)
		else: _take(preds[r.id], o)
		return
	if s[0] <= 0: strike.erase(r.id); cool[r.id] = Tune.STRIKE_COOLDOWN; r.stun = Tune.STRIKE_STRETCHED; ev("misses", r.pos, r.id)

# --- Holding on ----------------------------------------------------------------------
func _grab(q: Pred, r: Runner) -> void:
	if r.rolled_by: _end_roll(r.rolled_by, true)
	if r.roll_t > 0: _end_roll(r, true)
	push.erase(r.id); stuck_in.erase(r.id); r.st = S.HELD; r.held_by = q; r.held_t = 0.0; r.struggle = 0.0; r.safe = 0.0; r.grabs += 1; r.under = false; r.bury = 0.0; r.bdig = 0.0; r.drop = 0.0; r.leap = 0.0; r.vel = Vector3.ZERO
	r.pos.y = floor_under(r.pos); grip[q.id] = r.id; note.grabs += 1; ev("grab", r.pos, r.id, K.SNAKE)
func _joins(s: Runner, v: Runner) -> void: grip[s.id] = v.id; note.pile_ons += 1; ev("joins", v.pos, v.id, s.id)

func tapping(r: Runner) -> bool: return r.st == S.HELD
func _held(r: Runner) -> void:
	var H := holders(r); if H.is_empty(): _free(r); return
	if not r.held_by or not H.has(r.held_by.id): r.held_by = preds[H[0]]
	r.yaw += sin(time * 31.0 + r.id) * .2; var given := Tune.SQUEEZE_SECONDS * (Tune.FIRST_EVER_TIME if r.novice and r.grabs == 1 else 1.0)
	if H.size() > 1:
		crush[r.id] = crush.get(r.id, 0.0) + DT; r.struggle = maxf(0.0, r.struggle - DT * .6); if crush[r.id] >= Tune.SQUEEZE_PILED: _eat(r, H)
		return
	if crush.has(r.id): crush.erase(r.id); r.held_t = minf(r.held_t, given - 1.2)      # one bitten off: a last chance at the other
	r.held_t += DT
	if r.input.mash: r.struggle += 1.0 / (Tune.SQUEEZE_TAPS * pow(Tune.SQUEEZE_HARDER, r.grabs - 1))
	else: r.struggle = maxf(0.0, r.struggle - DT * Tune.GRIP_SLIPS_BACK)
	if r.struggle >= 1.0:
		note.escapes += 1; _lets_go(runners[H[0]], Tune.SQUEEZE_SHAKEN); _free(r); var away := r.pos - runners[H[0]].pos; away.y = 0; r.vel = away.normalized() * 6.0 + Vector3(0, 4.0, 0); r.leap = .25; ev("escape", r.pos, r.id, K.SNAKE)
	elif r.held_t > given: _eat(r, H)

func _arrive(r: Runner) -> void:      # a lizard's shoulders do not fit a crack
	var c := bones.crack(r.pos, .1); if c.is_empty(): return
	var w: Vector2 = c[1]; var u := (Vector2(r.pos.x, -r.pos.z) - (c[0] as Vector2)).dot(w); var most := BonesGround.THICK + .2
	if absf(u) < most: var by := w * ((most if u > 0 else -most) - u); r.pos.x += by.x; r.pos.z -= by.y

## Out, by whatever way: its own strength, a friend, or nothing left holding it.
func _free(r: Runner) -> void:
	r.st = S.RUN; r.held_by = null; r.struggle = 0.0; r.held_t = 0.0; crush.erase(r.id); r.safe = Tune.SQUEEZE_SAFE; r.stamina = maxf(r.stamina, .7); r.winded = false; r.stun = 0.0
func _lets_go(s: Runner, stun: float) -> void:
	grip.erase(s.id); coil.erase(s.id); strike.erase(s.id); s.stun = maxf(s.stun, stun); cool[s.id] = maxf(cool.get(s.id, 0.0), stun + .3); s.vel = Vector3.ZERO
func _eat(v: Runner, H: Array) -> void:
	for k in H: eaten[k] = eaten.get(k, 0) + 1; grip.erase(k); feeds[k] = Tune.SQUEEZE_FEEDS; preds[k].target = v
	crush.erase(v.id); kill(v, K.SNAKE)

# --- Rescues ---------------------------------------------------------------------------
## The snake this one could bite: one that has hold of somebody.
func biteable(r: Runner) -> Runner:
	var b: Runner = null; var bd := Tune.RESCUE_REACH
	for k in grip:
		var s := runners[k]; if grip[k] == r.id or absf(s.pos.y - r.pos.y) > 1.0: continue
		var d := minf(s.pos.distance_to(r.pos), runners[grip[k]].pos.distance_to(r.pos) + .3); if d < bd: bd = d; b = s
	return b
func _bites(r: Runner, s: Runner) -> void:
	stuck_in[r.id] = Tune.RESCUE_STUCK; r.vel = Vector3.ZERO; r.yaw = dir_yaw(s.pos.x - r.pos.x, s.pos.z - r.pos.z); note.rescues += 1; ev("rescue", s.pos, r.id, s.id); _lets_go(s, Tune.RESCUE_STUNS)
func can_spare(r: Runner) -> bool: return r.side == 0 and spat.get(r.id, 0.0) <= 0 and r.stun <= 0
func _sneezes(r: Runner) -> void:
	if not can_spare(r) or r.st != S.RUN: return
	spat[r.id] = Tune.SNEEZE_COOLDOWN; note.sneezes += 1; ev("sneeze", r.pos, r.id); var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw))
	for s in snakes():
		var d := s.pos - r.pos; if under.has(s.id) or d.length() > Tune.SNEEZE_REACH or d.length() > .4 and d.normalized().dot(f) < .5: continue
		_lets_go(s, .35); blind[s.id] = Tune.SNEEZE_BLINDS; ev("blinded", s.pos, s.id, r.id)
func blinded(r: Runner) -> float: return clampf(blind.get(r.id, 0.0) / Tune.SNEEZE_BLINDS, 0, 1)
## Only another lizard can be pulled over you.
func mate_for(r: Runner, reach := Tune.ROLL_REACH) -> Object:
	var o := super(r, reach) as Runner; return o if o and o.side == 0 and r.side == 0 and not stuck_in.has(o.id) and not push.has(o.id) else null

# --- Movement vision ---------------------------------------------------------------------
func flare(at: Vector3, F: Array) -> void: flares.append([at, F[0], F[1], F[1]])
func _heats() -> void:
	for r in runners:
		if r.side == 1: heat[r.id] = 0.0; continue
		var v := Vector2(r.vel.x, r.vel.z).length(); var h := Tune.HEAT_STILL
		if r.st == S.HELD: h = 1.0
		elif push.has(r.id) or stuck_in.has(r.id) or r.roll_t > 0: h = Tune.HEAT_RUN
		elif v > Tune.WALK_SPEED + .3: h = remap(minf(v, Tune.SPRINT_SPEED), Tune.WALK_SPEED, Tune.SPRINT_SPEED, Tune.HEAT_WALK, 1.0)
		elif v > .4: h = Tune.HEAT_WALK * minf(v / Tune.WALK_SPEED, 1.0)
		if r.bury > 0 and r.st == S.RUN: h = 0.0
		heat[r.id] = maxf(h, heat[r.id] - DT * Tune.HEAT_FADES)
		var D: Array = den.get(r.id, [r.pos, 0.0, 0.0]); den[r.id] = D; D[1] += DT; D[2] += DT      # nobody hides in one place for good
		if r.st != S.RUN or r.pos.distance_to(D[0]) > Tune.HEART_ROOM: D[0] = r.pos; D[1] = 0.0; D[2] = 0.0
		elif D[1] > Tune.HEART_AFTER: D[1] -= Tune.HEART_EVERY; heat[r.id] = Tune.HEART_SHOWS if r.bury <= 0 else 0.0; flare(r.pos, [1.0 if D[2] > Tune.HEART_CARRIES else Tune.HEART_SHOWS, 1.2]); flares[-1].append(D[2] > Tune.HEART_CARRIES); ev("heart", r.pos, r.id)
		var dug := r.bury > .05; if dug != _was_dug.get(r.id, false): _was_dug[r.id] = dug; flare(r.pos, Tune.FLARE_SAND)      # sand flies going in and coming out
	for f in flares: f[2] -= DT
	flares = flares.filter(func(f): return f[2] > 0)
	for k in fallen.keys(): fallen[k] -= DT; if fallen[k] <= 0: fallen.erase(k)
	for k in bones.stacks.size():
		if fallen.has(k): continue
		for r in runners: if r.side == 0 and r.st == S.RUN and r.vel.length() > 5.0 and r.pos.distance_squared_to(bones.stacks[k]) < 1.3: fallen[k] = Tune.STACK_BACK_AFTER; flare(bones.stacks[k], Tune.FLARE_BONES); ev("clatter", bones.stacks[k], r.id); break
## How plainly a snake makes this lizard out, 0 to 1. Players are shown exactly this, and bots know no more.
func senses(s: Runner, o: Runner) -> float:
	var d := s.pos.distance_to(o.pos); if blind.has(s.id) or o.side == 1 or o.st == S.DEAD: return 0.0
	if buried(o): return 1.0 if d < Tune.SENSE_OVER else 0.0
	if d < Tune.SENSE_CLOSE: return 1.0
	return heat[o.id] * clampf((Tune.SENSE_FAR * weather.share("snakes") * heat[o.id] - d) / 5.0, 0, 1)
func sees(s: Runner, o: Runner) -> bool: return senses(s, o) > .04 and course.sight(s.pos + Vector3(0, .5, 0), o.pos + Vector3(0, .4, 0))
func sees_flare(s: Runner, f: Array) -> bool: return not blind.has(s.id) and s.pos.distance_to(f[0]) < Tune.SENSE_FAR * f[1] and (carries(f) or course.sight(s.pos + Vector3(0, .5, 0), f[0] + Vector3(0, .5, 0)))
static func carries(f: Array) -> bool: return f.size() > 4 and f[4]

# --- Holes ----------------------------------------------------------------------------------
func lid_on(h: int) -> Lid: return lids[h] if h < lids.size() and lids[h].on else null
func gone(h: int) -> bool: return Vector2(bones.holes[h].x, bones.holes[h].z).length() > bones.next - .5
func hole_for(r: Runner) -> int:
	if r.st != S.RUN or r.stun > 0 or under.has(r.id) or coil.has(r.id): return -1
	for h in bones.holes.size(): if not gone(h) and lid_on(h) == null and bones.holes[h].distance_to(r.pos) < Tune.HOLE_REACH: return h
	return -1
func _dives(r: Runner, h: int) -> void:
	var to := -1; var bd := 1e9; var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw))
	for k in bones.holes.size():
		if k == h or gone(k): continue
		var d := bones.holes[k] - bones.holes[h]; var c := d.length() * (2.0 - d.normalized().dot(f)); if c < bd: bd = c; to = k
	if to < 0: return
	under[r.id] = [h, to, 0, Tune.HOLE_CHOOSE, 0.0]; r.vel = Vector3.ZERO; r.pos = bones.holes[h]; ev("dives", r.pos, r.id)
func _tunnels(r: Runner) -> void:
	var u: Array = under[r.id]; r.vel = Vector3.ZERO; u[3] -= DT; r.stamina = minf(1.0, r.stamina + DT / Tune.SNAKE_BURST_REFILL)
	if gone(u[1]):
		var b := -1; var bd := 1e9
		for k in bones.holes.size(): var d := bones.holes[k].distance_to(bones.holes[u[1]]); if not gone(k) and d < bd: bd = d; b = k
		u[1] = b; u[2] = mini(u[2], 1); if u[2] == 1: u[3] = Tune.HOLE_TRAVEL; ev("trickle", bones.holes[b], r.id)
	match int(u[2]):
		0:
			u[4] = maxf(0.0, u[4] - DT); var m := r.input.move
			if m.length() < .4: u[4] = 0.0
			elif u[4] <= 0:
				var at := bones.holes[u[1]]; var b := -1; var bs := 1e9
				for k in bones.holes.size():
					if k == u[1] or gone(k): continue
					var d := Vector2(bones.holes[k].x - at.x, at.z - bones.holes[k].z); var c := m.normalized().dot(d.normalized()); if c < .35: continue
					var s := d.length() * (2.2 - c); if s < bs: bs = s; b = k
				u[4] = .4; if b >= 0: u[1] = b; ev("picks", bones.holes[b], r.id)
			if r.input.leap or r.input.roll or u[3] <= 0: u[2] = 1; u[3] = Tune.HOLE_TRAVEL; note.hole_trips += 1; ev("trickle", bones.holes[u[1]], r.id)
		1:
			if u[3] > 0: return
			if lid_on(u[1]): u[2] = 2; u[3] = Tune.LID_BREAKS; u[4] = 0.0; return
			_emerges(r, u[1])
		2:
			var l := lid_on(u[1]); u[4] -= DT; if u[4] <= 0: u[4] = .7; ev("pounds", bones.holes[u[1]], r.id)
			if r.input.leap: u[2] = 0; u[3] = Tune.HOLE_CHOOSE; u[4] = .3; return      # try another
			if l == null or u[3] <= 0:
				if l: l.u = 0.0; l.wait = Tune.LID_BACK_AFTER; note.broken += 1; flare(bones.holes[u[1]], Tune.FLARE_BONES); ev("bursts", bones.holes[u[1]], r.id)
				_emerges(r, u[1])
func _emerges(r: Runner, h: int) -> void:
	under.erase(r.id); r.pos = bones.holes[h]; r.prev = r.pos; r.stun = .2; cool[r.id] = maxf(cool.get(r.id, 0.0), .35); r.vel = Vector3.ZERO; ev("emerges", r.pos, r.id)

## The loose bone within reach that still has a hole to go over.
func lid_for(r: Runner) -> int:
	if r.side == 1 or r.pos.y - course.height(r.pos.x, r.pos.z) > .2: return -1
	for k in lids.size(): var l := lids[k]; if not l.on and l.wait <= 0 and not gone(k) and l.at(bones.holes[k]).distance_to(r.pos) < 1.5 and not push.values().has(k): return k
	return -1
func _shoves(r: Runner) -> bool:
	var l := lids[push[r.id]]; var h := bones.holes[l.hole]
	if not r.input.use or l.on or gone(l.hole) or r.stun > 0: push.erase(r.id); return false
	var way := (h - l.rest).normalized(); l.u = minf(1.0, l.u + DT / Tune.LID_SECONDS); var at := l.at(h) - way * .75; at.y = course.height(at.x, at.z)
	r.pos = r.pos.lerp(at, .25); r.yaw = lerp_angle(r.yaw, dir_yaw(way.x, way.z), .3); r.vel = way * 1.2; r.noise = Tune.NOISE_RUN; r.peak = r.pos.y
	if l.on: push.erase(r.id); note.blocks += 1; ev("lid", h, r.id)
	return true

# --- The round -------------------------------------------------------------------------------
func _lost(r: Runner) -> void:
	if r.side == 1: alive += 1      # only lizards are counted
	if not lasted.has(r.id): lasted[r.id] = time
	for D in [grip, coil, strike, feeds, blind, under, push, stuck_in, crush, _mind]: D.erase(r.id)
	after[r.id] = Tune.INFECT_BACK_AFTER; up_from.erase(r.id)
func _hazards() -> void:
	for k in spat: spat[k] = maxf(0.0, spat[k] - DT)
	for s in grip.keys(): if runners[grip[s]].st != S.HELD or runners[s].st != S.RUN: grip.erase(s)
	for k in after.keys():
		after[k] -= DT; if over: continue
		if after[k] < Tune.HOLE_TRAVEL and (not up_from.has(k) or gone(up_from[k])): up_from[k] = _way_back(); ev("trickle", bones.holes[up_from[k]], k)
		if after[k] > 0: continue
		var r := runners[k]; var h: int = up_from[k]; after.erase(k); up_from.erase(k); revive(r, bones.holes[h], dir_yaw(-bones.holes[h].x, -bones.holes[h].z)); alive -= 1; r.side = 1; r.safe = 0.0; r.stun = .35; ev("emerges", r.pos, k)
		var l := lid_on(h); if l: l.u = 0.0; l.wait = Tune.LID_BACK_AFTER
	for l in lids: l.wait = maxf(0.0, l.wait - DT)
	_heats(); _caves()

## The outer map goes, a ring at a time, each time after a warning.
func _caves() -> void:
	if ring < Tune.CAVE_RINGS.size():
		var R: Array = Tune.CAVE_RINGS[ring]; var left: float = limit - time - R[0]
		if left < Tune.CAVE_WARNS and bones.next > R[1]: bones.next = R[1]; ev("groans", Vector3.ZERO, -1, int(R[1]))
		if left <= 0:
			bones.hold = R[1]; ring += 1; ev("caves", Vector3.ZERO, -1, int(R[1]))
			for N in [_wide, _slim]: for z in range(-31, 32): for x in range(-31, 32): if Vector2(x, z).length() > bones.hold - .8: N.set_point_solid(Vector2i(x, z), true)
			_way.clear(); _mind.clear()
	if bones.hold > 90: return
	for r in runners:
		if (r.st == S.RUN or r.st == S.HELD) and not under.has(r.id) and bones.deadly(r.pos.x, r.pos.z): kill(r, K.FALL)

## Out of everybody's sight, and not close.
func _way_back() -> int:
	var b := bones.holes.size() - 1; var bs := -1e9; var L := living()
	for h in bones.holes.size():
		if gone(h): continue
		var s := bones.holes[h]; var n := 60.0; var seen := false
		for o in L: n = minf(n, o.pos.distance_to(s)); seen = seen or course.sight(o.pos + Vector3(0, .5, 0), s + Vector3(0, .5, 0))
		var v := minf(n, 20.0) - (30.0 if seen else 0.0) - (60.0 if n < Tune.INFECT_BACK_FROM else 0.0) - (50.0 if lid_on(h) or up_from.values().has(h) else 0.0) + rng.randf() * 4.0
		if v > bs: bs = v; b = h
	return b

func tables() -> Array:
	var me := runners[0]; var N := runners.filter(func(r): return r.side == 1 or after.has(r.id)); N.sort_custom(func(a, b): return eaten.get(a.id, 0) > eaten.get(b.id, 0) or eaten.get(a.id, 0) == eaten.get(b.id, 0) and a.id < b.id)
	var rows := []; for r in N: rows.append([1 + N.filter(func(o): return eaten.get(o.id, 0) > eaten.get(r.id, 0)).size(), r.name, "%d eaten" % eaten.get(r.id, 0), r == me, false])
	return [["SURVIVED", living().map(func(r): return [1, r.name, "", r == me, false])], ["SNAKES", rows]]

## How the round went, for tuning.
func report() -> Dictionary:
	var L := living(); var o := {seconds = snappedf(time, .1), ended = "sunrise" if time > limit else "last one", winners = L.map(func(r): return r.name)}; o.merge(note)
	o.most_eaten = 0 if eaten.is_empty() else eaten.values().max(); return o

## Dresses a seat as the snake it is, or puts the skin away.
func wear(q: Pred) -> void:
	var r := runners[q.id]; var id := q.id
	if r.side == 0 or r.st != S.RUN or under.has(id): q.pos = Vector3(r.pos.x, -500, r.pos.z); q.prev = q.pos; q.target = null; q.st = 0; return
	(q.body as SnakeBody).size = 1.12 if strong(r) else 1.0; q.pos = r.pos; q.prev = r.prev if r.prev.distance_to(r.pos) < 3.0 else r.pos; q.yaw = r.yaw; q.pyaw = r.pyaw; q.vel = r.vel; q.t = .05
	if grip.has(id):
		var v := runners[grip[id]]; q.target = v; q.aim = v.pos; q.st = 4 if v.held_by == q else 8
		if q.st == 8:       # jaws in the hind end, pulling
			var back := Vector3(sin(v.yaw), 0, cos(v.yaw)); var side := back.cross(Vector3.UP) * (.10 if id % 2 else -.10); q.pos = v.pos + back * (.42 + .05 * sin(time * 17.0 + id)) + side + Vector3(0, .05, 0); q.prev = q.pos; q.yaw = v.yaw + side.x; q.pyaw = q.yaw
		return
	if feeds.has(id): q.st = 9; q.t = 1.0; return
	q.st = 3 if coil.has(id) or strike.has(id) else 5 if r.stun > 0 else 2
	if coil.has(id): q.t = Tune.LUNGE_SECONDS + .1
	if (tick + id) % 5 == 0 or q.target and q.target.st != S.RUN:      # whoever it is bearing down on should know
		var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw)); q.target = null; var bd := 14.0
		for o in runners:
			if o.side == 1 or o.st != S.RUN or o.bury > .8: continue
			var d := o.pos - q.pos; var l := d.length(); if l < bd and (l < 3.0 or d.normalized().dot(f) > .6) and course.sight(q.pos + Vector3(0, .5, 0), o.pos + Vector3(0, .5, 0)): bd = l; q.target = o

# --- Lizard bots -------------------------------------------------------------------------------
func _plan(r: Runner) -> void:
	nav = _wide if r.side == 1 else _slim
	if r.side == 1: _hunt(r)
	else: _survive(r)
	nav = _slim
func _out(p: Vector3) -> float: return Vector2(p.x, p.z).length() - bones.next
func _say(r: Runner, what: String, secs: float, x: Variant = null) -> void: _mind[r.id] = [what, time + secs, x]

## Quick things, every tick: biting, sneezing, pushing.
func _wits(r: Runner) -> void:
	var M: Array = _mind.get(r.id, ["", 0.0, null]); var i := r.input
	if push.has(r.id): i.use = _near(r, 5.0) == null or M[0] == "block" and time < M[1]; return
	if M[0] == "rescue" and biteable(r) and r.stun <= 0: i.roll = true; _mind.erase(r.id); return
	if M[0] == "block" and lid_for(r) == M[2]: i.roll = true; i.use = true; _say(r, "block", Tune.LID_SECONDS + .5, M[2]); return
	if i.roll and trick_of(r) != "roll": i.roll = false
	if can_spare(r):
		var f := Vector3(-sin(r.yaw), 0, -cos(r.yaw))
		for k in grip.keys() + coil.keys(): var d := runners[k].pos - r.pos; if d.length() < Tune.SNEEZE_REACH * .85 and d.normalized().dot(f) > .7 and rng.randf() < DT * 6.0 * r.skill: i.spit = true

func _near(r: Runner, within: float) -> Runner:
	var c: Runner = null; var cd := within
	for q in snakes():
		if under.has(q.id): continue
		var d := q.pos.distance_to(r.pos); if d < cd and (d < 4.0 or course.sight(q.pos + Vector3(0, .5, 0), r.pos + Vector3(0, .5, 0))): cd = d; c = q
	return c

func _survive(r: Runner) -> void:
	var c := _near(r, 17.0 * (.7 + r.skill * .5)); var cd := c.pos.distance_to(r.pos) if c else 99.0; var M: Array = _mind.get(r.id, ["", 0.0, null]); if time > M[1]: M = ["", 0.0, null]
	r.bdig = r.bdig if r.bury > 0 else 0.0
	# The ground comes first
	if bones.next < 90 and _out(r.pos) > -2.5: r.bdig = 0.0; go(r, Vector3(6.0 * cos(r.id * 2.4), 0, 6.0 * sin(r.id * 2.4)), 2.0); r.bsprint = true; return
	# Somebody caught nearby
	if M[0] != "rescue":
		for v in runners:
			if v.st != S.HELD or v == r or _tried.get(r.id, -1) == v.id * 1000 + v.grabs or v.pos.distance_to(r.pos) > 9.0: continue
			_tried[r.id] = v.id * 1000 + v.grabs; if rng.randf() < Tune.BOT_RESCUES * (.5 + r.skill) and holders(v).size() < 3: _say(r, "rescue", 3.0, v); M = _mind[r.id]
	if M[0] == "rescue":
		var v: Runner = M[2]
		if v.st == S.HELD: r.bdig = 0.0; go(r, v.pos, .9); r.bsprint = true; return
		_mind.erase(r.id); M = ["", 0.0, null]
	if c == null or cd > 13.0:
		if r.bury > 0 or r.bdig > 0: r.want = Vector2.ZERO; return
		if M[0] == "":
			var u := rng.randf()
			for k in lids.size():
				var l := lids[k]; if not l.on and l.wait <= 0 and not gone(k) and l.at(bones.holes[k]).distance_to(r.pos) < 12.0 and rng.randf() < Tune.BOT_BLOCKS * .5: _say(r, "block", 5.0, k); break
			if not _mind.has(r.id) or time > _mind[r.id][1]:
				if u < .40: _say(r, "wait", rng.randf_range(2.0, 6.0))
				elif u < .55 and course.sandy(r.pos.x, r.pos.z): r.bdig = rng.randf_range(2.0, 6.0); r.want = Vector2.ZERO; return
				else: _say(r, "go", rng.randf_range(3.0, 7.0), _safest(r))
			M = _mind[r.id]
		match M[0]:
			"block": var l := lids[M[2]]; if l.on or gone(M[2]): _mind.erase(r.id)
			"go": if go(r, M[2], 2.5): _mind.erase(r.id)
		if M[0] == "block": go(r, lids[M[2]].at(bones.holes[M[2]]), .8)
		elif M[0] != "go": r.want = Vector2.ZERO
		r.bwalk = M[0] == "go" and r.skill > .35; return
	# A snake in view. Still, it may not see you; moving, it certainly will
	var f := Vector3(-sin(c.yaw), 0, -cos(c.yaw)); var at_me := f.dot((r.pos - c.pos).normalized()) > .80 and c.vel.length() > 3.0
	if r.bury > .6 and cd > 1.6: r.want = Vector2.ZERO; r.bdig = maxf(r.bdig, .6); return
	if M[0] != "freeze" and M[0] != "run": M = []
	if M.is_empty():
		if cd > Tune.SENSE_CLOSE + 1.0 and heat[r.id] < .75 and rng.randf() < Tune.BOT_FREEZES * (.4 + r.skill): _say(r, "freeze", rng.randf_range(2.0, 4.5))
		else: _say(r, "run", rng.randf_range(1.2, 2.4), _safest(r))
		M = _mind[r.id]
	if M[0] == "freeze":
		if cd > Tune.SENSE_CLOSE + .4 and not (at_me and cd < 6.5): r.want = Vector2.ZERO; return
		_say(r, "run", rng.randf_range(1.5, 2.6), _safest(r)); M = _mind[r.id]
	r.bdig = 0.0; r.bsprint = cd < 10.0 and (r.stamina > .3 or r.seen.get("dash", false) and r.stamina > .03); r.seen["dash"] = r.bsprint
	if coil.has(c.id) and cd < 4.0 and mate_for(r) and r.roll_cool <= 0 and rng.randf() < Tune.BOT_BETRAYS and biteable(r) == null and lid_for(r) < 0 and not (mate_for(r) as Runner).star: r.input.roll = true
	if go(r, M[2], 2.0): _say(r, "run", 2.0, _safest(r))
	if cd < 5.0 and r.want.dot(Vector2(c.pos.x - r.pos.x, r.pos.z - c.pos.z).normalized()) > .2: var k := r.bsprint; flee(r, c.pos); r.bsprint = k
## The moment it springs: over the top, for whoever is quick.
func _dodges(s: Runner) -> void:
	for o in living(): if o.bot and o.st == S.RUN and o.bury <= 0 and o.pos.distance_to(s.pos) < 5.0 and rng.randf() < o.skill * Tune.BOT_SIDESTEPS: o.bleap = true

func _safest(r: Runner) -> Vector3:
	var b := bones.rooms[4]; var bs := -1e9; var R: Array = snakes().filter(func(q): return not under.has(q.id) and (q.pos.distance_to(r.pos) < 12.0 or course.sight(q.pos + Vector3(0, .5, 0), r.pos + Vector3(0, .5, 0))))
	for i in 9:
		var at := bones.rooms[i] + Vector3(3.0, 0, 5.5) * (1.0 if (i + r.id) % 2 else -1.0); if _out(at) > -3.0: continue
		var d := at.distance_to(r.pos); var v := -d * .45 + rng.randf() * 7.0; var n := 30.0; var way := Vector2(at.x - r.pos.x, at.z - r.pos.z).normalized()
		for q in R: n = minf(n, q.pos.distance_to(at)); var o := Vector2(q.pos.x - r.pos.x, q.pos.z - r.pos.z); if o.length() < 14.0 and o.normalized().dot(way) > .5: v -= 14.0
		v += n - (8.0 if d < 4.0 else 0.0); if v > bs: bs = v; var c := _open_cell(at); b = Vector3(c.x, 0, c.y)
	return b

# --- Snake bots -----------------------------------------------------------------------------------
## They go by what they can see move, where they last saw it, and nothing else.
func _hunt(r: Runner) -> void:
	var M: Array = _mind.get(r.id, ["", 0.0, null]); var b: Runner = null; var bs := 1e9
	for o in runners:
		if o.side == 1 or not sees(r, o) or o.st == S.HELD and holders(o).size() > 1: continue
		var d := o.pos.distance_to(r.pos) - (6.0 if o.st == S.HELD else 0.0) + (4.0 if o.safe > .5 else 0.0) - (3.0 if M[2] is int and M[2] == o.id else 0.0); if d < bs: bs = d; b = o
	if b:
		r.seen["last"] = time; r.seen["at"] = b.pos + Vector3(b.vel.x, 0, b.vel.z) * .6; _mind[r.id] = ["chase", time + 3.0, b.id]; var d := r.pos.distance_to(b.pos); var to := b.pos + Vector3(b.vel.x, 0, b.vel.z) * minf(d * .07, .6)
		if d < 7.0 and _clear_line(r.pos, Vector2i(roundi(b.pos.x), roundi(b.pos.z))): r.want = Vector2(to.x - r.pos.x, r.pos.z - to.z).normalized()
		else: go(r, to, .5)
		r.bsprint = d > 2.0 and d < 12.0 and (r.stamina > .75 or r.seen.get("dash", false) and r.stamina > .06); r.seen["dash"] = r.bsprint; return
	r.seen["dash"] = false; r.bsprint = false
	for f in flares: if f[2] > f[3] - .8 and sees_flare(r, f): _mind[r.id] = ["look", time + 6.0, f[0]]; M = _mind[r.id]
	if M[0] == "chase": M = ["look", time + 4.0, r.seen.at]; _mind[r.id] = M      # where it last was
	if bones.next < 90 and _out(r.pos) > -2.5: M = ["look", time + 3.0, Vector3(6.0 * cos(r.id * 2.4), 0, 6.0 * sin(r.id * 2.4))]; _mind[r.id] = M; r.bsprint = r.stamina > .3
	if time > M[1] or M[2] == null:
		var bored: bool = time - r.seen.get("last", 0.0) > Tune.BOT_BORED; var h := -1; var hd := 16.0
		if bored: for k in bones.holes.size(): var d := bones.holes[k].distance_to(r.pos); if d < hd and not gone(k) and lid_on(k) == null: hd = d; h = k
		if h >= 0 and rng.randf() < .6: M = ["hole", time + 8.0, bones.holes[h]]
		else:
			var at := bones.rooms[rng.randi() % 9] + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)); if _out(at) > -2.0: at = at.limit_length(bones.next - 3.0)
			var c := _open_cell(at); M = ["roam", time + 9.0, Vector3(c.x, 0, c.y)]
		_mind[r.id] = M
	if go(r, M[2], .45 if M[0] == "look" else 1.0):
		if M[0] == "hole" and hole_for(r) >= 0: r.bleap = true; r.seen["last"] = time
		else: _mind[r.id] = ["", 0.0, null]

func _swings(r: Runner) -> void:
	var M: Array = _mind.get(r.id, ["", 0.0, null]); var i := r.input
	if M[0] != "chase": i.use = false; return
	var o := runners[M[2]]; if o.side == 1 or not o.st in [S.RUN, S.HELD]: return
	var to := Vector2(o.pos.x - r.pos.x, r.pos.z - o.pos.z); var lead := to + Vector2(o.vel.x, -o.vel.z) * .16; var d := lead.length(); var face := Vector2(-sin(r.yaw), cos(r.yaw)).dot(lead.normalized())
	if coil.has(r.id):
		i.move = lead.normalized(); i.use = coil[r.id] < lerpf(.18, .5, r.skill) or face < .97 and coil[r.id] < .9 or o.safe > 0 and coil[r.id] < 1.6
	elif d < 3.9 and face > .90 and can_trick(r) and o.safe < .4 and sees(r, o) and rng.randf() < DT * lerpf(3.0, 9.0, r.skill): i.roll = true; i.use = true

## Underground it only knows the holes; it takes one nearer to where it last saw something, or any.
func _picks(r: Runner) -> void:
	var u: Array = under[r.id]; r.input.move = Vector2.ZERO; if u[2] == 2 and u[3] < Tune.LID_BREAKS - .2 and rng.randf() < DT * .15: r.input.leap = true
	if u[2] != 0 or u[3] > Tune.HOLE_CHOOSE - .5: return
	var b := int(u[1]); var bs := -1e9
	for k in bones.holes.size():
		if k == u[0] or gone(k): continue
		var v := rng.randf() * 20.0 + minf(bones.holes[k].distance_to(bones.holes[u[0]]), 25.0) * .4; if v > bs: bs = v; b = k
	u[1] = b; r.input.leap = true

func film() -> Variant: return [runners.map(func(r): return r.side), bones.hold, bones.next, lids.map(func(l): return l.u)]
func show_film(a: Variant) -> void: if a != null: for i in runners.size(): runners[i].side = a[0][i]

## Scenes to look at, for tests: called every tick with what to set up.
func show(what: String, r: Runner) -> void:
	if time < .5 or r.seen.has("shown") and what != "hold": return
	var P := bones.rooms[1] + Vector3(0, 0, 7.5); P.y = course.height(P.x, P.z); r.seen["shown"] = true
	match what:
		"snake", "strike", "hole":
			r.side = 1; r.bot = false; r.stun = 0.0; r.pos = P + Vector3(0, 0, 3) if what != "hole" else bones.holes[7]; r.prev = r.pos; r.yaw = 0.0; var n := 0
			for o in living(): o.bot = false; o.pos = P + Vector3(n * 1.4 - 2.8, 0, -n * 1.3); o.pos.y = course.height(o.pos.x, o.pos.z); o.prev = o.pos; o.input.move = Vector2.from_angle(n * 2.0) * minf(n * .25, 1.0); o.input.sprint = n > 3; n += 1
			if what == "strike": r.input.roll = true; r.input.use = true
			if what == "hole": under[r.id] = [7, 2, 0, Tune.HOLE_CHOOSE, 0.0]
		"held", "pile", "hold":
			r.side = 0; r.bot = false; r.novice = false; if r.st != S.RUN: return
			r.pos = P; r.prev = P; var k := 0
			for o in runners:
				if o == r or k >= (2 if what == "pile" else 1): continue
				o.side = 1; o.bot = false; o.stun = 0.0; o.pos = P + (Vector3(0, 0, 1.1) if k == 0 else Vector3(-1.1, 0, -.4)); o.prev = o.pos; k += 1; grip.erase(o.id)
				if r.st == S.HELD: _joins(o, r)
				else: _grab(preds[o.id], r)
		"nine":
			for o in runners:
				if o == r: continue
				o.bot = false; o.side = 1 if o.id < 9 else 0; if o.id == 9: o.pos = bones.rooms[8]; o.prev = o.pos; continue
				o.stun = 0.0; o.pos = P + Vector3(-3.0 + (o.id % 5) * 1.4, 0, -4.0 - (o.id / 5) * 2.0); o.pos.y = course.height(o.pos.x, o.pos.z); o.prev = o.pos; o.yaw = PI; o.input.move = Vector2.from_angle(-PI / 2 + .3 * sin(o.id)) * .15
			r.pos = P; r.prev = P; r.side = 0; r.bot = false
		"dusk": time = limit * .45
		"late": time = limit - 63.0
		"end", "caves": time = limit - (8.0 if what == "end" else 46.0); ring = 2 if what == "end" else 0; for o in runners: o.bot = false; o.stun = 0.0; o.pos = Vector3(cos(o.id * .7) * 7.5, 0, sin(o.id * .7) * 7.5); o.pos.y = course.height(o.pos.x, o.pos.z); o.prev = o.pos
