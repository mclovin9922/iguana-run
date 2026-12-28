class_name ResortSim extends ArenaSim
## Steal and return. Carry food home to your own burrow, past boots, the cat, the
## sprinklers, the cleaning cart and the hawks. One life; whoever has most at the end wins.

class Food:
	var id := 0
	var kind := 0           # a row of Tune.RESORT_FOOD
	var worth := 0.0        # points it adds to a stash
	var yaw := 0.0
	var den := -1           # whose stash it lies in
	var deep := false       # at the bottom of it, half in the sand
	var from := Vector3.ZERO     # where it was let go of, for the moment it takes to settle
	var set_t := -9.0
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var by := -1            # who has it
	var plate := -1         # where it belongs, or -1 once it has been taken
	var away := 0.0         # nobody can pick it up for this long
	var out := true
	# Something two have to shift
	var hold: Array[int] = []     # who has hold of it; which end or side each is at follows from the order
	var vel := Vector3.ZERO
	var pyaw := 0.0
	var below := -1         # going down this burrow
	var left := 0           # slices still on it
	var look := 0           # which cake, which fruit
	func r() -> float: return Tune.RESORT_FOOD_ROOM[kind] * .5
	func big() -> bool: return kind >= 3
## What goes on in one burrow.
class Den:
	var id := 0
	var team := -1
	var hole: Burrow
	var stash: Array[Food] = []
	var lid: Food = null    # what has been pushed over the mouth
	var lid_t := 0.0        # for how long
	var eaten := 0.0        # 0 to 1
	var heave := 0.0        # 0 to 1, on its way off
	var gone := -1
	var clear_at := 0.0     # it cannot be blocked again before this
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
	var seat := -1          # a guest, and which lounger is theirs; staff have none
	var up := 0.0           # 0 lying down, 1 on their feet
	var broom := 0.0        # seconds until it has landed and been lifted again
	var hit := Vector3.ZERO
	var next := 0.0
	func mid() -> Vector3: return (pos[0] + pos[1]) * .5
	func pace() -> float: return Tune.STAMPEDE_STEP if seat >= 0 else Tune.RESORT_STEP_SECONDS
class Cart:
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var at := 0.0
	const HALF := Vector2(1.7, 2.6)

var resort: ResortGround:
	get: return course as ResortGround
var dens: Array[Den] = []
var empty := {}                 # plate: seconds until it is filled again
var full := PackedFloat32Array()     # each burrow, 0 to 1, for replays
var places := []                # team: which burrow is theirs
var after := {}                 # runner id: until it is back
var load_ := {}                 # runner id: the Food it has
var had := {}                   # runner id: it was carrying when it was caught
var foods: Array[Food] = []
var hauls := {}                 # runner id: the heavy thing it has hold of
var clamps := {}                # runner id: whom it has by the neck
var jaws := {}                  # and the other way about
var held_t := {}
var rest := {}                  # runner id: no clamping on before then
var spared := {}                # runner id: nor on to this one
var digs := {}                  # runner id: seconds into digging something out of a stash
var took := {}                  # runner id: how many it has stolen
var nib := {}                   # runner id: seconds into a bite of cake
var bots := ResortBots.new(self)
var guests: Array[Guest] = []
var alarm := 0.0
var upset := 0                  # 0 calm, 1 wary, 2 chaos
var feast: Food = null
var cart := Cart.new()
var plan := {}                  # runner id: what this bot is after
var hide := {}                  # runner id: [where, until when]
var refuges: Array[Vector3] = []

func _seat(humans: int) -> void:
	goal = ResortGoal.new(); limit = Tune.RESORT_SECONDS; mortal = false; var c := resort; places = range(c.dens.size()); for i in range(places.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: int = places[i]; places[i] = places[j]; places[j] = t
	seat(c.dens.size() * Tune.RESORT_TEAM_SIZE, humans, func(i): return _start(i))
	for i in c.dens.size(): var d := Den.new(); d.id = i; d.hole = c.dens[i]; d.team = places.find(i); dens.append(d); full.append(0.0)
	for r in runners: r.below = _den(r).id; r.pos = _start(r.id)[0]; r.prev = r.pos
	for i in c.plates.size(): _serve(i)
	lay_ways(ResortGround.HALF)
	for l in c.loungers: refuges.append(l[0])
	for t in c.chairs: refuges.append(t[0])

# --- Teams ------------------------------------------------------------------------
func team(r: Runner) -> int: return r.id / Tune.RESORT_TEAM_SIZE
func teams() -> int: return runners.size() / Tune.RESORT_TEAM_SIZE
func mates(r: Runner) -> Array[Runner]: return runners.filter(func(o): return o != r and team(o) == team(r))
func _den(r: Runner) -> Den: return dens[places[team(r)]]
func home(r: Runner) -> Vector3: return _den(r).hole.mouth
func stash(t: int) -> float:
	var v := 0.0; for f in dens[places[t]].stash: v += f.worth
	return v
## The team out in front, or -1 while nobody is.
func ahead() -> int:
	var b := -1; var bs := 0.0
	for t in teams(): if stash(t) > bs: bs = stash(t); b = t
	return b
func _start(id: int) -> Array:
	var b := resort.dens[places[id / Tune.RESORT_TEAM_SIZE]]; var k := id % Tune.RESORT_TEAM_SIZE; return [b.at(Burrow.LENGTH + .7 + .5 * k, (k - .5) * 1.7), dir_yaw(-b.dir.x, -b.dir.z)]

func _spawn() -> void:
	for i in Tune.RESORT_HAWKS:
		var h := _pred(K.HAWK); h.phase = rng.randf() * TAU; h.face = 1.0 if i % 2 else -1.0; h.t = 9.0 + i * 3.0; _ring(h, 0.0); h.pos = _on_ring(h); h.prev = h.pos
	var q := _pred(K.CAT); q.pos = resort.cat_spots[0]; q.prev = q.pos; q.home = q.pos; q.aim = resort.cat_spots[2]; q.t = 2.0
	for i in Tune.RESORT_GUESTS:
		var g := Guest.new(); g.way = resort.walks[i % resort.walks.size()]; g.at = _length(g.way) * .37 * i; g.t = Tune.RESORT_STEP_SECONDS * (.3 + .3 * i)
		for k in 2: var a := _along(g.way, g.at - (1 - k) * Tune.RESORT_STEP_LENGTH); g.pos[k] = _foot(a, k); g.yaw[k] = a.z
		g.from = g.pos[0]; g.fyaw = g.yaw[0]; g.at += Tune.RESORT_STEP_LENGTH; var a := _along(g.way, g.at); g.to = _foot(a, 0); g.tyaw = a.z; guests.append(g)
	for i in mini(Tune.RESORT_LOUNGERS, resort.seats.size()):
		var g := Guest.new(); g.way = resort.panic; g.seat = i; g.to = resort.seat_at(i); g.pos = [g.to, g.to]; guests.append(g)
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
func film() -> Variant: return [foods.map(func(f): return [f.out, f.by, f.pos, f.prev, f.plate, f.kind, f.yaw, f.set_t, f.pyaw, f.left, f.look]), guests.map(func(g): return [g.at, g.foot, g.t, g.to, g.tyaw, g.seat, g.up, g.broom, g.hit]), [cart.pos, cart.prev, cart.yaw, cart.pyaw], full.duplicate(), upset]
func show_film(a: Variant) -> void:
	if a == null: return
	for i in range(a[0].size(), foods.size()): foods[i].out = false
	while foods.size() < a[0].size(): var f := Food.new(); f.id = foods.size(); foods.append(f)
	while guests.size() < a[1].size(): var g := Guest.new(); g.way = resort.walks[guests.size()] if guests.size() < resort.walks.size() else resort.panic; guests.append(g)
	for i in foods.size(): var f := foods[i]; f.out = a[0][i][0]; f.by = a[0][i][1]; f.pos = a[0][i][2]; f.prev = a[0][i][3]; f.plate = a[0][i][4]; f.kind = a[0][i][5]; f.yaw = a[0][i][6]; f.set_t = a[0][i][7]; f.pyaw = a[0][i][8]; f.left = a[0][i][9]; f.look = a[0][i][10]
	for i in guests.size(): var g := guests[i]; g.at = a[1][i][0]; g.foot = a[1][i][1]; g.t = a[1][i][2]; g.to = a[1][i][3]; g.tyaw = a[1][i][4]; g.seat = a[1][i][5]; g.up = a[1][i][6]; g.broom = a[1][i][7]; g.hit = a[1][i][8]
	cart.pos = a[2][0]; cart.prev = a[2][1]; cart.yaw = a[2][2]; cart.pyaw = a[2][3]; full = a[3]; upset = a[4]

func _ring(q: Pred, _p: float) -> void: var x := rng.randf_range(-44, 44); var p := rng.randf_range(-44, 46); q.home = Vector3(x, course.height(x, -p), -p)
func _pressure() -> float:                   # a fixed number at once, however many are left
	if upset == 0: return -9.0                   # they keep off until something is going on
	return (1.0 if upset == 2 else Tune.HAWKS_WHEN_WARY) * clampf((Tune.RESORT_HAWKS_AT_ONCE - .3) / maxf(alive * Tune.HAWKS_AT_ONCE, .01), 0.0, 40.0)
func _done() -> bool: return range(teams()).any(func(t): return stash(t) >= Tune.RESORT_STASH_FULL)

# --- Food -----------------------------------------------------------------------
func carrying(r: Runner) -> bool: return load_.has(r.id)
func meal(r: Runner) -> int: return 1 + (Tune.RESORT_CARRIER_BONUS if had.get(r.id, false) else 0)

## Something to eat, new to the world.
func _make(kind: int, at: Vector3, plate := -1) -> Food:
	var f: Food = null; for o in foods: if not o.out: f = o; break
	if f == null: f = Food.new(); f.id = foods.size(); foods.append(f)
	f.kind = kind; f.worth = Tune.RESORT_FOOD[kind][1]; f.pos = at; f.prev = at; f.plate = plate; f.by = -1; f.den = -1; f.deep = false; f.away = 0.0; f.out = true; f.yaw = f.id * 1.7; f.pyaw = f.yaw; f.set_t = -9.0; f.hold.clear(); f.vel = Vector3.ZERO; f.below = -1; f.left = Tune.CAKE_SLICES; f.look = f.id; return f
func _serve(i: int) -> void: empty.erase(i); var p: Array = resort.plates[i]; var f := _make(p[1], p[0], i); if time > 0: ev("served", f.pos, -1, f.kind)
## Off its plate: another will come.
func _taken(f: Food) -> void: if f.plate >= 0: empty[f.plate] = Tune.CAKE_BACK if f.big() else Tune.RESORT_FOOD_BACK; f.plate = -1
func _picks(r: Runner, f: Food) -> void: _taken(f); f.by = r.id; load_[r.id] = f; ev("pickup", f.pos, r.id, f.kind)

func _arrive(r: Runner) -> void:
	var f: Food = load_.get(r.id); r.slow = Tune.RESORT_FOOD[f.kind][2] if f else 1.0; var bit := false
	if r.st == S.RUN or r.st == S.SWIM:
		for o in foods:
			if not o.out or o.by >= 0 or o.den >= 0: continue
			var d := Vector2(r.pos.x - o.pos.x, r.pos.z - o.pos.z); if absf(d.x) > 5.0 or absf(d.y) > 5.0 or absf(o.pos.y - r.pos.y) > 1.6: continue
			var l := d.length()
			if o.kind >= 4:                             # solid, and there is always a slice for whoever leans on it
				var edge := o.r() + .38
				if l < edge and r.below < 0: d = d / (l + .001) * edge; r.pos.x = o.pos.x + d.x; r.pos.z = o.pos.z + d.y; l = edge
				if f == null and not dens.any(func(q): return q.lid == o) and not hauls.has(r.id) and l < edge + .35 and r.stun <= 0 and r.bury <= 0 and o.left > 0 and r.below < 0 and (o != feast or o.set_t >= 0):
					bit = true; nib[r.id] = nib.get(r.id, 0.0) + DT
					if nib[r.id] >= Tune.CAKE_BITE_SECONDS: _slice(r, o); return
			elif not o.big() and f == null and not clamps.has(r.id) and l < 1.1 and o.away <= 0 and absf(o.pos.y - r.pos.y) < 1.2 and r.st == S.RUN and r.stun <= 0 and r.bury <= 0 and not hauls.has(r.id): _picks(r, o); return
	if not bit: nib.erase(r.id)
func _slice(r: Runner, o: Food) -> void:
	nib.erase(r.id); o.left -= 1; var f := _make(2, r.pos); f.look = o.look; if o.kind == 5: f.worth = Tune.FEAST_SLICE
	_picks(r, f); ev("bite", o.pos.lerp(r.pos, .6) + Vector3(0, .4, 0), r.id, o.kind)
	if o.left <= 0: _gone(o)
func _gone(f: Food) -> void:
	for id in f.hold.duplicate(): _drops(runners[id])
	_taken(f); f.out = false; f.by = -1; f.den = -1

# --- Two to carry -----------------------------------------------------------------
func hauling(r: Runner) -> Food: return hauls.get(r.id)
## The heavy thing in reach of this one, if it may take hold.
func heavy_for(r: Runner) -> Food:
	if r.st != S.RUN or carrying(r) or r.stun > 0 or r.bury > 0 or r.below >= 0: return null
	for f in foods:
		if not f.out or f.den >= 0 or f.kind < 3 or f.kind > 4 or dens.any(func(d): return d.lid == f) or f.hold.size() >= 2 or f.hold.any(func(id): return team(runners[id]) != team(r)): continue
		if Vector2(f.pos.x - r.pos.x, f.pos.z - r.pos.z).length() < f.r() + Tune.HAUL_REACH and absf(f.pos.y - r.pos.y) < 1.4: return f
	return null
func _grips(r: Runner, f: Food) -> void: f.hold.append(r.id); hauls[r.id] = f; r.bury = 0.0; r.leap = 0.0; ev("grip", f.pos, r.id, f.kind)
func _drops(r: Runner) -> void:
	var f: Food = hauls.get(r.id); if f == null: return
	hauls.erase(r.id); f.hold.erase(r.id); r.slow = 1.0; ev("ungrip", f.pos, r.id, f.kind)
	if f.below >= 0: r.below = f.below if resort.dens[f.below].local(r.pos).x > 0 else -1

## Where the one at this place in the order stands: at the ends of a lobster, behind a cake.
func _handle(f: Food, k: int) -> Vector3:
	if f.below >= 0: var b := resort.dens[f.below]; var s := b.local(f.pos).x + (1.55 if k == 0 else -1.55); return b.at(s)
	var fw := Vector3(-sin(f.yaw), 0, -cos(f.yaw)); var o := fw * (1.55 if k == 0 else -1.55) if f.kind == 3 else -fw.rotated(Vector3.UP, .62 if k == 0 else -.62) * (f.r() + .62)
	return f.pos + o
func _heave(r: Runner) -> void:
	_mends(r); r.bury = 0.0; r.leap = 0.0; r.vel = Vector3.ZERO; _tires(r, 0.0, false); r.noise = Tune.NOISE_RUN if hauls[r.id].vel.length() > .5 else Tune.NOISE_WALK
	if r.input.roll or r.input.leap or r.stun > .3: _drops(r)

func _shift(f: Food) -> void:
	for id in f.hold.duplicate(): if runners[id].st != S.RUN: _drops(runners[id])
	if f.hold.is_empty(): f.vel = Vector3.ZERO; if f.below < 0: return
	var mv := Vector2.ZERO; for id in f.hold: mv += runners[id].input.move.limit_length(1.0)
	var able := f.hold.size() >= 2; mv = mv / maxf(f.hold.size(), 1) if able else Vector2.ZERO
	var want: Vector3 = Vector3(mv.x, 0, -mv.y) * Tune.RUN_SPEED * Tune.RESORT_FOOD[f.kind][2]; f.vel = f.vel.lerp(want, 1.0 - exp(-DT * 4.0)); f.vel.y = 0
	if able and f.vel.length() > .4: _taken(f)
	if f.below >= 0: _lower(f); return
	if f.vel.length() > .05:
		var to := f.pos + f.vel * DT; to = course.fence(course.shove(to, f.r() * .8))
		for o in foods: if o != f and o.out and o.kind >= 4 and o.den < 0: var d := to - o.pos; d.y = 0; var gap := f.r() + o.r() + .1; if d.length() < gap: to = o.pos + d.normalized() * gap + Vector3(0, to.y - o.pos.y, 0)
		if not course.pooled(to.x, -to.z): f.pos = to; f.pos.y = lerpf(f.pos.y, floor_under(f.pos), .4)
		else: f.vel = Vector3.ZERO
		if f.vel.length() > .5: var y := dir_yaw(f.vel.x, f.vel.z); f.yaw = lerp_angle(f.yaw, y, 1.0 - exp(-DT * 2.6))
	if f.kind == 3:                                    # lined up with a hole and going that way: down it goes
		for d in dens:
			var q := d.hole.local(f.pos); if q.x > -2.6 and q.x < 1.2 and absf(q.y) < 1.1 and f.vel.dot(d.hole.dir) > .6 and _may_enter(d): f.below = d.id; f.vel = Vector3.ZERO; break
	elif f.kind == 4 and able:
		for d in dens: var q := d.hole.local(f.pos); if Vector2(q.x + .3, q.y).length() < 1.7 and f.vel.dot(d.hole.at(.4) - f.pos) > 0 and may_block(d): _block(d, f); return
	for k in f.hold.size():
		var r := runners[f.hold[k]]; var h := course.fence(course.shove(_handle(f, k), .2)); r.pos = r.pos.lerp(Vector3(h.x, floor_under(h), h.z), .35); r.vel = f.vel; r.yaw = lerp_angle(r.yaw, f.yaw if f.vel.length() > .4 else dir_yaw(f.pos.x - r.pos.x, f.pos.z - r.pos.z), .2)
## On its way through a tunnel, lengthwise.
func _lower(f: Food) -> void:
	var d := dens[f.below]; var b := d.hole; var q := b.local(f.pos); var v := f.vel.dot(b.dir); var ahead_ := signf(v)
	for o in runners: if o.st == S.RUN and o.below == d.id and not f.hold.has(o.id) and (b.local(o.pos).x - q.x) * ahead_ > 0 and absf(b.local(o.pos).x - q.x) < 2.6 and q.x < Burrow.LENGTH - 1.0 and not _aside(o, b): v = 0
	if f.hold.is_empty(): v = 0
	q.x += v * DT; q.y = lerpf(q.y, 0.0, .2); f.yaw = lerp_angle(f.yaw, dir_yaw(b.dir.x, b.dir.z), .25); f.pos = b.at(q.x, q.y); f.vel = b.dir * v
	for k in f.hold.size(): var r := runners[f.hold[k]]; var h := _handle(f, k); r.pos = r.pos.lerp(h, .35); r.vel = f.vel; r.yaw = lerp_angle(r.yaw, f.yaw, .25); var s := b.local(r.pos).x; r.below = d.id if s > 0 else -1; if s > 0: r.pos.y = b.floor_at(s)
	if q.x < -2.7: f.below = -1; for id in f.hold: runners[id].below = -1
	elif q.x > Burrow.LENGTH - .9:
		var own := f.hold.filter(func(id): return team(runners[id]) == d.team); if own.is_empty(): f.pos = b.at(Burrow.LENGTH - .9); return
		var r := runners[own[0]]; for id in f.hold.duplicate(): _drops(runners[id]); runners[id].below = d.id
		f.below = -1; load_[r.id] = f; _place(r, d)
func _aside(o: Runner, b: Burrow) -> bool: return b.local(o.pos).x > Burrow.LENGTH - .3
func _may_enter(d: Den) -> bool: return d.lid == null

# --- Something over the hole ----------------------------------------------------------
func may_block(d: Den) -> bool: return d.lid == null and time >= d.clear_at and foods.all(func(f): return f.below != d.id)
func _block(d: Den, f: Food) -> void:
	for id in f.hold.duplicate(): _drops(runners[id])
	_taken(f); d.lid = f; d.lid_t = 0.0; d.eaten = 1.0 - float(f.left) / Tune.CAKE_SLICES; d.heave = 0.0; f.vel = Vector3.ZERO; f.pos = d.hole.at(.45); f.pos.y = d.hole.mouth.y + .02
	for r in runners: if r.below == d.id and d.hole.local(r.pos).x < 2.2: r.pos = d.hole.at(2.2)      # nobody is under it
	ev("block", f.pos, -1, d.id)
## In reach of what is over this hole, from above or from below.
func at_lid(r: Runner) -> Den:
	if r.st != S.RUN or r.stun > 0 or r.st == S.HELD: return null
	for d in dens:
		if d.lid == null: continue
		if r.below == d.id: if d.hole.local(r.pos).x < 2.9: return d
		if r.below < 0 and Vector2(r.pos.x - d.lid.pos.x, r.pos.z - d.lid.pos.z).length() < d.lid.r() + .38 + Tune.BLOCK_REACH: return d
	return null
func _lids() -> void:
	var on := {}
	for r in runners: var d: Den = at_lid(r); if d and not hauls.has(r.id): on.get_or_add(d.id, []).append(r)
	for d in dens:
		if d.lid == null: continue
		d.lid_t += DT; var L: Array = on.get(d.id, []); var push := L.filter(func(r): return r.input.use); var eat := L.filter(func(r): return not r.input.use and r.vel.length() < 2.5)
		d.heave = minf(1.0, d.heave + DT / Tune.BLOCK_PUSHED_IN) if push.size() >= 2 else maxf(0.0, d.heave - DT * 2.0)
		d.eaten += eat.size() * DT / Tune.BLOCK_EATEN_IN
		var left := ceili((1.0 - d.eaten) * Tune.CAKE_SLICES - .001); if left < d.lid.left: d.lid.left = maxi(left, 0); ev("bite", d.lid.pos + Vector3(0, .5, 0), eat[0].id if eat else -1, 4)
		if d.lid.left <= 0 or d.eaten >= 1.0: _unblock(d); _gone(foods[d.gone]); ev("cleared", d.hole.mouth, -1, d.id)
		elif d.lid_t >= Tune.BLOCK_SECONDS: _unblock(d); _gone(foods[d.gone]); ev("collapse", d.hole.mouth, -1, d.id)
		elif d.heave >= 1.0:
			var f := d.lid; _unblock(d); f.pos = d.hole.at(-2.9); f.pos.y = floor_under(f.pos); f.prev = f.pos.lerp(d.hole.at(.45), .8); ev("cleared", d.hole.mouth, push[0].id, d.id)
func _unblock(d: Den) -> void: d.gone = d.lid.id; d.lid = null; d.clear_at = time + Tune.BLOCK_AGAIN_AFTER

# --- Thieves ------------------------------------------------------------------------
## What this one could dig out of the pile in front of it.
func loot_for(r: Runner) -> Food:
	if r.st != S.RUN or r.below < 0 or carrying(r) or hauls.has(r.id) or dens[r.below].team == team(r): return null
	var b: Food = null; var bd := Tune.STEAL_REACH
	for f in dens[r.below].stash: if not f.deep and Tune.RESORT_FOOD[f.kind][3] < 2: var d := Vector2(f.pos.x - r.pos.x, f.pos.z - r.pos.z).length() - f.worth * .12; if d < bd: bd = d; b = f
	return b
func _steals(r: Runner) -> void:
	var f := loot_for(r) if r.input.dig and r.stun <= 0 else null
	if f == null: digs.erase(r.id); return
	var d := dens[r.below]; var t: float = digs.get(r.id, 0.0); r.vel = Vector3.ZERO; r.yaw = lerp_angle(r.yaw, dir_yaw(f.pos.x - r.pos.x, f.pos.z - r.pos.z), .2)
	if int(t / .4) != int((t + DT) / .4) or t == 0.0: ev("theft", f.pos, r.id, d.id)
	digs[r.id] = t + DT
	if digs[r.id] < Tune.STEAL_SECONDS: return
	digs.erase(r.id); if ahead() != d.team: f.worth *= Tune.STOLEN_WORTH
	d.stash.erase(f); f.den = -1; f.set_t = -9.0; f.by = r.id; load_[r.id] = f; _settle(d); full[d.id] = clampf(stash(d.team) / Tune.RESORT_STASH_FULL, 0, 1); took[r.id] = took.get(r.id, 0) + 1; ev("stolen", f.pos, r.id, d.id)
## With something gone from under it, the heap slides down.
func _settle(d: Den) -> void:
	var y0 := d.hole.floor_at(9.0)
	for f in d.stash:
		if f.deep: continue
		var y := 0.0; for o in d.stash: if o != f and o.pos.y < f.pos.y - .01: var l := Vector2(o.pos.x - f.pos.x, o.pos.z - f.pos.z).length() / ((f.r() + o.r()) * .92); if l < 1.0: y = maxf(y, o.pos.y - y0 + Tune.RESORT_FOOD_TALL[o.kind] * (1.0 - .35 * l * l))
		f.pos.y = minf(f.pos.y, y0 + y)

## What the third button would do right now: "" for nothing.
func _act(r: Runner) -> String:
	if hauls.has(r.id): return "drop"
	if at_lid(r) or heavy_for(r): return "grip"
	if clamps.has(r.id): return "clamp"
	if mate_in_jaws(r): return "bite"
	if foe_for(r) and worry(r) == null: return "clamp"
	return "roll" if r.below < 0 and not carrying(r) and super.can_trick(r) else ""
func trick_of(r: Runner) -> String: return {"drop": "drop", "roll": "roll"}.get(_act(r), "grip")
func can_trick(r: Runner) -> bool: return _act(r) != ""
func _trick(r: Runner) -> void:
	match _act(r):
		"grip": var f := heavy_for(r); if f and at_lid(r) == null: _grips(r, f)
		"bite": var a := mate_in_jaws(r); ev("bitten", a.pos, r.id, a.id); _unclamp(a, a)
		"roll": super(r)

# --- Clamp and drag -------------------------------------------------------------------
## Who this one could sink its teeth into: an enemy, close, and more or less in front.
func foe_for(r: Runner) -> Runner:
	if r.st != S.RUN or r.stun > 0 or r.bury > 0 or carrying(r) or hauls.has(r.id) or jaws.has(r.id) or r.stamina < .15 or rest.get(r.id, 0.0) > time or r.roll_t > 0: return null
	var b: Runner = null; var bd := Tune.DRAG_REACH
	for o in runners:
		if o.st != S.RUN or team(o) == team(r) or o.below != r.below or o.safe > .4 or jaws.has(o.id) or clamps.has(o.id) or spared.get(o.id, 0.0) > time or absf(o.pos.y - r.pos.y) > .8: continue
		var d := Vector3(o.pos.x - r.pos.x, 0, o.pos.z - r.pos.z); var l := d.length(); if l < bd and (l < .8 or absf(wrapf(dir_yaw(d.x, d.z) - r.yaw, -PI, PI)) < 1.2): bd = l; b = o
	return b
## Whoever has my partner, if I am near enough to bite.
func mate_in_jaws(r: Runner) -> Runner:
	if r.st != S.RUN or r.stun > 0: return null
	for m in mates(r): if jaws.has(m.id): var a := runners[jaws[m.id]]; if a.below == r.below and minf(a.pos.distance_to(r.pos), m.pos.distance_to(r.pos)) < Tune.DRAG_REACH + .3: return a
	return null
func _clamp(r: Runner, o: Runner) -> void:
	_drops(o); clamps[r.id] = o.id; jaws[o.id] = r.id; held_t[r.id] = 0.0; o.bury = 0.0; o.leap = 0.0; ev("clamp", o.pos, r.id, o.id)
## It is over. `loser` lets go of what it had and sees stars; nobody loses if time just ran out.
func _unclamp(a: Runner, loser: Runner = null) -> void:
	var v := runners[clamps[a.id]]; clamps.erase(a.id); jaws.erase(v.id); held_t.erase(a.id); rest[a.id] = time + Tune.DRAG_REST; spared[v.id] = time + Tune.DRAG_IMMUNE; a.slow = 1.0; ev("unclamp", v.pos, a.id, v.id)
	if loser: loser.stun = maxf(loser.stun, Tune.DRAG_LOSER_DAZED); _let_go(loser)
func _drags() -> void:
	for id in clamps.keys():
		var a := runners[id]; var v := runners[clamps[id]]; held_t[id] += DT
		if a.st != S.RUN or v.st != S.RUN or a.stun > 0 or a.roll_t > 0 or v.rolled_by or not a.input.use or held_t[id] > Tune.DRAG_SECONDS: _unclamp(a); continue
		var pull := Vector3(v.input.move.x, 0, -v.input.move.y); var mine := Vector3(a.input.move.x, 0, -a.input.move.y); var fight := pull.length() > .3 and pull.dot(mine) < .2
		a.stamina = maxf(0.0, a.stamina - DT * (Tune.DRAG_TIRES + (Tune.DRAG_FIGHT if fight else 0.0))); v.stamina = maxf(0.0, v.stamina - DT * (Tune.DRAG_TIRES * (Tune.DRAG_TIRES_LOADED if carrying(v) else 1.0) + (Tune.DRAG_FIGHT * .5 if fight else 0.0)))
		if v.stamina <= 0: v.winded = true; _unclamp(a, v); continue
		if a.stamina <= 0: a.winded = true; _unclamp(a, a); continue
		var fw := Vector3(-sin(a.yaw), 0, -cos(a.yaw)); var to := a.pos + fw * 1.0; v.vel = a.vel; v.yaw = lerp_angle(v.yaw, a.yaw + 1.15 + .3 * sin(time * 24.0), .4)
		var under: Den = null
		for d in dens: if a.below == d.id or v.below == d.id or d.hole.over(to, 0.0) and to.y - d.hole.mouth.y < .6: under = d
		if under:
			var q := under.hole.local(to)
			if q.x >= 0.0 and (under.lid == null or a.below == under.id):
				if under.lid: q.x = maxf(q.x, 2.1)
				if q.x > Burrow.LENGTH: q.x = minf(q.x, Burrow.PILE - .1)
				q = Burrow.hold(q, .30); v.below = under.id; v.pos = v.pos.lerp(under.hole.at(q.x, q.y), .6); continue
		to = course.fence(course.shove(to, .2)); v.below = -1
		if course.pooled(to.x, -to.z): v.pos = to + Vector3(0, .1, 0); v.vel = fw * 5.0; _unclamp(a, v); v.stun = .3; continue      # in you go
		v.pos = v.pos.lerp(Vector3(to.x, floor_under(to), to.z), .6)
## In somebody's jaws, or with somebody in them.
func _struggles(r: Runner) -> void: _mends(r); r.noise = Tune.NOISE_RUN; r.bury = 0.0; r.leap = 0.0

func _let_go(r: Runner) -> void:
	var f: Food = load_.get(r.id); if f == null: return
	load_.erase(r.id); r.slow = 1.0; f.by = -1; f.away = .8
	if r.below >= 0: f.pos = r.pos                                  # stays where it falls, down there
	else: f.pos = course.shove(course.fence(r.pos), .5); f.pos.y = floor_under(f.pos)
	f.prev = f.pos; ev("spill", f.pos, r.id, f.kind)
	if r.below < 0 and course.pooled(f.pos.x, -f.pos.z): f.out = false      # that one is ruined
func _lost(r: Runner) -> void:
	if clamps.has(r.id): _unclamp(r)
	if jaws.has(r.id): _unclamp(runners[jaws[r.id]])
	_drops(r); after[r.id] = Tune.RESORT_BACK_AFTER; had[r.id] = had.get(r.id, false) or carrying(r); _let_go(r); r.below = -1

# --- Burrows ----------------------------------------------------------------------
func _move(r: Runner) -> void:
	if jaws.has(r.id) and r.st == S.RUN: _struggles(r); return
	if r.input.use and not clamps.has(r.id) and _act(r) == "clamp": _clamp(r, foe_for(r))
	var had_ := r.stamina; if clamps.has(r.id): r.slow = Tune.DRAG_SPEED
	_moves(r)
	if clamps.has(r.id): r.slow = Tune.DRAG_SPEED; r.stamina = minf(had_, r.stamina); r.bury = 0.0
func _moves(r: Runner) -> void:
	if hauls.has(r.id) and r.st == S.RUN: _heave(r)
	elif r.below >= 0 and r.st == S.RUN: _crawl(r)
	else:
		super._move(r)
		if r.st == S.RUN and r.leap <= 0:
			for d in dens: if d.hole.over(r.pos) and d.hole.local(r.pos).x < Burrow.TRENCH - .1 and r.pos.y - d.hole.mouth.y < .5 and _may_enter(d): r.below = d.id; r.bury = 0.0; ev("inside", r.pos, r.id, d.id); break

## Getting about down there. One lizard wide: partners squeeze past each other, enemies do not.
func _crawl(r: Runner) -> void:
	_mends(r); var d := dens[r.below]; var b := d.hole; var mv := r.input.move.limit_length(1.0); if r.stun > 0: mv = Vector2.ZERO
	r.bury = 0.0; r.leap = 0.0; r.peak = -99.0; r.breath = 1.0; r.noise = 0.0
	var fast := _tires(r, mv.length(), false); var top := (Tune.CRAWL_SPRINT if fast else Tune.CRAWL_SPEED) * r.slow; var q := b.local(r.pos); var w := Vector3(mv.x, 0, -mv.y)
	var v := Vector2(w.dot(b.dir), w.dot(b.right))
	if q.x < Burrow.LENGTH - .2:           # on rails, near enough: along it, whichever way you lean
		var k := v.length(); v = Vector2(signf(v.x) * k if absf(v.x) > .25 * k else 0.0, (_lane(r, q, b) - q.y) * 5.0)
	var was := q; var now := Vector2(r.vel.dot(b.dir), r.vel.dot(b.right)).lerp(v * top if q.x >= Burrow.LENGTH - .2 else Vector2(v.x * top, v.y), 1.0 - exp(-DT * 9.0)); q += now * DT
	for o in runners:
		if o == r or o.below != r.below or o.st != S.RUN: continue
		var p := b.local(o.pos); var gap := q - p; var tight := q.x < Burrow.LENGTH and p.x < Burrow.LENGTH + .5
		if team(o) == team(r) and tight or jaws.get(o.id, -1) == r.id: continue
		var l := gap.length(); if l > Tune.BODY: continue
		if tight:
			var s := 1.0 if gap.x >= 0 else -1.0; q.x = p.x + Tune.BODY * s; var back := Vector3(o.input.move.x, 0, -o.input.move.y).dot(b.dir) * s
			if v.x * s < -.3 and back < .3 and not clamps.has(o.id): p.x -= s * Tune.TUNNEL_SHOVES * DT; o.pos = b.at(maxf(p.x, 2.1) if d.lid else p.x, p.y); if p.x < 0.0: o.below = -1      # whoever is not shoving loses ground
			if o.bump <= 0: r.bump = .5; o.bump = .5; ev("bump", (r.pos + o.pos) * .5, r.id, o.id)
		else: q += gap / (l + .01) * (Tune.BODY - l) * .6
	if q.x > Burrow.LENGTH: q.x = minf(q.x, Burrow.PILE - .1)      # up to the stash, not through it
	if d.lid: q.x = maxf(q.x, 2.1)
	q = Burrow.hold(q, .30); now = (q - was) / DT; r.vel = b.dir * now.x + b.right * now.y
	if q.x < Burrow.LENGTH - .2:
		var a := dir_yaw(b.dir.x, b.dir.z); if absf(wrapf(r.yaw - a, -PI, PI)) > PI / 2: a += PI      # no room to turn: back out instead
		r.yaw = lerp_angle(r.yaw, a, 1.0 - exp(-DT * 12.0))
	elif v.length() > .1: var to := b.dir * v.x + b.right * v.y; r.yaw = lerp_angle(r.yaw, dir_yaw(to.x, to.z), 1.0 - exp(-DT * 10.0))
	r.pos = b.at(q.x, q.y); _arrive(r); _steals(r)
	if q.x < -.05: r.below = -1; r.safe = maxf(r.safe, .3); ev("outside", r.pos, r.id, d.id)
	elif q.x > Burrow.MIDDLE - .7 and team(r) == d.team and carrying(r): _place(r, d)

## Which side to keep to, so that partners going opposite ways both fit.
func _lane(r: Runner, q: Vector2, b: Burrow) -> float:
	for o in runners: if o != r and o.below == r.below and team(o) == team(r) and absf(b.local(o.pos).x - q.x) < 1.4: return .24 if r.id > o.id else -.24
	return 0.0

func safe_of(d: Den) -> float:
	var v := 0.0; for f in d.stash: v += f.worth if f.deep else 0.0
	return v

## Food comes to rest on the pile: on the sand while there is room, then on top.
func _place(r: Runner, d: Den) -> void:
	var f: Food = load_[r.id]; load_.erase(r.id); r.slow = 1.0; f.by = -1; f.den = d.id; f.from = f.pos; f.set_t = time; var b := d.hole; var R := f.r(); var best := Vector3.ZERO; var bs := 1e9
	for i in 9: for j in 11:
		var q := Vector2(Burrow.PILE + R + i * .24, (j - 5) * .42 + .11 * (i % 2)); if not Burrow.inside(q.x, q.y, R + .04): continue
		var y := 0.0
		for o in d.stash: var p := b.local(o.pos); var l := q.distance_to(p) / ((R + o.r()) * .92); if l < 1.0: y = maxf(y, o.pos.y - b.floor_at(9.0) + Tune.RESORT_FOOD_TALL[o.kind] * (1.0 - .35 * l * l))
		if y + Tune.RESORT_FOOD_TALL[f.kind] > Burrow.roof(q.x, q.y) - .1: y += 3.0
		var s := y * 3.0 - q.x * .25 + absf(q.y) * .06; if s < bs: bs = s; best = Vector3(q.x, y if y < 3.0 else y - 3.0, q.y)
	f.deep = best.y < .02 and safe_of(d) < Tune.STASH_SAFE * Tune.RESORT_STASH_FULL; f.pos = b.at(best.x, best.z) + Vector3(0, best.y - (Tune.RESORT_FOOD_TALL[f.kind] * .3 if f.deep else 0.0), 0); f.prev = f.pos; d.stash.append(f); full[d.id] = clampf(stash(d.team) / Tune.RESORT_STASH_FULL, 0, 1); ev("bank", f.pos, r.id, roundi(f.worth))

func _hazards() -> void:
	for k in after.keys():
		after[k] -= DT
		if after[k] <= 0: after.erase(k); had.erase(k); var a := _start(k); revive(runners[k], a[0], a[1]); runners[k].below = _den(runners[k]).id
	for f in foods:
		f.prev = f.pos; f.pyaw = f.yaw; f.away = maxf(0.0, f.away - DT)
		if f.out and (f.hold or f.below >= 0): _shift(f)
		if f.by >= 0:
			var r := runners[f.by]; f.pos = r.pos; f.yaw = r.yaw
			if r.st == S.HELD: had[r.id] = true; _let_go(r)
			elif r.stun > .3 and r.vel.length() > 3.0: _let_go(r)
	_lids(); _drags(); _alarms(); _feasts()
	for i in empty.keys(): empty[i] -= DT; if empty[i] <= 0: _serve(i)
	for g in guests: _walk(g)
	cart.prev = cart.pos; cart.pyaw = cart.yaw; if feast == null or cart.pos.distance_to(Vector3(0, 0, -19.5)) < 14.0 and cart.pos.z < -10.0: cart.at += Tune.RESORT_CART_SPEED * DT; _push_cart()      # parked to make way
	for r in runners:
		if not r.st in [S.RUN, S.SWIM, S.HELD] or r.safe > 1.4 or r.below >= 0: continue
		var d := Vector2(r.pos.x - cart.pos.x, cart.pos.z - r.pos.z).rotated(-cart.yaw)
		if absf(d.x) < Cart.HALF.x + .3 and absf(d.y) < Cart.HALF.y + .3 and r.pos.y < cart.pos.y + 1.5:
			if d.y > Cart.HALF.y - .7 and absf(d.x) < Cart.HALF.x: strike_dead(r, K.CART)      # under the front of it
			else: d.x = (Cart.HALF.x + .32) * signf(d.x); d = d.rotated(cart.yaw); r.pos.x = cart.pos.x + d.x; r.pos.z = cart.pos.z - d.y
		elif d.length() < 12.0 and time - r.warn[K.CART] > 4.0: r.warn[K.CART] = time; ev("rattle", cart.pos, r.id)
	for i in resort.sprinklers.size(): _spray(i)

func _push_cart() -> void: var a := _along(resort.cart_way, cart.at); cart.pos = Vector3(a.x, course.height(a.x, -a.y), -a.y); cart.yaw = a.z

# --- How upset everybody is ------------------------------------------------------------
func startle(v: float) -> void: if upset < 2: alarm = minf(1.0, alarm + v * 8.0 / runners.size() if v < .04 else alarm + v)
func _alarms() -> void:
	if tick % 3 == 0 and upset < 2:
		for r in runners:
			if r.st != S.RUN or r.hidden() or r.bury > .5 or r.noise < Tune.NOISE_WALK or _tucked(r.pos): continue
			for g in guests:
				if g.mid().distance_to(r.pos) < Tune.ALARM_SEEN_WITHIN * minf(r.noise, 1.0) and course.sight(g.mid() + Vector3(0, 8.0, 0), r.pos + Vector3(0, .3, 0)): startle(Tune.ALARM_SEEN * 3.0 * DT * (Tune.ALARM_LOADED if carrying(r) or hauls.has(r.id) else 1.0)); break
	alarm = maxf(0.0, alarm - DT * (Tune.ALARM_CHAOS_FADES if upset == 2 else Tune.ALARM_FADES)); var was := upset
	match upset:
		0: if alarm >= Tune.ALARM_WARY: upset = 1
		1: upset = 2 if alarm >= Tune.ALARM_CHAOS - .01 else 0 if alarm < Tune.ALARM_WARY_ENDS else 1
		2: if alarm < Tune.ALARM_CHAOS_ENDS: upset = 1
	if upset != was: ev("mood", Vector3(0, 6, -10), was, upset)
func _starts(e: Dictionary) -> void:
	match e.t:
		"spill": startle(Tune.ALARM_SPILL if resort.cave_at(e.pos) < 0 else 0.0)
		"clamp": startle(Tune.ALARM_FIGHT if resort.cave_at(e.pos) < 0 else 0.0)
		"block", "collapse", "broom": startle(Tune.ALARM_MESS)
		"death": startle(Tune.ALARM_BODY)
func ev(type: String, pos: Vector3, who := -1, extra := 0) -> void: super(type, pos, who, extra); _starts({t = type, pos = pos})

## Guests get up when there is chaos, run about, and lie down again once it is over.
func _panics(g: Guest) -> bool:
	if g.up < 1.0 and upset == 2 or g.up > 0.0 and g.up < 1.0 and g.next > 0:
		if g.up == 0.0: g.next = 1.0; g.at = _nearest(g.way, resort.seat_at(g.seat)); g.t = 0.0
		g.up = minf(1.0, g.up + DT / 1.1)
		if g.up >= 1.0:
			for k in 2: var a := _along(g.way, g.at - (1 - k) * Tune.RESORT_STEP_LENGTH); g.pos[k] = _foot(a, k); g.yaw[k] = a.z
			g.foot = 0; g.from = g.pos[0]; g.fyaw = g.yaw[0]; g.at += Tune.RESORT_STEP_LENGTH; var a := _along(g.way, g.at); g.to = _foot(a, 0); g.tyaw = a.z; g.t = 0.0
		return true
	if g.up >= 1.0 and upset < 2 and absf(fposmod(g.at - _nearest(g.way, resort.seat_at(g.seat)) + 20.0, _length(g.way)) - 20.0) < Tune.RESORT_STEP_LENGTH * .6: g.next = -1.0; g.up = .99
	if g.next < 0:
		g.up = maxf(0.0, g.up - DT / 1.4); if g.up <= 0: g.next = 0.0; g.to = resort.seat_at(g.seat); g.pos = [g.to, g.to]
		return true
	return g.up < 1.0
static func _nearest(w: PackedVector2Array, p: Vector3) -> float:
	var b := 0.0; var bd := 1e9; for i in int(_length(w) / 2.0): var d := _point(w, i * 2.0).distance_to(Vector2(p.x, -p.z)); if d < bd: bd = d; b = i * 2.0
	return b

## Staff lay about them with brooms. It stands still to do it, and the shadow comes first.
func _sweeps(g: Guest) -> bool:
	if g.broom > 0:
		var was := g.broom; g.broom = maxf(0.0, g.broom - DT)
		if was > .45 and g.broom <= .45:
			ev("broom", g.hit)
			for r in runners:
				var d := Vector3(r.pos.x - g.hit.x, 0, r.pos.z - g.hit.z); if r.st != S.RUN or r.below >= 0 or r.safe > 0 or d.length() > Tune.BROOM_REACH or absf(r.pos.y - g.hit.y) > 1.6 or _tucked(r.pos): continue
				var o := (r.pos - g.mid()); o.y = 0; _knock(r, (o.normalized() + d.normalized() * .4) * Tune.BROOM_FLINGS)
		return true
	if g.seat >= 0 or upset < 2 or g.next > time or g.t > 0.0: return false
	var b: Runner = null; var bd := Tune.BROOM_FROM
	for r in runners: var d := r.pos.distance_to(g.mid()); if r.st == S.RUN and r.below < 0 and not r.hidden() and not _tucked(r.pos) and d < bd: bd = d; b = r
	if b == null: return false
	g.hit = b.pos + b.vel * .35; g.hit.y = course.height(g.hit.x, g.hit.z); g.broom = Tune.BROOM_WARN + .45; g.next = time + Tune.BROOM_EVERY; ev("raise", g.hit, b.id); return true
func _knock(r: Runner, v: Vector3) -> void:
	if clamps.has(r.id): _unclamp(r)
	_drops(r); _let_go(r); r.vel = v + Vector3(0, 3.2, 0); r.pos.y += .1; r.stun = .8; r.drop = maxf(r.drop, .1); ev("flung", r.pos, r.id)

# --- The last minute --------------------------------------------------------------------
const FEAST_WAY := [Vector2(-60, 27), Vector2(-4, 27), Vector2(0, 19.5)]
func _feasts() -> void:
	if feast == null and limit - time <= Tune.FEAST_AT and limit > Tune.FEAST_AT:
		feast = _make(5, resort._on(FEAST_WAY[0].x, FEAST_WAY[0].y)); feast.left = Tune.FEAST_SLICES; feast.yaw = -PI / 2; ev("feast", feast.pos); alarm = maxf(alarm, Tune.FEAST_ALARM)
	if feast == null or not feast.out: return
	var k := 1 if feast.pos.x < FEAST_WAY[1].x - .2 and -feast.pos.z > 26.0 else 2; var d := Vector2(feast.pos.x, -feast.pos.z).move_toward(FEAST_WAY[k], Tune.FEAST_ROLLS * DT)
	feast.vel = Vector3.ZERO if Vector2(feast.pos.x, -feast.pos.z) == FEAST_WAY[2] else Vector3.ONE
	if feast.vel == Vector3.ZERO:
		if feast.set_t < 0: feast.set_t = 0.0; ev("served", feast.pos)
	else: feast.pos = Vector3(d.x, course.height(d.x, -d.y), -d.y)

## A step: the boot swings over, its shadow waiting where it will land.
func _walk(g: Guest) -> void:
	if g.seat >= 0 and _panics(g) or _sweeps(g): return
	g.t += DT; var u := clampf(g.t / g.pace(), 0, 1); var k := g.foot; var e := u * u * (3 - 2 * u)
	g.pos[k] = g.from.lerp(g.to, e) + Vector3(0, sin(u * PI) * 3.4, 0); g.yaw[k] = lerp_angle(g.fyaw, g.tyaw, e)
	for r in runners:
		if not r.st in [S.RUN, S.SWIM, S.HELD] or r.below >= 0: continue
		var d := Vector2(r.pos.x - g.to.x, g.to.z - r.pos.z).rotated(-g.tyaw)
		if d.length() < 7.0 and time - r.warn[K.FOOT] > 2.0: r.warn[K.FOOT] = time; ev("looming", g.to, r.id)
		if u >= .88 and absf(d.x) < Tune.RESORT_FOOT.x + .2 and absf(d.y) < Tune.RESORT_FOOT.y + .2 and r.safe <= 0 and r.pos.y < g.pos[k].y + .6 and g.pos[k].y - r.pos.y < .9 and not _tucked(r.pos):
			if g.seat < 0: strike_dead(r, K.FOOT)
			else: _knock(r, Vector3(-sin(g.tyaw) + d.x * .5 * cos(g.tyaw), 0, -cos(g.tyaw) - d.x * .5 * sin(g.tyaw)).normalized() * Tune.STAMPEDE_FLINGS)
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
		if r.st != S.RUN or r.stun > 0 or r.hidden() or r.bury > .5: continue
		var d := Vector2(r.pos.x - o.x, o.z - r.pos.z); var l := d.length(); if l > Tune.RESORT_SPRINKLER_REACH or l < .4: continue
		var a := absf(wrapf(d.angle() - jet(i), -PI / 2, PI / 2)); if a * l > 1.0: continue      # two jets, opposite each other
		d = d / l; r.vel = Vector3(d.x, .35, -d.y) * Tune.RESORT_SPRINKLER_PUSH; r.stun = .5; r.pos.y += .06; ev("soaked", r.pos, r.id)

# --- The cat ----------------------------------------------------------------------
## q.st: 5 feeling about in a burrow with one paw (phase: which burrow, face: how far in),
## 6 asleep, 0 strolling, 1 has noticed someone, 2 crouched and staring, 3 after them, 4 has one, 9 let go
func _hunter_of(q: Pred) -> void:
	var r := q.target
	if q.st in [2, 3] and r and r.below >= 0 and dens[r.below].hole.mouth.distance_to(q.pos) < 24.0 and dens[r.below].lid == null: q.st = 5; q.phase = r.below; q.face = 0.0; q.t = Tune.CAT_PAWS_FOR + 6.0; q.vel = Vector3.ZERO
	match q.st:
		0:
			if upset == 0 and q.t < 0 and q.vel.length() < .3 and q.pos.distance_to(q.aim) < 2.2 and q.energy < time: q.st = 6; q.vel = Vector3.ZERO; return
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
		5:
			var b := dens[int(q.phase)].hole; var by := b.at(-1.55)
			if Vector2(by.x - q.pos.x, by.z - q.pos.z).length() > .8 and q.t > Tune.CAT_PAWS_FOR: _prowl(q, by, Tune.CAT_FAST * .6)
			elif Vector2(by.x - q.pos.x, by.z - q.pos.z).length() > 2.5: _cat_quits(q)      # could not get there
			else:
				q.t = minf(q.t, Tune.CAT_PAWS_FOR)
				q.vel = Vector3.ZERO; _face(q, b.dir, 9.0); var was := q.face; var c := fposmod(Tune.CAT_PAWS_FOR - q.t, Tune.CAT_PAW_EVERY) / Tune.CAT_PAW_EVERY; q.face = smoothstep(.45, .70, c) * (1.0 - smoothstep(.78, 1.0, c))
				if was <= 0 and q.face > 0: ev("paw", b.at(.8), r.id if r else -1)
				if q.face > .85:
					for o in runners:
						if o.below != int(q.phase) or o.st != S.RUN or o.safe > 0 or b.local(o.pos).x > Tune.CAT_PAW_IN or dens[int(q.phase)].lid: continue
						o.below = -1; o.pos = b.at(-.2); q.target = o; _take(q, o); if o.st == S.HELD: q.t = 9.0; return
				if q.t <= 0: _cat_quits(q)
		6:                                       # asleep, until the place wakes it or somebody tears past
			q.vel = Vector3.ZERO
			if upset > 0 or runners.any(func(o): return o.st == S.RUN and not o.hidden() and o.noise > Tune.NOISE_RUN and o.pos.distance_to(q.pos) < Tune.CAT_WOKEN_WITHIN): q.st = 0; q.t = 1.2; q.energy = time + 1.2; q.aim = q.pos; ev("wakes", q.pos)
		_: _cat_quits(q)
## A hunter with its paw down this one's hole, or sitting over it.
func _watched(d: Den) -> bool: return preds.any(func(q): return q.kind == K.CAT and (q.st == 5 and int(q.phase) == d.id or q.st != 0 and q.pos.distance_to(d.hole.mouth) < 6.0))
func _cat_quits(q: Pred) -> void: q.st = 0; q.target = null; q.energy = time + Tune.CAT_RESTS; q.t = 1.0; q.aim = resort.cat_spots[rng.randi() % resort.cat_spots.size()]; q.vel = Vector3.ZERO

func _prowl(q: Pred, to: Vector3, speed: float) -> void:
	var w: Array = _way.get(-1 - q.id, [])
	if w.is_empty() or time - w[3] > .5 or w[0].distance_to(to) > 6.0: w = [to, nav.get_id_path(_open_cell(q.pos), _open_cell(to), true), 0, time]; _way[-1 - q.id] = w
	var P: Array = w[1]; while w[2] < P.size() and Vector2(P[w[2]].x - q.pos.x, P[w[2]].y - q.pos.z).length() < 1.6: w[2] += 1
	var at := to if _clear_line(q.pos, Vector2i(roundi(to.x), roundi(to.z))) or w[2] >= P.size() else Vector3(P[w[2]].x, 0, P[w[2]].y)
	var d := at - q.pos; d.y = 0; q.vel = q.vel.lerp(d.normalized() * speed, .25); q.pos += q.vel * DT; q.pos = course.fence(course.shove(q.pos, .5)); q.pos.y = course.height(q.pos.x, q.pos.z); _face(q, q.vel, 8.0)

# --- Bots: see resort_bots.gd -------------------------------------------------------
func _plan(r: Runner) -> void: bots.plan(r)
func _closed(x: float, z: float) -> bool: return super(x, z) or resort.dens.any(func(b): return b.over(Vector3(x, 0, z), .45))

func _show_clamp(r: Runner) -> void:
	var o: Runner = runners.filter(func(q): return team(q) != team(r))[0]; for q in [r, o]: q.below = -1; q.safe = 0.0; q.pos = Vector3(4.0 if q == o else 2.6, 0, 16.0); q.yaw = -PI / 2
	_clamp(r, o)
func show(what: String, r: Runner) -> void:
	var a := what.split(":"); var d := _den(r)
	match a[0]:
		"haul": if time < .1: var f: Food = foods.filter(func(o): return o.kind == int(a[1]))[0]; for o in [r, mates(r)[0]]: o.below = -1; o.pos = f.pos + Vector3(o.id * 2.0 - 1.0, 0, 1.6); _grips(o, f)
		"lid": if time < .1: var f: Food = foods.filter(func(o): return o.kind == 4)[0]; _block(d, f); r.pos = d.hole.at(3.4)
		"clamp": if time < .1: _show_clamp(r)
		"finale": if time < .1: limit = Tune.FEAST_AT + 1.0; r.below = -1; r.pos = Vector3(3.0, 0, -11.0); r.safe = 99.0
		"chaos": alarm = maxf(alarm, .95); upset = 2; if a.size() > 1: r.below = -1; r.pos = Vector3(float(a[1]), 0, -float(a[2])); r.vel = Vector3.ZERO; r.safe = 0.0
		"at": if time < .1: r.below = -1; r.pos = Vector3(float(a[1]), 0, -float(a[2])); r.yaw = float(a[3])
		"loot": if time < .1: var v: Den = dens.filter(func(o): return o != d)[0]; for i in 14: var m := runners[v.team * 2]; load_[m.id] = _make([0, 1, 2][i % 3], m.pos); _place(m, v)
		"fill": if d.stash.is_empty(): for i in int(a[1]): load_[r.id] = _make([0, 2, 1, 0, 3 if i == 4 else 2][i % 5], r.pos); _place(r, d)
		"paw": if r.below < 0 or time > 1.0 and preds.all(func(q): return q.kind != K.CAT or q.st != 5): r.pos = d.hole.at(2.6); r.below = d.id; for q in preds: if q.kind == K.CAT: q.pos = d.hole.at(-1.55); q.st = 5; q.phase = d.id; q.t = Tune.CAT_PAWS_FOR; q.face = 0.0; q.yaw = dir_yaw(d.hole.dir.x, d.hole.dir.z)

func stage(kind: int, r: Runner) -> void:
	if kind == K.CAT: var q: Pred = preds.filter(func(p): return p.kind == K.CAT)[0]; q.st = 0; q.energy = 0.0; q.target = null; r.pos = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * 8.0
	elif kind == K.FOOT: var g := guests[0]; r.pos = g.pos[1 - g.foot] * 1.0; r.pos = _foot(_along(g.way, g.at + Tune.RESORT_STEP_LENGTH * 2.0), g.foot)
	elif kind == K.CART: var a := _along(resort.cart_way, cart.at + 14.0); r.pos = Vector3(a.x, 0, -a.y)

func culprit(kind: int, r: Runner) -> Vector3:
	if kind == K.CART: return cart.pos
	var o := Vector3.INF
	if kind == K.FOOT: for g in guests: if g.to.distance_to(r.pos) < o.distance_to(r.pos) or o == Vector3.INF: o = g.to + Vector3(0, 1.0, 0)
	return o
