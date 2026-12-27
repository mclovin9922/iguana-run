class_name Cine extends RefCounted
## What you come up to: a racer snake taking a lizard off to one side, then a
## hawk lifting one off the sand ahead. Both play out at full speed in front of
## you while you already have the controls. The actors are stand-ins, so nothing
## here touches the match.
const HIT := .55
var main: Node3D
var on := false
var ta := 0.0            # the snake's clock
var tb := 0.0            # and the bird's
var body: Serpent.Body
var hit_a := false
var hit_b := false
var o := Vector3.ZERO    # where you came up
var bird := Vector3.ZERO
var pred := MatchSim.Pred.new()

func stop() -> void: on = false
func start() -> void:
	on = true; o = main.me.pos; ta = -.35; tb = -1.5; hit_a = false; hit_b = false; body = Serpent.Body.new(); main.snd.score("chase"); main.snd.at("hiss", _g(A()), 5, .9)

func _g(p: Vector3, up := 0.0) -> Vector3: return Vector3(p.x, main.course.height(p.x, p.z) + up, p.z)
func A() -> Vector3: return o + Vector3(3.0, 0, -7.0)
func B() -> Vector3: return bird

func step(dt: float) -> void:
	if not on: return
	var was := tb; ta += dt; tb += dt
	if ta > HIT and not hit_a:
		hit_a = true; var a := _g(A(), .30); main.snd.at("crunch", a, 6, .8); main.snd.at("thud", a, 4, .6); main.fx.burst(a, 26, 3.2); main.fx.burst(a, 6, 1.4, Color(.36, .04, .02)); Input.vibrate_handheld(60)
		pred.pos = a; main.snd.say("caught", pred, 7, 5.0)
	if was < -.45 and tb >= -.45: main.snd.at("screech", main.cam_pos + Vector3(-2, 5, -5), 5)
	if was < 0.0 and tb >= 0.0: bird = main.me.pos + main.me.vel * .6 * Vector3(1, 0, 1) + Vector3(-1.5, 0, -5.0); main.snd.at("whoosh", main.cam_pos, 4, .8)
	if tb > .6 and not hit_b:
		hit_b = true; var b := _g(B(), .2); main.snd.at("crunch", b, 6, .7); main.snd.at("thud", b, 6, .5); main.fx.burst(b, 30, 3.6); main.fx.feathers(b); main.fx.feathers(b); main.shake = maxf(main.shake, .6); Input.vibrate_handheld(100)
		main.snd.say("taken", pred, 3, 8.0)
	if hit_b: pred.pos = _hawk()
	if tb > 5.0 and main.cam_pos.distance_to(A()) > 26.0 or ta > 40.0: on = false

func _hawk() -> Vector3:
	var pt := tb; var b := _g(B(), .62)
	if pt < .6:
		var u := pt / .6; return (b + Vector3(3.2, 6.0, -7.5)).lerp(b, u * u * .35 + u * .65) + Vector3(0, -sin(u * PI) * 1.1, 0)
	var u := pt - .6; return b + Vector3(-1.5 * u, 1.9 * u + 2.6 * u * u, -1.4 * u - 3.5 * u * u)

func draw(dt: float) -> void:
	if not on: return
	var m := main; var rd := maxf(dt, .001)
	if ta > 0.0:
		var pt := ta; var hit := hit_a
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
	if tb > 0.0 and tb < 4.0:
		var pt := tb; var hit := hit_b; var b := _g(B()); var P := b + Vector3(0, 0, 1) * minf(.6 - pt, 1) * 5.5; var H := _hawk(); var v := (_hawk_at(.02) - H).normalized()
		var fr := fposmod(pt * 4.6, 1.0) * 24.0; var up := Vector3.UP
		P = _g(P)
		if not hit: m.iguanas.put(Transform3D(m.along(0.0, up, main.LEN * 1.05), P + Vector3(0, .03, 0)), Color(fr, .06, pt * 28.0, .2), 1.0)
		var yaw := MatchSim.dir_yaw(v.x, v.z); var pitch := clampf(-v.y * 1.1, -.8, .9)
		if pt > .5 and pt < .75: pitch = -.9          # wings back, talons first
		var X := Transform3D(m.along(yaw, Vector3(-sin(yaw) * pitch, 1, -cos(yaw) * pitch).normalized(), Grip.HAWK * main.LEN * 1.05), H)
		if hit: m.iguanas.put(Grip.talons(X), Color(Grip.frame(pt * 1.8), 0, 0, .2), 1.0, 2.0 + smoothstep(.6, .72, pt))
		m.hawks.put(X, Color(18.0 + .98 * smoothstep(.36, .56, pt) if pt < .72 else 20.0 + fmod(pt * 30.0, 16.0), 0, 0, .3), 1.0)

func _hawk_at(d: float) -> Vector3: tb += d; var h := _hawk(); tb -= d; return h
