class_name Cine extends RefCounted
## The two slow-motion shots as you break the surface: a racer snake taking a
## lizard, then a hawk lifting one off the sand in front of you. The actors are
## stand-ins, so nothing here touches the match.
const A_LEN := 2.35
const B_LEN := 2.55
var main: Node3D
var t := 0.0            # real seconds
var pt := 0.0           # the actors' own clock
var body: Serpent.Body
var hit := false
var shot := 0
var skip := false
var o := Vector3.ZERO    # where you came up
var pred := MatchSim.Pred.new()
var cam := Vector3.ZERO
var rd := .016           # last real frame time

func start() -> void: t = 0; skip = false; o = main.me.pos; _cut(0); main.snd.score("chase")

func _cut(n: int) -> void:
	shot = n; pt = 0; hit = false; body = Serpent.Body.new()
	if n == 0:
		main.snd.at("hiss", _g(A()), 6, .8); main.snd.at("whoosh", _g(A()), 3, .45)
	else:
		main.snd.at("screech", main.cam_pos + Vector3(0, 3, -3), 6, .85); main.snd.at("whoosh", main.cam_pos, 6, .4)

func done() -> bool: return skip or t > A_LEN + B_LEN
func _g(p: Vector3, up := 0.0) -> Vector3: return Vector3(p.x, main.course.height(p.x, p.z) + up, p.z)
func A() -> Vector3: return o + Vector3(3.0, 0, -7.0)
func B() -> Vector3: return o + Vector3(.35, 0, -3.3)

func step(dt: float) -> void:
	t += dt; rd = dt
	if shot == 0 and t > A_LEN: _cut(1)
	var u := t if shot == 0 else t - A_LEN
	pt += dt * (1.0 if u < .42 else .17 if u < 1.35 else .62)
	var c: Camera3D = main.cam; var tall: bool = main.hud.tall(); var j := Vector3(sin(t * 31), sin(t * 37), 0) * .008
	if shot == 0:
		var a := _g(A(), .30)
		cam = a + Vector3(-1.9 + u * .22, .10 + u * .05, 1.7 - u * .12); cam.y = maxf(cam.y, main.course.height(cam.x, cam.z) + .22)
		c.fov = (40.0 if not tall else 62.0) - u * 2.0
		c.look_at_from_position(cam + j, a + Vector3(.25 if not tall else -.45, .12, 0)); c.rotate_object_local(Vector3.BACK, .05)
		if not hit and pt > .55:
			hit = true; main.snd.at("crunch", a, 8, .8); main.snd.at("thud", a, 6, .6); main.fx.burst(a, 26, 3.2); main.fx.burst(a, 6, 1.4, Color(.36, .04, .02)); Input.vibrate_handheld(80)
			pred.pos = a; main.snd.say("caught", pred, 7, 5.0)
	else:
		cam = _g(o + Vector3(-.55, 0, 1.1), .62)
		c.fov = 50.0 if not tall else 70.0
		var look := _g(B(), .45).lerp(_hawk(), clampf((pt - .5) * 1.6, 0, .75))
		c.look_at_from_position(cam + j * (1.0 + 4.0 * float(hit)), look)
		if not hit and pt > .6:
			hit = true; var b := _g(B(), .2); main.snd.at("crunch", b, 7, .7); main.snd.at("thud", b, 8, .5); main.fx.burst(b, 30, 3.6); main.fx.feathers(b); main.fx.feathers(b); Input.vibrate_handheld(120)
			main.snd.say("taken", pred, 3, 8.0)
		pred.pos = _hawk()
	main.cam_pos = cam

func _hawk() -> Vector3:
	var b := _g(B(), .62)
	if pt < .6:
		var u := pt / .6; return (b + Vector3(3.2, 6.0, -7.5)).lerp(b, u * u * .35 + u * .65) + Vector3(0, -sin(u * PI) * 1.1, 0)
	var u := pt - .6; return b + Vector3(-1.5 * u, 1.9 * u + 2.6 * u * u, -1.4 * u - 3.5 * u * u)

func draw(dt: float) -> void:
	dt = maxf(dt, .001); var m := main
	if shot == 0:
		# The runner cuts across frame; the snake comes in from behind it
		var a := _g(A()); var go := Vector3(-1, 0, .25).normalized(); var yaw := MatchSim.dir_yaw(go.x, go.z); var k := minf(pt - .55, 0)
		var P := _g(a - go * -k * 7.5); var fr := fposmod(pt * 4.6, 1.0) * 24.0
		if hit: P = _g(a + go * minf(pt - .55, .12) * 2.0, .05); fr = 36.0 + fmod(pt * 24.0, 13.0)
		var up := Vector3.UP if not hit else Vector3(.5 * sin(pt * 14), 1, .5 * cos(pt * 12)).normalized()
		if hit:
			var X := Grip.coiled(Vector3(P.x, m.ground_h.call(P.x, P.z), P.z), yaw, Vector3.UP, sin(pt * 9.0) * .45, main.LEN * 1.05); body.prey = X
			m.iguanas.put(X, Color(Grip.frame(pt * 1.6), 0, 0, .55), 1.0, 4.0 + smoothstep(.55, 1.0, body.wrap)); m.world.tracks.stamp("body", P, 1.0, 1.35, yaw, .3)
		else: m.iguanas.put(Transform3D(m.along(yaw, up, main.LEN * 1.05), P + Vector3(0, .03, 0)), Color(fr, .05, pt * 28.0, .55), 1.0)
		var d2 := Vector3(-.86, 0, -.50).normalized(); var reach := clampf(pt / .55, 0, 1)
		var ease_ := reach * .55 if reach < .55 else .3025 + (reach - .55) * 1.55
		var H := _g(a - d2 * 5.2 * (1.0 - ease_))
		if body.trail.is_empty():
			for i in int(m.snakes.L / Serpent.STEP) + 8: var s := i * Serpent.STEP; body.trail.append(_g(H - d2 * s + Vector3(-d2.z, 0, d2.x) * sin(s * 3.4) * .2, .06))
		m.snakes.follow(body, H, m.ground_h)
		var tell := pt > .22 and pt < .44
		body.rear = move_toward(body.rear, 1.0 if tell else 0.0, rd * (6.0 if tell else 3.0))
		body.gape = move_toward(body.gape, 1.0 if pt > .24 and pt < .6 else .30 if hit else 0.0, rd * 4.0)
		body.wrap = move_toward(body.wrap, 1.0 if hit else 0.0, rd * 2.4)
		m.snakes.put(body, H + Vector3(0, .08 + .16 * float(pt > .44), 0), d2, 1.0, .8, 1.0, rd, m.ground_h)
	else:
		var b := _g(B()); var P := b + Vector3(0, 0, 1) * minf(.6 - pt, 1) * 5.5; var H := _hawk(); var v := (_hawk_at(.02) - H).normalized()
		var fr := fposmod(pt * 4.6, 1.0) * 24.0; var up := Vector3.UP
		P = _g(P)
		if not hit: m.iguanas.put(Transform3D(m.along(0.0, up, main.LEN * 1.05), P + Vector3(0, .03, 0)), Color(fr, .06, pt * 28.0, .2), 1.0)
		var yaw := MatchSim.dir_yaw(v.x, v.z); var pitch := clampf(-v.y * 1.1, -.8, .9)
		if pt > .5 and pt < .75: pitch = -.9          # wings back, talons first
		var X := Transform3D(m.along(yaw, Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized(), Grip.HAWK * main.LEN * 1.05), H)
		if hit: m.iguanas.put(Grip.talons(X), Color(Grip.frame(pt * 1.8), 0, 0, .2), 1.0, 2.0 + smoothstep(.6, .72, pt))
		m.hawks.put(X, Color(18.0 + .98 * smoothstep(.36, .56, pt) if pt < .72 else 20.0 + fmod(pt * 30.0, 16.0), 0, 0, .3), 1.0)

func _hawk_at(d: float) -> Vector3: pt += d; var h := _hawk(); pt -= d; return h
