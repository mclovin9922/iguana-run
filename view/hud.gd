class_name Hud extends CanvasLayer
## Touch controls and everything drawn over the game. Multi-touch, plus keys
## (WASD, Shift, Space, F/C, Alt to walk) for desktop.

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
var hp := 1.0
var dive := false          # a toggle: down until you say otherwise
var arrow := 0.0           # seconds until an arrow lands somewhere
var head := ""
var sub := ""
var head_t := 0.0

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

func reset() -> void: feed_.clear(); held.clear(); stick_id = -1; stick = Vector2.ZERO; taps = 0; msg_t = 0; dive = false; arrow = 0; head_t = 0
func ended() -> void: held.clear(); stick = Vector2.ZERO; stick_id = -1
func kick() -> void: kick_t = 1.0; kicks += 1.0
func title(a: String, b: String) -> void: head = a; sub = b; head_t = 3.6
func flash(s: String) -> void: msg = s; msg_t = 1.7
func log_(s: String, c: Color) -> void:
	feed_.push_front([s, c, 5.0]); if feed_.size() > 5: feed_.pop_back()

# Layout, in canvas units -------------------------------------------------
func size() -> Vector2: return get_viewport().get_visible_rect().size
func tall() -> bool: return size().y > size().x
func safe() -> Rect2:
	var s := size(); var w := Vector2(DisplayServer.window_get_size()); var a := DisplayServer.get_display_safe_area()
	if main.demo.has("notch"): return Rect2(Vector2(14, 92), s - Vector2(28, 150))      # an iPhone's edges, for checking the layout
	if not OS.has_feature("mobile") or w.x <= 0: return Rect2(Vector2(22, 18), s - Vector2(44, 36))
	var k := s / w; var r := Rect2(Vector2(a.position) * k, Vector2(a.size) * k).intersection(Rect2(Vector2.ZERO, s))
	return r.grow_individual(-14, -12, -14, -12)
func buttons() -> Dictionary:
	var r := safe(); var c := r.end
	return {sprint = [c + Vector2(-88, -96), 72.0], leap = [c + Vector2(-222, -62), 52.0], dig = [c + Vector2(-78, -238), 54.0]}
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
			if credits: credits = false
			elif main.g == main.G.MENU or main.g >= main.G.DEAD and main.since > 1.4: main.play()
			else: taps += 1; leap = true
		elif e.keycode in [KEY_F, KEY_C] and main.me and main.me.st == MatchSim.S.SWIM: dive = not dive

func _drag(i: int, p: Vector2) -> void:
	if i != stick_id: return
	stick = (p - stick_o) / 62.0
	if stick.length() > 1.0: stick_o = p - stick.normalized() * 62.0; stick = stick.normalized()

func _down(i: int, p: Vector2) -> void:
	match main.g:
		main.G.MENU:
			if credits: credits = false; main.since = 0
			elif credit_box().has_point(p): credits = true
			elif main.since > .3: main.play()
		main.G.DEAD, main.G.WON:
			if main.since > 1.4 and cta().grow(24).has_point(p): main.play()
		main.G.DIG: taps += 1
		main.G.PLAY:
			if main.me.st == MatchSim.S.HELD: taps += 1; return
			var b := buttons()
			for k in b:
				if p.distance_to(b[k][0]) < b[k][1] * 1.22:
					held[i] = k; if k == "leap": leap = true
					elif k == "dig" and main.me.st == MatchSim.S.SWIM: dive = not dive
					return
			if p.x < size().x * .5 and stick_id < 0: stick_id = i; stick_o = p; stick = Vector2.ZERO

func down(k: String) -> bool: return held.values().has(k)

## A thumb swings in an arc and rarely pushes dead straight. Close to straight
## counts as straight; past that the rest of the range is evened out.
static func straighten(v: Vector2) -> Vector2:
	var a := rad_to_deg(atan2(v.x, v.y)); var k := Tune.STICK_STRAIGHT
	if absf(a) >= 90.0: return v
	a = 0.0 if absf(a) < k else signf(a) * (absf(a) - k) * 90.0 / (90.0 - k)
	return Vector2(sin(deg_to_rad(a)), cos(deg_to_rad(a))) * v.length()

var look := 0.0            # sideways push on the stick, to look about from under the sand
var gap := 0.0             # how far shut the sand is over your eyes

## Writes this frame's controls into the simulation's input.
func feed(i: MatchSim.Inp, yaw: float) -> void:
	var v := Vector2(stick.x, -stick.y)
	if main.g == main.G.PLAY:
		var kx := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		var ky := float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		if kx or ky: v = Vector2(kx, ky).normalized()
	else: v = Vector2.ZERO
	if v.length() < .16: v = Vector2.ZERO
	elif Input.is_key_pressed(KEY_ALT): v *= .5
	v = straighten(v); look = v.x
	i.move = v.rotated(yaw)
	i.sprint = down("sprint") or Input.is_key_pressed(KEY_SHIFT)
	var st := down("dig") or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_C)
	var swim: bool = main.me.st == MatchSim.S.SWIM
	if main.me.st == MatchSim.S.RUN: dive = false
	i.dig = st and not swim; i.dive = dive
	if leap: i.leap = true; leap = false
	if taps > 0 and not i.mash: i.mash = true; taps -= 1
	taps = mini(taps, 3)

func _process(dt: float) -> void:
	if main.sim == null or main.world == null: return
	kick_t = maxf(0, kick_t - dt * 6); msg_t -= dt; head_t -= dt; arrow = maxf(0, arrow - dt)
	for f in feed_: f[2] -= dt
	feed_ = feed_.filter(func(f): return f[2] > 0)
	var me: MatchSim.Runner = main.me; var digging: bool = main.g == main.G.DIG or main.g == main.G.PLAY and main.since < .30 and main.fresh
	gap = lerpf(gap, me.bury if me and main.g == main.G.PLAY and me.st == MatchSim.S.RUN else 0.0, 1.0 - exp(-dt * 16.0))
	dig.visible = digging or gap > .02
	var m: ShaderMaterial = dig.material; m.set_shader_parameter("slit", 0.0 if digging else gap)
	if not digging and dig.visible: m.set_shader_parameter("open", .55); m.set_shader_parameter("kick", kicks); m.set_shader_parameter("aspect", size().x / size().y)
	if digging:
		var o: float = me.dig if main.g == main.G.DIG else 1.0 + main.since * 3.0
		m.set_shader_parameter("open", o * .72); m.set_shader_parameter("kick", kicks + kick_t * .4); m.set_shader_parameter("aspect", size().x / size().y)
	var dz := 0.0
	if me and main.g == main.G.PLAY:
		dz = main.dread * .95
		if me.hp < .35: dz = maxf(dz, .35)
		if me.breath < .25: dz = maxf(dz, .6)
	elif main.g == main.G.DEAD: dz = maxf(0, 1.0 - main.since * .4)
	danger = lerpf(danger, dz * (.72 + .28 * sin(Time.get_ticks_msec() * .0145)), 1.0 - exp(-dt * 9))
	var l: ShaderMaterial = lens.material
	l.set_shader_parameter("danger", danger * .75); l.set_shader_parameter("under", main.world.under_k)
	if me: hp = lerpf(hp, me.hp, 1.0 - exp(-dt * 6))
	pad.queue_redraw()

# Painting ----------------------------------------------------------------
func txt(c: Control, f: Font, s: String, p: Vector2, sz: int, col := INK, al := 0) -> void:
	if sz < 30 and tall(): sz = int(sz * 1.3)      # a phone held upright is narrow: small print has to grow
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2([0.0, w * .5, w][al], 0)
	c.draw_string_outline(f, q + Vector2(0, sz * .035), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(3, sz / 12), Color(.04, .025, .015, (.34 if sz > 40 else .6) * col.a))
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

var credits := false
func credit_box() -> Rect2:
	var r := safe(); return Rect2(r.end.x - 150, r.position.y, 150, 64)

## Names the licences ask for, inside the app itself.
func _credits(c: Control, s: Vector2, r: Rect2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(.05, .035, .025, .94)); var y := r.position.y + 46; var x := r.position.x + 20; var w := r.size.x - 40
	txt(c, big, "CREDITS", Vector2(x, y), 46, INK, 0); y += 34
	for l in ["Iguana rebuilt from the scan “Spiny-tailed Iguana” by RISDNaturelab, and bow hunter from “Cult Member” by DivyeSh.PanchAl. Both from sketchfab.com under CC BY 4.0 (creativecommons.org/licenses/by/4.0), and both modified.",
			"Shark and moray scans by ffishAsia and floraZia (CC0). Sky, sand, rocks and driftwood by Poly Haven (CC0). Screams from Freesound (CC0). Music made with ACE-Step 1.5.",
			"Font: Saira Condensed, SIL Open Font License 1.1.", "Made with Godot Engine. " + Engine.get_license_text().replace("\n\n", " ¶ ").replace("\n", " ").replace(" ¶ ", "  ")]:
		var z := 13 if l.begins_with("Made") else 20
		c.draw_multiline_string(med, Vector2(x, y + z), l, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, Color(INK, .9)); y += med.get_multiline_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, w, z).y + 14
	txt(c, med, "tap to close", Vector2(r.end.x - 20, r.position.y + 40), 20, Color(INK, .7), 2)

func _title(c: Control, s: Vector2, r: Rect2) -> void:
	if credits: _credits(c, s, r); return
	txt(c, med, "CREDITS", credit_box().get_center() + Vector2(0, 8), 20, Color(INK, .75), 1)
	var sz := 150 if not tall() else 148; var x := r.position.x + 28 if not tall() else s.x / 2; var al := 0 if not tall() else 1
	var y := r.position.y + (150 if not tall() else 210)
	txt(c, big, "IGUANA", Vector2(x, y), sz, INK, al); txt(c, big, "RUN", Vector2(x, y + sz * .82), sz, INK, al)
	txt(c, med, "100 hatch. A handful reach the summit.", Vector2(x + 4 * (1 - al), y + sz * .82 + 48), 30, INK, al)
	_button(c, "HATCH", cta())

func _button(c: Control, s: String, b: Rect2) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = HOT; sb.set_corner_radius_all(4); c.draw_style_box(sb, b)
	var w := big.get_string_size(s, 0, -1, 46).x; c.draw_string(big, b.get_center() + Vector2(-w / 2, 16), s, 0, -1, 46, Color(.10, .03, .01))

func _play(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var sim: MatchSim = main.sim
	var L := r.position
	txt(c, big, str(sim.alive), L + Vector2(4, 46), 56); var w := big.get_string_size(str(sim.alive), 0, -1, 56).x
	txt(c, med, "ALIVE", L + Vector2(w + 12, 22), 18, Color(INK, .85)); txt(c, med, "#%d" % sim.ranking(me), L + Vector2(w + 12, 47), 22, Color(1, .84, .55))
	# Health
	var hb := Rect2(L + Vector2(5, 60), Vector2(132, 5)); c.draw_rect(hb, Color(0, 0, 0, .4))
	c.draw_rect(Rect2(hb.position, Vector2(hb.size.x * hp, 5)), HOT if hp < .35 else Color(1, .90, .70))
	# Course strip: every runner as a tick between nest and rock
	var bw := minf(s.x * (.40 if not tall() else .86), 480.0); var bx := (s.x - bw) / 2; var by := L.y + (22.0 if not tall() else 104.0)
	c.draw_line(Vector2(bx, by), Vector2(bx + bw * Course.SHORE / Course.FINISH, by), Color(1, .92, .76, .55), 3); c.draw_line(Vector2(bx + bw * Course.SHORE / Course.FINISH, by), Vector2(bx + bw * Course.ROCK / Course.FINISH, by), Color(.42, .80, .82, .6), 3)
	for o in sim.runners:
		if o.st == MatchSim.S.DEAD or o == me: continue
		var u := clampf(-o.pos.z / Course.FINISH, 0, 1); c.draw_line(Vector2(bx + bw * u, by - 5), Vector2(bx + bw * u, by + 5), Color(1, 1, 1, .34), 1.2)
	var mu := clampf(-me.pos.z / Course.FINISH, 0, 1); c.draw_circle(Vector2(bx + bw * mu, by), 7, Color(.1, .04, .02, .7)); c.draw_circle(Vector2(bx + bw * mu, by), 5, HOT)
	c.draw_line(Vector2(bx + bw * Course.ROCK / Course.FINISH, by), Vector2(bx + bw, by), Color(.62, .86, .44, .8), 3)
	txt(c, med, "%d m to the arch" % maxi(0, int(Course.FINISH + me.pos.z)), Vector2(bx + bw / 2, by + 28), 19, Color(INK, .95), 1)
	var T := by + 28 if tall() else 0.0      # upright, everything stacks below the course strip
	# Kill feed
	for i in feed_.size():
		var f: Array = feed_[i]
		if tall() and i > 1: break
		txt(c, med, f[0], Vector2(r.end.x, (L.y + 26 + i * 21) if not tall() else T + 34 + i * 27), 17, Color(f[1], f[1].a * .85 * clampf(f[2], 0, 1)), 2)
	if me.st == MatchSim.S.HELD:
		var k := absf(sin(Time.get_ticks_msec() * .014)); var m := Vector2(s.x * .79, s.y * .60) if not tall() else Vector2(s.x / 2, s.y * .80)   # clear of the fight itself
		ring(c, m, 92, me.struggle, Color(1, .90, .70) if me.struggle < .75 else HOT, 9)
		c.draw_arc(m, 104, -PI / 2, -PI / 2 + TAU * (1.0 - me.held_t / Tune.GRIP_SECONDS[me.held_by.kind]), 48, Color(1, .3, .2, .8), 3, true)
		txt(c, big, "TAP!", m + Vector2(0, 22), int(56 + k * 14), INK, 1)
		var up: float = me.pos.y - main.course.height(me.pos.x, me.pos.z)
		txt(c, med, "The higher you go, the harder you land" if me.held_by.kind == MatchSim.K.HAWK and up > 3.0 else "Break free from %s" % MatchSim.KILLER[me.held_by.kind], m + Vector2(0, 132), 25, INK, 1); return
	var now := _threats(c, s, me, T + 132 if tall() else s.y * .22, T + 196 if tall() else s.y * .30)
	var hd: Herd = sim.herd     # your brother is the only one with a name over his head
	if hd and hd.pal_st == 0 and main.g == main.G.PLAY and hd.pal.pos.distance_to(me.pos) < 14.0 and not main.cam.is_position_behind(hd.pal.pos):
		var u: Vector2 = main.cam.unproject_position(hd.pal.pos + Vector3(0, .75, 0)); u.y = maxf(u.y, s.y * .36); txt(c, med, "YOUR BROTHER", u, 21, Color(1, .86, .62, .9), 1)
	if now: pass
	elif msg_t > 0: txt(c, big, msg, Vector2(s.x / 2, T + 196 if tall() else s.y * .30), 36, Color(INK, clampf(msg_t * 2, 0, 1)), 1)
	elif head_t > 0 and sim.threats(me).is_empty():
		var a := clampf(head_t, 0, 1) * clampf((3.6 - head_t) * 3.0, 0, 1)
		txt(c, big, head, Vector2(s.x / 2, s.y * .30), 50, Color(INK, a), 1); txt(c, med, sub, Vector2(s.x / 2, s.y * .30 + 32), 24, Color(1, .86, .62, a), 1)
	if arrow > 0:
		var far: float = Vector2(me.pos.x - sim.hunter.aim.x, me.pos.z - sim.hunter.aim.z).length(); var hot := far < 7.5
		txt(c, big if hot else med, "ARROW! GET CLEAR" if hot else "ARROW INCOMING", Vector2(s.x / 2, T + 96 if tall() else s.y * .17), 40 if hot else 25, Color(HOT if hot else Color(1, .84, .70), .7 + .3 * sin(Time.get_ticks_msec() * .02)), 1)
	if me.st == MatchSim.S.SWIM and me.under and me.breath < .3:
		txt(c, big, "NO AIR! COME UP" if me.breath <= 0 else "TAP SURFACE TO BREATHE", Vector2(s.x / 2, s.y * .62), 34, Color(.62, 1, .95, .65 + .35 * sin(Time.get_ticks_msec() * .015)), 1)
	# Controls
	var home := stick_o if stick_id >= 0 else stick_home()
	c.draw_circle(home, 62, Color(0, 0, 0, .10)); c.draw_arc(home, 62, 0, TAU, 64, Color(INK, .28), 1.5, true); c.draw_circle(home + stick * 46, 24, Color(INK, .60 if stick_id >= 0 else .28))
	var swim := me.st == MatchSim.S.SWIM; var b := buttons()
	_ctl(c, b.sprint, "SPRINT", down("sprint"), 0.0, INK)
	_ctl(c, b.leap, "LEAP" if not swim else "DART", me.leap > 0, 1.0 - me.cool / Tune.LEAP_COOLDOWN, INK)
	_ctl(c, b.dig, ("SURFACE" if dive else "DIVE") if swim else "DIG", dive if swim else down("dig"), me.breath if swim else 0.0, Color(.40, .90, .86) if swim else Color(INK, .6))

func _ctl(c: Control, b: Array, s: String, on: bool, k: float, col: Color) -> void:
	c.draw_circle(b[0], b[1], Color(1, .97, .9, .22) if on else Color(0, 0, 0, .16)); c.draw_arc(b[0], b[1], 0, TAU, 64, Color(INK, .22), 1.5, true)
	if k > .01: c.draw_arc(b[0], b[1], -PI / 2, -PI / 2 + TAU * minf(k, 1.0), 64, Color(col, .9 if k < 1.0 else .5), 3, true)
	var sz := 22 if b[1] > 60 else 18; txt(c, big, s, b[0] + Vector2(0, sz * .35), sz, Color(INK, .88), 1)

func _threats(c: Control, s: Vector2, me: MatchSim.Runner, y1: float, y2: float) -> bool:
	var line := ""; var now := false
	for q in main.sim.threats(me):
		if q.kind == MatchSim.K.HAWK and q.st == 1 or q.kind == MatchSim.K.SNAKE and q.st == 7: continue      # look up, or listen
		line = ["IT'S RIGHT BESIDE YOU" if q.st == 6 else "SNAKE", "HAWK", "SHARK: IT'S CIRCLING YOU" if q.st == 1 else "SHARK! DART ASIDE NOW", "MORAY EEL", "SEA LION: DART OR DIVE"][q.kind]
		if q.kind == MatchSim.K.SNAKE and q.st == 3 or q.kind == MatchSim.K.HAWK and q.st == 2 and q.t < .42 or q.kind == MatchSim.K.SHARK and q.st == 2 and q.pos.distance_to(me.pos) < 4.5: now = true
		var d: Vector3 = (q.pos - me.pos).rotated(Vector3.UP, -main.cam_yaw); var a := Vector2(d.x, d.z).normalized()
		var p := s * .5 + a * Vector2(s.x * .40, s.y * .37); var n := a.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([p + a * 17, p - a * 8 + n * 15, p - a * 2, p - a * 8 - n * 15]), Color(HOT, .9))
	if now: txt(c, big, "LEAP!" if me.st == MatchSim.S.RUN else "DART!", Vector2(s.x / 2, y2 + 16), int(76 + 10 * sin(Time.get_ticks_msec() * .03)), INK, 1)
	elif line and msg_t <= 0: txt(c, med, line, Vector2(s.x / 2, y1), 25, Color(1, .84, .70), 1)
	return now

func _end(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var won: bool = main.g == main.G.WON; var k := clampf((main.since - .5) * 2, 0, 1)
	var x := r.position.x + 30 if not tall() else s.x / 2; var al := 0 if not tall() else 1; var y := r.position.y + (120 if not tall() else 200)
	txt(c, big, "YOU MADE IT" if won else ({MatchSim.K.FALL: "BROKEN", MatchSim.K.ARROW: "SHOT", MatchSim.K.BOULDER: "FLATTENED", MatchSim.K.DROWN: "DROWNED", MatchSim.K.SHELL: "BLOWN UP"}[me.killer] if me.killer >= MatchSim.K.FALL else "TAKEN"), Vector2(x, y), 104 if not tall() else 96, Color(INK if won else Color(1, .45, .32), k), al)
	txt(c, big, ("#%d to the summit" % me.place) if won else ("#%d of 100" % me.place), Vector2(x, y + 62), 50, Color(1, .82, .48, k), al)
	txt(c, med, ("%.1f seconds, nest to summit" % me.time) if won else ("By %s, %d%% of the way there" % [MatchSim.KILLER[maxi(me.killer, 0)], int(clampf(-me.pos.z / Course.FINISH, 0, 1) * 100)]), Vector2(x, y + 106), 30, Color(INK, k), al)
	txt(c, med, "%d still alive" % main.sim.alive if not main.sim.over else "%d of 100 survived" % main.sim.finished, Vector2(x, y + 144), 26, Color(INK, .8 * k), al)
	if main.since > 1.4: _button(c, "HATCH AGAIN", cta())
