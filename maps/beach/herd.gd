class_name Herd extends RefCounted
## The rest of the hatch: a stream of nameless lizards that keeps flowing past
## one player, however long they are held up. They are not seats in the match
## and nobody else sees them, so an online client runs its own. They block,
## get shoved, and die in place of named players.

const N := 130
var count := N                    # smaller in the browser
const DT := MatchSim.DT
enum H { RUN, DOWN, CARRIED, ROLLED, TAKEN }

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
	var gait := 0.0            # where it is in its stride; only the view uses this
	var swim := false
	var air := 0.0
	var by := -1
	var holder: MatchSim.Runner = null   # who has rolled us onto them
	var scare := 0.0
	var from := Vector3.ZERO

## A bird coming down on the crowd.
class Strike:
	var t := -1.0
	var from := Vector3.ZERO
	var aim := Vector3.ZERO
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var prey: Ex = null

## Something falling out of the sky that is not alive.
class Shell:
	var t := -1.0
	var at := Vector3.ZERO

const FALL := 1.25
var shells: Array[Shell] = []
var barrage := 4.0
const DIVE := .95
var all: Array[Ex] = []
var strikes: Array[Strike] = []
var focus: MatchSim.Runner
var rng := RandomNumberGenerator.new()
var next := 1.6
var pal: Ex                       # your brother, hatched next to you
var pal_st := 0                   # 0 with you, 1 gone

func _init(f: MatchSim.Runner, sim: MatchSim, n := N) -> void:
	if f == null: return                    # an empty one, for a replay to fill
	focus = f; count = n; rng.seed = 77
	for i in count:
		var e := Ex.new(); e.id = i; all.append(e); _place(e, sim, true)
	pal = all[0]; pal.pos = f.pos + Vector3(1.5, 0, -1.2); pal.prev = pal.pos; pal.speed = 7.0
	for i in 4: shells.append(Shell.new())
	for i in 5: strikes.append(Strike.new())

## Most join from behind the player and overtake. A few dig out ahead.
func _place(e: Ex, sim: MatchSim, first := false) -> void:
	var fp := -focus.pos.z; var p: float
	if first: p = rng.randf_range(-7.0, 58.0)
	elif rng.randf() < .80: p = fp - rng.randf_range(15.0, 27.0)
	else: p = fp + rng.randf_range(44.0, 60.0)
	if p > Course.FINISH - 4.0: p = fp - rng.randf_range(15.0, 27.0)
	p = maxf(p, rng.randf_range(-7.0, 1.0))
	var x := clampf(focus.pos.x + rng.randfn(0.0, 13.0), 1.0 - Course.half(p), Course.half(p) - 1.0)
	e.pos = Vector3(x, _c(sim).height(x, -p), -p); e.prev = e.pos; e.st = H.RUN; e.t = 0; e.air = 0; e.by = -1
	e.speed = rng.randf_range(6.0, 9.6); e.lane = clampf(x + rng.randf_range(-9, 9), 4.0 - Course.half(p), Course.half(p) - 4.0); e.yaw = 0; e.vel = Vector3(0, 0, -e.speed); e.swim = false

## The crowd thins the further you get.
func wanted() -> int: return int(count * lerpf(1.0, .30, smoothstep(30.0, 480.0, -focus.pos.z)))

## True once it is time for the hunter to pick him off, with you watching.
func doomed(sim: MatchSim) -> bool:
	return pal_st == 0 and focus.star and focus.st == MatchSim.S.RUN and focus.hush <= 0 and -focus.pos.z > Course.OPEN + 12.0 and -focus.pos.z < Course.LAVA - 40.0 and pal.st == H.RUN and pal.pos.distance_to(focus.pos) < 9.0

func lose(sim: MatchSim, at: Vector3) -> void:
	pal_st = 1; pal.pos = at + Vector3(.2, 0, .5); sim.ev("brother", pal.pos, focus.id)

func _follow(sim: MatchSim) -> void:
	var e := pal; var k := focus.pos + Vector3(-1.7 if focus.pos.x > 0 else 1.7, 0, -2.3) - e.pos
	if e.st != H.RUN or absf(k.z) > 26.0 or absf(k.x) > 26.0:
		e.st = H.RUN; e.air = 0; e.pos = Vector3(focus.pos.x + 1.6, 0, focus.pos.z + 6.0); e.pos.y = _c(sim).height(e.pos.x, e.pos.z); e.prev = e.pos
	e.lane = e.pos.x + k.x; e.speed = clampf(Vector2(focus.vel.x, focus.vel.z).length() - k.z * 1.6, 1.2, 12.5)
	if sim.hunter.pal: e.speed = 9.0

func step(sim: MatchSim) -> void:
	if pal_st == 0: _follow(sim)
	var room := wanted()
	var c := _c(sim); var fp := -focus.pos.z
	var solid := focus.st in [MatchSim.S.RUN, MatchSim.S.SWIM] and focus.bury < .6
	for e in all:
		e.prev = e.pos; e.t += DT
		e.scare -= DT
		if e.st == H.CARRIED or e.st == H.TAKEN: continue
		if e.st == H.ROLLED:
			var by := e.holder
			if by and by.mate == e and by.st == MatchSim.S.RUN: e.pos = e.pos.lerp(by.pos + Vector3(0, .17, 0), .3); e.yaw = lerp_angle(e.yaw, by.yaw, .2); e.vel = Vector3.ZERO; continue
			e.st = H.RUN; e.holder = null
		var p := -e.pos.z
		if e.id >= room and (p < fp - 6.0 or e.pos.y < -50.0): e.pos.y = -80.0; e.prev = e.pos; e.st = H.DOWN; e.t = 0; continue
		if e == pal and pal_st == 0 and e.st == H.RUN: pass
		elif p < fp - 30.0 or p > fp + 66.0 or e.st == H.DOWN and e.t > 6.0 or p > Course.FINISH + 8.0 + e.id % 9: _place(e, sim); continue
		var g := c.height(e.pos.x, e.pos.z)
		if e.st == H.RUN and (sim.tick + e.id) % 4 == 0: _steer(e, sim, p, g)
		if e.air > 0:
			e.air -= DT; e.vel.y -= 16.0 * DT; e.pos = c.fence(e.pos + e.vel * DT)
			if e.pos.y <= g: e.pos.y = g; e.air = 0
			continue
		if e.st == H.DOWN: continue
		e.pos.x += e.vel.x * DT; e.pos.z += e.vel.z * DT; e.pos = c.fence(e.pos)
		e.yaw = lerp_angle(e.yaw, MatchSim.dir_yaw(e.vel.x, e.vel.z), .22)
		e.pos.y = Course.water(e.pos.x, e.pos.z, sim.time) - .16 if e.swim else g
		var dx := e.pos.x - focus.pos.x; var dz := e.pos.z - focus.pos.z; var d2 := dx * dx + dz * dz
		if solid and d2 < .62 and absf(e.pos.y - focus.pos.y) < .7: _bump(e, sim, dx, dz, sqrt(d2))
	_press(sim); _strikes(sim); _shells(sim)

func _steer(e: Ex, sim: MatchSim, p: float, g: float) -> void:
	var c := _c(sim)
	e.swim = p > Course.LAVA and Course.water(e.pos.x, e.pos.z, sim.time) - g > .45
	var way := c.way(e.lane, p); var w := Vector2(clampf((way - e.pos.x) * .16, -.9, .9), 1.0)
	for k: Ground.Rock in c.rocks_near(p + 2.0, e.pos.x):
		var dp := -k.pos.z - p; var dx := k.pos.x - e.pos.x; var a := absf(dx)
		if dp > -k.r and dp < k.r + 3.0 and a < k.r + .6: w.x += (-1.0 if dx > 0 else 1.0) * (1.6 if a < k.r else .7)
		var l := sqrt(dx * dx + dp * dp)
		if l < k.r * .9 + .2: e.pos.x -= dx / (l + .01) * .5; e.pos.z += dp / (l + .01) * .5
	var step := c.height(e.pos.x + e.vel.x * .15, e.pos.z + e.vel.z * .15) - g
	if not e.swim and absf(step) > .4 and p < Course.LAVA and e.id % 3: e.air = 1.0; e.vel.y = 4.4; e.pos.y += .05
	elif not e.swim and c.trunk_hit(e.pos + e.vel * .2, .2) != Vector3.ZERO: e.air = 1.0; e.vel.y = 4.4; e.pos.y += .05
	if sim.hunter.st > 0:
		var ax := e.pos.x - sim.hunter.aim.x; var az := e.pos.z - sim.hunter.aim.z
		if ax * ax + az * az < 30.0: w.x += signf(ax) * 1.4
	if e == pal and pal_st == 0: w.x = clampf((e.lane - e.pos.x) * .35, -1, 1) + (w.x - clampf((way - e.pos.x) * .16, -.9, .9)) * .5
	if e.scare > 0 and e.swim: w = Vector2(e.pos.x - e.from.x, e.from.z - e.pos.z).normalized() * 1.4 + Vector2(0, .5)
	w = w.normalized() * ((8.0 if e.scare > 0 else 5.6) if e.swim else e.speed)
	e.vel.x = lerpf(e.vel.x, w.x, .4); e.vel.z = lerpf(e.vel.z, -w.y, .4)

## Every body in the crowd takes up room: longer than it is wide, and a kill takes more.
func _press(sim: MatchSim) -> void:
	var cells := {}
	for r in sim.runners:
		var pin := sim.pinned(r)
		if (pin or r.st == MatchSim.S.RUN or r.st == MatchSim.S.SWIM) and r.bury < .6 and r.pos.distance_squared_to(focus.pos) < 1600.0: cells.get_or_add(Vector2i(floori(r.pos.x), floori(r.pos.z)), []).append([r.pos, 1.0 if pin else 0.0, -1])
	for e in all: if e.st in [H.RUN, H.DOWN] and e.pos.y > -50.0: cells.get_or_add(Vector2i(floori(e.pos.x), floori(e.pos.z)), []).append([e.pos, .7 if e.st == H.DOWN else 0.0, e.id])
	for e in all:
		if (e.id + sim.tick) % 2 or e.st != H.RUN or e.air > 0 or e.pos.y < -50.0: continue
		var cx := floori(e.pos.x); var cz := floori(e.pos.z); var px := 0.0; var pz := 0.0
		for ax in [-1, 0, 1]: for az in [-1, 0, 1]:
			for o in cells.get(Vector2i(cx + ax, cz + az), []):
				if o[2] == e.id: continue
				var dx: float = e.pos.x - o[0].x; var dz: float = e.pos.z - o[0].z; var still: float = o[1]; var q := dz if still > .9 else dz * .55; var room: float = .95 if still > .9 else .56
				var d := sqrt(dx * dx + q * q)
				if d < room: var k := (room - d) * (.6 if still else .35) / (d + .02); px += dx * k + (.03 if dx > 0 or dx == 0 and e.id % 2 else -.03); pz += q * k * .6
		if px or pz: e.pos.x += clampf(px, -.16, .16); e.pos.z += clampf(pz, -.12, .12); e.vel.x += clampf(px, -.16, .16) * 6.0

func _bump(e: Ex, sim: MatchSim, dx: float, dz: float, d: float) -> void:
	if focus.roll_t > 0 or focus.rolled_by: return
	var nx := dx / (d + .01); var nz := dz / (d + .01); var k := Tune.BODY - d
	e.pos.x += nx * k * .6; e.pos.z += nz * k * .6; focus.pos.x -= nx * k * .4; focus.pos.z -= nz * k * .4
	var into := (focus.vel.x - e.vel.x) * nx + (focus.vel.z - e.vel.z) * nz
	if into > 0:
		focus.vel.x -= nx * into * .35; focus.vel.z -= nz * into * .35; e.vel.x += nx * into * .8; e.vel.z += nz * into * .8
	if into > 2.2 and focus.bump <= 0:
		focus.bump = .5; sim.ev("bump", (e.pos + focus.pos) * .5, focus.id, -1)
		if into > 5.5 and not e.swim: e.st = H.DOWN; e.t = 4.6; e.air = .5; e.vel = Vector3(nx * 5, 3.0, nz * 5); e.pos.y += .05

func blast(at: Vector3, kill_r: float, hurt_r: float, power: float) -> void:
	for e in all:
		if not e.st in [H.RUN, H.DOWN] or e.pos.y < -50.0: continue
		var d := Vector3(e.pos.x - at.x, 0, e.pos.z - at.z); var l := d.length()
		if l > hurt_r or absf(e.pos.y - at.y) > 3.0: continue
		var k := 1.0 - l / hurt_r; d /= l + .1
		e.vel = d * 10.0 * (.4 + k) * power + Vector3(0, (3.0 + 7.0 * k) * power, 0); e.air = 2.0; e.pos.y += .06; e.t = 0
		if l < kill_r + hurt_r * .35: e.st = H.DOWN

func scatter(at: Vector3) -> void:
	for e in all: if e.swim and e.pos.distance_squared_to(at) < Tune.SCATTER_WITHIN * Tune.SCATTER_WITHIN: e.scare = 1.1; e.from = at

## The beach is being shelled. They walk in from ahead and to the sides, and
## you have the length of the whistle to be somewhere else.
func _shells(sim: MatchSim) -> void:
	barrage -= DT; var p := -focus.pos.z
	if barrage <= 0:
		barrage = rng.randf_range(1.3, 3.8)
		if focus.hush > 0: barrage = focus.hush + .5
		elif focus.st == MatchSim.S.RUN and p > 14.0 and p < Course.LAVA + 8.0:
			for s in shells:
				if s.t >= 0: continue
				var a := rng.randf_range(-.62, .62); var d := rng.randf_range(5.0, 24.0) if rng.randf() < .8 else rng.randf_range(2.0, 5.0)
				var x := focus.pos.x + sin(a) * d; var z := focus.pos.z + focus.vel.z * FALL - cos(a) * d
				if absf(x) > Course.half(-z) - 2.0 or -z > Course.LAVA + 14.0: break
				s.t = 0.0; s.at = Vector3(x, _c(sim).height(x, z), z); sim.ev("shell", s.at, focus.id); break
	for s in shells:
		if s.t < 0: continue
		s.t += DT
		if s.t >= FALL: s.t = -1.0; sim.blast(s.at, 1.25, 4.4, .38, MatchSim.K.SHELL, 1.1)

## Birds hitting the crowd near the player, close enough to feel and never on them.
func _strikes(sim: MatchSim) -> void:
	next -= DT; var dry := focus.st == MatchSim.S.RUN or focus.st == MatchSim.S.NEST
	if next <= 0:
		next = rng.randf_range(1.6, 3.6)
		if focus.hush > 0: next = focus.hush; return
		for s in strikes:
			if s.t >= 0 or not dry: continue
			var pick: Ex = null
			for k in 24:
				var e := all[rng.randi() % count]; var d := e.pos.distance_to(focus.pos); var ahead := focus.pos.z - e.pos.z
				if e.st == H.RUN and e != pal and not e.swim and ahead > 3.0 and d > 5.5 and d < 30.0 and not _c(sim).in_cover(e.pos): pick = e; break
			if pick:
				s.t = 0; s.prey = pick; s.aim = pick.pos + pick.vel * DIVE; s.aim.y = _c(sim).height(s.aim.x, s.aim.z)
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

static func _c(sim: MatchSim) -> Course: return sim.course
