class_name Hud extends CanvasLayer
## Touch controls and everything drawn over the game. Multi-touch, plus keys
## (WASD, Shift, Space, F/C) for desktop.

var main: Node3D
var pad: Control
var dig: ColorRect
var lens: ColorRect
var big: Font
var med: Font
var kick_t := 0.0
var kicks := 0.0
var msg := ""
var msg_t := 0.0
var feed_: Array = []
var danger := 0.0

var stick_id := -1
var stick_o := Vector2.ZERO
var stick := Vector2.ZERO
var held := {}              # touch index -> button name
var taps := 0
var leap := false
const INK := Color(1, .97, .90)
const HOT := Color(1.0, .33, .16)

class Pad extends Control:
	var h: Hud
	func _draw() -> void: h.paint(self)

func _ready() -> void:
	big = load("res://assets/fonts/saira-condensed-latin-800-normal.woff2"); med = load("res://assets/fonts/saira-condensed-latin-500-normal.woff2")
	lens = _rect("lens"); dig = _rect("dig")
	(dig.material as ShaderMaterial).set_shader_parameter("dirt", load("res://assets/env/sand.jpg"))
	(dig.material as ShaderMaterial).set_shader_parameter("noise", load("res://assets/env/foam.jpg"))
	dig.visible = false
	pad = Pad.new(); pad.h = self; pad.set_anchors_preset(Control.PRESET_FULL_RECT); pad.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pad)

func _rect(n: String) -> ColorRect:
	var c := ColorRect.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); c.material = m; add_child(c); return c

func reset() -> void: feed_.clear(); held.clear(); stick_id = -1; stick = Vector2.ZERO; taps = 0; msg_t = 0
func ended() -> void: held.clear(); stick = Vector2.ZERO; stick_id = -1
func kick() -> void: kick_t = 1.0; kicks += 1.0
func flash(s: String) -> void: msg = s; msg_t = 1.7
func log_(s: String, c: Color) -> void:
	feed_.push_front([s, c, 5.0]); if feed_.size() > 5: feed_.pop_back()

# Layout, in canvas units -------------------------------------------------
func size() -> Vector2: return get_viewport().get_visible_rect().size
func tall() -> bool: return size().y > size().x
func safe() -> Rect2:
	var s := size(); var w := Vector2(DisplayServer.window_get_size()); var a := DisplayServer.get_display_safe_area()
	if not OS.has_feature("mobile") or w.x <= 0: return Rect2(Vector2(22, 18), s - Vector2(44, 36))
	var k := s / w; var r := Rect2(Vector2(a.position) * k, Vector2(a.size) * k).intersection(Rect2(Vector2.ZERO, s))
	return r.grow_individual(-14, -12, -14, -12)
func buttons() -> Dictionary:
	var r := safe(); var c := r.end
	return {sprint = [c + Vector2(-88, -96), 72.0], leap = [c + Vector2(-222, -62), 52.0], still = [c + Vector2(-78, -238), 50.0]}
func stick_home() -> Vector2: return Vector2(safe().position.x + 118, safe().end.y - 118)
func cta() -> Rect2:
	var s := size(); var w := 320.0
	return Rect2(Vector2(safe().position.x + 30 if not tall() else (s.x - w) / 2, safe().end.y - (112 if not tall() else 190)), Vector2(w, 82))

func _input(e: InputEvent) -> void:
	if main.sim == null: return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and (e.device == InputEvent.DEVICE_ID_EMULATION or e.button_index != MOUSE_BUTTON_LEFT): return
		var i: int = e.index if e is InputEventScreenTouch else 99
		var p: Vector2 = e.position
		if e.pressed: _down(i, p)
		else:
			if i == stick_id: stick_id = -1; stick = Vector2.ZERO
			held.erase(i)
	elif e is InputEventScreenDrag: _drag(e.index, e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION: _drag(99, e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_SPACE, KEY_ENTER]:
			if main.g == main.G.MENU or main.g >= main.G.DEAD and main.since > 1.4: main.play()
			else: taps += 1; leap = true

func _drag(i: int, p: Vector2) -> void:
	if i != stick_id: return
	stick = (p - stick_o) / 62.0
	if stick.length() > 1.0: stick_o = p - stick.normalized() * 62.0; stick = stick.normalized()

func _down(i: int, p: Vector2) -> void:
	match main.g:
		main.G.MENU: if main.since > .3: main.play()
		main.G.DEAD, main.G.WON:
			if main.since > 1.4 and cta().grow(24).has_point(p): main.play()
		main.G.DIG: taps += 1
		main.G.PLAY:
			if main.me.st == MatchSim.S.HELD: taps += 1; return
			var b := buttons()
			for k in b:
				if p.distance_to(b[k][0]) < b[k][1] * 1.22:
					held[i] = k; if k == "leap": leap = true
					return
			if p.x < size().x * .5 and stick_id < 0: stick_id = i; stick_o = p; stick = Vector2.ZERO

func down(k: String) -> bool: return held.values().has(k)

## Writes this frame's controls into the simulation's input.
func feed(i: MatchSim.Inp, yaw: float) -> void:
	var v := Vector2(stick.x, -stick.y)
	if main.g == main.G.PLAY:
		var kx := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		var ky := float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		if kx or ky: v = Vector2(kx, ky).normalized()
	else: v = Vector2.ZERO
	if v.length() < .16: v = Vector2.ZERO
	elif v.length() > .6: v = v.normalized()
	i.move = v.rotated(yaw)
	i.sprint = down("sprint") or Input.is_key_pressed(KEY_SHIFT)
	var st := down("still") or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_C)
	i.freeze = st; i.dive = st
	if leap: i.leap = true; leap = false
	if taps > 0 and not i.mash: i.mash = true; taps -= 1
	taps = mini(taps, 3)

func _process(dt: float) -> void:
	if main.sim == null or main.world == null: return
	kick_t = maxf(0, kick_t - dt * 6); msg_t -= dt
	for f in feed_: f[2] -= dt
	feed_ = feed_.filter(func(f): return f[2] > 0)
	var me: MatchSim.Runner = main.me; var digging: bool = main.g == main.G.DIG or (main.g == main.G.PLAY and main.since < .35)
	dig.visible = digging
	if digging:
		var m: ShaderMaterial = dig.material; var o: float = me.dig if main.g == main.G.DIG else 1.0 + main.since * 3.0
		m.set_shader_parameter("open", o * .72); m.set_shader_parameter("kick", kicks + kick_t * .4); m.set_shader_parameter("aspect", size().x / size().y)
	var dz := 0.0
	if me and main.g == main.G.PLAY:
		for q in main.sim.threats(me): dz = maxf(dz, .45 if q.st == 1 else .8)
		if me.st == MatchSim.S.HELD: dz = 1.0
		if me.breath < .25: dz = maxf(dz, .6)
	elif main.g == main.G.DEAD: dz = maxf(0, 1.0 - main.since * .4)
	danger = lerpf(danger, dz * (.75 + .25 * sin(Time.get_ticks_msec() * .012)), 1.0 - exp(-dt * 9))
	var l: ShaderMaterial = lens.material
	l.set_shader_parameter("danger", danger * .75); l.set_shader_parameter("under", main.world.under_k)
	pad.queue_redraw()

# Painting ----------------------------------------------------------------
func txt(c: Control, f: Font, s: String, p: Vector2, sz: int, col := INK, al := 0) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2([0.0, w * .5, w][al], 0)
	c.draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 7), Color(.05, .03, .02, .55 * col.a))
	c.draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func ring(c: Control, p: Vector2, r: float, k: float, col: Color, w := 5.0) -> void:
	c.draw_arc(p, r, 0, TAU, 48, Color(0, 0, 0, .28), w, true)
	if k > .01: c.draw_arc(p, r, -PI / 2, -PI / 2 + TAU * k, 48, col, w, true)

func paint(c: Control) -> void:
	var s := size(); var r := safe()
	if main.sim == null or main.world == null:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(.07, .05, .035)); txt(c, med, "Burying the eggs…", s * .5, 28, INK, 1); return
	match main.g:
		main.G.MENU: _title(c, s, r)
		main.G.DIG:
			var y := s.y * (.80 if not tall() else .74)
			txt(c, big, "TAP TO DIG", Vector2(s.x / 2, y), int(64 + kick_t * 8), INK, 1)
			c.draw_rect(Rect2(s.x / 2 - 150, y + 20, 300, 8), Color(0, 0, 0, .5)); c.draw_rect(Rect2(s.x / 2 - 150, y + 20, 300 * minf(main.me.dig, 1), 8), Color(1, .74, .36))
			txt(c, med, "%d of 100 already out" % main.sim.runners.filter(func(o): return o.st != MatchSim.S.NEST).size(), Vector2(s.x / 2, y + 62), 24, Color(INK, .85), 1)
		main.G.PLAY: _play(c, s, r)
		_: _end(c, s, r)

func _title(c: Control, s: Vector2, r: Rect2) -> void:
	var sz := 150 if not tall() else 148; var x := r.position.x + 28 if not tall() else s.x / 2; var al := 0 if not tall() else 1
	var y := r.position.y + (150 if not tall() else 210)
	txt(c, big, "IGUANA", Vector2(x, y), sz, INK, al); txt(c, big, "RUN", Vector2(x, y + sz * .82), sz, INK, al)
	txt(c, med, "100 hatch. A handful reach the rock.", Vector2(x + 4 * (1 - al), y + sz * .82 + 48), 30, INK, al)
	_button(c, "HATCH", cta())

func _button(c: Control, s: String, b: Rect2) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = HOT; sb.set_corner_radius_all(14); c.draw_style_box(sb, b)
	var w := big.get_string_size(s, 0, -1, 46).x; c.draw_string(big, b.get_center() + Vector2(-w / 2, 16), s, 0, -1, 46, Color(.10, .03, .01))

func _play(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var sim: MatchSim = main.sim
	var L := r.position
	txt(c, big, str(sim.alive), L + Vector2(6, 58), 72); var w := big.get_string_size(str(sim.alive), 0, -1, 72).x
	txt(c, med, "alive", L + Vector2(w + 16, 34), 24); txt(c, med, "you're #%d" % sim.ranking(me), L + Vector2(w + 16, 58), 24, Color(1, .80, .45))
	# Course strip: every runner as a tick between nest and rock
	var bw := minf(s.x * (.40 if not tall() else .86), 480.0); var bx := (s.x - bw) / 2; var by := L.y + (22.0 if not tall() else 104.0)
	c.draw_line(Vector2(bx, by), Vector2(bx + bw * Course.SHORE / Course.FINISH, by), Color(.93, .74, .46, .9), 6); c.draw_line(Vector2(bx + bw * Course.SHORE / Course.FINISH, by), Vector2(bx + bw, by), Color(.25, .72, .70, .9), 6)
	for o in sim.runners:
		if o.st == MatchSim.S.DEAD or o == me: continue
		var u := clampf(-o.pos.z / Course.FINISH, 0, 1); c.draw_line(Vector2(bx + bw * u, by - 7), Vector2(bx + bw * u, by + 7), Color(1, 1, 1, .5), 1.5)
	var mu := clampf(-me.pos.z / Course.FINISH, 0, 1); c.draw_circle(Vector2(bx + bw * mu, by), 9, Color(.1, .04, .02)); c.draw_circle(Vector2(bx + bw * mu, by), 6.5, HOT)
	# Kill feed
	for i in feed_.size():
		var f: Array = feed_[i]
		if tall() and i > 2: break
		txt(c, med, f[0], Vector2(r.end.x, L.y + (26 if not tall() else 150) + i * 25), 21, Color(f[1], f[1].a * clampf(f[2], 0, 1)), 2)
	if me.st == MatchSim.S.HELD:
		var k := absf(sin(Time.get_ticks_msec() * .014)); var m := Vector2(s.x / 2, s.y * (.70 if not tall() else .66))
		ring(c, m, 92, me.struggle, Color(1, .82, .36), 14)
		txt(c, big, "TAP!", m + Vector2(0, 22), int(62 + k * 12), INK, 1)
		txt(c, med, "Fight off %s" % MatchSim.KILLER[me.held_by.kind], m + Vector2(0, 138), 28, INK, 1); return
	_threats(c, s, me)
	if msg_t > 0: txt(c, big, msg, Vector2(s.x / 2, s.y * .30), 44, Color(INK, clampf(msg_t * 2, 0, 1)), 1)
	elif main.since < 5.0 and sim.threats(me).is_empty(): txt(c, big, "RUN FOR THE SEA", Vector2(s.x / 2, s.y * .30), 48, Color(INK, clampf(5.0 - main.since, 0, 1)), 1)
	# Controls
	var home := stick_o if stick_id >= 0 else stick_home()
	c.draw_circle(home, 66, Color(0, 0, 0, .20)); c.draw_arc(home, 66, 0, TAU, 48, Color(INK, .45), 2.5, true); c.draw_circle(home + stick * 48, 29, Color(INK, .80 if stick_id >= 0 else .45))
	var swim := me.st == MatchSim.S.SWIM; var b := buttons()
	_ctl(c, b.sprint, "SPRINT", down("sprint"), me.stamina, HOT if me.winded else Color(1, .80, .40))
	_ctl(c, b.leap, "LEAP" if not swim else "DART", me.leap > 0, 1.0 - me.cool / MatchSim.LEAP_COOL, INK)
	_ctl(c, b.still, "DIVE" if swim else "FREEZE", down("still"), me.breath if swim else 1.0, Color(.40, .90, .86) if swim else Color(INK, .6))

func _ctl(c: Control, b: Array, s: String, on: bool, k: float, col: Color) -> void:
	c.draw_circle(b[0], b[1], Color(1, .97, .9, .30) if on else Color(0, 0, 0, .30)); ring(c, b[0], b[1], k, col, 6)
	var sz := 27 if b[1] > 60 else 21; txt(c, big, s, b[0] + Vector2(0, sz * .35), sz, INK, 1)

func _threats(c: Control, s: Vector2, me: MatchSim.Runner) -> void:
	var line := ""
	for q in main.sim.threats(me):
		line = ["SNAKE: LEAP OR FREEZE", "HAWK: SWERVE OR FIND A ROCK", "SHARK: DART WHEN IT'S CLOSE", "MORAY EEL", "SEA LION: DART OR DIVE"][q.kind]
		var d: Vector3 = (q.pos - me.pos).rotated(Vector3.UP, -main.cam_yaw); var a := Vector2(d.x, d.z).normalized()
		var p := s * .5 + a * Vector2(s.x * .40, s.y * .37); var n := a.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([p + a * 24, p - a * 12 + n * 21, p - a * 4, p - a * 12 - n * 21]), HOT)
	if line and msg_t <= 0: txt(c, big, line, Vector2(s.x / 2, s.y * .22), 38, Color(1, .62, .42), 1)

func _end(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var won: bool = main.g == main.G.WON; var k := clampf((main.since - .5) * 2, 0, 1)
	var x := r.position.x + 30 if not tall() else s.x / 2; var al := 0 if not tall() else 1; var y := r.position.y + (120 if not tall() else 200)
	txt(c, big, "YOU MADE IT" if won else "TAKEN", Vector2(x, y), 104 if not tall() else 96, Color(INK if won else Color(1, .45, .32), k), al)
	txt(c, big, ("#%d to the rock" % me.place) if won else ("#%d of 100" % me.place), Vector2(x, y + 62), 50, Color(1, .82, .48, k), al)
	txt(c, med, ("%.1f seconds, nest to rock" % me.time) if won else ("By %s, %d%% of the way there" % [MatchSim.KILLER[maxi(me.killer, 0)], int(clampf(-me.pos.z / Course.FINISH, 0, 1) * 100)]), Vector2(x, y + 106), 30, Color(INK, k), al)
	txt(c, med, "%d still alive" % main.sim.alive if not main.sim.over else "%d of 100 survived" % main.sim.finished, Vector2(x, y + 144), 26, Color(INK, .8 * k), al)
	if main.since > 1.4: _button(c, "HATCH AGAIN", cta())
