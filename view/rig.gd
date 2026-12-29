class_name Rig extends RefCounted
## The one camera. Three jobs, strongest last: follow the lizard, fit a hunter
## into the picture, and let the player look where they like. Steering always goes
## by `steer`, so none of this ever turns the lizard.
var main: Node3D
var cam: Camera3D

var steer := 0.0                    # the way "stick forward" runs
var owner: MatchSim.Pred = null     # the one hunter being framed
var rest := 0.0                     # seconds before another may have the camera
var frame := 0.0                    # how far the picture has moved over to it, 0..1
var fits := true                    # everything that matters is in the picture
var _struck := false
var _turn := 0.0
var _back := 0.0
var _up := 0.0
var _back0 := 2.3                   # what plain following would use
var _up0 := .85
var _half := Vector2(.36, .70)      # half the picture, in radians
var _aim := Vector2.ZERO            # yaw off straight ahead, and pitch

var look := Vector2.ZERO            # free look: round, and up
var looking := false
var behind := false
var _from := Vector2.ZERO
var _since := 9.0                   # seconds since the player let go
var _b := 0.0                       # 0 ahead, 1 looking behind
var _bv := 0.0

var _at := Vector3.ZERO
var _pull := 1.0
var hold := 0.0                     # 1 while you are standing on what everybody wants
var near := 0.0                     # and while you are going round the outside of it
var _lean_in := 0.0
var _mid := Vector3.ZERO
var _blow := Vector3.ZERO
## The whole picture is knocked, and swings back.
func punch(v: Vector3) -> void: _blow = v
var _lift := 0.0                    # raised to see over something in the way, 0..1

func reset() -> void:
	owner = null; rest = Tune.CAMERA_FIRST_WAIT; frame = 0; look = Vector2.ZERO; _from = look; looking = false; behind = false; hold = 0; near = 0; _lean_in = 0; _since = 9; _b = 0; _bv = 0; steer = 0; _pull = 1.0; fits = true

func drag(rel: Vector2, width: float) -> void:
	var k := deg_to_rad(Tune.LOOK_DEGREES) / width
	look.x = clampf(look.x - rel.x * k, -PI, PI); look.y = clampf(look.y - rel.y * k * .7, -.45, 1.05)

## How far the player has taken the camera over, 0..1.
func taken() -> float: return 1.0 if looking or behind else 1.0 - smoothstep(0.0, 1.0, _since / Tune.LOOK_RETURNS)

func _hands(dt: float) -> void:
	if looking or behind:
		_since = 0.0
		if looking: _from = look
	else:
		_since += dt; look = _from * (1.0 - smoothstep(0.0, 1.0, _since / Tune.LOOK_RETURNS))
		if _since >= Tune.LOOK_RETURNS: _from = Vector2.ZERO
	if behind and not looking: _from = _from * exp(-dt * 12.0); look = _from
	_b = move_toward(_b, float(behind), dt / (Tune.LOOK_BEHIND_SWING if behind else Tune.LOOK_RETURNS)); _bv = smoothstep(0.0, 1.0, _b)

## One hunter at a time: from locking on until its attack is over or it gives up,
## then nobody for a while.
func _own(me: MatchSim.Runner, dt: float) -> void:
	if owner:
		var s: int = main.sim.hunting(owner)
		var over := owner.target != me or s < 2 or me.st == MatchSim.S.HELD or me.st == MatchSim.S.DEAD or _struck and s != 3
		_struck = _struck or s == 3
		if over: owner = null; rest = Tune.CAMERA_RESTS
	else:
		rest -= dt
		if rest <= 0 and me.st in [MatchSim.S.RUN, MatchSim.S.SWIM]:
			# The nearest one there is a view of. One too far round behind waits until it closes in
			var bd := 1e9
			for q in main.sim.threats(me):
				var d: float = q.pos.distance_to(me.pos)
				if main.sim.hunting(q) >= 2 and d < bd and _solve(me.pos, q.pos, steer, _back0, _up0, _half, 0.0) < .02: bd = d; owner = q
			if owner: _struck = main.sim.hunting(owner) == 3; _back = 0.0

static func _dir(yaw: float) -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))

## Yaw off `y0` and height angle of p as seen from c; x = 9 when it is behind the lens.
static func _angles(c: Vector3, p: Vector3, y0: float) -> Vector2:
	var d := (p - c).rotated(Vector3.UP, -y0); var l := Vector2(d.x, d.z).length()
	return Vector2(wrapf(atan2(-d.x, -d.z), -PI, PI), atan2(d.y, l))

## Nearest camera spot from which the lizard, the way ahead and the hunter all fit.
## Gives back how far short it falls, in radians.
func _solve(P: Vector3, Q: Vector3, yaw: float, back0: float, up0: float, half: Vector2, dt: float) -> float:
	var A := P + _dir(yaw) * Tune.CAMERA_SHOWS_AHEAD; A.y = main.course.height(A.x, A.z) if main.me.st != MatchSim.S.SWIM else P.y
	var best := 1e9; var short := 0.0; var bt := 0.0; var bb := back0; var bu := up0; var ba := Vector2.ZERO
	var m := half * Vector2(.84, .86); var W: float = maxf(Tune.CAMERA_PULLS_BACK, back0)
	for i in 7:
		var D := lerpf(back0, W, i / 6.0)
		for j in 5:
			var turn := deg_to_rad(Tune.CAMERA_TURNS) * (j - 2) * .5; var y := yaw + turn
			for k in 2:
				var U := up0 + (D - back0) * (.40 if k else .12) + _lift * (.5 + D * .38); var C := P - _dir(y) * D + Vector3(0, U, 0)
				C.y = maxf(C.y, main.ground_h.call(C.x, C.z) + .4) if main.me.st != MatchSim.S.SWIM else C.y
				var p := _angles(C, P, yaw); var a := _angles(C, A, yaw); var q := _angles(C, Q, yaw)
				var lo := p.min(a).min(q); var hi := p.max(a).max(q); var miss := 0.0
				if absf(q.x) > 1.45: miss += 3.0; lo = p.min(a); hi = p.max(a)      # it is behind the lens
				var own := m.x * Tune.CAMERA_ROOM_ROUND_YOU; lo.x = minf(lo.x, p.x - own); hi.x = maxf(hi.x, p.x + own)
				var over := (hi - lo - m * 2.0).max(Vector2.ZERO); miss += over.x + over.y
				if solid(C, .15): miss += .12
				var gap := C.distance_to(Q); if gap < 2.4: miss += (2.4 - gap) * .3      # not with its body across the lens
				var cost := D * .10 + absf(turn) * .35 + miss * 9.0 + absf(D - _back) * .03 + absf(turn - _turn) * .12
				if cost < best:
					var aim := (lo + hi) * .5
					# What cannot fit is cut off on the hunter's side, never the runner's
					aim.x = clampf(clampf(aim.x, a.x - m.x, a.x + m.x), p.x - m.x + own, p.x + m.x - own); aim.y = clampf(aim.y, p.y - m.y, p.y + m.y)
					best = cost; short = miss; bt = turn; bb = D; bu = U; ba = aim
	if dt <= 0: return short
	if _back == 0.0: _turn = 0.0; _back = back0; _up = up0; _aim = Vector2(0, -.12)
	var k := 1.0 - exp(-dt * Tune.CAMERA_FRAMES_RATE)
	_turn = lerpf(_turn, bt, k); _back = lerpf(_back, bb, k); _up = lerpf(_up, bu, k); _aim = _aim.lerp(ba, k)
	return short

var head := false              # looking out of your own eyes
## Down a burrow: through your own eyes in the tunnel, close behind you in the room.
## Every step of it is measured from the walls, so the lens cannot leave.
func _den(r: MatchSim.Runner, P: Vector3, al: float, dt: float) -> void:
	var b: Burrow = main.course.cave(r.below); var q := b.local(P); var yaw := lerp_angle(r.pyaw, r.yaw, al); var fresh := not head and b.local(main.cam_pos).x < -1.0
	_hands(dt); owner = null; frame = 0.0; var fr := taken(); var room := smoothstep(Burrow.LENGTH - .1, Burrow.LENGTH + .9, q.x)
	var want := steer + clampf(wrapf(yaw - steer, -PI, PI), -1.1, 1.1) * smoothstep(PI, 2.2, absf(wrapf(yaw - steer, -PI, PI))) * .8 if q.x > Burrow.LENGTH - .2 else yaw
	steer = lerp_angle(steer, want, 1.0 - exp(-dt * lerpf(9.0, 2.6, room))); var turn := steer + look.x + _bv * PI; main.cam_yaw = turn; var f := _dir(turn)
	var up := b.up(q.x); var eye := P + _dir(yaw) * .42 + up * .40; var bob := sin(main.gt * 17.0) * .016 * clampf(r.vel.length() / 5.0, 0, 1)
	var back := P - f * 1.75 + Vector3(0, .95 - look.y * .4, 0); var c := b.hold_air(eye.lerp(back, room), .17); c.y += bob
	main.cam_pos = c if not fresh else main.cam_pos.lerp(c, 1.0 - exp(-dt * 16.0)); c = main.cam_pos if b.local(main.cam_pos).x < .1 else b.hold_air(main.cam_pos, .14); main.cam_pos = c
	head = c.distance_to(P + _dir(yaw) * .3 + up * .2) < .80
	var slope := f - Vector3.UP * (Burrow.sink(q.x + .6) - Burrow.sink(q.x)) / .6 * f.dot(b.dir) * (1.0 - room); var at := c + slope * 3.0 + Vector3(0, tan(clampf(look.y, -1.0, 1.0)) * 3.0, 0); at = at.lerp(P + f * 1.3 + Vector3(0, .25, 0), room * (1.0 - fr * .5))
	_at = at if _at.distance_to(at) > 7.0 else _at.lerp(at, 1.0 - exp(-dt * 16.0)); cam.fov = lerpf(cam.fov, 72.0, 1.0 - exp(-dt * 6.0)); var sh: float = main.shake * main.shake * .05
	cam.look_at_from_position(c, _at + Vector3(sin(main.gt * 47), sin(main.gt * 53), 0) * sh)

var _perch := Vector3.ZERO      # the last firm ground you stood on
var _above := 0.0
func update(al: float, dt: float) -> void:
	var sim: MatchSim = main.sim; var me: MatchSim.Runner = main.me; var course: Ground = main.course; var G: Dictionary = main.G; var g: int = main.g
	var r: MatchSim.Runner = main.watch
	var gone := r == null or r.st == MatchSim.S.DEAD
	if g == G.MENU and gone or g == G.DEAD and main.since > 3.2 and gone: main.watch = main._lead(); r = main.watch
	if r == null: return
	var P := r.prev.lerp(r.pos, al); var since: float = main.since; var low: float = main.low; var dread: float = main.dread; var gt: float = main.gt
	var held := r.st == MatchSim.S.HELD or r.st == MatchSim.S.DEAD
	var air := (held and r.killer in [-1, MatchSim.K.HAWK] or r.st == MatchSim.S.RUN) and P.y - course.height(P.x, P.z) > 1.9
	var port: Vector2 = main.get_viewport().get_visible_rect().size
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	if g == G.DIG:
		# Looking up out of the hole
		main.cam_pos = P + Vector3(0, .55, .25)
		cam.fov = 78
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(lerpf(1.15, .55, me.dig), sin(gt * .9) * .05, 0)), main.cam_pos)
		cam.translate(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * main.hud.kick_t * .03)
		return
	if r.below >= 0 and r.st == MatchSim.S.RUN: _den(r, P, al, dt); return
	head = false
	var hole := sim.peek(r)
	if hole != Vector3.INF and g == G.PLAY:       # under the ground: looking down on a way out of it
		var to := hole + Vector3(-hole.x, 0, -hole.z).normalized() * 2.6 + Vector3(0, 8.0, 0) - _dir(steer) * .01; main.cam_pos = main.cam_pos.lerp(to, 1.0 - exp(-dt * 6.0)); if main.cam_pos.distance_to(to) > 40: main.cam_pos = to
		_at = _at.lerp(hole, 1.0 - exp(-dt * 9.0)); if main.cam_pos.distance_to(_at) < 1.0: _at = hole
		cam.fov = lerpf(cam.fov, 58.0, 1.0 - exp(-dt * 4.0)); cam.look_at_from_position(main.cam_pos, _at); main.cam_yaw = atan2(main.cam_pos.x - _at.x, main.cam_pos.z - _at.z); steer = main.cam_yaw; return
	if not gone and not course.deadly(P.x, P.z): _perch = P; _above = 0.0
	if gone and r == me and g == G.PLAY:          # out for a moment, back soon: up and away from it
		_above = minf(_above + dt * 1.6, 1.0); var k := smoothstep(0.0, 1.0, _above); var to := _perch - _dir(steer) * (2.2 + 4.0 * k) + Vector3(0, 1.0 + 4.2 * k, 0)
		for i in 20: if solid(to, .4): to.y += .4
		main.cam_pos = main.cam_pos.lerp(to, 1.0 - exp(-dt * 7.0)); if solid(main.cam_pos, .1): main.cam_pos = to
		_at = _at.lerp(_perch + (P - _perch).limit_length(5.0), 1.0 - exp(-dt * 6.0)); cam.fov = lerpf(cam.fov, 60.0, 1.0 - exp(-dt * 4.0)); cam.look_at_from_position(main.cam_pos, _at); return
	var mine: bool = g == G.PLAY and r == me
	if not mine: looking = false; behind = false
	_hands(dt)
	var fr := taken() if mine else 0.0

	# 1. Follow ------------------------------------------------------------
	var want := clampf(wrapf(r.yaw, -PI, PI), -1.25, 1.25) * Tune.CAMERA_FOLLOWS
	if main.map.roams: want = steer + clampf(wrapf(r.yaw - steer, -PI, PI), -1.1, 1.1) * smoothstep(PI, 2.2, absf(wrapf(r.yaw - steer, -PI, PI))) * .8
	var by: int = r.held_by.kind if r.held_by else -1
	var coiled := held and (by == MatchSim.K.SNAKE or r.killer == MatchSim.K.SNAKE)
	var jaws := held and by in [MatchSim.K.SHARK, MatchSim.K.SEALION, MatchSim.K.CAT]
	if g == G.WON: want = r.yaw + PI * .8 + since * .12
	if r.side == 1 and not held and g != G.WON: want = r.yaw
	if (coiled or jaws) and r == me: want = main.side_yaw
	# With a place to hold, two more ways of looking: over the whole of it, turned towards
	# whoever is coming, and leaning in at it while you go round
	var z: Dictionary = sim.zone(r) if mine and not held else {}; var holds: bool = z.get("held", false)
	hold = move_toward(hold, float(holds), dt / (Tune.HOLD_CAMERA_IN if holds else Tune.HOLD_CAMERA_OUT)); near = move_toward(near, float(z.get("near", 0.0)) * float(not holds), dt * 1.4); var hw := smoothstep(0.0, 1.0, hold); var nw := smoothstep(0.0, 1.0, near) * (1.0 - hw)
	if z: _mid = z.at
	if holds:
		var foe: MatchSim.Runner = z.foe; want = steer
		if foe: want = atan2(-(foe.pos.x - lerpf(z.at.x, P.x, .5)), -(foe.pos.z - lerpf(z.at.z, P.z, .5)))
		steer = lerp_angle(steer, want, (1.0 - exp(-dt * Tune.HOLD_CAMERA_TURNS)) * hw); want = steer
	steer = lerp_angle(steer, want, 1.0 - exp(-dt * (2.0 if not held else 1.1 if coiled else .5)) * (1.0 - low))
	if low > .5: steer = clampf(steer + main.hud.look * dt * -2.4, r.yaw - 2.6, r.yaw + 2.6)      # look about from under the sand
	var swim := r.st == MatchSim.S.SWIM
	var back := 2.05; var up := .74; var ahead := .40
	if swim: back = 2.3; up = .80 if not r.under else .35; ahead = .3 if not r.under else .1
	if g == G.MENU: back = 3.0; up = .62 if not main.map.roams else 1.05
	if coiled: back = 2.3; up = .75
	if jaws: back = 4.2; up = 1.0
	if jaws and by == MatchSim.K.CAT: back = 5.2; up = .5
	if air: back = 2.2; up = 1.7; ahead = -.6
	if r.side == 1 and not held: var w: float = sim.wound(r); back = lerpf(1.75, 1.25, w); up = lerpf(.58, .42, w); ahead = lerpf(.10, .22, w)      # chin on the ground
	back = lerpf(lerpf(back, Tune.NEAR_CAMERA_BACK, nw), Tune.HOLD_CAMERA_BACK, hw); up = lerpf(lerpf(up, Tune.NEAR_CAMERA_UP, nw), Tune.HOLD_CAMERA_UP, hw)
	if g == G.DEAD: back += minf(since, 3) * .7; up += minf(since, 3) * .3
	var fov := 54.0

	# 2. Fit the hunter in ---------------------------------------------------
	up += _lift * (.5 + back * .38) * (1.0 - low) * (1.0 - float(held))
	var hh := deg_to_rad(34.0); _back0 = back; _up0 = up - _lift * (.5 + back * .38) * (1.0 - low) * (1.0 - float(held)); _half = Vector2(atan(tan(hh) * port.x / port.y), hh)
	if mine: _own(me, dt)
	elif owner: owner = null
	frame = move_toward(frame, float(owner != null and low < .3), dt / (Tune.CAMERA_FRAMES_IN if owner else Tune.CAMERA_FRAMES_OUT)); var fw := smoothstep(0.0, 1.0, frame) * (1.0 - fr)
	var wide := lerpf(lerpf(fov, Tune.HOLD_CAMERA_FOV, hw), 68.0, fw)
	if owner: _solve(P, owner.prev.lerp(owner.pos, al), steer, back, _up0, _half, dt)
	if frame <= 0: _back = 0.0
	if fw > 0: back = lerpf(back, _back, fw); up = lerpf(up, _up, fw)
	if low > .01: back = lerpf(back, -.45, low); up = lerpf(up, .24, low); ahead = lerpf(ahead, .30, low)      # eyes just clear of the sand

	# 3. Free look ----------------------------------------------------------
	var round_ := look.x + _bv * PI * (1.0 if look.x >= 0 else -1.0)
	var in_ := 0.0
	if nw > 0: var side := wrapf(atan2(-(_mid.x - P.x), -(_mid.z - P.z)) - steer, -PI, PI); in_ = clampf(side * .5, -1, 1) * deg_to_rad(Tune.NEAR_CAMERA_LEANS) * nw * smoothstep(PI, 2.4, absf(side))
	_lean_in = lerpf(_lean_in, in_, 1.0 - exp(-dt * 3.0))
	var yaw := steer + _turn * fw + round_ + _lean_in * (1.0 - fr); main.cam_yaw = yaw
	if fr > 0: up = lerpf(up, up - look.y * back * .45, 1.0 - low)
	var f := _dir(yaw)

	# Where that puts the lens, moved clear of rocks, wood, sand and the waterline
	var mid := P.lerp(Vector3(_mid.x, P.y, _mid.z) + (P - Vector3(_mid.x, P.y, _mid.z)) * Tune.HOLD_CAMERA_LAGS, hw)
	var tgt := mid - f * back + Vector3(0, up, 0); var c: Vector3 = main.cam_pos; var quick := lerpf(13.0, 5.0, hw) + 14.0 * fr
	c.x = lerpf(c.x, tgt.x, 1.0 - exp(-dt * quick)); c.z = lerpf(c.z, tgt.z, 1.0 - exp(-dt * quick))
	c.y = lerpf(c.y, tgt.y, 1.0 - exp(-dt * lerpf(lerpf(8.0, 4.0, hw), 16.0, fr)))
	if c.distance_to(tgt) > 12: c = tgt
	c.y = maxf(c.y, main.ground_h.call(c.x, c.z) + lerpf(.26, .15, low))
	for k in 2:                                   # over a boulder if it is low, otherwise round its side
		for q: Ground.Rock in course.rocks_near(-c.z, c.x):
			var off := Vector2(c.x - q.pos.x, c.z - q.pos.z); var d := off.length(); var R := q.r * 1.12 + .3
			if d >= R: continue
			var over := q.pos.y + q.h * 1.15 * sqrt(maxf(0, 1.0 - d * d / (R * R))) + .35
			if c.y >= over: continue
			if over < P.y + 1.5: c.y = over
			else: off = off / (d + .001) * R; c.x = q.pos.x + off.x; c.z = q.pos.z + off.y
	if course.trunk_hit(c * Vector3(1, 0, 1) + Vector3(0, course.height(c.x, c.z), 0), .7) != Vector3.ZERO: c.y = maxf(c.y, course.height(c.x, c.z) + 1.55)
	if swim or course.has_sea(c.x, -c.z):                # either above the water or below it, by where the body is
		var w := course.sea(c.x, c.z, sim.time)
		if r.under or P.y < course.sea(P.x, P.z, sim.time) - .5: c.y = minf(c.y, w - .35)
		elif c.y < w + .28: c.y = w + .28
	main.cam_pos = c
	# Something between you and the lens: come in closer rather than look at the inside of it
	var eye := P + Vector3(0, .25, 0)
	for i in 8:                                   # up on a rock or pressed against one: start from clear air
		if not solid(eye, .06): break
		eye.y += .14
	var reach := open(eye, c)
	_lift = move_toward(_lift, 1.0 if reach < .8 and not r.under else 0.0, dt * (9.0 if reach < .8 else .9))
	_pull = reach if reach < _pull else lerpf(_pull, reach, 1.0 - exp(-dt * lerpf(3.0, 6.0, fw)))
	var spd := Vector2(r.vel.x, r.vel.z).length()
	cam.fov = lerpf(cam.fov, wide + (clampf(spd - 6, 0, 6) * 2.4 + dread * 3.0) * (1.0 - fw) * (1.0 - hw) - 7.0 * main.world.tension + 14.0 * _blow.length(), 1.0 - exp(-dt * 5))

	# What it looks at
	var at := P + f * (2.6 if not air else .1) + Vector3(0, ahead, 0)
	if hw > 0: at = at.lerp(mid + f * 1.5 + Vector3(0, -.2, 0), hw)
	if held or g == G.WON: at = P + Vector3(0, .2, 0)
	if _bv > 0: at = at.lerp(P + f * 6.0 + Vector3(0, .3, 0), _bv)      # what is behind, past the lizard
	if fr > 0 and look.y != 0.0: at.y += tan(clampf(look.y, -1.2, 1.2)) * (back + 2.6) * .8
	_at = _at.lerp(at, 1.0 - exp(-dt * (14.0 + 16.0 * fr))) if _at.distance_to(at) < 9.0 else at
	var bob: float = (sin(gt * 19.0) * .018 + sin(gt * 6.2) * .045 * main.gasp) * clampf(spd / 8.0, 0, 1) if r.st == MatchSim.S.RUN else 0.0
	var shake: float = main.shake; var sh := maxf(shake * shake, dread * .06 + .02 * clampf(spd / 9.0, 0, 1))
	var o := Vector3(sin(gt * 47), sin(gt * 53 + 1), sin(gt * 41 + 2)) * sh * .13
	_blow *= exp(-dt * 8.0); o += _blow * cos(_blow.length() * 9.0)
	var lens := eye.lerp(c, _pull) + o + Vector3(0, bob, 0); lens.y = maxf(lens.y, main.ground_h.call(lens.x, lens.z) + .14)
	var room := lens.distance_to(eye)             # squeezed right in: look down from above instead of through you
	if room < 1.25 and low < .3 and not r.under: lens += Vector3(0, (1.25 - room) * (1.0 - low / .3), 0)
	if r.side == 0: lens = main.world.clear_of(lens)
	lens.y = minf(lens.y, course.ceiling(lens.x, lens.z) - .12)
	for i in 8:                                   # and never inside anything, whatever the shaking did
		if not solid(lens, .03): break
		lens = lens.lerp(eye, .22)
	var to := (_at - lens).normalized()
	if fw > 0:
		# Whatever else gives, you stay in the picture
		var h := deg_to_rad(cam.fov * .5); var hx := atan(tan(h) * port.x / port.y); var pa := _angles(lens, eye, steer)
		var ay := steer + clampf(_aim.x, pa.x - hx * .8, pa.x + hx * .8); var ap := clampf(_aim.y, pa.y - h * .84, pa.y + h * .84); to = to.slerp(Vector3(-sin(ay) * cos(ap), sin(ap), -cos(ay) * cos(ap)), fw).normalized()
	cam.look_at_from_position(lens, lens + to * 6.0 + o * 1.6)
	cam.rotate_object_local(Vector3.BACK, sin(gt * 43) * sh * .04 + clampf(-r.vel.dot(cam.global_basis.x) * .008, -.07, .07) + (sin(gt * 3.1) * .22 if air else 0.0))

var _fy := 0.0
var _fp := 0.0
var _over := 0.0      # looking straight down, because there is a boulder where the camera would be
## Behind a hawk somebody is flying, looking the way it is going, so that whatever
## a dive will hit is in the middle of the picture and not behind the bird.
func fly(q: MatchSim.Pred, al: float, dt: float) -> void:
	var b: HawkBody = q.body; var P := q.prev.lerp(q.pos, al); var port: Vector2 = main.get_viewport().get_visible_rect().size; var down := q.st == 8; var under: bool = q.st == 6 or main.sim.course.has_sea(P.x, -P.z) and P.y < main.sim.course.sea(P.x, P.z, main.sim.time) - .7; var dead := q.st == 10
	_hands(dt); var fr := taken(); owner = null; frame = 0.0
	var k := 1.0 - exp(-dt * Tune.BIRD_CAMERA_TURNS)
	steer = lerp_angle(steer, lerp_angle(q.pyaw, q.yaw, al), k); _fy = steer
	_fp = lerpf(_fp, -.22 if down else -.9 if dead else b.pitch * .5 - .05 if under else -.1 if q.st == 7 else b.pitch * (.95 if q.st == 2 else .22 if b.pitch > 0 else .55) - (.03 if q.st == 2 else Tune.BIRD_CAMERA_TIPS), 1.0 - exp(-dt * 5.5))
	var yaw := _fy + look.x + _bv * PI * (1.0 if look.x >= 0 else -1.0); var p := clampf(lerpf(_fp, _fp * .4 + look.y, fr), -1.3, .9); main.cam_yaw = yaw
	if not down: _over = 0.0
	p = lerpf(p, -1.2, _over)
	var f := Vector3(-sin(yaw) * cos(p), sin(p), -cos(yaw) * cos(p)); var side := f.cross(Vector3.UP).normalized(); var u := side.cross(f)
	var c := P - f * Tune.BIRD_CAMERA_BACK + u * Tune.BIRD_CAMERA_UP * .62
	if dead: c = P + Vector3(-f.x, 0, -f.z).normalized() * 4.5 + Vector3(0, 5.0, 0)
	if under:                              # down there with it, never half in and half out
		c = P - f * 3.6 + u * .8; c.y = clampf(c.y, main.ground_h.call(c.x, c.z) + .35, main.sim.course.sea(c.x, c.z, main.sim.time) - .4)
	else: c.y = maxf(c.y, HawkBody.floor_at(main.sim, c.x, c.z) + .5)
	main.cam_pos = c
	var eye := P + Vector3(0, .3, 0); var reach := open(eye, c)
	if dead: f = (P - c).normalized()
	if down and reach < .45: _over = minf(1.0, _over + dt * 5.0)
	_pull = reach if reach < _pull else lerpf(_pull, reach, 1.0 - exp(-dt * 4.0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.fov = lerpf(cam.fov, 56.0 + 14.0 * smoothstep(Tune.BIRD_GLIDE, Tune.BIRD_DIVE_SPEED, b.speed), 1.0 - exp(-dt * 5.0))
	var gt: float = main.gt; var sh: float = main.shake * main.shake + .05 * smoothstep(15.0, 27.0, b.speed); var o := Vector3(sin(gt * 47), sin(gt * 53 + 1), sin(gt * 41 + 2)) * sh * .13
	var lens := eye.lerp(c, _pull) + o
	for i in 8:
		if not solid(lens, .05): break
		lens = lens.lerp(eye, .22)
	cam.look_at_from_position(lens, lens + f * 6.0 + o); cam.rotate_object_local(Vector3.BACK, -main.lean * .16 * (1.0 - fr))

## Is this point inside something solid?
func solid(p: Vector3, pad := 0.0) -> bool:
	if p.y < main.ground_h.call(p.x, p.z) + pad: return true
	for q: Ground.Rock in main.course.rocks_near(-p.z, p.x):
		var d := Vector2(p.x - q.pos.x, p.z - q.pos.z).length(); var R := q.r * 1.06 + pad
		if d < R and p.y < q.pos.y + q.h * 1.06 * sqrt(1.0 - d * d / (R * R)) + pad: return true
	if main.course.blocks and main.course.in_block(p, pad + main.course.bulge(p)): return true
	return main.course.trunk_hit(p, .1 + pad) != Vector3.ZERO

## How much of the way from the body to the camera is open.
func open(a: Vector3, b: Vector3) -> float:
	var n := clampi(int(a.distance_to(b) / .16), 8, 40)
	for i in range(1, n + 1):
		var k := i / float(n); var p := a.lerp(b, k)
		if solid(p, .05 + .13 * k): return maxf((i - 1.5) / n, .05)
	return 1.0
