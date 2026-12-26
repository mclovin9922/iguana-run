class_name Herd extends RefCounted
## The rest of the hatch: a stream of nameless lizards that keeps flowing past
## one player, however long they are held up. They are not seats in the match
## and nobody else sees them, so an online client runs its own. They block,
## get shoved, and die in place of named players.

const N := 230
var count := N                    # smaller in the browser
const DT := MatchSim.DT
enum H { RUN, DOWN, CARRIED }

class Ex:
	var id := 0
	var st := 0
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var speed := 8.0
	var lane := 0.0
	var t := 0.0
	var swim := false
	var air := 0.0
	var by := -1

## A bird coming down on the crowd.
class Strike:
	var t := -1.0
	var from := Vector3.ZERO
	var aim := Vector3.ZERO
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var prey: Ex = null

const DIVE := .95
var all: Array[Ex] = []
var strikes: Array[Strike] = []
var focus: MatchSim.Runner
var rng := RandomNumberGenerator.new()
var next := 1.6

func _init(f: MatchSim.Runner, sim: MatchSim, n := N) -> void:
	focus = f; count = n; rng.seed = 77
	for i in count:
		var e := Ex.new(); e.id = i; all.append(e); _place(e, sim, true)
	for i in 5: strikes.append(Strike.new())

## Most join from behind the player and overtake. A few dig out ahead.
func _place(e: Ex, sim: MatchSim, first := false) -> void:
	var fp := -focus.pos.z; var p: float
	if first: p = rng.randf_range(-7.0, 58.0)
	elif rng.randf() < .80: p = fp - rng.randf_range(15.0, 27.0)
	else: p = fp + rng.randf_range(44.0, 60.0)
	if p > Course.FINISH - 4.0: p = fp - rng.randf_range(15.0, 27.0)
	p = maxf(p, rng.randf_range(-7.0, 1.0))
	var x := clampf(focus.pos.x + rng.randfn(0.0, 13.0), -Course.HALF_W + 1, Course.HALF_W - 1)
	e.pos = Vector3(x, sim.course.height(x, -p), -p); e.prev = e.pos; e.st = H.RUN; e.t = 0; e.air = 0; e.by = -1
	e.speed = rng.randf_range(6.6, 10.4); e.lane = clampf(x + rng.randf_range(-9, 9), -40, 40); e.yaw = 0; e.vel = Vector3(0, 0, -e.speed); e.swim = false

func step(sim: MatchSim) -> void:
	var c := sim.course; var fp := -focus.pos.z
	var solid := focus.st in [MatchSim.S.RUN, MatchSim.S.SWIM]
	for e in all:
		e.prev = e.pos; e.t += DT
		if e.st == H.CARRIED: continue
		var p := -e.pos.z
		if p < fp - 30.0 or p > fp + 66.0 or e.st == H.DOWN and e.t > 6.0 or p > Course.FINISH + 8.0 + e.id % 9: _place(e, sim); continue
		var g := c.height(e.pos.x, e.pos.z)
		if e.st == H.RUN and (sim.tick + e.id) % 4 == 0: _steer(e, sim, p, g)
		if e.air > 0:
			e.air -= DT; e.vel.y -= 16.0 * DT; e.pos += e.vel * DT
			if e.pos.y <= g: e.pos.y = g; e.air = 0
			continue
		if e.st == H.DOWN: continue
		e.pos.x += e.vel.x * DT; e.pos.z += e.vel.z * DT
		e.yaw = lerp_angle(e.yaw, MatchSim.dir_yaw(e.vel.x, e.vel.z), .22)
		e.pos.y = Course.water(e.pos.x, e.pos.z, sim.time) - .16 if e.swim else g
		var dx := e.pos.x - focus.pos.x; var dz := e.pos.z - focus.pos.z; var d2 := dx * dx + dz * dz
		if solid and d2 < .62 and absf(e.pos.y - focus.pos.y) < .7: _bump(e, sim, dx, dz, sqrt(d2))
	_strikes(sim)

func _steer(e: Ex, sim: MatchSim, p: float, g: float) -> void:
	var c := sim.course
	e.swim = p > Course.LAVA and Course.water(e.pos.x, e.pos.z, sim.time) - g > .45
	var way := c.way(e.lane, p); var w := Vector2(clampf((way - e.pos.x) * .16, -.9, .9), 1.0)
	for k: Course.Rock in c.rocks_near(p + 2.0):
		var dp := -k.pos.z - p; var dx := k.pos.x - e.pos.x; var a := absf(dx)
		if dp > -k.r and dp < k.r + 3.0 and a < k.r + .6: w.x += (-1.0 if dx > 0 else 1.0) * (1.6 if a < k.r else .7)
		var l := sqrt(dx * dx + dp * dp)
		if l < k.r * .9 + .2: e.pos.x -= dx / (l + .01) * .5; e.pos.z += dp / (l + .01) * .5
	if not e.swim and c.trunk_hit(e.pos + e.vel * .2, .2) != Vector3.ZERO: e.air = 1.0; e.vel.y = 4.4; e.pos.y += .05
	if sim.hunter.st > 0:
		var ax := e.pos.x - sim.hunter.aim.x; var az := e.pos.z - sim.hunter.aim.z
		if ax * ax + az * az < 30.0: w.x += signf(ax) * 1.4
	w = w.normalized() * (5.6 if e.swim else e.speed)
	e.vel.x = lerpf(e.vel.x, w.x, .4); e.vel.z = lerpf(e.vel.z, -w.y, .4)

func _bump(e: Ex, sim: MatchSim, dx: float, dz: float, d: float) -> void:
	var nx := dx / (d + .01); var nz := dz / (d + .01); var k := MatchSim.BODY - d
	e.pos.x += nx * k * .6; e.pos.z += nz * k * .6; focus.pos.x -= nx * k * .4; focus.pos.z -= nz * k * .4
	var into := (focus.vel.x - e.vel.x) * nx + (focus.vel.z - e.vel.z) * nz
	if into > 0:
		focus.vel.x -= nx * into * .35; focus.vel.z -= nz * into * .35; e.vel.x += nx * into * .8; e.vel.z += nz * into * .8
	if into > 2.2 and focus.bump <= 0:
		focus.bump = .5; sim.ev("bump", (e.pos + focus.pos) * .5, focus.id, -1)
		if into > 5.5 and not e.swim: e.st = H.DOWN; e.t = 4.6; e.air = .5; e.vel = Vector3(nx * 5, 3.0, nz * 5); e.pos.y += .05

func blast(at: Vector3, kill_r: float, hurt_r: float, power: float) -> void:
	for e in all:
		if e.st == H.CARRIED: continue
		var d := Vector3(e.pos.x - at.x, 0, e.pos.z - at.z); var l := d.length()
		if l > hurt_r or absf(e.pos.y - at.y) > 3.0: continue
		var k := 1.0 - l / hurt_r; d /= l + .1
		e.vel = d * 10.0 * (.4 + k) * power + Vector3(0, (3.0 + 7.0 * k) * power, 0); e.air = 2.0; e.pos.y += .06; e.t = 0
		if l < kill_r + hurt_r * .35: e.st = H.DOWN

## Birds hitting the crowd near the player, close enough to feel and never on them.
func _strikes(sim: MatchSim) -> void:
	next -= DT; var dry := focus.st == MatchSim.S.RUN or focus.st == MatchSim.S.NEST
	if next <= 0:
		next = rng.randf_range(1.0, 2.5)
		for s in strikes:
			if s.t >= 0 or not dry: continue
			var pick: Ex = null
			for k in 24:
				var e := all[rng.randi() % count]; var d := e.pos.distance_to(focus.pos); var ahead := focus.pos.z - e.pos.z
				if e.st == H.RUN and not e.swim and ahead > 3.0 and d > 5.5 and d < 30.0 and not sim.course.in_cover(e.pos): pick = e; break
			if pick:
				s.t = 0; s.prey = pick; s.aim = pick.pos + pick.vel * DIVE; s.aim.y = sim.course.height(s.aim.x, s.aim.z)
				s.from = s.aim + Vector3(rng.randf_range(-9, 9), 19, rng.randf_range(-13, -3)); s.pos = s.from; s.prev = s.from; sim.ev("screech", s.pos)
			break
	for s in strikes:
		if s.t < 0: continue
		s.prev = s.pos; var was := s.t; s.t += DT
		if s.t < DIVE: var u := s.t / DIVE; s.pos = s.from.lerp(s.aim + Vector3(0, .4, 0), u * u * .6 + u * .4)
		else:
			if was < DIVE:
				sim.ev("blast", s.aim, -1, MatchSim.K.HAWK)
				var e := s.prey
				if e.st == H.RUN and e.pos.distance_to(s.aim) < 3.0: e.st = H.CARRIED; e.by = strikes.find(s); sim.ev("snatch", s.aim, -1, e.id)
				else: s.prey = null
				blast(s.aim, .6, 2.6, .8); s.vel = Vector3((s.aim.x - s.from.x) * .5, 5.0, 8.0)
			s.vel.y += 6.0 * DT; s.pos += s.vel * DT
			if s.prey: s.prey.pos = s.pos - Vector3(0, .62, 0); s.prey.yaw += .2
			if s.t > DIVE + 2.6:
				s.t = -1
				if s.prey: _place(s.prey, sim); s.prey = null
