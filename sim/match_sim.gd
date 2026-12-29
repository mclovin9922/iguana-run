class_name MatchSim extends RefCounted
## Authoritative match rules at a fixed 30 Hz. Rendering reads it and never
## writes to it; players only touch `runners[i].input`. Bots fill every seat
## that has no human, so a server can run this file as is.

const DT := 1.0 / 30.0

enum S { NEST, RUN, SWIM, HELD, DEAD, DONE }
enum K { SNAKE, HAWK, SHARK, EEL, SEALION, FALL, ARROW, BOULDER, DROWN, SHELL, CAT, FOOT, CART, HAIL, BOLT, EMBER, LAVA }
const KILLER := ["a racer snake", "a hawk", "a reef shark", "a moray eel", "a sea lion", "the drop", "the bow hunter", "a falling boulder", "the sea itself", "a shell", "the cat", "a boot", "the cleaning cart", "a hailstone", "lightning", "a falling ember", "the lava"]

class Inp:
	var move := Vector2.ZERO   # x right, y toward the sea; length 0..1, short means walk
	var sprint := false
	var leap := false          # pressed this tick
	var dig := false           # held
	var dive := false          # held
	var mash := false          # pressed this tick
	var roll := false          # pressed this tick
	var use := false           # the same button, held
	var spit := false          # held; only where there is no digging, see `spare`

class Runner:
	var id := 0
	var name := ""
	var driver: Driver = Driver.lizard      # who is in control; nobody here for a person
	var bot: bool:
		get: return driver != null
		set(v): driver = Driver.lizard if v else null
	var st: int = S.NEST
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var input := Inp.new()
	var dig := 0.0
	var stamina := 1.0
	var winded := false
	var breath := 1.0
	var under := false
	var noise := 0.0           # how far off we are noticed, as a share of a walker
	var below := -1            # the burrow it is in, where a map has them
	var bury := 0.0            # 0 on top, 1 right under
	var bury_t := 0.0          # seconds right under
	var scraped := false       # already told that this is rock
	var leap := 0.0            # time left airborne
	var cool := 0.0
	var safe := 0.0            # grace after an escape
	var stun := 0.0
	var bump := 0.0            # time until the next shove can slow us
	var hp := 1.0              # shells, falls and bad air wear this down; never shown
	var grabs := 0             # times caught this run
	var tail := true
	var side := 0              # 1 is hunting the others
	var size := 1.0
	var slow := 1.0            # what it is carrying drags on it
	var leg := 0               # the broken one: -1 left, 1 right
	var drop := 0.0            # height a bird let go from, until we land
	var novice := false        # never been caught before, in any run
	var warn := PackedFloat32Array([-99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99, -99])   # when each kind last gave itself away
	# bite and roll
	var mate: Object = null    # the Runner or Herd.Ex we are rolling onto us
	var roll_t := 0.0
	var roll_cool := 0.0
	var rolled_by: Runner = null
	var lunge_t := 0.0         # a bot coming at someone
	var lunge_at: Runner = null
	var scare := 0.0           # bolting from a splash
	var scare_from := Vector3.ZERO
	var peak := -99.0          # highest point since leaving the ground
	var struggle := 0.0
	var held_by: Pred = null
	var held_t := 0.0
	var place := 0
	var time := 0.0
	var killer := -1
	# bot brain
	var skill := 0.5
	var star := false          # a person's seat, even when a bot is driving it for a test
	var hush := 0.0            # a lull before something comes: nothing new picks on us
	var calm := 0.0            # seconds since the last fright
	var lane := 0.0
	var think := 0.0
	var want := Vector2(0, 1)
	var bdig := 0.0            # seconds left to stay under
	var bwalk := false
	var back := 0.0            # seconds left of backing out of a dead end
	var back_x := 1.0
	var bsprint := false
	var bleap := false
	var bdive := false
	var fear := 0.0            # seconds left of having noticed a hawk somebody is flying
	var fear_do := 0           # what it is doing about it: 0 undecided, 1 digging in, 2 making for cover, 3 bolting
	var fear_at := Vector3.ZERO
	var seen: Dictionary = {}
	var hunted := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])   # predators of each kind on us
	var mark := 0.0            # best progress so far, for noticing we are stuck
	var mark_t := 0.0
	func alive() -> bool: return st != S.DEAD
	func hidden() -> bool: return bury >= 1.0 or below >= 0

class Pred:
	var id := 0
	var kind := 0
	var st := 0
	var t := 0.0
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var pyaw := 0.0
	var home := Vector3.ZERO
	var target: Runner = null
	var aim := Vector3.ZERO
	var driver: Driver = null  # who is flying or swimming it, if it has a body to be driven
	var body: PredBody = null
	var input := Inp.new()
	var energy := 0.0
	var lost := 0.0
	var phase := 0.0
	var face := 0.0            # the way a watching snake looks
	var sure := 0.0            # has your scent: hiding does not help
	func phase_x() -> float: return 3.0 if id % 2 else -3.0      # which side of straight ahead
	var fowl: Pred = null      # a bird in the water it has gone for
	var extra: Herd.Ex = null  # one of the crowd, taken in someone's place

## The hunter on the cliffs. One arrow at a time, one every ten seconds.
class Hunter:
	var st := 0          # 0 watching, 1 drawing, 2 arrow in the air
	var t := 6.0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var aim := Vector3.ZERO
	var target: Runner = null
	var pal := false     # aiming at the player's brother
	var stand := 0

class Boulder:
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var r := 1.2
	var roll := 0.0
	var live := false          # the rock itself is out
	var going := false         # its path is still being found
	var on := false
	var gpos := Vector3.ZERO   # the front of that path, BOULDER_WARNS ahead
	var gvel := Vector3.ZERO
	var told := {}        # runner id: when the pebbles and shadow first came near
	var path: Array[Vector4] = []
	var t := 0.0

var hunter := Hunter.new()
var boulders: Array[Boulder] = []
var herd: Herd                   # unnamed hatchlings round one player; not part of the 100
var course: Ground
var mortal := true                    # dead is dead: no coming back in this kind of match
var weather := Weather.new()
var goal := Goal.new()               # what everyone is here to do
var rng := RandomNumberGenerator.new()
var runners: Array[Runner] = []
var preds: Array[Pred] = []
var birds: Array[Pred] = []           # those of them that somebody flies
var guns: Array[Gunner] = []
var keen := 1.0                      # how sharp snakes and sea hunters are: less when too few are left
var time := 0.0
var tick := 0
var finished := 0
var alive := 0
var events: Array[Dictionary] = []   # drained by the view (or sent to clients)
var over := false
var limit: float = Tune.MATCH_SECONDS

const NAMES := ["Rango","Basil","Pebble","Dart","Mango","Ziggy","Olive","Kelp","Turbo","Pickle","Spike","Lava","Domino","Tank","Nacho","Saffron","Juno","Bandit","Clover","Rocket","Moss","Echo","Tiko","Gizmo","Salsa","Onyx","Reef","Biscuit","Cricket","Flint","Koa","Pippin","Sable","Tango","Umber","Vesper","Waffles","Yuzu","Zephyr","Coco","Dune","Ember","Fern","Ginger","Havoc","Indigo","Jinx","Kiwi","Lucky","Marble","Nori","Otis"]

func _init(seed_ := 0, humans := 1, ground: Ground = null) -> void:
	course = ground
	if seed_ < 0: return                    # nobody in it: a replay fills it in
	rng.seed = seed_; _seat(humans); alive = runners.size(); _spawn()

# What each map or mode fills in ------------------------------------------------
func _seat(_humans: int) -> void: pass                # who is playing, and where they start
func _spawn() -> void: pass                           # what hunts them
func _hazards() -> void: pass                         # everything else that moves, once a tick
func _think(_r: Runner) -> void: pass                 # a bot decides where to go
func _arrive(_r: Runner) -> void: pass                # after every move: has it got there?
func _hunter_of(_q: Pred) -> void: pass               # a hunter only this map has
## Where the thing that kills this way is, when it is not one of the hunters.
func culprit(_kind: int, _r: Runner) -> Vector3: return Vector3.INF
func show(_what: String, _r: Runner) -> void: pass        # sets a scene up, for screenshots
func stage(_kind: int, _r: Runner) -> void: pass      # for tests: puts this one where that will get it
func pips(_r: Runner) -> int: return -1               # score shown on its back, in groups of spines; -1, none
func baked(_r: Runner) -> float: return 0.0           # how scorched, to 1
func blinded(_r: Runner) -> float: return 0.0         # to 1
func wound(_r: Runner) -> float: return 0.0           # how far a snake somebody is has coiled, to 1
func zone(_r: Runner) -> Dictionary: return {}      # a place worth standing in, for the camera: {at, held, near, foe}
func save_me(_r: Runner) -> bool: return false      # a leap now would get it out of trouble
func peek(_r: Runner) -> Vector3: return Vector3.INF  # it is under the ground: where to look instead
func tables() -> Array: return []                    # lists for the end card: [title, rows of place, name, what, who is asking, dimmed]
func way_down(_r: Runner) -> int: return -1           # the hole beside it, if it could use one
func team(_r: Runner) -> int: return -1               # whose side it is on, where there are sides
func meal(_r: Runner) -> int: return 1                # what a hawk scores for this one
func _lost(_r: Runner) -> void: pass                  # one has just died
func _trick(r: Runner) -> void: _start_roll(r)        # what the third button does
func can_trick(r: Runner) -> bool: return r.roll_cool <= 0 and mate_for(r) != null      # and whether to offer it
func trick_of(_r: Runner) -> String: return trick      # which picture goes on it
var trick := "roll"                    # what that button is, for its picture
var sneezes := false                  # lizards can sneeze as well as dig
var spare := ""                       # what the dig button is instead, where there is nothing to dig
func can_spare(_r: Runner) -> bool: return true
## Is this one fighting something off with taps?
func tapping(r: Runner) -> bool: return r.st == S.HELD
func _done() -> bool: return alive - finished <= 0
func _ring(_q: Pred, _p: float) -> void: pass         # a new patch of sky for a hawk
func _pressure() -> float: return 1.0                 # more or fewer hawks at once
func film() -> Variant: return null                   # what a replay needs to know besides the animals
func show_film(_a: Variant) -> void: pass             # and putting it back
func _hawk_strays(_q: Pred) -> bool: return false     # has the game moved on from its patch?

## The same beach with one hawk on it, and somebody flying that. With no driver it
## waits for its input to be filled in.
func fly_hawk(driver: Driver = null) -> Pred:
	var keep: Array[Pred] = []; var h: Pred = null
	for q in preds:
		if q.kind == K.HAWK:
			if h: continue
			h = q
		q.id = keep.size(); keep.append(q)
	preds = keep; limit = Tune.BIRD_ROUND
	h.body = HawkBody.new(); h.driver = driver; birds = [h] as Array[Pred]; h.st = 0; h.t = 0.0; h.yaw = 0.0; h.pyaw = 0.0
	var at := course.perch(); h.pos = Vector3(at.x, HawkBody.floor_at(self, at.x, at.z) + Tune.BIRD_STARTS_AT, at.z); h.prev = h.pos; h.home = h.pos
	return h

func _pred(kind: int) -> Pred:
	var q := Pred.new(); q.id = preds.size(); q.kind = kind; preds.append(q); return q

func ev(type: String, pos: Vector3, who := -1, extra := 0) -> void:
	events.append({t = type, pos = pos, who = who, x = extra})

# ------------------------------------------------------------------------
func step() -> void:
	time += DT; tick += 1
	for r in runners:
		r.prev = r.pos; r.pyaw = r.yaw
		if r.st == S.DONE and time - r.time < 1.6:
			r.vel *= .955; r.pos += r.vel * DT; r.pos.y = course.height(r.pos.x, r.pos.z)
		if r.st == S.DEAD or r.st == S.DONE: continue
		if r.driver: r.driver.think(self, r)
		_move(r)
		r.input.leap = false; r.input.mash = false; r.input.roll = false
	_separate()
	var sum := 0.0; var n := 0
	for r in runners:
		if r.st == S.RUN or r.st == S.SWIM: sum += r.pos.z; n += 1
	if n: _pack = lerpf(_pack, -sum / n, .05)
	for r in runners:
		r.hunted.fill(0)
		if r.fear > 0: r.fear -= DT
	for q in preds:
		if q.target and q.st in [1, 2, 3, 5, 6]: q.target.hunted[q.kind] += 1
	for q in preds:
		q.prev = q.pos; q.pyaw = q.yaw; q.t -= DT
		if q.body:
			if q.driver: q.driver.think(self, q)
			q.body.move(self, q); continue
		if birds and (q.kind == K.SHARK or q.kind == K.SEALION) and _after_bird(q): continue
		match q.kind:
			K.SNAKE: _snake(q)
			K.HAWK: _hawk(q)
			K.SHARK: _shark(q)
			K.EEL: _eel(q)
			K.SEALION: _sealion(q)
			_: _hunter_of(q)
	_hazards(); weather.step(self)
	if herd: herd.step(self)
	if not over and _done():
		over = true; ev("over", Vector3.ZERO)
	elif time > limit and not over:
		over = true; ev("over", Vector3.ZERO)

static func dir_yaw(x: float, z: float) -> float: return atan2(-x, -z)

func _move(r: Runner) -> void:
	_mends(r)
	var i := r.input
	if r.st == S.NEST:
		if i.mash: r.dig += 0.085; ev("dig", r.pos, r.id)
		if r.dig >= 1.0:
			r.st = S.RUN; r.vel = Vector3(0, 5.0, -3.0); r.leap = Tune.LEAP_SECONDS; r.safe = 1.0
			ev("pop", r.pos, r.id)
		return
	if r.st == S.HELD:
		_held(r); return
	if r.rolled_by:
		if r.rolled_by.mate == r and r.rolled_by.st == S.RUN and r.st == S.RUN:
			var by := r.rolled_by; var u := clampf(by.roll_t / Tune.ROLL_SECONDS, 0, 1)
			r.vel = Vector3.ZERO; r.bury = 0.0; r.yaw = lerp_angle(r.yaw, by.yaw, .2); r.pos = r.pos.lerp(by.pos + Vector3(0, .17 + sin(u * PI) * .25, 0), .3); return
		r.rolled_by = null
	if r.roll_t > 0: _rolling(r); return
	if i.roll: _trick(r); if r.roll_t > 0: return
	var p := -r.pos.z
	var ground := floor_under(r.pos)
	if course.deadly(r.pos.x, r.pos.z) and r.pos.y - ground < 1.0: kill(r, K.FALL); return
	var sea := course.sea(r.pos.x, r.pos.z, time); var by_sea := course.has_sea(r.pos.x, p)
	var wet := by_sea and sea - ground > 0.45
	if wet and r.st == S.RUN and r.pos.y < sea + .3:
		_land(r, sea, true); if r.st == S.DEAD: return
		r.st = S.SWIM; ev("splash", Vector3(r.pos.x, sea, r.pos.z), r.id)
	elif not wet and r.st == S.SWIM:
		r.st = S.RUN; r.under = false
	var swim := r.st == S.SWIM

	var mv := i.move.limit_length(1.0)
	_digging(r, ground, swim)
	if r.bury > 0 or r.stun > 0: mv = Vector2.ZERO
	var len_ := mv.length()

	# Stamina. A sprint slips back toward a plain run as it empties; running is free.
	var fast := _tires(r, len_, swim)
	if i.leap and r.cool <= 0 and r.stun <= 0 and r.bury <= 0:
		r.leap = Tune.LEAP_SECONDS; r.cool = Tune.LEAP_COOLDOWN; r.stamina = maxf(0, r.stamina - Tune.LEAP_STAMINA)
		if not swim: r.vel.y = Tune.LEAP_UP
		ev("leap", r.pos, r.id)

	var puff := clampf(r.stamina / Tune.FADE_FROM, 0, 1); var walk := not fast and not swim and len_ < Tune.WALK_STICK
	var top := lerpf(Tune.SWIM_SPEED, Tune.SWIM_SPRINT_SPEED, puff if fast else 0.0) if swim else Tune.WALK_SPEED if walk else lerpf(Tune.RUN_SPEED, Tune.SPRINT_SPEED, puff if fast else 0.0)
	if len_ > .05 and not swim: mv = mv / len_ * (minf(len_ / .45, 1.0) if walk else 1.0)
	var loud: float = 0.0 if r.hidden() else Tune.NOISE_SPRINT if fast else Tune.NOISE_STILL if len_ < .1 else Tune.NOISE_WALK if walk else Tune.NOISE_RUN
	loud *= weather.share("heard")
	r.noise = maxf(loud, r.noise - Tune.NOISE_FADES * DT) if loud > 0 else 0.0
	if r.leap > 0:
		r.leap -= DT; top = Tune.LEAP_SPEED if not swim else 10.5
		if mv.length() < .2: mv = Vector2(-sin(r.yaw), cos(r.yaw))
		mv = mv.normalized()
	top *= r.slow * lerpf(.82, 1.0, clampf(r.hp * 1.6, 0, 1))   # the badly hurt slow down
	if not r.tail: top *= Tune.TAILLESS_WATER if swim else Tune.TAILLESS_LAND
	if r.leg and not swim: top *= Tune.LIMP_SPEED; mv = mv.rotated(-Tune.LIMP_PULL * r.leg)
	if not swim and ground < sea + .15 and by_sea: top *= 0.8  # wading
	var want := Vector3(mv.x, 0, -mv.y) * top
	# Uphill costs speed
	if not swim:
		var n := course.normal(r.pos.x, r.pos.z)
		want *= clampf(1.0 + (n.x * mv.x - n.z * mv.y) * 0.55, 0.45, 1.15)
		if r.pos.y - ground < .2 and -(n.x * mv.x - n.z * mv.y) / maxf(n.y, .1) > Tune.SCRAMBLE_SLOPE and r.leap <= 0: want *= Tune.SCRAMBLE
	var acc := 1.0 - exp(-DT * (4.0 if swim else 7.0 if mv.length() > .1 else 5.0))
	r.vel.x += (want.x - r.vel.x) * acc; r.vel.z += (want.z - r.vel.z) * acc
	if mv.length() > .1:
		r.yaw = lerp_angle(r.yaw, dir_yaw(mv.x, -mv.y), 1.0 - exp(-DT * (5.0 if swim else 10.0)))

	if swim:
		# You stay down until you choose to come up. Out of air, the sea takes you.
		r.under = i.dive
		if r.under and r.breath <= 0.0:
			r.hp -= DT * .26
			if r.hp <= 0: kill(r, K.DROWN); return
		r.breath = clampf(r.breath + (-DT / Tune.BREATH_SECONDS if r.under else DT / 2.5), 0, 1)
		var depth := 2.5 if r.under else 0.16
		var ty := maxf(sea - depth, ground + 0.2)
		r.vel.y += ((ty - r.pos.y) * 5.0 - r.vel.y) * 0.35
		# A breaking roller throws surface swimmers back toward the beach
		var d := course.roller(r.pos.x, p, time)
		if absf(d) < 2.4 and sea - r.pos.y < 1.2 and course.rough(p) > .4:
			r.vel.z += 34.0 * DT * course.rough(p); r.vel.x += sin(time * 9.0 + r.id) * 10.0 * DT
			if r.seen.get("surge", -9.0) < time - 2.5:
				r.seen["surge"] = time; r.stamina = maxf(0, r.stamina - .18); ev("surge", r.pos, r.id)
	else:
		r.breath = minf(1, r.breath + DT / 2.0); r.vel += weather.lean(self, r) * DT
		r.vel.y -= 16.0 * DT
	r.pos += r.vel * DT
	r.pos = course.fence(r.pos)
	for k: Ground.Rock in course.rocks_near(-r.pos.z, r.pos.x):
		var dx := r.pos.x - k.pos.x; var rr := k.r * 1.25 + 0.18
		if absf(dx) > rr: continue
		var dz := r.pos.z - k.pos.z; var d2 := dx * dx + dz * dz
		if d2 > rr * rr: continue
		rr = k.edge(dx, dz) + .18
		if d2 < rr * rr and r.pos.y < k.pos.y + k.h * 1.05:
			var l := sqrt(d2) + .0001
			r.pos.x = k.pos.x + dx / l * rr; r.pos.z = k.pos.z + dz / l * rr
	if not swim and r.leap <= 0:
		var push := course.trunk_hit(r.pos, .18)
		if push != Vector3.ZERO:
			r.pos += push; var pn := push.normalized(); r.vel -= pn * minf(r.vel.dot(pn), 0.0)
	if course.blocks: r.pos = course.shove(r.pos, .2)
	ground = floor_under(r.pos)
	if not swim: r.peak = maxf(r.peak, r.pos.y)
	if r.pos.y <= ground and not swim:
		r.pos.y = ground; r.vel.y = maxf(r.vel.y, 0.0); _land(r, ground, false)
		if r.st == S.DEAD: return
	elif not swim and r.leap <= 0 and r.pos.y - ground < .5 and r.vel.y <= 0: r.pos.y = maxf(ground, r.pos.y - 9.0 * DT)
	elif swim: r.pos.y = maxf(r.pos.y, ground + .12)

	_arrive(r)

## What moving costs this tick. True while it can sprint.
func _tires(r: Runner, len_: float, swim: bool) -> bool:
	var fast := r.input.sprint and len_ > 0.3 and not r.winded
	if fast:
		r.stamina -= DT * weather.share("tires") / (Tune.SWIM_SPRINT_SECONDS if swim else Tune.SPRINT_SECONDS)
		if r.stamina <= 0: r.stamina = 0; r.winded = true; ev("spent", r.pos, r.id)
	else:
		r.stamina = minf(1, r.stamina + DT * weather.share("rests") / Tune.REFILL_SECONDS * (Tune.REFILL_DUG_IN if r.hidden() else Tune.REFILL_STILL if len_ < .1 else 1.0))
		if r.stamina > Tune.SPRINT_AGAIN_AT: r.winded = false
	return fast

## The recovery that goes on whatever it is doing.
func _mends(r: Runner) -> void:
	r.cool = maxf(0, r.cool - DT); r.safe = maxf(0, r.safe - DT)
	r.bump -= DT; r.stun = maxf(0, r.stun - DT); r.roll_cool = maxf(0, r.roll_cool - DT); r.scare = maxf(0, r.scare - DT); r.hp = minf(1, r.hp + DT * .012)

## What is under these feet: the ground, or something standing on it.
func floor_under(q: Vector3) -> float:
	var g := course.height(q.x, q.z); return maxf(g, course.top(q)) if course.blocks else g

## Back in the match, whole again.
func revive(r: Runner, at: Vector3, yaw: float) -> void:
	if r.held_by: r.held_by = null
	r.pos = at; r.prev = at; r.vel = Vector3.ZERO; r.yaw = yaw; r.pyaw = yaw; r.st = S.RUN; r.killer = -1; r.place = 0; alive += 1
	r.stamina = 1.0; r.winded = false; r.breath = 1.0; r.under = false; r.hp = 1.0; r.grabs = 0; r.tail = true; r.leg = 0; r.drop = 0.0; r.bury = 0.0; r.bury_t = 0.0; r.leap = 0.0; r.cool = 0.0
	r.stun = 0.0; r.struggle = 0.0; r.held_t = 0.0; r.peak = -99.0; r.roll_t = 0.0; r.roll_cool = 0.0; r.mate = null; r.rolled_by = null; r.fear = 0.0; r.slow = 1.0; r.safe = 1.0
	r.want = Vector2.ZERO; r.think = 0.0; r.mark = 0.0; r.mark_t = time; r.back = 0.0; r.bdig = 0.0; r.below = -1
	ev("back", at, r.id)

## Safe for good.
func finish(r: Runner) -> void:
	r.st = S.DONE; finished += 1; r.place = finished; r.time = time; r.vel.y = 0
	ev("finish", r.pos, r.id, r.place)

## Hold to go under, let go to burst out. Sand only: rock just gets scratched.
func _digging(r: Runner, ground: float, swim: bool) -> void:
	var down := r.input.dig and not swim and r.stun <= 0
	if not r.input.dig: r.scraped = false
	if down and r.bury <= 0:
		if r.leap > 0 or r.pos.y - ground > .25: return
		if not course.sandy(r.pos.x, r.pos.z):
			if not r.scraped: r.scraped = true; ev("scrape", r.pos, r.id)
			return
		ev("digin", r.pos, r.id)
	if down and r.bury < 1.0:
		r.bury = minf(1.0, r.bury + DT / Tune.DIG_SECONDS); r.bury_t = 0.0
		if r.bury >= 1.0: ev("under", r.pos, r.id)
	elif not down and r.bury > 0:
		if r.bury >= 1.0: ev("burst", r.pos, r.id)
		r.bury = maxf(0.0, r.bury - DT / Tune.BURST_SECONDS); r.bury_t = 0.0
	if r.hidden(): r.bury_t += DT

## Falling hurts by height. Water forgives nearly all of it.
func _land(r: Runner, y: float, sea: bool) -> void:
	var drop := r.peak - y; r.peak = -99.0
	if r.drop > 0:         # let go by a bird: the height decides, once
		var from := r.drop; r.drop = 0.0
		if sea: ev("plunge", r.pos, r.id, 0); return
		r.vel = Vector3.ZERO; r.stun = Tune.DROP_STUN
		if from > Tune.DROP_LOW and r.leg == 0: r.leg = 1 if rng.randf() < .5 else -1; r.stun *= 1.5; ev("leg", r.pos, r.id, r.leg)
		ev("land", r.pos, r.id, 30 if from > Tune.DROP_LOW else 12); return
	var dmg := clampf((drop - 6.0) / 60.0, 0, .22) if sea else clampf((drop - 2.6) / 15.0, 0, .85)
	if dmg <= 0: return
	r.hp -= dmg
	if not sea: r.stun = .25 + dmg * .8; r.vel = Vector3.ZERO
	ev("plunge" if sea else "land", r.pos, r.id, int(dmg * 100))
	if r.hp <= 0: kill(r, K.FALL)

## Caught by something you can fight. Taps loosen it; it tightens again by itself.
func _held(r: Runner) -> void:
	var q := r.held_by; var kind := q.kind; var first := r.novice and r.grabs == 1
	r.held_t += DT
	if r.input.mash: r.struggle += 1.0 / (Tune.GRIP_TAPS[kind] * (Tune.SECOND_GRAB_TAPS if r.grabs > 1 else 1.0))
	else: r.struggle = maxf(0, r.struggle - DT * Tune.GRIP_SLIPS_BACK)
	r.pos = q.aim
	r.yaw += sin(time * 31.0 + r.id) * .25
	var up := r.pos.y - maxf(course.height(r.pos.x, r.pos.z), course.sea(r.pos.x, r.pos.z, time) if course.has_sea(r.pos.x, -r.pos.z) else -99.0)
	if kind == K.HAWK and up > Tune.DROP_DEADLY: kill(r, kind)
	elif r.struggle >= 1.0:
		r.st = S.RUN; r.held_by = null; r.safe = Tune.SAFE_AFTER_ESCAPE; r.stamina = maxf(r.stamina, .7); r.winded = false
		r.vel = Vector3(rng.randf_range(-3, 3), 4.5, -8.0); r.leap = .3; r.peak = r.pos.y
		if kind == K.HAWK: r.vel = Vector3(q.vel.x * .5, 1.0, q.vel.z * .5); r.leap = 0.0; r.drop = maxf(up, .1)   # let go in mid air
		q.target = null; q.st = 9; q.t = 3.0
		if r.grabs > 1 and r.tail: r.tail = false; ev("tail", r.pos, r.id, q.id)
		ev("escape", r.pos, r.id, kind)
	elif q.body == null and r.held_t > Tune.GRIP_SECONDS[kind] * (Tune.FIRST_EVER_TIME if first else 1.0):
		kill(r, kind)

func kill(r: Runner, kind: int) -> void:
	if r.st == S.DEAD or r.st == S.DONE: return
	if r.held_by:
		if r.held_by.kind == kind: r.held_by.t = 3.0
		else: r.held_by = null      # something else got there first
	if r.roll_t > 0: _end_roll(r, false)
	r.rolled_by = null; r.lunge_t = 0.0
	r.st = S.DEAD; r.killer = kind; r.place = alive; r.time = time; alive -= 1
	ev("death", r.pos, r.id, kind); _lost(r)

## Shark, sea lion, arrow, boulder. Touching one is the end: no grace after an
## escape, no fighting it, whatever else has hold of you.
func strike_dead(r: Runner, kind: int, q: Pred = null) -> void:
	if not r.st in [S.RUN, S.SWIM, S.HELD]: return
	r.held_by = q; kill(r, kind)
	if q: q.target = r; q.st = 4; q.t = 1.5; q.aim = r.pos; ev("bite", r.pos, r.id, kind)

func _grab(q: Pred, r: Runner) -> void:
	if r.rolled_by: _end_roll(r.rolled_by, true)      # whoever held us up to it is clear
	if r.roll_t > 0: _end_roll(r, true); r.safe = 0.0
	r.st = S.HELD; r.held_by = q; r.held_t = 0.0; r.struggle = 0.0; r.grabs += 1
	r.under = false; r.bury = 0.0; r.drop = 0.0; q.target = r; q.st = 4; q.aim = r.pos
	ev("grab", r.pos, r.id, q.kind)
	if r.grabs >= Tune.GRABS_TO_DIE: kill(r, q.kind)

## A snake or a bird closes on someone. If they have another lizard over them by
## now, it gets that one instead.
func _take(q: Pred, r: Runner) -> void:
	if r.roll_t < Tune.ROLL_SECONDS or r.mate == null: _grab(q, r); return
	var m := r.mate; var side := Vector3(cos(r.yaw), 0, -sin(r.yaw)); var at := course.fence(r.pos + side * .5)
	r.vel = Vector3(-sin(r.yaw) * 5.0, 0, -cos(r.yaw) * 5.0) - side * 4.0      # out from under
	if m is Runner: m.pos = at; _grab(q, m); return
	_end_roll(r, true); m.st = Herd.H.TAKEN; m.t = 0.0; q.extra = m; q.target = null; q.st = 4; q.t = 2.6 if q.kind == K.HAWK else 1.5; q.aim = at; ev("grab_extra", q.pos, r.id, m.id)

# --- Bite and roll --------------------------------------------------------
## Someone close enough to pull on top of us.
func mate_for(r: Runner, reach := Tune.ROLL_REACH) -> Object:
	if r.st != S.RUN or r.below >= 0 or r.bury > 0 or r.stun > 0 or r.leap > 0 or r.rolled_by or r.roll_t > 0 or r.pos.y - course.height(r.pos.x, r.pos.z) > .25: return null
	var b: Object = null; var bd := reach * reach
	for o in runners:
		if o == r or o.st != S.RUN or absf(o.pos.z - r.pos.z) > reach or o.bury > .3 or o.leap > 0 or o.rolled_by or o.roll_t > 0 or absf(o.pos.y - r.pos.y) > .7: continue
		var d := o.pos.distance_squared_to(r.pos); if d < bd: bd = d; b = o
	if herd and herd.focus == r:
		for e in herd.all:
			if e.st != Herd.H.RUN or e.air > 0 or e.swim or e == herd.pal and herd.pal_st == 0: continue
			var d := e.pos.distance_squared_to(r.pos); if d < bd: bd = d; b = e
	return b

func _start_roll(r: Runner) -> void:
	if r.roll_cool > 0: return
	var m := mate_for(r)
	if m == null: return
	r.mate = m; r.roll_t = DT; r.roll_cool = Tune.ROLL_COOLDOWN; r.vel = Vector3.ZERO; r.lunge_t = 0.0
	if m is Runner: m.rolled_by = r
	else: m.st = Herd.H.ROLLED; m.holder = r
	ev("roll", r.pos, r.id, m.id if m is Runner else -1)

func _rolling(r: Runner) -> void:
	var ok: bool = r.mate is Herd.Ex and r.mate.st == Herd.H.ROLLED and r.mate.holder == r or r.mate is Runner and r.mate.st == S.RUN and r.mate.rolled_by == r
	if not ok: _end_roll(r, false); return
	r.roll_t += DT; r.vel = Vector3.ZERO; r.noise = Tune.NOISE_RUN; r.pos.y = course.height(r.pos.x, r.pos.z); r.peak = r.pos.y
	if r.roll_t > Tune.ROLL_SECONDS + Tune.ROLL_COVER: _end_roll(r, false)

func _end_roll(r: Runner, ok: bool) -> void:
	var m := r.mate; r.mate = null; r.roll_t = 0.0
	if m is Runner:
		if m.rolled_by == r: m.rolled_by = null
	elif m is Herd.Ex and m.st == Herd.H.ROLLED: m.st = Herd.H.RUN; m.holder = null
	if ok: r.safe = maxf(r.safe, .9); ev("roll_ok", r.pos, r.id)
	else: r.stun = Tune.ROLL_EXPOSED; ev("roll_miss", r.pos, r.id)

func catchable(r: Runner) -> bool:
	return (r.st == S.RUN or r.st == S.SWIM) and r.safe <= 0 and r.leap <= 0 and r.below < 0

## Off the ground, over the top of a strike.
func over_it(r: Runner) -> bool: return r.pos.y - floor_under(r.pos) > Tune.LEAP_CLEARS

const PIN := .95        # room taken by a lizard with a snake round it
func pinned(r: Runner) -> bool:
	return (r.st == S.HELD or r.st == S.DEAD and time - r.time < 9.0) and r.held_by != null and r.held_by.kind == K.SNAKE

func _separate() -> void:
	# Bodies shoulder each other; a third of the pack is solved per tick
	var cells := {}
	for r in runners:
		if r.st != S.RUN and r.st != S.SWIM and not pinned(r) or r.bury > .6 or r.below >= 0: continue
		var c := Vector2i(int(floorf(r.pos.x)), int(floorf(r.pos.z)))
		if cells.has(c): cells[c].append(r)
		else: cells[c] = [r]
	for r in runners:
		if (r.id + tick) % 3 or (r.st != S.RUN and r.st != S.SWIM) or r.bury > .6 or r.below >= 0: continue
		var cx := int(floorf(r.pos.x)); var cz := int(floorf(r.pos.z))
		for ax in [-1, 0, 1]:
			for az in [-1, 0, 1]:
				for o: Runner in cells.get(Vector2i(cx + ax, cz + az), []):
					if o == r or r.mate == o or o.mate == r: continue
					var dx := r.pos.x - o.pos.x; var dz := r.pos.z - o.pos.z
					var d := sqrt(dx * dx + dz * dz)
					if o.st == S.HELD or o.st == S.DEAD:      # go round a kill, not through it
						if d < PIN: var k := (PIN - d) * .5 / (d + .01); r.pos.x += dx * k + (.02 if dx >= 0 else -.02); r.pos.z += dz * k
						continue
					if d < Tune.BODY and absf(r.pos.y - o.pos.y) < .7: _shoulder(r, o, dx, dz, d)

## Two bodies meet. The faster one ploughs in and loses speed; the slower one
## is shoved aside.
func _shoulder(r: Runner, o: Runner, dx: float, dz: float, d: float) -> void:
	var k := (Tune.BODY - d) * .5 / (d + .01)
	r.pos.x += dx * k; r.pos.z += dz * k; o.pos.x -= dx * k; o.pos.z -= dz * k
	var nx := dx / (d + .01); var nz := dz / (d + .01)
	var into := (o.vel.x - r.vel.x) * nx + (o.vel.z - r.vel.z) * nz
	if into > 2.5:
		r.vel.x += nx * into * .45; r.vel.z += nz * into * .45; o.vel.x -= nx * into * .45; o.vel.z -= nz * into * .45
		if r.bump <= 0 and o.bump <= 0: r.bump = .5; o.bump = .5; ev("bump", (r.pos + o.pos) * .5, r.id, o.id)

## Something heavy hits the sand: whoever is under it dies, whoever is near is
## thrown. x on the event says what it was.
func blast(at: Vector3, kill_r: float, hurt_r: float, dmg: float, kind: int, power := 1.0) -> void:
	ev("blast", at, -1, kind)
	for r in runners:
		if r.st != S.RUN and r.st != S.SWIM and not (r.st == S.HELD and kind == K.ARROW): continue
		var d := Vector3(r.pos.x - at.x, 0, r.pos.z - at.z); var l := d.length()
		if l > hurt_r or absf(r.pos.y - at.y) > 3.0 or r.under or r.below >= 0: continue
		var sky := kind >= K.HAIL; if sky and weather.sheltered(self, r): continue      # it breaks on whatever is over them
		if kind == K.ARROW and l < kill_r: strike_dead(r, kind); continue
		if r.st == S.HELD: continue
		if l < kill_r and r.safe <= 0 and not (sky and r.hidden()): kill(r, kind); continue
		var k := 1.0 - l / hurt_r
		if r.safe <= 0:
			r.hp -= dmg * k * (Tune.BURIED_BLAST if r.hidden() else 1.0)
			if r.hp <= 0: kill(r, kind); continue
		if r.hidden(): ev("buried_hit", r.pos, r.id, int(k * 100)); continue      # the sand takes the throw out of it
		r.bury = 0.0
		d = d / (l + .1)
		r.vel = Vector3(d.x * 9.0, 0, d.z * 9.0) * (.35 + k) * power + Vector3(0, (2.0 + 5.0 * k) * power, 0); r.stun = maxf(r.stun, .25 + k * .5); r.pos.y += .08
		ev("thrown", r.pos, r.id, kind)
	if herd: herd.blast(at, kill_r, hurt_r, power)

## Blowholes: seawater forced up through the rock, on a beat you can learn.
func vent_phase(i: int) -> float: return fposmod(time + i * 1.7, Tune.VENT_GAP)

# --- Bots ---------------------------------------------------------------
func _brain(r: Runner) -> void:
	var i := r.input
	if r.st == S.NEST:
		if time > .6 and rng.randf() < DT * (3.6 + r.skill * 4.0): i.mash = true
		return
	if r.st == S.HELD: i.mash = rng.randf() < DT * lerpf(Tune.BOT_TAPS_MIN, Tune.BOT_TAPS_MAX, r.skill); return
	r.think -= DT
	r.bdig -= DT
	if r.think <= 0:
		r.think = rng.randf_range(.14, .3) + (1 - r.skill) * .2
		_think(r)
	i.move = r.want * (.55 if r.bwalk and not r.bsprint else 1.0); i.sprint = r.bsprint; i.dig = r.bdig > 0 and r.st == S.RUN
	i.dive = r.bdive
	weather.dodge(r)
	if r.scare > 0 and r.st == S.SWIM:
		var a := Vector2(r.pos.x - r.scare_from.x, r.scare_from.z - r.pos.z).normalized(); i.move = (a + Vector2(0, .5)).normalized(); i.sprint = true
	if r.lunge_t > 0:      # coming at someone, in plain sight
		var o := r.lunge_at; r.lunge_t -= DT; var to := Vector2(o.pos.x - r.pos.x, r.pos.z - o.pos.z)
		if o.st != S.RUN or r.st != S.RUN or to.length() > 5.0: r.lunge_t = 0.0
		else:
			i.move = to.normalized(); i.sprint = true; i.dig = false; r.bleap = false
			if r.lunge_t <= 0 and to.length() < Tune.ROLL_REACH: i.roll = true
	if r.bleap: i.leap = true; r.bleap = false

## It has seen a hawk that somebody is flying: get under, get to a rock, or bolt.
func _hides(r: Runner) -> void:
	var q: Pred = null
	for o in birds: if o.st != 10 and (q == null or o.pos.distance_squared_to(r.pos) < q.pos.distance_squared_to(r.pos)): q = o
	if q == null: return
	var near := q.pos.distance_to(r.pos); var sandy := course.sandy(r.pos.x, r.pos.z)
	if r.fear_do == 0:
		r.fear_do = 3; var bd := Tune.FEAR_COVER_WITHIN
		if rng.randf() < Tune.FEAR_DIGS * (.4 + r.skill) and sandy: r.fear_do = 1; r.bdig = rng.randf_range(Tune.BOT_DIG_MIN, Tune.BOT_DIG_MAX)
		else:
			for k in course.rocks:
				if not k.cover or absf(k.pos.z - r.pos.z) > bd: continue
				var d := Vector2(k.pos.x - r.pos.x, k.pos.z - r.pos.z).length() - k.r
				if d < bd: bd = d; r.fear_at = k.pos; r.fear_do = 2
	if q.st == 2 and near < 11.0: _bot_rolls(r)
	match r.fear_do:
		2:
			r.mark_t = time; r.back = 0.0
			if course.in_cover(r.pos): r.want = Vector2.ZERO; r.bsprint = false; return      # pressed up against it until the bird has gone
			r.want = Vector2(r.fear_at.x - r.pos.x, r.pos.z - r.fear_at.z).normalized(); r.bsprint = true
		3:
			r.bsprint = true
			if q.st == 2 and near < Tune.FEAR_JINKS_AT:
				var side := signf(sin(time * 2.4 + r.id * 1.7)); r.want = (r.want + Vector2(side * 1.3, 0)).normalized()
				if near < Tune.FEAR_JINKS_AT * .5 and rng.randf() < r.skill * .6: r.bleap = true

## Now and then a hunted bot goes for its neighbour.
func _bot_rolls(r: Runner) -> void:
	if r.roll_cool > 0 or r.lunge_t > 0 or rng.randf() > Tune.BOT_ROLLS: return
	var m := mate_for(r, Tune.ROLL_REACH * 1.7)
	if not m is Runner or m.star and rng.randf() > Tune.BOT_ROLLS_PLAYER: return
	r.lunge_at = m; r.lunge_t = Tune.BOT_LUNGE; ev("lunge", r.pos, m.id, r.id)

# --- Suspense -----------------------------------------------------------
## Sends the nearest watching snake after the player. It comes from where it lay:
## no snake near, nothing comes.
func _stalk(r: Runner) -> void:
	var q: Pred = null; var bd := 38.0
	for o in preds:
		if o.kind != K.SNAKE or o.st != 0: continue
		var d := o.pos.distance_to(r.pos + Vector3(0, 0, -10)); if d < bd: bd = d; q = o
	if q == null or r.hidden(): return
	q.target = r; q.st = 6; q.t = 3.4; q.energy = 6.5; q.lost = 0.0; q.phase = signf(q.pos.x - r.pos.x + .01); ev("stalk", q.pos, r.id, q.id)

# --- Predators ----------------------------------------------------------
func _face(q: Pred, d: Vector3, k: float) -> void:
	if d.x * d.x + d.z * d.z > .001: q.yaw = lerp_angle(q.yaw, dir_yaw(d.x, d.z), 1.0 - exp(-DT * k))

## Can this snake make the runner out? It watches a patch in front of it, and
## feels anything that moves right beside it.
func _snake_sees(q: Pred, r: Runner, cone := true) -> bool:
	if r.hidden(): return false
	var dx := r.pos.x - q.pos.x; var dz := r.pos.z - q.pos.z; var l := sqrt(dx * dx + dz * dz)
	if l > Tune.SNAKE_SIGHT * weather.share("snakes") * keen * r.noise and cone: return false
	if cone and absf(wrapf(dir_yaw(dx, dz) - q.yaw, -PI, PI)) > Tune.SNAKE_CONE and (l > Tune.SNAKE_FEELS or r.noise < Tune.NOISE_WALK): return false
	return l < 1.5 or course.sight(q.pos + Vector3(0, .45, 0), r.pos + Vector3(0, .25, 0))

func _snake_spots(q: Pred) -> Runner:
	var best := 1e9; var b: Runner = null; var far := Tune.SNAKE_SIGHT * Tune.NOISE_SPRINT
	for r in runners:
		if absf(r.pos.z - q.pos.z) > far or r.st != S.RUN: continue
		if r.safe > 0 or r.hunted[K.SNAKE] > 1 or r.hush > 0: continue
		var d := r.pos.distance_squared_to(q.pos)
		if d > best: continue
		if r.hidden():      # smelt out, if it stays put too long
			if r.bury_t > Tune.SNAKE_FINDS_AFTER and d < Tune.SNAKE_FINDS_WITHIN * Tune.SNAKE_FINDS_WITHIN: best = d; b = r
		elif _snake_sees(q, r): best = d; b = r
	return b

func _snake_hunts(q: Pred, r: Runner) -> void:
	q.target = r; q.st = 1; q.t = Tune.SNAKE_NOTICE; q.energy = rng.randf_range(Tune.SNAKE_CHASE_MIN, Tune.SNAKE_CHASE_MAX); q.lost = 0; q.phase = -1.0 if rng.randf() < .5 else 1.0
	q.sure = 3.0 if r.hidden() else 0.0; r.calm = 0.0; ev("hiss", q.pos, r.id)

## Lost it: nose about where it was last seen, then home.
func _snake_quits(q: Pred, search: bool) -> void:
	q.st = 7; q.t = Tune.SNAKE_SEARCH if search else 0.0
	if search: ev("lost", q.pos, q.target.id)
	else: q.target = null

## States: 0 watching its patch, 1 has noticed someone, 2 locked on and chasing,
## 3 rearing and striking, 4 wrapped round a catch, 5 gathering after a miss,
## 6 shadowing, 7 giving up: searching, then going home, 9 done for now.
func _snake(q: Pred) -> void:
	q.sure = maxf(0, q.sure - DT)
	match q.st:
		0:
			q.yaw = lerp_angle(q.yaw, q.face + sin(time * Tune.SNAKE_SWEEP_RATE + q.phase) * Tune.SNAKE_SWEEP, .08)
			if (tick + q.id) % 5 or q.t > 0: return
			var b := _snake_spots(q)
			if b: _snake_hunts(q, b)
		1:
			var r := q.target; _face(q, r.pos - q.pos, 9)
			if q.sure <= 0 and not _snake_sees(q, r, false): q.lost += DT
			if q.t <= 0:
				if r.st != S.RUN or q.lost > Tune.SNAKE_NOTICE * .5: _snake_quits(q, r.st == S.RUN)
				else: q.st = 2; q.lost = 0.0
		2:
			var r := q.target
			q.energy -= DT
			if r == null or r.st != S.RUN or q.energy <= 0 or r.pos.y < .3 and course.too_wet(-r.pos.z): _snake_quits(q, false); return
			var to := r.pos - q.pos; to.y = 0
			var l := to.length()
			if l > Tune.SNAKE_LOSES_AT: _snake_quits(q, false); return
			var seen := q.sure > 0 or not r.hidden() and ((tick + q.id) % 3 != 0 and q.lost <= 0 or _snake_sees(q, r, false))
			q.lost = 0.0 if seen else q.lost + DT
			if seen: q.aim = r.pos
			if r.hidden() and q.sure <= 0 or q.lost > Tune.SNAKE_FORGETS: _snake_quits(q, true); return
			# Aim ahead of the runner and to one side, closing in at the end
			var v := Vector3(r.vel.x, 0, r.vel.z); var vn := v.normalized()
			var goal := r.pos + v * clampf(l / 10.5, 0, .8) + Vector3(-vn.z, 0, vn.x) * q.phase * clampf(l - 2.0, 0, 1.7)
			_face(q, (goal if seen else q.aim) - q.pos, 7.5)
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			q.vel = f * lerpf(Tune.SNAKE_TIRED, Tune.SNAKE_FAST, clampf(q.energy / 4.0, 0, 1))
			_slide(q)
			if seen and l < Tune.SNAKE_STRIKE_AT and r.safe <= 0 and f.dot(to) > 0: q.st = 3; q.t = Tune.REAR_SECONDS; ev("windup", q.pos, r.id)
		3:      # nothing calls this off, digging included
			var r := q.target
			if q.t > Tune.LUNGE_SECONDS:   # head up, swaying, still sliding with its prey
				q.aim = r.pos + r.vel * (q.t * .85)
				_face(q, q.aim - q.pos, 14)
				var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw)); var gap := Vector2(q.aim.x - q.pos.x, q.aim.z - q.pos.z).length()
				q.vel = f * clampf((gap - 1.3) * 7.0, 0, 10.0); _slide(q)
			else:
				var g := Vector3(q.aim.x, course.height(q.aim.x, q.aim.z), q.aim.z)
				q.pos = q.pos.move_toward(g, 17.0 * DT)
			if q.t <= 0:
				ev("strike", q.pos, r.id)
				if r.st == S.RUN and r.safe <= 0 and not over_it(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.05 and absf(r.pos.y - q.pos.y) < 1.4:
					_take(q, r)
				else:
					if over_it(r): ev("near", r.pos, r.id, K.SNAKE)
					q.st = 5; q.t = .6; q.energy -= 1.0
		4:
			if q.extra:
				if q.t <= 0:
					if q.extra.st == Herd.H.TAKEN: q.extra.st = Herd.H.DOWN; q.extra.t = 0.0
					q.extra = null; q.st = 9; q.t = 6.0
			elif q.target == null or q.target.st != S.HELD: q.st = 9; q.t = 8.0; q.target = null
			else:
				q.aim = q.pos + Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * .35
				q.aim.y = course.height(q.aim.x, q.aim.z) + .06 + absf(sin(time * 17.0)) * .06
		5:
			if q.t <= 0: q.st = 2
		6:   # shadowing: level with its prey, off to one side, sliding in closer
			var r := q.target
			if r == null or r.st != S.RUN: _snake_quits(q, false); return
			q.aim = q.aim if r.hidden() else r.pos
			if r.hidden(): _snake_quits(q, true); return
			var near := lerpf(2.6, 6.2, clampf(q.t / 3.4, 0, 1)); var goal := r.pos + Vector3(q.phase * near, 0, -3.4 + r.vel.z * .25); var to := goal - q.pos
			if to.length() > 7.0: q.t += DT; q.energy -= DT      # still catching up
			if q.energy < 1.0: _snake_quits(q, false); return
			_face(q, to + Vector3(0, 0, r.vel.z * .5), 6.0); var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			q.vel = f * clampf(to.length() * 2.2 + 3.0, 2.0, 12.5); _slide(q)
			if q.t <= 0: q.st = 2; r.calm = 0.0; ev("hiss", q.pos, r.id)
		7:
			var goal := q.home; var spd := 4.2
			if q.t > 0: var a := time * 1.5 + q.id; goal = q.aim + Vector3(cos(a), 0, sin(a)) * (1.3 + sin(time * .9) * .7); spd = 3.4
			else:
				q.target = null
				if Vector2(q.pos.x - q.home.x, q.pos.z - q.home.z).length() < 1.2: q.st = 0; q.t = Tune.SNAKE_REST; return
			_face(q, goal - q.pos, 5.0); q.vel = Vector3(-sin(q.yaw), 0, -cos(q.yaw)) * spd; _slide(q)
			if (tick + q.id) % 5 == 0 and q.t < Tune.SNAKE_SEARCH - .8:
				var b := _snake_spots(q)
				if b: _snake_hunts(q, b)
		9:
			if q.t <= 0: _snake_quits(q, false)

func _slide(q: Pred) -> void:
	q.pos += q.vel * DT
	for k: Ground.Rock in course.rocks_near(-q.pos.z, q.pos.x):
		var d := Vector2(q.pos.x - k.pos.x, q.pos.z - k.pos.z); var l := d.length() + .001
		if l > k.r * 1.25 + .12: continue
		var e := k.edge(d.x, d.y) + .12
		if l < e: q.pos.x = k.pos.x + d.x / l * e; q.pos.z = k.pos.z + d.y / l * e
	if course.blocks: q.pos = course.shove(q.pos, .25)
	q.pos = course.fence(q.pos); q.pos.y = course.height(q.pos.x, q.pos.z)

## Can this bird make the runner out? Noise carries, rocks and slabs hide.
func _hawk_sees(q: Pred, r: Runner) -> bool: return not r.hidden() and not course.in_cover(r.pos) and course.sight(q.pos, r.pos + Vector3(0, .3, 0))

func _on_ring(q: Pred) -> Vector3: return q.home + Vector3(cos(q.phase) * Tune.HAWK_RING, Tune.HAWK_HEIGHT, sin(q.phase) * Tune.HAWK_RING)

func _hawk_quits(q: Pred, seen_off: bool) -> void:
	if seen_off: ev("balk", q.pos, q.target.id)
	q.st = 0; q.t = Tune.HAWK_REST; q.target = null

## States: 0 circling its ring, 1 has noticed someone, 5 locked on and screaming,
## 2 the dive, 3 climbing away, 4 carrying a catch.
func _hawk(q: Pred) -> void:
	match q.st:
		0:
			q.phase += DT * Tune.HAWK_PATROL_SPEED / Tune.HAWK_RING * q.face
			if _hawk_strays(q) and (tick + q.id) % 30 == 0: _ring(q, _pack + rng.randf_range(12.0, 110.0))
			var goal := _on_ring(q); _fly(q, goal, clampf(goal.distance_to(q.pos) * 1.6, 4.0, 19.0), 4.0)
			if q.t > 0 or time < 3.6 or (tick + q.id) % 6: return
			# Pressure follows the size of the pack: a frenzy early, picking off stragglers late
			var busy := 0
			for o in preds: if o.kind == K.HAWK and o.st in [1, 2, 4, 5]: busy += 1
			if busy > 0.2 + alive * Tune.HAWKS_AT_ONCE * _pressure() * weather.share("hawks"): return
			var r := _hawk_pick(q)
			if r: q.target = r; q.st = 1; q.t = Tune.HAWK_NOTICE; q.lost = 0.0; r.calm = 0.0; ev("notice", q.pos, r.id)
		1, 5:
			var r := q.target
			if r.st != S.RUN: _hawk_quits(q, false); return
			if (tick + q.id) % 3 == 0: q.lost = 0.0 if _hawk_sees(q, r) else q.lost + DT * 3.0
			if q.lost > Tune.HAWK_FORGETS or r.hidden(): _hawk_quits(q, true); return
			_fly(q, r.pos + Vector3(q.phase_x(), Tune.HAWK_HEIGHT - 1.0, -Tune.HAWK_LOCKS_FROM), Tune.HAWK_LINES_UP, 4.0)
			if q.t <= 0:
				if q.st == 1: q.st = 5; q.t = Tune.HAWK_LOCK; ev("screech", q.pos, r.id)
				else: q.st = 2; q.t = Tune.HAWK_STOOP; q.aim = r.pos; q.home = q.pos
		2:  # stoop: the shadow tracks you, then commits
			var r := q.target
			if q.t > .34 and (r.st == S.RUN or r.st == S.SWIM):
				q.aim = r.pos + Vector3(r.vel.x, 0, r.vel.z) * q.t * .92
				if course.in_cover(r.pos): q.st = 3; q.t = 2.0; ev("balk", q.pos, r.id); return
			var u := 1.0 - q.t / Tune.HAWK_STOOP; u = clampf(u * u * (3 - 2 * u), 0, 1)
			var np := q.home.lerp(q.aim + Vector3(0, .35, 0), u)
			q.vel = (np - q.pos) / DT; q.pos = np
			_face(q, q.vel, 14)
			if q.t <= 0:
				ev("swoop", q.pos, r.id)
				if catchable(r) and Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() < 1.05 and absf(r.pos.y - q.pos.y) < 1.8 and not r.under:
					_take(q, r)
				else:
					if course.firm(-q.pos.z): blast(q.pos, 0.0, 2.6, .10, K.HAWK, .55)
					if r.leap > 0: ev("near", r.pos, r.id, K.HAWK)
					q.st = 3; q.t = 2.0
		3:  # climb away
			var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
			_fly(q, q.pos + f * 14 + Vector3(0, 9, 0), 14.0, 2.5)
			if q.t <= 0: q.st = 0; q.t = rng.randf_range(.5, 1.5) * Tune.HAWK_REST; q.target = null; _ring(q, _pack + rng.randf_range(5.0, 90.0))
		4:  # carrying: labours at first, then gets away with you
			var v := q.target; var held := v.held_t if v else 2.6 - q.t
			var k := lerpf(Tune.BIRD_CLIMB_FROM, Tune.BIRD_CLIMB_TO, clampf(held / Tune.BIRD_CLIMB_AFTER, 0, 1)) if v == null or v.st == S.HELD else Tune.BIRD_CLIMB_TO
			if v and v.novice and v.grabs == 1 and v.st == S.HELD: k /= Tune.FIRST_EVER_TIME
			q.vel = q.vel.lerp(Vector3(-sin(q.yaw) * 7.0, k, -cos(q.yaw) * 7.0), .2); q.pos += q.vel * DT; q.pos.y = maxf(q.pos.y, course.height(q.pos.x, q.pos.z) + .8)
			q.aim = q.pos - Vector3(0, .42, 0)
			if q.extra:
				q.extra.prev = q.extra.pos; q.extra.pos = q.aim
				if q.t <= 0:
					if q.extra.st == Herd.H.TAKEN and herd: herd._place(q.extra, self)
					q.extra = null; q.st = 3; q.t = 3.0
			elif v == null or v.held_by != q or v.st == S.DEAD and q.t <= 0: q.st = 3; q.t = 3.0; q.target = null
			elif v.st == S.DEAD: v.pos = q.aim
		9:
			q.st = 3; q.t = 3.0

func _fly(q: Pred, goal: Vector3, spd: float, k: float) -> void:
	var v := (goal - q.pos).limit_length(1.0) * spd
	q.vel = q.vel.lerp(v, 1.0 - exp(-DT * k)); q.pos += q.vel * DT
	q.pos.y = maxf(q.pos.y, course.height(q.pos.x, q.pos.z) + 1.0)
	_face(q, q.vel, 5)

var _pack := 0.0             # how far the middle of the pack has got
var _climbers := 0           # on the beach's last climb, where the boulders are

func _hawk_pick(q: Pred) -> Runner:
	var best: Runner = null; var bs := 1.0
	for r in runners:
		if r.st != S.RUN or r.safe > 0 or r.hunted[K.HAWK] > 0 or r.hush > 0 or r.noise <= 0: continue
		var d := Vector2(r.pos.x - q.pos.x, r.pos.z - q.pos.z).length() / (Tune.HAWK_SIGHT * r.noise)
		if d < 1.0: d *= rng.randf_range(.5, 1.0)
		if d < bs and _hawk_sees(q, r): bs = d; best = r
	return best

func _swim_to(q: Pred, goal: Vector3, spd: float, turn: float, crest := .22) -> void:
	var to := goal - q.pos
	_face(q, to, turn)
	var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
	q.vel = q.vel.lerp(Vector3(f.x * spd, clampf(to.y * 2.0, -5, 5), f.z * spd), 1.0 - exp(-DT * 5))
	q.pos += q.vel * DT
	var g := course.height(q.pos.x, q.pos.z) + .55
	if q.pos.y < g: q.pos.y = g
	var top := course.sea(q.pos.x, q.pos.z, time) - crest
	if q.pos.y > top: q.pos.y = top
	if g > -.5: q.pos += (q.home - q.pos).normalized() * 9.0 * DT

func _prey(q: Pred, reach: float) -> Runner:
	reach *= keen; var best := reach * reach; var b: Runner = null
	for r in runners:
		if r.st != S.SWIM or r.safe > 0 or r.hunted[q.kind] > 0: continue
		if q.kind != K.EEL and q.pos.z > r.pos.z + Tune.SEA_FROM_BEHIND: continue      # it lets those already past it go
		var d := r.pos.distance_squared_to(q.pos)
		if r.under: d *= 1.5
		if r.input.sprint: d *= .75
		if d < best: best = d; b = r
	return b

func _patrol(q: Pred, spd: float) -> void:
	q.phase += DT * .35
	_swim_to(q, q.home + Vector3(cos(q.phase) * 14, sin(q.phase * 1.7) * .8, sin(q.phase) * 8), spd, 2.0)

## A shark shows itself first. 1: fin up, circling in front of you. 5: it goes
## down and passes beneath you, a dark shape. 2: it turns and charges. 4: it has
## someone, and that is that.
func _shark(q: Pred) -> void:
	match q.st:
		0:
			_patrol(q, 4.0)
			if q.t <= 0 and (tick + q.id) % 6 == 0:
				var r := _prey(q, 21.0)
				if r: q.target = r; q.st = 1; q.t = rng.randf_range(Tune.SHARK_FIN_MIN, Tune.SHARK_FIN_MAX); q.phase = -1.0 if q.pos.x < r.pos.x else 1.0; r.warn[K.SHARK] = time; ev("shark", q.pos, r.id)
		1:
			var r := q.target
			if r.st != S.SWIM: q.st = 0; q.t = 1.8; q.target = null; return
			var a := minf(q.t * 1.5, 1.3) * q.phase       # never works round behind you
			var goal := r.pos + Vector3(sin(a) * 7.5, 0, -cos(a) * 6.0 - 2.0) + r.vel * .5
			goal.y = course.sea(q.pos.x, q.pos.z, time)
			_swim_to(q, goal, 9.0, 4.5, .30)
			if q.t <= 0:
				q.st = 5; q.t = Tune.SHARK_UNDER; q.home.y = -2.4; q.aim = Vector3(-4.0 * signf(q.pos.x - r.pos.x + .01), 0, -6.0); ev("beneath", q.pos, r.id)
		5:
			var r := q.target
			if r.st != S.SWIM: q.st = 0; q.t = 1.8; q.target = null; return
			var u := 1.0 - q.t / Tune.SHARK_UNDER; var goal := r.pos + q.aim * (u * 1.9 - .55); goal.y = minf(r.pos.y, 0.0) - 2.3
			_swim_to(q, goal, 11.0, 6.0)
			if q.t <= 0: q.st = 2; q.t = 2.6; ev("charge", q.pos, r.id)
		2:
			var r := q.target
			if r.st != S.SWIM or q.t <= 0: q.st = 0; q.t = 2.6; q.target = null; return
			var l := r.pos.distance_to(q.pos)
			# Fast in a line but slow to turn: a late sidestep beats it
			_swim_to(q, r.pos + r.vel * .2, Tune.SHARK_CHARGE, 5.5 if l > 5 else 1.5)
			if l < 1.35: strike_dead(r, K.SHARK, q)
			elif r.leap > 0 and l < 2.4 and q.vel.dot(r.pos - q.pos) < 0: ev("near", r.pos, r.id, q.kind); q.st = 0; q.t = 2.8; q.target = null
		4: _thrash(q)

## The same two, when it is a bird that has come into their water. 7: a fin, or a
## great splash, close by. 8: it comes. 9: it has it. A bird that is off and up in
## time gets away.
func _after_bird(q: Pred) -> bool:
	if q.fowl == null:
		if q.st != 0 or q.t > 0 or (tick + q.id) % 3: return false
		var near := Tune.BIRD_SEA_SMELLS
		for o in birds:
			var d := o.pos.distance_to(q.pos)
			if d < near and o.st in [6, 7] and not preds.any(func(p): return p.fowl == o): near = d; q.fowl = o
		if q.fowl == null: return false
		q.st = 7; q.t = Tune.BIRD_SEA_WARNS; q.phase = -1.0 if q.pos.x < q.fowl.pos.x else 1.0; ev("sea_bird", q.pos, -1, q.fowl.id); return true
	var o := q.fowl; var b: HawkBody = o.body
	if q.st == 9:
		q.yaw += sin(time * 15.0) * .16; q.pos.y = lerpf(q.pos.y, course.sea(q.pos.x, q.pos.z, time) - .75, .1)
		if q.t <= 0: q.st = 0; q.t = 5.0; q.fowl = null
		return true
	if not b.wet(self, o) or q.st == 8 and q.t <= 0: q.st = 0; q.t = 2.5; q.fowl = null; return true
	if q.st == 7:
		var goal := o.pos + Vector3(-sin(o.yaw), 0, -cos(o.yaw)) * 5.0 + Vector3(q.phase * 3.0, 0, 0); goal.y = course.sea(q.pos.x, q.pos.z, time)
		_swim_to(q, goal, 9.0, 5.0, .30 if q.kind == K.SHARK else -.2)
		if q.t <= 0: q.st = 8; q.t = 2.6; ev("sea_rush", q.pos, -1, o.id)
	else:
		_swim_to(q, o.pos, Tune.SHARK_CHARGE if q.kind == K.SHARK else Tune.SEALION_CHARGE, 6.0)
		if q.pos.distance_to(o.pos) < Tune.BIRD_SEA_REACH: ev("bite", o.pos, -1, q.kind); b.die(self, o, q.kind, true); q.st = 9; q.t = 1.5
	return true

## A bird loses whatever it has hold of, alive or dead.
func let_go(q: Pred) -> void:
	var r := q.target; q.target = null
	if q.extra: q.extra.st = Herd.H.DOWN; q.extra.t = 0.0; q.extra = null
	if r == null or r.held_by != q: return
	r.held_by = null
	if r.st != S.HELD: return
	r.st = S.RUN; r.safe = Tune.SAFE_AFTER_ESCAPE; r.vel = Vector3(q.vel.x * .5, 0, q.vel.z * .5); r.leap = 0.0; r.peak = r.pos.y; r.drop = maxf(r.pos.y - HawkBody.floor_at(self, r.pos.x, r.pos.z), .1); ev("escape", r.pos, r.id, K.HAWK)

## Where a bird stands among the others: most eaten first.
func bird_place(q: Pred) -> int: return 1 + birds.filter(func(o): return o.body.eaten > q.body.eaten).size()
## What is after this bird just now.
func bird_foes(q: Pred) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for g in guns: if g.st == 1 and g.bird == q: o.append(g.pos + Gunner.UP)
	for p in preds: if p.fowl == q and p.st in [7, 8]: o.append(p.pos)
	return o

## One shake and away with it.
func _thrash(q: Pred) -> void:
	if q.t <= 0 or q.target == null: q.st = 0; q.t = 5.0; q.target = null; return
	q.yaw += sin(time * 15.0) * .16
	q.pos.y = lerpf(q.pos.y, course.sea(q.pos.x, q.pos.z, time) - .75 + sin(time * 6.0) * .35, .1)
	q.aim = q.pos + Vector3(-sin(q.yaw), .02, -cos(q.yaw)) * (2.35 if q.kind == K.SHARK else 1.7)
	if q.target.held_by == q: q.target.pos = q.aim

func _eel(q: Pred) -> void:
	match q.st:
		0:
			q.pos = q.home
			if (tick + q.id) % 4: return
			var r := _prey(q, 3.6)
			if r and q.t <= 0: q.target = r; q.st = 1; q.t = .8; ev("hiss", q.pos, r.id)
		1:
			var r := q.target
			_face(q, r.pos - q.pos, 14)
			# Leans out with its jaws open, then goes
			q.pos = q.pos.lerp(q.home + (r.pos - q.home).normalized() * .9, .12) if q.t > .26 else q.pos.lerp(r.pos, .34)
			if q.pos.distance_to(q.home) > 4.2: q.st = 9; q.t = 1.0; return
			if q.t <= 0:
				if catchable(r) and r.pos.distance_to(q.pos) < 1.3: _grab(q, r)
				else: q.st = 9; q.t = 1.6
		4:
			if q.target == null or q.target.st != S.HELD: q.st = 9; q.t = 7.0; q.target = null
			else: q.pos = q.pos.lerp(q.home, .05); q.aim = q.pos + Vector3(-sin(q.yaw), 0.05, -cos(q.yaw)) * .5
		9:
			q.pos = q.pos.lerp(q.home, .12)
			if q.t <= 0: q.st = 0; q.t = 1.0

## A sea lion crashes through the surface first, and everything near it bolts. 5: that
## splash. 1: the rush. 4: it has someone.
func _sealion(q: Pred) -> void:
	match q.st:
		0:
			_patrol(q, 5.5)
			if q.t <= 0 and (tick + q.id) % 6 == 0:
				var r := _prey(q, 15.0)
				if r: q.target = r; q.st = 5; q.t = Tune.SEALION_WARNS; r.warn[K.SEALION] = time; ev("bark", q.pos, r.id); _scatter(q)
		5:
			var r := q.target
			if r.st != S.SWIM: q.st = 0; q.t = 2.0; q.target = null; return
			var top := course.sea(q.pos.x, q.pos.z, time); var a := q.t * 7.0      # porpoising up ahead of you, where you can see it
			var W := r.pos + r.vel * .4 + Vector3(signf(q.pos.x - r.pos.x) * 3.0, 0, -Tune.SEALION_SHOWS_AHEAD); W.y = top - .2 + sin(a) * .5
			_swim_to(q, W, r.vel.length() + Tune.SEALION_KEEPS_UP, 6.0, -.35)
			if q.t <= 0: q.st = 1; q.t = 3.6
		1:
			var r := q.target
			if r.st != S.SWIM or q.t <= 0: q.st = 0; q.t = 2.0; q.target = null; return
			var l := r.pos.distance_to(q.pos)
			_swim_to(q, r.pos + r.vel * .25, Tune.SEALION_CHARGE, 4.0 if l > 3.5 else 2.2)
			if l < 1.4: strike_dead(r, K.SEALION, q)
			elif r.leap > 0 and l < 2.4 and q.vel.dot(r.pos - q.pos) < 0: ev("near", r.pos, r.id, q.kind); q.st = 0; q.t = 2.4; q.target = null
		4: _thrash(q)

func _scatter(q: Pred) -> void:
	for r in runners:
		if r.st == S.SWIM and r.pos.distance_squared_to(q.pos) < Tune.SCATTER_WITHIN * Tune.SCATTER_WITHIN: r.scare = 1.1; r.scare_from = q.pos
	if herd: herd.scatter(q.pos)

## Threats closing on one runner, for HUD warnings.
func threats(r: Runner) -> Array[Pred]:
	var o: Array[Pred] = []
	for q in preds:
		if q.target == r and (q.st in [1, 2, 3, 5] or q.st in [6, 7] and q.kind == K.SNAKE): o.append(q)
	return o

## How far along a hunter is, whatever it is: 0 nothing, 1 has noticed someone,
## 2 locked on, 3 attacking.
func hunting(q: Pred) -> int:
	if q.target == null: return 0
	match q.kind:
		K.HAWK: return [0, 1, 3, 0, 0, 2, 0, 0, 0, 0, 0][q.st]
		K.SNAKE: return [0, 1, 2, 3, 0, 0, 2, 0, 0, 0][q.st]
		K.SHARK: return [0, 2, 3, 0, 0, 2, 0, 0, 0, 0][q.st]
		K.EEL: return (3 if q.t < .26 else 2) if q.st == 1 else 0
		K.SEALION: return [0, 3, 0, 0, 0, 2, 0, 0, 0, 0][q.st]
		K.CAT: return [0, 1, 2, 3, 0, 0, 0, 0, 0, 0][q.st]
	return 0

func ranking(r: Runner) -> int:
	if not mortal or goal.kind != Goal.Kind.REACH: return goal.rank(self, r)
	if r.st == S.DONE or r.st == S.DEAD: return r.place
	var n := finished + 1
	for o in runners:
		if o != r and o.st != S.DEAD and o.st != S.DONE and o.pos.z < r.pos.z: n += 1
	return n
